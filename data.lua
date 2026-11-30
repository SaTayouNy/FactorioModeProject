require("supply-data")

local hoverboard = table.deepcopy(data.raw.car.car)
hoverboard.name = "arcane-hoverboard"
hoverboard.minable.result = "arcane-hoverboard"
hoverboard.max_health = 180
hoverboard.weight = 4000
hoverboard.consumption = "600kW"
hoverboard.effectivity = 0.8
hoverboard.friction = 0.006
hoverboard.rotation_speed = 0.012
hoverboard.inventory_size = 0
hoverboard.guns = {}
hoverboard.working_sound = nil
hoverboard.color = {r = 0.1, g = 0.75, b = 1, a = 1}

local hoverboard_item = table.deepcopy(data.raw["item-with-entity-data"].car)
hoverboard_item.name = "arcane-hoverboard"
hoverboard_item.place_result = "arcane-hoverboard"
hoverboard_item.icons = {
  {icon = "__base__/graphics/icons/car.png", tint = {0.15, 0.8, 1}},
}
hoverboard_item.icon = nil
hoverboard_item.order = "b[personal-transport]-b[arcane-hoverboard]"

local hoverboard_recipe = table.deepcopy(data.raw.recipe.car)
hoverboard_recipe.name = "arcane-hoverboard"
hoverboard_recipe.ingredients = {
  {type = "item", name = "engine-unit", amount = 4},
  {type = "item", name = "iron-plate", amount = 10},
  {type = "item", name = "steel-plate", amount = 5},
}
hoverboard_recipe.results = {{type = "item", name = "arcane-hoverboard", amount = 1}}
data:extend({hoverboard, hoverboard_item, hoverboard_recipe})
table.insert(data.raw.technology.automobilism.effects, {
  type = "unlock-recipe", recipe = "arcane-hoverboard",
})

data:extend({
  {type = "custom-input", name = "arcane-nearby-crafting", key_sequence = "ALT + C"},
  {type = "custom-input", name = "arcane-nearby-build", key_sequence = "ALT + B"},
})

local keys = {
  lightning = "ALT + 1",
  mend = "ALT + 2",
  dash = "ALT + 3",
  frost = "ALT + 4",
  repair = "ALT + 5",
  survey = "ALT + 6",
  gather = "ALT + 7",
  tree = "ALT + K",
}

for action, key in pairs(keys) do
  data:extend({
    {type = "custom-input", name = "arcane-engineering-" .. action, key_sequence = key},
  })
end

for _,name in ipairs({"lightning","mend","dash","frost","repair","survey","gather"}) do
  for step=0,20 do
    data:extend({{type="sprite",name="arcane-spell-"..name.."-"..step,
      filename="__arcane-engineering__/spell-"..name..".png",width=64,height=64,x=step*64}})
  end
end
for _,name in ipairs({"repair","survey","gather"}) do
  data:extend({{type="sound",name="arcane-cast-"..name,
    filename="__base__/sound/item/energy-shield-inventory-pickup.ogg",volume=0.5}})
end

data:extend({
  {type = "damage-type", name = "arcane-engineering-frost"},
  {
    type = "sticker",
    name = "arcane-engineering-frost-slow",
    flags = {"not-on-map"},
    duration_in_ticks = 180,
    target_movement_modifier = 0.45,
  },
})

data:extend({{type="sound", name="arcane-cast-lightning", filename="__base__/sound/fight/laser-1.ogg", volume=0.65}})
data:extend({{type="sound", name="arcane-cast-mend", filename="__base__/sound/item/energy-shield-inventory-pickup.ogg", volume=0.65}})
data:extend({{type="sound", name="arcane-cast-dash", filename="__base__/sound/fight/robot-die-whoosh-1.ogg", volume=0.65}})
data:extend({{type="sound", name="arcane-cast-frost", filename="__base__/sound/electric-network-close.ogg", volume=0.65}})

data:extend({
  {type="custom-input",name="arcane-pack-window",key_sequence="ALT + I"},
  {type="custom-input",name="arcane-pack-quick",key_sequence="ALT + E"}
})
for i=1,4 do
  data.raw["gui-style"].default["arcane_pack_bg_"..i] = {
    type="frame_style", parent="frame", padding=8,
    graphical_set={base={filename="__arcane-engineering__/panel.png",size=1,tint={1,1,1,i/4}}}
  }
end
local select_buildings = {mode={"buildable-type","same-force"}, border_color={0.3,0.9,1}, cursor_box_type="entity"}
data:extend({{
  type="selection-tool", name="arcane-relocator", icon="__base__/graphics/icons/construction-robot.png",
  icon_size=64, stack_size=1, flags={"only-in-cursor","spawnable"},
  select=select_buildings, alt_select=select_buildings
}})


data:extend({{
  type="simple-entity-with-owner", name="arcane-move-undo-marker",
  hidden=true, flags={"not-on-map","placeable-player","player-creation"},
  icon="__core__/graphics/empty.png", icon_size=1, selectable_in_game=false, minable={mining_time=0.1,result="arcane-move-undo-marker"}, collision_mask={layers={}},
  picture={filename="__core__/graphics/empty.png",width=1,height=1}
}})



data:extend({{
  type="item", name="arcane-move-undo-marker", hidden=true,
  icon="__core__/graphics/empty.png", icon_size=1, stack_size=1,
  place_result="arcane-move-undo-marker"
}})

local projection = table.deepcopy(data.raw.blueprint.blueprint)
projection.name = "arcane-move-projection"
projection.hidden = true
projection.flags = {"only-in-cursor"}

-- Invisible corner entries make the projection's origin independent of entity sprite sizes.
local corner = table.deepcopy(data.raw["simple-entity-with-owner"]["arcane-move-undo-marker"])
corner.name = "arcane-projection-corner"
corner.selection_box = {{-0.49,-0.49},{0.49,0.49}}
corner.collision_box = corner.selection_box
corner.minable.result = corner.name
local corner_item = table.deepcopy(data.raw.item["arcane-move-undo-marker"])
corner_item.name = corner.name
corner_item.place_result = corner.name
data:extend({projection, corner, corner_item})

data:extend({
  {type="custom-input",name="arcane-minimap-toggle",key_sequence="ALT + M"},
  {type="shortcut",name="arcane-minimap-toggle",action="lua",toggleable=true,
    associated_control_input="arcane-minimap-toggle",
    icon="__base__/graphics/icons/radar.png",icon_size=64,
    small_icon="__base__/graphics/icons/radar.png",small_icon_size=64}
})

