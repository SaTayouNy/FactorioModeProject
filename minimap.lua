local minimap = {}
local panel_name = "arcane_minimap"
local toggle_name = "arcane-minimap-toggle"
local chart_size = 240
local frame_padding = 4
local panel_width = chart_size + frame_padding * 2
local right_margin = 8
local controls_height = 40
local default_level = 4
local zoom_levels = {0.2, 0.32, 0.5, 0.75, 1, 1.5, 2.25, 3}

local function update_view(player, panel)
  local map = panel.chart
  if map.force ~= player.force.name then map.force = player.force.name end
  if map.surface_index ~= player.surface_index then map.surface_index = player.surface_index end
  -- Entity tracking is interpolated by the engine, including while riding vehicles.
  -- Updating position periodically makes the map visibly jump between ticks.
  local target
  if player.controller_type ~= defines.controllers.remote then
    target = player.vehicle or player.character
  end
  if target and target.valid then
    if map.entity ~= target then map.entity = target end
  else
    if map.entity then map.entity = nil end
    local position = player.position
    if map.position.x ~= position.x or map.position.y ~= position.y then map.position = position end
  end
  local scale = player.display_scale
  local display = player.display_resolution
  -- Allow room for the native menu's two button rows and the research panel.
  local menu_bottom = player.game_view_settings.show_research_info and 164 or 96
  local available_height = math.floor(display.height/scale) - menu_bottom - controls_height - frame_padding * 2
  panel.visible = available_height >= 96
  local height = math.max(96, math.min(chart_size, available_height))
  if map.style.minimal_height ~= height then map.style.height = height end
  local x = math.max(0, display.width - math.ceil((panel_width + right_margin) * scale))
  local y = math.ceil(menu_bottom * scale)
  if panel.location.x ~= x or panel.location.y ~= y then panel.location = {x,y} end
end

local function apply_zoom(panel, level)
  panel.chart.zoom = zoom_levels[level]
  panel.controls.zoom_out.enabled = level > 1
  panel.controls.zoom_in.enabled = level < #zoom_levels
  panel.controls.zoom_reset.caption = math.floor(zoom_levels[level]/zoom_levels[default_level]*100+0.5).."%"
end

function minimap.toggle(player)
  storage.arcane_minimap = storage.arcane_minimap or {}
  local state = storage.arcane_minimap[player.index] or {level=default_level}
  storage.arcane_minimap[player.index] = state
  local panel = player.gui.screen[panel_name]
  if panel then
    panel.destroy()
    player.game_view_settings.show_minimap = state.previous_visibility ~= false
    state.previous_visibility = nil
    player.set_shortcut_toggled(toggle_name,false)
    return
  end

  panel = player.gui.screen.add{type="frame",name=panel_name,direction="vertical",tags={arcane_minimap_version=2}}
  panel.style.padding = frame_padding
  panel.style.width = panel_width
  local chart = panel.add{type="minimap",name="chart",position=player.position,
    surface_index=player.surface_index,chart_player_index=player.index,force=player.force.name}
  chart.style.size = {chart_size,chart_size}

  local controls = panel.add{type="flow",name="controls",direction="horizontal"}
  controls.style.horizontally_stretchable = true
  controls.style.horizontal_align = "right"
  local function zoom_button(name, caption, action, width)
    local button = controls.add{type="button",name=name,caption=caption,
      tooltip={"arcane-minimap."..name},tags={arcane_minimap_action=action}}
    button.style.size = {width,30}
    button.style.padding = 0
  end
  zoom_button("zoom_out","−","out",32)
  zoom_button("zoom_reset","100%","reset",62)
  zoom_button("zoom_in","+","in",32)
  controls.add{type="sprite-button",name="close",style="frame_action_button",sprite="utility/close",
    tooltip={"arcane-minimap.close"},tags={arcane_minimap_action="close"}}
  apply_zoom(panel,state.level)
  update_view(player,panel)
  state.previous_visibility = player.game_view_settings.show_minimap
  player.game_view_settings.show_minimap = false
  player.set_shortcut_toggled(toggle_name,true)
end

function minimap.click(player, action)
  local panel = player.gui.screen[panel_name]
  if not panel then return end
  if action == "close" then minimap.toggle(player); return end
  local state = storage.arcane_minimap[player.index]
  if action == "reset" then
    state.level = default_level
  else
    local delta = action == "in" and 1 or -1
    state.level = math.max(1,math.min(#zoom_levels,state.level+delta))
  end
  apply_zoom(panel,state.level)
end

function minimap.upgrade(player)
  local panel = player.gui.screen[panel_name]
  if panel and (not panel.controls or panel.tags.arcane_minimap_version ~= 2) then
    minimap.toggle(player)
    minimap.toggle(player)
  end
end

function minimap.remove_player(index)
  if storage.arcane_minimap then storage.arcane_minimap[index] = nil end
end

script.on_event(toggle_name,function(event)
  minimap.toggle(game.get_player(event.player_index))
end)

script.on_event(defines.events.on_lua_shortcut,function(event)
  if event.prototype_name == toggle_name then minimap.toggle(game.get_player(event.player_index)) end
end)

script.on_nth_tick(8,function()
  for _, player in pairs(game.connected_players) do
    local panel = player.gui.screen[panel_name]
    if panel then update_view(player,panel) end
  end
end)

script.on_event({defines.events.on_player_changed_surface, defines.events.on_player_driving_changed_state,
  defines.events.on_player_controller_changed},function(event)
  local player = game.get_player(event.player_index)
  local panel = player.gui.screen[panel_name]
  if panel then update_view(player,panel) end
end)

script.on_event(defines.events.on_player_changed_position,function(event)
  local player = game.get_player(event.player_index)
  local panel = player.gui.screen[panel_name]
  if panel and not panel.chart.entity then update_view(player,panel) end
end)

return minimap


