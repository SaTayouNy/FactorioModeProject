local nearby = {window = "arcane_nearby_crafting"}
local radius = 6
local storage_types = {"container", "logistic-container", "linked-container", "cargo-wagon"}

local function permitted(player, action)
  return player.controller_type == defines.controllers.character and player.character
    and (not player.permission_group or player.permission_group.allows_action(action))
end

local function distance_squared(left, right)
  return (left.x - right.x)^2 + (left.y - right.y)^2
end

local function inventories(player)
  local position = player.character.position
  local candidates = player.character.surface.find_entities_filtered{
    position = position, radius = radius, force = player.force, type = storage_types,
  }
  local stores = {}
  for _, entity in ipairs(candidates) do
    local distance = distance_squared(entity.position, position)
    if distance <= radius^2 and entity.operable and player.can_reach_entity(entity)
      and (entity.type ~= "cargo-wagon" or entity.speed == 0) then
      stores[#stores + 1] = {entity = entity, distance = distance}
    end
  end
  table.sort(stores, function(left, right)
    if left.distance ~= right.distance then return left.distance < right.distance end
    return left.entity.unit_number < right.entity.unit_number
  end)
  local result = {}
  for _, store in ipairs(stores) do
    local entity = store.entity
    local inventory = entity.get_inventory(entity.type == "cargo-wagon"
      and defines.inventory.cargo_wagon or defines.inventory.chest)
    if inventory then
      local duplicate = false
      for _, entry in ipairs(result) do
        if entry.inventory == inventory then duplicate = true break end
      end
      if not duplicate then result[#result + 1] = {inventory = inventory, entity = entity} end
    end
  end
  return result
end

local function reserve(stores, name, quality, count, plan)
  for _, store in ipairs(stores) do
    local amount = math.min(count, store.inventory.get_item_count{name = name, quality = quality})
    if amount > 0 then
      plan[#plan + 1] = {
        store = store, stack = {name = name, quality = quality, count = amount},
      }
      count = count - amount
      if count == 0 then return true end
    end
  end
  return count == 0
end

local function return_to_store(entry, count)
  if count == 0 then return end
  local stack = {name = entry.stack.name, quality = entry.stack.quality, count = count}
  local store = entry.store
  stack.count = count - store.inventory.insert(stack)
  if stack.count > 0 then
    store.entity.surface.spill_item_stack{position = store.entity.position, stack = stack}
  end
end

local function craft(player, recipe_name)
  if not permitted(player, defines.input_action.craft) then return end
  local recipe = recipe_name and player.force.recipes[recipe_name]
  local bag = player.get_main_inventory()
  if not recipe or not recipe.enabled or recipe.hidden or not bag then
    player.print({"arcane-nearby.recipe-unavailable"})
    return
  end
  if player.get_craftable_count(recipe) > 0 then
    player.begin_crafting{recipe = recipe, count = 1}
    return
  end

  local needed, names = {}, {}
  for _, ingredient in ipairs(recipe.ingredients) do
    if ingredient.type ~= "item" then
      player.print({"arcane-nearby.recipe-unavailable"})
      return
    end
    if not needed[ingredient.name] then names[#names + 1] = ingredient.name end
    needed[ingredient.name] = (needed[ingredient.name] or 0) + ingredient.amount
  end

  local stores, plan = inventories(player), {}
  for _, name in ipairs(names) do
    local missing = needed[name] - bag.get_item_count{name = name, quality = "normal"}
    if missing > 0 and not reserve(stores, name, "normal", missing, plan) then
      player.print({"arcane-nearby.missing", prototypes.item[name].localised_name})
      return
    end
  end

  local complete = true
  for _, entry in ipairs(plan) do
    local removed = entry.store.inventory.remove(entry.stack)
    local stack = {name = entry.stack.name, quality = entry.stack.quality, count = removed}
    entry.staged = removed > 0 and bag.insert(stack) or 0
    return_to_store(entry, removed - entry.staged)
    if entry.staged ~= entry.stack.count then
      complete = false
      break
    end
  end
  if complete and player.begin_crafting{recipe = recipe, count = 1, silent = true} == 1 then return end
  for _, entry in ipairs(plan) do
    if entry.staged and entry.staged > 0 then
      local returned = bag.remove{name = entry.stack.name, quality = entry.stack.quality, count = entry.staged}
      return_to_store(entry, returned)
    end
  end
  player.print({"arcane-nearby.craft-failed"})
end

local function build(player, cursor_position)
  if not permitted(player, defines.input_action.build) then return end
  if cursor_position then player.update_selected_entity(cursor_position) end
  local ghost = player.selected
  if not ghost or ghost.type ~= "entity-ghost" or ghost.force ~= player.force
    or not player.can_reach_entity(ghost) then
    player.print({"arcane-nearby.select-ghost"})
    return
  end
  local stores = inventories(player)
  local quality = ghost.quality.name
  for _, item in ipairs(ghost.ghost_prototype.items_to_place_this or {}) do
    local plan = {}
    if reserve(stores, item.name, quality, item.count, plan) then
      local surface, position = ghost.surface, ghost.position
      local complete = true
      for _, entry in ipairs(plan) do
        entry.removed = entry.store.inventory.remove(entry.stack)
        if entry.removed ~= entry.stack.count then
          complete = false
          break
        end
      end
      if complete then
        local overflow = game.create_inventory(100)
        local _, entity = ghost.revive{raise_revive = true, overflow = overflow}
        for index = 1, #overflow do
          local stack = overflow[index]
          if stack.valid_for_read then surface.spill_item_stack{position = position, stack = stack} end
        end
        overflow.destroy()
        if entity then
          nearby.on_built(player, entity)
          return
        end
      end
      for _, entry in ipairs(plan) do return_to_store(entry, entry.removed or 0) end
      player.print({"arcane-nearby.build-failed"})
      return
    end
  end
  player.print({"arcane-nearby.no-building-item"})
end

function nearby.close(player)
  local frame = player.gui.screen[nearby.window]
  if frame then frame.destroy() end
end

local function toggle(player)
  local screen = player.gui.screen
  if screen[nearby.window] then
    nearby.close(player)
    return
  end
  if not permitted(player, defines.input_action.craft) then return end
  local frame = screen.add{
    type = "frame", name = nearby.window, direction = "vertical",
    caption = {"arcane-nearby.title"},
  }
  frame.add{type = "label", caption = {"arcane-nearby.radius", radius}}
  local row = frame.add{type = "flow", name = "actions", direction = "horizontal"}
  row.add{type = "choose-elem-button", name = "recipe", elem_type = "recipe",
    tooltip = {"arcane-nearby.choose"}}
  row.add{type = "button", caption = {"arcane-nearby.craft"}, tags = {arcane_nearby = "craft"}}
  row.add{type = "button", caption = {"arcane-nearby.close"}, tags = {arcane_nearby = "close"}}
  frame.auto_center = true
  player.opened = frame
end

function nearby.click(player, element)
  if element.tags.arcane_nearby == "close" then
    nearby.close(player)
  else
    local frame = player.gui.screen[nearby.window]
    if frame then craft(player, frame.actions.recipe.elem_value) end
  end
end

script.on_event("arcane-nearby-crafting", function(event)
  toggle(game.get_player(event.player_index))
end)

script.on_event("arcane-nearby-build", function(event)
  local player = game.get_player(event.player_index)
  if not player.opened then build(player, event.cursor_position) end
end)

return nearby
