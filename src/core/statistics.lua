-- exp.109: durable anonymous event outbox. Never transmits paths, URLs or hardware IDs.
local C=require("config")
local J=require("lib.json")
local M={pending={},votes={},scores={},next_try=0,retry=5,poll_at={},seq=0}
local FILE="statistics109.json"
local MAX=4096
local function hex(v,n) return type(v)=="string" and #v==n and v:match("^%x+$")~=nil end
local function portid(v) return type(v)=="string" and #v<=120 and v:match("^[%w][%w%.%-_]*$")~=nil end
function M.random_id()
  local f=io.open("/dev/urandom","rb")
  if not f then return nil end
  local b=f:read(16);f:close()
  if not b or #b~=16 then return nil end
  return (b:gsub(".",function(c)return string.format("%02x",c:byte())end))
end
local function value_ok(v) return type(v)=="number" and v%1==0 and v>=0 and v<=5 end
local function valid_event(e)
  return type(e)=="table" and hex(e.id,32) and portid(e.port_id) and
    (e.kind=="download" or (e.kind=="stars" and value_ok(e.value)
      and type(e.seq)=="number" and e.seq%1==0 and e.seq>0 and e.seq<=2147483647))
end
local function persist(state)
  local raw=J.encode(state)
  local ok,written=pcall(love.filesystem.write,FILE..".new",raw)
  if not ok or not written then return false end
  local p=love.filesystem.getSaveDirectory().."/"..FILE
  if not os.rename(p..".new",p) then os.remove(p..".new");return false end
  return true
end
function M.init()
  if M.state then return true end
  local now=love.timer.getTime()
  if M.init_retry and now<M.init_retry then return false end
  M.init_retry=now+10
  local ok,raw=pcall(love.filesystem.read,FILE,2*1024*1024)
  if not ok then return false end
  if not raw and love.filesystem.getInfo(FILE) then return false end
  local state
  if raw then
    local decoded,obj=pcall(J.decode,raw)
    if not decoded or type(obj)~="table" or not hex(obj.installation,32) or type(obj.pending)~="table" or #obj.pending>MAX or type(obj.votes)~="table" then return false end
    -- Binary votes cannot be converted into star grades. Keep all download events.
    if obj.star_scheme~=1 then
      local migrated={installation=obj.installation,pending={},votes={},star_scheme=1}
      for _,e in ipairs(obj.pending) do
        if type(e)~="table" then return false end
        if e.kind=="download" then migrated.pending[#migrated.pending+1]=e
        elseif e.kind~="vote" then return false end
      end
      for _,e in ipairs(migrated.pending) do if not valid_event(e) then return false end end
      if not persist(migrated) then return false end
      obj=migrated
    end
    local seen={}
    for _,e in ipairs(obj.pending) do if not valid_event(e) or seen[e.id] then return false end;seen[e.id]=true end
    for id,v in pairs(obj.votes) do if not portid(id) or type(v)~="table" or not valid_event({id=string.rep("a",32),port_id=id,kind="stars",value=v.value,seq=v.seq}) then return false end end
    state=obj
  else
    local id=M.random_id();if not id then return false end
    state={installation=id,pending={},votes={},star_scheme=1}
    if not persist(state) then return false end
  end
  -- Preserve the old queue and import only original IDs once, atomically with the new queue.
  if not state.legacy_r36sbr_imported then
    local oldfile="download_stats_pending.json"
    local ok_old,oldraw=pcall(love.filesystem.read,oldfile,2*1024*1024)
    if not ok_old or (not oldraw and love.filesystem.getInfo(oldfile)) then return false end
    if oldraw then
      local good,old=pcall(J.decode,oldraw)
      if not good or type(old)~="table" then return false end
      local seen={}
      for _,e in ipairs(state.pending) do seen[e.id]=e end
      for _,e in ipairs(old) do
        if type(e)~="table" then return false end
        if e.catalog=="r36sbr" then
          local rec={id=e.event_id,kind="download",port_id=e.port_id}
          if not valid_event(rec) then return false end
          local duplicate=seen[rec.id]
          if duplicate then
            if duplicate.kind~=rec.kind or duplicate.port_id~=rec.port_id then return false end
          else
            if #state.pending>=MAX then return false end
            state.pending[#state.pending+1]=rec;seen[rec.id]=rec
          end
        end
      end
    end
    state.legacy_r36sbr_imported=true
    if not persist(state) then return false end
  end
  M.state=state
  return true
end
local function save_event(e,vote)
  if not M.init() or not valid_event(e) then return false end
  for _,old in ipairs(M.state.pending) do if old.id==e.id then return true end end
  local copy={installation=M.state.installation,pending={},votes={},star_scheme=1,legacy_r36sbr_imported=M.state.legacy_r36sbr_imported}
  for _,p in ipairs(M.state.pending) do
    -- Coalesce unsent edits, but preserve the event currently awaiting an ACK.
    if not (vote and p.kind=="stars" and p.port_id==e.port_id and not (M.job and M.job.event and M.job.event.id==p.id)) then
      copy.pending[#copy.pending+1]=p
    end
  end
  if #copy.pending>=MAX then return false end
  for id,v in pairs(M.state.votes) do copy.votes[id]=v end
  copy.pending[#copy.pending+1]=e
  if vote then copy.votes[e.port_id]={value=e.value,seq=e.seq} end
  if not persist(copy) then return false end
  M.state=copy;return true
end
function M.eligible(p)
  if not p or not portid(p.id) or p.section~="games" or p.builtin or p.is_local or p.scoped_instance then return false end
  local catalog=require("core.catalog").by_id[p.id]
  return catalog and catalog.section=="games" and not catalog.builtin and catalog.download_url==p.download_url and type(p.download_url)=="string" and p.download_url:match("^https?://")~=nil
end
-- Only completed catalog jobs that actually fetched/validated a remote archive.
function M.record_download(j,id)
  local o=j and j.opts or {}
  if not j or j.result~="done" or not j.remote_verified or o.local_file or o.mode=="extract" or o.download_only or not M.eligible(j.port) then return false end
  return save_event({id=id,kind="download",port_id=j.port.id})
end
function M.vote(p,value)
  if not M.eligible(p) or not value_ok(value) or not M.init() then return false end
  local old=M.state.votes[p.id]
  if old and old.value==value then return true end
  local id=M.random_id();if not id then return false end
  return save_event({id=id,kind="stars",port_id=p.id,value=value,seq=(old and old.seq or 0)+1},true)
end
function M.my_vote(id)
  return M.init() and M.state.votes[id] and M.state.votes[id].value or 0
end
function M.is_pending(id)
  if M.init() then for _,e in ipairs(M.state.pending) do if e.port_id==id and e.kind=="stars" then return true end end end
  return false
end
function M.score(id) return M.scores[id] end
local function acknowledge(id)
  local s=M.state
  if not s or not s.pending[1] or s.pending[1].id~=id then return false end
  local copy={installation=s.installation,votes=s.votes,pending={},star_scheme=1,legacy_r36sbr_imported=s.legacy_r36sbr_imported}
  for i=2,#s.pending do copy.pending[#copy.pending+1]=s.pending[i] end
  if not persist(copy) then return false end
  M.state=copy;return true
end
local function count(n) return type(n)=="number" and n%1==0 and n>=0 and n<=2147483647 end
local function score(data,id)
  if type(data)=="table" and data.port_id==id and count(data.rating_count) and count(data.rating_sum) and data.rating_sum>=data.rating_count and data.rating_sum<=5*data.rating_count and count(data.downloads) then
    M.scores[id]={rating_count=data.rating_count,rating_sum=data.rating_sum,downloads=data.downloads};return true
  end
  return false
end
local function online()
  local n=require("core.net").current()
  return n and n.connected
end
local function ready() return type(C.STATS_URL)=="string" and C.STATS_URL:match("^https://[%w%.%-]+$") and online() end
local function start(kind,id,event)
  if not ready() or M.job then return false end
  local ok=pcall(function()
    M.seq=M.seq+1
    local ch="stats109_"..M.seq
    local out=love.thread.getChannel(ch);out:clear()
    local thread=love.thread.newThread("threads/statistics_thread.lua")
    local data=event and {id=event.id,kind=event.kind,port_id=id,value=event.value,seq=event.seq,installation=M.state.installation} or nil
    thread:start({channel=ch,url=C.STATS_URL,port_id=id,kind=kind,payload=data,save_dir=love.filesystem.getSaveDirectory()})
    M.job={thread=thread,out=out,kind=kind,port_id=id,event=event}
  end)
  return ok
end
function M.poll_port(p)
  if not M.eligible(p) then return end
  M.visible=p.id
  if M.poll_at[p.id]==nil then M.poll_at[p.id]=0 end
end
function M.update(visible)
  if not M.init() then return end
  local now=love.timer.getTime()
  if not online() then M.scores={} end
  if M.job then
    local j=M.job;local msg=j.out:pop()
    if not msg and not j.thread:getError() and j.thread:isRunning() then return end
    M.job=nil
    local data=msg and msg.ok and msg.data
    if j.kind=="event" then
      if type(data)=="table" and data.ack==j.event.id and (data.status=="accepted" or data.status=="duplicate" or data.status=="superseded") and acknowledge(j.event.id) then
        score(data,j.port_id);M.retry=5;M.next_try=now+1
        local R=package.loaded["core.ranking"];if R then R.next_try=0;R.next_check=0 end
      else M.scores[j.port_id]=nil;M.next_try=now+M.retry;M.retry=math.min(300,M.retry*2) end
    else
      local valid=score(data,j.port_id)
      if not valid then M.scores[j.port_id]=nil end
      M.poll_at[j.port_id]=now+(valid and 15 or 30)
    end
  end
  if not ready() then M.scores={};return end
  if #M.state.pending>0 and now>=M.next_try then
    local e=M.state.pending[1]
    if not start("event",e.port_id,e) then M.next_try=now+M.retry end
  elseif visible and M.visible and now>=(M.poll_at[M.visible] or 0) then
    if not start("score",M.visible) then M.poll_at[M.visible]=now+30 end
  end
end
return M
