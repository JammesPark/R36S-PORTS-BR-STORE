-- Match existing official Cloudflare cover URLs only; never guess R2 keys
-- or write into a manual port's directory. A local artwork always wins.
local M={}
local U=require("lib.util")
local Covers=require("core.covers")
local Catalog=require("core.catalog")
local HOST="https://r36s-ports-br-covers.james-spanico.workers.dev/"
local function cf(url) return type(url)=="string" and url:sub(1,#HOST)==HOST end
local function norm(s)
 return type(s)=="string" and U.slug(s:gsub("%.[sS][hH]$",""):gsub("%.[zZ][iI][pP]$","")) or ""
end
function M.match(p,ports)
 if not p then return nil end
 if cf(p.cover) then return p.cover end
 local script=p.instance_script or (p.id or ""):match("^local:(.+)$")
 local key=norm(script or p.name)
 local name=norm(p.name)
 if key=="" then return nil end
 local found
 for _,q in ipairs(ports or Catalog.ports or {}) do
  if cf(q.cover) then
   local match=p.catalog_id and p.catalog_id==q.id or norm(q.name)==name or norm(q.id)==key or norm(q.pm_name)==key
   if not match and script then
    for _,v in ipairs(q.install_check or {}) do if v==script then match=true;break end end
   end
   if match then
    if found and found~=q.cover then return nil end
    found=q.cover
   end
  end
 end
 return found
end
function M.source(p)
 if not p then return nil end
 -- Only regular file that can be read through the existing cover cache.
 if p.cover and p.cover~="" and not p.cover:match("^https?://") and Covers.disk_file(p) then return nil end
 local url=M.match(p)
 if not url then return nil end
 return {id=p.id,slug=p.slug,cover=url}
end
function M.prepare(p)
 local src=M.source(p)
 if src then
  p.external_cover_url=src.cover
  if Covers.disk_file(src) then p.cover=src.cover;p.manual_cover=false
  else p.manual_cover=true;p.cover="" end
 end
end
function M.candidate(p)
 if not p then return nil end
 local src=p.external_cover_url and {id=p.id,slug=p.slug,cover=p.external_cover_url} or M.source(p)
 if not src or Covers.disk_file(src) or (M.busy and M.busy[src.cover]) then return nil end
 return src
end
function M.download(p,cb)
 local src=M.candidate(p)
 if not src then cb(false);return end
 M.busy=M.busy or {};M.busy[src.cover]=true
 Covers.fetch_file(src,function(path)
  M.busy[src.cover]=nil
  local ok=false
  if path then
   local data=U.read_file(path)
   if data then
    local loaded,img=pcall(function() return love.image.newImageData(love.filesystem.newFileData(data,"cover")) end)
    if loaded and img then ok=true;if img.release then img:release() end end
   end
   if not ok then os.remove(path) end
  end
  if ok then p.cover=src.cover;p.manual_cover=false;p.external_cover_url=src.cover end
  cb(ok)
 end)
end
return M
