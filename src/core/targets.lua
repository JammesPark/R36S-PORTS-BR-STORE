-- Persist only validated identities, never arbitrary paths as write authority.
-- A filesystem UUID identifies a filesystem, not a physical card serial.
-- Reject duplicate UUIDs across discovered devices; cloned media with the same
-- UUID cannot be distinguished if only one clone is present.
local T={}
local function valid_id(s)
  return type(s)=="string" and #s<=128 and #s>=4 and s:match("^[%w%-]+$")~=nil
end
local function uuid(s) return valid_id(s) and s:lower() or nil end
local function path(s)
  return type(s)=="string" and #s<=4096 and s:sub(1,1)=="/" and s~="/" and
    not s:find("[%c]") and not s:find("//",1,true) and not s:find("/../",1,true) and
    not s:find("/./",1,true) and not s:match("/%.%.?$") and not s:match("/$")
end
local function relative(p,root)
  if p==root then return "." end
  if root=="/" then return p:sub(2) end
  if p:sub(1,#root+1)==root.."/" then return p:sub(#root+2) end
end
local function part(v)
  return type(v)=="string" and #v>0 and #v<=4096 and not v:find("[%c]") and
    (v=="." or path("/"..v))
end
local function key(id,d,s) return id.."\0"..d.."\0"..s end
function T.inventory(env,probe)
  local candidates,by_uuid,by_dev={}, {}, {}
  for _,t in ipairs(env.targets or {}) do
    if path(t.data) and path(t.scripts) and path(t.mount) and type(t.device)=="string" and
        type(t.source)=="string" and t.source:match("^/dev/") then
      local id=by_dev[t.device]
      if id==nil then id=uuid(probe.uuid(t.source,t.device)) or false;by_dev[t.device]=id end
      if id then by_uuid[id]=by_uuid[id] or {}; by_uuid[id][t.device]=true end
      local d,s=relative(t.data,t.mount),relative(t.scripts,t.mount)
      -- Bind mounts can have a different filesystem-relative root. Reject
      -- unless both roots belong to the original full filesystem mount.
      if id and part(d) and part(s) and t.root=="/" and t.scripts_mount==t.mount then
        candidates[#candidates+1]={id=id,data=d,scripts=s,target=t}
      end
    end
  end
  local out,seen={},{}
  for _,x in ipairs(candidates) do
    local n=0
    for _ in pairs(by_uuid[x.id]) do n=n+1 end
    local k=key(x.id,x.data,x.scripts)
    if n==1 and not seen[k] then
      seen[k]=true
      local t=x.target
      local free,total
      if probe.space then free,total=probe.space(t.data) end
      out[#out+1]={ref={schema=1,uuid=x.id,data=x.data,scripts=x.scripts},
        data=t.data,scripts=t.scripts,slot=t.slot,writable=t.writable,
        free=free,total=total,device=t.device,mount=t.mount,split=t.split}
    end
  end
  return out
end
function T.valid(ref)
  return type(ref)=="table" and ref.schema==1 and uuid(ref.uuid)==ref.uuid and
    ref.uuid~=nil and part(ref.data) and part(ref.scripts)
end
function T.resolve(ref,inventory,write)
  if not T.valid(ref) then return nil,"Destino inválido" end
  local match
  for _,t in ipairs(inventory or {}) do
    if T.valid(t.ref) and key(t.ref.uuid,t.ref.data,t.ref.scripts)==key(ref.uuid,ref.data,ref.scripts) then
      if match then return nil,"Destino ambíguo" end
      match=t
    end
  end
  if not match then return nil,"Restaure o cartão e destino originais" end
  if write and not match.writable then return nil,"Cartão sem permissão de gravação" end
  return match
end
function T.inspect(environment)
  local U=require("lib.util")
  local E=require("core.environment")
  local function device_uuid(source,dev)
    local q=U.shq(source)
    if not U.exec_ok("test -b "..q) then return nil end
    -- Check that the block device still has the same major:minor as mountinfo.
    local a,b=dev:match("^(%d+):(%d+)$")
    if not a then return nil end
    local hex=U.trim(U.capture("stat -L -c '%t:%T' -- "..q.." 2>/dev/null") or "")
    local x,y=hex:match("^(%x+):(%x+)$")
    if not x or tonumber(x,16)~=tonumber(a) or tonumber(y,16)~=tonumber(b) then return nil end
    local id=U.trim(U.capture("blkid -c /dev/null -s UUID -o value "..q.." 2>/dev/null") or "")
    if valid_id(id) then return id end
    -- Some firmware lacks blkid or its permissions; use the kernel/udev link
    -- only if it resolves to the exact source device.
    local real=U.trim(U.capture("readlink -f -- "..q.." 2>/dev/null") or "")
    if real=="" then return nil end
    local links=U.capture("for p in /dev/disk/by-uuid/*; do [ -L \"$p\" ] || continue; [ \"$(readlink -f -- \"$p\")\" = "..U.shq(real).." ] && basename \"$p\"; done") or ""
    return U.trim(links)
  end
  return T.inventory(environment or E.inspect({targets_only=true}),{uuid=device_uuid,space=U.free_space})
end
return T
