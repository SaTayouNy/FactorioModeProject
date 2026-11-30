local skills = require("skills")
local spells = require("spells")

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
  if panel and not panel.tags.spell_icons then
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

  panel.mana.caption = localize("mana", state.mana, state.stats.max_mana)
  panel.tree.tooltip = localize("points", state.points, state.xp, skills.threshold(state.level), state.level)
  for _, name in ipairs(spells.order) do
    local button = panel[name]
    local cost = spells.cost(name, state.stats)
    button.tooltip = {"",localize(name,cost),"\n", spells[name].tooltip(state.stats), "\n",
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

function interface.show_branch(frame, state)
  local branch = skills.branches[frame.branch_selector.selected_index]
  local list = frame.skill_list
  list.clear()
  for index, row in ipairs(branch.rows) do
    local line = list.add{type="flow", direction="horizontal"}
    line.add{type="label", caption=tostring(index)}.style.width = 28
    for _, id in ipairs(row) do
      local node = skills.nodes[id]
      local title = node.effect and localize("path-" .. node.effect.key, node.rank) or localize(id)
      local tip = node.effect and localize("bonus-" .. node.effect.key) or localize(id .. "-tip")
      if node.multiplier then
        title = {"", "◆ ", title}
        tip = localize("mastery-tip", tip, node.multiplier)
      end
      local prefix = state.learned[id] and "✓ " or ""
      local button = line.add{type="button", caption={"", prefix, title}, tags={arcane_skill=id},
        tooltip=localize("cost", tip, node.cost)}
      button.style.width = 185
      button.enabled = not not skills.can_learn(state,id)
    end
  end
end

function interface.refresh_tree(player,state)
  local frame = player.gui.screen[interface.tree_name]
  if frame then
    frame.progress.caption = localize("points",state.points,state.xp,skills.threshold(state.level),state.level)
    interface.show_branch(frame,state)
  end
end

function interface.toggle_tree(player,state)
  if player.gui.screen[interface.tree_name] then
    interface.close_tree(player)
    return
  end
  local frame = player.gui.screen.add{type="frame",name=interface.tree_name,caption=localize("tree-title"),direction="vertical"}
  frame.add{type="label",name="progress"}
  local items = {}
  for i,branch in ipairs(skills.branches) do items[i] = localize("branch-" .. branch.id) end
  frame.add{type="drop-down",name="branch_selector",items=items,selected_index=1}
  frame.add{type="label",caption=localize("fork-help")}
  local list = frame.add{type="scroll-pane",name="skill_list",direction="vertical"}
  list.style.maximal_height = 355
  frame.add{type="button",caption={"pack.reset"},tags={pack_reset="ask"}}
  frame.add{type="button",name="close",caption=localize("close")}
  interface.refresh_tree(player,state)
  frame.force_auto_center()
  player.opened = frame
end

return interface
