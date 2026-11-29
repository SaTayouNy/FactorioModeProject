local skills = {}

skills.tree = {
  {id = "mana", dx = 0, dy = -1, nodes = {"mana-1", "mana-2", "overload"}},
  {id = "health", dx = -1, dy = 0, nodes = {"health-1", "health-2", "vitality"}},
  {id = "speed", dx = 0, dy = 1, nodes = {"speed-1", "speed-2", "momentum"}},
  {id = "range", dx = 1, dy = 0, nodes = {"range-1", "range-2", "resonance"}},
}

local nodes = {}
for _, branch in ipairs(skills.tree) do
  for tier, id in ipairs(branch.nodes) do
    nodes[id] = {requires = branch.nodes[tier - 1], cost = tier == 3 and 2 or 1}
  end
end
skills.nodes = nodes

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

  return {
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
