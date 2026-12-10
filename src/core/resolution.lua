-- Modos de saída SDL quando suportados; caso contrário, buffer de renderização
-- real com a resolução escolhida. Não altera firmware nem resolução de jogos.
local P=require("core.prefs")
local M={}
local MARKER="resolution-test.pending"
local KEY="manual_resolution"
local TIMEOUT=15
local PRESETS={{480,320},{640,480},{720,480},{854,480},{720,720}}
local function snapshot()
  local ok,w,h,flags=pcall(love.window.getMode)
  if ok and type(w)=="number" and type(h)=="number" and type(flags)=="table" then
    local copy={}
    for _,k in ipairs({"fullscreen","fullscreentype","vsync","resizable","display","highdpi","borderless","msaa","depth","stencil","minwidth","minheight"}) do
      if flags[k]~=nil then copy[k]=flags[k] end
    end
    return {w=w,h=h,flags=copy}
  end
end
local function physical(mode)
  if not mode then return false end
  local now=snapshot()
  local same=now and now.w==mode.w and now.h==mode.h
    and now.flags.fullscreen==mode.flags.fullscreen and now.flags.fullscreentype==mode.flags.fullscreentype
  if not same then
    local ok,result=pcall(love.window.setMode,mode.w,mode.h,mode.flags)
    if App and App.configure_display then App.configure_display() end
    if not ok or result~=true then return false end
  end
  local actual=snapshot()
  if not actual or actual.w~=mode.w or actual.h~=mode.h then return false end
  if love.graphics and love.graphics.getDimensions then
    local ok,w,h=pcall(love.graphics.getDimensions)
    if not ok or w~=mode.w or h~=mode.h then return false end
  end
  return true
end
function M.items()
  local out={{key="auto",native=true}}
  local current=snapshot()
  local seen={}
  local modes={}
  if current then
    local ok,result=pcall(love.window.getFullscreenModes,current.flags.display or 1)
    if ok and type(result)=="table" then
      for _,m in ipairs(result) do
        local w,h=tonumber(m.width),tonumber(m.height)
        if w and h and w>=320 and h>=240 and w<=4096 and h<=4096 then
          modes[string.format("%dx%d",w,h)]={w=w,h=h}
        end
      end
    end
  end
  for _,v in ipairs(PRESETS) do
    local key=string.format("%dx%d",v[1],v[2])
    seen[key]=true
    out[#out+1]={key=key,w=v[1],h=v[2],native=modes[key]~=nil}
  end
  local extra={}
  for key,m in pairs(modes) do
    if not seen[key] then extra[#extra+1]={key=key,w=m.w,h=m.h,native=true} end
  end
  table.sort(extra,function(a,b)return a.w*a.h<b.w*b.h or (a.w*a.h==b.w*b.h and a.w<b.w)end)
  for _,m in ipairs(extra) do out[#out+1]=m end
  return out
end
local function get_item(key)
  for _,it in ipairs(M.items()) do if it.key==key then return it end end
end
local function free(c)
  if c and c.release then pcall(c.release,c) end
end
local function render(w,h)
  if not love.graphics or not love.graphics.newCanvas then return nil end
  local ok,c=pcall(love.graphics.newCanvas,w,h,{dpiscale=1})
  if not ok or not c then return nil end
  local valid,a,b=pcall(c.getDimensions,c)
  if not valid or a~=w or b~=h then free(c);return nil end
  local filtered=pcall(c.setFilter,c,"linear","linear")
  if not filtered then free(c);return nil end
  return c
end
local function state()
  local p=snapshot()
  if p then return {physical=p,key=M.active_key or "auto",kind=M.kind or "auto",buffer=M.buffer} end
end
local function set_state(s)
  if not s or not physical(s.physical) then return false end
  M.active_key,M.kind,M.buffer=s.key,s.kind,s.buffer
  return true
end
local function activate(key)
  local it=get_item(key)
  if not it then return false end
  if key=="auto" then return set_state({physical=M.auto,key=key,kind="auto"}) end
  if it.native then
    local mode=snapshot()
    if not mode then return false end
    mode.w,mode.h=it.w,it.h
    if mode.flags.fullscreen then mode.flags.fullscreentype="exclusive" end
    if set_state({physical=mode,key=key,kind="native"}) then return true end
  end
  -- Painel fixo: volta ao modo automático antes de criar buffer real.
  if not physical(M.auto) then return false end
  local c=render(it.w,it.h)
  if not c then return false end
  if not M.logical_buffer then M.logical_buffer=render(640,480) end
  if not M.logical_buffer then free(c);return false end
  M.active_key,M.kind,M.buffer=key,"render",c
  return true
end
local function mark()
  local ok,res=pcall(love.filesystem.write,MARKER,"pending\n")
  return ok and res==true
end
local function clear() pcall(love.filesystem.remove,MARKER) end
function M.saved() return P.get(KEY) or "auto" end
function M.boot()
  M.auto=snapshot()
  free(M.buffer)
  M.buffer,M.pending,M.active_key,M.kind=nil,nil,"auto","auto"
  if love.filesystem.getInfo(MARKER) then P.set(KEY,"auto");clear();return end
  local saved=M.saved()
  if saved=="auto" then return end
  if not mark() then P.set(KEY,"auto");return end
  if not activate(saved) then
    P.set(KEY,"auto")
    if not set_state({physical=M.auto,key="auto",kind="auto"}) then return end
  end
  clear()
end
function M.begin(key)
  if M.pending then return false end
  local old=state()
  if not old or not get_item(key) or not mark() then return false end
  M.pending={old=old,key=key,deadline=love.timer.getTime()+TIMEOUT}
  if not activate(key) then M.revert();return false end
  return true
end
function M.revert()
  if not M.pending then return end
  local old=M.pending.old
  local current=M.buffer
  M.pending=nil
  if set_state(old) then
    if current~=old.buffer then free(current) end
    clear();return true
  end
  P.set(KEY,"auto")
  if set_state({physical=M.auto,key="auto",kind="auto"}) then
    free(current)
    if old.buffer~=current then free(old.buffer) end
    clear();return true
  end
  return false
end
function M.keep()
  if not M.pending then return false end
  if love.timer.getTime()>=M.pending.deadline then M.revert();return false end
  local expected=M.pending.key
  local it=get_item(expected)
  if not it or M.active_key~=expected then M.revert();return false end
  if M.kind=="native" then
    local actual=snapshot()
    if not actual or actual.w~=it.w or actual.h~=it.h then M.revert();return false end
    if love.graphics and love.graphics.getDimensions then
      local ok,w,h=pcall(love.graphics.getDimensions)
      if not ok or w~=it.w or h~=it.h then M.revert();return false end
    end
  end
  P.set(KEY,expected)
  local old=M.pending.old.buffer
  if old~=M.buffer then free(old) end
  M.pending=nil
  clear()
  return true
end
function M.seconds()
  return M.pending and math.max(0,math.ceil(M.pending.deadline-love.timer.getTime())) or 0
end
function M.tick()
  if M.pending and love.timer.getTime()>=M.pending.deadline then M.revert();return true end
end
function M.auto_label()
  local d=M.auto or snapshot()
  return d and string.format("%dx%d",d.w,d.h) or "640x480"
end
function M.current_label()
  local d=snapshot()
  return d and string.format("%dx%d",d.w,d.h) or "?"
end
return M
