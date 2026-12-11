-- Resolve a pair of directories against the live Linux mount table. Workers
-- use the same checks immediately before touching either destination.
local M = {}
local protected = {bin=true,boot=true,dev=true,etc=true,proc=true,sys=true,lib=true,
  lib64=true,sbin=true,usr=true,var=true,tmp=true,root=true,home=true,opt=true}
local reserved = {portmaster=true,runtimes=true,libs=true,bios=true,tools=true,
  themes=true,r36sportsbrstore=true,r36sportsbrstore_experimental=true}
local fs = {ext2=true,ext3=true,ext4=true,f2fs=true,btrfs=true,xfs=true,vfat=true,
  exfat=true,ntfs=true,ntfs3=true,["fuseblk"]=true,msdos=true}
local function within(p, base)
  return p == base or p:sub(1,#base+1) == base.."/"
end
function M.clean(p)
  if type(p) ~= "string" or p:sub(1,1) ~= "/" or p:sub(-1) == "/" or
      p:find("[%c|]") or p:find("//",1,true) then return false end
  if protected[p:match("^/([^/]+)")] then return false end
  for part in p:gmatch("[^/]+") do
    if part:sub(1,1) == "." or reserved[part:lower()] then return false end
  end
  return true
end
local function unescape(p) return (p:gsub("\\(%d%d%d)",function(s) return string.char(tonumber(s,8)) end)) end
function M.mounts(raw)
  if not raw then
    local f=io.open("/proc/self/mountinfo","r")
    if not f then return {} end
    raw=f:read("*a"); f:close()
  end
  local list, root_device = {},nil
  for line in raw:gmatch("[^\n]+") do
    local dev,root,mount,opt,rest=line:match("^%d+ %d+ (%d+:%d+) (%S+) (%S+) (%S+) (.*)$")
    local typ,src
    if rest then typ,src=rest:match("%- (%S+) (%S+)") end
    if mount and src then
      mount=unescape(mount)
      if mount=="/" then root_device=dev end
      list[#list+1]={path=mount,id=dev,source=unescape(src),allowed=M.clean(mount)
        and fs[typ] and src:match("^/dev/") and (","..opt..","):find(",rw,",1,true)~=nil}
    end
  end
  for _,m in ipairs(list) do if m.id==root_device then m.allowed=false end end
  table.sort(list,function(a,b) return #a.path>#b.path or (#a.path==#b.path and a.path<b.path) end)
  return list
end
local function mount_for(p,list)
  for _,m in ipairs(list) do if within(p,m.path) then return m end end
end
local function usable(p)
  local U=require("lib.util")
  return U.is_dir(p) and U.exec_ok("test -w "..U.shq(p).." -a -x "..U.shq(p)) and
    U.trim(U.capture("readlink -f "..U.shq(p).." 2>/dev/null") or "")==p
end
function M.inspect(games,scripts,list,check)
  if not M.clean(games) or not M.clean(scripts) then return nil end
  if games~=scripts and (within(games,scripts) or within(scripts,games)) then return nil end
  list=list or M.mounts()
  local m=mount_for(games,list)
  if not m or not m.allowed or mount_for(scripts,list)~=m or games==m.path or scripts==m.path then return nil end
  check=check or usable
  if not check(games) or (games~=scripts and not check(scripts)) then return nil end
  return {path=games,real=games,scripts=scripts,root=games:match("^(.*)/[^/]+$"),
    mount=m.path,mount_id=m.id,device=m.source,readable=true,available=true}
end
function M.matches(d)
  if type(d)~="table" then return false end
  local live=M.inspect(d.real,d.scripts)
  return live and live.device==d.device and live.mount_id==d.mount_id and live.mount==d.mount
end
function M.target(games,scripts,name,is_dir)
  local base=(not is_dir and name:lower():match("%.sh$")) and scripts or games
  return (base or games).."/"..name
end
function M.auto(card,exclude,preferred)
  local U=require("lib.util")
  local list=M.mounts()
  local Paths=require("core.ports_paths")
  local function pair(p)
    if not M.clean(p) or (Paths.card(p) and Paths.card(p)~=card) or not U.is_dir(p) then return end
    local m=mount_for(p,list)
    if not m or not m.allowed or m.source==exclude then return end
    local sibling=p:match("^(.*)/[^/]+$").."/ports_scripts"
    return M.inspect(p,U.is_dir(sibling) and sibling or p,list)
  end
  local known=pair(preferred)
  if known then return known end
  for _,m in ipairs(list) do
    if m.allowed and m.source~=exclude then
      local d=pair(m.path.."/ports") or pair(m.path.."/roms/ports")
      if d then return d end
    end
  end
end
return M
