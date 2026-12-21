-- Small transfers: one metadata worker and two cover workers. Main thread
-- dispatches one job per worker so queued covers can be reprioritized safely.
local C,U=require("config"),require("lib.util")
local F={handlers={},pending=0,seq=0}
local function launch(slot)
  local name="hub_fetch_worker_"..slot.id
  slot.inbox=love.thread.getChannel(name)
  slot.inbox:clear()
  slot.thread=love.thread.newThread("threads/fetch_thread.lua")
  slot.thread:start(C.FETCH_SH,name)
end
function F.start()
  if F.slots then return end
  F.res=love.thread.getChannel("hub_fetch_res"); F.res:clear()
  F.req,F.cover_req={},{}
  F.slots={}
  for i=1,3 do
    local slot={id=i,queue=i==1 and F.req or F.cover_req}
    F.slots[i]=slot; launch(slot)
  end
end
local function complete(id,ok,out,reason)
  local cb=F.handlers[id]
  F.handlers[id]=nil
  F.pending=math.max(0,F.pending-1)
  if cb then
    local success,e=pcall(cb,ok,out,reason)
    if not success then U.log("erro no retorno do download:",e) end
  end
end
local function enqueue(kind,url,out,cb,priority,part)
  F.start()
  if kind~="cover" and kind~="cover_all" then U.log("download pedido:",kind,url) end
  F.seq=F.seq+1
  local id=kind..":"..F.seq
  F.handlers[id]=cb; F.pending=F.pending+1
  local visual=kind=="cover" or kind=="cover_all"
  local q=visual and F.cover_req or F.req
  local req={id=id,kind=kind,url=url,out=out,part=part}
  if priority then table.insert(q,1,req) else q[#q+1]=req end
  return id
end
function F.get(kind,url,out,cb,priority) return enqueue(kind,url,out,cb,priority) end
function F.get_part(kind,url,out,bytes,cb) return enqueue(kind,url,out,cb,true,bytes) end
function F.promote_cover(id,keep,priority)
  for i,m in ipairs(F.cover_req or {}) do
    if m.id==id then
      if keep then m.kind="cover_all" end
      if priority and i>1 then table.remove(F.cover_req,i);table.insert(F.cover_req,1,m) end
      return
    end
  end
end
function F.drop_covers(visible)
  local q=F.cover_req
  if not q then return end
  local dropped={}
  for i=#q,1,-1 do
    local m=q[i]
    if m.kind=="cover" and (not visible or not visible[m.out]) then
      table.remove(q,i);dropped[#dropped+1]=m
    end
  end
  for _,m in ipairs(dropped) do complete(m.id,false,nil,"cancelado") end
end
function F.update()
  if not F.slots or F.stopping then return end
  local m=F.res:pop()
  while m do
    for _,slot in ipairs(F.slots) do
      if slot.active and slot.active.id==m.id then
        slot.active=nil
        if m.kind~="cover" and m.kind~="cover_all" then
          U.log("download",tostring(m.kind),m.ok and "ok" or ("falhou: "..tostring(m.reason)),"em "..tostring(m.secs or "?").." s")
        end
        complete(m.id,m.ok,m.out,m.reason);break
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
        slot.active,slot.thread,slot.retry_at=nil,nil,now+2
        if active then complete(active.id,false,nil,"erro interno") end
      end
    elseif now>=(slot.retry_at or 0) then
      local ok,why=pcall(launch,slot)
      if not ok then slot.thread=nil;slot.retry_at=now+5;U.log("worker reinicio:",why) end
    end
    if slot.thread and not slot.active and #slot.queue>0 then
      slot.active=table.remove(slot.queue,1);slot.inbox:push(slot.active)
    end
  end
end
function F.stop()
  F.stopping=true
  for _,slot in ipairs(F.slots or {}) do
    slot.inbox:push({t="quit"})
  end
end
return F
