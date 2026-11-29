local panel_name = "arcane_engineering_spells"
local max_mana = 100
local mana_per_half_second = 3
local lightning_radius = 12
local lightning_targets = 4
local lightning_damage = 90
local mend_health = 100

local function lightning(character)
  local surface = character.surface
  local position = character.position
  local force = character.force
  local enemy = game.forces.enemy
  if force == enemy or force.get_friend(enemy) or force.get_cease_fire(enemy) then
    return false
  end

  local targets = {}
  for _, entity in pairs(surface.find_entities_filtered{
    position = position,
    radius = lightning_radius,
    force = enemy,
  }) do
    if entity.destructible and (entity.health or 0) > 0 then
      local point = entity.position
      local dx, dy = point.x - position.x, point.y - position.y
      targets[#targets + 1] = {entity = entity, position = point, distance = dx * dx + dy * dy}
    end
  end
  if #targets == 0 then
    return false
  end

  table.sort(targets, function(a, b)
    return a.distance < b.distance
  end)

  for i = 1, math.min(lightning_targets, #targets) do
    local target = targets[i]
    if target.entity.valid then
      rendering.draw_line{
        from = position,
        to = target.position,
        color = {r = 0.47, g = 0.75, b = 1},
        width = 5,
        surface = surface,
        time_to_live = 14,
      }
      target.entity.damage(lightning_damage, force, "electric", character)
    end
  end
  return true
end

local function mend(character)
  if character.health >= character.max_health then
    return false
  end

  character.health = math.min(character.max_health, character.health + mend_health)
  rendering.draw_circle{
    color = {r = 0.35, g = 1, b = 0.57},
    radius = 1.2,
    width = 3,
    filled = false,
    target = character,
    surface = character.surface,
    time_to_live = 40,
  }
  return true
end

local spells = {
  lightning = {cost = 40, effect = lightning},
  mend = {cost = 30, effect = mend},
}

local function player_state(player)
  local state = storage.players[player.index]
  if not state then
    state = {mana = max_mana}
    storage.players[player.index] = state
  end
  return state
end

local function refresh_panel(player, state)
  local top = player.gui.top
  local panel = top[panel_name]
  if not panel then
    panel = top.add{type = "frame", name = panel_name, direction = "horizontal"}
    panel.add{type = "label", name = "mana"}.style.minimal_width = 115
    panel.add{
      type = "button", name = "lightning",
      caption = {"arcane-engineering.lightning", spells.lightning.cost},
      tooltip = {"arcane-engineering.lightning-tip", lightning_targets, lightning_radius, lightning_damage},
    }
    panel.add{
      type = "button", name = "mend",
      caption = {"arcane-engineering.mend", spells.mend.cost},
      tooltip = {"arcane-engineering.mend-tip", mend_health},
    }
  end
  panel.visible = player.character ~= nil
  panel.mana.caption = {"arcane-engineering.mana", state.mana, max_mana}
  panel.lightning.enabled = state.mana >= spells.lightning.cost
  panel.mend.enabled = state.mana >= spells.mend.cost
end

local function cast(player, name)
  local character = player.character
  if not character then
    return
  end

  local state = player_state(player)
  local spell = spells[name]
  if state.mana < spell.cost then
    player.print({"arcane-engineering.not-enough-mana"})
    return
  end
  if not spell.effect(character) then
    player.print({"arcane-engineering." .. name .. "-unavailable"})
    return
  end

  state.mana = state.mana - spell.cost
  refresh_panel(player, state)
end

local function initialize()
  storage.players = storage.players or {}
  for _, player in pairs(game.connected_players) do
    refresh_panel(player, player_state(player))
  end
end

script.on_init(initialize)
script.on_configuration_changed(initialize)

script.on_event(defines.events.on_player_joined_game, function(event)
  local player = game.get_player(event.player_index)
  refresh_panel(player, player_state(player))
end)

script.on_event(defines.events.on_player_removed, function(event)
  storage.players[event.player_index] = nil
end)

script.on_nth_tick(30, function()
  for _, player in pairs(game.connected_players) do
    local state = player_state(player)
    if player.character then
      state.mana = math.min(max_mana, state.mana + mana_per_half_second)
    end
    refresh_panel(player, state)
  end
end)

script.on_event("arcane-engineering-lightning", function(event)
  cast(game.get_player(event.player_index), "lightning")
end)

script.on_event("arcane-engineering-mend", function(event)
  cast(game.get_player(event.player_index), "mend")
end)

script.on_event(defines.events.on_gui_click, function(event)
  local element = event.element
  if event.button == defines.mouse_button_type.left and element.valid
    and element.parent and element.parent.name == panel_name and spells[element.name]
  then
    cast(game.get_player(event.player_index), element.name)
  end
end)
