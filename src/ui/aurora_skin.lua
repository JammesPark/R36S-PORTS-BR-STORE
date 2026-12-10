-- Shared approved light skin for Aurora and Metro 360 only.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
M.txt=require("ui.modern_skin").txt
local white={1,1,1,1}
function M.metro()return T.style.layout=="metro360" end
function M.gradient(x,y,w,h,a,b,r)
  if w<=0 or h<=0 then return end
  G.rect(x,y,w,h,b,r or 0)
  for i=0,11 do local t=i/11
    G.rect(x,y+h*i/12,w,h/12+1,{a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t,1},0)
  end
end
-- Same rectangular green tile used in Metro home and the two content centres.
function M.tile(x,y,w,h,on)
  local a=on and {.62,.81,.37,1} or {.46,.68,.22,1}
  local b=on and {.49,.70,.27,1} or {.32,.53,.16,1}
  M.gradient(x,y,w,h,a,b)
  G.frame(x,y,w,h,T.c.accent,0,1)
  if on then
    G.frame(x-3,y-3,w+6,h+6,T.c.accent,0,2)
    G.frame(x+2,y+2,w-4,h-4,white,0,1,.85)
  end
  return on and T.c.text or white
end
function M.background()
  lg.clear(T.c.bg0)
  M.gradient(0,0,640,480,T.c.bg1,T.c.bg0,0)
  for i=24,1,-1 do G.color(white,.025);lg.ellipse("fill",325,190,i*16,i*10,32) end
end
function M.panel(x,y,w,h,o)
  if w<2 or h<2 then return end
  o=o or {};local on=(o.lw or 1)>1
  local c=o.border or T.c.line
  G.rect(x+1,y+2,w,h,T.c.shadow,4)
  G.rect(x,y,w,h,o.bg or T.c.bg1,4)
  G.frame(x,y,w,h,c,4,on and 2 or 1)
end
function M.card(x,y,w,h,on,k,r,tint)
  M.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or tint or T.c.line,lw=on and 2 or 1})
  return G.card_palette(on),x,y,w,h
end
function M.header(title,right,home)
  M.gradient(0,0,640,42,T.c.bg1,T.c.bg2)
  G.brand_in_box(3,2,100,37)
  M.txt(M.metro() and "GRIDLINE" or "VERTEX",94,14,46,9,T.c.text,true)
  G.rect(142,10,1,22,T.c.line)
  M.txt(title or "",154,11,home and 230 or right and 300 or 388,16,T.c.text,true)
  if right then M.txt(right,461,14,166,11,T.c.dim,false,"right")
  elseif not home then M.txt(require("core.clock").time(),550,13,76,13,T.c.dim,false,"right") end
  G.rect(0,41,640,1,T.c.line)
end
function M.progress(x,y,w,h,frac,c)
  if w<5 or h<3 then return end
  G.rect(x,y,w,h,T.c.bg2,2);G.frame(x,y,w,h,T.c.line,2,1)
  local fw=(w-4)*math.max(0,math.min(1,frac or 0))
  if fw>0 then G.rect(x+2,y+1,fw,h-2,c or T.c.accent,1) end
end
function M.strip(x,y,w,h,on)
  M.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
end
function M.paragraph(s,x,y,w,h)
  local f,ls,lh=G.fit_lines(T.f.body,s or "",w,h,true)
  G.clip(x,y,w,h)
  for i,l in ipairs(ls) do if (i-1)*lh+f:getHeight()<=h then G.text(f,l,x,y+(i-1)*lh,T.c.dim) end end
  G.unclip()
end
function M.case(p,cx,bottom,w,h,d,placeholder,reflect,focus)
  return require("ui.aurora_case").draw(p,cx,bottom,w,h,d,placeholder,reflect,focus)
end
return M
