local supply = {}

local function ingredient_names(recipe)
  local names = {}
  for _, ingredient in pairs(recipe.ingredients) do
    if ingredient.type == "item" then names[ingredient.name] = true end
  end
  return names
end

local function inputs(entity)
  local destinations = {}
  if entity.type == "assembling-machine" or entity.type == "rocket-silo" or entity.type == "furnace" then
    local recipe, quality = entity.get_recipe()
    local inventory = entity.get_inventory(entity.type == "furnace" and defines.inventory.furnace_source
      or defines.inventory.assembling_machine_input)
    if inventory then
      local names = recipe and ingredient_names(recipe)
      if not recipe and entity.type == "furnace" then
        names = {}
        local categories = entity.prototype.crafting_categories
        for _, candidate in pairs(entity.force.recipes) do
          if candidate.enabled and categories[candidate.category] then
            for name in pairs(ingredient_names(candidate)) do names[name] = true end
          end
        end
      end
      if names then
        destinations[#destinations + 1] = {inventory=inventory, names=names,
          quality=quality and quality.name, one_kind=entity.type == "furnace"}
      end
    end
  elseif entity.type == "lab" then
    local names = {}
    for _, name in pairs(entity.prototype.lab_inputs) do names[name] = true end
    destinations[#destinations + 1] = {inventory=entity.get_inventory(defines.inventory.lab_input), names=names}
  elseif entity.type == "ammo-turret" or entity.type == "artillery-turret" then
    local index = entity.type == "ammo-turret" and defines.inventory.turret_ammo or defines.inventory.artillery_turret_ammo
    destinations[#destinations + 1] = {inventory=entity.get_inventory(index), one_kind=true}
  end
  local fuel = entity.get_fuel_inventory()
  if fuel then destinations[#destinations + 1] = {inventory=fuel, one_kind=true} end
  return destinations
end

local function transfer(source, inventory, limit)
  local before = source.count
  for slot = 1, #inventory do
    if not source.valid_for_read then break end
    local moved = before - source.count
    if moved >= limit then break end
    if inventory[slot].can_set_stack(source) then inventory[slot].transfer_stack(source, limit - moved) end
  end
  return before - (source.valid_for_read and source.count or 0)
end

function supply.fill(player, full)
  if player.controller_type ~= defines.controllers.character
    or (player.permission_group and not player.permission_group.allows_action(defines.input_action.fast_entity_transfer)) then
    return
  end
  local entity = player.selected
  local bag = player.get_main_inventory()
  if not (player.character and bag and entity and entity.valid and entity.force == player.force
    and player.can_reach_entity(entity)) then
    player.print({"arcane-supply.select"})
    return
  end
  local moved = 0
  for _, destination in ipairs(inputs(entity)) do
    local inventory = destination.inventory
    local supplied = {}
    local chosen_name, chosen_quality
    for slot = 1, #bag do
      local stack = bag[slot]
      if stack.valid_for_read and (not destination.names or destination.names[stack.name])
        and (not destination.quality or destination.quality == stack.quality.name)
        and (not chosen_name or (chosen_name == stack.name and chosen_quality == stack.quality.name))
        and (full or not supplied[stack.name]) and inventory.can_insert(stack) then
        local name, quality = stack.name, stack.quality.name
        -- Native splitting preserves quality, partial ammo, durability and spoilage.
        local count = transfer(stack, inventory, full and stack.count or 1)
        moved = moved + count
        if count > 0 then
          supplied[name] = true
          if destination.one_kind then chosen_name, chosen_quality = name, quality end
        end
      end
    end
  end
  if moved == 0 then
    player.print({"arcane-supply.empty"})
  else
    player.create_local_flying_text{text={"arcane-supply.moved", moved}, position=entity.position}
  end
end

script.on_event("arcane-supply-one", function(event)
  supply.fill(game.get_player(event.player_index), false)
end)
script.on_event("arcane-supply-all", function(event)
  supply.fill(game.get_player(event.player_index), true)
end)

return supply
