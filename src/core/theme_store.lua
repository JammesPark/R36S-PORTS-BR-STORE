local L=require("lib.i18n").L
-- Loja de temas DA STORE (nao EmulationStation). Somente pacotes de dados.
-- Catalogo remoto em cache; temas incluidos nunca sao substituidos.
local C = require("config")
local U = require("lib.util")
local json = require("lib.json")
local Fetcher = require("core.fetcher")
local Themes = require("core.themes")
local Optional = require("core.optional_themes")
local retired = require("core.theme_retired")
local Identity = require("core.theme_identity")
-- Archived Lira themes remain usable if installed; not offered in this channel.
local archived = {default=true,neongrid=true,wiiblue=true,pastel=true}
local function unavailable(id)
  if type(id)~="string" then return true end
  id=id:lower()
  return retired(id) or archived[id]==true or id=="xbox"
end
local M = { items = {}, source = "none", state = "idle", job = nil }
local CACHE = "theme_store_catalog.json"
local MAX_SIZE = 12 * 1024 * 1024

local function decode(raw)
  local ok, value = pcall(json.decode, raw or "")
  return ok and type(value) == "table" and value or nil
end
local function parse(raw)
  local body = decode(raw)
  if not body or type(body.themes) ~= "table" then return nil end
  local items, ids = {}, {}
  for _, a in ipairs(body.themes) do
    if type(a) == "table" and type(a.id) == "string"
        and a.id:match("^[%w_%-]+$") and #a.id <= 48 and not ids[a.id] and not unavailable(a.id)
        and type(a.name) == "string" and #a.name < 90
        and type(a.url) == "string" and a.url:match("^https://[^%s]+%.zip$")
        and type(a.sha256) == "string" and #a.sha256 == 64 and a.sha256:match("^%x+$")
        and type(a.size) == "number" and a.size >= 100 and a.size <= MAX_SIZE
        and type(a.version) == "string" and a.version:match("^%d+%.%d+%.%d+$") then
      ids[a.id] = true
      items[#items + 1] = {
        id = a.id, name = Identity.name(a.id,a.name), version = a.version,
        description = type(a.description) == "string" and a.description:sub(1, 250) or "",
        author = type(a.author) == "string" and a.author:sub(1, 80) or "",
        url = a.url, size = math.floor(a.size), sha256 = a.sha256:lower(),
        preview_url = type(a.preview_url) == "string" and a.preview_url:match("^https://[^%s]+%.png$")
          and a.preview_url or nil,
      }
    end
  end
  return items
end

local function with_optional(list)
  local result,seen={},{}
  for _,item in ipairs(Optional.list()) do
    if not unavailable(item.id) then result[#result+1]=item;seen[item.id]=true end
  end
  for _,item in ipairs(list or {}) do if not seen[item.id] and not unavailable(item.id) then result[#result+1]=item;seen[item.id]=true end end
  return result
end

local function load_cache()
  local ok, data = pcall(love.filesystem.read, CACHE)
  local list = ok and parse(data) or nil
  if list then M.items, M.source = with_optional(list), "cache"
  else M.items=with_optional(M.items);if #M.items>0 and M.source=="none" then M.source="local" end end
end

function M.refresh(cb)
  if M.state == "loading" then return end
  load_cache()
  local url = Themes.catalog_url()
  if not url or not url:match("^https://") then
    if #M.items>0 then M.state="ready";if cb then cb(true) end;return end
    M.state = "error"
    if cb then cb(false, L("Endereço HTTPS do catálogo não configurado")) end
    return
  end
  M.state = "loading"
  Fetcher.get("themes", url, C.TMP_DIR .. "/theme_store_catalog.json", function(ok, path, why)
    local raw = ok and path and U.read_file(path) or nil
    if path then os.remove(path) end
    local list = raw and parse(raw) or nil
    if list then
      M.items, M.source, M.state = with_optional(list), "online", "ready"
      pcall(love.filesystem.write, CACHE, raw)
      if cb then cb(true) end
    else
      M.state = "error"
      if cb then cb(false, why or L("Catálogo remoto inválido")) end
    end
  end, true)
end

local function numbers(v)
  local a,b,c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
  return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end
local function newer(remote, localv)
  local a,b,c = numbers(remote)
  local x,y,z = numbers(localv)
  if a ~= x then return a > x end
  if b ~= y then return b > y end
  return c > z
end

function M.status(item)
  local th = Themes.by_id and Themes.by_id[item.id]
  if not th then return "available" end
  if item.local_package then return "installed" end
  if th.builtin then
    return newer(item.version, th.version) and "update" or "included"
  end
  return newer(item.version, th.version) and "update" or "installed"
end

local function start(item, entry)
  if item and unavailable(item.id) then return false,L("ID inválido") end
  if M.job and not M.job.finished then return false, L("Outro tema está sendo baixado") end
  if not item or (M.status(item) ~= "available" and M.status(item) ~= "update") then
    return false, L("Tema já incluído ou instalado")
  end
  love.filesystem.createDirectory(Themes.USER_DIR)
  local out, inn = "r36sbr_theme_out", "r36sbr_theme_in"
  love.thread.getChannel(out):clear()
  love.thread.getChannel(inn):clear()
  M.job = { id = item.id, name = item.name, phase = "download", done = 0,
    total = item.size, error = nil, finished = false, status = "running",
    out = love.thread.getChannel(out), inn = love.thread.getChannel(inn) }
  M.job.dl = entry
  M.job.thread = love.thread.newThread("threads/theme_store_thread.lua")
  M.job.thread:start({ id=item.id, version=item.version, url=item.url,
    size=item.size, sha256=item.sha256, save_dir=love.filesystem.getSaveDirectory(),
    fetch_sh=C.FETCH_SH, out=out, inn=inn })
  return true
end

function M.install(item)
  if item and unavailable(item.id) then return false,L("ID inválido") end
  if item and item.local_package then
    if M.job and not M.job.finished then return false,L("Outro tema está sendo baixado") end
    if M.status(item)~="available" then return false,L("Tema já incluído ou instalado") end
    local ok,err=Optional.install(item.id)
    if not ok then return false,err end
    Themes.scan()
    if App and App.toast then App.toast(L("Tema ")..item.name..L(" instalado e pronto."),"ok") end
    return true
  end
  if not item or (M.status(item) ~= "available" and M.status(item) ~= "update") then return false, L("Tema já incluído ou instalado") end
  local D=require("core.downloads")
  return D.enqueue_external({pid="store-theme:"..item.id,name=item.name,section="store_themes",op="Tema da loja",size=item.size,
    opts={screen="theme_store"},cancel=M.cancel,can_cancel=function() return M.job and not M.job.finished and M.job.phase=="download" end},
    function(e) return start(item,e) end)
end

function M.cancel()
  if M.job and not M.job.finished and M.job.phase=="download" then M.job.inn:push("cancel") end
end

local function update_job()
  local j = M.job
  if not j or j.finished then return end
  local err = j.thread:getError()
  if err then j.finished, j.status, j.error = true, "error", err; return end
  local m = j.out:pop()
  while m do
    if m.t == "phase" then
      j.phase, j.done = m.phase, 0
      j.total = m.total or (m.phase=="download" and j.total or nil)
    elseif m.t == "progress" then j.done, j.total = m.done or j.done, m.total or j.total
    elseif m.t == "done" then
      j.status, j.finished = "done", true
      Themes.scan()
      if Themes.current==j.id then
        -- Recarrega fundo, cores e arquivos do tema ativo sem reiniciar o Hub.
        Themes.apply(j.id,false)
      end
      if App and App.toast then App.toast(L("Tema ") .. j.name .. L(" instalado e pronto."), "ok") end
    elseif m.t == "cancelled" then j.status, j.finished = "cancelled", true
    elseif m.t == "error" then
      j.status, j.finished = "error", true
      j.error_key, j.error_detail = m.key, m.detail
      j.error = m.key and (L(m.key) .. (m.detail or "")) or m.msg
    end
    if j.dl and (m.t=="phase" or m.t=="progress") then
      require("core.downloads").ext_progress(j.dl,j.phase,j.done,j.total)
    end
    m = j.out:pop()
  end
end

function M.error_text(j)
  if not j then return "" end
  if j.error_key then return L(j.error_key) .. (j.error_detail or "") end
  return require("lib.i18n").tr(tostring(j.error or ""))
end

function M.update()
  update_job()
  local j=M.job
  if j and j.dl and j.finished then require("core.downloads").ext_sync(j.dl,j,j.phase,j.status) end
end

-- Apenas temas opcionais em user_themes; protege Light/Dark mesmo se atualizados.
local ALLOWED = { ["theme.json"]=true, ["preview.png"]=true, ["logo_header.png"]=true,
  ["logo_menu.png"]=true, ["logo_splash.png"]=true, ["logo_about.png"]=true,
  ["background_v4.png"]=true, ["selected_tiles_v4.png"]=true }
function M.can_remove(id)
  if type(id)~="string" or not id:match("^[%w_%-]+$") then return false,L("ID inválido") end
  if Themes.is_system(id) then return false,L("Tema do sistema não pode ser excluído") end
  local th=Themes.by_id and Themes.by_id[id]
  if not th or th.builtin then return false,L("Tema incluso não pode ser excluído") end
  if M.job and not M.job.finished then return false,L("Aguarde o download do tema terminar") end
  if th.dir~=Themes.USER_DIR.."/"..id then return false,L("Pasta do tema não confere") end
  return true
end
function M.remove(id)
  local allowed,why=M.can_remove(id)
  if not allowed then return false,why end
  local dir = Themes.USER_DIR .. "/" .. id
  local names = love.filesystem.getDirectoryItems(dir)
  for _, n in ipairs(names) do
    if not ALLOWED[n] or love.filesystem.getInfo(dir .. "/" .. n, "file") == nil then
      return false, L("Pasta contém arquivos desconhecidos; remoção cancelada")
    end
  end
  if id==Themes.current then
    local ok,err=Themes.apply(Themes.DEFAULT,true)
    if not ok then return false,err or L("Não foi possível aplicar Light") end
    -- Se nao persistir a reserva, a migracao poderia reinstalar o tema excluido.
    if love.filesystem.read("theme.txt")~=Themes.DEFAULT then return false,L("Não foi possível salvar o tema padrão") end
  end
  for _, n in ipairs(names) do
    if not love.filesystem.remove(dir .. "/" .. n) then return false, L("Falha ao remover ") .. n end
  end
  if not love.filesystem.remove(dir) then return false, L("Pasta não pôde ser removida") end
  Themes.scan()
  return true
end

return M
