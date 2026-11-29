local skills = require("skills")
local spells = require("spells")
local interface = require("interface")

local function player_state(player)
  local state = storage.players[player.index]
  if not state then
    state = {mana = 100}
    storage.players[player.index] = state
  end
  if not state.learned then
    state.learned = {}
    state.points = 2
    state.xp = 0
    state.cooldowns = {}
  end
  state.stats = state.stats or skills.stats(state.learned)
  return state
end

local function remove_character_bonuses(state)
  local old = state.applied
  if old and old.character.valid then
    old.character.character_health_bonus = old.character.character_health_bonus - old.health
    old.character.character_running_speed_modifier = old.character.character_running_speed_modifier - old.speed
  end
  state.applied = nil
end

local function sync_character_bonuses(player, state)
  local character = player.character
  local old = state.applied
  if old and old.character ~= character then
    remove_character_bonuses(state)
    old = nil
  end
  if not character then
    return
  end

  local health_delta = state.stats.health - (old and old.health or 0)
  local speed_delta = state.stats.speed - (old and old.speed or 0)
  if health_delta ~= 0 then
    character.character_health_bonus = character.character_health_bonus + health_delta
  end
  if speed_delta ~= 0 then
    character.character_running_speed_modifier = character.character_running_speed_modifier + speed_delta
  end
  if health_delta ~= 0 or speed_delta ~= 0 then
    state.applied = {character = character, health = state.stats.health, speed = state.stats.speed}
  end
end

local function refresh(player, state)
  interface.refresh_hud(player, state, game.tick)
  interface.refresh_tree(player, state)
end

local function cast(player, name)
  if not player.character then
    return
  end

  local state = player_state(player)
  local spell = spells[name]
  local cost = spells.cost(name, state.stats)
  if (state.cooldowns[name] or 0) > game.tick then
    player.print({"arcane-engineering.not-ready"})
    return
  end
  if state.mana < cost then
    player.print({"arcane-engineering.not-enough-mana"})
    return
  end
  if not spell.effect(player.character, state.stats, player) then
    player.print({"arcane-engineering." .. name .. "-unavailable"})
    return
  end

  state.mana = state.mana - cost
  if spell.cooldown then
    state.cooldowns[name] = game.tick + spell.cooldown(state.stats)
  end
  interface.refresh_hud(player, state, game.tick)
end

local function initialize()
  storage.players = storage.players or {}
  storage.research_awards = storage.research_awards or {}
  for _, player in pairs(game.players) do
    local state = player_state(player)
    state.stats = skills.stats(state.learned)
    state.mana = math.min(state.mana, state.stats.max_mana)
    sync_character_bonuses(player, state)
    interface.close_tree(player)
    refresh(player, state)
  end
end

script.on_init(initialize)
script.on_configuration_changed(initialize)

script.on_event({defines.events.on_player_joined_game, defines.events.on_player_respawned,
  defines.events.on_player_controller_changed}, function(event)
  local player = game.get_player(event.player_index)
  local state = player_state(player)
  sync_character_bonuses(player, state)
  refresh(player, state)
end)

script.on_event(defines.events.on_player_removed, function(event)
  local state = storage.players[event.player_index]
  if state then
    remove_character_bonuses(state)
    storage.players[event.player_index] = nil
  end
end)

script.on_nth_tick(60, function()
  for _, player in pairs(game.connected_players) do
    local state = player_state(player)
    sync_character_bonuses(player, state)
    if player.character then
      state.mana = math.min(state.stats.max_mana, state.mana + state.stats.regen)
    end
    interface.refresh_hud(player, state, game.tick)
  end
end)

local xp_by_type = {unit = 12, turret = 30, ["unit-spawner"] = 50}
script.on_event(defines.events.on_entity_died, function(event)
  local cause = event.cause
  local amount = xp_by_type[event.entity.type]
  if amount and event.entity.force == game.forces.enemy and cause and cause.valid and cause.type == "character" then
    local player = cause.player
    if player and player.force ~= game.forces.enemy then
      local state = player_state(player)
      skills.add_xp(state, amount)
      refresh(player, state)
    end
  end
end, {{filter = "type", type = "unit"}, {filter = "type", type = "turret"}, {filter = "type", type = "unit-spawner"}})

script.on_event(defines.events.on_research_finished, function(event)
  local research = event.research
  local force = research.force
  local awarded = storage.research_awards[force.index]
  if not awarded then
    awarded = {}
    storage.research_awards[force.index] = awarded
  end
  if awarded[research.name] then
    return
  end

  awarded[research.name] = true
  for _, player in pairs(force.players) do
    local state = player_state(player)
    skills.add_xp(state, 25)
    refresh(player, state)
  end
end)

for _, name in ipairs(spells.order) do
  script.on_event("arcane-engineering-" .. name, function(event)
    cast(game.get_player(event.player_index), name)
  end)
end

script.on_event("arcane-engineering-tree", function(event)
  local player = game.get_player(event.player_index)
  interface.toggle_tree(player, player_state(player))
end)

script.on_event(defines.events.on_gui_closed, function(event)
  if event.element and event.element.valid and event.element.name == interface.tree_name then
    interface.close_tree(game.get_player(event.player_index))
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  local element = event.element
  if event.button ~= defines.mouse_button_type.left or not element.valid then
    return
  end
  local player = game.get_player(event.player_index)
  local parent = element.parent
  if parent == player.gui.top[interface.hud_name] then
    if element.name == "tree" then
      interface.toggle_tree(player, player_state(player))
    elseif spells[element.name] then
      cast(player, element.name)
    end
    return
  end

  local frame = player.gui.screen[interface.tree_name]
  if not frame then
    return
  end
  if parent == frame and element.name == "close" then
    interface.close_tree(player)
  elseif parent == frame.grid then
    local state = player_state(player)
    if skills.learn(state, element.tags.arcane_skill) then
      sync_character_bonuses(player, state)
      refresh(player, state)
    end
  end
end)
