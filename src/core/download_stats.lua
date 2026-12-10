-- R36SPORTSBR STORE: eventos de download offline e ranking remoto (GPL-3.0).
-- Nunca interfere no instalador. Sem URL configurada, guarda eventos no SD.
local C = require("config")
local U = require("lib.util")
local json = require("lib.json")

-- Os rankings nunca sao misturados, nem durante trocas de catalogo ou uso offline.
local Stats = { pending = {}, top = { lira = {}, r36sbr = {} },
  initialized = false, thread = nil, busy = false, next_try = 0, retry = 30,
  top_requested = { lira = false, r36sbr = false },
  last_top = { lira = -99999, r36sbr = -99999 }, top_inflight = nil,
  discovered_url = nil, discover_retry_at = 0 }
local EVENTS_FILE = "download_stats_pending.json"
local MAX_BATCH = 10
local SOURCES = { "lira", "r36sbr" }

local function source_or_current(source)
  if source == "lira" or source == "r36sbr" then return source end
  return require("core.catalog").catalog_source()
end

local function top_file(source)
  return "download_stats_top_" .. source .. ".json"
end

local function read_json(file)
  local ok, raw = pcall(love.filesystem.read, file)
  if not ok or type(raw) ~= "string" then return nil end
  local valid, data = pcall(json.decode, raw)
  return valid and data or nil
end

local function atomic_write(file, data)
  local tmp = file .. ".new"
  local ok, result = pcall(love.filesystem.write, tmp, data)
  if not ok or not result then return false end
  local dir = love.filesystem.getSaveDirectory()
  return os.rename(dir .. "/" .. tmp, dir .. "/" .. file) and true or false
end

local function save_pending()
  local ok = atomic_write(EVENTS_FILE, json.encode(Stats.pending))
  if not ok then U.log("download stats: falha ao salvar eventos no SD") end
  return ok
end

function Stats.init()
  if Stats.initialized then return end
  Stats.initialized = true
  local data = read_json(EVENTS_FILE)
  if type(data) ~= "table" then data = read_json(EVENTS_FILE .. ".new") end
  if type(data) == "table" then
    for _, event in ipairs(data) do
      if type(event) == "table" and type(event.event_id) == "string"
          and type(event.port_id) == "string"
          and (event.catalog == "lira" or event.catalog == "r36sbr") then
        Stats.pending[#Stats.pending + 1] = event
      end
    end
  end
  -- O cache antigo (catalog=all) nao e importado: poderia conter jogos misturados.
  for _, source in ipairs(SOURCES) do
    local cache = read_json(top_file(source))
    if type(cache) == "table" and cache.catalog == source and type(cache.ranking) == "table" then
      local valid = true
      for _, entry in ipairs(cache.ranking) do
        if type(entry) ~= "table" or entry.catalog ~= source then valid = false; break end
      end
      if valid then Stats.top[source] = cache.ranking end
    end
  end
end

local function valid_url(s)
  return type(s) == "string" and #s < 240 and s:match("^https://[^%s]+$") ~= nil
end

function Stats.api_url()
  -- Evita consultar o cartao a cada frame (ate 30 leituras/s).
  local now = love.timer.getTime()
  if Stats._url_checked and now < (Stats._url_refresh or 0) then
    return Stats._url_cached
  end
  Stats._url_checked, Stats._url_refresh = true, now + 15
  local data = U.read_file(C.APP_DIR .. "/stats_url.txt")
  local override = data and U.trim(data:match("^[^\r\n]*") or "") or ""
  local url = nil
  if valid_url(override) then url = override
  elseif valid_url(C.STATS_API_URL) then url = C.STATS_API_URL
  elseif valid_url(Stats.discovered_url) then url = Stats.discovered_url end
  Stats._url_cached = url and (url:gsub("/+$", "")) or nil
  return Stats._url_cached
end

local function random_id()
  -- Identificador aleatorio PARA O EVENTO; nao identifica console nem usuario.
  return string.format("%08x%08x%08x%08x",
    love.math.random(0, 2147483647), love.math.random(0, 2147483647),
    love.math.random(0, 2147483647), love.math.random(0, 2147483647))
end

function Stats.record(catalog, port_id)
  Stats.init()
  if catalog ~= "lira" and catalog ~= "r36sbr" then return false end
  if type(port_id) ~= "string" or #port_id < 1 or #port_id > 120
      or not port_id:match("^[%w][%w%.%-_]*$") then return false end
  Stats.pending[#Stats.pending + 1] = {
    event_id = random_id(), catalog = catalog, port_id = port_id
  }
  if not save_pending() then return false end
  Stats.next_try = 0
  return true
end

function Stats.pending_count()
  Stats.init()
  return #Stats.pending
end

local function start_thread()
  if Stats.thread then return end
  Stats.requests = love.thread.getChannel("r36sbr_stats_req")
  Stats.responses = love.thread.getChannel("r36sbr_stats_res")
  Stats.requests:clear(); Stats.responses:clear()
  Stats.thread = love.thread.newThread("threads/stats_thread.lua")
  Stats.thread:start()
end

local function failed(now, error)
  Stats.busy = false
  Stats.next_try = now + Stats.retry
  Stats.retry = math.min(Stats.retry * 2, 900)
  U.log("download stats: sincronizacao pendente:", tostring(error or "falha temporaria"))
end

local function on_post(message, now)
  if not message.ok then return failed(now, message.error) end
  local ok, body = pcall(json.decode, message.body or "")
  if not ok or type(body) ~= "table" or type(body.acknowledged) ~= "table" then
    return failed(now, "resposta sem confirmacoes")
  end
  local ack = {}
  for _, id in ipairs(body.acknowledged) do ack[tostring(id)] = true end
  local next_pending, confirmed = {}, 0
  for _, event in ipairs(Stats.pending) do
    if ack[event.event_id] then confirmed = confirmed + 1
    else next_pending[#next_pending + 1] = event end
  end
  if confirmed == 0 then return failed(now, "nenhum ID confirmado") end
  local previous = Stats.pending
  Stats.pending = next_pending
  if not save_pending() then
    Stats.pending = previous  -- reenviar estes IDs e seguro: servidor deduplica
    return failed(now, "nao foi possivel salvar as confirmacoes")
  end
  Stats.busy, Stats.retry, Stats.next_try = false, 30, now + 2
end

local function on_top(message, now)
  local source = Stats.top_inflight
  Stats.top_inflight = nil
  Stats.busy = false
  Stats.next_try = now + 2
  if not source then return end
  if not message.ok then
    Stats.top_requested[source] = true
    return failed(now, message.error)
  end
  local ok, body = pcall(json.decode, message.body or "")
  if not ok or type(body) ~= "table" or body.catalog ~= source
      or type(body.ranking) ~= "table" then
    Stats.top_requested[source] = true
    return failed(now, "ranking de catalogo incorreto")
  end
  for _, entry in ipairs(body.ranking) do
    if type(entry) ~= "table" or entry.catalog ~= source then
      Stats.top_requested[source] = true
      return failed(now, "ranking mistura catalogos")
    end
  end
  Stats.top[source] = body.ranking
  Stats.last_top[source] = now
  atomic_write(top_file(source), json.encode({ catalog = source, ranking = body.ranking }))
end

-- Descoberta HTTPS assíncrona na thread de rede: sem senha nem token no console.
local function on_discover(message, now)
  Stats.busy = false
  Stats.discover_retry_at = now + (message.ok and 900 or 300)
  if not message.ok then return end
  local ok, body = pcall(json.decode, message.body or "")
  if not ok or type(body) ~= "table" then return end
  local url = body.enabled == true and body.api_url or nil
  Stats.discovered_url = valid_url(url) and url or nil
  Stats._url_checked = false
end

function Stats.refresh_top(source)
  Stats.init()
  Stats.top_requested[source_or_current(source)] = true
end

function Stats.get_top(source)
  Stats.init()
  return Stats.top[source_or_current(source)]
end

function Stats.update(_dt)
  if not Stats.initialized then return end
  local now = love.timer.getTime()
  if Stats.thread then
    local err = Stats.thread:getError()
    if err then
      Stats.thread = nil
      failed(now, err)
      return
    end
    local response = Stats.responses:pop()
    while response do
      if response.kind == "post" then on_post(response, now)
      elseif response.kind == "top" then on_top(response, now)
      elseif response.kind == "discover" then on_discover(response, now) end
      response = Stats.responses:pop()
    end
  end
  if Stats.busy or now < Stats.next_try then return end
  if #Stats.pending == 0 and not Stats.top_requested.lira
      and not Stats.top_requested.r36sbr then return end
  local state = require("core.net").current()
  if not state or not state.connected then return end
  local base = Stats.api_url()
  if not base then
    if valid_url(C.STATS_DISCOVERY_URL) and now >= Stats.discover_retry_at then
      start_thread()
      Stats.busy = true
      Stats.discover_retry_at = now + 900
      Stats.requests:push({ kind = "discover", url = C.STATS_DISCOVERY_URL })
    end
    return
  end
  if #Stats.pending > 0 then
    start_thread()
    local events = {}
    for i = 1, math.min(MAX_BATCH, #Stats.pending) do
      events[#events + 1] = Stats.pending[i]
    end
    Stats.busy = true
    Stats.requests:push({
      kind = "post", url = base .. "/v1/events",
      payload = json.encode({ events = events })
    })
  else
    local current = source_or_current()
    local source = Stats.top_requested[current] and current
      or (Stats.top_requested.lira and "lira" or (Stats.top_requested.r36sbr and "r36sbr" or nil))
    if source and (now - Stats.last_top[source]) >= 60 then
      start_thread()
      Stats.top_requested[source] = false
      Stats.top_inflight = source
      Stats.busy = true
      Stats.requests:push({ kind = "top", url = source == "r36sbr" and "https://r36sportsbr-experimental-ranking.james-spanico.workers.dev/v1/top" or base .. "/v1/top?catalog=" .. source })
    end
  end
end

function Stats.stop()
  if Stats.requests then Stats.requests:push({ kind = "stop" }) end
end

return Stats
