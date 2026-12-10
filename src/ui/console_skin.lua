-- Native console-inspired graphics; no borrowed firmware assets.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
M.txt=require("ui.modern_skin").txt
function M.id() return T.style.layout end
function M.name() return ({xbox360metro="ORBIT",seriesx="SERIES X",ps4="PS4",ps5="PS5",aurora="VERTEX"})[M.id()] or "" end
local white={1,1,1,1}
function M.background()
  lg.clear(T.c.bg0)
  local id=M.id()
  if id=="xbox360metro" then
    for y=0,479,4 do G.rect(0,y,640,4,T.c.bg1,0,.35*y/480) end
    G.rect(0,0,640,5,T.c.accent)
  elseif id=="ps4" then
    for y=0,479,4 do G.rect(0,y,640,4,T.c.accent2,0,.04+.20*y/480) end
    for i=0,8 do
      G.color(T.c.accent2,.09);lg.setLineWidth(2)
      local pts={}
      for x=0,640,16 do pts[#pts+1]=x;pts[#pts+1]=340+i*9+42*math.sin(x/180+i*.12) end
      lg.line(pts)
    end
    lg.setLineWidth(1)
  else
    for i=22,1,-1 do G.color(T.c.accent2,.018);lg.ellipse("fill",495,60,18*i,12*i,40) end
    if id=="ps5" then
      for i=1,45 do G.color(T.c.accent,.12+(i%4)*.04);lg.circle("fill",(i*137)%640,(i*73)%480,1+i%2) end
    elseif id=="aurora" then
      for i=1,7 do G.color(T.c.accent,.065);lg.setLineWidth(1);lg.line(0,370+i*12,320,340+i*4,640,370+i*12) end
    end
  end
end
function M.panel(x,y,w,h,o)
  if w<2 or h<2 then return end
  o=o or {};local id=M.id();local c=o.border or T.c.line;local on=(o.lw or 1)>1
  local r=id=="xbox360metro" and 0 or id=="ps5" and 10 or id=="seriesx" and 7 or 3
  if id~="xbox360metro" then G.rect(x+2,y+3,w,h,T.c.shadow,r) end
  G.rect(x,y,w,h,o.bg or T.c.bg1,r)
  if on and id~="xbox360metro" then G.frame(x-2,y-2,w+4,h+4,T.c.accent,r+2,1,.5) end
  G.frame(x,y,w,h,on and T.c.accent or c,r,on and 2 or 1)
end
function M.card(x,y,w,h,on,k,r,tint)
  M.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or tint or T.c.line,lw=on and 2 or 1})
  return G.card_palette(on),x,y,w,h
end
function M.header(title,right)
  G.rect(0,0,640,41,T.c.bg1,0,.96)
  G.logo(10,1,"header",1)
  G.rect(156,8,1,25,T.c.line)
  M.txt(title or "",169,9,right and 267 or 364,20,T.c.text,true)
  if right then M.txt(right,443,13,96,11,T.c.dim,false,"right") end
  M.txt(require("core.clock").time(),550,10,76,16,T.c.text,true,"right")
  G.rect(0,40,640,1,T.c.line)
  G.rect(0,40,152,2,T.c.accent)
end
function M.progress(x,y,w,h,frac,c)
  if w<5 or h<3 then return end
  local r=M.id()=="xbox360metro" and 0 or h/2
  G.rect(x,y,w,h,T.c.bg2,r)
  G.frame(x,y,w,h,T.c.line,r,1)
  local fw=(w-4)*frac
  if fw>0 then G.rect(x+2,y+1,fw,h-2,c or T.c.accent,r) end
end
-- CoverFlow perspective via a bounded affine shear, with no per-frame mesh allocation.
function M.flow(p,draw,x,y,w,h,d)
  local image=not p.builtin and require("core.covers").get(p) or nil
  if image then
    lg.push();lg.translate(x+w/2,y+h/2)
    lg.shear(0,d==0 and 0 or (d<0 and .15 or -.15))
    lg.setColor(1,1,1,d==0 and 1 or .87)
    lg.draw(image,-w/2,-h/2,0,w/image:getWidth(),h/image:getHeight())
    G.rect(-w/2-4,-h/2,4,h,T.c.shadow)
    lg.pop()
  else draw(p,x,y,w,h) end
  if d==0 then G.frame(x-2,y-2,w+4,h+4,T.c.accent,2,2) end
end
return M
