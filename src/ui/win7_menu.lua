-- Approved Start layout: 343x370 at (2,76), desktop shortcuts and real taskbar.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.win7_skin")
local I=require("ui.win7_icons")
local C=require("config")
local L=require("lib.i18n").L
local lg=love.graphics
local M={}
local h=X.hex
-- Left: the seven original destinations and search. Right: five distinct shortcuts and exit.
local LEFT={1,2,3,4,5,6,7,8}
local RIGHT={9,10,11,12,13,14}
local LINKS={
 {label=L("PortMaster"),icon="pm",open=function()App.push("settings_cat",{id="tools"})end},
 {label=L("Utilitários"),icon="tools",open=function()App.push("store",{section="tools",filter="all"})end},
 {label=L("Loja de Temas"),icon="esthemes",open=function()App.push("esthemes",{from="sections"})end},
 {label=L("Favoritos"),icon="star",open=function()App.push("store",{favs=true})end},
 {label=L("Top Downloads"),icon="ranking",open=function()App.push("ranking")end}
}
local function current(s)
 local f=s.win7_focus
 if type(f)~="number" or f<1 or f>14 then f=s.sel==8 and 14 or math.max(1,math.min(7,s.sel or 1));s.win7_focus=f end
 return f
end
local function focus(s,f)
 s.win7_focus=f
 if f<=7 then s.sel=f elseif f==14 then s.sel=8 end
end
local function open_search()App.push("search",{scope="all"})end
local function shift(f,act)
 local right=f>=9;local col=right and RIGHT or LEFT
 local row=right and f-8 or f
 if act=="up" then return col[(row-2)%#col+1]
 elseif act=="down" then return col[row%#col+1]
 elseif act=="right" and not right then
  -- Match the vertical centres of the actual rows; search points at exit.
  return ({9,9,9,10,11,12,13,14})[row]
 elseif act=="left" and right then return ({3,4,5,6,7,8})[row]
 end
 return f
end
local function text(f,s,x,y,w,c)X.txt(f,s,x,y,w,c)end
function M.update(S,s,dt)end
local function desktop(S,s)
 for i,it in ipairs(S.items)do
  local x=9+math.floor((i-1)/4)*95;local y=12+((i-1)%4)*85
  if s.win7_closed and i==s.sel then X.rect(x,y,88,78,{.77,.93,1,.33},4);X.edge(x,y,88,78,h("#D0F6FF"),4)end
  I.draw(it.icon,x+25,y+7,nil,1.58)
  local f=T.f.small;local lines=G.wrap(f,it.label,84)
  for j=1,math.min(2,#lines)do local yy=y+48+(j-1)*13;G.text(f,lines[j],x+3,yy+1,h("#002C62"),"center",82);G.text(f,lines[j],x+2,yy,X.white,"center",84)end
 end
 G.brand_in_box(442,7,184,38);text(T.f.small,"Sabrina Edition",442,47,184,X.white);text(T.f.small,C.VERSION,442,63,184,X.white)
end
function M.draw(S,s)
 local items=S.items;s.sel=math.max(1,math.min(#items,s.sel or 1));local f=current(s);desktop(S,s)
 if not s.win7_closed then
  local x,y=2,76;X.glass(x,y,343,370,true)
  X.grad(9,83,204,356,h("#FFFFFF"),h("#F4F8FC"));X.edge(9,83,204,356,h("#7C9CB7"),5)
  for i=1,7 do local it=items[i];local yy=89+(i-1)*37+(i>5 and 7 or 0)
   if i==f then X.button(14,yy,194,35,true)end
   I.draw(it.icon,20,yy+4,nil,1.08);text(T.f.small,it.label,53,yy+10,150,X.ink)
  end
  X.rect(17,274,188,1,h("#CADCE9"))
  X.button(15,408,192,24,f==8);I.draw("search",19,412,nil,.65);text(T.f.small,L("Pesquisar"),39,413,139,f==8 and X.ink or h("#71869A"));G.button_icon("x",185,412)
  X.glass(253,57,53,53,false);G.brand_in_box(256,60,47,47)
  G.text(T.f.bodyb,"R36S PORTS",221,116,X.white,"center",116);G.text(T.f.bodyb,"BR STORE",221,132,X.white,"center",116);G.text(T.f.small,"Sabrina Edition",217,150,X.white,"center",124)
  X.rect(221,169,116,1,{1,1,1,.35})
  for i,link in ipairs(LINKS)do
   local yy=176+(i-1)*40;local on=f==8+i
   if on then X.rect(219,yy,119,35,{.65,.83,.96,.35},3);X.edge(219,yy,119,35,h("#C8EFFF"),3)end
   if link.icon=="pm" or link.icon=="ranking" or link.icon=="esthemes" then
    require("ui.central_icons").draw(link.icon,222,yy+7,22,X.white)
   else I.draw(link.icon,223,yy+7,nil,.9)end
   local ff=T.f.small;local lines=G.wrap(ff,link.label,87)
   for j=1,math.min(2,#lines)do text(ff,lines[j],248,yy+(#lines>1 and 3 or 9)+(j-1)*13,87,X.white)end
  end
  X.gloss(221,403,115,27,h("#C3E8FC"),h("#659AC5"),h("#194E7D"),h("#447FA8"));X.edge(221,403,115,27,f==14 and X.white or h("#7EA8C9"),3);I.draw("exit",227,408,nil,.7);text(T.f.small,items[8].label,249,410,82,X.white)
 end
 X.bar(446);I.draw("orb",2,439,nil,1.75)
 X.gloss(50,450,202,27,h("#C0E3F6"),h("#659EC4"),h("#124A7E"),h("#579AC2"));X.edge(50,450,202,27,h("#A9D9F9"),4);I.draw("store",55,453,nil,.8);text(T.f.small,"R36S PORTS BR STORE",79,458,168,X.white)
 for j,id in ipairs({"mine","downloads"})do local x=258+(j-1)*39;X.button(x,450,35,27,false);I.draw(id,x+7,453,nil,.87)end
 local b=require("core.battery").get();local _,_,off=S.wifi_state();lg.setColor(off and h("#E9624D") or X.white);lg.setLineWidth(2);lg.arc("line","open",469,465,9,3.9,5.5);lg.arc("line","open",469,465,5,3.9,5.5);lg.circle("fill",469,465,1.5);lg.setLineWidth(1)
 X.edge(488,455,18,10,X.white);X.rect(506,458,2,4,X.white);if b.ok then X.rect(490,457,14*math.max(0,math.min(1,b.pct/100)),6,h("#A6E55B"));text(T.f.small,b.pct.."%",511,454,35,X.white)end
 local clock=require("core.clock");text(T.f.small,clock.time(),554,449,68,X.white);text(T.f.small,clock.date(nil,true),549,463,74,X.white);X.edge(628,447,11,32,h("#A6D8FD"))
end
function M.action(S,s,act)
 local n=#S.items;local i=s.sel or 1
 if act=="up" or act=="down" or act=="left" or act=="right" then
  if s.win7_closed then
   local d=({up=-1,down=1,left=-4,right=4})[act];s.sel=(i-1+d)%n+1
  else focus(s,shift(current(s),act))end
 elseif act=="y" then
  s.win7_closed=not s.win7_closed
  if not s.win7_closed then s.win7_focus=nil;current(s)end
 elseif act=="x" then open_search()
 elseif act=="select" and require("core.updnotice").pending() then App.push("update")
 elseif act=="a" then
  if s.win7_closed then S.open(S.items[i].id)
  else local f=current(s)
   if f<=7 then S.open(S.items[f].id)
   elseif f==8 then open_search()
   elseif f==14 then S.open(S.items[8].id)
   else LINKS[f-8].open()end
  end
 elseif act=="b" then if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog()end
 elseif act=="l1" then s:feat_go(-1,true)
 elseif act=="r1" then s:feat_go(1,true)end
end
return M
