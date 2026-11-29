local fx = {}
local colors = {lightning={0.55,0.76,1}, mend={0.32,1,0.58}, dash={0.81,0.48,1}, frost={0.54,0.91,1}}

local function line(effect, a, b, width)
  rendering.draw_line{surface=effect.surface, from=a, to=b, color=colors[effect.name], width=width, time_to_live=5}
end

local function point(origin, radius, angle)
  return {x=origin.x+radius*math.cos(angle), y=origin.y+radius*math.sin(angle)}
end

local function frame(effect)
  local n, a, b = effect.frame, effect.origin, effect.destination
  local t = n / 6
  if effect.name == "lightning" or effect.name == "dash" then
    local dx, dy = b.x-a.x, b.y-a.y
    local length = math.max(1, math.sqrt(dx*dx+dy*dy))
    local previous = a
    for i=1,8 do
      local u = i/8
      local offset = math.sin(math.pi*u)*math.sin(i*2.4+n*2)*(1-t)
      local next_point = {x=a.x+dx*u-dy/length*offset, y=a.y+dy*u+dx/length*offset}
      if effect.name == "lightning" or u >= t then
        line(effect, previous, next_point, 1+3*(1-t))
      end
      previous = next_point
    end
  else
    local radius = effect.radius*(0.15+0.85*t)
    rendering.draw_circle{surface=effect.surface, target=a, radius=radius, color=colors[effect.name],
      width=3, filled=false, time_to_live=5}
    for i=1,8 do
      local angle = i*math.pi/4
      if effect.name == "mend" then
        local p = point(a, 1.4-0.7*t, angle+t)
        p.y = p.y-t
        line(effect, point(p,0.11,0), point(p,0.11,math.pi), 2)
        line(effect, point(p,0.11,math.pi/2), point(p,0.11,-math.pi/2), 2)
      else
        local tip = point(a,radius,angle)
        line(effect, tip, point(tip,0.6,angle+2.6), 2)
        line(effect, tip, point(tip,0.6,angle-2.6), 2)
      end
    end
  end
end

function fx.play(name, surface, origin, destination, radius)
  storage.spell_effects = storage.spell_effects or {}
  local effect = {name=name, surface=surface, origin=origin, destination=destination, radius=radius, frame=1}
  frame(effect)
  table.insert(storage.spell_effects,effect)
end

script.on_nth_tick(4,function()
  local effects = storage.spell_effects
  if not effects then return end
  for i=#effects,1,-1 do
    local effect = effects[i]
    if effect.surface.valid and effect.frame < 6 then
      effect.frame = effect.frame+1
      frame(effect)
    else
      table.remove(effects,i)
    end
  end
  if #effects == 0 then storage.spell_effects = nil end
end)

return fx