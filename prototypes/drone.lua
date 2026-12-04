local mod="__arcane-engineering__/"
local models={
  {name="arcane-drone-tablet", icon="tablet", ingredients={{type="item",name="electronic-circuit",amount=6},{type="item",name="steel-plate",amount=2},{type="item",name="copper-cable",amount=8}}},
  {name="arcane-ram-drone", icon="drone", ingredients={{type="item",name="electronic-circuit",amount=4},{type="item",name="steel-plate",amount=3},{type="item",name="engine-unit",amount=1}}},
}
for _,model in ipairs(models) do
  data:extend({
    {type="item",name=model.name,icon=mod.."graphics/drone/"..model.icon..".png",stack_size=model.icon=="tablet" and 1 or 10},
    {type="recipe",name=model.name,enabled=false,energy_required=4,ingredients=model.ingredients,
      results={{type="item",name=model.name,amount=1}}},
  })
  table.insert(data.raw.technology.automobilism.effects,{type="unlock-recipe",recipe=model.name})
end
data:extend({
  {type="custom-input",name="arcane-drone-link",key_sequence="ALT + V"},
  {type="custom-input",name="arcane-drone-steer",key_sequence="ALT + G"},
  {type="custom-input",name="arcane-drone-attack",key_sequence="mouse-button-1",alternative_key_sequence="ALT + F",consuming="none"},
  {type="shortcut",name="arcane-drone-link",action="lua",toggleable=true,associated_control_input="arcane-drone-link",
    icon=mod.."graphics/drone/tablet.png",icon_size=64,small_icon=mod.."graphics/drone/tablet.png",small_icon_size=64},
  {type="simple-entity-with-owner",name="arcane-ram-drone",icon=mod.."graphics/drone/drone.png",
    flags={"placeable-off-grid","player-creation","not-on-map"},max_health=65,
    collision_box={{-0.18,-0.18},{0.18,0.18}},selection_box={{-0.5,-0.5},{0.5,0.5}},
    collision_mask={layers={}},render_layer="air-object",picture={filename=mod.."graphics/drone/drone.png",size=64,scale=0.76}},
  {type="sprite",name="ae-drone-reticle",filename=mod.."graphics/drone/reticle.png",size=64},
  {type="sound",name="ae-drone-launch",filename=mod.."sound/resonance-cast.wav",volume=0.55},
  {type="sound",name="ae-drone-bump",filename=mod.."sound/resonance-echo.wav",volume=0.5},
  {type="sound",name="ae-drone-impact",filename="__base__/sound/fight/laser-1.ogg",volume=0.6},
})
for direction,key in pairs({up="W",right="D",down="S",left="A"}) do
  data:extend({{type="custom-input",name="arcane-drone-move-"..direction,key_sequence=key,consuming="none"}})
end
