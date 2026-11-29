local skills = require("skills")
local spells = require("spells")

local interface = {}
interface.hud_name = "arcane_engineering_spells"
interface.tree_name = "arcane_engineering_tree"
local center = 7
local grid_size = 13
local cells = {[center] = {[center] = {root = true}}}

for _, branch in ipairs(skills.tree) do
  for step = 1, 6 do
    local row = center + branch.dy * step
    local column = center + branch.dx * step
    cells[row] = cells[row] or {}
    cells[row][column] = {
      node = branch.nodes[step / 2],
      connector = branch.dx ~= 0 and "─" or "│",
    }
  end
end

local function localize(key, ...)
  return {"arcane-engineering." .. key, ...}
end

function interface.refresh_hud(player, state, tick)
  local top = player.gui.top
  local panel = top[interface.hud_name]
  if panel and not panel.tree then
    panel.destroy()
    panel = nil
  end
  if not panel then
    panel = top.add{type = "frame", name = interface.hud_name, direction = "horizontal"}
    panel.add{type = "label", name = "mana"}.style.minimal_width = 115
    for _, name in ipairs(spells.order) do
      panel.add{type = "button", name = name}
    end
    panel.add{type = "button", name = "tree", caption = localize("tree")}
  end

  panel.mana.caption = localize("mana", state.mana, state.stats.max_mana)
  panel.tree.tooltip = localize("points", state.points, state.xp)
  for _, name in ipairs(spells.order) do
    local button = panel[name]
    local cost = spells.cost(name, state.stats)
    local remaining = (state.cooldowns[name] or 0) - tick
    button.enabled = player.character ~= nil and state.mana >= cost and remaining <= 0
    if remaining > 0 then
      button.caption = localize("cooling", localize(name, cost), math.ceil(remaining / 60))
    else
      button.caption = localize(name, cost)
    end
    button.tooltip = {"", spells[name].tooltip(state.stats), "\n", {"arcane-engineering.binding-" .. name}}
  end
end

function interface.refresh_tree(player, state)
  local tree = player.gui.screen[interface.tree_name]
  if not tree then
    return
  end

  tree.progress.caption = localize("points", state.points, state.xp)
  local stats = state.stats
  tree.stats.caption = localize("stats", stats.max_mana, stats.regen, stats.health,
    math.floor(stats.speed * 100 + 0.5), stats.reach)
  tree.industry_stats.caption = localize("industry-stats",
    math.floor((stats.mining or 0) * 100 + 0.5), math.floor((stats.crafting or 0) * 100 + 0.5),
    stats.build or 0, stats.inventory or 0)
  for id, node in pairs(skills.nodes) do
    local button = tree[node.page][id]
    local learned = state.learned[id]
    local symbol = learned and "[color=0.47,0.93,0.63]●[/color] "
      or (node.cost == 2 and "[color=1,0.76,0.35]◆[/color] " or "")
    button.caption = {"", symbol, localize(id)}
    button.enabled = not not skills.can_learn(state, id)
    if learned then
      button.tooltip = localize("learned", localize(id .. "-tip"))
    elseif node.requires then
      button.tooltip = localize("requires", localize(id .. "-tip"), node.cost, localize(node.requires))
    else
      button.tooltip = localize("cost", localize(id .. "-tip"), node.cost)
    end
  end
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

function interface.select_page(frame, page)
  local show_industry = page == "industry"
  frame.grid.visible = not show_industry
  frame.industry.visible = show_industry
  frame.stats.visible = not show_industry
  frame.industry_stats.visible = show_industry
  frame.skill_pages.grid.enabled = show_industry
  frame.skill_pages.industry.enabled = not show_industry
  frame.help.caption = localize(show_industry and "industry-help" or "tree-help")
end

local function add_industry(frame)
  local grid = frame.add{type = "table", name = "industry", column_count = 8}
  grid.style.horizontal_spacing = 4
  grid.style.vertical_spacing = 8
  for _, branch in ipairs(skills.civil) do
    local label = grid.add{type = "label", caption = localize("branch-" .. branch.id)}
    label.style.minimal_width = 114
    for tier, node in ipairs(branch.nodes) do
      if tier > 1 then
        grid.add{type = "label", caption = "→"}
      end
      local button = grid.add{type = "button", name = node.id, tags = {arcane_skill = node.id}}
      button.style.width = 146
    end
  end
end

function interface.toggle_tree(player, state)
  local screen = player.gui.screen
  if screen[interface.tree_name] then
    interface.close_tree(player)
    return
  end

  local frame = screen.add{
    type = "frame", name = interface.tree_name, caption = localize("tree-title"), direction = "vertical",
  }
  frame.add{type = "label", name = "progress"}
  local tabs = frame.add{type = "flow", name = "skill_pages", direction = "horizontal"}
  tabs.add{type = "button", name = "grid", caption = localize("page-magic")}
  tabs.add{type = "button", name = "industry", caption = localize("page-industry")}
  frame.add{type = "label", name = "stats"}
  frame.add{type = "label", name = "industry_stats"}
  local grid = frame.add{type = "table", name = "grid", column_count = grid_size}
  grid.style.horizontal_spacing = 0
  grid.style.vertical_spacing = 0
  for row = 1, grid_size do
    for column = 1, grid_size do
      local cell = cells[row] and cells[row][column]
      local width = column % 2 == 1 and 112 or 18
      local height = row % 2 == 1 and 28 or 15
      local element
      if cell and cell.node then
        element = grid.add{type = "button", name = cell.node, tags = {arcane_skill = cell.node}}
      else
        local caption = ""
        if cell then
          caption = cell.root and localize("tree-origin") or cell.connector
        end
        element = grid.add{type = "label", caption = caption}
        element.style.horizontal_align = "center"
        element.style.vertical_align = "center"
      end
      element.style.width = width
      element.style.height = height
    end
  end
  add_industry(frame)
  frame.add{type = "label", name = "help"}
  interface.select_page(frame, "grid")
  frame.add{type = "button", name = "close", caption = localize("close")}
  interface.refresh_tree(player, state)
  frame.force_auto_center()
  player.opened = frame
end

return interface
