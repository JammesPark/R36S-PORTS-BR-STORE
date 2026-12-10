package.path="src/?.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end}
package.loaded["config"]={PORTS_DIR="/roms/ports",TMP_DIR="/tmp"}
local prefs={}
package.loaded["core.prefs"]={get=function(k)return prefs[k]end,set=function(k,v)prefs[k]=v end}
local dirs={["/roms"]=true,["/roms/ports"]=true,["/roms2"]=true,["/roms2/ports"]=true,["/storage/roms"]=true,["/storage/roms/ports"]=true}
local dev={["/roms"]="card1",["/roms/ports"]="card1",["/roms2"]="card2",["/roms2/ports"]="card2",["/storage/roms"]="card3",["/storage/roms/ports"]="card3"}
local real={}
local probes=0
local symlink={}
package.loaded["lib.util"]={is_dir=function(p)return dirs[p]end,shq=function(s)return s end,trim=function(s)return s:gsub("%s+$","")end,
 capture=function(cmd)
  local p=cmd:match("^df %-Pk (%S+) ")
  if p then probes=probes+1;return dev[p] and (dev[p].." 1000 10 990 1% /mnt/card") or "" end
  p=cmd:match("^readlink %-f (%S+) ");return p and (real[p] or p) or ""
 end,exec_ok=function(cmd)local p=cmd:match("^test ! %-L (%S+)$");return not (p and symlink[p])end}
local S=require("core.portstorage")
local P=require("core.ports_paths")
assert(S.path("sd1")=="/roms/ports" and S.get("sd1").available)
assert(S.get("sd2").available)
local now=1
love={timer={getTime=function()return now end}}
assert(S.get_cached("sd2").available)
dev["/roms2"]="card1";dev["/roms2/ports"]="card1"
for i=1,15000 do assert(S.get_cached("sd2").available) end
assert(not S.validate("/roms2/ports"),"mutation must use fresh device validation")
now=7;assert(not S.get_cached("sd2").available)
dev["/roms2"]="card2";dev["/roms2/ports"]="card2";S.invalidate()
assert(S.get_cached("sd2").available)
assert(S.select("/storage/roms/ports") and S.path("sd1")=="/storage/roms/ports")
assert(S.get("sd1").readable and S.get("sd2").available)
assert(not S.validate("/roms/ports") and not S.select("/etc/ports"))
assert(P.token("/storage/roms/ports")=="storage" and not P.token("/storage/roms/../ports"))
dev["/roms2"]="card3";dev["/roms2/ports"]="card3";assert(not S.get("sd2").available)
symlink["/storage/roms/ports"]=true;assert(not S.get("sd1").available)
symlink["/storage/roms/ports"]=nil;real["/storage/roms/ports"]="/etc/ports";assert(not S.get("sd1").available)
assert(S.select("auto") and S.path("sd1")=="/roms/ports")
real["/storage/roms/ports"]=nil
real["/roms/ports"]="/etc/ports"
assert(S.select("auto") and S.path("sd1")=="/storage/roms/ports","automatic selection must skip unsafe primary")
dirs["/roms2"]=nil;dirs["/roms2/ports"]=nil
S.invalidate();assert(not S.get("sd2").available,"missing SD2 must remain unavailable")
local before=probes
assert(S.get("sd1").available)
assert(probes-before==2,"SD1 should read each filesystem once")
local ok,validated=S.validate(S.path("sd1"))
assert(ok)
local count=probes
assert(S.tmp_dir(validated.path,validated)==validated.root.."/.r36sportsbrstore_tmp")
assert(probes==count,"reuse validation instead of repeating df")
print("Ports roots, persistence, SD2 isolation and unsafe paths OK")

-- Arch R: accept card-root aliases, but never a symlink in the ports folder.
real["/roms/ports"]=nil
dirs["/roms2"]=true;dirs["/roms2/ports"]=true
dev["/roms2"]="card2";dev["/roms2/ports"]="card2"
real["/roms2"]="/storage/games-external/roms"
real["/roms2/ports"]="/storage/games-external/roms/ports"
assert(S.select("auto"))
assert(S.get("sd2").available,"Arch R native card2 target")
assert(P.token("/storage/games-external/roms/ports")=="archr_external" and not P.token("/arbitrary/ports"))
symlink["/roms2/ports"]=true
assert(not S.get("sd2").available,"nested symlink rejected")
symlink["/roms2/ports"]=nil
real["/roms2"]="/storage/games-internal/roms"
real["/roms2/ports"]="/storage/games-internal/roms/ports"
assert(not S.get("sd2").available,"internal root cannot be presented as SD2")
print("Arch R canonical aliases and unsafe destination rejection: OK")

-- Native fallback when /roms2 is not exported by the firmware.
dirs["/roms2"]=nil;dirs["/roms2/ports"]=nil
local native="/storage/games-external/roms"
dirs[native]=true;dirs[native.."/ports"]=true
dev[native]="card2";dev[native.."/ports"]="card2"
S.invalidate()
assert(S.path("sd2")==native.."/ports" and S.get("sd2").available)
assert(S.validate(native.."/ports"))
assert(not S.validate("/roms2/ports"),"removed alias must not silently redirect")
symlink[native.."/ports"]=true
assert(not S.validate(native.."/ports"))
print("Arch R native fallback, stable selection and unsafe alias rejection: OK")

-- Browsing without SD2 must not execute probes for every catalog entry.
symlink[native.."/ports"]=nil;dirs[native]=nil;dirs[native.."/ports"]=nil
S.invalidate();S.path("sd2");local no_card_probes=probes
for i=1,10000 do S.path("sd2");S.card_for("/roms2/ports") end
assert(probes==no_card_probes,"missing SD2 lookup must be cached")
dirs[native]=true;dirs[native.."/ports"]=true
assert(S.get("sd2").path==native.."/ports","explicit refresh must detect inserted native card")
print("PASS: 10000 absent SD2 lookups without repeated filesystem probes")

-- Official ArchR alias and external-card root (no roms directory).
dirs[native]=nil;dirs[native.."/ports"]=nil
local alias="/run/archr/roms2"
local external="/storage/games-external"
dirs[alias]=true;dirs[alias.."/ports"]=true;dirs[external]=true;dirs[external.."/ports"]=true
dev[alias]="card2";dev[alias.."/ports"]="card2";dev[external]="card2";dev[external.."/ports"]="card2"
real[alias]=external;real[alias.."/ports"]=external.."/ports"
S.invalidate();assert(S.get("sd2").path==alias.."/ports" and S.get("sd2").available)
assert(S.validate(alias.."/ports"))
dirs[alias.."/ports"]=nil;dirs[external.."/ports"]=nil
S.invalidate();local fresh=S.get("sd2");assert(fresh.available and not fresh.readable,"mounted ArchR card can receive its first port")
assert(fresh.real==external.."/ports")
dev[alias]="card1";dev[external]="card1"
S.invalidate();assert(not S.get("sd2").available,"same device remains rejected")
print("PASS: documented ArchR alias, card-root layout, empty ports directory and device isolation")
