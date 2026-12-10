-- Conservative boot cleanup, limited to this application's own temporary tree.
-- Never remove a transaction, a mount, a live workspace or an unknown entry.
local U=require("lib.util")
local Safety=require("core.install_safety")
local M={}
function M.allowed(name)
 return type(name)=="string" and (name=="runtimes_job" or name:match("^job_[%w_.%-]+$")~=nil)
end
function M.live(path,real,processes)
 for _,cmd in ipairs(processes or {}) do
  if cmd:find(path,1,true) or cmd:find(real,1,true) then return true end
 end
 return false
end
function M.eligible(name,path,real,mounts,processes,age)
 return M.allowed(name) and type(age)=="number" and age>=86400
  and type(mounts)=="string" and #mounts>0 and type(processes)=="table"
  and not Safety.mounted_under(real,mounts) and not Safety.mounted_under(path,mounts)
  and not M.live(path,real,processes)
end
local function realpath(path)
 return (U.capture("readlink -f -- "..U.shq(path).." 2>/dev/null") or ""):gsub("%s+$","")
end
local function processes()
 local raw=U.capture("ls -d /proc/[0-9]* 2>/dev/null && printf '\\n__SCAN_OK__\\n'")
 if not raw or not raw:find("__SCAN_OK__",1,true) then return nil end
 local result={}
 for pid in raw:gmatch("/proc/(%d+)") do
  local p="/proc/"..pid
  local cmd=U.read_file(p.."/cmdline")
  if cmd==nil and U.is_dir(p) then return nil end
  if cmd and cmd~="" then result[#result+1]=cmd end
 end
 return result
end
function M.run(app,tmp)
 if type(app)~="string" or tmp~=app.."/tmp" or not U.is_dir(tmp)
  or not U.exec_ok("test ! -L "..U.shq(tmp)) then return 0 end
 local a,t=realpath(app),realpath(tmp)
 if a=="" or t~=a.."/tmp" or not a:match("/r36sportsbrstore$") then return 0 end
 local mounts=U.read_file("/proc/mounts")
 if not mounts or mounts=="" or Safety.mounted_under(t,mounts) then return 0 end
 -- A recovery journal means all neighboring workspaces are retained.
 if U.exists(tmp.."/install_transaction") then return 0 end
 local live=processes()
 if not live then return 0 end
 local raw=U.capture("find "..U.shq(tmp).." -mindepth 1 -maxdepth 1 -type d -mtime +0 -print 2>/dev/null && printf '__SCAN_OK__'")
 if not raw or raw:sub(-11)~="__SCAN_OK__" then return 0 end
 local removed=0
 for path in raw:gmatch("[^\n]+") do
  local name=path:sub(#tmp+2)
  if path:sub(1,#tmp+1)==tmp.."/" and M.allowed(name) then
   local rp=realpath(path)
   local stamp=tonumber((U.capture("stat -c %Y -- "..U.shq(path).." 2>/dev/null") or ""):match("^%d+"))
   if rp==t.."/"..name and M.eligible(name,path,rp,mounts,live,stamp and os.time()-stamp)
    and U.exec_ok("test -d "..U.shq(path).." && test ! -L "..U.shq(path)) then
    -- No symlink or special object in the tree, and no failed scan.
    local safe=U.capture("find "..U.shq(path).." ! -type f ! -type d -print -quit 2>/dev/null && printf '__SCAN_OK__'")
    if safe=="__SCAN_OK__" and U.exec_ok("rm -rf -- "..U.shq(path)) then removed=removed+1 end
   end
  end
 end
 return removed
end
return M
