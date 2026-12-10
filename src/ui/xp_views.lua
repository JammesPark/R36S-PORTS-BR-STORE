-- Control Panel and Explorer presentation, native controllers unchanged.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.xp_skin")
local I=require("ui.xp_icons")
local L=require("lib.i18n").L
local M={}
function M.settings(s,Defs)
  G.header(L("Configurações"))
  local first,last=s.top*3+1,math.min(#Defs.LIST,(s.top+3)*3)
  for i=first,last do
    local cat=Defs.LIST[i];local x=12+((i-1)%3)*208;local y=48+(math.floor((i-1)/3)-s.top)*132
    X.button(x,y,200,124,i==s.sel);I.draw(cat.icon,x+9,y+10,nil,1.5)
    G.text_fit(T.f.bodyb,cat.name,x+50,y+12,143,X.ink)
    local f,lines,lh=G.fit_lines(T.f.small,cat.desc,180,49,true)
    for j,line in ipairs(lines) do G.text(f,line,x+10,y+52+(j-1)*lh,X.ink) end
    local ok,st=pcall(cat.status);G.text_fit(T.f.small,ok and st or "",x+10,y+103,180,X.ink)
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
return M
