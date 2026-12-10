-- =============================================================================
--  Fila de downloads pequenos (catalogo e capas) em uma thread separada
-- =============================================================================
local C = require("config")
local U = require("lib.util")

-- Um worker prioritario para catalogos/metadata e tres para capas.
-- Os workers de capas nao bloqueiam atualizacoes e os primeiros itens visiveis.
local F = { thread = nil, cover_threads = {}, handlers = {}, pending = 0, seq = 0 }
local COVER_WORKERS = 3

-- Main thread assigns exactly one request per worker. If a worker dies,
-- only its own callback fails; remaining requests and workers stay intact.
local function launch(slot)
  slot.inbox=love.thread.getChannel("hub_fetch_worker_"..slot.id)
  slot.inbox:clear()
  slot.thread=love.thread.newThread("threads/fetch_thread.lua")
  slot.thread:start(C.FETCH_SH,"hub_fetch_worker_"..slot.id)
end
function F.start()
  if F.slots then return end
  F.req=love.thread.getChannel("hub_fetch_req")
  F.cover_req=love.thread.getChannel("hub_cover_req")
  F.res=love.thread.getChannel("hub_fetch_res")
  F.req:clear();F.cover_req:clear();F.res:clear()
  F.slots={}
  for i=1,COVER_WORKERS+1 do
    local slot={id=i,queue=i==1 and F.req or F.cover_req}
    F.slots[i]=slot
    launch(slot)
  end
end
local function complete(id,ok,out,reason)
  local cb=F.handlers[id]
  if not cb then return end
  F.handlers[id]=nil
  F.pending=math.max(0,F.pending-1)
  local called,err=pcall(cb,ok,out,reason)
  if not called then U.log("erro no retorno do download:",err) end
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
  if not F.slots or F.stopping then return end
  local m=F.res:pop()
  while m do
    for _,slot in ipairs(F.slots) do
      if slot.active and slot.active.id==m.id then
        slot.active=nil
        complete(m.id,m.ok,m.out,m.reason)
        break
      end
    end
    m=F.res:pop()
  end
  local now=love.timer.getTime()
  for _,slot in ipairs(F.slots) do
    if slot.thread then
      local why=slot.thread:getError()
      if why or not slot.thread:isRunning() then
        U.log("worker de download encerrado:",slot.id,tostring(why))
        local active=slot.active
        slot.active=nil;slot.thread=nil;slot.retry_at=now+2
        if active then complete(active.id,false,nil,"erro interno") end
      end
    elseif now>=(slot.retry_at or 0) then
      local ok,why=pcall(launch,slot)
      if not ok then slot.thread=nil;slot.retry_at=now+5;U.log("worker reinicio:",why) end
    end
    if slot.thread and not slot.active then
      local req=slot.queue:pop()
      if req then slot.active=req;slot.inbox:push(req) end
    end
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

-- Promote a queued selected cover; persistent callbacks (ES/bulk) cannot be dropped.
function F.promote_cover(id,keep,priority)
  if not id or not F.cover_req then return end
  local rest,chosen={},nil
  local m=F.cover_req:pop()
  while m do
    if m.id==id then
      if keep then m.kind="cover_all" end
      if priority then chosen=m else rest[#rest+1]=m end
    else rest[#rest+1]=m end
    m=F.cover_req:pop()
  end
  if chosen then F.cover_req:push(chosen) end
  for _,q in ipairs(rest) do F.cover_req:push(q) end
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
  F.stopping=true
  if F.req then F.req:clear() end
  if F.cover_req then F.cover_req:clear() end
  for _,slot in ipairs(F.slots or {}) do
    if slot.inbox then slot.inbox:push({t="quit"}) end
  end
end

return F
