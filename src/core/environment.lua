-- Read-only environment discovery. Never creates directories, changes mounts
-- or chooses an installation target on behalf of the user.
local E={}
local KNOWN={
  {"/roms","ports","SD1"}, {"/roms2","ports","SD2"},
  {"/run/archr/sd1-roms","ports","SD1"}, {"/storage/games-external","ports","SD2"},
  {"/mnt/mmc","ROMS/Ports","SD1"}, {"/mnt/mmc","ROMS/PORTS","SD1"},
  {"/mnt/sdcard","ROMS/Ports","SD2"}, {"/mnt/sdcard","ROMS/PORTS","SD2"},
  {"/mnt/mmc","ports","SD1"}, {"/mnt/union","ROMS/PORTS"},
  {"/storage","roms/ports"}, {"/userdata","roms/ports"},
  {"/mnt/SDCARD","Roms/PORTS"}
}
local function clean(p)
  return type(p)=="string" and p:sub(1,1)=="/" and p~="/" and not p:find("[%c]") and not p:find("/%.%./") and not p:match("/%.%.$")
end
local function parent(p) return p:match("^(.*)/[^/]+$") end
local function leaf(p) return p:match("([^/]+)$") end
local function unescape(s)
  return (s:gsub("\\(%d%d%d)",function(x) local n=tonumber(x,8);return n and n<256 and string.char(n) or "\\"..x end))
end
function E.mounts(text)
  local rows={}
  for line in tostring(text or ""):gmatch("[^\n]+") do
    local dev,root,mp,opts=line:match("^%d+ %d+ (%d+:%d+) (%S+) (%S+) (%S+)")
    local fs,source=line:match(" %- (%S+) (%S+)")
    if dev and fs then
      rows[#rows+1]={dev=dev,root=unescape(root),path=unescape(mp),source=unescape(source),fs=fs,ro=(","..opts..","):find(",ro,",1,true)~=nil}
    end
  end
  table.sort(rows,function(a,b) return #a.path>#b.path end)
  return rows
end
local function containing(rows,p)
  for _,m in ipairs(rows) do
    if p==m.path or (m.path=="/" or p:sub(1,#m.path+1)==m.path.."/") then return m end
  end
end
-- For explicit paths on known card mountpoints, also validate the anchor.
-- An enclosing system/storage mount does not establish that a card is mounted.
local function beneath(p,a)
  return p==a or p:sub(1,#a+1)==a.."/"
end
function E.pm_mount_ok(rows,original,resolved,real)
  if not clean(original) or not clean(resolved) then return false end
  for _,k in ipairs(KNOWN) do
    local anchor=k[1]
    if k[3] and (beneath(original,anchor) or beneath(resolved,anchor)) then
      local a=real(anchor)
      if not clean(a) then return false end
      local m=containing(rows,resolved)
      if not m or m.path=="/" or not beneath(resolved,a) then return false end
      -- A symlink to a directory on a genuinely mounted volume is valid,
      -- but a plain directory under an unmounted card anchor is not.
      if not beneath(m.path,a) and a==anchor then return false end
    end
  end
  return containing(rows,resolved)~=nil
end
local function resolve(probe,p)
  if not clean(p) or not probe.dir(p) then return nil end
  local q=probe.real(p)
  return clean(q) and q or nil
end
local function roots(probe,p)
  local q=resolve(probe,p)
  if not q then return nil end
  local name=leaf(q):lower()
  local base=parent(q)
  if name=="ports_script" or name=="port-scripts" then
    local d=resolve(probe,base.."/ports")
    if not d then return nil end
    return d,q
  elseif name=="ports" then
    local a=resolve(probe,base.."/ports_script")
    local b=resolve(probe,base.."/port-scripts")
    if a and b and a~=b then return nil,"ambiguous scripts" end
    return q,a or b or q
  end
  return q,q
end
function E.discover(probe,opt)
  opt=opt or {}
  local rows=E.mounts(probe.mountinfo or "")
  local result={targets={},warnings={},portmaster={},libraries={},mounts=rows}
  local seen={}
  local function add(path,slot,require_mount,anchor)
    if not clean(path) then return end
    local d,s=roots(probe,path)
    if not d then if s then local msg=path..": "..s; if not seen[msg] then seen[msg]=true; result.warnings[#result.warnings+1]=msg end end;return end
    local md,ms=containing(rows,d),containing(rows,s)
    if not md or not ms or md.dev~=ms.dev then return end
    if require_mount then
      -- A bare /roms2 directory on the root filesystem is not a card.
      local a=probe.real(anchor)
      if not a or md.path=="/" or not (md.path==a or md.path:sub(1,#a+1)==a.."/") then return end
    end
    local k=d.."\0"..s
    if seen[k] then
      if slot then seen[k].slot=seen[k].slot or slot end
      return
    end
    local t={data=d,scripts=s,slot=slot,device=md.dev,mount=md.path,source=md.source,root=md.root,scripts_mount=ms.path,
      writable=not md.ro and not ms.ro and probe.write(d) and probe.write(s),split=d~=s}
    result.targets[#result.targets+1]=t;seen[k]=t
  end
  add(opt.current)
  for _,k in ipairs(KNOWN) do add(k[1].."/"..k[2],k[3],true,k[1]) end
  -- Unknown firmware: probe only mounted block-device roots, at bounded
  -- relative locations. A discovered layout is not proof of a physical slot.
  for _,m in ipairs(rows) do
    if m.path~="/" and clean(m.path) and m.source:match("^/dev/") then
      add(m.path.."/ports",nil,true,m.path)
      add(m.path.."/roms/ports",nil,true,m.path)
    end
  end
  -- A card can have multiple aliases/layouts; do not count these as two slots.
  local devs={}
  for _,t in ipairs(result.targets) do
    if t.slot then
      if devs[t.device] and devs[t.device]~=t.slot then
        result.warnings[#result.warnings+1]="slot aliases share a device: "..t.device
      end
      devs[t.device]=devs[t.device] or t.slot
    end
  end
  if opt.targets_only then return result end
  local pm={opt.pm or "", "/opt/system/Tools/PortMaster","/opt/tools/PortMaster",
    "/mnt/mmc/MUOS/PortMaster","/mnt/sdcard/MUOS/PortMaster"}
  -- Card-relative candidates come only from discovered target roots; a
  -- directory left behind under an unmounted card must not supply PortMaster.
  if clean(opt.xdg) then pm[#pm+1]=opt.xdg.."/PortMaster" end
  for _,t in ipairs(result.targets) do
    pm[#pm+1]=t.data.."/PortMaster"
    pm[#pm+1]=t.scripts.."/PortMaster"
  end
  local ps={}
  for _,p in ipairs(pm) do
    local q=resolve(probe,p)
    if q and not ps[q] and E.pm_mount_ok(rows,p,q,probe.real) and probe.file(q.."/control.txt") then
      ps[q]=true
      result.portmaster[#result.portmaster+1]={path=q,
        libs=resolve(probe,q.."/libs"),runtimes=resolve(probe,q.."/runtimes"),
        love=probe.file(q.."/runtimes/love_11.5/love.txt") and q.."/runtimes/love_11.5/love.txt" or nil}
    end
  end
  local libs={"/usr/lib","/usr/lib64","/usr/local/lib","/lib","/lib64",
    "/usr/lib/aarch64-linux-gnu","/lib/aarch64-linux-gnu","/usr/lib/arm-linux-gnueabihf","/lib/arm-linux-gnueabihf"}
  for p in tostring(opt.ld or ""):gmatch("[^:]+") do if clean(p) then libs[#libs+1]=p end end
  -- A supplied launcher hint must not silently switch to another installation.
  result.pm_authoritative=type(opt.pm)=="string" and opt.pm~=""
  result.pm_selected=opt.pm and resolve(probe,opt.pm) or nil
  local primary=E.primary(result)
  if primary and primary.libs then libs[#libs+1]=primary.libs end
  local ls={}
  for _,p in ipairs(libs) do local q=resolve(probe,p);if q and not ls[q] then ls[q]=true;result.libraries[#result.libraries+1]=q end end
  return result
end
function E.inspect(opt)
  opt=opt or {}
  local U=require("lib.util")
  local C=require("config")
  -- Cache probes only for this discovery. Every new safety check gets a
  -- fresh mount table and fresh filesystem evidence.
  local memo={}
  local function cached(key,fn)
    if memo[key]==nil then memo[key]=fn() or false end
    return memo[key]
  end
  local function test(flag,p)
    return cached(flag..p,function()return U.exec_ok("test "..flag.." "..U.shq(p))end)
  end
  local probe={mountinfo=U.read_file("/proc/self/mountinfo"),
    dir=function(p)return test("-d",p) end,file=function(p)return test("-f",p) end,
    write=function(p)return test("-w",p) end,
    real=function(p)return cached("real:"..p,function()
      return U.trim(U.capture("readlink -f -- "..U.shq(p).." 2>/dev/null") or "")
    end) end}
  return E.discover(probe,{current=C.PORTS_DIR,pm=os.getenv("PORTSSTORE_OFFICIAL_PM_DIR"),
    xdg=os.getenv("PORTSSTORE_OFFICIAL_XDG_ORIG"),ld=os.getenv("PORTSSTORE_OFFICIAL_LD_ORIG") or os.getenv("LD_LIBRARY_PATH"),
    targets_only=opt.targets_only})
end
-- A launcher-selected installation is authoritative. Do not score a
-- different copy higher or use a libs-only directory for updates.
function E.primary(env)
  if not env or not env.portmaster then return nil end
  if env.pm_authoritative then
    for _,p in ipairs(env.portmaster) do if p.path==env.pm_selected then return p end end
    return nil
  end
  return env.portmaster[1]
end
-- Compatibility needs candidate library directories, not a full card scan.
-- The caller lists existing files in a single shell invocation.
function E.library_candidates(base,ld,pm)
  local out,seen={},{}
  local function add(p)
    if clean(p) and not seen[p] then seen[p]=true;out[#out+1]=p end
  end
  for _,p in ipairs(base or {}) do add(p) end
  for p in tostring(ld or ""):gmatch("[^:]+") do add(p) end
  if clean(pm) then add(pm.."/libs") end
  return out
end
-- Resolve the launcher's exact installation, even when its path is an alias.
-- Do not switch to a different copy if the selected root cannot be verified.
local function canonical(p)
  if not clean(p) then return nil end
  local U=require("lib.util")
  local q=U.trim(U.capture("cd -P "..U.shq(p).." 2>/dev/null && pwd -P") or "")
  if not clean(q) then q=U.trim(U.capture("readlink -f "..U.shq(p).." 2>/dev/null") or "") end
  return clean(q) and q or nil
end
function E.pm_hint(hint,resolve_dir,has_control)
  if not clean(hint) then return nil end
  local q=resolve_dir(hint)
  if clean(q) and has_control(q.."/control.txt") then return q end
end
function E.pm_paths()
  local hint=os.getenv("PORTSSTORE_OFFICIAL_PM_DIR")
  local U=require("lib.util")
  if hint and hint~="" then
    local p=E.pm_hint(hint,canonical,function(file)
      local f=io.open(file,"rb")
      if not f then return false end
      local byte=f:read(1);f:close()
      return byte~=nil
    end)
    if p and E.pm_mount_ok(E.mounts(U.read_file("/proc/self/mountinfo") or ""),hint,p,canonical) then
      return {p}
    end
    return {}
  end
  local env=E.inspect()
  if #env.portmaster==1 then return {env.portmaster[1].path} end
  return {}
end
-- Require an actual persistent writable mount. tmpfs, overlay, ramfs,
-- unknown mounts and read-only system images are not install destinations.
local persistent={ext2=true,ext3=true,ext4=true,btrfs=true,f2fs=true,vfat=true,exfat=true,msdos=true,ntfs=true,ntfs3=true,xfs=true,fuseblk=true}
function E.persistent_mount(rows,path,block_device)
  local m=containing(rows,path)
  if not m or not persistent[m.fs] or m.ro then return false end
  -- Some firmware mounts report LABEL/UUID or another alias rather than /dev/.
  -- Accept an alias only when the kernel independently identifies the device.
  return m.source:match("^/dev/")~=nil or (block_device and block_device(m.dev)) or false
end
function E.pm_write_path(path)
  local U=require("lib.util")
  local q=canonical(path)
  if q~=path or not U.exec_ok("test -w "..U.shq(q)) then return false end
  local rows=E.mounts(U.read_file("/proc/self/mountinfo") or "")
  local m=containing(rows,q)
  if m and m.fs=="fuseblk" and not U.exec_ok("test -b "..U.shq(m.source)) then return false end
  return E.pm_mount_ok(rows,path,q,canonical) and E.persistent_mount(rows,q,function(dev)
    return dev:match("^%d+:%d+$") and U.exec_ok("test -e "..U.shq("/sys/dev/block/"..dev))
  end)
end
-- Identity of a mounted path within the backing filesystem (bind mounts can
-- have different visible paths but the same underlying directory).
local function backing(rows,p)
  local m=containing(rows,p)
  if not m then return nil end
  local rel=p:sub(#m.path+1)
  if m.path=="/" then rel="/"..rel end
  return m.dev..":"..(m.root:gsub("/$",""))..rel,m
end
-- ArchR automount uses fsname=archr-roms, binds the SD1 ROM partition at
-- /run/archr/sd1-roms, and can bind its PortMaster over SD2's ports folder.
-- Never write through an ambiguous union: resolve its physical SD1 owner.
-- Other FUSE types (network, cloud, unknown) are not automatically trusted.
function E.runtime_target(rows,pm,firmware,probe)
  if not clean(pm) or not probe.dir(pm) or probe.real(pm)~=pm then return nil,"pm_path" end
  local _,m=backing(rows,pm)
  if not m then return nil,"mount_missing" end
  local function writable(p)
    if not probe.dir(p) or probe.real(p)~=p or not probe.write(p) or not E.pm_mount_ok(rows,p,p,probe.real) or not E.persistent_mount(rows,p,probe.block_device) then return false end
    local _,v=backing(rows,p)
    return v.fs~="fuseblk" or probe.block(v.source)
  end
  local root=pm
  if not writable(root) then
    if firmware~="archr" or m.fs~="fuse.mergerfs" or m.source~="archr-roms" or m.path~="/storage/roms" or m.ro or pm~="/storage/roms/ports/PortMaster" then
      return nil,"mount_not_confirmed"
    end
    root="/run/archr/sd1-roms/ports/PortMaster"
    if not writable(root) then return nil,"sd1_not_confirmed" end
    local id,physical=backing(rows,root)
    local sd1=containing(rows,"/run/archr/sd1-roms")
    local sd2=containing(rows,"/storage/games-external")
    if not sd1 or sd1.path~="/run/archr/sd1-roms" or not sd2 or sd2.path~="/storage/games-external" or not E.persistent_mount(rows,sd2.path,probe.block_device) or (sd2.fs=="fuseblk" and not probe.block(sd2.source)) then return nil,"union_branches_not_confirmed" end
    if physical.dev~=sd1.dev then return nil,"sd1_owner_changed" end
    for _,p in ipairs({"/storage/games-external/ports/PortMaster","/storage/games-external/roms/ports/PortMaster"}) do
      if probe.exists(p) then
        if not probe.dir(p) or probe.real(p)~=p or backing(rows,p)~=id then return nil,"ambiguous_pm_owner" end
      end
    end
    for _,name in ipairs({"control.txt","version"}) do
      local a,b=probe.read(pm.."/"..name),probe.read(root.."/"..name)
      if not a or a=="" or a~=b then return nil,"union_pm_mismatch" end
    end
  end
  local id,physical=backing(rows,root)
  local libs=root.."/libs"
  if probe.exists(libs) then
    local _,lm=backing(rows,libs)
    if not probe.dir(libs) or probe.real(libs)~=libs or not probe.write(libs) or lm~=physical then return nil,"libs_indirect_or_readonly" end
  end
  -- Include the mountpoint, device and root: detect removed/replaced cards
  -- before creating libs, extracting, or replacing runtime files.
  local sig=table.concat({pm,m.dev,m.root,m.path,m.fs,m.source,root,id,physical.path,physical.source},"|")
  return root,sig
end
function E.mount_for(path)
  local U=require("lib.util")
  return containing(E.mounts(U.read_file("/proc/self/mountinfo") or ""),path)
end
function E.runtime_storage(pm)
  local U=require("lib.util")
  local function test(flag,p)return U.exec_ok("test "..flag.." "..U.shq(p))end
  local probe={real=canonical,dir=function(p)return test("-d",p)end,
    write=function(p)return test("-w",p)end,block=function(p)return test("-b",p)end,
    exists=function(p)return test("-e",p) or test("-L",p)end,
    block_device=function(dev)return dev:match("^%d+:%d+$") and test("-e","/sys/dev/block/"..dev)end,
    read=U.read_file}
  return E.runtime_target(E.mounts(U.read_file("/proc/self/mountinfo") or ""),pm,os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE"),probe)
end
return E
