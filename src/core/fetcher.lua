-- =============================================================================
--  Fila de downloads pequenos (catalogo e capas) em uma thread separada
-- =============================================================================
local C = require("config")
local U = require("lib.util")

-- Um worker prioritario para catalogos/metadata e tres para capas.
-- Os workers de capas nao bloqueiam atualizacoes e os primeiros itens visiveis.
local F = { thread = nil, cover_threads = {}, handlers = {}, pending = 0, seq = 0 }
local COVER_WORKERS = 3

function F.start()
  if F.thread then return end
  F.req = love.thread.getChannel("hub_fetch_req")
  F.cover_req = love.thread.getChannel("hub_cover_req")
  F.res = love.thread.getChannel("hub_fetch_res")
  F.req:clear(); F.cover_req:clear(); F.res:clear()
  F.thread = love.thread.newThread("threads/fetch_thread.lua")
  F.thread:start(C.FETCH_SH, "hub_fetch_req")
  for _ = 1, COVER_WORKERS do
    local worker = love.thread.newThread("threads/fetch_thread.lua")
    worker:start(C.FETCH_SH, "hub_cover_req")
    F.cover_threads[#F.cover_threads + 1] = worker
  end
end

--- Agenda um download. cb(ok, out_path, reason)
function F.get(kind, url, out, cb, priority)
  F.start()
  F.seq = F.seq + 1
  local id = kind .. ":" .. F.seq
  F.handlers[id] = cb
  F.pending = F.pending + 1
  -- As capas usam uma fila independente para impedir que Archive.org
  -- bloqueie a leitura do catalogo, da OTA ou de temas.
  local queue = (kind == "cover" or kind == "cover_all" or kind == "theme_preview")
    and F.cover_req or F.req
  if priority then
    local queued = {}
    local m = queue:pop()
    while m do queued[#queued + 1] = m; m = queue:pop() end
    queue:push({ id = id, kind = kind, url = url, out = out })
    for _, q in ipairs(queued) do queue:push(q) end
  else
    queue:push({ id = id, kind = kind, url = url, out = out })
  end
  return id
end

function F.update()
  if not F.thread then return end
  local err = F.thread:getError()
  if err then
    U.log("erro na thread de downloads:", err)
    F.thread = nil
  end
  local alive = {}
  for _, worker in ipairs(F.cover_threads) do
    local why = worker:getError()
    if why then
      U.log("erro na thread de capas:", why)
    else
      alive[#alive + 1] = worker
    end
  end
  F.cover_threads = alive
  -- Se um worker falhar, mantenha os demais e nao descarte
  -- callbacks de downloads ja concluídos.
  if F.thread == nil then
    for id, cb in pairs(F.handlers) do pcall(cb, false, nil, "erro interno") end
    F.handlers = {}
    F.pending = 0
    return
  end
  local m = F.res:pop()
  while m do
    local cb = F.handlers[m.id]
    F.handlers[m.id] = nil
    F.pending = math.max(0, F.pending - 1)
    if cb then
      local ok, e = pcall(cb, m.ok, m.out, m.reason)
      if not ok then U.log("erro no retorno do download:", e) end
    end
    m = F.res:pop()
  end
end

--- Baixa so os primeiros `bytes` de um arquivo (ex.: manifesto de um .zip).
--- cb(ok, out_path, reason)
function F.get_part(kind, url, out, bytes, cb)
  F.start()
  F.seq = F.seq + 1
  local id = kind .. ":" .. F.seq
  F.handlers[id] = cb
  F.pending = F.pending + 1
  local queued = {}
  local m = F.req:pop()
  while m do queued[#queued + 1] = m; m = F.req:pop() end
  F.req:push({ id = id, kind = kind, url = url, out = out, part = bytes })
  for _, q in ipairs(queued) do F.req:push(q) end
  return id
end

--- Remove pedidos de capa ainda nao iniciados (ao trocar de tela)
function F.drop_covers()
  if not F.cover_req then return end
  local keep = {}
  local m = F.cover_req:pop()
  while m do
    if m.kind ~= "cover" then keep[#keep + 1] = m
    else
      local cb = F.handlers[m.id]
      F.handlers[m.id] = nil
      F.pending = math.max(0, F.pending - 1)
      if cb then pcall(cb, false, nil, "cancelado") end
    end
    m = F.cover_req:pop()
  end
  for _, k in ipairs(keep) do F.cover_req:push(k) end
end

function F.stop()
  if F.req then F.req:clear(); F.req:push({ t = "quit" }) end
  if F.cover_req then
    F.cover_req:clear()
    for _ = 1, #F.cover_threads do F.cover_req:push({ t = "quit" }) end
  end
end

return F
