local drone={}
local airframe="arcane-ram-drone"
local tablet="arcane-drone-tablet"
local link="arcane-drone-link"
local panel="ae_drone_view"
local flight_time=60*60
local flight_range=90
local ram_damage=180

local function distance(a,b)
  return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end

local function reveal(flight)
  local entity=flight.entity
  local p=entity.position
  local x,y=math.floor(p.x/32),math.floor(p.y/32)
  if flight.chunk_x~=x or flight.chunk_y~=y then
    flight.chunk_x,flight.chunk_y=x,y
    entity.surface.request_to_generate_chunks(p,2)
  elseif game.tick%30~=0 then
    return
  end
  entity.force.chart(entity.surface,{{p.x-48,p.y-48},{p.x+48,p.y+48}})
end

local function inventory(player)
  local body=player.character
  return body and body.get_main_inventory()
end

local function finish(player,index,recover)
  local flight=storage.drone_flights and storage.drone_flights[index]
  if not flight then return end
  storage.drone_flights[index]=nil
  local entity=flight.entity
  local body=flight.body
  if player then
    local gui=player.gui.top[panel]
    if gui then gui.destroy() end
    player.set_shortcut_toggled(link,false)
    if player.controller_type==defines.controllers.remote and body.valid and player.character==body then
      player.set_controller{type=defines.controllers.character,character=body}
    end
  end
  if entity.valid then
    if recover and body.valid then
      local items=body.get_main_inventory()
      if items.insert{name=airframe,count=1}==0 then
        body.surface.spill_item_stack{position=body.position,stack={name=airframe,count=1},force=body.force}
      end
    end
    entity.destroy()
  end
end

function drone.toggle(player)
  local flights=storage.drone_flights or {}
  storage.drone_flights=flights
  if flights[player.index] then finish(player,player.index,true) return end
  local items=inventory(player)
  if not items or player.controller_type~=defines.controllers.character or player.driving then return end
  if items.get_item_count(tablet)==0 or items.get_item_count(airframe)==0 then
    player.print({"drone.needs-equipment"})
    return
  end
  local body=player.character
  local pos=body.position
  local entity=body.surface.create_entity{name=airframe,position={pos.x,pos.y-1.6},force=body.force}
  if not entity then return end
  items.remove{name=airframe,count=1}
  flights[player.index]={body=body,entity=entity,expires=game.tick+flight_time,ram_until=0,ready=0}
  reveal(flights[player.index])
  player.centered_on=entity
  rendering.draw_sprite{sprite="ae-drone-reticle",surface=entity.surface,target=entity,players={player},
    x_scale=0.85,y_scale=0.85,render_layer="light-effect"}
  player.set_shortcut_toggled(link,true)
  local gui=player.gui.top.add{type="frame",name=panel,direction="horizontal"}
  gui.add{type="sprite",sprite="ae-drone-reticle"}.style.size=32
  local telemetry=gui.add{type="flow",direction="vertical"}
  telemetry.add{type="label",name="status",caption={"drone.hud",60,65,0}}
  telemetry.add{type="label",name="instructions",caption={"drone.controls"}}
  player.play_sound{path="ae-drone-launch"}
end

function drone.aim(player,position,ram)
  local flight=storage.drone_flights and storage.drone_flights[player.index]
  if not flight or not position or not flight.entity.valid or player.surface~=flight.entity.surface
    or player.controller_type~=defines.controllers.remote then return end
  if ram and game.tick<flight.ready then return end
  if not ram and game.tick<flight.ram_until then return end
  local origin=flight.entity.position
  local length=distance(origin,position)
  if length<0.25 then return end
  if ram then
    local reach=math.min(12,length)
    flight.goal={x=origin.x+(position.x-origin.x)*reach/length,y=origin.y+(position.y-origin.y)*reach/length}
    flight.ram_until=game.tick+24
    flight.ready=game.tick+120
    player.play_sound{path="ae-drone-launch"}
  else
    flight.goal=position
  end
  player.centered_on=flight.entity
end

function drone.nudge(player,vector)
  local flight=storage.drone_flights and storage.drone_flights[player.index]
  if not flight or not flight.entity.valid or game.tick<flight.ram_until then return end
  local p=flight.entity.position
  flight.goal={x=p.x+vector[1]*0.88,y=p.y+vector[2]*0.88}
end

local function target_at(flight,position)
  local entity=flight.entity
  local best,nearest
  for _,target in ipairs(entity.surface.find_entities_filtered{
    position=position,radius=0.46,type={"unit","character","unit-spawner","turret","ammo-turret","electric-turret","fluid-turret","car","spider-vehicle"},
  }) do
    if target~=flight.body and target.health and target.destructible and target.force~=game.forces.neutral then
      local d=distance(position,target.position)
      if not best or d<nearest or (d==nearest and (target.unit_number or 0)<(best.unit_number or 0)) then
        best,nearest=target,d
      end
    end
  end
  return best
end

local function fly(player,flight)
  local entity,body=flight.entity,flight.body
  if not body.valid or not entity.valid or body.surface~=entity.surface or body.force~=entity.force then
    finish(player,player.index,false)
    return
  end
  if not player.connected or player.controller_type~=defines.controllers.remote or game.tick>=flight.expires then
    finish(player,player.index,true)
    return
  end
  if game.tick%10==0 then
    local gui=player.gui.top[panel]
    if gui then gui.children[2].status.caption={"drone.hud",math.ceil((flight.expires-game.tick)/60),math.ceil(entity.health),
        math.ceil(math.max(0,flight.ready-game.tick)/60)} end
  end
  if player.surface~=entity.surface then finish(player,player.index,true) return end
  reveal(flight)
  local origin=entity.position
  local camera=player.position
  local offset_x,offset_y=camera.x-origin.x,camera.y-origin.y
  local camera_moved=player.centered_on~=entity or math.abs(offset_x)+math.abs(offset_y)>0.01
  if camera_moved then player.centered_on=entity end
  local walking=player.walking_state
  if walking.walking and game.tick>=flight.ram_until then
    local angle=walking.direction*math.pi/8
    flight.goal={x=origin.x+math.sin(angle)*0.44,y=origin.y-math.cos(angle)*0.44}
  elseif camera_moved and game.tick>=flight.ram_until then
    local offset=math.sqrt(offset_x*offset_x+offset_y*offset_y)
    if offset>0.01 and offset<5 then
      flight.goal={x=origin.x+offset_x/offset*0.44,y=origin.y+offset_y/offset*0.44}
    end
  end
  if not flight.goal then return end
  local remaining=distance(origin,flight.goal)
  local ram=game.tick<flight.ram_until
  local step=math.min(remaining,ram and 1.12 or 0.44)
  if step<0.01 then flight.goal=nil return end
  local position={x=origin.x+(flight.goal.x-origin.x)*step/remaining,y=origin.y+(flight.goal.y-origin.y)*step/remaining}
  if distance(position,body.position)>flight_range then
    flight.goal=nil
    if game.tick>=(flight.range_notice or 0) then
      player.print({"drone.range"})
      flight.range_notice=game.tick+120
    end
    return
  end
  local surface=entity.surface
  if not surface.is_chunk_generated({math.floor(position.x/32),math.floor(position.y/32)}) then return end
  if ram then
    local middle={x=(origin.x+position.x)*0.5,y=(origin.y+position.y)*0.5}
    local target=target_at(flight,middle) or target_at(flight,position)
    if target then
      local force=entity.force
      if target.force==force or force.get_friend(target.force) or target.force.get_friend(force)
        or force.get_cease_fire(target.force) or target.force.get_cease_fire(force) then
        player.play_sound{path="ae-drone-bump"}
        player.create_local_flying_text{text={"drone.bump"},position=position}
        flight.goal=nil
        flight.ram_until=0
      else
        surface.create_entity{name="explosion",position=position}
        surface.play_sound{path="ae-drone-impact",position=position}
        target.damage(ram_damage,force,"impact",entity)
        finish(player,player.index,false)
      end
      return
    end
  end
  if entity.teleport(position) and game.tick%6==0 then
    rendering.draw_circle{surface=surface,target=origin,radius=ram and 0.27 or 0.14,
      color={0.28,0.87,1,0.72},filled=true,time_to_live=14}
  end
end

function drone.tick()
  for index,flight in pairs(storage.drone_flights or {}) do
    local player=game.get_player(index)
    if player then fly(player,flight) else finish(nil,index,false) end
  end
end

function drone.remove(index)
  finish(nil,index,false)
end

return drone
