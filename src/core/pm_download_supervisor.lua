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
local function status(p)
  local s=read(p);return s and tonumber(s:match("^%s*(%d+)%s*$"))
end
function M.run(o)
  local c=capture("umask 077; mktemp -d /tmp/r36s-pm-download.XXXXXXXX"):match("^(/tmp/r36s%-pm%-download%.[%w]+)%s*$")
  if not c then return 23 end
  local pid,rc,owner,final=c.."/pid",c.."/rc",c.."/owner",c.."/final"
  local script=[[
printf '%s\n' "$$" > "$6" || exit 23
sh "$1" get "$2" "$3" "$4" "$5" &
worker=$!
printf '%s\n' "$worker" > "$6.worker" || { kill "$worker"; wait "$worker"; exit 23; }
trap 'kill -TERM "$worker" 2>/dev/null; wait "$worker"; exit 143' TERM INT
wait "$worker"
r=$?
printf '%s\n' "$r" > "$7.tmp" && mv "$7.tmp" "$7"
exit "$r"
]]
  local function live(file)
    local n=(read(file) or ""):match("^%s*(%d+)%s*$")
    if not n or tonumber(n)<=1 then return nil end
    local a=read("/proc/"..n.."/cmdline") or ""
    for v in a:gmatch("[^%z]+") do if v==o.out then return n end end
  end
  local function running() return live(owner) or live(owner..".worker") or live(pid) end
  local function stop()
    local a,b,w=live(owner),live(pid),live(owner..".worker")
    if w then sh("kill -TERM "..w.." 2>/dev/null") end
    if a then sh("kill -TERM "..a.." 2>/dev/null") end
    if b then sh("kill -TERM "..b.." 2>/dev/null") end
    for _=1,60 do if not running() then return true end;o.sleep(0.1) end
    return not running()
  end
  local function finish(r)
    if running() then return "active" end
    sh("rm -rf -- "..q(c));return r
  end
  if not sh("sh -c "..q(script).." r36s-pm-download "..q(o.fetch).." "..q(o.url).." "..q(o.out).." "..q(pid).." "..q(rc).." "..q(owner).." "..q(final).." >"..q(o.logfile).." 2>&1 &") then return finish(23) end
  local start=o.now();local changed=start;local last=-1;local full
  while true do
    o.sleep(0.3)
    if o.cancel() then if stop() then return finish("cancel") end;return "active" end
    local r=status(final) or status(rc)
    local n=size(o.out);local now=o.now()
    if n~=last then o.progress(n);last=n;changed=now end
    if r~=nil then
      if not running() then return finish(r) end
    end
    local complete=type(o.expected)=="number" and o.expected>0 and n==o.expected
    if complete then full=full or now else full=nil end
    if (full and now-full>=15) or now-changed>=300 or (now-start>=5 and not running()) then
      r=status(final) or status(rc)
      if r~=nil and r~=0 then if stop() then return finish(r) end;return "active" end
      -- Missing status is only recoverable with a stopped writer and exact size.
      -- Caller independently checks archive and official checksums before installing.
      if running() then
        if not stop() then return "active" end
        -- A deliberately stopped writer is not a confirmed completed transfer.
        return finish(1)
      else
        local late=status(final) or status(rc)
        if late~=nil and late~=0 then return finish(late) end
      end
      if o.cancel() then return finish("cancel") end
      if complete and size(o.out)==o.expected and sh("test -f "..q(o.out).." && test ! -L "..q(o.out)) then
        o.log("download: missing completion; exact length; proceeding to integrity verification")
        return finish(0)
      end
      o.log("download: missing completion or timeout",n,tostring(o.expected))
      return finish(1)
    end
  end
end
return M
