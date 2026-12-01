local hoverboard = {}
local vehicle_name = "arcane-hoverboard"
local boost_cooldown = 180
local boost_energy = 150000
local boost_increment = 0.22
local forward_cap = 0.72
local reverse_cap = 0.30

local function driving_board(player)
  if not player or not player.character then return end
  local vehicle = player.vehicle
  if not vehicle or vehicle.name ~= vehicle_name then return end
  local driver = vehicle.get_driver()
  if driver == player.character or driver == player then return vehicle end
end

local function emit_trail(vehicle)
  local direction = vehicle.orientation * math.pi * 2
  local sign = vehicle.speed < 0 and -1 or 1
  local position = vehicle.position
  vehicle.surface.create_trivial_smoke{
    name="arcane-hoverboard-trail",
    position={x=position.x-math.sin(direction)*0.65*sign,
      y=position.y+math.cos(direction)*0.65*sign},
  }
end

function hoverboard.boost(player)
  local vehicle = driving_board(player)
  if not vehicle then return end
  local speed = vehicle.speed
  local cap = speed < 0 and reverse_cap or forward_cap
  if math.abs(speed) < 0.02 or math.abs(speed) >= cap then return end

  local ready_at = storage.hoverboard_boosts and storage.hoverboard_boosts[player.index] or 0
  if game.tick < ready_at then return end
  local burner = vehicle.burner
  local fuel = burner.currently_burning
  if not fuel or fuel.name.name ~= "arcane-hoverboard-cell" or burner.remaining_burning_fuel < boost_energy then return end

  burner.remaining_burning_fuel = burner.remaining_burning_fuel - boost_energy
  vehicle.speed = (speed < 0 and -1 or 1) * math.min(cap, math.abs(speed)+boost_increment)
  storage.hoverboard_boosts = storage.hoverboard_boosts or {}
  storage.hoverboard_boosts[player.index] = game.tick + boost_cooldown
  emit_trail(vehicle)
  player.create_local_flying_text{text={"arcane-engineering.hoverboard-boost"}, position=vehicle.position}
end

function hoverboard.driving_changed(player)
  local vehicle = player.vehicle
  if not vehicle or vehicle.name ~= vehicle_name then return end
  local passenger = vehicle.get_passenger()
  if passenger and (passenger == player or passenger == player.character) then
    vehicle.set_passenger(nil)
  end
end

function hoverboard.remove_player(index)
  if storage.hoverboard_boosts then storage.hoverboard_boosts[index] = nil end
end

script.on_event("arcane-hoverboard-boost",function(event)
  hoverboard.boost(game.get_player(event.player_index))
end)

function hoverboard.update(player)
  local vehicle = driving_board(player)
  if vehicle and math.abs(vehicle.speed) >= 0.025 then emit_trail(vehicle) end
end

script.on_nth_tick(5,function()
  for _, player in pairs(game.connected_players) do hoverboard.update(player) end
end)

script.on_event(defines.events.on_entity_damaged,function(event)
  local vehicle = event.entity
  local attacker = event.force
  if not attacker or attacker == vehicle.force or vehicle.force.get_friend(attacker)
      or vehicle.force.get_cease_fire(attacker) then return end
  local driver = vehicle.get_driver()
  if driver and driver.object_name == "LuaPlayer" then driver = driver.character end
  if not driver or driver.type ~= "character" or not driver.destructible then return end
  local health = driver.health - event.final_damage_amount * 0.25
  -- LuaEntity.damage redirects damage from a seated character back to the vehicle.
  if health > 0 then
    driver.health = health
  else
    vehicle.set_driver(nil)
    driver.die(attacker, event.cause)
  end
end, {{filter="name",name=vehicle_name}})

return hoverboard
