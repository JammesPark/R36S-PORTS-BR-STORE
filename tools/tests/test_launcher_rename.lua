-- Confirma a migracao do launcher no gamelist.xml sem duplicar a entrada.
package.path = "game/?.lua;game/?/init.lua;" .. package.path
local previous = '<?xml version="1.0"?>\n<gameList>\n<game>\n <path>./R36SPORTSBR STORE.sh</path>\n <name>Minha loja</name>\n <image>./minha-capa.png</image>\n</game>\n</gameList>\n'
local files = {
 ["/roms/ports/gamelist.xml"] = previous,
 ["/roms/ports/r36sportsbrstore/cover.png"] = "mock",
}
package.loaded["config"] = {PORTS_DIR="/roms/ports",APP_DIR="/roms/ports/r36sportsbrstore"}
package.loaded["lib.util"] = {
 file_size=function(k) local t=files[k];return t and #t or nil end,
 read_file=function(k) return files[k] end,
 write_file=function(k,v) files[k]=v;return true end,
}
local original_rename=os.rename
os.rename=function(a,b) files[b]=files[a];files[a]=nil;return true end
local E=require("core.esgamelist")
local status=E.ensure()
os.rename=original_rename
assert(status=="updated","a entrada antiga deve ser migrada")
local out=files["/roms/ports/gamelist.xml"]
assert(out:find("<path>./R36S PORTS BR STORE.sh</path>",1,true))
assert(not out:find("<path>./R36SPORTSBR STORE.sh</path>",1,true))
assert(out:find("<name>Minha loja</name>",1,true))
assert(out:find("<image>./minha-capa.png</image>",1,true))
local total=0
for _ in out:gmatch("<game>") do total=total+1 end
assert(total==1,"nao duplicar a loja na gamelist")
local Rules=require("core.updater.rules")
assert(Rules.LAUNCHER=="R36S PORTS BR STORE.sh")
assert(Rules.check_path(Rules.LAUNCHER))
assert(Rules.check_path(Rules.LEGACY_LAUNCHER))
assert(not Rules.check_path("../malicioso.sh"))
print("Launcher e migracao da gamelist: OK")
