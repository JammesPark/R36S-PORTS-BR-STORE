local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.console_skin")
local L=require("lib.i18n").L
local C=require("config")
local Covers=require("core.covers")
local Icons=require("ui.icons")
local Catalog=require("core.catalog")
local M={}
local white={1,1,1,1}
local icons={"set_store","set_myports","set_grid","set_appearance","download","set_prefs","set_about","set_exit"}
local function art(p,x,y,w,h)
  if p then G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
  else G.rect(x,y,w,h,T.c.bg2,3) end
end
local function tile(S,i,x,y,w,h,on,label)
  local id=R.id()
  if id=="xbox360metro" then
    G.rect(x,y,w,h,on and T.c.accent2 or T.c.accent)
    if on then G.frame(x-3,y-3,w+6,h+6,T.c.accent,0,2) end
  else R.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1}) end
  local c=id=="xbox360metro" and white or (on and T.c.accent or T.c.text)
  local size=math.min(1.7,(h-12)/34)
  Icons.draw(icons[i],x+w/2-12*size,y+(label and 8 or (h-24*size)/2),c,size)
  if label then R.txt(S.items[i].label,x+5,y+h-24,w-10,13,id=="xbox360metro" and white or T.c.text,on,"center") end
end
function M.update(S,s,dt)
  local n=#S.items;s.sel=math.max(1,math.min(n,s.sel or 1))
  local p=s.console_cursor or s.sel
  s.console_cursor=App.animations() and (p+(s.sel-p)*math.min(1,dt*12)) or s.sel
end
local function status(S,s)
  G.logo(12,2,"header",1)
  R.txt(C.VERSION_NUM,151,8,108,12,T.c.dim)
  local bw=s:draw_battery(11,626);local wx=626-bw-27
  local _,c,off=S.wifi_state();S.wifi_icon(wx,11,c,off)
  R.txt(require("core.clock").time(),wx-73,12,65,14,T.c.text,true,"right")
  s:draw_update_notice(wx-80,264,8)
end
local function hero(p,x,y,w,h)
  art(p,x,y,w,h)
  G.rect(x,y+h-47,w,47,T.c.black,0,.88)
  R.txt(p and p.name or L("Nenhum port encontrado"),x+10,y+h-36,w-20,21,white,true)
end
function M.draw(S,s)
  local id=R.id();local p=s.featured and s.featured[s.feat_i or 1]
  local selected=S.items[s.sel]
  status(S,s)
  if id=="xbox360metro" then
    for i=1,4 do R.txt(S.items[i].label,16+(i-1)*154,49,148,16,i==s.sel and T.c.accent or T.c.dim,i==s.sel) end
    hero(p,16,86,300,210)
    R.txt(L("EM DESTAQUE"),18,307,295,15,T.c.accent,true)
    R.txt(selected.label,16,340,295,22,T.c.text,true)
    R.txt(selected.sub,16,379,294,14,T.c.dim)
    for i=1,8 do local j=i-1;tile(S,i,330+(j%2)*150,86+math.floor(j/2)*87,143,80,i==s.sel,true) end
  elseif id=="seriesx" then
    -- Compact quick access bar, large artwork, then game/app ribbon.
    for i=5,8 do tile(S,i,200+(i-5)*62,45,54,44,i==s.sel,false) end
    hero(p,16,99,608,191)
    R.txt(selected.label,16,303,560,23,T.c.text,true)
    for i=1,4 do tile(S,i,16+(i-1)*154,340,146,90,i==s.sel,true) end
  elseif id=="ps4" then
    -- Function area and content area, using the original eight app destinations.
    for i=5,8 do tile(S,i,179+(i-5)*73,51,63,52,i==s.sel,false) end
    for i=1,4 do tile(S,i,20+(i-1)*152,125,144,122,i==s.sel,true) end
    R.txt(selected.label,20,264,600,26,T.c.text,true)
    R.panel(20,308,600,124,{bg=T.c.bg2})
    art(p,30,318,150,104)
    R.txt(L("EM DESTAQUE"),195,318,410,12,T.c.accent,true)
    R.txt(p and p.name or L("Nenhum port encontrado"),195,344,410,22,T.c.text,true)
    R.txt(selected.sub,195,383,410,14,T.c.dim)
  elseif id=="ps5" then
    local first=math.max(1,math.min(s.sel-2,#S.items-5))
    for i=first,math.min(#S.items,first+5) do tile(S,i,19+(i-first)*101,46,94,76,i==s.sel,false) end
    R.txt(selected.label,20,135,600,23,T.c.text,true)
    art(p,282,172,342,246)
    G.rect(16,172,266,246,T.c.bg1,8)
    R.txt(L("EM DESTAQUE"),30,187,238,13,T.c.accent,true)
    R.txt(p and p.name or L("Nenhum port encontrado"),30,222,238,26,T.c.text,true)
    R.txt(selected.sub,30,266,238,14,T.c.dim)
    R.panel(30,315,236,42,{bg=T.c.bg3,border=T.c.accent,lw=2})
    R.txt(L("Abrir"),37,326,222,18,T.c.text,true,"center")
    R.txt(tostring(#Catalog.ports).."  •  "..L("Catálogo de ports"),30,386,238,13,T.c.dim)
  else
    R.txt(L("EM DESTAQUE"),16,52,608,15,T.c.accent,true,"center")
    hero(p,190,79,260,177)
    local cur=s.console_cursor or s.sel
    for _,d in ipairs({-2,2,-1,1,0}) do
      local i=(s.sel+d-1)%#S.items+1;local w=d==0 and 136 or math.abs(d)==1 and 105 or 86
      local h=d==0 and 129 or math.abs(d)==1 and 110 or 88
      local x=320+d*116-w/2
      tile(S,i,x,340-h/2,w,h,d==0,true)
    end
    G.rect(270+(cur-s.sel)*16,409,100,3,T.c.accent)
    R.txt(selected.label,16,418,608,18,T.c.text,true,"center")
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Sair")},{"l1/r1",L("Destaque")},{"start",L("Downloads")}})
end
function M.action(S,s,act)
  local n=#S.items;local id=R.id();local delta
  if act=="left" or act=="right" then delta=act=="left" and -1 or 1
  elseif act=="up" or act=="down" then
    local step=id=="xbox360metro" and 2 or (id=="seriesx" or id=="ps4") and 4 or 1
    if (id=="seriesx" or id=="ps4") then delta=s.sel<=4 and 4 or -4 else delta=act=="up" and -step or step end
  end
  if delta then s.sel=(s.sel-1+delta)%n+1
  elseif act=="l1" or act=="r1" then s:feat_go(act=="l1" and -1 or 1,true)
  elseif act=="a" then S.open(S.items[s.sel].id)
  elseif act=="start" then S.open("downloads")
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="b" then if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end end
end
return M
