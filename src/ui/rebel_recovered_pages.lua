local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.rebel_gfx")
local Icons=require("ui.icons")
local L=require("lib.i18n").L
local M={}
local function headline(t,x,y,w)
  R.slash(x,y,w,29,R.white,nil,9)
  R.text(t,x+12,y+5,w-24,16,R.black,nil,true)
end
function M.sections(s,cards,shortcuts,info,count,CI)
  R.header(L("Central de Conteúdo"))
  headline(L("ÁREAS DE CONTEÚDO"),13,49,614)
  local w=math.floor((614-(#cards-1)*9)/#cards)
  local I=require("ui.icons")
  for i,c in ipairs(cards) do
    local x=13+(i-1)*(w+9);local y=87;local on=s.row==1 and s.sel==i
    local fg=R.tile(x,y,w,196,on)
    require("ui.central_icons").draw(c.id,x+w/2-27,y+20,54,fg)
    R.text(c.name,x+15,y+83,w-30,18,fg,"center",true)
    R.paragraph(info[c.id].desc,x+20,y+108,w-40,48,fg)
    R.slash(x+11,y+160,w-22,27,on and R.black or R.red,nil,7)
    R.text(c.id~="games" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),x+20,y+165,w-40,13,R.white,"center",true)
  end
  headline(L("ACESSO RÁPIDO"),13,296,614)
  local sw=math.floor((614-(#shortcuts-1)*7)/#shortcuts)
  for i,c in ipairs(shortcuts) do
    local x=13+(i-1)*(sw+7);local on=s.row==2 and s.sc==i
    local fg=R.tile(x,334,sw,96,on)
    I.draw(c.icon,x+sw/2-17,346,fg,1.4)
    R.text(c.label,x+8,389,sw-16,13,fg,"center",true)
    R.text(s:shortcut_info(c.id),x+10,408,sw-20,10,fg,"center")
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Entrar")},{"b",L("Voltar")},{"start",L("Downloads")}})
end
function M.settings(s,Defs)
  local Icons=require("ui.icons")
  G.header(L("Configurações"))
  local n=#Defs.LIST
  local start=math.max(1,math.min(s.sel-4,n-8))
  for i=start,math.min(start+8,n) do
    local cat=Defs.LIST[i];local y=54+(i-start)*42
    R.slash(12,y,222,37,i==s.sel and R.red or R.dark,i==s.sel and R.white or R.dim,9)
    Icons.draw(cat.icon,27,y+8,R.white,.85)
    R.text(cat.name,52,y+9,168,16,R.white,nil,i==s.sel)
  end
  local c=Defs.LIST[s.sel]
  G.panel(246,53,380,379,{bg=R.dark,border=R.gray})
  R.slash(256,65,358,47,R.white,nil,13)
  R.text(c.name,273,76,326,23,R.black,nil,true)
  Icons.draw(c.icon,272,131,R.white,1.8)
  local df,dl,lh=G.fit_lines(T.f.body,c.desc,314,125,true)
  for k,line in ipairs(dl) do G.text(df,line,270,200+(k-1)*lh,R.white) end
  local ok,state=pcall(c.status)
  R.slash(267,318,338,46,R.black,R.dim,9)
  R.text(ok and state or "",279,331,310,17,R.white,"center",true)
  R.slash(266,376,340,40,R.red,R.white,12)
  R.text(L("Abrir"),282,383,310,21,R.white,"center",true)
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
