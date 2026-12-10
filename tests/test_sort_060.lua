-- A-Z / Recentes e alternancia X sem abrir janela do LÖVE.
package.path="src/?.lua;src/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end,tr=function(s)return s end}
package.loaded["ui.theme"]={c={}}
package.loaded["lib.util"]={}
package.loaded["config"]={}
local prefs={list_sort="catalog"}
package.loaded["core.prefs"]={get=function(k)return prefs[k] end,set=function(k,v)prefs[k]=v end}
package.loaded["core.clock"]={}
package.loaded["core.catalog"]={added_day=function(p)
  local s=p.added
  if not s or not s:match("^%d%d%d%d%-%d%d%-%d%d$") then return nil end
  local clean=s:gsub("%-","")
  return tonumber(clean)
end}
App={status=function()return "none" end}
local X=require("ui.settings_extra")
assert(X.cycle_view_sort()=="name")
assert(X.cycle_view_sort()=="recent")
local items={{name="Antigo",added="2024-01-01"},{name="Novo",added="2026-11-17"},
  {name="Sem data"},{name="Medio",added="2026-01-05"}}
X.sort_ports(items,"list_sort")
assert(items[1].name=="Novo" and items[2].name=="Medio"
   and items[3].name=="Antigo" and items[4].name=="Sem data")
assert(X.cycle_view_sort()=="catalog")
assert(X.cycle_view_sort()=="name")
X.sort_ports(items,"list_sort")
assert(items[1].name=="Antigo" and items[4].name=="Sem data")
print("Ordenacao A-Z/Recentes, datas ausentes e ciclo com X: OK")

-- Expensive installed status must run once per row, not once per comparison.
local calls=0
App.status=function(p) calls=calls+1;return p.installed and "installed" or "none" end
prefs.list_sort="installed"
local a,b,c,d={name="A"},{name="B",installed=true},{name="C"},{name="D",installed=true}
local rows={a,b,c,d}
X.sort_ports(rows,"list_sort")
assert(calls==4 and rows[1]==b and rows[2]==d and rows[3]==a and rows[4]==c)
print("Sort keys computed once, stable order preserved: OK")
