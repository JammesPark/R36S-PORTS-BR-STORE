-- GNOME/Yaru-inspired shell and native window chrome.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
local function h(s)return T.parse_hex(s)end
M.hex=h
local white=h("#FFFFFF");local black=h("#201B20")
function M.rect(x,y,w,hh,c,r)if w>0 and hh>0 then lg.setColor(c);lg.rectangle("fill",x,y,w,hh,r or 0,r or 0)end end
function M.edge(x,y,w,hh,c,r)if w>1 and hh>1 then lg.setColor(c);lg.setLineWidth(1);lg.rectangle("line",x+.5,y+.5,w-1,hh-1,r or 0,r or 0)end end
function M.txt(font,s,x,y,w,c)G.text_fit(font,s or "",x,y,w,c or T.c.text)end
function M.background()
 local a,b=h("#241323"),h("#713047")
 for i=0,47 do local k=i/47;M.rect(0,i*10,640,10,{a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k,a[3]+(b[3]-a[3])*k})end
 for _,v in ipairs({{"#391930",0,0,460,0,110,480,0,480},{"#56243F",250,0,640,0,640,145,140,480,0,480},{"#6C2C4D",640,80,640,345,445,480,170,480},{"#8B3A4B",640,324,640,480,382,480}})do
  lg.setColor(h(v[1]));lg.polygon("fill",unpack(v,2))
 end
 -- Simplified circle-of-friends motif, drawn into the cached background once.
 lg.setColor(1,.9,.86,.08);lg.setLineWidth(14)
 for i=0,2 do local a=i*math.pi*2/3;lg.arc("line","open",350,235,85,a+.16,a+1.85,48);lg.circle("fill",350+math.cos(a)*100,235+math.sin(a)*100,15)end;lg.setLineWidth(1)
end
function M.button(x,y,w,hh,on)
 M.rect(x,y,w,hh,on and T.c.accent or T.c.bg2,7);M.edge(x,y,w,hh,on and T.c.accent2 or T.c.line,7)
end
function M.panel(x,y,w,hh,o)
 o=o or {};M.rect(x,y,w,hh,o.bg or T.c.bg1,o.round or 7);M.edge(x,y,w,hh,o.border or T.c.line,7)
end
function M.card(x,y,w,hh,on,k,r,tint)
 M.rect(x,y,w,hh,on and T.c.bg3 or T.c.bg1,8);M.edge(x,y,w,hh,on and T.c.accent or T.c.line,8)
 if on then M.edge(x+1,y+1,w-2,hh-2,T.c.accent,7)end
 return {text=T.c.text,dim=T.c.dim,faint=T.c.faint,icon=T.c.accent,light=not require("ui.ubuntu_palette").dark()},x,y,w,hh
end
function M.switch(x,y,on)
 M.rect(x,y,35,19,on and T.c.accent or T.c.faint,10);lg.setColor(white);lg.circle("fill",x+(on and 25 or 10),y+9.5,7.5,24)
end
function M.progress(x,y,w,hh,f)
 M.rect(x,y,w,hh,T.c.line,hh/2);M.rect(x,y,w*math.max(0,math.min(1,f or 0)),hh,T.c.accent,hh/2)
end
function M.busy(x,y,w,hh,t)
 M.rect(x,y,w,hh,T.c.line,hh/2);local n=(t*.7%1)*w;M.rect(x+n,y,math.min(w-n,w*.25),hh,T.c.accent,hh/2)
end
function M.key(btn,x,y,w,label)
 M.rect(x,y,w,16,h("#443842"),4)
 if btn=="dpad"then M.rect(x+6,y+3,4,10,white);M.rect(x+3,y+6,10,4,white)
 else G.text(T.f.pix8,label,x,y+math.max(0,(16-T.f.pix8:getHeight())/2),white,"center",w)end
 return w
end
function M.bar(y)M.rect(0,y,640,32,black);M.rect(0,y,640,1,h("#554451"))end
function M.topbar()
 M.rect(0,0,640,28,black)
 M.rect(16,12,17,5,white,3);M.rect(36,12,5,5,h("#A6A0A4"),3);M.rect(44,12,5,5,h("#A6A0A4"),3)
 M.txt(T.f.bodyb,require("lib.i18n").L("Atividades"),56,6,70,white)
 G.brand_in_box(126,1,88,26)
 local clock=require("core.clock");G.text(T.base_font(T.f.small),clock.date(nil,true).."  "..clock.time(),216,7,white,"center",208)
 local net=require("core.net").current();lg.setColor(net and net.connected and white or h("#807580"));lg.setLineWidth(1.5)
 for i=1,3 do lg.arc("line","open",553,20,i*4,3.9,5.52)end;lg.circle("fill",553,20,1.6);lg.setLineWidth(1)
 local b=require("core.battery").get();M.edge(570,9,19,11,white,2);M.rect(589,12,2,5,white,1)
 if b.ok then M.rect(572,11,15*b.pct/100,7,b.charging and h("#87C99A")or white,1)end
 M.txt(T.base_font(T.f.small),b.ok and b.pct.."%"or "--",595,7,30,white);lg.setColor(white);lg.polygon("fill",625,12,633,12,629,17)
end
function M.controls(x,y)
 for i=0,2 do local cx=x+i*29+12;lg.setColor(i==2 and T.c.accent or T.c.bg3);lg.circle("fill",cx,y+12,12,24);G.text(T.f.bodyb,({"−","□","×"})[i+1],cx-12,y+3,i==2 and white or T.c.text,"center",24)end
end
function M.header(title,right)
 M.rect(0,0,640,42,T.c.bg2);M.rect(0,41,640,1,T.c.line)
 G.brand_in_box(5,2,120,38)
 M.txt(T.f.bodyb,title,130,7,right and 208 or 400)
 if right then M.txt(T.f.small,right,342,10,195,T.c.dim)end
 M.controls(550,8)
end
function M.window_base()M.rect(0,0,640,480,T.c.bg0)end
function M.dock(active,focus)
 local I=require("ui.ubuntu_icons");M.rect(0,28,55,452,h("#231B27"));M.rect(54,28,1,452,h("#4D364C"))
 for i,id in ipairs({"store","library","downloads","folder","settings","themes"})do
  local yy=36+(i-1)*51
  if i==active then M.rect(6,yy,44,44,h("#40343F"),10);M.rect(3,yy+19,4,4,h("#E95420"),2)end
  if i==focus then M.edge(6,yy,44,44,h("#E95420"),10);M.edge(7,yy+1,42,42,h("#E95420"),9)end
  I.draw(id,14,yy+6,nil,1.4)
 end
 if focus==7 then M.edge(6,432,44,42,h("#E95420"),9)end
 I.draw("apps",14,438,nil,1.3)
end
function M.window(title,right,active)
 G.background();M.topbar();M.dock(active)
 M.rect(68,43,565,430,{0,0,0,.45},9);M.rect(65,39,565,431,T.c.bg1,9);M.edge(65,39,565,431,T.c.line,9)
 M.rect(66,40,563,42,T.c.bg2,9);M.rect(66,77,563,5,T.c.bg2);M.rect(66,81,563,1,T.c.line)
 M.rect(74,47,27,28,T.c.bg3,7);G.text(T.f.bodyb,"‹",74,51,T.c.text,"center",27)
 M.rect(108,47,352,28,T.c.bg1,6);M.edge(108,47,352,28,T.c.line,6);M.txt(T.f.small,title,117,53,334)
 require("ui.ubuntu_icons").draw("search",470,49,nil,1);M.controls(537,48)
 M.rect(66,82,151,362,T.c.bg2);M.rect(217,82,1,362,T.c.line)
 M.rect(66,444,563,25,T.c.bg2,6);M.rect(66,444,563,1,T.c.line);M.txt(T.f.small,right,76,450,544,T.c.dim)
end
function M.dialog(d)
 local n=#d.buttons;local w=504;local rh=math.min(34,math.floor(210/math.max(1,n)));local reserve=d.list and n*(rh+4)+16 or 52
 local f,lines,lh=G.fit_lines(T.f.body,d.body or "",w-42,math.max(24,364-reserve-45))
 local hh=56+#lines*lh+reserve;local x,y=(640-w)/2,(480-hh)/2
 M.rect(0,0,640,480,{0,0,0,.55});M.rect(x,y,w,hh,T.c.bg1,12);M.edge(x,y,w,hh,T.c.line,12)
 M.txt(T.f.h3,d.title,x+17,y+12,w-35);M.rect(x,y+38,w,1,T.c.line)
 local ty=y+46;for _,line in ipairs(lines)do G.text(f,line,x+20,ty,T.c.text);ty=ty+lh end
 if d.list then for i,b in ipairs(d.buttons)do local by=ty+8+(i-1)*(rh+4);M.button(x+15,by,w-30,rh,i==d.sel);M.txt(T.f.bodyb,b.label,x+25,by+6,w-50,i==d.sel and white or T.c.text)end
 else local bw=math.min(160,(w-30)/math.max(1,n)-6);local bx=x+(w-(n*(bw+6)-6))/2
 for i,b in ipairs(d.buttons)do M.button(bx,y+hh-40,bw,30,i==d.sel);G.text(T.f.small,b.label or "",bx+3,y+hh-33,i==d.sel and white or T.c.text,"center",bw-6);bx=bx+bw+6 end end
end
return M
