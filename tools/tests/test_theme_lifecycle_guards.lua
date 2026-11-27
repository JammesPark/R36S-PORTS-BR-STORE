-- Regressao de seguranca: recusas no nucleo antes de iniciar a thread/ativacao.
package.path="game/?.lua;game/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end}
package.loaded["config"]={APP_DIR="/tmp",TMP_DIR="/tmp",FETCH_SH="/tmp/fetch.sh",SPACE_MARGIN=1024}
package.loaded["core.osdetect"]={}
package.loaded["core.esthemes_scan"]={}
package.loaded["core.esgallery"]={}
package.loaded["lib.json"]={decode=function()return {} end,encode=function()return "{}" end}
package.loaded["lib.util"]={}
package.loaded["core.fetcher"]={}
local M=require("core.esthemes")
local t={id="theme1",name="Theme",folder="theme-folder",
  compat={arkos="experimental"},download_url="https://github.com/a/b/archive/HEAD.zip"}
local ok= M.start_install(t,"/roms/themes","darkos","theme-folder")
assert(ok==false,"SO nao declarado permitiu iniciar instalacao")
local bad={id="theme2",name="Unavailable",folder="theme-folder",compat={arkos="experimental"},
  download_url="https://github.com/a/b/archive/HEAD.zip",download_unavailable=true}
assert(M.start_install(bad,"/roms/themes","arkos","theme-folder")==false)
assert(M.start_install(t,"/roms/themes","arkos","..")==false)
assert(M.start_install(t,"/roms/themes","arkos","theme-folder/evil")==false)
-- Sem chamada a start_install com parametros validos: requer thread LOVE.
assert(M.request_activate({folder="..",xml_ok=true,readable=true})==false)
assert(M.request_activate({folder="theme-folder",xml_ok=true,readable=true,is_link=true})==false)
assert(M.request_activate({folder="theme-folder",xml_ok=false,readable=true})==false)
assert(M.request_activate({folder="theme-folder",xml_ok=true,readable=true,incomplete=true})==false)
print("THEME LIFECYCLE GUARDS: OK")
