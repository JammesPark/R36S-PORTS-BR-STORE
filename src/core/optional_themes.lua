-- Optional, data-only packages shipped inside the validated release.
-- No Lua or arbitrary filename from a remote manifest is ever executed/copied.
local L=require("lib.i18n").L
local json=require("lib.json")
local M={}
local ROOT="optional_themes"
local IDS={"frame","aurora","metro360"}
local FILES={}
for _,id in ipairs(IDS) do FILES[id]={"theme.json","preview.png"} end
local function read(path)
  if not love or not love.filesystem or not love.filesystem.read then return nil end
  local ok,s=pcall(love.filesystem.read,path)
  return ok and type(s)=="string" and s or nil
end
local function decode(s)
  local ok,v=pcall(json.decode,s or "")
  return ok and type(v)=="table" and v or nil
end
function M.list()
  local index=decode(read(ROOT.."/index.json"))
  local result={}
  if not index then return result end
  for _,id in ipairs(IDS) do
    local m=decode(read(ROOT.."/"..id.."/theme.json"))
    if m and m.id==id and type(m.style)=="table" and m.style.layout==id and type(index[id])=="table"
      and type(m.name)=="string" and type(m.version)=="string" then
      result[#result+1]={id=id,name=m.name,version=m.version,author=m.author,description=m.description,
        local_package=true}
    end
  end
  return result
end
function M.install(id)
  if not FILES[id] then return false,L("ID inválido") end
  local index=decode(read(ROOT.."/index.json"))
  local expected=index and index[id]
  if type(expected)~="table" then return false,L("Pacote sem theme.json") end
  local data={}
  for _,name in ipairs(FILES[id]) do
    local bytes=read(ROOT.."/"..id.."/"..name)
    if not bytes or #bytes>2097152 or type(expected[name])~="string" then
      return false,L("Pacote corrompido")
    end
    local ok,digest=pcall(function()return love.data.encode("string","hex",love.data.hash("sha256",bytes))end)
    if not ok or digest~=expected[name] then return false,L("Pacote corrompido") end
    data[name]=bytes
  end
  local meta=decode(data["theme.json"])
  if not meta or meta.id~=id or type(meta.style)~="table" or meta.style.layout~=id or type(meta.colors)~="table" then
    return false,L("theme.json inválido")
  end
  local T=require("ui.theme")
  for _,key in ipairs({"bg0","bg1","bg2","bg3","line","text","dim","faint","accent","accent2","yellow","green","red","orange","black","shadow"}) do
    if not T.parse_hex(meta.colors[key]) then return false,L("theme.json inválido") end
  end
  local fs=love.filesystem
  local dst=require("core.themes").USER_DIR.."/"..id
  -- Do not overwrite custom data, even an incomplete manually created directory.
  if fs.getInfo(dst) then return false,L("Pasta contém arquivos desconhecidos; remoção cancelada") end
  if not fs.createDirectory(dst) then return false,L("Não foi possível criar a pasta do tema") end
  local function fail()
    for _,name in ipairs(FILES[id]) do pcall(fs.remove,dst.."/"..name) end
    pcall(fs.remove,dst)
    return false,L("Pacote corrompido")
  end
  for _,name in ipairs(FILES[id]) do
    if name~="theme.json" and not fs.write(dst.."/"..name,data[name]) then return fail() end
  end
  if not fs.write(dst.."/theme.json",data["theme.json"]) then return fail() end
  return true
end
return M
