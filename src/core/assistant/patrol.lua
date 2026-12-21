-- Move only the companion, in the same coordinates as the menu.
local M={}
function M.new()
  return {x=0,dir=1,step=0,walk=4,pause=0}
end
local REST=7
function M.advance(p,dt,width,mode,animated,speaking,sleeping,margin,guard)
  local left=margin or 28
  local right=width-left
  p.x=math.min(right,math.max(left,p.x))
  -- Fade just while crossing a protected label. A spoken line or sleep
  -- still freezes the position, including in the middle of a crossing.
  local function coverage()
    if not guard then return 0 end
    return math.max(0,math.min(1,(p.x-guard[1])/18,(guard[2]-p.x)/18))
  end
  local stride,look=0,0
  if mode=="fixed" then
    p.x,p.dir,p.pause=right,-1,0
  elseif animated and not speaking and not sleeping and dt>0 then
    dt=math.min(.1,math.max(0,dt))
    if p.pause>0 then
      p.pause=math.max(0,p.pause-dt)
      if p.pause<3 then look=math.sin(2*math.pi*p.pause/3) end
    else
      local dx=dt*34
      -- Rest on the near side first instead of walking two stretches in a row.
      if guard and p.walk<3 then
        local edge=p.dir<0 and guard[2] or guard[1]
        local distance=(edge-p.x)*p.dir
        if distance>0 and distance<=dx then dx,p.walk=distance,0 end
      end
      p.x=p.x+dx*p.dir
      p.walk=p.walk-dt
      p.step=p.step+dx*math.pi/16
      stride=math.sin(p.step)
      if p.x>=right or p.x<=left or (p.walk<=0 and coverage()==0) then
        if p.x>=right then p.dir=-1 elseif p.x<=left then p.dir=1 end
        p.x=math.min(right,math.max(left,p.x))
        p.pause,p.walk,p.step,stride=REST,4,0,0
      end
    end
  end
  local yaw=(sleeping or speaking or mode=="fixed" or not animated) and -.12
    or (p.pause>0 and look*.36 or p.dir*.52)
  return {key="corner",stride=stride,look=look,yaw=yaw,grounded=true,alpha=1-.78*coverage()}
end
return M
