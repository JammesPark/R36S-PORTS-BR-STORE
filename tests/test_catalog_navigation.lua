package.path="src/?.lua;src/?/init.lua;"..package.path
local function L(s)return s end
local function noop()end
local function mock(name,value)package.loaded[name]=value or {} end
local p={id="kplayer",name="KPlayer",section="games",category="Multimídia",category_id="multimidia",size_label="18 MB",version="2.1.9"}
local other={id="racing",name="K Racing",section="games",category="Corrida",category_id="corrida",size_label="40 MB",version="1"}
local tool={id="tool",name="K Tool",section="tools",category="Ferramentas",category_id="ferramentas",size_label="2 MB",version="1"}
local prefs={force_port_view="list",list_sort="az"}
local votes={}
local headers,hints,opened,params,removed
local T={style={layout="force"},c={green=1,yellow=2,accent=3},f={},W=640,H=480}
mock("lib.i18n",{L=L,tr=L})
mock("lib.util",{clamp=function(n,a,b)return math.max(a,math.min(b,n))end,slug=function(s)return s:lower():gsub("[^%w]+","-")end})
mock("ui.theme",T)
mock("ui.gfx",{header=function(_,r)headers=r end,hints=function(h)hints=h end,text_fit=noop})
mock("core.compat")
mock("core.catalog",{ports={p,other,tool},filter=function(f,_,section)
  local a={} for _,v in ipairs({p,other,tool}) do if (not section or v.section==section) and (f~="favs" or votes[v.id]) then a[#a+1]=v end end return a end})
mock("core.covers",{focus_view=noop,reset_pending=noop})
mock("core.manifest",{location_label=function()return "SD2"end})
mock("core.categories",{TEST_TYPE_BY_ID={completo={name="Teste completo"}},SECTION_BY_ID={games={name="Ports"},tools={name="Utilitários"}}})
love={graphics={}}
local CG=require("ui.covergrid")
mock("core.favorites",{is=function(v)return votes[v.id]end,toggle=function(v)votes[v.id]=not votes[v.id];return votes[v.id]end})
mock("core.tools")
mock("ui.icons")
mock("ui.coverview")
mock("core.prefs",{get=function(k)return prefs[k]end,set=function(k,v)prefs[k]=v end})
App={status=function()return "none"end,push=function(s,a)opened,params=s,a end,ask_uninstall=function(v)removed=v end,toast=noop,refresh_catalog=noop}
local R=require("ui.portrow")
assert(R.subtitle(p)=="Multimídia  •  18 MB")
assert(R.subtitle(p,true)=="18 MB")
assert(R.subtitle({test_type="completo",size_label="1 MB"},true)=="Teste completo  •  1 MB")
local S=require("ui.screens.store")
local Cat=require("core.catalog");local Lang=require("core.port_language")
Cat.categories={{id=Lang.ALL,name="PT-BR",section="games"},{id="multimidia",name="Multimídia",section="games"}}
S.section="games";S.filter="all";S:build_tabs()
assert(#S.tabs==4 and S.tabs[1].id=="all" and S.tabs[2].id=="cat:"..Lang.ALL and S.tabs[2].label=="PT-BR" and S.tabs[3].id=="cat:multimidia")
S.filter="cat:"..Lang.ALL;S:build_tabs();assert(S.tab==2 and not S:hide_category())
S.section="tools";S.filter="all";S:build_tabs();assert(#S.tabs==2)
S.section="games";S.filter="all"
-- Legacy preferences must not override the new default; explicit choices still persist.
assert(S:view_mode()=="coverflow")
prefs.port_view_v2_force="list"
S.items={p,other};S.sel=1;S.scroll=0;S.section="games";S.filter="all";S.tab=1
S.tabs={{label="Todos"},{label="Multimídia"}}
S.draw_tabs=noop;S.draw_list=noop;S.draw_preview=noop;S.draw_grid=noop;S.draw_showcase=noop
local function label(k)for _,h in ipairs(hints)do if h[1]==k then return h[2]end end end
S:draw();assert(headers:find("Lista",1,true));assert(label("x")=="Pesquisar" and label("select")=="Favoritar")
assert(not label("l1/r1") and label("l2/r2")=="Visual" and label("y")=="Atualizar")
S:action("x");assert(opened=="search" and params.section=="games" and params.scope=="all" and not params.genre)
assert(prefs.list_sort=="az")
S:action("select");S:draw();assert(label("select")=="Desfavoritar")
S.filter="cat:multimidia";S.tab=2;assert(S:hide_category());S:action("x");assert(params.genre=="multimidia" and params.genre_label=="Multimídia")
local Q=require("ui.screens.search")
Q:enter(params);Q.query="K";Q:search();assert(#Q.results==1 and Q.results[1]==p)
p.pt_br={available=true,dubbed=true};Q:enter({section="games",genre=Lang.DUB});Q.query="K";Q:search();assert(#Q.results==1 and Q.results[1]==p)
Q:enter({section="games",genre=Lang.SUB});Q.query="K";Q:search();assert(#Q.results==0)
S.filter="all";S.tab=1;S:action("r2");S:draw();assert(headers:find("Grade",1,true))
S.items={p,other,p,other,p,other,p,other,p};S.sel=1;S:action("down");assert(S.sel==5);S:action("up");assert(S.sel==1);S:action("r3");assert(prefs.port_grid_cols=="5" and S.sel==1);S:draw();assert(headers:find("5x2",1,true));S:action("down");assert(S.sel==6);S:action("l3");assert(prefs.port_grid_details=="compact" and S.sel==6);S:action("l3");assert(prefs.port_grid_details=="full" and S.sel==6);S:action("l3");assert(prefs.port_grid_details=="none");prefs.port_grid_details="1";assert(S:grid_details()=="full");prefs.port_grid_details="0";assert(S:grid_details()=="none");S:action("r3");assert(prefs.port_grid_cols=="6");S:draw();assert(headers:find("6x2",1,true));S:action("r3");assert(prefs.port_grid_cols=="4");S:action("l3");assert(S:grid_columns()==5);S:action("r3");assert(S:grid_columns()==6);S:action("r3");assert(S:grid_columns()==5);S:action("l3");assert(S:grid_details()=="full" and S:grid_columns()==6);local saved_cols=prefs.port_grid_cols;S:action("r3");assert(S:grid_columns()==6 and prefs.port_grid_cols==saved_cols);S:action("l3");assert(S:grid_details()=="none");S.items={p,other};S.sel=1
S:action("r2");S:draw();assert(headers:find("Vitrine",1,true))
S:action("r2");assert(prefs.port_view_v2_force=="coverflow" and S:view_mode()=="coverflow")
local flow_draws=0
mock("ui.aurora_views",{catalog=function(s)assert(s:view_mode()=="coverflow");flow_draws=flow_draws+1 end,catalog_action=function(s,act)if act=="right" then s.sel=s.sel+1;return true end;return false end})
S:draw();assert(flow_draws==1);S.sel=1;S:action("right");assert(S.sel==2);S.sel=1
S:action("r2");assert(prefs.port_view_v2_force=="list")
S.filter="installed";S:draw();assert(label("x")=="Desinstalar");S:action("x");assert(removed==p)
S.filter="all";S.favs=true;S:action("x");assert(params.scope=="favs")
Q:enter(params);Q.query="K";Q:search();assert(#Q.results==1 and Q.results[1]==p)
Q.focus="results";Q:action("select");assert(#Q.results==0)
S.favs=false;S.mine=true;S:action("x");assert(removed==p)
T.style={list="grid"};S.mine=false;assert(S:view_mode()=="coverflow");S:action("r2");S:action("r2");S:draw();assert(label("l2/r2")=="Visual" and headers:find("Grade",1,true))
S:action("r2");S:draw();assert(headers:find("Vitrine",1,true) and prefs.port_view_v2_default=="showcase")
T.style={layout="windowsxp",list="grid"};prefs.port_view_v2_windowsxp="coverflow";assert(S:view_mode()=="grid");S:draw();assert(label("l2/r2") and headers:find("Grade",1,true));S:action("r2");assert(S:view_mode()=="showcase");S:action("r2");assert(S:view_mode()=="list")
print("PASS catalog navigation, scoped search, favorites, category, views, uninstall and ordering")
