local relocation = {}
local tool = "arcane-relocator"
local projection = "arcane-move-projection"
local corner_name = "arcane-projection-corner"
local marker_name = "arcane-move-undo-marker"
local undo_tag = "arcane-move"

function relocation.cancel(index)
  local group = storage.relocations and storage.relocations[index]
  if not group then return end
  -- Remove drawings left by an in-progress selection from version 0.7.8.
  for _, drawings in pairs({group.anchor, group.preview}) do
    for _, drawing in ipairs(drawings) do
      if drawing.valid then drawing.destroy() end
    end
  end
  storage.relocations[index] = nil
end

function relocation.remove_player(index)
  relocation.cancel(index)
  local history = storage.arcane_move_history
  if not history or not history[index] then return end
  for _, record in pairs(history[index].records) do
    if record.marker.valid then record.marker.destroy() end
  end
  history[index] = nil
end

function relocation.toggle(player)
  local stack = player.cursor_stack
  if stack and stack.valid_for_read and (stack.name == tool or stack.name == projection) then
    stack.clear()
    relocation.cancel(player.index)
    return
  end
  if not player.character or not player.clear_cursor() then return end
  relocation.cancel(player.index)
  player.cursor_stack.set_stack{name=tool, count=1}
  player.print({"pack.move-start"})
end

local function set_projection(stack, group)
  stack.set_blueprint_entities(group.blueprint)
end

local function select_group(event)
  if event.item ~= tool then return end
  local player = game.get_player(event.player_index)
  relocation.cancel(player.index)
  if not player.character or player.character.surface ~= event.surface then return end

  local group = {entries={}, surface=event.surface}
  local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
  for _, entity in ipairs(event.entities) do
    if entity.force == player.force and entity.prototype.items_to_place_this and
        entity.type ~= "entity-ghost" and entity.type ~= "tile-ghost" then
      if not entity.minable or entity.has_flag("not-blueprintable") then
        player.print({"pack.move-unsupported",entity.localised_name})
        return
      end
      local box = entity.selection_box
      left = math.min(left, math.floor(box.left_top.x))
      top = math.min(top, math.floor(box.left_top.y))
      right = math.max(right, math.ceil(box.right_bottom.x))
      bottom = math.max(bottom, math.ceil(box.right_bottom.y))
      group.entries[#group.entries+1] = {entity=entity, position=entity.position}
    end
  end
  if #group.entries == 0 then player.print({"pack.move-empty"}); return end

  local blueprint = {}
  for i, entry in ipairs(group.entries) do
    local entity, position = entry.entity, entry.position
    blueprint[i] = {entity_number=i, name=entity.name,
      position={x=position.x-left,y=position.y-top}, direction=entity.direction,
      quality=entity.quality.name,
      type=entity.type=="underground-belt" and entity.belt_to_ground_type or nil}
  end
  local width, height = right-left, bottom-top
  blueprint[#blueprint+1] = {entity_number=#blueprint+1,name=corner_name,position={x=-1.5,y=-1.5}}
  blueprint[#blueprint+1] = {entity_number=#blueprint+1,name=corner_name,position={x=width+1.5,y=height+1.5}}
  group.blueprint = blueprint
  group.center = {x=left+width/2,y=top+height/2}
  storage.relocations = storage.relocations or {}
  storage.relocations[player.index] = group
  local stack = player.cursor_stack
  if stack and stack.set_stack{name=projection,count=1} then
    set_projection(stack, group)
    player.print({"pack.move-ready",#group.entries})
  else
    relocation.cancel(player.index)
  end
end

local belts = {["transport-belt"]=true, ["underground-belt"]=true, splitter=true}

local function validate_move(player, group, dx, dy)
  if not player.character or player.character.surface ~= group.surface then return "move-surface" end
  for _, entry in ipairs(group.entries) do
    local entity, pos = entry.entity, entry.position
    if not entity.valid or entity.surface ~= group.surface or entity.force ~= player.force or
        entity.position.x ~= pos.x or entity.position.y ~= pos.y or not entity.minable then
      return "move-stale"
    end
  end
  for _, entry in ipairs(group.entries) do
    local entity, pos = entry.entity, entry.position
    if not group.surface.can_place_entity{name=entity.name,position={pos.x+dx,pos.y+dy},
        direction=entity.direction,force=player.force,build_check_type=defines.build_check_type.manual} then
      return "move-blocked"
    end
  end
end

local function move_group(group, dx, dy)
  local moved, replacements = {}, {}
  for _, entry in ipairs(group.entries) do
    local entity, pos = entry.entity, entry.position
    local target = {pos.x+dx,pos.y+dy}
    local success
    if belts[entity.type] then
      local replacement = entity.clone{position=target, create_build_effect_smoke=false}
      if replacement then
        replacements[#replacements+1] = {entry=entry, target=replacement}
        success = true
      end
    elseif entity.teleport(target) then
      moved[#moved+1] = entry
      success = true
    end
    if not success then
      for _, pair in ipairs(replacements) do pair.target.destroy() end
      for i=#moved,1,-1 do moved[i].entity.teleport(moved[i].position) end
      return false
    end
  end

  local replacement_by_entity = {}
  for _, pair in ipairs(replacements) do
    replacement_by_entity[pair.entry.entity.unit_number] = pair.target
  end
  if #replacements > 0 then
    -- A later move replaces the belt again. Older undo entries still track that same belt.
    for _, history in pairs(storage.arcane_move_history or {}) do
      for _, record in pairs(history.records) do
        for _, entry in ipairs(record.group.entries) do
          if entry.entity.valid then
            entry.entity = replacement_by_entity[entry.entity.unit_number] or entry.entity
          end
        end
      end
    end
  end
  for _, pair in ipairs(replacements) do
    pair.entry.entity.destroy()
    pair.entry.entity = pair.target
  end
  for _, entry in ipairs(group.entries) do entry.position = entry.entity.position end
  return true
end

local function remember_move(player, group, dx, dy)
  local marker = group.surface.create_entity{name=marker_name, position=player.position,
    force=player.force, player=player, undo_index=0, create_build_effect_smoke=false}
  if not marker then return false end
  local undo = player.undo_redo_stack
  local head = undo.get_undo_item_count() > 0 and undo.get_undo_item(1)[1]
  if not head or not head.target or head.target.name ~= marker_name or (head.tags and head.tags[undo_tag]) then
    marker.destroy()
    return false
  end
  storage.arcane_move_history = storage.arcane_move_history or {}
  local history = storage.arcane_move_history[player.index] or {next_id=1, records={}}
  storage.arcane_move_history[player.index] = history
  local id = history.next_id
  undo.set_undo_tag(1, 1, undo_tag, id)
  history.records[id] = {group=group, dx=dx, dy=dy, marker=marker}
  history.next_id = id + 1
  local expired = history.records[id-100]
  if expired then
    if expired.marker.valid then expired.marker.destroy() end
    history.records[id-100] = nil
  end
  return true
end

local function place_group(event)
  local player = game.get_player(event.player_index)
  local stack = player.cursor_stack
  if not (stack and stack.valid_for_read and stack.name == projection) then return end
  -- Cancel the native blueprint build before performing the actual move.
  stack.clear_blueprint()
  storage.arcane_projection_pending = storage.arcane_projection_pending or {}
  storage.arcane_projection_pending[player.index] = true
  local group = storage.relocations and storage.relocations[player.index]
  if not group or not group.blueprint or event.created_by_moving then return end
  if event.direction ~= defines.direction.north or event.flip_horizontal or event.flip_vertical or event.mirror then
    player.print({"pack.move-orientation"})
    return
  end

  local dx = math.floor(event.position.x-group.center.x+0.5)
  local dy = math.floor(event.position.y-group.center.y+0.5)
  if dx == 0 and dy == 0 then return end
  local failure = validate_move(player, group, dx, dy)
  if failure then
    if failure == "move-stale" then relocation.cancel(player.index) end
    player.print({"pack."..failure})
    return
  end
  if not move_group(group, dx, dy) then player.print({"pack.move-blocked"}); return end
  relocation.cancel(player.index)
  group.blueprint, group.center = nil, nil
  if not remember_move(player, group, -dx, -dy) then player.print({"pack.move-no-undo"}) end
  player.print({"pack.move-done",#group.entries})
end

script.on_event(defines.events.on_tick, function()
  local pending = storage.arcane_projection_pending
  if not pending then return end
  storage.arcane_projection_pending = nil
  for index in pairs(pending) do
    local player = game.get_player(index)
    local stack = player and player.cursor_stack
    if stack and stack.valid_for_read and stack.name == projection then
      local group = storage.relocations and storage.relocations[index]
      if group and group.blueprint then
        set_projection(stack, group)
      else
        stack.set_stack{name=tool,count=1}
      end
    end
  end
end)

script.on_event(defines.events.on_undo_applied, function(event)
  local history = storage.arcane_move_history and storage.arcane_move_history[event.player_index]
  if not history then return end
  for _, action in ipairs(event.actions) do
    local id = action.tags and action.tags[undo_tag]
    local record = id and history.records[id]
    if record then
      history.records[id] = nil
      if record.marker.valid then record.marker.destroy() end
      local player = game.get_player(event.player_index)
      local failure = validate_move(player, record.group, record.dx, record.dy)
      if failure == "move-stale" then
        player.print({"pack.move-undo-stale"})
      elseif failure or not move_group(record.group, record.dx, record.dy) then
        remember_move(player, record.group, record.dx, record.dy)
        player.print({failure == "move-surface" and "pack.move-surface" or "pack.move-undo-blocked"})
      else
        player.print({"pack.move-undone",#record.group.entries})
      end
    end
  end
end)

script.on_event(defines.events.on_redo_applied, function(event)
  for _, action in ipairs(event.actions) do
    if action.tags and action.tags[undo_tag] and action.target then
      local surface = game.get_surface(action.surface_index)
      if surface then
        for _, ghost in ipairs(surface.find_entities_filtered{
            position=action.target.position, ghost_name=marker_name, type="entity-ghost"}) do
          ghost.destroy()
        end
      end
    end
  end
end)

script.on_event(defines.events.on_player_selected_area,select_group)
script.on_event(defines.events.on_pre_build,place_group)
script.on_event(defines.events.on_player_cursor_stack_changed,function(event)
  local stack=game.get_player(event.player_index).cursor_stack
  if not (stack and stack.valid_for_read and (stack.name==tool or stack.name==projection)) then relocation.cancel(event.player_index) end
end)
return relocation




