-- Custom catalogue and FRAME settings; actual operations stay in screens.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.modern_skin")
local L=require("lib.i18n").L
local Icons=require("ui.icons")
local M={}
function M.catalog(s)
  local Covers=require("core.covers")
  local Manifest=require("core.manifest")
  local Favorites=require("core.favorites")
  local n=#s.items
  local first=math.max(1,math.min(s.sel-2,n-5))
  Covers.focus_view(s,tostring(s.filter)..":"..T.style.layout..":"..first,s.items[s.sel])
  G.header(s:title(),string.format(L("%d de %d"),n>0 and s.sel or 0,n))
  s:draw_tabs()
  local frame=R.frame()
  local top=87;local x=12
  R.panel(x,top,344,346,{border=T.c.line,r=8})
  for i=first,math.min(first+5,n) do
    local p=s.items[i];local y=top+8+(i-first)*55;local on=i==s.sel
    local bg=frame and (on and R.lime or T.c.bg1) or (on and T.c.bg3 or T.c.bg1)
    R.panel(x+5,y,334,49,{bg=bg,border=on and T.c.accent or T.c.line,lw=on and 2 or 1,r=5})
    if p.builtin then Icons.draw(p.icon or "set_tools",x+24,y+10,T.c.accent2,1.1)
    else G.cover(Covers.get(p),p,x+11,y+5,61,39,Covers.is_loading(p),App.t) end
    local color=frame and R.ink or T.c.text
    R.txt(p.name,x+82,y+5,232,15,color,on)
    local info=s.mine and (Manifest.location_label(p) or "") or (p.category or "")
    R.txt(info.."  •  "..(p.size_label or ""),x+82,y+28,232,11,frame and T.c.dim or T.c.dim)
    if not p.builtin and Favorites.is(p) then Icons.draw("set_favorites",x+315,y+17,T.c.yellow,.7) end
  end
  R.panel(367,top,261,346,{border=T.c.accent2,r=8})
  local p=s.items[s.sel]
  if p then
    if p.builtin then Icons.draw(p.icon or "set_tools",469,143,T.c.accent2,2.5)
    else G.cover(Covers.get(p),p,376,98,243,197,Covers.is_loading(p),App.t) end
    R.txt(p.name,378,307,237,20,T.c.text,true)
    R.txt(p.category or "",378,336,237,13,T.c.dim)
    R.txt(p.size_label or "",378,358,237,13,T.c.dim)
    R.panel(378,386,239,34,{bg=frame and R.lime or T.c.bg3,border=T.c.accent,lw=2})
    R.txt(L("Detalhes"),388,395,219,15,T.c.text,true,"center")
  else R.txt(L("Nenhum port encontrado"),375,245,245,16,T.c.dim,false,"center") end
  local h={{"a",L("Detalhes")},{"l1/r1",L("Categorias")}}
  if s.mine or s.filter=="installed" then
    if p and not p.builtin then h[#h+1]={"x",L("Desinstalar")} end
  else h[#h+1]={"x",L("Pesquisar")};h[#h+1]={"y",L("Atualizar")} end
  if p and not p.builtin then h[#h+1]={"select",L("Favoritar")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.settings(s,Defs)
  G.header(L("Configurações"))
  G.rect(0,41,230,403,R.ink)
  local n=#Defs.LIST
  local first=math.max(1,math.min(s.sel-4,n-8))
  for i=first,math.min(first+8,n) do
    local cat=Defs.LIST[i];local y=55+(i-first)*42;local on=i==s.sel
    if on then G.rect(9,y,212,37,R.lime,4) end
    Icons.draw(cat.icon,17,y+8,on and R.ink or R.white,.85)
    R.txt(cat.name,45,y+8,170,16,on and R.ink or R.white,on)
  end
  local c=Defs.LIST[s.sel]
  R.panel(243,54,383,378,{bg=T.c.bg1})
  R.mark(263,72,1.4,R.forest)
  R.txt(c.name,263,123,343,26,R.ink,true)
  local f,lines,lh=G.fit_lines(T.f.body,c.desc,337,110,true)
  for i,l in ipairs(lines) do G.text(f,l,263,171+(i-1)*lh,T.c.dim) end
  local ok,st=pcall(c.status)
  G.rect(262,295,344,49,T.c.bg2,3)
  R.txt(ok and st or "",273,310,322,17,R.forest,true)
  G.rect(262,371,344,42,R.lime,4)
  R.txt(L("Abrir"),273,382,322,18,R.ink,true,"center")
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST
  if act=="up" or act=="down" then s.sel=(s.sel-1+(act=="up" and -1 or 1))%n+1;return true
  elseif act=="l1" or act=="r1" then s.sel=math.max(1,math.min(n,s.sel+(act=="l1" and -8 or 8)));return true
  elseif act=="a" or act=="right" then App.push("settings_cat",{id=Defs.LIST[s.sel].id});return true
  elseif act=="b" then App.pop();return true end
  return false
end
function M.splash(s)
  if R.frame() then
    R.mark(282,75,3,R.forest)
    R.txt("FRAME",0,170,640,53,R.ink,true,"center")
    R.txt("R36S PORTS BR STORE",0,236,640,23,R.forest,true,"center")
    G.rect(180,284,280,4,R.lime)
  else
    R.panel(20,19,600,442,{border=R.purple,r=15})
    G.logo(194,70,"splash",1)
    R.txt("PRISM NEON",0,262,640,32,T.c.text,true,"center")
  end
  R.txt(require("config").VERSION_NUM,0,316,640,15,T.c.dim,true,"center")
  G.progress(135,370,370,14,math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {}))),T.c.accent)
  R.txt(s.msg or "",35,397,570,14,T.c.dim,false,"center")
end
return M
