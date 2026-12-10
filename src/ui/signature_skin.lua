-- Three native visual systems. Shared drawing only, no game or settings mutation.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
M.txt=require("ui.modern_skin").txt
function M.id() return T.style.layout end
function M.name() return ({cinema="CINEMA",terminal="TERMINAL",sakura="SAKURA"})[M.id()] or "" end
function M.line(c,w,...)
  G.color(c);lg.setLineWidth(w or 1);lg.line(...);lg.setLineWidth(1)
end
function M.poly(c,...)
  G.color(c);lg.polygon("fill",...)
end
function M.sun(x,y,r,c)
  G.color(c);lg.circle("fill",x,y,r,48)
end
function M.origami(x,y,s)
  local c=T.c.accent
  M.poly(c,x,y,x+34*s,y+19*s,x+18*s,y+24*s)
  M.poly(T.c.accent2,x+34*s,y+19*s,x+60*s,y-5*s,x+53*s,y+29*s)
  M.poly(c,x+34*s,y+19*s,x+53*s,y+29*s,x+33*s,y+42*s)
  M.poly(T.c.dim,x+33*s,y+42*s,x+19*s,y+51*s,x+24*s,y+28*s)
end
function M.background()
  lg.clear(T.c.bg0)
  local id=M.id()
  if id=="cinema" then
    for i=22,1,-1 do
      G.color(T.c.accent2,.018)
      lg.ellipse("fill",560,60,18*i,10*i,40)
    end
    for i=0,12 do
      G.rect(0, i*36,640,2,T.c.accent,0,.022)
    end
    G.rect(0,442,640,38,T.c.black)
  elseif id=="terminal" then
    for x=0,640,20 do G.rect(x,0,1,480,T.c.line,0,.16) end
    for y=0,480,20 do G.rect(0,y,640,1,T.c.line,0,.16) end
    for y=2,480,4 do G.rect(0,y,640,1,T.c.black,0,.16) end
    G.frame(5,5,630,470,T.c.line,0,1)
  else
    -- Paper fibres, sun and folded-paper shapes; all drawn once to a canvas.
    for i=0,67 do
      local x=(i*97)%640;local y=(i*53)%480
      G.rect(x,y,15+(i%7)*9,1,T.c.accent2,0,.08)
    end
    for i=0,4 do
      G.color(T.c.accent,.025)
      lg.circle("fill",560,92,55+i*19,48)
    end
    for j=0,3 do
      G.color(T.c.accent2,.08);lg.setLineWidth(1)
      for i=0,7 do lg.arc("line","open",480+i*25,438+j*12,22,math.pi,2*math.pi,20) end
    end
    G.rect(0,0,8,480,T.c.accent)
  end
end
function M.panel(x,y,w,h,o)
  if w<2 or h<2 then return end
  o=o or {};local c=o.border or T.c.line;local on=(o.lw or 1)>1
  local id=M.id()
  if id=="cinema" then
    G.rect(x+2,y+3,w,h,T.c.shadow,6)
    G.rect(x,y,w,h,o.bg or T.c.bg1,o.r or 6)
    G.frame(x,y,w,h,c,o.r or 6,on and 2 or 1)
    if on and w>14 and h>5 then G.rect(x+7,y+h-4,w-14,3,T.c.accent,1) end
  elseif id=="terminal" then
    G.rect(x,y,w,h,o.bg or T.c.bg1,0)
    G.frame(x,y,w,h,c,0,on and 2 or 1)
    if h>14 and w>20 then
      G.rect(x+3,y+3,8,2,c);G.rect(x+3,y+3,2,8,c)
      G.rect(x+w-11,y+h-5,8,2,c);G.rect(x+w-5,y+h-11,2,8,c)
    end
  else
    G.rect(x+2,y+3,w,h,T.c.shadow,1)
    G.rect(x,y,w,h,o.bg or T.c.bg1,2)
    G.frame(x,y,w,h,c,2,on and 2 or 1)
    if h>18 then G.rect(x+1,y+5,on and 4 or 2,h-10,on and T.c.accent or T.c.line) end
    if w>28 and h>24 then M.poly(T.c.bg2,x+w-13,y+1,x+w-1,y+1,x+w-1,y+13) end
  end
end
function M.card(x,y,w,h,on,k,r,tint)
  M.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or tint or T.c.line,lw=on and 2 or 1,r=r})
  return G.card_palette(on),x,y,w,h
end
function M.header(title,right)
  G.rect(0,0,640,41,T.c.bg1)
  G.logo(10,1,"header",1)
  local id=M.id()
  G.rect(163,8,1,25,T.c.line)
  if id=="terminal" then M.txt(">",173,9,20,19,T.c.accent,true) end
  M.txt(title or "",id=="terminal" and 195 or 177,9,right and 257 or 330,19,T.c.text,true)
  if right and right~="" then M.txt(right,454,13,90,11,T.c.dim,false,"right") end
  M.txt(require("core.clock").time(),550,10,76,16,T.c.text,true,"right")
  G.rect(0,40,640,1,T.c.line)
  G.rect(0,40,id=="sakura" and 8 or 158,2,T.c.accent)
end
function M.progress(x,y,w,h,frac,c)
  if w<5 or h<3 then return end
  c=c or T.c.accent
  G.rect(x,y,w,h,T.c.bg2, M.id()=="cinema" and h/2 or 1)
  G.frame(x,y,w,h,T.c.line,1,1)
  local n=math.max(0,math.min(w-4,(w-4)*frac))
  if n<=0 then return end
  if M.id()=="terminal" then
    for i=0,math.ceil(n/7)-1 do
      local rem=math.min(5,n-i*7)
      if rem>0 then G.rect(x+2+i*7,y+1,rem,h-2,c) end
    end
  else G.rect(x+2,y+1,n,h-2,c,M.id()=="cinema" and (h-2)/2 or 0) end
end
return M
