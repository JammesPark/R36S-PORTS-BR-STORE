-- Rebel Edition: independent polygon artwork, no fixed interface screenshot.
local T=require("ui.theme")
local G=require("ui.gfx")
local I=require("lib.i18n")
local lg=love.graphics
local M={}
M.red={.902,0,.071,1};M.white={.98,.98,.96,1};M.black={.043,.043,.047,1}
M.gray={.7,.7,.7,1};M.dark={.13,.13,.14,1};M.dim={.36,.36,.37,1}
function M.poly(c,...) G.color(c);lg.polygon("fill",...) end
function M.line(c,w,...) G.color(c);lg.setLineWidth(w);lg.line(...);lg.setLineWidth(1) end
function M.slash(x,y,w,h,c,edge,shift,lw)
  if w<=0 or h<=0 then return end
  local s=math.min(shift or 12,w/3)
  M.poly(c,x+s,y,x+w,y,x+w-s,y+h,x,y+h)
  if edge then M.line(edge,lw or 1,x+s,y,x+w,y,x+w-s,y+h,x,y+h,x+s,y) end
end
function M.circle(x,y,r,c,fill)
  G.color(c);lg.setLineWidth(1);lg.circle(fill and "fill" or "line",x,y,r)
end
function M.text(s,x,y,w,n,c,align,bold)
  s=I.tr(tostring(s or ""))
  local k=bold and "bodyb" or "body"
  local f=T.text_font(k,n)
  while n>10 and f:getWidth(s)>w-2 do n=n-1;f=T.text_font(k,n) end
  if align=="center" or align=="right" then
    local dx=align=="center" and math.max(0,(w-f:getWidth(s))/2) or math.max(0,w-f:getWidth(s))
    G.text_fit(f,s,x+dx,y,w-dx,c or M.white)
  else G.text_fit(f,s,x,y,w,c or M.white) end
end
function M.crown(x,y,s,c)
  M.line(c or M.red,3,x,y+18*s,x-3*s,y,x+8*s,y+10*s,x+17*s,y-6*s,x+23*s,y+8*s,x+37*s,y-1*s,x+30*s,y+18*s,x,y+18*s)
  M.line(c or M.red,2,x+1*s,y+23*s,x+29*s,y+23*s)
end
function M.background()
  lg.clear(M.black)
  M.poly(M.red,0,0,246,0,0,112)
  M.poly(M.dark,640,0,640,153,495,39)
  M.poly(M.red,640,342,640,444,422,444)
  M.poly(M.dark,0,322,0,444,150,444)
  for i=0,13 do local x=i*19;M.poly(i%3==0 and M.white or M.dark,x,0,x+8,0,x-40,43) end
  for j=0,10 do for i=0,14 do M.circle(477+i*11,3+j*10,(i+j)%4+1,{.28,.28,.29,1},true) end end
  for j=0,8 do for i=0,12 do M.circle(5+i*10,352+j*10,(i+j)%3+1,{.26,.04,.05,1},true) end end
  for i=0,15 do
    local x=i*22;local h=15+((i*41)%52)
    G.rect(x,444-h,19,h,{.065,.065,.07,1})
    for j=1,math.floor(h/12) do G.rect(x+5,444-j*12,3,4,M.dim,0,.32) end
  end
end
function M.header(title,right)
  G.rect(0,0,640,41,M.black)
  M.slash(8,5,148,30,M.red,nil,9)
  G.brand_in_box(10,5,144,30)
  M.text(title or "",170,8,right and 260 or 350,23,M.white,nil,true)
  if right then M.text(right,432,13,104,13,M.gray,"right") end
  M.text(require("core.clock").time(),548,12,76,15,M.white,"right")
  G.rect(0,40,640,1,M.gray)
  G.rect(0,40,165,2,M.red)
end
function M.tile(x,y,w,h,on)
  M.slash(x+3,y+3,w,h,M.black,nil,12)
  M.slash(x,y,w,h,on and M.red or M.white,on and M.white or M.black,math.min(14,h/3),on and 2 or 1)
  if on then M.poly(M.white,x-5,y+h*.5,x+7,y+h*.5-7,x+7,y+h*.5+7) end
  return on and M.white or M.black
end
function M.label(s,x,y,w,h,on,size)
  local fg=M.tile(x,y,w,h,on)
  M.text(s,x+12,y+(h-(size or 16))/2-2,w-24,size or 16,fg,"center",true)
end
function M.paragraph(s,x,y,w,h,c)
  local f,ls,lh=G.fit_lines(T.f.body,s or "",w,h,true)
  G.clip(x,y,w,h)
  for i,l in ipairs(ls) do if (i-1)*lh+f:getHeight()<=h then G.text(f,l,x,y+(i-1)*lh,c or M.white) end end
  G.unclip()
end
function M.key(btn,x,y,w,label)
  if btn=="dpad" then
    M.poly(M.white,x+6,y,x+11,y,x+11,y+5,x+16,y+5,x+16,y+11,x+11,y+11,x+11,y+16,x+5,y+16,x+5,y+11,x,y+11,x,y+5,x+5,y+5)
    M.circle(x+8,y+8,2,M.red,true)
  else
    M.slash(x,y+1,w,15,M.red,M.white,math.min(3,w/4),1)
    local f=T.f.pix8
    G.text(f,label,x+(w-f:getWidth(label))/2,y+(16-f:getHeight())/2,M.white)
  end
  return w
end
return M
