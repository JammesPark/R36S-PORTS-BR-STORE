-- FRAME and Prism: native drawing primitives. No remote executable code.
local T=require("ui.theme")
local G=require("ui.gfx")
local I=require("lib.i18n")
local lg=love.graphics
local M={}
local function rgb(r,g,b) return {r/255,g/255,b/255,1} end
M.ink=rgb(21,26,23); M.lime=rgb(200,250,83); M.paper=rgb(244,244,236)
M.forest=rgb(23,58,44); M.white=rgb(255,255,255); M.purple=rgb(156,123,255)
function M.frame() return T.style.layout=="frame" end
function M.txt(s,x,y,w,n,c,bold,align)
  if w<4 then return end
  s=I.tr(tostring(s or ""))
  local key=bold and "bodyb" or "body"
  local font=T.text_font(key,n)
  while n>10 and font:getWidth(s)>w-2 do n=n-1;font=T.text_font(key,n) end
  local dx=0
  if align=="center" then dx=math.max(0,(w-font:getWidth(s))/2)
  elseif align=="right" then dx=math.max(0,w-font:getWidth(s)) end
  G.text_fit(font,s,x+dx,y,w-dx,c or T.c.text)
end
function M.mark(x,y,s,c)
  G.color(c or M.lime);lg.setLineWidth(3*s)
  lg.line(x+11*s,y,x,y,x,y+11*s)
  lg.line(x+25*s,y+14*s,x+25*s,y+25*s,x+14*s,y+25*s)
  lg.rectangle("fill",x+9*s,y+9*s,7*s,7*s);lg.setLineWidth(1)
end
function M.background()
  lg.clear(T.c.bg0)
  if M.frame() then
    G.rect(0,0,640,44,M.ink)
    G.rect(0,444,640,36,M.paper)
    for y=65,420,24 do G.rect(0,y,640,1,T.c.line,0,.28) end
  else
    -- A static cached gradient and individually drawn light trails.
    for i=22,1,-1 do
      G.color(T.c.accent2,.028)
      lg.ellipse("fill",572,67,14*i,10*i,32)
      G.color(T.c.accent,.018)
      lg.ellipse("fill",110,421,17*i,9*i,32)
    end
    for i=0,13 do
      G.color(i%3==0 and T.c.accent or T.c.accent2,.10)
      lg.setLineWidth(1)
      lg.line(0,295+i*10,128,275+i*10,640,140+i*15)
    end
    G.frame(3,3,634,474,M.purple,12,1,.65)
  end
end
function M.panel(x,y,w,h,o)
  if w<2 or h<2 then return end
  o=o or {}
  local selected=(o.lw or 1)>1
  if M.frame() then
    G.rect(x+2,y+3,w,h,T.c.shadow,3)
    G.rect(x,y,w,h,o.bg or T.c.bg1,3)
    G.frame(x,y,w,h,o.border or T.c.line,3,selected and 2 or 1)
    if selected and h>15 then G.rect(x+1,y+4,3,h-8,M.forest,0) end
  else
    local c=o.border or T.c.accent2
    if selected then
      for i=3,1,-1 do G.frame(x-i,y-i,w+2*i,h+2*i,c,9+i,1,.14) end
    end
    G.rect(x,y,w,h,o.bg or T.c.bg1,o.r or 9,.96)
    G.frame(x,y,w,h,c,o.r or 9,selected and 2 or 1)
    if selected and w>12 and h>12 then G.frame(x+2,y+2,w-4,h-4,M.white,6,1,.32) end
  end
end
function M.card(x,y,w,h,on,k,r,tint)
  local c=M.frame() and M.forest or (on and T.c.accent or tint or T.c.accent2)
  local bg=M.frame() and (on and M.lime or T.c.bg1) or (on and T.c.bg3 or T.c.bg1)
  M.panel(x,y,w,h,{bg=bg,border=on and c or (M.frame() and T.c.line or c),lw=on and 2 or 1,r=r})
  local p=G.card_palette(on)
  return p,x,y,w,h
end
function M.header(title,right)
  if M.frame() then
    G.rect(0,0,640,41,M.ink)
    G.brand_in_box(4,2,126,36)
    M.txt("FRAME",128,12,65,14,M.white,true)
    M.txt(title or "",199,10,right and 253 or 337,19,M.white,true)
    if right then M.txt(right,455,13,96,11,M.lime,false,"right") end
    M.txt(require("core.clock").time(),558,12,67,13,M.lime,true,"right")
    G.rect(0,40,640,1,M.forest)
  else
    G.rect(0,0,640,41,T.c.bg1)
    G.logo(12,1,"header",1)
    G.rect(174,8,1,24,M.purple,0,.7)
    M.txt(title or "",186,8,right and 290 or 349,20,T.c.text,true)
    if right then M.txt(right,478,13,69,11,T.c.dim,false,"right") end
    M.panel(552,6,75,29,{border=M.purple,r=14})
    M.txt(require("core.clock").time(),554,12,71,13,T.c.text,true,"center")
    G.rect(8,40,624,1,T.c.accent2,0,.8)
  end
end
function M.progress(x,y,w,h,frac,c)
  if w<4 or h<3 then return end
  G.rect(x,y,w,h,M.frame() and T.c.line or T.c.black,M.frame() and 2 or h/2)
  if not M.frame() then G.frame(x,y,w,h,c or T.c.accent,h/2,1) end
  local width=(w-4)*frac
  if width>0 then G.rect(x+2,y+1,width,h-2,c or T.c.accent,M.frame() and 1 or (h-2)/2) end
end
return M
