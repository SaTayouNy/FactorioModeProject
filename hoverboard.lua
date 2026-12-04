local hoverboard = {}
local vehicle_name = "arcane-hoverboard"
local boost_cooldown = 180
local boost_factor = 1.4
local boost_speed_cap = 0.85

local function driving_hoverboard(player)
  local vehicle = player and player.vehicle
  if player and player.character and vehicle and vehicle.valid and vehicle.name == vehicle_name then
    local driver = vehicle.get_driver()
    if driver == player or driver == player.character then return vehicle end
  end
end

function hoverboard.boost(player)
  local vehicle = driving_hoverboard(player)
  if not vehicle then return end

  local speed = math.abs(vehicle.speed)
  if speed < 0.01 or speed >= boost_speed_cap then return end
  if vehicle.burner.remaining_burning_fuel <= 0 then return end

  storage.hoverboard_boosts = storage.hoverboard_boosts or {}
  local ready_at = storage.hoverboard_boosts[player.index] or 0
  if game.tick < ready_at then return end

  vehicle.speed = vehicle.speed > 0 and math.min(vehicle.speed * boost_factor, boost_speed_cap)
    or math.max(vehicle.speed * boost_factor, -boost_speed_cap)
  storage.hoverboard_boosts[player.index] = game.tick + boost_cooldown
  if hoverboard.on_boost then hoverboard.on_boost(player) end
  player.create_local_flying_text{text = {"arcane-engineering.hoverboard-boost"}, position = vehicle.position}
end

script.on_event("arcane-hoverboard-boost", function(event)
  hoverboard.boost(game.get_player(event.player_index))
end)

-- In Factorio 2.0, allow_passengers=false also disables the driver's seat.
script.on_event(defines.events.on_player_driving_changed_state, function(event)
  local player = game.get_player(event.player_index)
  local board = player and player.vehicle
  if not (board and board.valid and board.name == vehicle_name) then return end

  local passenger = board.get_passenger()
  if passenger and (passenger == player or passenger == player.character) then
    player.driving = false
  end
end)

script.on_nth_tick(12, function()
  for _, player in pairs(game.connected_players) do
    local vehicle = driving_hoverboard(player)
    if vehicle and math.abs(vehicle.speed) > 0.02 then
      local direction = vehicle.orientation * math.pi * 2
      local offset = vehicle.speed > 0 and 0.7 or -0.7
      local position = {
        x = vehicle.position.x - math.sin(direction) * offset,
        y = vehicle.position.y + math.cos(direction) * offset,
      }
      vehicle.surface.create_trivial_smoke{name = "arcane-hoverboard-trail", position = position}
    end
  end
end)

script.on_event(defines.events.on_player_removed, function(event)
  if storage.hoverboard_boosts then storage.hoverboard_boosts[event.player_index] = nil end
end)

script.on_event(defines.events.on_entity_damaged, function(event)
  local board = event.entity
  local attacker = event.force
  if board.name ~= vehicle_name or not attacker or attacker == board.force
    or board.force.get_friend(attacker) or board.force.get_cease_fire(attacker) then return end

  local driver = board.get_driver()
  if not driver then return end
  local character = driver
  if driver.object_name == "LuaPlayer" then character = driver.character end
  if not (character and character.valid and character.type == "character") then return end

  -- The engine redirects LuaEntity.damage on a seated character to the vehicle.
  local injury = event.final_damage_amount * 0.35
  if injury < character.health then
    character.health = character.health - injury
  else
    character.die(attacker, event.cause)
  end
end, {{filter = "name", name = vehicle_name}})

return hoverboard
