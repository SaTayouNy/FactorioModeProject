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
    if a.distance ~= b.distance then return a.distance < b.distance end
    return (a.entity.unit_number or 0) < (b.entity.unit_number or 0)
  end)
  return targets
end

spells.lightning = {
  cost = 40,
  cooldown = function(stats) return stats.lightning_cooldown end,
  tooltip = function(stats)
    return {"arcane-engineering.lightning-tip", lightning_targets + stats.lightning_targets,
      lightning_radius + stats.reach, lightning_damage * stats.damage_factor * stats.lightning_power}
  end,
  effect = function(character, stats)
    local targets = enemies(character, lightning_radius + stats.reach)
    local origin = character.position
    for i = 1, math.min(lightning_targets + stats.lightning_targets, #targets) do
      local target = targets[i]
      if target.entity.valid then
        fx.play("lightning", character.surface, origin, target.position)
        target.entity.damage(lightning_damage * stats.damage_factor * stats.lightning_power, character.force, "electric", character)
        if stats.lightning_targets > 0 then origin = target.position end
      end
    end
    return #targets > 0
  end,
}

spells.mend = {
  cost = 30,
  cooldown = function(stats) return stats.mend_cooldown end,
  tooltip = function(stats)
    return {"arcane-engineering.mend-tip", stats.heal, stats.mend_radius}
  end,
  effect = function(character, stats)
    local healed = false
    local function heal(ally)
      if ally.health < ally.max_health then
        ally.health = math.min(ally.max_health, ally.health + stats.heal)
        healed = true
      end
    end
    heal(character)
    if stats.mend_radius > 0 then
      for _, ally in ipairs(character.surface.find_entities_filtered{
        position=character.position, radius=stats.mend_radius, type="character", force=character.force,
      }) do
        if ally ~= character then heal(ally) end
      end
    end
    if not healed then return false end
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
    return {"arcane-engineering.frost-tip", frost_targets + stats.frost_targets, frost_radius + stats.reach + stats.frost_radius,
      frost_damage * stats.damage_factor * stats.frost_power, math.ceil(stats.frost_cooldown / 6) / 10}
  end,
  effect = function(character, stats)
    local surface = character.surface
    local radius = frost_radius + stats.reach + stats.frost_radius
    local targets = enemies(character, radius)
    if #targets == 0 then
      return false
    end

    fx.play("frost", surface, character.position, nil, radius)
    for i = 1, math.min(frost_targets + stats.frost_targets, #targets) do
      local target = targets[i].entity
      if target.valid then
        target.damage(frost_damage * stats.damage_factor * stats.frost_power, character.force, "arcane-engineering-frost", character)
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

spells.repair = {
  cost=35,
  cooldown=function(stats) return stats.repair_cooldown end,
  tooltip=function(stats)
    return {"arcane-engineering.repair-tip", stats.repair_radius, stats.repair_targets, stats.repair_amount}
  end,
  effect=function(character, stats)
    local targets = character.surface.find_entities_filtered{
      position=character.position, radius=stats.repair_radius, force=character.force,
    }
    table.sort(targets, function(a,b) return (a.unit_number or 0) < (b.unit_number or 0) end)
    local count=0
    for _, target in ipairs(targets) do
      if target.type ~= "character" and target.health and target.max_health > target.health then
        target.health=math.min(target.max_health,target.health+stats.repair_amount)
        count=count+1
        if count >= stats.repair_targets then break end
      end
    end
    if count==0 then return false end
    fx.play("mend",character.surface,character.position,nil,stats.repair_radius)
    return true
  end,
}

spells.survey = {
  cost=30,
  cooldown=function(stats) return stats.survey_cooldown end,
  tooltip=function(stats) return {"arcane-engineering.survey-tip", stats.survey_radius} end,
  effect=function(character,stats)
    local p,r=character.position,stats.survey_radius
    character.force.chart(character.surface,{{p.x-r,p.y-r},{p.x+r,p.y+r}})
    fx.play("frost",character.surface,p,nil,math.min(r,16))
    return true
  end,
}

spells.gather = {
  cost=20,
  cooldown=function(stats) return stats.gather_cooldown end,
  tooltip=function(stats) return {"arcane-engineering.gather-tip",stats.gather_radius,stats.gather_targets} end,
  effect=function(character,stats,player)
    local inventory=player.get_main_inventory()
    if not inventory then return false end
    local targets=character.surface.find_entities_filtered{
      position=character.position,radius=stats.gather_radius,type="item-entity",
    }
    table.sort(targets,function(a,b) return (a.unit_number or 0)<(b.unit_number or 0) end)
    local count=0
    for _,target in ipairs(targets) do
      local stack=target.stack
      if stack.valid_for_read then
        local moved=inventory.insert(stack)
        if moved>0 then
          if moved==stack.count then target.destroy() else stack.count=stack.count-moved end
          count=count+1
          if count>=stats.gather_targets then break end
        end
      end
    end
    if count==0 then return false end
    fx.play("mend",character.surface,character.position,nil,stats.gather_radius)
    return true
  end,
}

spells.resonance = require("resonance").spell

spells.order = {"lightning", "mend", "dash", "frost", "repair", "survey", "gather", "resonance"}

function spells.cost(name, stats)
  local surcharge = name == "dash" and stats.dash_surcharge or 0
  return math.ceil((spells[name].cost + surcharge) * stats.cost_factor * (stats[name .. "_cost"] or 1))
end

return spells
