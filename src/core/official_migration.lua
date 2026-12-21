-- Migration of historical installation ownership, only after user confirmation.
-- Never writes game files, never assumes a slot is a filesystem identity.
local U=require("lib.util")
local J=require("lib.json")
local I=require("core.port_inventory")
local T=require("core.targets")
local M={}
local function clean(n)
 return type(n)=="string" and #n>0 and #n<=255 and not n:find("[/%c|\\]") and not n:find("..",1,true) and n~="."
end
local function key(id,row)
 return J.encode({id,row.ports_dir,row.scripts_dir or row.ports_dir})
end
function M.plan(old,inv,reg,check)
 local rows,pending,seen={},0,{}
 local function one(id,row)
  if type(row)~="table" or type(id)~="string" or id:match("^file:") or #id==0 or #id>512 or id:find("%c") or type(row.ports_dir)~="string" then pending=pending+1;return end
  local source=key(id,row)
  if reg.migrated(source) then return end
  if seen[source] then pending=pending+1;seen[source].duplicate=true;return end
  local v
  for _,x in ipairs(inv.volumes) do
   if x.target.data==row.ports_dir and x.target.scripts==(row.scripts_dir or row.ports_dir) then
    if v then pending=pending+1;return end
    v=x
   end
  end
  if not v or not T.valid(v.target.ref) or not v.target.writable or type(row.entries)~="table" or #row.entries~=2 then pending=pending+1;return end
  local sh,dir
  for _,n in ipairs(row.entries) do
   if not clean(n) then pending=pending+1;return end
   if n:lower():match("%.sh$") then sh=n else dir=n end
  end
  local lp=sh and v.scan.by_script[sh]
  if not dir or not lp or lp.dir~=dir or (lp.dir_source~="port.json" and lp.dir_source~="GAMEDIR") or v.scan.entries[dir]~="dir" then pending=pending+1;return end
  -- Existing ownership may not be overridden, even by the same ID.
  if reg.get(id,v.target.ref) then return end
  local k=I.key(v.target.ref)
  for _,r in ipairs(reg.list()) do
   if I.key(r.target)==k then
    for _,e in ipairs(r.entries) do
     if (e.root=="scripts" and e.name:lower()==sh:lower()) or (e.root=="data" and e.name:lower()==dir:lower()) then pending=pending+1;return end
    end
   end
  end
  if not check(v,sh,dir) then pending=pending+1;return end
  local r={source=source,id=id,name=type(row.name)=="string" and row.name or id,version=type(row.version)=="string" and row.version or "",
    target=v.target.ref,entries={{root="scripts",name=sh},{root="data",name=dir}}}
  seen[source]=r;rows[#rows+1]=r
 end
 for id,r in pairs(old or {}) do
  one(id,r)
  if type(r)=="table" and type(r.copies)=="table" then for _,c in pairs(r.copies) do one(id,c) end end
 end
 local counts={}
 for _,r in ipairs(rows) do
  for _,e in ipairs(r.entries) do local k=I.key(r.target).."\0"..e.root.."\0"..e.name:lower();counts[k]=(counts[k] or 0)+1 end
 end
 local ok={}
 for _,r in ipairs(rows) do
  local unique=not r.duplicate
  for _,e in ipairs(r.entries) do if counts[I.key(r.target).."\0"..e.root.."\0"..e.name:lower()]~=1 then unique=false end end
  if unique then ok[#ok+1]=r else pending=pending+1 end
 end
 table.sort(ok,function(a,b)return a.source<b.source end)
 return {rows=ok,pending=pending}
end
function M.review(inv,reg)
 local file=love.filesystem.getSaveDirectory().."/installed.json"
 if not U.exec_ok("test -f "..U.shq(file).." && test ! -L "..U.shq(file)) then return nil end
 local f=io.open(file,"rb");if not f then return nil end
 local raw=f:read(8*1024*1024+1);f:close()
 if not raw or #raw>8*1024*1024 then return nil end
 local ok,old=pcall(J.decode,raw)
 if not ok or type(old)~="table" then return nil end
 local mounts=U.read_file("/proc/self/mountinfo")
 if not mounts then return nil end
 local d=require("core.delete_target")
 return M.plan(old,inv,reg,function(v,sh,dir)
  -- Reuse the conservative path, shared-directory and mount safety validator
  -- without ever calling execute. The user must separately confirm ownership.
  local p=d.plan({scoped_instance=true,instance_script=sh,target_ref=v.target.ref},
    {v.target},reg,function()return {refresh=function()end,by_script=v.scan.by_script,entries=v.scan.entries,ports=v.scan.ports}end,mounts)
  return p~=nil and #p.items==2 and p.items[2].name==dir
 end)
end
local function equal(a,b)
 if not a or not b or #a.rows~=#b.rows then return false end
 for i,r in ipairs(a.rows) do
  local q=b.rows[i]
  if r.source~=q.source or I.key(r.target)~=I.key(q.target) or r.entries[1].name~=q.entries[1].name or r.entries[2].name~=q.entries[2].name then return false end
 end
 return true
end
function M.confirm(expected)
 if require("core.installer").busy() or require("core.downloads").active() then return false end
 local reg=require("core.installed_targets").open()
 if not reg then return false end
 local fresh=M.review(I.inspect(),reg)
 if not equal(expected,fresh) or #fresh.rows==0 then return false end
 return reg.import_legacy(fresh.rows)
end
return M
