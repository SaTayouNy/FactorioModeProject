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
    collision_mask={layers={}},render_layer="air-object",
    picture={filename="__core__/graphics/empty.png",size=1},
    working_sound={sound={filename=mod.."sound/drone/rotor.wav",volume=0.34},
      max_sounds_per_prototype=4,use_doppler_shift=true}},
  {type="animation",name="ae-drone-shockwave",filename=mod.."graphics/drone/shockwave.png",
    size=192,frame_count=12,line_length=4,blend_mode="additive"},
  {type="sprite",name="ae-drone-reticle",filename=mod.."graphics/drone/reticle.png",size=64},
  {type="sound",name="ae-drone-launch",filename=mod.."sound/drone/launch.wav",volume=0.7},
  {type="sound",name="ae-drone-boost",filename=mod.."sound/drone/boost.wav",volume=0.75},
  {type="sound",name="ae-drone-impact",filename=mod.."sound/drone/impact.wav",volume=0.9},
})
for direction,key in pairs({up="W",right="D",down="S",left="A"}) do
  data:extend({{type="custom-input",name="arcane-drone-move-"..direction,key_sequence=key,consuming="none"}})
end
local flash=table.deepcopy(data.raw.explosion["medium-explosion"])
flash.name="ae-drone-explosion"
flash.sound=nil
data:extend({flash})
for dir=0,31 do
  data:extend({{type="animation",name="ae-flight-"..dir,filename=mod.."graphics/drone/rotors.png",
    size=96,y=dir*96,frame_count=8,line_length=8,scale=0.67}})
end
data:extend({{type="simple-entity-with-owner",name="ae-flight-camera",hidden=true,
  flags={"placeable-off-grid","not-on-map","not-blueprintable","not-deconstructable"},
  collision_mask={layers={}},selectable_in_game=false,picture={filename="__core__/graphics/empty.png",size=1}}})
