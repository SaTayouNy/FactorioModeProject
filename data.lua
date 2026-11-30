local keys = {
  lightning = "ALT + 1",
  mend = "ALT + 2",
  dash = "ALT + 3",
  frost = "ALT + 4",
  tree = "ALT + K",
}

for action, key in pairs(keys) do
  data:extend({
    {type = "custom-input", name = "arcane-engineering-" .. action, key_sequence = key},
  })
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

