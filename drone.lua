local drone={}
local airframe="arcane-ram-drone"
local tablet="arcane-drone-tablet"
local link="arcane-drone-link"
local panel="ae_drone_view"
local flight_time=60*60
local flight_range=90
local ram_damage=180
local blast_radius=2.5
local splash_damage=90
local collision_types={"unit","character","unit-spawner","turret","ammo-turret","electric-turret","fluid-turret","car","spider-vehicle"}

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

local feed_name="ae_drone_video"
local feed_zoom=0.85

local function video(player,flight)
  local screen=player.gui.screen
  local feed=screen[feed_name]
  if not feed then
    feed=screen.add{type="camera",name=feed_name,position=flight.entity.position,
      surface_index=flight.entity.surface.index,zoom=feed_zoom}
  end
  local resolution,scale=player.display_resolution,player.display_scale
  if flight.video_width~=resolution.width or flight.video_height~=resolution.height or flight.video_scale~=scale then
    local top=math.floor(112*scale)
    feed.location={0,top}
    local w,h=math.floor(resolution.width/scale),math.max(100,math.floor((resolution.height-top)/scale)-62)
    feed.style.size={w,h}
    feed.tags={width=w,height=h}
    flight.video_width,flight.video_height,flight.video_scale=resolution.width,resolution.height,scale
  end
  return feed
end

function drone.video_input(player,event,ram)
  local feed=player.gui.screen[feed_name]
  if not feed or (event.in_gui and event.element~=feed) then return end
  local mouse=event.cursor_display_location
  local loc=feed.location
  local scale=player.display_scale
  local x,y=mouse.x-loc.x,mouse.y-loc.y
  local w,h=feed.tags.width*scale,feed.tags.height*scale
  if x<0 or y<0 or x>w or y>h then return end
  local center=feed.position
  drone.aim(player,{x=center.x+(x-w/2)/(32*feed_zoom),y=center.y+(y-h/2)/(32*feed_zoom)},ram)
end

local function finish(player,index,recover)
  local flight=storage.drone_flights and storage.drone_flights[index]
  if not flight then return end
  storage.drone_flights[index]=nil
  local entity=flight.entity
  local body=flight.body
  if flight.camera and flight.camera.valid then flight.camera.destroy() end
  if player then
    local gui=player.gui.top[panel]
    if gui then gui.destroy() end
    local feed=player.gui.screen[feed_name]
    if feed then feed.destroy() end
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
  player.set_controller{type=defines.controllers.remote,position=pos,surface=entity.surface}
  video(player,flights[player.index])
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
    flight.entity.surface.play_sound{path="ae-drone-boost",position=origin}
  else
    flight.goal=position
  end
  -- Steering does not reset the view.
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
    position=position,radius=0.46,type=collision_types,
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

local function detonate(flight, primary, impact)
  local entity=flight.entity
  local surface,force=entity.surface,entity.force
  local nearby=surface.find_entities_filtered{position=impact,radius=blast_radius,type=collision_types}
  surface.create_entity{name="ae-drone-explosion",position=impact}
  surface.play_sound{path="ae-drone-impact",position=impact}
  rendering.draw_animation{animation="ae-drone-shockwave",surface=surface,target=impact,
    render_layer="light-effect",animation_offset=-game.tick*0.5,animation_speed=0.5,time_to_live=24}
  primary.damage(ram_damage,force,"impact",entity)
  for _,target in ipairs(nearby) do
    if target.valid and target~=primary and target.health and target.destructible and target.force~=game.forces.neutral then
      local falloff=math.max(0,1-distance(impact,target.position)/blast_radius)
      if falloff>0 then target.damage(splash_damage*falloff,force,"explosion",entity) end
    end
  end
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
  if flight.camera and flight.camera.valid then flight.camera.destroy() end
  local feed=video(player,flight)
  local center=feed.position
  local dx,dy=origin.x-center.x,origin.y-center.y
  local separation=math.sqrt(dx*dx+dy*dy)
  -- A soft inner zone absorbs small corrections. A damped velocity follows long turns.
  local gain=math.max(0,1-1.6/math.max(1.6,separation))
  local vx=(flight.view_vx or 0)*0.90+dx*gain*0.0032
  local vy=(flight.view_vy or 0)*0.90+dy*gain*0.0032
  local speed=math.sqrt(vx*vx+vy*vy)
  local limit=math.max(1,speed/0.18)
  flight.view_vx,flight.view_vy=vx/limit,vy/limit
  feed.position={center.x+flight.view_vx,center.y+flight.view_vy}
  local raw=player.position
  local previous=flight.input_position or raw
  local offset_x,offset_y=raw.x-previous.x,raw.y-previous.y
  flight.input_position=raw
  local camera_moved=offset_x~=0 or offset_y~=0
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
  local ram=game.tick<flight.ram_until
  local dx,dy=0,0
  if flight.goal then
    dx,dy=flight.goal.x-origin.x,flight.goal.y-origin.y
    local length=math.sqrt(dx*dx+dy*dy)
    local limit=ram and 0.56 or 0.15
    if length<=limit then flight.goal=nil end
    if length>limit then dx,dy=dx*limit/length,dy*limit/length end
  end
  local vx,vy=flight.vx or 0,flight.vy or 0
  local blend=ram and 1 or 0.12
  vx,vy=vx+(dx-vx)*blend,vy+(dy-vy)*blend
  if math.abs(vx)+math.abs(vy)<0.008 then vx,vy=0,0 end
  flight.vx,flight.vy=vx,vy
  local heading=flight.heading or 0
  if vx*vx+vy*vy>0.0004 then
    local wanted=math.atan2(vx,-vy)/(2*math.pi)
    heading=(heading+((wanted-heading+0.5)%1-0.5)*0.16)%1
  end
  flight.heading=heading
  local direction=math.floor(heading*32+0.5)%32
  if not flight.model or not flight.model.valid or flight.direction~=direction then
    if flight.model and flight.model.valid then flight.model.destroy() end
    flight.model=rendering.draw_animation{animation="ae-flight-"..direction,animation_speed=0.42,
      target=entity,surface=entity.surface,render_layer="air-object"}
    flight.direction=direction
  end
  local bank=math.min(1,math.abs(vx)*5)
  flight.model.y_scale=1-bank*0.12
  flight.model.target={entity=entity,offset={0,-0.09+0.045*math.sin(game.tick/11)}}
  if vx==0 and vy==0 then return end
  local position={x=origin.x+vx,y=origin.y+vy}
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
      detonate(flight,target,target.position)
      finish(player,player.index,false)
      return
    end
  end
  if entity.teleport(position) and game.tick%6==0 then
    rendering.draw_circle{surface=surface,target=origin,radius=ram and 0.27 or 0.14,
      color=ram and {1,0.56,0.18,0.82} or {0.28,0.87,1,0.72},filled=true,time_to_live=14}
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
