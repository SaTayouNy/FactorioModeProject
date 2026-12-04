local relocation = require("relocation")
local pack = require("pack")
local minimap = require("minimap")
local skills = require("skills")
local spells = require("spells")
local interface = require("interface")
local bonuses = require("bonuses")
local nearby = require("nearby-materials")
require("supply")
local hoverboard = require("hoverboard")
local journal = require("journal")
local drone = require("drone")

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
  if not state.discoveries then
    state.discoveries = {}
    state.mined = 0
    state.points = state.points + 2
  end
  if not state.level then
    local earned = state.points - 4
    for id in pairs(state.learned) do
      earned = earned + skills.nodes[id].cost
    end
    state.level = 1 + math.max(0, earned)
    state.stats = nil
  end
  if not state.stats or not state.stats.team then
    state.stats = skills.stats(state.learned, state.level)
  end
  return state
end

local function progress(player,id,count)
  local state=player_state(player)
  journal.record(player,state,id,count or 1)
  local tree=player.gui.screen[interface.tree_name]
  if tree and tree.navigation.branch_selector.selected_index==#skills.branches+1 then interface.refresh_tree(player,state) end
end

local function restore(state, amount)
  state.mana=math.min(state.stats.max_mana,state.mana+(amount or 0))
end

hoverboard.on_boost=function(player) progress(player,"boost") end

pack.display_changed=function(player)
  local frame=player.gui.screen[interface.tree_name]
  if frame then
    interface.fit(player,frame)
    interface.refresh_tree(player,player_state(player))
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

  player.play_sound{path = "arcane-cast-" .. name}
  state.mana = state.mana - cost
  if name=="mend" then restore(state,state.stats.mend_refund) end
  if name=="resonance" then
    local scan=storage.resonance_scans[player.index]
    if scan.total>0 then restore(state,state.stats.scan_refund) end
    progress(player,"scan")
  elseif name=="repair" or name=="survey" or name=="gather" then progress(player,name) end
  if spell.cooldown then
    state.cooldown_durations = state.cooldown_durations or {}
    state.cooldown_durations[name] = spell.cooldown(state.stats)
    state.cooldowns[name] = game.tick + state.cooldown_durations[name]
  end
  interface.refresh_hud(player, state, game.tick)
end

local function initialize()
  storage.players = storage.players or {}
  storage.research_awards = storage.research_awards or {}
  storage.team_bonuses = storage.team_bonuses or {}
  for _, player in pairs(game.players) do
    local state = player_state(player)
    state.stats = skills.stats(state.learned, state.level)
    local refund=skills.refund_retired(state)
    if refund>0 then
      state.stats=skills.stats(state.learned,state.level)
      player.print({"atlas.refund",refund})
    end
    skills.add_xp(state, 0)
    state.mana = math.min(state.mana, state.stats.max_mana)
    bonuses.sync_character(player, state)
    interface.close_tree(player)
    refresh(player, state)
  end
  for _, force in pairs(game.forces) do
    bonuses.sync_team(force)
  end
end

script.on_init(initialize)
script.on_configuration_changed(function()
  initialize()
  for _, p in pairs(game.players) do
    minimap.upgrade(p)
    if p.gui.screen.arcane_pack and not p.gui.screen.arcane_pack.pack_corner_space then
      pack.toggle(p)
      pack.toggle(p)
    else
      pack.refresh(p)
    end
  end
end)

script.on_event({defines.events.on_player_joined_game, defines.events.on_player_respawned,
  defines.events.on_player_controller_changed}, function(event)
  if event.name == defines.events.on_player_joined_game then pack.refresh_peers() end
  local player = game.get_player(event.player_index)
  local state = player_state(player)
  bonuses.sync_character(player, state)
  refresh(player, state)
end)

script.on_event(defines.events.on_player_left_game, pack.refresh_peers)

script.on_event(defines.events.on_player_removed, function(event)
  drone.remove(event.player_index)
  relocation.remove_player(event.player_index)
  minimap.remove_player(event.player_index)
  if storage.pack_settings then storage.pack_settings[event.player_index] = nil end
  local state = storage.players[event.player_index]
  if state then
    bonuses.remove_character(state)
    storage.players[event.player_index] = nil
    for _, force in pairs(game.forces) do
      bonuses.sync_team(force)
    end
  end
end)

script.on_event(defines.events.on_player_changed_force, function(event)
  pack.refresh_peers()
  local player = game.get_player(event.player_index)
  bonuses.sync_team(event.force)
  bonuses.sync_team(player.force)
end)

script.on_event(defines.events.on_technology_effects_reset, function(event)
  storage.team_bonuses[event.force.index] = nil
  bonuses.sync_team(event.force)
end)

script.on_event(defines.events.on_forces_merging, function(event)
  bonuses.clear_team(event.source)
  bonuses.clear_team(event.destination)
end)

script.on_event(defines.events.on_forces_merged, function(event)
  pack.refresh_peers()
  local destination = event.destination
  local previous_awards = storage.research_awards[event.source_index]
  if previous_awards then
    local awards = storage.research_awards[destination.index] or {}
    for name in pairs(previous_awards) do
      awards[name] = true
    end
    storage.research_awards[destination.index] = awards
  end
  storage.research_awards[event.source_index] = nil
  storage.team_bonuses[event.source_index] = nil
  bonuses.sync_team(destination)
end)

script.on_nth_tick(60, function()
  for _, player in pairs(game.connected_players) do
    local state = player_state(player)
    bonuses.sync_character(player, state)
    if player.character then
      state.mana = math.min(state.stats.max_mana, state.mana + state.stats.regen)
    end
    interface.refresh_hud(player, state, game.tick)
  end
end)

-- The icon fill follows simulation time equally on every multiplayer peer.
script.on_nth_tick(6, function()
  for _,player in pairs(game.connected_players) do
    local state=storage.players[player.index]
    if state then interface.update_cooldowns(player,state,game.tick) end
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
      restore(state,state.stats.kill_mana)
      progress(player,"hunt")
      skills.add_xp(state, amount)
      refresh(player, state)
    end
  end
end, {{filter = "type", type = "unit"}, {filter = "type", type = "turret"}, {filter = "type", type = "unit-spawner"}})

local function grant_xp(player, amount)
  local state = player_state(player)
  skills.add_xp(state, amount)
  refresh(player, state)
end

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
    local state=player_state(player)
    if state.stats.research_charge then restore(state,state.stats.max_mana) end
    progress(player,"research")
    grant_xp(player, 40 + (player_state(player).stats.research_xp or 0))
  end
end)

local function award_discovery(player, kind, name, amount)
  local discoveries = player_state(player).discoveries
  discoveries[kind] = discoveries[kind] or {}
  if not discoveries[kind][name] then
    discoveries[kind][name] = true

    grant_xp(player, amount)
  end
end

script.on_event(defines.events.on_player_crafted_item, function(event)
  local player = game.get_player(event.player_index)
  local state=player_state(player)
  restore(state,state.stats.craft_mana)
  progress(player,"craft",event.item_stack.count)
  award_discovery(player, "recipes", event.recipe.name, 4)
end)

function nearby.on_built(player, entity)
  if entity.valid and entity.type ~= "entity-ghost" and entity.type ~= "tile-ghost" and entity.force == player.force then
    local state=player_state(player)
    state.atlas_buildings=state.atlas_buildings or {}
    if not state.atlas_buildings[entity.name] then
      state.atlas_buildings[entity.name]=true
      progress(player,"build")
    end
    award_discovery(player, "buildings", entity.name, 8)
  end
end

script.on_event(defines.events.on_built_entity, function(event)
  nearby.on_built(game.get_player(event.player_index), event.entity)
end)

local resource_products
local function is_resource_product(name)
  if not resource_products then
    resource_products = {}
    for _, resource in pairs(prototypes.get_entity_filtered{{filter = "type", type = "resource"}}) do
      for _, product in ipairs(resource.mineable_properties.products or {}) do
        if product.type == "item" then
          resource_products[product.name] = true
        end
      end
    end
  end
  return resource_products[name]
end

script.on_event(defines.events.on_player_mined_item, function(event)
  local stack = event.item_stack
  if not is_resource_product(stack.name) then
    return
  end

  local player = game.get_player(event.player_index)
  local state = player_state(player)
  award_discovery(player, "resources", stack.name, 12)
  progress(player,"ore",stack.count)
  state.mined = state.mined + stack.count
  local batches = math.floor(state.mined / 20)
  if batches > 0 then
    state.mined = state.mined % 20
    restore(state,(state.stats.ore_mana or 0)*batches)
    grant_xp(player, 5 * batches)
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
  if not event.element or not event.element.valid then return end
  local player = game.get_player(event.player_index)
  if event.element.name == interface.tree_name then
    interface.close_tree(player)
  elseif event.element.name == nearby.window then
    nearby.close(player)
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  local element = event.element
  if event.button ~= defines.mouse_button_type.left or not element.valid then
    return
  end
  local player = game.get_player(event.player_index)
  if element.tags.arcane_nearby then
    nearby.click(player, element)
    return
  end
  local minimap_action = element.tags.arcane_minimap_action
  if minimap_action then
    minimap.click(player,minimap_action)
    return
  end
  if element.tags.atlas_sector then
    local tree=player.gui.screen[interface.tree_name]
    tree.navigation.branch_selector.selected_index=element.tags.atlas_sector
    interface.refresh_tree(player,player_state(player))
    return
  end
  if element.tags.atlas_journal then
    local tree=player.gui.screen[interface.tree_name]
    tree.navigation.branch_selector.selected_index=#skills.branches+1
    interface.refresh_tree(player,player_state(player))
    return
  end
  pack.focus_grip(player, element)
  if element.tags.pack_action or element.tags.pack_slot then
    pack.click(player,element)
    return
  end
  if element.tags.pack_reset then
    local state=player_state(player)
    if element.tags.pack_reset=="ask" then
      element.caption={"pack.confirm"}
      element.tags={pack_reset="confirm"}
    else
      for id in pairs(state.learned) do state.points=state.points+skills.nodes[id].cost end
      state.learned={}
      state.stats=skills.stats(state.learned,state.level)
      state.mana=math.min(state.mana,state.stats.max_mana)
      bonuses.sync_character(player,state)
      bonuses.sync_team(player.force)
      refresh(player,state)
      element.caption={"pack.reset"}
      element.tags={pack_reset="ask"}
    end
    return
  end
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
  if element.tags.atlas_close then
    interface.close_tree(player)

  elseif element.tags.arcane_skill then
    local state = player_state(player)
    if skills.learn(state, element.tags.arcane_skill) then
      bonuses.sync_character(player, state)
      local node = skills.nodes[element.tags.arcane_skill]
      if node.atlas and (node.choices or node.ends) then player.play_sound{path="ae-atlas-oath"} end
      if node.team or (node.effect and node.effect.team) then
        bonuses.sync_team(player.force)
      end
      refresh(player, state)
    end
  end
end)

script.on_event(defines.events.on_gui_selection_state_changed, function(event)
  local player = game.get_player(event.player_index)
  local frame = player.gui.screen[interface.tree_name]
  if frame and event.element == frame.navigation.branch_selector then
    interface.show_branch(frame, player_state(player))
  end
end)

script.on_event("arcane-pack-window",function(e) pack.toggle(game.get_player(e.player_index)) end)
script.on_event("arcane-pack-quick",function(e) pack.quick(game.get_player(e.player_index)) end)






script.on_nth_tick(4, require("resonance").advance)
script.on_event("arcane-drone-link", function(event) drone.toggle(game.get_player(event.player_index)) end)
script.on_event("arcane-drone-steer", function(event) drone.aim(game.get_player(event.player_index),event.cursor_position,false) end)
script.on_event("arcane-drone-attack", function(event)
  if not event.in_gui then drone.aim(game.get_player(event.player_index),event.cursor_position,true) end
end)
script.on_nth_tick(2, drone.tick)
script.on_event(defines.events.on_lua_shortcut,function(event)
  local player=game.get_player(event.player_index)
  if event.prototype_name=="arcane-drone-link" then
    drone.toggle(player)
  elseif event.prototype_name=="arcane-minimap-toggle" then
    minimap.toggle(player)
  end
end)
for direction,vector in pairs({up={0,-1},right={1,0},down={0,1},left={-1,0}}) do
  script.on_event("arcane-drone-move-"..direction,function(event)
    drone.nudge(game.get_player(event.player_index),vector)
  end)
end
