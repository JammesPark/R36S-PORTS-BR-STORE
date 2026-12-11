-- Records live in private mktemp directories on tmpfs. A retry or a second
-- app instance must not unlink a partial file whose previous writer still lives.
local M={}
local function read(path)
  local f=io.open(path,"rb")
  if not f then return nil end
  local s=f:read(65536);f:close();return s
end
function M.register(control,path)
  local f=io.open(control.."/target","wb")
  if not f then return false end
  local ok=f:write(path)
  return f:close() and ok~=nil
end
function M.pid(file,arg)
  local id=(read(file) or ""):match("^%s*(%d+)%s*$")
  if not id or tonumber(id)<=1 then return nil end
  for v in (read("/proc/"..id.."/cmdline") or ""):gmatch("[^%z]+") do
    if v==arg or v=="--dir="..arg..".accel" then return id end
  end
end
function M.busy(work)
  local p=io.popen([[for c in /tmp/r36s-port-download.???????? /tmp/r36s-pm-download.????????; do
    [ -d "$c" ] && [ ! -L "$c" ] && printf '%s\n' "$c"
  done]])
  if not p then return true end
  local active=false
  for c in p:lines() do
    local out=read(c.."/target")
    if out and out:sub(1,#work+1)==work.."/" then
      for _,file in ipairs({"pid","started","supervisor","worker","owner","owner.started","owner.worker"}) do
        if M.pid(c.."/"..file,out) then active=true;break end
      end
    end
  end
  p:close()
  return active
end
return M
