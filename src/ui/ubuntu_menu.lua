-- GNOME activities and dock use the real application routes.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.ubuntu_skin")
local I=require("ui.ubuntu_icons")
local P=require("ui.ubuntu_palette")
local L=require("lib.i18n").L
local C=require("config")
local lg=love.graphics
local M={}
local white=X.hex("#FFFFFF")
local light=X.hex("#DFCCD9")
local function open_store(section)App.push("store",{section=section,filter="all"})end
local APPS={
 {"Central de Conteúdo","store",function(S)S.open("store")end},
 {"Meus Ports","mine",function(S)S.open("installed")end},
 {"Categorias","cats",function(S)S.open("categories")end},
 {"Loja de Temas","themes",function(S)S.open("esthemes")end},
 {"Downloads","download",function(S)S.open("downloads")end},
 {"Configurações","settings",function(S)S.open("settings")end},
 {"Sobre o Projeto","about",function(S)S.open("about")end},
 {"PortMaster","pm",function()App.push("settings_cat",{id="tools"})end},
 {"Utilitários","tools",function()open_store("tools")end},
  {"Favoritos","star",function(S)S.open("favorites")end},
 {"Top Downloads","ranking",function()App.push("ranking")end},
 {"Novidades","news",function(S)S.open("news")end},
 {"Ports de Jogos","games",function()open_store("games")end},
 {"Sair","exit",function(S)S.open("exit")end}
}
local dock={1,2,5,13,6,4,0}
local function current(s)return math.max(1,math.min(#APPS,s.ubuntu_sel or 1))end
local function labels(f,label,x,y,w,c)
 local ff,lines,lh=G.fit_lines(f,L(label),w,30,true)
 for j,line in ipairs(lines)do G.text(ff,line,x,y+(j-1)*lh,c,"center",w)end
end
local function quick_rows()
 local b=require("core.battery").get();local n=require("core.net").current()
 return {
  {label="Estilo escuro",icon="appearance",value=P.dark() and L("LIGADO")or L("DESLIGADO"),run=function()P.set(not P.dark())end},
  {label="Rede e conectividade",icon="wifi",value=n and (n.connected and L("Conectado")or L("Desconectado"))or L("Verificando..."),run=function()App.push("settings_cat",{id="network"})end},
  {label="Bateria",icon="battery",value=b.ok and b.pct.."%"or L("INDISPONÍVEL"),run=function()App.push("battery")end},
  {label="Brilho da tela",icon="settings",value="",run=function()App.push("settings_cat",{id="appearance"})end},
  {label="Áudio",icon="audio",value="",run=function()App.push("settings_cat",{id="audio"})end},
  {label="Configurações",icon="settings",value="",run=function()App.push("settings")end}
 }
end
function M.update(S,s,dt)end
function M.draw(S,s)
 X.topbar();X.dock(1,s.ubuntu_dock and (s.ubuntu_dock_sel or 1)or nil)
 if not s.ubuntu_desktop then
  X.rect(55,28,585,452,{.08,.04,.08,.65})
  X.rect(188,43,320,32,white,16);I.draw("search",199,49,nil,.75)
  X.txt(T.f.small,L("Digite para pesquisar..."),224,52,273,X.hex("#625963"))
  X.rect(310,88,77,42,X.hex("#693345"),7);X.edge(310,88,77,42,X.hex("#E95420"),7)
  G.brand_in_box(313,90,71,38,"about")
  G.text(T.f.h3,L("Aplicativos"),189,140,white,"center",319)
  local cur=current(s)
  for i,q in ipairs(APPS)do
   local k=i-1;local x=81+(k%5)*108;local y=166+math.floor(k/5)*87
   if i==cur and not s.ubuntu_dock then X.rect(x,y,103,76,{1,1,1,.09},10);X.edge(x,y,103,76,X.hex("#F05B2B"),10);X.edge(x+1,y+1,101,74,X.hex("#F05B2B"),9)end
   I.draw(q[2],x+34,y+5,nil,1.55)
   labels(T.f.small,C.OS_MODE and q[1]=="Sair" and "Energia"or q[1],x+3,y+46,97,white)
  end
 else
  X.txt(T.f.h1,"R36S PORTS BR STORE",86,368,525,white)
  X.txt(T.f.body,"Sunset Edition  •  "..C.VERSION,87,400,525,light)
  I.draw("folder",556,54,nil,1.8);labels(T.f.small,"Meus Ports",524,105,110,white)
  local p=s.featured and s.featured[s.feat_i or 1]
  if p then
   local Covers=require("core.covers")
   X.rect(104,95,300,248,{.10,.05,.10,.5},16)
   G.cover_fit(Covers.get(p),p,124,109,260,190,Covers.is_loading(p),App.t)
   X.txt(T.f.bodyb,p.name,124,310,260,white)
  end
 end
 if s.ubuntu_quick then
  local rows=quick_rows();local cur=s.ubuntu_quick_sel or 1
  X.rect(346,34,283,326,{0,0,0,.42},12);X.rect(342,30,283,326,X.hex("#302830"),12)
  X.txt(T.f.h3,L("Configurações rápidas"),355,42,254,white)
  for i,q in ipairs(rows)do
   local yy=72+(i-1)*44
   X.rect(352,yy,263,40,i==cur and X.hex("#8D4434")or X.hex("#494049"),9)
   if i==cur then X.edge(352,yy,263,40,X.hex("#F16B39"),9)end
   I.draw(q.icon,359,yy+8,nil,.95)
   X.txt(T.f.bodyb,L(q.label),391,yy+4,214,white)
   if q.value~=""then X.txt(T.f.small,q.value,391,yy+22,214,light)end
  end
 end
 -- Keep the dock's application-grid button visible. Footer is local to content.
 X.rect(55,449,585,31,{.08,.04,.08,.65})
 local hints=s.ubuntu_quick and "A  "..L("Abrir").."    B  "..L("Voltar") or "A  "..L("Abrir").."    X  "..L("Pesquisar").."    Y  "..L("Atividades").."    R1  "..L("Configurações rápidas")
 G.text(T.f.small,hints,61,457,white,"center",573)
end
function M.action(S,s,act)
 if s.ubuntu_quick then
  local n=#quick_rows();local cur=s.ubuntu_quick_sel or 1
  if act=="up"then s.ubuntu_quick_sel=(cur-2)%n+1
  elseif act=="down"then s.ubuntu_quick_sel=cur%n+1
  elseif act=="a"then quick_rows()[cur].run()
  elseif act=="b"or act=="r1"then s.ubuntu_quick=false end
  return
 end
 if act=="r1"then s.ubuntu_quick=true;s.ubuntu_quick_sel=1;return end
 if act=="y"then s.ubuntu_desktop=not s.ubuntu_desktop;s.ubuntu_dock=s.ubuntu_desktop;return end
 if act=="x"then App.push("search",{scope="all"});return end
 if act=="select"and require("core.updnotice").pending()then App.push("update");return end
 if act=="b"then
  if s.ubuntu_dock and not s.ubuntu_desktop then s.ubuntu_dock=false
  elseif require("core.prefs").get("exit_mode")=="quit"and not C.OS_MODE then App.quit()else S.exit_dialog()end
  return
 end
 if act=="l1"then s.ubuntu_dock=not s.ubuntu_dock;return end
 if s.ubuntu_desktop and not s.ubuntu_dock then s.ubuntu_dock=true end
 if s.ubuntu_dock then
  local i=s.ubuntu_dock_sel or 1
  if act=="up"then s.ubuntu_dock_sel=(i-2)%#dock+1
  elseif act=="down"then s.ubuntu_dock_sel=i%#dock+1
  elseif act=="right"then s.ubuntu_dock=false;s.ubuntu_desktop=false
  elseif act=="a"then if dock[i]==0 then s.ubuntu_desktop=false;s.ubuntu_dock=false else APPS[dock[i]][3](S)end end
 else
  local i=current(s)
  if act=="left"and (i-1)%5==0 then s.ubuntu_dock=true
  elseif act=="left"or act=="right"or act=="up"or act=="down"then
   local d=({left=-1,right=1,up=-5,down=5})[act];s.ubuntu_sel=(i-1+d)%#APPS+1
  elseif act=="a"then APPS[i][3](S)end
 end
end
return M
