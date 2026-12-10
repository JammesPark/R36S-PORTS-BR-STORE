-- Native desktop and Start menu: real destinations, no desktop emulation.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.xp_skin")
local I=require("ui.xp_icons")
local C=require("config")
local L=require("lib.i18n").L
local lg=love.graphics
local M={}
local function h(s)return T.parse_hex(s)end
local function txt(f,s,x,y,w,c) G.text_fit(f,s,x,y,w,c or X.ink) end
local function desk(it,x,y,on)
  if on then X.rect(x,y,86,66,{.04,.24,.58,.55},2);X.line(x,y,86,66,X.white) end
  I.draw(it.icon,x+28,y+3,nil,1.3)
  local lines=G.wrap(T.f.small,it.label,82)
  for k=1,math.min(2,#lines) do G.text(T.f.small,lines[k],x+2,y+36+(k-1)*13,X.white,"center",82) end
end
function M.update(S,s,dt) end
function M.draw(S,s)
  local items=S.items;s.sel=math.max(1,math.min(#items,s.sel or 1))
  local closed=s.xp_closed
  for i,it in ipairs(items) do local col=math.floor((i-1)/5);local row=(i-1)%5;desk(it,7+col*90,10+row*75,closed and i==s.sel) end
  G.brand_in_box(445,7,185,38);txt(T.f.small,"Meadow Edition",445,47,185,X.white);txt(T.f.small,C.VERSION,445,63,185,X.white)
  if not closed then
    local x,y,w,hh=1,65,390,382
    X.rect(x+4,y+4,w,hh,{0,0,0,.28},6);X.rect(x,y,w,hh,h("#1045A0"),6)
    X.gradient(x+2,y+2,w-4,57,h("#348CEB"),h("#1259B7"));X.rect(x+11,y+10,43,43,h("#F0F8FF"),4);G.brand_in_box(x+12,y+11,41,41)
    txt(T.f.h3,"R36S PORTS BR STORE",x+62,y+12,w-71,X.white);txt(T.f.small,"Meadow Edition",x+63,y+34,w-74,X.white)
    X.rect(x+2,y+59,w-4,2,h("#ECA951"));X.rect(x+2,y+61,203,277,X.white);X.rect(x+206,y+61,w-208,277,h("#D3E3F5"));X.rect(x+205,y+61,1,277,h("#87ABD3"))
    for i,it in ipairs(items) do
      local left=i<=4;local rx=left and x+6 or x+209;local ry=y+67+((i-1)%4)*61;local rw=left and 196 or 176;local on=i==s.sel
      if on then X.rect(rx,ry,rw,57,h("#2B65BB")) end
      I.draw(it.icon,rx+7,ry+13,nil,1.15)
      local f=T.f.bodyb;local lines=G.wrap(f,it.label,rw-46)
      for j=1,math.min(2,#lines) do txt(f,lines[j],rx+43,ry+6+(j-1)*15,rw-46,on and X.white or X.ink) end
      txt(T.f.small,it.sub,rx+43,ry+math.min(2,#lines)*15+8,rw-46,on and X.white or h("#566477"))
    end
    X.rect(x+10,y+314,w-20,1,h("#ADBFD5"))
    txt(T.f.small,"R36S PORTS BR STORE",x+14,y+318,190,h("#325F98"))
    txt(T.f.small,C.VERSION,x+220,y+318,158,h("#325F98"))
    X.gradient(x+2,y+340,w-4,40,h("#438BE4"),h("#175FC0"))
    G.button_icon("a",x+9,y+350);txt(T.f.small,L("Abrir"),x+30,y+351,62,X.white)
    G.button_icon("b",x+101,y+350);txt(T.f.small,L("Sair"),x+122,y+351,62,X.white)
    G.button_icon("y",x+200,y+350);txt(T.f.small,L("Visual"),x+221,y+351,70,X.white)
  end
  X.bar(448)
  X.gradient(0,448,105,32,h("#68B761"),h("#247829"));X.flag(10,454,.85);txt(T.f.h3,require("lib.i18n").tr("Iniciar"),36,453,68,X.white)
  X.gradient(110,453,240,23,h("#4087DE"),h("#235FBF"));X.line(110,453,240,23,h("#104AA4"));I.draw(items[s.sel].icon,115,456,nil,.65);txt(T.f.small,items[s.sel].label,135,457,208,X.white)
  X.gradient(484,448,156,32,h("#23B3F8"),h("#0888D4"))
  local b=require("core.battery").get();local _,_,off=S.wifi_state()
  local wifi=off and h("#E9624D") or X.white;lg.setColor(wifi);lg.setLineWidth(2);lg.arc("line","open",498,468,10,3.9,5.5);lg.arc("line","open",498,468,6,3.9,5.5);lg.circle("fill",498,468,1.5);lg.setLineWidth(1)
  X.line(513,458,18,10,X.white);X.rect(531,461,2,4,X.white)
  if b.ok then X.rect(515,460,14*math.max(0,math.min(1,b.pct/100)),6,h("#A6E55B")) end
  txt(T.f.small,require("core.clock").time(),548,456,85,X.white)
end
function M.action(S,s,act)
  local n=#S.items;local i=s.sel or 1
  if act=="up" then s.sel=(i-2)%n+1
  elseif act=="down" then s.sel=i%n+1
  elseif act=="left" or act=="right" then s.sel=(i+3)%n+1
  elseif act=="y" then s.xp_closed=not s.xp_closed
  elseif act=="select" and require("core.updnotice").pending() then App.push("update")
  elseif act=="a" then S.open(S.items[i].id)
  elseif act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  elseif act=="l1" then s:feat_go(-1,true)
  elseif act=="r1" then s:feat_go(1,true) end
end
return M
