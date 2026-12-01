local name = "arcane-hoverboard"
local cell_name = "arcane-hoverboard-cell"
local assets = "__arcane-engineering__/graphics/hoverboard/"
local fuel_category = "arcane-hoverboard-fuel"

local function board_animation(filename, shift)
  return {
    filename = assets .. filename,
    width = 96,
    height = 96,
    frame_count = 1,
    direction_count = 64,
    line_length = 8,
    scale = 0.5,
    shift = shift,
    apply_projection = false,
  }
end

local shadow = board_animation("shadow.png", {0.2, 0.13})
shadow.draw_as_shadow = true
local glow = board_animation("glow.png", {0, -0.17})
glow.blend_mode = "additive"
glow.draw_as_glow = true

local vehicle = table.deepcopy(data.raw.car.car)
vehicle.name = name
vehicle.icon = assets .. "board-icon.png"
vehicle.minable.result = name
vehicle.max_health = 120
vehicle.weight = 350
vehicle.consumption = "180kW"
vehicle.effectivity = 0.72
vehicle.friction = 0.002
vehicle.rotation_speed = 0.027
vehicle.rotation_snap_angle = 0.007
vehicle.braking_power = "210kW"
vehicle.collision_box = {{-0.35, -0.6}, {0.35, 0.6}}
vehicle.selection_box = {{-0.5, -0.8}, {0.5, 0.65}}
-- Factorio also applies allow_passengers to the driver. The runtime keeps the second seat empty.
vehicle.allow_remote_driving = false
vehicle.inventory_size = 0
vehicle.trash_inventory_size = 0
vehicle.guns = {}
vehicle.is_military_target = false
vehicle.working_sound = nil
vehicle.open_sound = nil
vehicle.close_sound = nil
vehicle.stop_trigger = nil
vehicle.sound_no_fuel = nil
vehicle.track_particle_triggers = nil
vehicle.turret_animation = nil
vehicle.water_reflection = nil
vehicle.corpse = nil
vehicle.resistances = nil
vehicle.animation = {layers={board_animation("board.png", {0, -0.17}), shadow}}
vehicle.light_animation = glow
vehicle.darkness_to_render_light_animation = 0
vehicle.light = {intensity=0.45, size=4.5, color={r=0.12,g=0.65,b=1}}
vehicle.energy_source = {
  type = "burner",
  fuel_categories = {fuel_category},
  fuel_inventory_size = 1,
  effectivity = 1,
}

local item = table.deepcopy(data.raw["item-with-entity-data"].car)
item.name = name
item.place_result = name
item.icon = vehicle.icon
item.icons = nil
item.order = "b[personal-transport]-b[arcane-hoverboard]"

local cell = {
  type="item", name=cell_name, icon=assets .. "cell-icon.png", icon_size=64,
  subgroup="intermediate-product", order="b[battery]-z[hoverboard-cell]",
  stack_size=50, fuel_category=fuel_category, fuel_value="4MJ",
}

local vehicle_recipe = {
  type="recipe", name=name, enabled=false, energy_required=2,
  ingredients={
    {type="item",name="engine-unit",amount=4},
    {type="item",name="iron-plate",amount=10},
    {type="item",name="steel-plate",amount=5},
  },
  results={{type="item",name=name,amount=1}},
}

local cell_recipe = {
  type="recipe", name=cell_name, enabled=false, energy_required=2,
  ingredients={
    {type="item",name="iron-plate",amount=2},
    {type="item",name="copper-cable",amount=4},
    {type="item",name="coal",amount=1},
  },
  results={{type="item",name=cell_name,amount=1}},
}

local trail = table.deepcopy(data.raw["trivial-smoke"]["smoke-fast"])
trail.name = "arcane-hoverboard-trail"
trail.duration = 22
trail.fade_away_duration = 19
trail.affected_by_wind = false
trail.show_when_smoke_off = true
trail.render_layer = "lower-object"
trail.color = {r=0.17,g=0.72,b=1,a=0.62}
trail.start_scale = 0.19
trail.end_scale = 0.45

data:extend({
  {type="fuel-category", name=fuel_category},
  vehicle, item, cell, vehicle_recipe, cell_recipe, trail,
  {type="custom-input", name="arcane-hoverboard-boost", key_sequence="ALT + H"},
})
local effects = data.raw.technology.automobilism.effects
table.insert(effects, {type="unlock-recipe", recipe=name})
table.insert(effects, {type="unlock-recipe", recipe=cell_name})
