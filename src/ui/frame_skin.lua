-- FRAME editorial design system. Original rectangular linework and typography.
local T=require("ui.theme")
local G=require("ui.gfx")
local I=require("lib.i18n")
local lg=love.graphics
local M={}
M.ink={21/255,26/255,23/255,1};M.forest={23/255,58/255,44/255,1}
M.lime={200/255,250/255,83/255,1};M.paper={244/255,244/255,236/255,1}
M.white={1,1,1,1};M.black=M.ink;M.dark=M.forest;M.red=M.forest
M.gray={.77,.84,.79,1};M.dim={.34,.41,.37,1}
function M.poly(c,...)G.color(c);lg.polygon("fill",...)end
function M.line(c,w,...)G.color(c);lg.setLineWidth(w);lg.line(...);lg.setLineWidth(1)end
function M.text(s,x,y,w,n,c,align,bold)
 if w<3 then return end
 s=I.tr(tostring(s or ""));local key=bold and "bodyb" or "body";local f=T.text_font(key,n)
 while n>10 and f:getWidth(s)>w-2 do n=n-1;f=T.text_font(key,n)end
 local dx=align=="center" and math.max(0,(w-f:getWidth(s))/2) or align=="right" and math.max(0,w-f:getWidth(s)) or 0
 G.text_fit(f,s,x+dx,y,w-dx,c or M.ink)
end
function M.mark(x,y,s,c)
 c=c or M.lime
 M.line(c,2*s,x+10*s,y,x,y,x,y+10*s);M.line(c,2*s,x+25*s,y+15*s,x+25*s,y+25*s,x+15*s,y+25*s)
 G.rect(x+10*s,y+10*s,5*s,5*s,c)
end
-- A compatibility-shaped primitive for screen geometry: deliberately no diagonal edges.
function M.slash(x,y,w,h,c,edge,shift,lw)
 if w<=0 or h<=0 then return end
 G.rect(x,y,w,h,c,2)
 if edge then G.frame(x,y,w,h,edge,2,lw or 1)end
 if h>=28 and w>=56 then G.rect(x,y,math.min(w,23),2,c==M.white and M.forest or M.lime)end
end
function M.tile(x,y,w,h,on)
 G.rect(x+1,y+2,w,h,T.c.shadow,2,.3)
 G.rect(x,y,w,h,on and M.lime or M.white,2)
 G.frame(x,y,w,h,on and M.forest or T.c.line,2,on and 2 or 1)
 if on then G.rect(x,y+4,3,h-8,M.forest,0)end
 return M.ink
end
function M.label(s,x,y,w,h,on,size)
 local fg=M.tile(x,y,w,h,on);M.text(s,x+9,y+(h-(size or 16))/2-2,w-18,size or 16,fg,"center",true)
end
function M.crown(x,y,s,c)M.mark(x,y,s,c)end
function M.paragraph(s,x,y,w,h,c)
 local f,ls,lh=G.fit_lines(T.f.body,s or "",w,h,true)
 G.clip(x,y,w,h)
 for i,l in ipairs(ls)do if (i-1)*lh+f:getHeight()<=h then G.text(f,l,x,y+(i-1)*lh,c or M.white)end end
 G.unclip()
end
function M.header(title,right)
 G.rect(0,0,640,41,M.ink);G.brand_in_box(4,2,126,36)
 M.text("FRAME",128,12,65,14,M.white,nil,true)
 M.text(title or "",199,10,right and 253 or 337,19,M.white,nil,true)
 if right then M.text(right,455,13,96,11,M.lime,"right")end
 M.text(require("core.clock").time(),558,12,67,13,M.lime,"right",true)
 G.rect(0,40,640,1,M.forest);G.rect(0,40,153,2,M.lime)
end
function M.key(btn,x,y,w,label)
 G.rect(x,y+1,w,15,M.ink,2)
 if btn=="dpad" then G.rect(x+6,y+3,4,11,M.lime);G.rect(x+2,y+7,12,3,M.lime)
 else local f=T.f.pix8;G.text(f,label,x+(w-f:getWidth(label))/2,y+(16-f:getHeight())/2,M.lime)end
 return w
end
return M
