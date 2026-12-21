-- Ranking global: consulta o Worker Experimental; eventos ficam em core.statistics.
local C = require("config")
local json = require("lib.json")
local Catalog = require("core.catalog")
local Fetcher = require("core.fetcher")
local Net = require("core.net")
local R = { rows = {}, valid = false, state = "idle", next_try = 0, next_check = 0, retry = 30 }
local CACHE = C.STATS_URL and C.STATS_URL~="" and "ranking109_cache.json" or "ranking_cache.json"
local DOWNLOAD = "ranking_response.tmp.json"
local MAX_BYTES, MAX_ROWS, MIN_REQUEST = 65536, 50, 15
local SOURCE = "r36sbr"

-- Validate the entire response before replacing a previously good cache.
function R.decode(raw)
  if type(raw) ~= "string" or #raw > MAX_BYTES then return nil end
  local ok, data = pcall(json.decode, raw)
  if not ok or type(data) ~= "table" or data.catalog ~= SOURCE or type(data.ranking) ~= "table" then return nil end
  local items = data.ranking
  local n = #items
  if n > MAX_ROWS then return nil end
  for k in pairs(items) do
    if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then return nil end
  end
  local result, seen = {}, {}
  for _, item in ipairs(items) do
    if type(item) ~= "table" or item.catalog ~= SOURCE then return nil end
    local id, downloads = item.port_id, item.downloads
    if type(id) ~= "string" or #id > 120 or not id:match("^[%w][%w%.%-_]*$")
        or seen[id] or type(downloads) ~= "number" or downloads <= 0
        or downloads > 2147483647 or downloads % 1 ~= 0 then return nil end
    seen[id] = true
    result[#result + 1] = {catalog = SOURCE, port_id = id, downloads = downloads}
  end
  table.sort(result, function(a,b)
    if a.downloads ~= b.downloads then return a.downloads > b.downloads end
    return a.port_id < b.port_id
  end)
  return result
end

local function absolute(name) return love.filesystem.getSaveDirectory() .. "/" .. name end
local function read_limited(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local raw = f:read(MAX_BYTES + 1)
  f:close()
  return raw
end
local function save_cache(rows)
  local ok, written = pcall(love.filesystem.write, CACHE .. ".new",
    json.encode({catalog = SOURCE, ranking = rows}))
  if ok and written then
    if os.rename(absolute(CACHE .. ".new"), absolute(CACHE)) then return true end
  end
  os.remove(absolute(CACHE .. ".new"))
  return false
end

function R.init()
  if R.initialized then return end
  R.initialized = true
  local rows = R.decode(read_limited(absolute(CACHE)))
  if rows then R.rows, R.valid, R.state = rows, true, "cache" end
end

-- Re-resolve ports when the catalog or ranking changes; skip removed/unknown
-- items and tools rather than expose broken detail links or mix catalogs.
function R.get()
  R.init()
  local net=Net.current()
  if C.STATS_URL and C.STATS_URL~="" and (not net or not net.connected) then return R.empty or {} end
  if R._rows ~= R.rows or R._catalog ~= Catalog.by_id then
    R._rows, R._catalog, R._entries = R.rows, Catalog.by_id, {}
    for _, item in ipairs(R.rows) do
      local port = Catalog.by_id[item.port_id]
      if port and port.section == "games" then
        R._entries[#R._entries + 1] = {port = port, port_id = item.port_id, downloads = item.downloads}
      end
    end
  end
  return R._entries
end

function R.status_key()
  R.init()
  local net=Net.current()
  if C.STATS_URL and C.STATS_URL~="" and (not net or not net.connected) then return "Ranking sem conexão" end
  if R.state == "loading" then return "Atualizando ranking..." end
  if R.state == "ready" then return "Ranking atualizado" end
  if R.valid then return "Ranking em cache" end
  if R.state == "offline" then return "Ranking sem conexão" end
  if R.state == "failed" then return "Ranking indisponível" end
  return "Aguardando ranking"
end

local function fail(now)
  R.busy = false
  R.state = R.valid and "cache" or "failed"
  R.next_try = now + R.retry
  R.retry = math.min(R.retry * 2, 300)
end

-- Called only by visible ranking/menu; shared metadata worker, bounded retries.
-- No blocking HTTP in the UI and no global periodic task when playing ports.
function R.poll(force)
  R.init()
  local now = love.timer.getTime()
  if R.busy or (not force and now < R.next_check) then return false end
  R.next_check = now + 5
  local net = Net.current()
  if not net or not net.connected then
    R.state = R.valid and "cache" or "offline"
    R.was_offline = true
    return false
  end
  if R.was_offline then R.next_try, R.was_offline = 0, false end
  if now < (R.last_request or -MIN_REQUEST) + MIN_REQUEST or (not force and now < R.next_try) then return false end
  R.busy, R.state, R.last_request = true, "loading", now
  local out = absolute(DOWNLOAD)
  local function finished(ok, path)
    local rows = ok and path == out and R.decode(read_limited(out)) or nil
    os.remove(out)
    local t = love.timer.getTime()
    if not rows then fail(t); return end
    R.rows, R.valid, R.busy, R.state = rows, true, false, "ready"
    R.retry, R.next_try = 30, t + ((C.STATS_URL and C.STATS_URL~="") and 15 or 300)
    save_cache(rows)
  end
  local ok = pcall(Fetcher.get, "ranking", C.RANKING_URL, out, finished)
  if not ok then fail(now); return false end
  return true
end

return R
