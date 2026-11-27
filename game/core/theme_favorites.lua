-- Favoritos e busca de temas do EmulationStation; arquivo de preferencia local.
-- Somente IDs e flags sao persistidos. Nunca guardar URLs ou caminhos.
local json=require("lib.json")
local M={}
local FILE="es_theme_favorites.json"
function M.key(th)
  if type(th)~="table" then return nil end
  local url=type(th.project_url)=="string" and th.project_url:lower():gsub("/+$","") or ""
  if url:match("^https://github%.com/[%w_.%-]+/[%w_.%-]+$") then return url end
  return type(th.id)=="string" and th.id or nil
end
function M.load()
  local ok,raw=pcall(love.filesystem.read,FILE)
  local parsed
  if ok and raw then local safe,decoded=pcall(json.decode,raw);if safe then parsed=decoded end end
  local result={}
  if type(parsed)=="table" then
    for key,value in pairs(parsed) do
      if type(key)=="string" and #key<=250 and value==true then result[key]=true end
    end
  end
  return result
end
function M.is_favorite(favorites,th)
  local key=M.key(th)
  return key~=nil and favorites[key]==true
end
function M.toggle(favorites,th)
  local key=M.key(th)
  if not key then return false end
  if favorites[key] then favorites[key]=nil
  else favorites[key]=true end
  pcall(love.filesystem.write,FILE,json.encode(favorites))
  return favorites[key]==true
end
local function fold(s)
  s=tostring(s or ""):lower()
  local pairs_from_to={
    {"á","a"},{"à","a"},{"â","a"},{"ã","a"},{"ä","a"},
    {"é","e"},{"ê","e"},{"è","e"},{"ë","e"},
    {"í","i"},{"ì","i"},{"î","i"},{"ï","i"},
    {"ó","o"},{"ô","o"},{"õ","o"},{"ò","o"},{"ö","o"},
    {"ú","u"},{"û","u"},{"ù","u"},{"ü","u"},{"ç","c"}
  }
  for _,p in ipairs(pairs_from_to) do s=s:gsub(p[1],p[2]) end
  return s
end
function M.search(items,query)
  local q=fold(query)
  if q=="" then return items end
  local out={}
  for _,th in ipairs(items or {}) do
    if fold(th.name):find(q,1,true) or fold(th.author):find(q,1,true) then
      out[#out+1]=th
    end
  end
  return out
end
return M
