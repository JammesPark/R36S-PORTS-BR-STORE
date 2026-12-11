-- Shared bounded download supervisor for PortMaster packages.
local M={}
local function q(s) return "'"..tostring(s):gsub("'","'\\''").."'" end
local function read(p)
  local f=io.open(p,"rb"); if not f then return nil end
  local s=f:read("*a");f:close();return s
end
local function size(p)
  local f=io.open(p,"rb");if not f then return 0 end
  local n=f:seek("end");f:close();return n or 0
end
local function sh(s) local r=os.execute(s);return r==0 or r==true end
local function capture(s)
  local f=io.popen(s);if not f then return "" end
  local v=f:read("*a") or "";f:close();return v
end
local Workspace=require("core.download_workspace")
local Recovery=require("core.port_download_recovery")
local function status(final,rc)
  local a,b=Recovery.status(read(final)),Recovery.status(read(rc))
  if a and a~=0 then return a end
  if b and b~=0 then return b end
  return a or b
end
function M.run(o)
  local c=capture("umask 077; mktemp -d /tmp/r36s-pm-download.XXXXXXXX"):match("^(/tmp/r36s%-pm%-download%.[%w]+)%s*$")
  if not c then return 23 end
  if not Workspace.register(c,o.out) then sh("rmdir -- "..q(c));return 23 end
  if o.cancel() then os.remove(c.."/target");sh("rmdir -- "..q(c));return "cancel" end
  local pid,rc,owner,final=c.."/pid",c.."/rc",c.."/owner",c.."/final"
  local script=[[
printf '%s\n' "$$" > "$6" || exit 23
[ ! -f "$6.cancel" ] || exit 143
sh "$1" get "$2" "$3" "$4" "$5" "$9" "$8" &
worker=$!
printf '%s\n' "$worker" > "$6.worker" || { kill "$worker"; wait "$worker"; exit 23; }
trap 'kill -TERM "$worker" 2>/dev/null; wait "$worker"; exit 143' TERM INT
wait "$worker"
r=$?
printf '%s\n' "$r" > "$7.tmp" && mv "$7.tmp" "$7"
exit "$r"
]]
  local function live(file)
    return Workspace.pid(file,o.out)
  end
  local function running() return live(owner) or live(owner..".started") or live(owner..".worker") or live(pid) end
  local function stop()
    local cancel=io.open(owner..".cancel","w");if cancel then cancel:close() end
    local a,b,w=live(owner) or live(owner..".started"),live(pid),live(owner..".worker")
    if w then sh("kill -TERM "..w.." 2>/dev/null") end
    if a then sh("kill -TERM "..a.." 2>/dev/null") end
    if b then sh("kill -TERM "..b.." 2>/dev/null") end
    for _=1,60 do if not running() then return true end;o.sleep(0.1) end
    return not running()
  end
  local function finish(r)
    if running() then return "active" end
    local engine=(read(rc..".engine") or ""):match("^([%w%-]+)") or "unknown"
    o.log("download",engine,"exit",tostring(r))
    sh("rm -rf -- "..q(c));return r
  end
  local connections=1
  if o.expected and o.expected>=32*1024*1024 and o.engine~="normal" then
    connections=o.engine=="turbo" and 4 or 2
  end
  if not sh("sh -c "..q(script).." r36s-pm-download "..q(o.fetch).." "..q(o.url).." "..q(o.out).." "..q(pid).." "..q(rc).." "..q(owner).." "..q(final).." "..connections.." "..(tonumber(o.maxt) or 0).." >"..q(o.logfile).." 2>&1 & printf '%s\n' $! > "..q(owner..".started")) then return finish(23) end
  local start=o.now();local changed=start;local last=-1;local full
  while true do
    o.sleep(0.3)
    if o.cancel() then if stop() then return finish("cancel") end;return "active" end
    local r=status(final,rc)
    local n=size(o.out);local now=o.now()
    local actual=n
    if read(rc..".aria2") then actual=tonumber(read(rc..".progress")) or 0 end
    if actual~=last then
      if o.progress then o.progress(actual) end
      last=actual;changed=now
    end
    if r~=nil then
      if not running() then return finish(r) end
    end
    local complete=type(o.expected)=="number" and o.expected>0 and n==o.expected
    if complete then full=full or now else full=nil end
    if (full and now-full>=15) or now-changed>=300 or (o.maxt and now-start>=o.maxt) or (now-start>=5 and not running()) then
      r=status(final,rc)
      if r~=nil and r~=0 then if stop() then return finish(r) end;return "active" end
      -- Caller independently checks archive and official checksums before installing.
      local signalled=running()~=nil
      if signalled and not stop() then return "active" end
      local late=status(final,rc)
      if o.cancel() then return finish("cancel") end
      if late and late~=0 and not (signalled and late==143 and complete) then return finish(late) end
      if (complete or (not o.expected and not signalled and o.verify_archive and n>0))
        and size(o.out)==n and sh("test -f "..q(o.out).." && test ! -L "..q(o.out)) then
        o.log("download: missing completion; writer stopped; verifying archive and published checksums")
        return finish(0)
      end
      o.log("download: missing completion or timeout",n,tostring(o.expected))
      return finish(1)
    end
  end
end
return M
