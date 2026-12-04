local bonuses = {}

local character_properties = {
  health = "character_health_bonus",
  speed = "character_running_speed_modifier",
  mining = "character_mining_speed_modifier",
  resource_reach = "character_resource_reach_distance_bonus",
  build = "character_build_distance_bonus",
  interaction = "character_reach_distance_bonus",
  crafting = "character_crafting_speed_modifier",
  inventory = "character_inventory_slots_bonus",
  pickup = "character_item_pickup_distance_bonus",
}

local force_properties = {
  lab_speed = "laboratory_speed_modifier",
  lab_productivity = "laboratory_productivity_bonus",
  drill_productivity = "mining_drill_productivity_bonus",
  robot_battery = "worker_robots_battery_modifier",
  robot_speed = "worker_robots_speed_modifier",
  robot_cargo = "worker_robots_storage_bonus",
}

local components = {"electronic-circuit", "iron-gear-wheel", "copper-cable"}

local function apply_delta(object, properties, old, desired)
  for key, property in pairs(properties) do
    local delta = (desired[key] or 0) - (old[key] or 0)
    if delta ~= 0 then
      object[property] = object[property] + delta
    end
  end
end

function bonuses.remove_character(state)
  local old = state.applied
  if old and old.character.valid then
    apply_delta(old.character, character_properties, old, {})
  end
  state.applied = nil
end

function bonuses.sync_character(player, state)
  local character = player.character
  local old = state.applied
  if old and old.character ~= character then
    bonuses.remove_character(state)
    old = nil
  end
  if not character then
    return
  end

  apply_delta(character, character_properties, old or {}, state.stats)
  local applied = {character = character}
  for key in pairs(character_properties) do
    applied[key] = state.stats[key]
  end
  state.applied = applied
end

-- Factorio may reset a force modifier before on_configuration_changed.
-- Only remove the part of our previous positive contribution still present.
local function team_value(current, previous, desired)
  local remaining = math.min(previous, math.max(0, current))
  return current - remaining + desired
end

local function apply_team(force, desired)
  local old = storage.team_bonuses[force.index] or {}
  for key, property in pairs(force_properties) do
    local previous, target = old[key] or 0, desired[key] or 0
    if previous ~= 0 or target ~= 0 then
      local current = force[property]
      local value = team_value(current, previous, target)
      if value ~= current then force[property] = value end
    end
  end
  local delta = (desired.component_productivity or 0) - (old.component_productivity or 0)
  if delta ~= 0 then
    for _, name in ipairs(components) do
      local recipe = force.recipes[name]
      if recipe then
        local productivity = team_value(recipe.productivity_bonus, old.component_productivity or 0, desired.component_productivity or 0)
        local epsilon = math.max(1, math.abs(productivity)) * 0.0000001
        -- Recipe modifiers are quantized by Factorio. Offset float error before writing.
        if math.abs(productivity) < epsilon then
          productivity = 0
        else
          productivity = productivity + (productivity > 0 and epsilon or -epsilon)
        end
        recipe.productivity_bonus = productivity
      end
    end
  end
  storage.team_bonuses[force.index] = desired
end

function bonuses.clear_team(force)
  apply_team(force, {})
end

function bonuses.sync_team(force)
  local desired = {}
  for _, player in pairs(force.players) do
    local state = storage.players[player.index]
    if state then
      for key, amount in pairs(state.stats.team) do
        desired[key] = math.max(desired[key] or 0, amount)
      end
    end
  end
  apply_team(force, desired)
end

return bonuses
