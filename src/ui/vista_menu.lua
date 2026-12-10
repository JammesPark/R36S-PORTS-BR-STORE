-- Approved Start layout: 343x370 at (2,76), desktop shortcuts and real taskbar.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.vista_skin")
local I=require("ui.vista_icons")
local C=require("config")
local L=require("lib.i18n").L
local lg=love.graphics
local M={}
local Gadgets=require("ui.vista_gadgets")
local function itemlabel(it)return it.id=="downloads" and L("Downloads") or it.label end
local h=X.hex
-- Left: the seven original destinations and search. Right: five distinct shortcuts and exit.
local LEFT={1,2,3,4,5,6,7,16,8}
local RIGHT={9,10,11,12,13,14,15}
local LINKS={
 {label=L("PortMaster"),icon="pm",open=function()App.push("settings_cat",{id="tools"})end},
 {label=L("Utilitários"),icon="tools",open=function()App.push("store",{section="tools",filter="all"})end},
 {label=L("Loja de Temas"),icon="esthemes",open=function()App.push("esthemes",{from="sections"})end},
 {label=L("Favoritos"),icon="star",open=function()App.push("store",{favs=true})end},
 {label=L("Top Downloads"),icon="ranking",open=function()App.push("ranking")end},
 {label=L("Sobre o Projeto"),icon="about",open=function()App.push("about")end}
}
local function current(s)
 local f=s.vista_focus
 if type(f)~="number" or f<1 or f>16 then f=s.sel==8 and 15 or math.max(1,math.min(7,s.sel or 1));s.vista_focus=f end
 return f
end
local function focus(s,f)
 s.vista_focus=f
 if f<=7 then s.sel=f elseif f==15 then s.sel=8 end
end
local function open_search()App.push("search",{scope="all"})end
local function shift(f,act)
 local right=f>=9 and f<=15;local col=right and RIGHT or LEFT
 local row=1;for i,v in ipairs(col)do if v==f then row=i;break end end
 if act=="up" then return col[(row-2)%#col+1]
 elseif act=="down" then return col[row%#col+1]
 elseif act=="right" and not right then
  -- Match the vertical centres of the actual rows; search points at exit.
  return ({9,9,10,11,12,13,14,15,15})[row]
 elseif act=="left" and right then return ({2,3,4,5,6,7,8})[row]
 end
 return f
end
local function text(f,s,x,y,w,c)X.txt(f,s,x,y,w,c)end
function M.update(S,s,dt)end
local function desktop(S,s)
 for i,it in ipairs(S.items)do
  local x=10+math.floor((i-1)/4)*87;local y=10+((i-1)%4)*92
  if s.vista_closed and i==s.sel then X.rect(x,y,88,78,{.77,.93,1,.33},4);X.edge(x,y,88,78,h("#D0F6FF"),4)end
  I.draw(it.icon,x+25,y+7,nil,1.58)
  local f=T.f.small;local lines=G.wrap(f,itemlabel(it),84)
  for j=1,math.min(2,#lines)do local yy=y+48+(j-1)*13;G.text(f,lines[j],x+3,yy+1,h("#002C62"),"center",82);G.text(f,lines[j],x+2,yy,X.white,"center",84)end
 end
 Gadgets.draw(s)
 G.brand_in_box(514,375,123,38);text(T.f.small,"Aurora Edition",510,414,128,X.white);G.text(T.f.small,C.VERSION,512,429,X.white,"center",126)
end
function M.draw(S,s)
 local items=S.items;s.sel=math.max(1,math.min(#items,s.sel or 1));local f=current(s);desktop(S,s)
 if not s.vista_closed then
  local x,y=2,49;X.glass(x,y,345,397,true)
  X.grad(9,56,208,383,h("#FFFFFF"),h("#F5F9F5"));X.edge(9,56,208,383,h("#9AB7AA"),5)
  for i=1,7 do local it=items[i];local yy=61+(i-1)*37+(i>5 and 7 or 0)
   if i==f then X.button(14,yy,194,35,true)end
   I.draw(it.icon,20,yy+4,nil,1.08);text(T.f.small,itemlabel(it),53,yy+10,155,X.ink)
  end
  X.rect(17,251,188,1,h("#CADCE9"))
  if f==16 then X.button(15,381,196,25,true)end
  text(T.f.small,L("Todos os programas").."  ›",22,387,187,X.ink)
  X.button(15,408,196,24,f==8);I.draw("search",19,412,nil,.65);text(T.f.small,L("Pesquisar"),39,413,139,f==8 and X.ink or h("#71869A"));G.button_icon("x",185,412)
  X.glass(253,31,56,56,false);G.brand_in_box(256,34,50,50)
  G.text(T.f.bodyb,"R36S PORTS",221,95,X.white,"center",116);G.text(T.f.bodyb,"BR STORE",221,111,X.white,"center",116);G.text(T.f.small,"Aurora Edition",217,128,X.white,"center",124)
  X.rect(221,150,116,1,{1,1,1,.35})
  for i,link in ipairs(LINKS)do
   local yy=156+(i-1)*37;local on=f==8+i
   if on then X.rect(219,yy,119,35,{.65,.83,.96,.35},3);X.edge(219,yy,119,35,h("#C8EFFF"),3)end
   if link.icon=="pm" or link.icon=="ranking" or link.icon=="esthemes" then
    require("ui.central_icons").draw(link.icon,222,yy+7,22,X.white)
   else I.draw(link.icon,223,yy+7,nil,.9)end
   local ff=T.f.small;local lines=G.wrap(ff,link.label,87)
   for j=1,math.min(2,#lines)do text(ff,lines[j],248,yy+(#lines>1 and 3 or 9)+(j-1)*13,87,X.white)end
  end
  X.gloss(221,411,115,25,h("#E7C69F"),h("#B88961"),h("#8F4231"),h("#C27D54"));X.edge(221,411,115,25,f==15 and X.white or h("#7EA8C9"),3);I.draw("exit",227,414,nil,.7);text(T.f.small,items[8].label,249,417,82,X.white)
 end
 X.bar(446);I.draw("orb",2,439,nil,1.75)
 X.gloss(50,450,202,27,h("#829F9E"),h("#56777A"),h("#1A333A"),h("#2C5156"));X.edge(50,450,202,27,h("#A9D9F9"),4);I.draw("store",55,453,nil,.8);text(T.f.small,"R36S PORTS BR STORE",79,458,168,X.white)
 for j,id in ipairs({"mine","downloads"})do local x=258+(j-1)*39;X.button(x,450,35,27,false);I.draw(id,x+7,453,nil,.87)end
 local b=require("core.battery").get();local _,_,off=S.wifi_state();lg.setColor(off and h("#E9624D") or X.white);lg.setLineWidth(2);lg.arc("line","open",492,465,9,3.9,5.5);lg.arc("line","open",492,465,5,3.9,5.5);lg.circle("fill",492,465,1.5);lg.setLineWidth(1)
 X.edge(508,455,18,10,X.white);X.rect(526,458,2,4,X.white);if b.ok then X.rect(510,457,14*math.max(0,math.min(1,b.pct/100)),6,h("#A6E55B"));text(T.f.small,b.pct.."%",532,454,31,X.white)end
 local clock=require("core.clock");text(T.f.small,clock.time(),566,449,59,X.white);text(T.f.small,clock.date(nil,true),565,463,60,X.white);X.edge(628,447,11,32,h("#A6D8FD"))
end
function M.action(S,s,act)
 local n=#S.items;local i=s.sel or 1
 if act=="up" or act=="down" or act=="left" or act=="right" then
  if s.vista_closed then
   local d=({up=-1,down=1,left=-4,right=4})[act];s.sel=(i-1+d)%n+1
  else focus(s,shift(current(s),act))end
 elseif act=="y" then
  s.vista_closed=not s.vista_closed
  if not s.vista_closed then s.vista_focus=nil;current(s)end
 elseif act=="l3" then Gadgets.shift(s,-1)
 elseif act=="r3" then Gadgets.shift(s,1)
 elseif act=="start" then App.push("downloads")
 elseif act=="x" then open_search()
 elseif act=="select" and require("core.updnotice").pending() then App.push("update")
 elseif act=="a" then
  if s.vista_closed then S.open(S.items[i].id)
  else local f=current(s)
   if f<=7 then S.open(S.items[f].id)
   elseif f==8 then open_search()
   elseif f==16 then S.open(S.items[1].id)
   elseif f==15 then S.open(S.items[8].id)
   else LINKS[f-8].open()end
  end
 elseif act=="b" then if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog()end
 elseif act=="l1" then s:feat_go(-1,true)
 elseif act=="r1" then s:feat_go(1,true)end
end
return M
