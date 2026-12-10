-- Original eight destinations, three different home compositions.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.signature_skin")
local L=require("lib.i18n").L
local C=require("config")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local Icons=require("ui.icons")
local M={}
local icons={"set_store","set_myports","set_grid","set_appearance","download","set_prefs","set_about","set_exit"}
local function cover(p,x,y,w,h)
  if p then G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
  else G.rect(x,y,w,h,T.c.bg2,4);R.txt(L("Nenhum port encontrado"),x+8,y+h/2-9,w-16,15,T.c.dim,false,"center") end
end
function M.update(S,s,dt)
  s.sel=math.max(1,math.min(#S.items,s.sel or 1))
  local target=s.sel
  if App.animations() then s.signature_cursor=(s.signature_cursor or target)+(target-(s.signature_cursor or target))*math.min(1,dt*14)
  else s.signature_cursor=target end
end
local function featured(s)
  return s.featured and s.featured[s.feat_i or 1]
end
local function top(S,s)
  G.logo(12,2,"header",1)
  R.txt(R.name(),158,7,155,19,T.c.accent,true)
  R.txt(C.VERSION_NUM,158,28,140,10,T.c.dim)
  local bw=s:draw_battery(12,626)
  local wx=626-bw-27
  local _,c,off=S.wifi_state()
  S.wifi_icon(wx,11,c,off)
  R.txt(require("core.clock").time(),wx-72,11,64,14,T.c.text,true,"right")
  s:draw_update_notice(wx-79,319,11)
end
local function cinema(S,s,p)
  -- Panoramic art and a horizontal four-item navigation ribbon.
  cover(p,16,49,608,211)
  G.rect(16,49,251,211,T.c.black,0,.91)
  for i=0,9 do G.rect(267+i*9,49,9,211,T.c.black,0,.90-i*.09) end
  R.txt(L("EM DESTAQUE"),30,62,222,12,T.c.accent,true)
  R.txt(p and p.name or L("Nenhum port encontrado"),30,92,233,26,T.c.text,true)
  R.txt(p and p.category or "",30,132,228,15,T.c.dim)
  R.txt(p and p.size_label or "",30,156,228,14,T.c.dim)
  R.txt(S.items[s.sel].sub,30,221,226,13,T.c.text)
  G.frame(16,49,608,211,T.c.line,6,1)
  G.rect(16,265,608,1,T.c.accent)
  R.txt(S.items[s.sel].label,18,278,490,26,T.c.text,true)
  R.txt(string.format("%02d / %02d",s.sel,#S.items),525,289,99,14,T.c.accent,true,"right")
  local first=math.floor((s.sel-1)/4)*4+1
  local cursor=math.max(first,math.min(first+3,s.signature_cursor or s.sel))
  G.rect(16+(cursor-first)*154,313,146,3,T.c.accent,1)
  for i=first,math.min(first+3,#S.items) do
    local x=16+(i-first)*154;local on=i==s.sel
    R.panel(x,321,146,107,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
    Icons.draw(icons[i],x+58,333,on and T.c.accent or T.c.dim,1.25)
    R.txt(S.items[i].label,x+8,374,130,15,T.c.text,on,"center")
    R.txt(string.format("%02d",i),x+9,407,128,11,T.c.faint,false,"center")
  end
end
local function terminal(S,s,p)
  R.panel(12,48,616,37,{border=T.c.accent})
  R.txt("R36S:/",24,57,90,17,T.c.accent,true)
  R.txt(S.items[s.sel].label,115,57,494,17,T.c.text,true)
  R.panel(12,96,355,336,{border=T.c.line})
  for i,it in ipairs(S.items) do
    local y=105+(i-1)*40
    local on=i==s.sel
    if on then G.rect(18,y,343,36,T.c.bg3);G.frame(18,y,343,36,T.c.accent,0,1) end
    R.txt(on and ">" or ".",25,y+7,19,20,T.c.accent,true)
    R.txt(string.format("[%02d]",i),47,y+9,45,14,T.c.faint,true)
    R.txt(it.label,96,y+7,252,17,on and T.c.accent or T.c.text,on)
    G.rect(24,y+35,330,1,T.c.line,0,.45)
  end
  G.rect(12,105+((s.signature_cursor or s.sel)-1)*40,3,36,T.c.accent)
  R.panel(377,96,251,336,{border=T.c.accent2})
  R.txt(L("Catálogo de ports"),389,109,225,17,T.c.accent,true)
  R.txt(string.format("%05d",#Catalog.ports),389,138,225,36,T.c.text,true)
  R.txt(L("Categorias").."  ["..#Catalog.categories.."]",389,186,225,14,T.c.dim)
  G.rect(389,214,225,1,T.c.line)
  R.txt(L("EM DESTAQUE"),389,225,225,13,T.c.accent,true)
  cover(p,389,250,225,126)
  R.txt(p and p.name or "",389,388,225,16,T.c.text,true)
  R.txt(p and p.category or "",389,410,225,12,T.c.dim)
end
local function sakura(S,s,p)
  G.rect(15,49,255,383,T.c.bg1,2)
  G.frame(15,49,255,383,T.c.line,2,1)
  R.sun(94,119,45,T.c.accent)
  R.poly(T.c.accent2,16,191,112,99,171,153,270,191)
  R.poly(T.c.bg2,16,191,77,140,139,191)
  R.poly(T.c.bg0,112,99,141,126,122,119,111,128,100,116)
  R.origami(195,82,.75)
  R.txt("SAKURA",25,191,231,29,T.c.accent,true,"center")
  R.txt(L("EM DESTAQUE"),25,229,231,12,T.c.dim,true,"center")
  cover(p,32,250,222,126)
  R.txt(p and p.name or "",26,387,233,16,T.c.text,true,"center")
  R.txt(p and p.category or "",26,408,233,11,T.c.dim,false,"center")
  G.rect(277,52+((s.signature_cursor or s.sel)-1)*47,3,42,T.c.accent)
  for i,it in ipairs(S.items) do
    local y=52+(i-1)*47
    local on=i==s.sel
    R.panel(284,y,342,42,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
    R.txt(string.format("%02d",i),296,y+12,29,15,T.c.accent,true)
    Icons.draw(icons[i],333,y+9,on and T.c.accent or T.c.accent2,.9)
    R.txt(it.label,365,y+10,250,17,T.c.text,on)
  end
end
function M.draw(S,s)
  top(S,s)
  local p=featured(s);local id=R.id()
  if id=="cinema" then cinema(S,s,p) elseif id=="terminal" then terminal(S,s,p) else sakura(S,s,p) end
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Sair")},{"l1/r1",L("Destaque")},{"start",L("Downloads")}})
end
function M.action(S,s,act)
  local n=#S.items;s.sel=s.sel or 1
  if act=="up" or (R.id()=="cinema" and act=="left") then s.sel=(s.sel-2)%n+1
  elseif act=="down" or (R.id()=="cinema" and act=="right") then s.sel=s.sel%n+1
  elseif act=="l1" or act=="r1" then s:feat_go(act=="l1" and -1 or 1,true)
  elseif act=="a" then S.open(S.items[s.sel].id)
  elseif act=="start" then S.open("downloads")
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  end
end
return M
