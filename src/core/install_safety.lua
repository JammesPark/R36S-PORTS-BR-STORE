-- Conservative shared-file and save protection. Pure helpers, usable in worker.
local M={}
local save_dirs={conf=true,save=true,saves=true,savedata=true,userdata=true,savestates=true}
local save_ext={sav=true,srm=true,save=true,state=true}
function M.is_save(path)
  if type(path)~="string" then return false end
  local p=path:lower()
  for component in p:gmatch("[^/]+") do
    if save_dirs[component] then return true end
  end
  return save_ext[p:match("%.([^./]+)$") or ""]==true or p:match("%.state%d+$")~=nil
end
function M.root(path)
  return type(path)=="string" and path:match("^([^/]+)") or nil
end
function M.shared_roots(manifest, id, dir)
  local roots={}
  for other in pairs(manifest.data or {}) do
    if other~=id then
      local rec=manifest.record_at(other,dir)
      if rec then
        for _,items in ipairs({rec.entries or {},rec.files or {}}) do
          for _,path in ipairs(items) do
            local root=M.root(path)
            if root then roots[root:lower()]=true end
          end
        end
      end
    end
  end
  return roots
end
function M.mounted_under(path,mounts)
  for line in (mounts or ""):gmatch("[^\n]+") do
    local mp=line:match("^%S+%s+(%S+)")
    if mp then
      mp=mp:gsub("\\(%d%d%d)",function(o) return string.char(tonumber(o,8) or 63) end)
      if mp==path or mp:sub(1,#path+1)==path.."/" then return true end
    end
  end
  return false
end
return M
