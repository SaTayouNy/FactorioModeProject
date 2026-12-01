local graphics = "__arcane-engineering__/graphics/hoverboard/"
local fuel_category = "arcane-hoverboard"

local function directions(file)
  return {
    filename = graphics .. file .. ".png",
    width = 128,
    height = 128,
    frame_count = 1,
    direction_count = 32,
    line_length = 8,
    scale = 0.5,
    apply_projection = false,
  }
end

local vehicle = table.deepcopy(data.raw.car.car)
vehicle.name = "arcane-hoverboard"
vehicle.icon = graphics .. "icon.png"
vehicle.minable.result = vehicle.name
vehicle.max_health = 120
vehicle.weight = 450
vehicle.consumption = "210kW"
vehicle.effectivity = 0.7
vehicle.friction = 0.0025
vehicle.rotation_speed = 0.025
vehicle.inventory_size = 0
vehicle.guns = {}
vehicle.turret_animation = nil
vehicle.resistances = nil
vehicle.working_sound = nil
vehicle.stop_trigger = nil
vehicle.track_particle_triggers = nil
vehicle.corpse = nil
vehicle.energy_source.smoke = nil
-- Keep legacy fuel stacks usable in hoverboards from older saves.
vehicle.energy_source.fuel_categories = {fuel_category, "chemical"}
vehicle.energy_source.emissions_per_minute = nil
vehicle.light = {intensity = 0.45, size = 5, color = {r = 0.1, g = 0.75, b = 1}}
local deck = directions("deck")
deck.shift = {0, -0.22}
local shadow = directions("shadow")
shadow.draw_as_shadow = true
shadow.shift = {0.24, 0.12}
vehicle.animation = {layers = {shadow, deck}}
vehicle.light_animation = directions("glow")
vehicle.light_animation.shift = deck.shift
vehicle.light_animation.blend_mode = "additive"
vehicle.light_animation.draw_as_glow = true

local item = table.deepcopy(data.raw["item-with-entity-data"].car)
item.name = vehicle.name
item.place_result = vehicle.name
item.icon = vehicle.icon
item.order = "b[personal-transport]-b[arcane-hoverboard]"
item.subgroup = "transport"

local cell = {
  type = "item",
  name = "arcane-hoverboard-cell",
  icons = {{icon = "__base__/graphics/icons/battery.png", tint = {0.2, 0.85, 1}}},
  subgroup = "intermediate-product",
  order = "b[battery]-z[hoverboard-cell]",
  stack_size = 50,
  fuel_category = fuel_category,
  fuel_value = "4MJ",
  fuel_acceleration_multiplier = 1,
  fuel_top_speed_multiplier = 1,
  fuel_emissions_multiplier = 0.1,
}

local vehicle_recipe = table.deepcopy(data.raw.recipe.car)
vehicle_recipe.name = vehicle.name
vehicle_recipe.enabled = false
vehicle_recipe.ingredients = {
  {type = "item", name = "engine-unit", amount = 8},
  {type = "item", name = "iron-plate", amount = 15},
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

local trail = table.deepcopy(data.raw["trivial-smoke"]["smoke-fast"])
trail.name = "arcane-hoverboard-trail"
trail.color = {r = 0.17, g = 0.72, b = 1, a = 0.7}
trail.duration = 24
trail.fade_in_duration = 0
trail.fade_away_duration = 20
trail.spread_duration = 20
trail.start_scale = 0.17
trail.end_scale = 0.45
trail.affected_by_wind = false

data:extend({
  {type = "fuel-category", name = fuel_category},
  vehicle, item, cell, vehicle_recipe, cell_recipe, trail,
})
data:extend({
  {type = "custom-input", name = "arcane-hoverboard-boost", key_sequence = "ALT + H"},
})
table.insert(data.raw.technology.automobilism.effects, {type = "unlock-recipe", recipe = vehicle.name})
table.insert(data.raw.technology.automobilism.effects, {type = "unlock-recipe", recipe = cell_recipe.name})
