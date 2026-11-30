local spells = {}

local lightning_radius = 12
local lightning_targets = 4
local lightning_damage = 90
local frost_radius = 7
local frost_targets = 12
local frost_damage = 45
local dash_distance = 8

local fx = require("effects")

local function enemies(character, radius)
  local origin = character.position
  local force = character.force
  local enemy = game.forces.enemy
  local targets = {}
  if force == enemy or force.get_friend(enemy) or force.get_cease_fire(enemy) then
    return targets
  end

  for _, entity in pairs(character.surface.find_entities_filtered{
    position = origin, radius = radius, force = enemy,
  }) do
    if entity.destructible and (entity.health or 0) > 0 then
      local position = entity.position
      local dx, dy = position.x - origin.x, position.y - origin.y
      targets[#targets + 1] = {entity = entity, position = position, distance = dx * dx + dy * dy}
    end
  end

  table.sort(targets, function(a, b)
    return a.distance < b.distance
  end)
  return targets
end

spells.lightning = {
  cost = 40,
  tooltip = function(stats)
    return {"arcane-engineering.lightning-tip", lightning_targets,
      lightning_radius + stats.reach, lightning_damage * stats.damage_factor}
  end,
  effect = function(character, stats)
    local targets = enemies(character, lightning_radius + stats.reach)
    for i = 1, math.min(lightning_targets, #targets) do
      local target = targets[i]
      if target.entity.valid then
        fx.play("lightning", character.surface, character.position, target.position)
        target.entity.damage(lightning_damage * stats.damage_factor, character.force, "electric", character)
      end
    end
    return #targets > 0
  end,
}

spells.mend = {
  cost = 30,
  tooltip = function(stats)
    return {"arcane-engineering.mend-tip", stats.heal}
  end,
  effect = function(character, stats)
    if character.health >= character.max_health then
      return false
    end
    character.health = math.min(character.max_health, character.health + stats.heal)
    fx.play("mend", character.surface, character.position, nil, 1.5)
    return true
  end,
}

spells.dash = {
  cost = 25,
  cooldown = function(stats) return stats.dash_cooldown end,
  tooltip = function(stats)
    return {"arcane-engineering.dash-tip", dash_distance + stats.reach + stats.dash_reach,
      math.ceil(stats.dash_cooldown / 6) / 10}
  end,
  effect = function(character, stats, player)
    if player.driving then
      return false
    end
    local surface = character.surface
    local origin = character.position
    local angle = character.direction * math.pi / 8
    for distance = dash_distance + stats.reach + stats.dash_reach, 2, -1 do
      local destination = {
        x = origin.x + math.sin(angle) * distance,
        y = origin.y - math.cos(angle) * distance,
      }
      if surface.can_place_entity{name = character.name, position = destination, force = character.force}
        and character.teleport(destination)
      then
        fx.play("dash", surface, origin, character.position)
        return true
      end
    end
    return false
  end,
}

spells.frost = {
  cost = 45,
  cooldown = function(stats) return stats.frost_cooldown end,
  tooltip = function(stats)
    return {"arcane-engineering.frost-tip", frost_targets, frost_radius + stats.reach,
      frost_damage * stats.damage_factor, math.ceil(stats.frost_cooldown / 6) / 10}
  end,
  effect = function(character, stats)
    local surface = character.surface
    local radius = frost_radius + stats.reach
    local targets = enemies(character, radius)
    if #targets == 0 then
      return false
    end

    fx.play("frost", surface, character.position, nil, radius)
    for i = 1, math.min(frost_targets, #targets) do
      local target = targets[i].entity
      if target.valid then
        target.damage(frost_damage * stats.damage_factor, character.force, "arcane-engineering-frost", character)
        if target.valid and target.type == "unit" then
          surface.create_entity{
            name = "arcane-engineering-frost-slow",
            position = target.position,
            target = target,
            force = character.force,
          }
        end
      end
    end
    return true
  end,
}

spells.order = {"lightning", "mend", "dash", "frost"}

function spells.cost(name, stats)
  local surcharge = name == "dash" and stats.dash_surcharge or 0
  return math.ceil((spells[name].cost + surcharge) * stats.cost_factor)
end

return spells
