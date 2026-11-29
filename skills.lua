local skills = {}

skills.tree = {
  {id = "mana", dx = 0, dy = -1, nodes = {"mana-1", "mana-2", "overload"}},
  {id = "health", dx = -1, dy = 0, nodes = {"health-1", "health-2", "vitality"}},
  {id = "speed", dx = 0, dy = 1, nodes = {"speed-1", "speed-2", "momentum"}},
  {id = "range", dx = 1, dy = 0, nodes = {"range-1", "range-2", "resonance"}},
}

skills.civil = {
  {id = "science", nodes = {
    {id = "science-1", team = {lab_speed = 0.08}},
    {id = "science-2", team = {lab_speed = 0.08}},
    {id = "science-3", team = {lab_productivity = 0.04}},
    {id = "science-4", team = {lab_productivity = 0.06}, stats = {research_xp = 15}},
  }},
  {id = "mining", nodes = {
    {id = "mining-1", stats = {mining = 0.25}},
    {id = "mining-2", stats = {resource_reach = 3}},
    {id = "mining-3", team = {drill_productivity = 0.05}},
    {id = "mining-4", team = {drill_productivity = 0.07}, stats = {mining = 0.25}},
  }},
  {id = "building", nodes = {
    {id = "building-1", stats = {build = 3}},
    {id = "building-2", stats = {interaction = 2}},
    {id = "building-3", stats = {build = 3}},
    {id = "building-4", team = {robot_battery = 0.20}, stats = {interaction = 3}},
  }},
  {id = "production", nodes = {
    {id = "production-1", stats = {crafting = 0.25}},
    {id = "production-2", stats = {crafting = 0.25}},
    {id = "production-3", team = {component_productivity = 0.05}},
    {id = "production-4", team = {component_productivity = 0.05}, stats = {crafting = 0.25}},
  }},
  {id = "logistics", nodes = {
    {id = "logistics-1", stats = {inventory = 10}},
    {id = "logistics-2", stats = {inventory = 10, pickup = 2}},
    {id = "logistics-3", team = {robot_speed = 0.10}},
    {id = "logistics-4", team = {robot_speed = 0.15, robot_cargo = 1}},
  }},
}

local nodes = {}
for _, branch in ipairs(skills.tree) do
  for tier, id in ipairs(branch.nodes) do
    nodes[id] = {requires = branch.nodes[tier - 1], cost = tier == 3 and 2 or 1, page = "grid"}
  end
end
for _, branch in ipairs(skills.civil) do
  for tier, node in ipairs(branch.nodes) do
    local prior = branch.nodes[tier - 1]
    node.requires = prior and prior.id
    node.cost = tier == 4 and 2 or 1
    node.page = "industry"
    nodes[node.id] = node
  end
end
skills.nodes = nodes

local function add_effects(totals, effects)
  for key, amount in pairs(effects or {}) do
    totals[key] = (totals[key] or 0) + amount
  end
end

function skills.stats(learned)
  local max_mana, health, speed, reach = 100, 0, 0, 0
  for tier = 1, 2 do
    if learned["mana-" .. tier] then max_mana = max_mana + 25 end
    if learned["health-" .. tier] then health = health + 35 end
    if learned["speed-" .. tier] then speed = speed + 0.08 end
    if learned["range-" .. tier] then reach = reach + 2 end
  end
  if learned.vitality then max_mana = max_mana - 25 end
  if learned.resonance then reach = reach + 4 end

  local stats = {
    max_mana = max_mana,
    regen = learned.overload and 3 or 6,
    health = health,
    speed = speed,
    reach = reach,
    cost_factor = learned.overload and 0.75 or 1,
    heal = learned.vitality and 150 or 100,
    dash_reach = learned.momentum and 5 or 0,
    dash_surcharge = learned.momentum and 10 or 0,
    dash_cooldown = learned.momentum and 60 or 120,
    damage_factor = learned.resonance and 0.8 or 1,
  }
  stats.team = {}
  for _, branch in ipairs(skills.civil) do
    for _, node in ipairs(branch.nodes) do
      if learned[node.id] then
        add_effects(stats, node.stats)
        add_effects(stats.team, node.team)
      end
    end
  end
  return stats
end

function skills.can_learn(state, id)
  local node = nodes[id]
  return node and not state.learned[id] and state.points >= node.cost
    and (not node.requires or state.learned[node.requires])
end

function skills.learn(state, id)
  if not skills.can_learn(state, id) then
    return false
  end
  state.points = state.points - nodes[id].cost
  state.learned[id] = true
  state.stats = skills.stats(state.learned)
  state.mana = math.min(state.mana, state.stats.max_mana)
  return true
end

function skills.add_xp(state, amount)
  local total = state.xp + amount
  local points = math.floor(total / 100)
  state.xp = total % 100
  state.points = state.points + points
end

return skills
