local relocation = require("relocation")
local panel = {}
local window = "arcane_pack"
local grip = "arcane_pack_grip"
local corner = 24

local function settings(p)
  storage.pack_settings = storage.pack_settings or {}
  local s = storage.pack_settings[p.index]
  if not s then
    s = {width=440, height=360, opacity=3, item="coal"}
    storage.pack_settings[p.index] = s
  end
  return s
end

local function layout(p)
  local f, g = p.gui.screen[window], p.gui.screen[grip]
  local s = settings(p)
  f.style = "arcane_pack_bg_" .. s.opacity
  f.style.width = s.width
  f.style.height = s.height
  local pos, scale, display = f.location, p.display_scale, p.display_resolution
  local x = math.max(0, math.min(pos.x, display.width - math.ceil(s.width * scale)))
  local y = math.max(0, math.min(pos.y, display.height - math.ceil(s.height * scale)))
  if x ~= pos.x or y ~= pos.y then
    f.location = {x, y}
    pos = f.location
  end
  s.position = pos
  if f.dimensions then
    f.dimensions.pack_width.slider_value=s.width
    f.dimensions.pack_height.slider_value=s.height
  end
  g.location = {pos.x + math.floor((s.width-corner-2)*scale), pos.y + math.floor((s.height-corner-2)*scale)}
  g.bring_to_front()
end

function panel.refresh(p)
  local f = p.gui.screen[window]
  if not f then return end
  local grid = f.slots.pack_grid
  local columns = math.max(1, math.floor((settings(p).width - 48) / 42))
  if grid and (grid.column_count ~= columns or not grid.tags.indexed_slots) then
    grid.destroy()
    grid = nil
  end
  if not grid then
    grid = f.slots.add{type="table", name="pack_grid", column_count=columns, tags={indexed_slots=true}}
    grid.style.horizontal_spacing = 2
    grid.style.vertical_spacing = 2
  end
  local inv = p.get_main_inventory()
  local count = inv and #inv or 0
  local buttons = grid.children
  for i=#buttons,count+1,-1 do buttons[i].destroy() end
  for i=1,count do
    local button = buttons[i] or grid.add{type="sprite-button", style="slot_button", tags={pack_slot=i}}
    local stack = inv[i]
    local item = stack.valid_for_read and stack.name or nil
    local quality = item and stack.quality.name
    local tags = button.tags
    if tags.item ~= item or tags.quality ~= quality or not buttons[i] then
      button.tags = {pack_slot=i, item=item, quality=quality}
      button.sprite = item and "item/"..item or nil
      button.tooltip = item and {"",stack.prototype.localised_name," · ",stack.quality.localised_name}
        or {"pack.empty-slot"}
    end
    local quantity = item and stack.count
    if button.number ~= quantity then button.number = quantity end
  end
end

local function update_peers(p)
  local f = p.gui.screen[window]
  if not f then return end
  local dropdown = f.pack_peer
  local s = settings(p)
  local previous = s.peers and s.peers[dropdown.selected_index]
  local names, ids={{"pack.self"}},{}
  for _,friend in pairs(game.connected_players) do
    if friend~=p and friend.force==p.force then
      names[#names+1]=friend.name
      ids[#names]=friend.index
    end
  end
  local selection = 1
  if previous then
    selection = 0
    for position, id in pairs(ids) do
      if id == previous then selection = position end
    end
  elseif dropdown.selected_index == 0 and s.peers then
    selection = 0
  end
  dropdown.items = names
  dropdown.selected_index = selection
  s.peers=ids
end

function panel.refresh_peers()
  for _, player in pairs(game.connected_players) do update_peers(player) end
end

function panel.toggle(p)
  local screen=p.gui.screen
  if screen[window] then
    screen[window].destroy()
    screen[grip].destroy()
    return
  end
  local s=settings(p)
  s.peers=nil
  local f=screen.add{type="frame",name=window,direction="vertical"}
  local title=f.add{type="flow",direction="horizontal"}
  title.style.horizontally_stretchable=true
  local heading=title.add{type="label",caption={"pack.title"},style="frame_title"}
  heading.drag_target=f
  local space=title.add{type="empty-widget",style="draggable_space_header"}
  space.style.horizontally_stretchable=true
  space.drag_target=f
  title.add{type="sprite-button",style="frame_action_button",sprite="utility/close",tags={pack_action="close"}}
  local row=f.add{type="flow",direction="horizontal"}
  row.add{type="label",caption={"pack.quick"}}
  row.add{type="choose-elem-button",name="pack_item",elem_type="item"}.elem_value=s.item
  row.add{type="button",caption={"pack.move"},tags={pack_action="move"}}
  local opts=f.add{type="flow",direction="horizontal"}
  opts.add{type="label",caption={"pack.opacity"}}
  opts.add{type="slider",name="pack_opacity",minimum_value=1,maximum_value=4,value=s.opacity,
    value_step=1,discrete_values=true}
  local dimensions=f.add{type="flow",name="dimensions",direction="horizontal"}
  for _,axis in ipairs({"width","height"}) do
    dimensions.add{type="label",caption={"pack."..axis}}
    local slider=dimensions.add{type="slider",name="pack_"..axis,
      minimum_value=axis=="width" and 360 or 240,maximum_value=axis=="width" and 900 or 750,
      value=s[axis],value_step=1,discrete_values=true}
    slider.style.width=78
  end
  f.add{type="drop-down",name="pack_peer"}.style.horizontally_stretchable=true
  update_peers(p)
  local slots=f.add{type="scroll-pane",name="slots"}
  slots.style.vertically_stretchable=true
  slots.style.horizontally_stretchable=true
  slots.vertical_scroll_policy="always"
  slots.horizontal_scroll_policy="never"
  local footer=f.add{type="empty-widget",name="pack_corner_space"}
  footer.style.height=corner
  local g=screen.add{type="frame",name=grip}
  g.style.padding=0
  g.style.size={corner,corner}
  local handle=g.add{type="label",caption="◢",tooltip={"pack.resize"}}
  handle.style.size={corner,corner}
  handle.style.horizontal_align="center"
  handle.drag_target=g
  f.location=s.position or {30,120}
  layout(p)
  panel.refresh(p)
end

local function transfer(stack, inv)
  local before=stack.count
  for i=1,#inv do
    if not stack.valid_for_read then break end
    if inv[i].can_set_stack(stack) then inv[i].transfer_stack(stack) end
  end
  return before-(stack.valid_for_read and stack.count or 0)
end

function panel.quick(p)
  local e=p.selected
  local bag=p.get_main_inventory()
  if not (bag and p.character and e and e.force==p.force and p.can_reach_entity(e)) then return end
  local name=settings(p).item
  if not name then return end
  local stack=bag.find_item_stack(name)
  if not stack then return end
  local inv=e.get_fuel_inventory()
  if not inv or not inv.can_insert(stack) then
    if e.type=="furnace" or e.type=="assembling-machine" then inv=e.get_inventory(defines.inventory.crafter_input or (e.type=="furnace" and defines.inventory.furnace_source or defines.inventory.assembling_machine_input))
    elseif e.type=="container" or e.type=="logistic-container" then inv=e.get_inventory(defines.inventory.chest)
    else return end
  end
  if inv and inv.can_insert(stack) then transfer(stack,inv) end
end

local function exchange_with_cursor(p, slot, index)
  local cursor = p.cursor_stack
  if not cursor then return end
  if not cursor.valid_for_read then
    if slot.valid_for_read and p.clear_cursor() and cursor.swap_stack(slot) and p.character then
      p.hand_location = {inventory=defines.inventory.character_main, slot=index}
    end
    return
  end
  if cursor.prototype.has_flag("only-in-cursor") then return end
  local origin = p.hand_location
  if origin and origin.inventory == defines.inventory.character_main and origin.slot == index then
    p.clear_cursor()
  elseif slot.can_set_stack(cursor) then
    if slot.valid_for_read and slot.name == cursor.name and slot.quality == cursor.quality then
      slot.transfer_stack(cursor)
    elseif cursor.swap_stack(slot) then
      p.hand_location = nil
    end
  end
end

function panel.click(p,el)
  local a=el.tags.pack_action
  if a=="close" then panel.toggle(p)
  elseif a=="move" then
    relocation.toggle(p)
  elseif el.tags.pack_slot then
    local f=p.gui.screen[window]
    local inv=p.get_main_inventory()
    if not inv or not f then return end
    local tags = el.tags
    local selection = f.pack_peer.selected_index
    if tags.pack_slot > #inv or selection == 0 then return end
    local stack = inv[tags.pack_slot]
    local item = stack.valid_for_read and stack.name or nil
    if item ~= tags.item or (item and stack.quality.name ~= tags.quality) then
      panel.refresh(p)
      return
    end
    if selection == 1 then
      exchange_with_cursor(p, stack, tags.pack_slot)
      panel.refresh(p)
      return
    end
    local idx = settings(p).peers[selection]
    if not idx or not item then return end
    local peer=game.get_player(idx)
    if not (p.character and peer and peer.connected and peer.character and peer.force==p.force
      and peer.character.surface==p.character.surface and p.can_reach_entity(peer.character)) then
      p.print({"pack.far"})
      return
    end
    local recipient_inventory = peer.get_main_inventory()
    if not recipient_inventory then return end
    local moved=transfer(stack,recipient_inventory)
    panel.refresh(p)
    panel.refresh(peer)
    p.print({"pack.sent",moved,peer.name})
  end
end

script.on_event(defines.events.on_gui_location_changed,function(e)
  local p=game.get_player(e.player_index)
  local el=e.element
  local s=settings(p)
  if el.name==window then layout(p)
  elseif el.name==grip then
    local pos=p.gui.screen[window].location
    s.width=math.max(360,math.min(900,math.floor((el.location.x-pos.x)/p.display_scale+corner+2+0.5)))
    s.height=math.max(240,math.min(750,math.floor((el.location.y-pos.y)/p.display_scale+corner+2+0.5)))
    layout(p)
    panel.refresh(p)
  end
end)
script.on_event(defines.events.on_gui_value_changed,function(e)
  if e.element.name=="pack_width" or e.element.name=="pack_height" then
    local p=game.get_player(e.player_index)
    settings(p)[e.element.name:sub(6)]=e.element.slider_value
    layout(p)
    panel.refresh(p)
  elseif e.element.name=="pack_opacity" then
    local p=game.get_player(e.player_index)
    settings(p).opacity=e.element.slider_value
    layout(p)
  end
end)
script.on_event(defines.events.on_gui_elem_changed,function(e)
  if e.element.name=="pack_item" then settings(game.get_player(e.player_index)).item=e.element.elem_value end
end)
script.on_event(defines.events.on_player_main_inventory_changed,function(e)
  panel.refresh(game.get_player(e.player_index))
end)
function panel.focus_grip(p, element)
  while element and element.name ~= window do element=element.parent end
  if element then p.gui.screen[grip].bring_to_front() end
end
-- The resize handle has its own draggable screen element.
-- Restore its layer when the game raises the inventory without a Lua click event.
script.on_nth_tick(10, function()
  for _, player in pairs(game.connected_players) do
    local handle = player.gui.screen[grip]
    if handle then
      if not player.opened then handle.bring_to_front() end
      panel.refresh(player)
    end
  end
end)

script.on_event({defines.events.on_player_display_resolution_changed, defines.events.on_player_display_scale_changed},
  function(event)
    local player = game.get_player(event.player_index)
    if player.gui.screen[window] then layout(player) end
    if panel.display_changed then panel.display_changed(player) end
  end)

return panel
