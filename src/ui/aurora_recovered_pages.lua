local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.aurora_skin")
local Icons=require("ui.icons")
local L=require("lib.i18n").L
local M={}
function M.sections(s,cards,shortcuts,info,count,CI)
  R.header(L("Central de Conteúdo"))
  R.txt(L("ÁREAS DE CONTEÚDO"),12,53,616,11,T.c.accent,true)
  local w=math.floor((616-(#cards-1)*10)/#cards)
  for i,c in ipairs(cards) do
    local x=12+(i-1)*(w+10);local on=s.row==1 and s.sel==i
    local fg=R.tile(x,77,w,195,on)
    -- Preserve the specially approved PortMaster boat/PM mark.
    require("ui.central_icons").draw(c.id,x+w/2-24,107,48,fg)
    local label=c.name
    -- The full translated label remains available and fits at 640x480.
    R.txt(label,x+8,181,w-16,16,fg,true,"center")
    R.txt(c.id~="games" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),x+8,222,w-16,13,fg,true,"center")
  end
  R.txt(L("ACESSO RÁPIDO"),12,288,616,11,T.c.accent,true)
  local sw=math.floor((616-(#shortcuts-1)*8)/#shortcuts)
  local ico={search="search",favs="set_favorites",news="news",esthemes="set_appearance",ranking="ranking"}
  for i,c in ipairs(shortcuts) do
    local x=12+(i-1)*(sw+8)
    local fg=R.tile(x,312,sw,118,s.row==2 and s.sc==i)
    if c.id=="ranking" then
      -- Ranking bars in the same monochrome visual language.
      G.rect(x+sw/2-15,337,7,20,fg,1)
      G.rect(x+sw/2-4,329,7,28,fg,1)
      G.rect(x+sw/2+7,341,7,16,fg,1)
    else Icons.draw(ico[c.id] or "generic",x+sw/2-18,328,fg,1.5) end
    R.txt(c.label,x+4,377,sw-8,13,fg,true,"center")
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Entrar")},{"b",L("Voltar")},{"start",L("Downloads")}})
end
function M.settings(s,Defs)
  R.header(L("Configurações"))
  local n=#Defs.LIST;local c=Defs.LIST[s.sel];local first=math.max(1,math.min(s.sel-4,n-8))
  for i=first,math.min(n,first+8) do local q=Defs.LIST[i];local y=55+(i-first)*42
    R.strip(12,y,270,37,i==s.sel);Icons.draw(q.icon,21,y+7,T.c.accent,.85);R.txt(q.name,52,y+8,222,16,T.c.text,i==s.sel)
  end
  R.panel(294,55,334,377,{})
  Icons.draw(c.icon,309,72,T.c.accent,2.4);R.txt(c.name,309,144,303,24,T.c.text,true)
  R.paragraph(c.desc,309,192,303,119)
  local ok,st=pcall(c.status);R.txt(ok and st or "",309,326,303,16,T.c.accent,true)
  R.strip(309,377,303,40,true);R.txt(L("Abrir"),314,388,293,17,T.c.text,true,"center")
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"l1r1",L("Página")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST;local d=({up=-1,down=1,left=-1,right=1,l1=-8,r1=8})[act]
  if d then s.sel=(s.sel-1+d)%n+1
  elseif act=="a" then App.push("settings_cat",{id=Defs.LIST[s.sel].id})
  elseif act=="b" then App.pop() else return false end
  return true
end
return M
