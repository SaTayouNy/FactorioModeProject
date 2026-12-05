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
skills.branches = {}
local paths = {
  mana = {
    {key = "max_mana", amount = 12, team = false},
    {key = "regen", amount = 1, team = false},
    {key = "haste", amount = 0.08, team = false},
  },
  health = {
    {key = "health", amount = 20, team = false},
    {key = "heal", amount = 12, team = false},
    {key = "regen", amount = 1, team = false},
  },
  speed = {
    {key = "speed", amount = 0.04, team = false},
    {key = "dash_reach", amount = 1, team = false},
    {key = "haste", amount = 0.08, team = false},
  },
  range = {
    {key = "reach", amount = 1, team = false},
    {key = "damage_factor", amount = 0.04, team = false},
    {key = "max_mana", amount = 12, team = false},
  },
  science = {
    {key = "lab_speed", amount = 0.04, team = true},
    {key = "lab_productivity", amount = 0.02, team = true},
    {key = "research_xp", amount = 5, team = false},
  },
  mining = {
    {key = "mining", amount = 0.12, team = false},
    {key = "drill_productivity", amount = 0.03, team = true},
    {key = "resource_reach", amount = 1, team = false},
  },
  building = {
    {key = "build", amount = 1, team = false},
    {key = "interaction", amount = 1, team = false},
    {key = "robot_battery", amount = 0.05, team = true},
  },
  production = {
    {key = "crafting", amount = 0.12, team = false},
    {key = "component_productivity", amount = 0.02, team = true},
    {key = "inventory", amount = 4, team = false},
  },
  logistics = {
    {key = "inventory", amount = 4, team = false},
    {key = "robot_speed", amount = 0.05, team = true},
    {key = "robot_battery", amount = 0.05, team = true},
  },
}
for _, family in ipairs({skills.tree, skills.civil}) do
  for _, branch in ipairs(family) do
    local rows = {}
    for _, item in ipairs(branch.nodes) do
      rows[#rows+1] = {type(item) == "table" and item.id or item}
    end
    local previous = rows[#rows]
    for rank = 1, 7 do
      local row = {}
      for index, effect in ipairs(paths[branch.id]) do
        local id = branch.id .. "-path-" .. rank .. "-" .. index
        row[index] = id
        nodes[id] = {cost=1, previous=previous, choices=row, effect=effect, rank=rank}
      end
      rows[#rows+1] = row
      previous = row
      if rank == 3 or rank == 7 then
        local checkpoint = {}
        local multiplier = rank == 3 and 3 or 5
        for index, base in ipairs(paths[branch.id]) do
          local id = branch.id .. "-mastery-" .. rank .. "-" .. index
          checkpoint[index] = id
          local effect = {key=base.key, amount=base.amount * multiplier, team=base.team}
          nodes[id] = {cost=2, previous=row, choices=checkpoint, effect=effect,
            rank=rank, multiplier=multiplier}
        end
        rows[#rows+1] = checkpoint
      end
    end
    skills.branches[#skills.branches+1] = {id=branch.id, rows=rows}
  end
end
skills.nodes = nodes

skills.spell_branches = {
  {id="lightning", nodes={
    {id="lightning-chain", stats={lightning_targets=3}},
    {id="lightning-focus", stats={lightning_power=0.5}},
    {id="lightning-conduit", stats={lightning_cost=-0.25}},
  }},
  {id="mend", nodes={
    {id="mend-potency", stats={heal=75}},
    {id="mend-sharing", stats={mend_radius=8}},
    {id="mend-renewal", stats={mend_cooldown=-120}},
  }},
  {id="dash", nodes={
    {id="dash-stride", stats={dash_reach=4}},
    {id="dash-economy", stats={dash_cost=-0.4}},
    {id="dash-blink", stats={dash_haste=1}},
  }},
  {id="frost", nodes={
    {id="frost-expanse", stats={frost_radius=4}},
    {id="frost-storm", stats={frost_targets=12}},
    {id="frost-shatter", stats={frost_power=1}},
  }},
  {id="repair", nodes={
    {id="repair-workshop", stats={repair_targets=8}},
    {id="repair-restoration", stats={repair_amount=175}},
    {id="repair-network", stats={repair_radius=5}},
  }},
  {id="survey", nodes={
    {id="survey-horizon", stats={survey_radius=64}},
    {id="survey-insight", stats={survey_cost=-0.5}},
    {id="survey-pulse", stats={survey_cooldown=-900}},
  }},
  {id="gather", nodes={
    {id="gather-magnet", stats={gather_radius=5}},
    {id="gather-vortex", stats={gather_targets=32}},
    {id="gather-rhythm", stats={gather_cooldown=-180}},
  }},
}
for _,branch in ipairs(skills.spell_branches) do
  local rows={}
  for tier,node in ipairs(branch.nodes) do
    node.cost=tier==3 and 2 or 1
    node.requires=tier>1 and branch.nodes[tier-1].id or nil
    nodes[node.id]=node
    rows[#rows+1]={node.id}
  end
  skills.branches[#skills.branches+1]={id="spell-"..branch.id,rows=rows}
end

require("atlas").extend(skills)

local function add_effects(totals, effects)
  for key, amount in pairs(effects or {}) do
    totals[key] = (totals[key] or 0) + amount
  end
end

function skills.stats(learned, level)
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
    max_mana = max_mana + 5 * ((level or 1) - 1),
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
    lightning_targets=0, lightning_power=1, lightning_cooldown=90, lightning_cost=1,
    mend_radius=0, mend_cooldown=300,
    dash_cost=1, dash_haste=0,
    frost_cooldown=240, frost_targets=0, frost_radius=0, frost_power=1,
    repair_radius=8, repair_targets=6, repair_amount=125, repair_cooldown=600,
    survey_radius=64, survey_cooldown=1800, survey_cost=1,
    gather_radius=7, gather_targets=16, gather_cooldown=360,
  }
  stats.team = {}
  for _,branch in ipairs(skills.spell_branches) do
    for _,node in ipairs(branch.nodes) do
      if learned[node.id] then add_effects(stats,node.stats) end
    end
  end
  for _, branch in ipairs(skills.civil) do
    for _, node in ipairs(branch.nodes) do
      if learned[node.id] then
        add_effects(stats, node.stats)
        add_effects(stats.team, node.team)
      end
    end
  end
  for id in pairs(learned) do
    if nodes[id] and nodes[id].atlas then
      add_effects(stats,nodes[id].values)
      add_effects(stats.team,nodes[id].team)
    end
    local effect = nodes[id] and nodes[id].effect
    if effect then
      local totals = effect.team and stats.team or stats
      totals[effect.key] = (totals[effect.key] or 0) + effect.amount
    end
  end
  stats.regen = math.max(1,stats.regen)
  local haste = 1 + (stats.haste or 0)
  stats.dash_cooldown = math.ceil(stats.dash_cooldown / (haste + stats.dash_haste))
  stats.frost_cooldown = math.ceil(stats.frost_cooldown / haste)
  for _,name in ipairs({"lightning","mend","repair","survey","gather"}) do
    stats[name.."_cooldown"]=math.ceil(stats[name.."_cooldown"]/haste)
  end
  return stats
end

function skills.can_learn(state, id)
  local node = nodes[id]
  if not node or not node.atlas then return false end
  if node.choices then
    for _, other in ipairs(node.choices) do
      if state.learned[other] then return false end
    end
  end
  if node and node.both and not (state.learned[node.both[1]] and state.learned[node.both[2]]) then return false end
  if node and node.previous then
    local unlocked = false
    for _, prior in ipairs(node.previous) do
      unlocked = unlocked or state.learned[prior]
    end
    if not unlocked then return false end
  end
  return node and not state.learned[id] and state.points >= node.cost
    and (not node.requires or state.learned[node.requires])
end

function skills.learn(state, id)
  if not skills.can_learn(state, id) then
    return false
  end
  state.points = state.points - nodes[id].cost
  state.learned[id] = true
  state.stats = skills.stats(state.learned, state.level)
  state.mana = math.min(state.mana, state.stats.max_mana)
  return true
end

function skills.refund_retired(state)
  local refund=0
  for id in pairs(state.learned) do
    local node=nodes[id]
    if node and not node.atlas then
      refund=refund+node.cost
      state.learned[id]=nil
    end
  end
  state.points=state.points+refund
  return refund
end

function skills.threshold(level)
  return math.floor(100 * 1.10 ^ (level - 1) + 0.5)
end

function skills.add_xp(state, amount)
  state.xp = state.xp + amount
  while state.xp >= skills.threshold(state.level) do
    state.xp = state.xp - skills.threshold(state.level)
    state.level = state.level + 1
    state.points = state.points + 1
    state.stats = skills.stats(state.learned, state.level)
  end
end

return skills
