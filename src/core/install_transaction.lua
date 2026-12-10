-- Same-card transaction for top-level port entries. Old files are never
-- deleted before the new tree is prepared and the recovery journal is synced.
local T={}
function T.valid_name(n)
  return type(n)=="string" and n~="" and n~="." and n~=".." and not n:find("[/\\%c]")
end
function T.apply(items,ops)
  -- Reject ambiguous names before the first rename, including case-insensitive SD cards.
  local seen={}
  for _,it in ipairs(items) do
    if not T.valid_name(it.name) or seen[it.name:lower()] then return false,it.name,true end
    seen[it.name:lower()]=true
  end
  local done={}
  local function rollback(reason)
    if not ops.safe() then return false,reason,false end
    for i=#done,1,-1 do
      local r=done[i]
      if not ops.safe() then return false,reason,false end
      if r.new and not ops.rename(r.dst,r.newpath) then return false,reason,false end
      if r.old and not ops.rename(r.oldpath,r.dst) then return false,reason,false end
    end
    if not ops.sync() then return false,reason,false end
    return false,reason,true
  end
  for _,it in ipairs(items) do
    if not T.valid_name(it.name) or not ops.safe() or not ops.check(it) then return rollback(it.name) end
    local dst,newpath,oldpath=ops.paths(it)
    local r={dst=dst,newpath=newpath,oldpath=oldpath}
    done[#done+1]=r
    if it.exists then
      if not ops.rename(dst,oldpath) then return rollback(it.name) end
      r.old=true
    end
    if not ops.rename(newpath,dst) then return rollback(it.name) end
    r.new=true
    if not ops.sync() then return rollback(it.name) end
    if ops.progress then ops.progress(it) end
  end
  -- Journal commit must succeed before deleting original data.
  if not ops.commit() then return rollback("journal") end
  return true,nil,true
end
return T
