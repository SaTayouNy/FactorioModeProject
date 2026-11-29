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
