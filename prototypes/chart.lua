local dir="__arcane-engineering__/graphics/atlas/"
for _,id in ipairs({"quarry","forge","spire","gantry","caravan","storm","glacier","lifeline","horizon","acoustics","map","crossings","journal"}) do
  data.raw["gui-style"].default["ae_sky_"..id]={type="frame_style",parent="frame",padding=14,
    graphical_set={base={filename=dir.."sky-"..id..".png",width=768,height=432}}}
end
for _,kind in ipairs({"fork","merge","rail","choice"}) do
  for lane=1,3 do
    for lit=0,1 do
      local name="link-"..kind.."-"..lane.."-"..lit
      data:extend({{type="sprite",name="ae-"..name,filename=dir..name..".png",width=180,height=18,flags={"gui-icon"}}})
    end
  end
end
