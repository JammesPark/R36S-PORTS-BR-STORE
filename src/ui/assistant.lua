-- Articulated R36S companion. Keep a native fallback for GPUs without depth.
local T = require("ui.theme")
local G = require("ui.gfx")
local lg = love.graphics

local AV = {}
local model, failed
-- Bounds include the icon and the longest localized Exit caption in Rebel.
local REBEL_EXIT={326,536}
local function anim() return App and App.animations and App.animations() end

local function load3d()
  if failed then return nil end
  if model then return model end
  local R = require("core.assistant3d.render")
  if not R.available() then failed = true; return nil end
  local m, err = require("core.assistant3d.loader").load("assets/assistant/consolinho.glb")
  if not m then
    failed = true
    pcall(function() require("lib.util").log("assistente 3D: modelo falhou:", tostring(err)) end)
    return nil
  end
  model = m
  return m
end

function AV.uses_3d() return load3d() ~= nil end

local CAM = { dist = 3.3, target_y = 0.66, pitch = 0.12 }
local FRAME_W, FRAME_H = 1.5, 1.95     -- area visivel (unidades) -> proporcao do canvas

-- Anchor the boots to feet_y, including the idle animation.
local function ground(pose,o)
  if not o.grounded then return pose end
  local stride=o.stride or 0
  pose.root={ty=.024*math.abs(stride),rz=-.025*stride}
  for _,side in ipairs({"l","r"}) do
    local beat=(side=="l" and 1 or -1)*stride
    pose["boot_"..side]={ty=.084*math.max(0,beat),tz=.105*beat,rx=.24*beat}
    local hand=pose["hand_"..side]
    hand.tz=(hand.tz or 0)-.13*beat
  end
  return pose
end

function AV.draw(cx, feet_y, h, o)
  o = o or {}
  local A = require("core.assistant")
  local m = load3d()
  if m then
    local R = require("core.assistant3d.render")
    local Anim = require("core.assistant3d.anim")
    local ctl = A.ctl()
    local pose = ground(Anim.pose(ctl, anim()),o)
    -- Connect shoulders to the animated hands without changing the input
    -- controller, timers or the gestures used by the local knowledge base.
    for _,side in ipairs({"l","r"}) do
      local sign=side=="l" and -1 or 1
      local hand=pose["hand_"..side]
      local dx=sign*.129+(hand.tx or 0)
      local dy=-.189+(hand.ty or 0)
      local dz=.04+(hand.tz or 0)
      local span=math.sqrt(dx*dx+dy*dy)
      pose["arm_"..side]={rz=math.atan2(dx,-dy),rx=-math.atan2(dz,span),
        sy=math.sqrt(span*span+dz*dz)/.23}
    end
    pose.mouth={sy=pose.eyes_closed and .22 or pose.talking and (1.15+.48*math.sin(9*ctl.time)) or 1}
    local ch = math.floor(h * 1.25)
    local cw = math.floor(ch * FRAME_W / FRAME_H)
    local ss = (h < 120) and 2 or 1
    local key = o.key or "corner"
    local okr, cv = pcall(R.render, key, cw, ch, ss, function(w, hh)
      R.draw(m, pose, { yaw = o.yaw or -0.2, aspect = w / hh, dist = CAM.dist, target_y = CAM.target_y,
        pitch = CAM.pitch, outline = true, outline_w = 0.008 })
    end)
    if okr and cv then
      -- Project the origin with the same lens as the model.
      local cam = { aspect = cw / ch, dist = CAM.dist, target_y = CAM.target_y, pitch = CAM.pitch }
      local fx, fy = R.project(cam, 0, -0.02, 0, cw, ch)
      lg.setColor(0, 0, 0, 0.25)
      lg.ellipse("fill", cx, feet_y + 2, h * 0.18, math.max(2, h * 0.03))
      lg.setColor(1, 1, 1, o.alpha or 1)
      lg.draw(cv, cx - fx, feet_y - fy, 0, 1 / ss, 1 / ss)
      return true
    end
    failed = true
  end
  -- Two-dimensional renderer with the same eye and gesture state.
  local pose=ground(require("core.assistant3d.anim").pose(A.ctl(),anim()),o)
  local function c(s)
    local rgb=T.parse_hex(s)
    lg.setColor(rgb[1],rgb[2],rgb[3],(rgb[4] or 1)*(o.alpha or 1))
  end
  local function box(x,y,w,ht,r,col) c(col);lg.rectangle("fill",x,y,w,ht,r,r) end
  local function dot(x,y,r,col) c(col);lg.circle("fill",x,y,r) end
  lg.push("all")
  lg.translate(cx,feet_y-h-(pose.root and pose.root.ty or 0)*h*.7)
  lg.scale(h/135)
  for _,d in ipairs({-1,1}) do
    local hand=pose[d==-1 and "hand_l" or "hand_r"]
    local x,y=48*d+100*(hand.tx or 0),87-100*(hand.ty or 0)
    local beat=d*(o.stride or 0)
    x=x+beat*7
    local lift=math.max(0,-beat)*9
    c("#56305F");lg.setLineWidth(7);lg.line(d*32,69,x,y)
    dot(x,y,8,"#EFEAFF")
    box(d*15-4,100,8,31-lift,3,"#492C77");box(d*16-11-6*beat,121-lift,22,12,5,"#8450CB")
  end
  box(-37,1,74,108,9,"#C6A4FF");box(-35,3,70,104,8,"#8147CC")
  box(-31,8,62,49,5,"#101528")
  local eye=pose.eyes_closed and 2 or pose.eyes_happy and 5 or 13
  for _,d in ipairs({-1,1}) do
    box(d*12-3+6*(o.look or 0),29-eye/2,6,eye,3,pose.alert and "#FF694B" or "#62F5FF")
    dot(d*21,92,9,"#191A30");dot(d*21,92,6,"#3C3759")
  end
  c("#62F5FF");lg.setLineWidth(2);lg.arc("line","open",0,37,7,.38,2.76)
  box(-31,68,20,7,1,"#14122E");box(-24,61,7,20,1,"#14122E")
  for i,col in ipairs({"#FF6570","#5577FF","#6CEA8B","#6CF3FF"}) do
    local a=(i-1)*math.pi/2;dot(21+8*math.cos(a),71+8*math.sin(a),3.8,col)
  end
  lg.pop()
  return true
end

local Patrol=require("core.assistant.patrol")
local state=Patrol.new()
state.x,state.dir=T.W-28,-1
local entered,last
local hidden={achievements=true,splash=true,disclaimer=true,language=true,
  textinput=true,padtest=true,tester=true,analog=true,assistant=true}
function AV.visible()
  local A=package.loaded["core.assistant"]
  if not A or not A.enabled() then entered,last=nil,nil;return false end
  local cur=App.current()
  return cur and not hidden[cur.name] and not (cur.name=="birthday" and cur.p and cur.p.first)
    and not (cur.name=="about" and (cur.show_qr or cur.show_pix))
end

-- Keep the entire bubble to the side with more room. Paginate long speech
-- using actual font metrics. The speaker stands still for every page.
local page
function AV.bubble(text,cx,top,feet)
  local A=package.loaded["core.assistant"]
  local b=A.bubble
  local f=T.base_font(T.f.small)
  local right=cx<=T.W/2
  local gap=math.ceil((feet-top)*.5)+10
  local limit=math.min(320,math.floor((right and T.W-cx or cx)-gap-6))
  local lh=f:getHeight()
  if not page or page.b~=b or page.text~=text or page.limit~=limit or page.f~=f then
    local w,lines=f:getWrap(text,limit-18)
    local count=math.max(1,#lines)
    page={b=b,text=text,limit=limit,f=f,w=math.min(limit,math.max(38,math.ceil(w)+18)),lines=lines,count=count}
    b.t=math.max(b.t or 0,count*2.8)
    page.duration=b.t
  end
  local index=1+math.min(page.count-1,math.max(0,math.floor((1-b.t/page.duration)*page.count)))
  local w,h=page.w,lh+6
  local x=right and cx+gap or cx-gap-w
  local y=feet-h-2
  local tip=right and x or x+w
  lg.setColor(.94,.97,1,.99)
  lg.rectangle("fill",x,y,w,h,8,8)
  lg.setColor(.35,.85,1,1)
  lg.setLineWidth(1)
  lg.rectangle("line",x,y,w,h,8,8)
  lg.setColor(.94,.97,1,.99)
  lg.polygon("fill",tip,y+h/2-5,tip,y+h/2+5,tip+(right and -8 or 8),y+h/2)
  G.text(f,page.lines[index] or "",x+9,y+3,{.08,.1,.16})
end

function AV.draw_corner()
  if not AV.visible() or App.capturing or App.dialog then last=nil;return end
  local popup=package.loaded["ui.achv_popup"]
  if popup and popup.t0 then last=nil;return end
  local A=package.loaded["core.assistant"]
  local now=App.t or 0
  entered=entered or now
  local dt=last and now-last or 0
  last=now
  local animated=anim()
  local t=animated and math.min(1,math.max(0,(now-entered)/.42)) or 1
  local speak=A.bubble and A.talk()~="off"
  local size=A.get("size")
  local h=({small=44,medium=56,large=68})[size] or 56
  -- Keep the second row of covers visible and leave the original footer intact.
  if App.current().name=="store" then h=({small=36,medium=41,large=46})[size] or 41 end
  local margin=math.max(28,math.ceil(h*.54))
  local sleeping=not speak and A.sleeping()
  local guard=App.current().name=="menu" and T.style.layout=="rebel" and REBEL_EXIT
  local pose=Patrol.advance(state,dt,T.W,A.get("motion"),animated and t>=1,speak,sleeping,margin,guard)
  local cx=math.floor(state.x+.5)
  local feet=T.H-38
  -- Enter from the edge without crossing the button hints.
  local offset=math.floor((h+28)*(1-t)^3)
  AV.draw(cx+(cx>T.W/2 and offset or -offset),feet,h,pose)
  if t>=1 and sleeping then
    local dx=cx>T.W/2 and -1 or 1
    local x=cx+dx*(math.ceil(h*.45)+5)
    local y=feet-27
    lg.setColor(T.c.text)
    lg.setLineWidth(1.5)
    lg.line(x-3,y,x+3,y,x-3,y+6,x+3,y+6)
    x,y=x+dx*9,y-9
    lg.line(x-4,y,x+4,y,x-4,y+8,x+4,y+8)
    lg.setLineWidth(1)
  end
  if t>=1 and speak then AV.bubble(A.bubble.text,cx,feet-h,feet) else page=nil end
  return true
end

return AV
