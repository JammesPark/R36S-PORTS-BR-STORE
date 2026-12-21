-- Routing for a previously verified target. The worker must re-resolve
-- identity and check destination safety; these helpers never perform writes.
local R={}
function R.route(t,it)
  if type(it)~="table" or type(it.name)~="string" or #it.name==0 or #it.name>255 or
      it.name=="." or it.name==".." or it.name:find("[/%c|\\]") then return nil end
  local role=not it.dir and it.name:lower():match("%.sh$") and "scripts" or "data"
  -- An archive containing its own root wrappers is ambiguous: reject rather
  -- than creating nested ports or replacing the firmware's shared directories.
  local n=it.name:lower()
  if n=="ports" or n=="ports_script" or n=="port-scripts" then return nil end
  if it.dir and n:match("%.sh$") then return nil end
  if (n=="image" or n=="images") and not it.dir then return nil end
  return (role=="scripts" and t.scripts or t.data).."/"..it.name,role
end
function R.guard(ref,expected)
  local T=require("core.targets")
  local t,why=T.resolve(ref,T.inspect(),true)
  if not t then return nil,why end
  if expected and (t.data~=expected.data or t.scripts~=expected.scripts or t.device~=expected.device) then
    return nil,"Destino alterado durante a operação"
  end
  return t
end
-- Refuse nested mounts including bind mounts, even if their st_dev matches.
function R.no_mounts(path,rows)
  for _,m in ipairs(rows) do
    if m.path==path or m.path:sub(1,#path+1)==path.."/" then return false end
  end
  return true
end
return R
