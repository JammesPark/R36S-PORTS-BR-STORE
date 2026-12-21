-- Explicit launch request for a verified mounted instance.
local T=require("core.targets")
local U=require("lib.util")
local M={}
local function field(s)
  return type(s)=="string" and #s>0 and #s<=4096 and not s:find("[%c|]")
end
function M.request(p,inventory)
  if not p or not p.scoped_instance or not field(p.id) or not p.id:match("^instance:[0-9a-f]+$") then return nil end
  local t=T.resolve(p.target_ref,inventory or T.inspect(),false)
  if not t or not field(t.mount) or not field(t.ref.data) or not field(t.ref.scripts) then return nil end
  local sh=p.instance_script
  if not field(sh) or sh:find("[/\\]") or sh:find("..",1,true) or not sh:lower():match("%.sh$") or
      sh:lower()=="portmaster.sh" or sh:lower():match("^r36s.*store.*%.sh$") then return nil end
  -- Do not use a stale UI path. Re-resolve from current inventory.
  local abs=t.scripts.."/"..sh
  if not U.exec_ok("test -f "..U.shq(abs).." && test ! -L "..U.shq(abs).." && test -r "..U.shq(abs)) then return nil end
  return table.concat({t.ref.uuid,t.mount,t.ref.data,t.ref.scripts,sh,p.id},"|").."\n",t
end
function M.write(p,dir)
  local req=M.request(p)
  if not req then return false end
  local f=dir.."/.run_port_target"
  local tmp=f..".new"
  if not U.exec_ok("test -d "..U.shq(dir).." && test ! -L "..U.shq(f).." && test ! -L "..U.shq(tmp)) then return false end
  local h=io.open(tmp,"wb")
  if not h then return false end
  local ok=h:write(req)
  if not h:close() or not ok then os.remove(tmp);return false end
  return os.rename(tmp,f) and true or false
end
return M
