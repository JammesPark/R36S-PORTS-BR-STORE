-- Explorer and Control Panel. Real catalogue and existing action handlers.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.vista_skin")
local I=require("ui.vista_icons")
local L=require("lib.i18n").L
local Covers=require("core.covers")
local Catalog=require("core.catalog")
local Favorites=require("core.favorites")
local Manifest=require("core.manifest")
local M={}
local h=X.hex
local function txt(f,s,x,y,w,c)X.txt(f,s,x,y,w,c)end
local function explorer(title,right)
 X.glass(4,4,632,438,false);X.controls(550,9);I.draw("store",10,10,nil,.75);txt(T.f.bodyb,title,34,10,500,X.ink)
 X.button(11,36,27,25,false);G.text(T.f.h3,"‹",11,37,X.blue,"center",27)
 X.button(42,36,27,25,false);G.text(T.f.h3,"›",42,37,X.blue,"center",27)
 X.button(74,36,389,25,false);I.draw("store",80,41,nil,.65);txt(T.f.small,"R36S PORTS BR STORE  ›  "..title,101,42,354,X.ink)
 X.button(468,36,159,25,false);I.draw("search",603,41,nil,.65);txt(T.f.small,L("Pesquisar"),475,42,123,X.ink)
 X.grad(10,65,620,26,h("#F5FBF7"),h("#D4E6DF"));X.edge(10,65,620,26,h("#90AEA6"))
 txt(T.f.small,right or title,18,71,600,X.ink)
 X.rect(10,91,620,326,X.white);X.edge(10,91,620,326,h("#90AEA6"))
 X.grad(11,92,132,324,h("#F0F7FC"),h("#E6F0F9"));X.rect(143,92,1,324,h("#C0D4E3"))
 X.grad(10,417,620,20,h("#F5FBF7"),h("#DFEDE5"));X.edge(10,417,620,20,h("#90AEA6"))
end
function M.catalog(s)
 local n=#s.items;local p=s.items[s.sel];Covers.focus_view(s,tostring(s.filter)..":vista:"..s.sel,p)
 explorer(s:title(),string.format(L("%d de %d"),p and s.sel or 0,n))
 local first=math.max(1,math.min(s.tab-4,#s.tabs-9))
 for i=first,math.min(#s.tabs,first+8)do local yy=101+(i-first)*32;if i==s.tab then X.button(15,yy,123,29,true)end;I.draw("categories",19,yy+5,nil,.75);txt(T.f.small,s.tabs[i].label,42,yy+7,93,X.ink)end
 G.button_icon("l1",16,390);G.button_icon("r1",76,390)
 local grid=s.vista_grid~=false
 if p then
  if grid then
   local start=math.floor((s.sel-1)/8)*8+1
   for i=start,math.min(n,start+7)do local k=i-start;local x=151+k%4*119;local y=99+math.floor(k/4)*151;local q=s.items[i]
    X.button(x,y,113,145,i==s.sel)
    if q.builtin then G.cover(nil,q,x+19,y+5,75,100,false,App.t)
    else G.cover(Covers.get(q),q,x+19,y+5,75,100,Covers.is_loading(q),App.t)end
    txt(T.f.small,q.name,x+5,y+112,103,X.ink)
    txt(T.f.small,s.mine and (Manifest.location_label(q) or "") or (q.size_label or ""),x+5,y+128,103,T.c.dim)
   end
  else
   local start=math.max(1,math.min(s.sel-3,n-7))
   for i=start,math.min(n,start+7)do local y=100+(i-start)*38;local q=s.items[i];if i==s.sel then X.button(151,y,465,35,true)end
    I.draw(q.builtin and q.icon or "games",157,y+6,nil,.85);txt(T.f.bodyb,q.name,184,y+5,330,X.ink);txt(T.f.small,q.size_label or "",518,y+7,93,T.c.dim)
   end
  end
  txt(T.f.small,p.name,17,421,601,X.ink)
 else txt(T.f.bodyb,L("Nenhum port encontrado"),155,220,460,T.c.dim)end
 local hints={{"a",L("Detalhes")},{"l2/r2",L("Visual")}}
 if s.mine or s.filter=="installed" then if p and not p.builtin then hints[#hints+1]={"x",L("Desinstalar")}end else hints[#hints+1]={"x",L("Pesquisar")};hints[#hints+1]={"y",L("Atualizar")}end
 if p and not p.builtin then hints[#hints+1]={"select",Favorites.is(p) and L("Desfavoritar") or L("Favoritar")}end
 hints[#hints+1]={"b",L("Voltar")};G.hints(hints)
end
function M.catalog_action(s,act)
 if act=="l2" or act=="r2" then s.vista_grid=s.vista_grid==false;Covers.reset_pending();return true end
 local n=#s.items
 if s.vista_grid~=false and n>0 and (act=="left" or act=="right" or act=="up" or act=="down") then
  local d=({left=-1,right=1,up=-4,down=4})[act];s.sel=math.max(1,math.min(n,s.sel+d));s:clamp();return true
 end
 return false
end
function M.settings(s,Defs)
 return require("ui.vista_control").draw(s,Defs,explorer)
end
function M.settings_action(s,act,Defs)
 return require("ui.vista_control").action(s,act,Defs)
end
return M
