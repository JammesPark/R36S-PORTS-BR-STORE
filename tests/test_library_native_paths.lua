package.path="src/?.lua;src/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end}
package.loaded["config"]={PORTS_DIR="/roms/ports"}
local fs={}
package.loaded["lib.util"]={exists=function(p)return fs[p]~=nil end,read_file=function(p)return fs[p]end}
local L=require("core.library")
local xml='<systemList><system><name>nes</name><path>/storage/roms/nes</path><extension>.nes</extension><command>retroarch %ROM%</command></system></systemList>'
local candidates={"/storage/.config/emulationstation/es_systems.cfg","/storage/.emulationstation/es_systems.cfg","/userdata/system/configs/emulationstation/es_systems.cfg","/usr/share/emulationstation/es_systems.cfg"}
for _,path in ipairs(candidates) do
 fs={["/etc/emulationstation/es_systems.cfg"]="",[path]=xml}
 assert(L.cfg_path()==path,path)
 assert(L.load_systems() and #L.systems==1 and L.systems[1].path=="/storage/roms/nes")
end
fs={["/etc/emulationstation/es_systems.cfg"]="<systemList>broken", [candidates[1]]=xml}
assert(L.cfg_path()==candidates[1])
fs["/etc/emulationstation/es_systems.cfg"]=xml
assert(L.cfg_path()=="/etc/emulationstation/es_systems.cfg")
fs={}
assert(not L.load_systems())
print("PASS: native ES config paths, invalid fallback, and existing config priority")
