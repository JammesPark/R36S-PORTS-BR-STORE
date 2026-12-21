-- Recovery of transactions created by exp.108. No downloaded or saved scripts
-- are executed; paths are reconstructed from relative names and rechecked.
local R={}
local function q(s)return "'"..tostring(s):gsub("'","'\\''").."'"end
local function sh(s)local rc=os.execute(s);return rc==true or rc==0 end
local function read(p)local f=io.open(p,"rb");if not f then return nil end;local s=f:read("*a");f:close();return s end
local function hash(p)
 local f=io.popen("md5sum "..q(p).." 2>/dev/null");if not f then return nil end
 local s=f:read("*a");f:close();local h=s:match("^(%x+)");return h and #h==32 and h:lower() or nil
end
local function exists(p)return sh("test -e "..q(p)) or sh("test -L "..q(p))end
local function safe(root,p)
 if p:sub(1,#root+1)~=root.."/" then return false end
 local rel=p:sub(#root+2)
 if rel=="" or rel:find("//",1,true) or rel:find("[\0-\31\\]") then return false end
 local cur=root
 for part in rel:gmatch("[^/]+") do
  if part=="." or part==".." then return false end
  cur=cur.."/"..part
  if sh("test -L "..q(cur)) then return false end
  if cur~=p and exists(cur) and not sh("test -d "..q(cur)) then return false end
 end
 return not exists(p) or sh("test -f "..q(p))
end
local function digest(s)return type(s)=="string" and #s==32 and s:match("^%x+$")~=nil end
local function atomic(path,s)
 local tmp=path..".new"
 if exists(tmp) and (sh("test -L "..q(tmp)) or not sh("test -f "..q(tmp))) then return false end
 local f=io.open(tmp,"wb");if not f then return false end
 local ok=f:write(s);f:close()
 return ok and sh("sync") and os.rename(tmp,path) and sh("sync")
end
R.atomic=atomic
R.hash=hash
R.exists=exists
-- Only target paths originally validated by the maintenance operation.
function R.pm_destination(dir,launcher,rel)
 if rel=="@launcher" then return launcher end
 if type(rel)~="string" or rel=="" or rel:find("[\0-\31\\]") or rel:find("//",1,true) then return nil end
 for part in rel:gmatch("[^/]+") do if part=="." or part==".." then return nil end end
 local top=rel:match("^[^/]+")
 if not top or top:match("^%.porthub") or ({libs=true,config=true,conf=true,themes=true,autoinstall=true,saves=true,ports=true,save=true})[top] then return nil end
 return dir.."/"..rel
end
function R.prepare(path,signature,rows)
 return atomic(path,require("lib.json").encode({format=1,signature=signature,rows=rows}))
end
-- Preflight every entry and backup before modifying any file. A damaged or
-- unexpected file, changed mount or legacy unverified journal blocks recovery.
function R.restore(opt)
 local root,jd=opt.root,opt.journal
 local function allowed(p)return not opt.path_guard or opt.path_guard(p)end
 if not opt.guard() or not sh("test -d "..q(jd)) or sh("test -L "..q(jd)) then return false end
 local manifest=jd.."/transaction.json"
 if not safe(root,manifest) or not allowed(manifest) then return false end
 local raw=read(manifest)
 if not raw or #raw>2*1024*1024 then return false end
 local ok,d=pcall(require("lib.json").decode,raw)
 if not ok or type(d)~="table" or d.format~=1 or d.signature~=opt.signature or type(d.rows)~="table" or #d.rows==0 or #d.rows>20000 then return false end
 local plan,seen={},{}
 for i,e in ipairs(d.rows) do
  if type(e)~="table" or type(e.rel)~="string" or not digest(e.new) or (e.old~=false and not digest(e.old)) then return false end
  local p=opt.destination(e.rel)
  if not p or seen[p] or not safe(root,p) or not allowed(p) then return false end
  seen[p]=true
  local bk=opt.backup(i,e.rel)
  if not bk or not safe(root,bk) or not allowed(bk) then return false end
  local cur=exists(p) and hash(p) or false
  if exists(p) and not cur then return false end
  if e.old then
   if cur~=e.old and cur~=e.new and cur~=false then return false end
   if cur~=e.old and hash(bk)~=e.old then return false end
  elseif cur~=false and cur~=e.new then return false end
  plan[#plan+1]={p=p,bk=bk,old=e.old,cur=cur,new=e.new}
 end
 if not opt.guard() then return false end
 for _,e in ipairs(plan) do
  if not opt.guard() or not safe(root,e.p) or not safe(root,e.bk) or not allowed(e.p) or not allowed(e.bk) then return false end
  local cur=exists(e.p) and hash(e.p) or false
  if cur~=e.cur and cur~=e.old then return false end
  if e.old and cur~=e.old then
   local temp=e.p..".phrecover"
   if not safe(root,temp) or not allowed(temp) or (exists(temp) and hash(temp)~=e.old) then return false end
   if not sh("cp -p "..q(e.bk).." "..q(temp)) or hash(temp)~=e.old or not opt.guard() or not os.rename(temp,e.p) then return false end
  elseif not e.old and cur~=false then
   if not os.remove(e.p) then return false end
  end
  if e.old and hash(e.p)~=e.old or not e.old and exists(e.p) then return false end
 end
 return opt.guard() and sh("sync")
end
return R
