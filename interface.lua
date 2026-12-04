local skills = require("skills")
local spells = require("spells")

local journal=require("journal")
local atlas=require("atlas")
local interface = {}
interface.hud_name = "arcane_engineering_spells"
interface.tree_name = "arcane_engineering_tree"
local function localize(key, ...)
  return {"arcane-engineering." .. key, ...}
end

function interface.update_cooldowns(player, state, tick)
  local panel = player.gui.top[interface.hud_name]
  if not panel or not panel.tags.spell_icons then return end
  for _, name in ipairs(spells.order) do
    local button = panel[name]
    local remaining = math.max(0, (state.cooldowns[name] or 0) - tick)
    local duration = (state.cooldown_durations and state.cooldown_durations[name])
      or spells[name].cooldown(state.stats)
    local fill = remaining > 0 and math.max(0, math.min(19, math.floor(20 * (1 - remaining / duration)))) or 20
    local sprite = "arcane-spell-" .. name .. "-" .. fill
    local seconds = remaining > 0 and math.ceil(remaining / 60) or nil
    local enabled = player.character ~= nil and state.mana >= spells.cost(name, state.stats) and remaining == 0
    if button.sprite ~= sprite then button.sprite = sprite end
    if button.number ~= seconds then button.number = seconds end
    if button.enabled ~= enabled then button.enabled = enabled end
  end
end

function interface.refresh_hud(player, state, tick)
  local top = player.gui.top
  local panel = top[interface.hud_name]
  if panel and (not panel.tags.spell_icons or not panel.resonance) then
    panel.destroy()
    panel = nil
  end
  if not panel then
    panel = top.add{type = "frame", name = interface.hud_name, direction = "horizontal", tags={spell_icons=true}}
    panel.add{type = "label", name = "mana"}.style.minimal_width = 115
    for _, name in ipairs(spells.order) do
      local button=panel.add{type = "sprite-button", name = name, style="slot_button"}
      button.style.size=48
    end
    panel.add{type = "button", name = "tree", caption = localize("tree")}
  end

  panel.mana.caption = localize("mana", math.floor(state.mana), state.stats.max_mana)
  panel.tree.tooltip = localize("points", state.points, state.xp, skills.threshold(state.level), state.level)
  for _, name in ipairs(spells.order) do
    local button = panel[name]
    local cost = spells.cost(name, state.stats)
    button.tooltip = {"",localize(name=="resonance" and "fork-spell" or name,cost),"\n", spells[name].tooltip(state.stats), "\n",
      localize("cooldown-time",math.ceil(spells[name].cooldown(state.stats)/6)/10), "\n",
      {"arcane-engineering.binding-" .. name}}
  end
  interface.update_cooldowns(player, state, tick)
end

function interface.close_tree(player)
  local tree = player.gui.screen[interface.tree_name]
  if tree then
    if player.opened == tree then
      player.opened = nil
    end
    if tree.valid then
      tree.destroy()
    end
  end
end

local ink={0.78,0.84,0.89}
local gold={1,0.84,0.52}
local jade={0.49,0.94,0.80}
local function row(parent)
  local r=parent.add{type="flow",direction="horizontal"}
  r.style.horizontally_stretchable=true
  r.style.horizontal_align="center"
  r.style.horizontal_spacing=0
  r.style.vertical_align="center"
  return r
end
local function plate(parent,name,width,height)
  local image=parent.add{type="sprite",sprite=name}
  image.resize_to_sprite=false
  image.style.size={width,height}
  image.style.stretch_image_to_widget_size=true
  return image
end
local function skill_button(parent,state,id,width,suffix)
  local n=skills.nodes[id]
  local learned=state.learned[id]
  local available=skills.can_learn(state,id)
  local b=parent.add{type="button",tags={arcane_skill=id},
    caption={"",learned and "✓ " or (n.choices and "◆ " or ""),{"atlas."..n.label},suffix or ""},
    tooltip=localize("cost",atlas.tip(n),n.cost)}
  b.style.width=width
  b.style.height=n.choices and 35 or 29
  b.style.font_color=gold
  b.style.disabled_font_color=learned and jade or ink
  b.enabled=not not available
end
local function connections(parent,branch,state,tier,width)
  local pattern=({"fork","rail","rail","merge","fork","rail","choice"})[tier]
  local r=row(parent)
  for lane=1,3 do
    local upper=branch.rows[tier]
    local learned=state.learned[upper[#upper==1 and 1 or lane]]
    plate(r,"ae-link-"..pattern.."-"..lane.."-"..(learned and 1 or 0),width,14)
  end
end
local function progress_count(branch,state)
  local count=0
  for _,group in ipairs({branch.rows,branch.practices or {}}) do
    for _,line in ipairs(group) do
      for _,id in ipairs(line) do if state.learned[id] then count=count+1 end end
    end
  end
  return count
end
local function display_map(panel,state,w)
  local map=row(panel).add{type="table",column_count=w>=600 and 2 or 1}
  for i=1,10 do
    local branch=skills.branches[i]
    local cell=map.add{type="flow",direction="horizontal"}
    cell.style.vertical_align="center"
    local icon=cell.add{type="sprite-button",sprite="ae-atlas-"..branch.id,tags={atlas_sector=i},tooltip={"atlas."..branch.id}}
    icon.style.size=42
    local label=cell.add{type="button",tags={atlas_sector=i},
      caption={"",{"atlas."..branch.id},"   ",progress_count(branch,state),"/23"}}
    label.style.width=math.min(270,math.floor(w/2)-52)
  end
end
local function display_bridges(panel,branch,state,w)
  for _,line in ipairs(branch.rows) do
    local id=line[1]
    local n=skills.nodes[id]
    local r=row(panel)
    for i,sector in ipairs(n.ends) do
      if i==2 then skill_button(r,state,id,math.min(285,math.floor(w*.4))) end
      local ix
      for j,b in ipairs(skills.branches) do if b.id==sector then ix=j break end end
      local icon=r.add{type="sprite-button",sprite="ae-atlas-"..sector,tags={atlas_sector=ix},tooltip={"atlas."..sector}}
      icon.style.size=32
    end
  end
end
local function display_branch(panel,branch,state,w)
  local width=math.min(240,math.floor(w/3))
  for tier,line in ipairs(branch.rows) do
    local r=row(panel)
    for _,id in ipairs(line) do
      skill_button(r,state,id,#line==2 and math.floor(width*1.5) or width)
    end
    if tier<8 then connections(panel,branch,state,tier,width) end
  end
  panel.add{type="line"}
  local title=row(panel).add{type="label",caption={"atlas.practices"}}
  title.style.font_color=gold
  for _,route in ipairs(branch.practices) do
    local r=row(panel)
    skill_button(r,state,route[1],width," I")
    local arrow=r.add{type="label",caption="  →  "}
    arrow.style.font_color=state.learned[route[1]] and jade or ink
    skill_button(r,state,route[2],width," II")
  end
end
function interface.show_branch(frame,state)
  local index=frame.navigation.branch_selector.selected_index
  local branch=skills.branches[index]
  local map=index==#skills.branches+2
  local id=branch and branch.id or (map and "map" or "journal")
  local list=frame.skill_list
  list.clear()
  local w=frame.tags.content_width
  local background=list.add{type="frame",style="ae_sky_"..id,direction="vertical"}
  background.style.horizontally_stretchable=true
  local panel=background.add{type="flow",direction="vertical"}
  panel.style.horizontally_stretchable=true
  panel.style.vertical_spacing=0

  local title=row(panel).add{type="label",caption=id=="journal" and {"journal.title"} or {"atlas."..id}}
  title.style.font="heading-1"
  title.style.font_color=gold
  if map then display_map(panel,state,w)
  elseif not branch then journal.draw(panel,state)
  elseif branch.crossings then display_bridges(panel,branch,state,w)
  else display_branch(panel,branch,state,w) end
end
function interface.refresh_tree(player,state)
  local frame=player.gui.screen[interface.tree_name]
  if frame then
    frame.progress.caption=localize("points",state.points,state.xp,skills.threshold(state.level),state.level)
    interface.show_branch(frame,state)
  end
end
function interface.fit(player,frame)
  local resolution,scale=player.display_resolution,player.display_scale
  local w=math.min(980,math.floor(resolution.width/scale)-32)
  local h=math.min(900,math.floor(resolution.height/scale)-42)
  frame.style.width=w
  frame.skill_list.style.maximal_height=math.max(100,h-150)
  for _,button in pairs(frame.navigation.children) do
    if button.type=="button" then button.visible=w>=740 end
  end
  frame.tags={content_width=math.max(210,w-78)}
  frame.force_auto_center()
end
function interface.toggle_tree(player,state)
  if player.gui.screen[interface.tree_name] then interface.close_tree(player) return end
  local frame=player.gui.screen.add{type="frame",name=interface.tree_name,caption={"atlas.map"},direction="vertical"}
  frame.add{type="label",name="progress"}
  local items={}
  for i,branch in ipairs(skills.branches) do items[i]={"atlas."..branch.id} end
  items[#items+1]={"journal.title"}
  items[#items+1]={"atlas.map"}
  local nav=frame.add{type="flow",name="navigation",direction="horizontal"}
  nav.add{type="drop-down",name="branch_selector",items=items,selected_index=#items}
  nav.add{type="button",caption={"atlas.map"},tags={atlas_sector=#items}}
  nav.add{type="button",caption={"atlas.crossings"},tags={atlas_sector=#skills.branches}}
  nav.add{type="button",caption={"journal.title"},tags={atlas_journal=true}}
  local list=frame.add{type="scroll-pane",name="skill_list",direction="vertical"}
  list.style.horizontally_stretchable=true
  list.style.vertically_stretchable=false
  local footer=frame.add{type="flow",direction="horizontal"}
  footer.style.horizontally_stretchable=true
  footer.add{type="button",caption={"pack.reset"},tags={pack_reset="ask"}}
  footer.add{type="empty-widget"}.style.horizontally_stretchable=true
  footer.add{type="button",caption=localize("close"),tags={atlas_close=true}}
  interface.fit(player,frame)
  interface.refresh_tree(player,state)
  player.opened=frame
end
return interface
