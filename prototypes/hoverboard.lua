local vehicle = table.deepcopy(data.raw.car.car)
vehicle.name = "arcane-hoverboard"
vehicle.minable.result = vehicle.name
vehicle.max_health = 120
vehicle.weight = 4000
vehicle.consumption = "900kW"
vehicle.effectivity = 0.7
vehicle.friction = 0.006
vehicle.rotation_speed = 0.025
vehicle.inventory_size = 0
vehicle.guns = {}
vehicle.working_sound = nil
vehicle.color = {r = 0.1, g = 0.75, b = 1, a = 1}
vehicle.light = {intensity = 0.45, size = 5, color = {r = 0.1, g = 0.75, b = 1}}

local item = table.deepcopy(data.raw["item-with-entity-data"].car)
item.name = vehicle.name
item.place_result = vehicle.name
item.icons = {{icon = "__base__/graphics/icons/car.png", tint = {0.15, 0.8, 1}}}
item.icon = nil
item.order = "b[personal-transport]-b[arcane-hoverboard]"
item.subgroup = "transport"

local cell = {
  type = "item",
  name = "arcane-hoverboard-cell",
  icons = {{icon = "__base__/graphics/icons/battery.png", tint = {0.2, 0.85, 1}}},
  subgroup = "intermediate-product",
  order = "b[battery]-z[hoverboard-cell]",
  stack_size = 50,
  fuel_category = "chemical",
  fuel_value = "4MJ",
  fuel_acceleration_multiplier = 1,
  fuel_top_speed_multiplier = 1,
  fuel_emissions_multiplier = 0.1,
}

local vehicle_recipe = table.deepcopy(data.raw.recipe.car)
vehicle_recipe.name = vehicle.name
vehicle_recipe.ingredients = {
  {type = "item", name = "engine-unit", amount = 4},
  {type = "item", name = "iron-plate", amount = 10},
  {type = "item", name = "steel-plate", amount = 5},
}
vehicle_recipe.results = {{type = "item", name = vehicle.name, amount = 1}}

local cell_recipe = {
  type = "recipe",
  name = "arcane-hoverboard-cell",
  enabled = false,
  energy_required = 2,
  ingredients = {
    {type = "item", name = "iron-plate", amount = 2},
    {type = "item", name = "copper-cable", amount = 4},
    {type = "item", name = "coal", amount = 1},
  },
  results = {{type = "item", name = "arcane-hoverboard-cell", amount = 1}},
}

data:extend({vehicle, item, cell, vehicle_recipe, cell_recipe})
data:extend({
  {type = "custom-input", name = "arcane-hoverboard-boost", key_sequence = "ALT + H"},
})
table.insert(data.raw.technology.automobilism.effects, {type = "unlock-recipe", recipe = vehicle.name})
table.insert(data.raw.technology.automobilism.effects, {type = "unlock-recipe", recipe = cell_recipe.name})
