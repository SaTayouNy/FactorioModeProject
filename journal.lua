local journal={}
journal.entries={
  {"ore",80,400,1600},{"craft",40,200,800},{"build",4,12,24},{"research",3,12,36},
  {"hunt",10,50,200},{"repair",3,16,60},{"survey",3,12,40},{"scan",4,20,80},
  {"gather",4,20,80},{"boost",5,30,120},
}
local by_id={}
for _,entry in ipairs(journal.entries) do by_id[entry[1]]=entry end
function journal.record(player,state,id,count)
  local entry=by_id[id]
  state.journal=state.journal or {}
  local old=state.journal[id] or 0
  local current=math.min(entry[4],old+count)
  if current==old then return end
  state.journal[id]=current
  for index=2,4 do
    if old<entry[index] and current>=entry[index] then
      local reward=index-1
      state.points=state.points+reward
      player.print({"journal.award",{"journal."..id},reward},{color={0.55,1,0.82}})
      player.play_sound{path="arcane-echo-resonance"}
    end
  end
end
function journal.draw(list,state)
  list.add{type="label",caption={"journal.help"}}
  for _,entry in ipairs(journal.entries) do
    local progress=(state.journal or {})[entry[1]] or 0
    local tier=2
    while tier<4 and progress>=entry[tier] do tier=tier+1 end
    local line=list.add{type="flow",direction="horizontal"}
    line.add{type="label",caption={"journal."..entry[1]}}.style.width=225
    local bar=line.add{type="progressbar",value=math.min(1,progress/entry[tier])}
    bar.style.width=110
    line.add{type="label",caption=progress.." / "..entry[tier].."   "..(progress>=entry[4] and "✓" or "+"..(tier-1).." ◆")}
  end
end
return journal
