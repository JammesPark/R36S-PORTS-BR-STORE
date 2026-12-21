-- Explorer and Control Panel. Real catalogue and existing action handlers.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.vista_skin")
local I=require("ui.vista_icons")
local L=require("lib.i18n").L
local M={}
local h=X.hex
local function txt(f,s,x,y,w,c)X.txt(f,s,x,y,w,c)end
local function explorer(title,right)
 X.glass(4,4,632,438,false);X.controls(550,9);I.draw("store",10,10,nil,.75);txt(T.f.bodyb,title,34,10,500,X.ink)
 X.button(11,36,27,25,false);G.text(T.f.h3,"‹",11,37,X.blue,"center",27)
 X.button(42,36,27,25,false);G.text(T.f.h3,"›",42,37,X.blue,"center",27)
 X.button(74,36,389,25,false);I.draw("store",80,41,nil,.65);txt(T.f.small,"R36S PORTS STORE  ›  "..title,101,42,354,X.ink)
 X.button(468,36,159,25,false);I.draw("search",603,41,nil,.65);txt(T.f.small,L("Pesquisar"),475,42,123,X.ink)
 X.grad(10,65,620,26,h("#F5FBF7"),h("#D4E6DF"));X.edge(10,65,620,26,h("#90AEA6"))
 txt(T.f.small,right or title,18,71,600,X.ink)
 X.rect(10,91,620,326,X.white);X.edge(10,91,620,326,h("#90AEA6"))
 X.grad(11,92,132,324,h("#F0F7FC"),h("#E6F0F9"));X.rect(143,92,1,324,h("#C0D4E3"))
 X.grad(10,417,620,20,h("#F5FBF7"),h("#DFEDE5"));X.edge(10,417,620,20,h("#90AEA6"))
end
M.explorer=explorer
function M.settings(s,Defs)
 return require("ui.vista_control").draw(s,Defs,explorer)
end
function M.settings_action(s,act,Defs)
 return require("ui.vista_control").action(s,act,Defs)
end
return M
