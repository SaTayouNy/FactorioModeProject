local resonance = {}
local radius = 24
local limit = 12
local types = {"assembling-machine", "furnace", "mining-drill", "lab", "boiler"}
local groups = {
  energy = {color={1,0.78,0.22}, glyph="ϟ", statuses={"no_power","low_power","no_fuel"}},
  input = {color={0.37,0.84,1}, glyph="↓", statuses={"item_ingredient_shortage","fluid_ingredient_shortage","no_input_fluid","missing_science_packs"}},
  output = {color={1,0.46,0.71}, glyph="↑", statuses={"full_output"}},
}
local classification = {}
for group, spec in pairs(groups) do
  for _, name in ipairs(spec.statuses) do
    local status = defines.entity_status[name]
    if status then classification[status] = group end
  end
end

local function scan(character, stats, player)
  local range=radius+(stats.scan_radius or 0)
  local cap=limit+(stats.scan_limit or 0)
  local origin = character.position
  local surface = character.surface
  local candidates = surface.find_entities_filtered{type=types, force=character.force, position=origin, radius=range}
  if #candidates == 0 then return false end

  local faults = {}
  for _, entity in ipairs(candidates) do
    local group = classification[entity.status]
    if group then
      local dx, dy = entity.position.x-origin.x, entity.position.y-origin.y
      faults[#faults+1] = {entity=entity, group=group, distance=math.sqrt(dx*dx+dy*dy)}
    end
  end
  table.sort(faults, function(a,b)
    if a.distance == b.distance then return a.entity.unit_number < b.entity.unit_number end
    return a.distance < b.distance
  end)
  local total = #faults
  for i=total,cap+1,-1 do faults[i]=nil end
  storage.resonance_scans = storage.resonance_scans or {}
  storage.resonance_scans[player.index] = {origin=origin, range=range, surface=surface.index, force=character.force.index,
    start=game.tick, faults=faults, next_fault=1, total=total, machines=#candidates}
  return true
end

local function circle(player, scan, r, color, width, ttl)
  rendering.draw_circle{surface=scan.surface, players={player}, target=scan.origin, radius=r,
    color=color, width=width, filled=false, time_to_live=ttl, draw_on_ground=true}
end

local function advance(player, scan)
  if not (player and player.connected and player.character and player.character.surface.index == scan.surface
      and player.force.index == scan.force) then return true end
  local age = game.tick-scan.start
  local distance = math.min(scan.range or radius, age/2)
  circle(player, scan, distance, {0.17,0.95,0.82}, 3, 4)
  if distance > 1 then circle(player, scan, distance-1, {0.12,0.45,0.55}, 1, 4) end
  while scan.faults[scan.next_fault] and scan.faults[scan.next_fault].distance <= distance do
    local fault = scan.faults[scan.next_fault]
    local entity, spec = fault.entity, groups[fault.group]
    if entity.valid and entity.surface.index==scan.surface and entity.force.index==scan.force then
      rendering.draw_circle{surface=scan.surface, players={player}, target=entity, radius=0.85,
        color=spec.color, width=3, filled=false, time_to_live=360, draw_on_ground=true}
      rendering.draw_text{surface=scan.surface, players={player}, target={entity=entity,offset={0,-1.15}},
        text={"resonance."..fault.group,spec.glyph}, color=spec.color, scale=1, alignment="center", time_to_live=360}
    end
    scan.next_fault=scan.next_fault+1
  end
  if distance >= (scan.range or radius) then
    player.play_sound{path="arcane-echo-resonance"}
    player.create_local_flying_text{text={"resonance.result", scan.machines, scan.total, #scan.faults},
      position=scan.origin, color={0.55,1,0.9}}
    return true
  end
end

function resonance.advance()
  for index, scan in pairs(storage.resonance_scans or {}) do
    if advance(game.get_player(index), scan) then storage.resonance_scans[index]=nil end
  end
end

resonance.spell = {cost=18, cooldown=function() return 480 end,
  tooltip=function(stats) return {"arcane-engineering.fork-spell-tip", radius+(stats.scan_radius or 0), limit+(stats.scan_limit or 0)} end, effect=scan}
return resonance
