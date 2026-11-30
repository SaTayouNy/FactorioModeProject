local hoverboard = {}
local vehicle_name = "arcane-hoverboard"
local boost_cooldown = 180
local boost_factor = 1.4
local boost_speed_cap = 0.45

function hoverboard.boost(player)
  local vehicle = player and player.vehicle
  if not (player and vehicle and vehicle.valid and vehicle.name == vehicle_name) then return end

  storage.hoverboard_boosts = storage.hoverboard_boosts or {}
  local ready_at = storage.hoverboard_boosts[player.index] or 0
  if game.tick < ready_at then return end

  if math.abs(vehicle.speed) < 0.01 then return end
  vehicle.speed = vehicle.speed > 0 and math.min(vehicle.speed * boost_factor, boost_speed_cap)
    or math.max(vehicle.speed * boost_factor, -boost_speed_cap)
  storage.hoverboard_boosts[player.index] = game.tick + boost_cooldown
  player.create_local_flying_text{text = {"arcane-engineering.hoverboard-boost"}, position = vehicle.position}
end

script.on_event("arcane-hoverboard-boost", function(event)
  hoverboard.boost(game.get_player(event.player_index))
end)

script.on_nth_tick(12, function()
  for _, player in pairs(game.connected_players) do
    local vehicle = player.vehicle
    if vehicle and vehicle.valid and vehicle.name == vehicle_name and math.abs(vehicle.speed) > 0.02 then
      local direction = vehicle.orientation * math.pi * 2
      local position = {
        x = vehicle.position.x - math.sin(direction) * 0.7,
        y = vehicle.position.y + math.cos(direction) * 0.7,
      }
      vehicle.surface.create_trivial_smoke{smoke_name = "smoke-fast", position = position}
    end
  end
end)

return hoverboard
