local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.console_skin")
local L=require("lib.i18n").L
local Icons=require("ui.icons")
local Covers=require("core.covers")
local Manifest=require("core.manifest")
local Favorites=require("core.favorites")
local M={}
local function cover(p,x,y,w,h)
  if p.builtin then G.cover(nil,p,x,y,w,h,false,App.t)
  else G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t) end
end
local function info(s,p) return (s.mine and Manifest.location_label(p) or p.category or "").."  •  "..(p.size_label or "") end
local function fav(p,x,y) if not p.builtin and Favorites.is(p) then Icons.draw("set_favorites",x,y,T.c.yellow,.65) end end
local function panel(x,y,w,h,on) R.panel(x,y,w,h,{bg=on and T.c.bg3 or T.c.bg1,border=on and T.c.accent or T.c.line,lw=on and 2 or 1}) end
function M.catalog(s)
  local id=R.id();local n=#s.items;local p=s.items[s.sel]
  local grid=id=="xbox360metro" or id=="seriesx"
  local count=grid and 8 or 5
  local first=math.max(1,math.min(s.sel-math.floor(count/2),n-count+1))
  Covers.focus_view(s,tostring(s.filter)..":"..id..":"..first,p)
  G.header(s:title(),string.format(L("%d de %d"),n>0 and s.sel or 0,n));s:draw_tabs()
  if not p then
    panel(12,86,616,346,false);R.txt(L("Nenhum port encontrado"),20,243,600,21,T.c.dim,true,"center")
  elseif grid then
    for i=first,math.min(n,first+7) do
      local j=i-first;local x=12+(j%4)*105;local y=87+math.floor(j/4)*171;local q=s.items[i]
      panel(x,y,98,161,i==s.sel)
      cover(q,x+5,y+5,88,120);R.txt(q.name,x+5,y+132,88,12,T.c.text,i==s.sel,"center");fav(q,x+77,y+6)
    end
    panel(438,87,190,332,false);cover(p,449,99,168,198)
    R.txt(p.name,448,310,170,19,T.c.text,true);R.txt(info(s,p),448,346,170,12,T.c.dim)
    R.txt(L("Detalhes"),448,389,170,16,T.c.accent,true)
  elseif id=="aurora" then
    for _,d in ipairs({-2,2,-1,1,0}) do
      local i=s.sel+d
      if i>=1 and i<=n then
        local w=d==0 and 154 or math.abs(d)==1 and 112 or 88
        local h=d==0 and 222 or math.abs(d)==1 and 180 or 146
        R.flow(s.items[i],cover,320+d*112-w/2,233-h/2,w,h,d)
      end
    end
    R.txt(p.name,20,358,600,25,T.c.text,true,"center")
    R.txt(info(s,p),20,394,600,15,T.c.dim,false,"center");fav(p,604,407)
  elseif id=="ps4" then
    for i=first,math.min(n,first+4) do local q=s.items[i];local x=12+(i-first)*124
      panel(x,102,116,155,i==s.sel);cover(q,x+5,107,106,118);R.txt(q.name,x+4,233,108,12,T.c.text,i==s.sel,"center");fav(q,x+92,110)
    end
    R.txt(p.name,18,270,604,26,T.c.text,true)
    panel(18,313,604,116,false);cover(p,27,321,140,99)
    R.txt(info(s,p),181,332,425,15,T.c.dim)
    R.txt(L("Detalhes"),181,384,425,18,T.c.accent,true)
  else
    for i=first,math.min(n,first+4) do local q=s.items[i];local x=12+(i-first)*124
      panel(x,87,116,88,i==s.sel);cover(q,x+4,91,108,80)
    end
    panel(12,187,616,245,false);cover(p,275,198,342,222)
    R.txt(p.name,25,202,237,26,T.c.text,true)
    R.txt(info(s,p),25,259,237,14,T.c.dim)
    panel(25,337,237,42,true);R.txt(L("Detalhes"),30,348,227,18,T.c.text,true,"center");fav(p,244,398)
  end
  local h={{"a",L("Detalhes")},{"l1/r1",L("Categorias")}}
  if s.mine or s.filter=="installed" then if p and not p.builtin then h[#h+1]={"x",L("Desinstalar")} end
  else h[#h+1]={"x",L("Pesquisar")};h[#h+1]={"y",L("Atualizar")} end
  if p and not p.builtin then h[#h+1]={"select",L("Favoritar")} end
  h[#h+1]={"l2/r2",L("Visual")};h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.catalog_action(s,act)
  local n=#s.items;if n==0 then return false end
  local grid=R.id()=="seriesx" or R.id()=="xbox360metro";local d
  if act=="left" then d=-1 elseif act=="right" then d=1 elseif act=="up" then d=grid and -4 or -1 elseif act=="down" then d=grid and 4 or 1 end
  if not d then return false end
  s.sel=(s.sel-1+d)%n+1;s:clamp();return true
end
function M.settings(s,Defs)
  G.header(L("Configurações"))
  local id=R.id();local n=#Defs.LIST;local c=Defs.LIST[s.sel]
  local horizontal=id=="ps4" or id=="ps5" or id=="aurora"
  local grid=id=="xbox360metro" or id=="seriesx"
  local per=horizontal and 5 or 8
  local first=math.floor((s.sel-1)/per)*per+1
  for i=first,math.min(n,first+per-1) do
    local j=i-first;local q=Defs.LIST[i];local x,y,w,h
    if horizontal then x,y,w,h=12+j*124,58,116,105 else x,y,w,h=12+(j%4)*154,58+math.floor(j/4)*90,146,82 end
    panel(x,y,w,h,i==s.sel);Icons.draw(q.icon,x+w/2-17,y+9,T.c.accent,1.4)
    R.txt(q.name,x+6,y+h-25,w-12,14,T.c.text,i==s.sel,"center")
  end
  local top=horizontal and 179 or 245
  panel(12,top,616,432-top,false)
  R.txt(c.name,25,top+12,590,23,T.c.text,true)
  local font,lines,lh=G.fit_lines(T.f.body,c.desc,580,math.max(28,432-top-100),true)
  for i,l in ipairs(lines) do G.text(font,l,25,top+49+(i-1)*lh,T.c.dim) end
  local ok,status=pcall(c.status)
  R.txt(ok and status or "",25,396,480,15,T.c.accent,true)
  R.txt(L("Abrir"),515,396,99,15,T.c.text,true,"right")
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST;local id=R.id();local grid=id=="xbox360metro" or id=="seriesx";local d
  if act=="left" then d=-1 elseif act=="right" then d=1 elseif act=="up" then d=grid and -4 or -1 elseif act=="down" then d=grid and 4 or 1
  elseif act=="l1" then d=grid and -8 or -5 elseif act=="r1" then d=grid and 8 or 5
  elseif act=="a" then App.push("settings_cat",{id=Defs.LIST[s.sel].id});return true
  elseif act=="b" then App.pop();return true else return false end
  s.sel=(s.sel-1+d)%n+1;return true
end
function M.splash(s)
  G.logo(194,70,"splash",1)
  R.txt(R.name(),0,255,640,37,T.c.accent,true,"center")
  R.txt("R36S PORTS BR STORE",0,308,640,21,T.c.text,true,"center")
  R.txt(require("config").VERSION_NUM,0,337,640,14,T.c.dim,false,"center")
  G.progress(140,370,360,12,math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {}))),T.c.accent)
  R.txt(s.msg or "",68,393,504,14,T.c.dim,false,"center")
end
return M
