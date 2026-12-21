local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.frame_skin")
local Icons=require("ui.icons")
local L=require("lib.i18n").L
local M={}
local Modern=require("ui.modern_skin")
R.txt=function(s,x,y,w,n,c,bold,align)return R.text(s,x,y,w,n,c,align,bold)end
R.panel=Modern.panel
function M.sections(s,cards,shortcuts,info,count,CI)
 R.header(L("Central de Conteúdo"))
 R.text(L("ÁREAS DE CONTEÚDO"),15,54,610,19,R.forest,nil,true)
 for i,c in ipairs(cards)do
  local y=78+(i-1)*80;local on=s.row==1 and s.sel==i
  local fg=R.tile(15,y,610,73,on)
  G.rect(25,y+10,52,52,R.forest,2)
  require("ui.central_icons").draw(c.id,33,y+18,36,R.white)
  R.text(c.name,98,y+10,367,20,fg,nil,true)
  R.text(info[c.id].desc,98,y+39,367,13,fg)
  R.text(c.id~="games" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),470,y+30,144,13,R.forest,"right",true)
 end
 R.text(L("ACESSO RÁPIDO"),15,325,610,17,R.forest,nil,true)
 local w=math.floor((610-(#shortcuts-1)*6)/#shortcuts)
 for i,c in ipairs(shortcuts)do
  local x=15+(i-1)*(w+6);local fg=R.tile(x,350,w,79,s.row==2 and s.sc==i)
  Icons.draw(c.icon,x+w/2-12,359,fg,1)
  R.text(c.label,x+5,389,w-10,13,fg,"center",true)
  R.text(s:shortcut_info(c.id),x+4,409,w-8,10,fg,"center")
 end
 G.hints({{"dpad",L("Navegar")},{"a",L("Entrar")},{"b",L("Voltar")},{"start",L("Downloads")}})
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
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"l1r1",L("Página")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST
  if act=="up" or act=="down" then s.sel=(s.sel-1+(act=="up" and -1 or 1))%n+1;return true
  elseif act=="l1" or act=="r1" then s.sel=math.max(1,math.min(n,s.sel+(act=="l1" and -8 or 8)));return true
  elseif act=="a" or act=="right" then App.push("settings_cat",{id=Defs.LIST[s.sel].id});return true
  elseif act=="b" then App.pop();return true end
  return false
end
return M
