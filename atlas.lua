-- Each constellation has three paths, a shared junction, three advanced paths
-- and a binding choice. All modifiers here are personal and additive.
local atlas = {}
local routes=require("constellation-routes")
local practices=require("practices")
local constellations = {
  {"quarry", {"mining",0.08},{"resource_reach",1},{"max_mana",4},
    {"deep", {mining=1.6, speed=-0.04}}, {"vein", {ore_mana=9, crafting=-0.08}}},
  {"forge", {"crafting",0.08},{"inventory",1},{"regen",0.25},
    {"anvil", {crafting=1.5,speed=-0.04}}, {"filigree",{craft_mana=7,mining=-0.08}}},
  {"spire", {"research_xp",3},{"max_mana",5},{"survey_radius",4},
    {"thesis",{research_xp=115,crafting=-0.08}}, {"epiphany",{research_charge=1,max_mana=80,health=-15}}},
  {"gantry", {"build",1},{"repair_amount",10},{"interaction",1},
    {"crane",{build=20,speed=-0.05}}, {"stitch",{repair_targets=18,repair_radius=8,damage_factor=-0.08}}},
  {"caravan", {"inventory",2},{"pickup",1},{"gather_radius",1},
    {"hold",{inventory=56,speed=-0.05}}, {"tide",{gather_radius=12,gather_targets=80,max_mana=-12}}},
  {"storm", {"lightning_power",0.04},{"max_mana",5},{"health",4},
    {"fork",{lightning_power=2.2,lightning_targets=10,lightning_cost=0.12}}, {"rod",{lightning_power=3.6,kill_mana=11,health=-15}}},
  {"glacier", {"frost_radius",0.5},{"frost_power",0.06},{"health",6},
    {"winter",{frost_power=2.4,frost_radius=7,frost_targets=28,speed=-0.04}}, {"rime",{frost_power=4.2,regen=-1}}},
  {"lifeline", {"heal",7},{"repair_amount",10},{"max_mana",4},
    {"chorus",{mend_radius=18,heal=160,damage_factor=-0.08}}, {"pulse",{heal=100,mend_refund=18,health=-15}}},
  {"horizon", {"dash_reach",1},{"speed",0.02},{"survey_radius",5},
    {"stride",{dash_reach=14,dash_surcharge=4}}, {"beacon",{survey_radius=160,survey_cost=0.12}}},
  {"acoustics", {"scan_radius",1},{"scan_limit",1},{"max_mana",4},
    {"choir",{scan_limit=30,scan_radius=12,regen=-1}}, {"echo",{scan_refund=12,regen=2,speed=-0.04}}},
}
local function scaled(path, multiplier) return {[path[1]]=path[2]*multiplier} end
function atlas.extend(skills)
  local branches={}
  for _, c in ipairs(constellations) do
    local branch={id=c[1],atlas=true,rows={}}
    branches[#branches+1]=branch
    local function add(row, suffix, previous, values, label, cost)
      branch.rows[row]=branch.rows[row] or {}
      local id="atlas-"..c[1].."-"..suffix
      skills.nodes[id]={atlas=true,previous=previous,values=values,label=label,cost=cost or 1}
      table.insert(branch.rows[row],id)
      return id
    end
    local root=add(1,"entry",nil,scaled(c[2],1),"entry")
    for row=2,4 do
      for lane=1,3 do
        local path=row==2 and c[lane+1] or routes[c[1]][row-2][lane]
        add(row,row.."-"..lane,{row==2 and root or branch.rows[row-1][lane]},
          scaled(path,1),path[1])
      end
    end
    local junction=add(5,"junction",branch.rows[4],routes[c[1]].junction,"junction")
    for row=6,7 do
      for lane=1,3 do
        local path=row==6 and c[lane+1] or routes[c[1]][3][lane]
        add(row,row.."-"..lane,{row==6 and junction or branch.rows[6][lane]},
          scaled(path,row==6 and 4 or 2),path[1])
      end
    end
    for i=5,6 do
      local oath=c[i]
      local id=add(8,oath[1],branch.rows[7],oath[2],oath[1],2)
      skills.nodes[id].choices=branch.rows[8]
    end
    branch.practices={}
    for lane,practice in ipairs(practices[c[1]]) do
      local prior=junction
      local route={}
      for tier=1,2 do
        local id="atlas-"..c[1].."-"..practice.name.."-"..tier
        skills.nodes[id]={atlas=true,cost=1,previous={prior},label=practice.name,values=practice[tier],
          team=tier==2 and practice.team or nil}
        route[tier]=id
        prior=id
      end
      branch.practices[lane]=route
    end
  end
  local crossings={id="crossings",atlas=true,crossings=true,rows={}}
  for i,c in ipairs(constellations) do
    local next_c=constellations[i%#constellations+1]
    local id="atlas-bridge-"..c[1]
    local values=scaled(c[2],2)
    values[next_c[3][1]]=(values[next_c[3][1]] or 0)+next_c[3][2]*2
    skills.nodes[id]={atlas=true,cost=1,label="bridge-"..c[1],values=values,
      both={"atlas-"..c[1].."-junction","atlas-"..next_c[1].."-junction"},ends={c[1],next_c[1]}}
    crossings.rows[i]={id}
  end
  branches[#branches+1]=crossings

  skills.branches=branches
end

function atlas.tip(node)
  local result={""}
  local keys={}
  for key in pairs(node.values) do keys[#keys+1]=key end
  table.sort(keys)
  local percent={speed=true,mining=true,crafting=true,lightning_power=true,frost_power=true,
    haste=true,dash_haste=true,dash_cost=true,cost_factor=true,lightning_cost=true,survey_cost=true,damage_factor=true}
  for i,key in ipairs(keys) do
    local amount=node.values[key]
    if key:match("_cooldown$") then amount=amount/60 end
    local value=percent[key] and string.format("%g%%",amount*100) or tostring(amount)
    result[#result+1]={"",i>1 and "\n" or "",{"atlas."..key},"  ",amount>0 and "+" or "",value}
  end
  for key,amount in pairs(node.team or {}) do
    local value=key=="robot_cargo" and tostring(amount) or string.format("%g%%",amount*100)
    result[#result+1]={"","\n",{"atlas.team"},{"atlas."..key},"  +",value}
  end
  if node.ends then result[#result+1]={"","\n",{"atlas.link",{"atlas."..node.ends[1]},{"atlas."..node.ends[2]}}} end
  if node.choices then result[#result+1]={"","\n",{"atlas.exclusive"}} end
  return result
end
return atlas
