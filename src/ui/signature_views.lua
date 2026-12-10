-- Real store state, custom renderers. All original operations are retained.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.signature_skin")
local L=require("lib.i18n").L
local Covers=require("core.covers")
local Favorites=require("core.favorites")
local Manifest=require("core.manifest")
local Icons=require("ui.icons")
local M={}
local function cover(p,x,y,w,h)
  if p.builtin then
    G.rect(x,y,w,h,T.c.bg2,4)
    Icons.draw(p.icon or "set_tools",x+w/2-15,y+h/2-15,T.c.accent,1.25)
  else G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t) end
end
local function info(s,p)
  local category=s.mine and (Manifest.location_label(p) or "") or (p.category or "")
  return category.."  •  "..(p.size_label or "")
end
local function favorite(p,x,y)
  if not p.builtin and Favorites.is(p) then Icons.draw("set_favorites",x,y,T.c.yellow,.65) end
end
function M.catalog(s)
  local n=#s.items
  local id=R.id()
  local count=id=="cinema" and 4 or id=="terminal" and 8 or 5
  local first=math.max(1,math.min(s.sel-math.floor(count/2),n-count+1))
  Covers.focus_view(s,tostring(s.filter)..":"..id..":"..first,s.items[s.sel])
  G.header(s:title(),string.format(L("%d de %d"),n>0 and s.sel or 0,n))
  s:draw_tabs()
  local p=s.items[s.sel]
  if not p then
    R.panel(12,86,616,347,{})
    R.txt(L("Nenhum port encontrado"),20,242,600,20,T.c.dim,true,"center")
  elseif id=="cinema" then
    R.panel(12,86,616,171,{})
    cover(p,22,96,262,151)
    R.txt(p.name,299,103,314,28,T.c.text,true)
    R.txt(info(s,p),299,145,314,15,T.c.dim)
    favorite(p,595,184)
    R.txt(L("Detalhes"),299,215,290,16,T.c.accent,true)
    for i=first,math.min(n,first+count-1) do
      local q=s.items[i];local x=12+(i-first)*156;local on=i==s.sel
      R.panel(x,270,148,162,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
      cover(q,x+7,277,134,112)
      R.txt(q.name,x+8,396,132,14,T.c.text,on,"center")
      favorite(q,x+123,412)
    end
  elseif id=="terminal" then
    R.panel(12,86,382,346,{})
    R.txt(L("Catálogo de ports"),25,94,355,15,T.c.accent,true)
    for i=first,math.min(n,first+count-1) do
      local q=s.items[i];local y=121+(i-first)*37;local on=i==s.sel
      if on then G.rect(19,y,368,33,T.c.bg3);G.frame(19,y,368,33,T.c.accent,0,1) end
      R.txt(string.format("%04d",i),26,y+8,49,13,T.c.faint,true)
      R.txt(q.name,80,y+6,282,17,on and T.c.accent or T.c.text,on)
      favorite(q,367,y+8)
    end
    R.panel(405,86,223,346,{border=T.c.accent})
    R.txt(p.name,416,99,201,19,T.c.accent,true)
    cover(p,416,131,201,184)
    R.txt(info(s,p),416,327,201,13,T.c.dim)
    R.txt(L("Detalhes"),416,392,201,18,T.c.accent,true)
  else
    R.panel(12,86,244,346,{})
    cover(p,23,98,222,233)
    R.txt(p.name,23,345,222,21,T.c.text,true)
    R.txt(info(s,p),23,383,222,13,T.c.dim)
    for i=first,math.min(n,first+count-1) do
      local q=s.items[i];local y=86+(i-first)*69;local on=i==s.sel
      R.panel(268,y,360,61,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
      cover(q,279,y+7,69,47)
      R.txt(q.name,359,y+8,248,17,T.c.text,on)
      R.txt(info(s,q),359,y+34,248,12,T.c.dim)
      favorite(q,606,y+39)
    end
  end
  local h={{"a",L("Detalhes")},{"l1/r1",L("Categorias")}}
  if s.mine or s.filter=="installed" then
    if p and not p.builtin then h[#h+1]={"x",L("Desinstalar")} end
  else h[#h+1]={"x",L("Pesquisar")};h[#h+1]={"y",L("Atualizar")} end
  if p and not p.builtin then h[#h+1]={"select",L("Favoritar")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
local function description(c,x,y,w,h)
  local f,lines,lh=G.fit_lines(T.f.body,c.desc,w,h,true)
  for i,l in ipairs(lines) do G.text(f,l,x,y+(i-1)*lh,T.c.dim) end
end
function M.settings(s,Defs)
  G.header(L("Configurações"))
  local id=R.id();local n=#Defs.LIST;local c=Defs.LIST[s.sel]
  if id=="cinema" then
    R.panel(12,52,616,206,{})
    Icons.draw(c.icon,34,83,T.c.accent,3.5)
    R.txt(c.name,150,67,460,29,T.c.text,true)
    description(c,150,112,452,82)
    local ok,status=pcall(c.status)
    R.txt(ok and status or "",150,215,453,18,T.c.accent,true)
    local first=math.floor((s.sel-1)/4)*4+1
    for i=first,math.min(n,first+3) do
      local q=Defs.LIST[i];local x=12+(i-first)*156;local on=i==s.sel
      R.panel(x,272,148,154,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
      Icons.draw(q.icon,x+59,293,on and T.c.accent or T.c.dim,1.25)
      R.txt(q.name,x+7,342,134,16,T.c.text,on,"center")
      R.txt(string.format("%02d",i),x+7,400,134,13,T.c.faint,false,"center")
    end
  elseif id=="terminal" then
    R.panel(12,52,296,380,{})
    local first=math.max(1,math.min(s.sel-4,n-8))
    for i=first,math.min(n,first+8) do
      local q=Defs.LIST[i];local y=62+(i-first)*40;local on=i==s.sel
      if on then G.rect(19,y,281,36,T.c.bg3);G.frame(19,y,281,36,T.c.accent,0,1) end
      R.txt(on and ">" or "-",26,y+9,22,16,T.c.accent,true)
      R.txt(q.name,50,y+9,238,16,T.c.text,on)
    end
    R.panel(319,52,309,380,{border=T.c.accent})
    R.txt(c.name,332,71,283,23,T.c.accent,true)
    Icons.draw(c.icon,332,108,T.c.accent,1.7)
    description(c,332,171,282,132)
    local ok,status=pcall(c.status)
    R.txt(ok and status or "",332,329,283,17,T.c.text,true)
    R.txt(L("Abrir").." >",332,393,283,19,T.c.accent,true)
  else
    R.panel(12,52,229,380,{})
    R.sun(126,112,36,T.c.accent)
    R.origami(99,86,.9)
    R.txt(c.name,24,166,205,23,T.c.text,true,"center")
    description(c,27,208,199,107)
    local ok,status=pcall(c.status)
    R.txt(ok and status or "",25,330,203,15,T.c.accent,true,"center")
    local first=math.floor((s.sel-1)/6)*6+1
    for i=first,math.min(n,first+5) do
      local q=Defs.LIST[i];local pos=i-first;local x=253+(pos%2)*190;local y=52+math.floor(pos/2)*128;local on=i==s.sel
      R.panel(x,y,182,117,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1})
      Icons.draw(q.icon,x+78,y+17,on and T.c.accent or T.c.accent2,1.1)
      R.txt(q.name,x+9,y+58,164,16,T.c.text,on,"center")
      R.txt(string.format("%02d",i),x+9,y+92,164,12,T.c.dim,false,"center")
    end
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local id=R.id();local n=#Defs.LIST
  local step=id=="sakura" and 2 or 1
  if act=="up" or act=="down" then s.sel=(s.sel-1+(act=="up" and -step or step))%n+1
  elseif (id=="cinema" or id=="sakura") and (act=="left" or act=="right") then s.sel=(s.sel-1+(act=="left" and -1 or 1))%n+1
  elseif act=="l1" or act=="r1" then
    local page=id=="cinema" and 4 or id=="sakura" and 6 or 9
    s.sel=math.max(1,math.min(n,s.sel+(act=="l1" and -page or page)))
  elseif id=="terminal" and act=="left" then s.sel=(s.sel-2)%n+1
  elseif act=="a" or (id=="terminal" and act=="right") then App.push("settings_cat",{id=Defs.LIST[s.sel].id})
  elseif act=="b" then App.pop()
  else return false end
  return true
end
function M.splash(s)
  local id=R.id()
  if id=="cinema" then
    G.rect(0,0,640,49,T.c.black)
    G.rect(0,431,640,49,T.c.black)
    G.logo(194,70,"splash",1)
    R.txt("CINEMA EDITION",0,258,640,33,T.c.accent,true,"center")
    G.rect(140,306,360,1,T.c.accent)
  elseif id=="terminal" then
    R.panel(48,68,544,340,{border=T.c.accent})
    G.logo(194,70,"splash",1)
    R.txt("> TERMINAL EDITION",68,256,504,29,T.c.accent,true)
  else
    R.sun(320,145,71,T.c.bg3);R.origami(282,111,1.35)
    G.logo(194,70,"splash",1)
    R.txt("SAKURA EDITION",0,258,640,33,T.c.accent,true,"center")
    G.rect(190,309,260,2,T.c.accent)
  end
  R.txt(require("config").VERSION_NUM,0,326,640,14,T.c.dim,true,"center")
  G.progress(140,362,360,12,math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {}))),T.c.accent)
  R.txt(s.msg or "",68,384,504,14,T.c.dim,false,"center")
end
return M
