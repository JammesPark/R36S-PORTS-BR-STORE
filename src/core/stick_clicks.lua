-- LÖVE button numbers are one-based. Never infer them from evdev codes.
local Prefs = require("core.prefs")
local M = {}
local firmware=os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE") or ""
local elec=firmware=="amberelec" or firmware=="pan4"
M.elec=elec
local names = {l3="leftstick",r3="rightstick",shot="guide"}
local sticks = {leftstick="l3",rightstick="r3",guide="shot"}
local reserved = {"a","b","x","y","back","start","leftshoulder","rightshoulder",
  "dpup","dpdown","dpleft","dpright","triggerleft","triggerright","leftx","lefty","rightx","righty"}
local function identity(j)
  if not j then return end
  if j.linuxKey then
    if not j.gone and not j.ambiguous then return j.linuxKey end
    return
  end
  local guid = j:getGUID()
  for _,other in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
    if other~=j and other:getGUID()==guid and other:getName()==j:getName()
        and other:getButtonCount()==j:getButtonCount() then return end
  end
  if not guid or guid=="" then return end
  local key = guid..":"..j:getName()..":"..j:getButtonCount()
  local prefix=elec and ("sticks_"..firmware.."_") or "sticks_"
  return prefix..key:gsub(".",function(c) return string.format("%02x",c:byte()) end)
end

local function binding(j,n)
  if j.linuxKey then return j.mapped[n] end
  if not j:isGamepad() then return end
  local function maps(id)
    local ok,kind,index=pcall(j.getGamepadMapping,j,id)
    return ok and kind=="button" and index==n
  end
  for _,id in ipairs(reserved) do if maps(id) then return "reserved" end end
  for _,id in ipairs({"leftstick","rightstick","guide"}) do if maps(id) then return sticks[id] end end
end

-- A firmware profile is only eligible for a unique SDL device with a
-- guide button and no distinct native right-stick button. Never guess a slot.
local function slot(j,id)
  if not j or not j.getGamepadMapping then return end
  local ok,kind,index=pcall(j.getGamepadMapping,j,id)
  if ok and kind=="button" and type(index)=="number" then return index end
end
local function single_pad()
  local found
  for _,j in ipairs(love.joystick and love.joystick.getJoysticks() or {}) do
    if j:isGamepad() then
      if found then return end
      found=j
    end
  end
  return found
end
local function guide_fallback(j)
  if not elec or j.linuxKey or single_pad()~=j or not identity(j) then return end
  local guide,right=slot(j,"guide"),slot(j,"rightstick")
  if guide and not right and binding(j,guide)=="shot" then return guide end
end
function M.resolve(j,n)
  local mapped=binding(j,n)
  if mapped=="reserved" then return mapped end
  if not elec or j.linuxKey then
    if mapped then return mapped end
  end
  local key=identity(j)
  if not key then return mapped end
  local l,r=(Prefs.get(key) or ""):match("^(%d+),(%d+)$")
  l,r=tonumber(l),tonumber(r)
  local fn=tonumber(Prefs.get(key.."_fn"))
  if l==n then return "l3" elseif r==n then return "r3" end
  if fn==n then return "shot" end
  if elec and not j.linuxKey then
    if mapped=="l3" and l or mapped=="r3" and r or mapped=="shot" and fn then return "blocked" end
    if guide_fallback(j)==n then return r and "blocked" or "r3" end
  end
  return mapped
end

function M.begin(s,j,fn)
  if not identity(j) then
    s.note="Controle ausente ou duplicado • conecte só um"
    print("[teste] calibração sem dispositivo único")
    return
  end
  print("[teste] calibração iniciada "..(fn and "FN" or "L3/R3"))
  s.cal={j=j,act=fn and "shot" or "l3"}
  if fn then s.note="Clique FN duas vezes • B cancela";return end
  s.note="Clique L3 duas vezes • B cancela"
end

function M.restore(s,j)
  local key=identity(j)
  if not key then s.note="Sem controle identificado"; return end
  Prefs.set(key,nil)
  Prefs.set(key.."_fn",nil)
  s.cal=nil
  s.note="Mapa local removido • usando SDL"
end

local function sample(s,j,n)
  local c=s.cal
  if not c or c.restore or c.j~=j or c.ready or c.wait then return end
  local map=binding(j,n)
  local previous=M.resolve(j,n)
  if elec and not j.linuxKey and identity(j) and map~="reserved" then
    -- Two physical samples and explicit confirmation may correct a mislabelled
    -- SDL guide. A different calibrated stick or FN cannot be reused.
    map=previous
    if map=="blocked" then map=nil end
    if c.act=="r3" and map=="shot" and tonumber(Prefs.get(identity(j).."_fn"))~=n then map=nil end
  elseif (previous=="shot" or c.act=="shot") and previous and previous~=c.act then map="reserved" end
  if map and map~=c.act or n==c.left then
    s.note="Botão reservado • tente "..(c.act=="shot" and "FN" or c.act:upper())
    c.first=nil
    return
  end
  print("[teste] amostra "..c.act..(j.linuxKey and " Linux" or " SDL bruto"))
  c.wait=n
  if c.first==n then
    c.ready=n
    s.note=(c.act=="shot" and "FN" or c.act:upper()).." = botão "..n.." • A confirma • B cancela"
  else
    c.first=n
    s.note="Solte e repita "..(c.act=="shot" and "FN" or c.act:upper()).." no botão "..n
  end
end

function M.confirm(s)
  local c=s.cal
  if not c or not c.ready or c.wait then return end
  if c.act=="l3" then
    s.cal={j=c.j,left=c.ready,act="r3"}
    s.note="Clique R3 duas vezes • B cancela"
  else
    local key=identity(c.j)
    if not key then s.cal=nil;s.note="Dispositivo indisponível ou duplicado";return end
    if c.act=="shot" then
      key=key.."_fn"
      Prefs.set(key,tostring(c.ready))
      s.cal=nil
      s.note=tonumber(Prefs.load()[key])==c.ready and "FN salvo neste controle" or "Falha ao salvar FN"
      print("[teste] "..s.note)
      return
    end
    local pair=c.left..","..c.ready
    Prefs.set(key,pair)
    s.cal=nil
    s.note=Prefs.load()[key]==pair and "L3 e R3 salvos neste controle" or "Falha ao salvar • confira o cartão"
    print("[teste] "..s.note)
  end
end

-- A press is an edge, never a key repeat. Parallel raw/SDL/keyboard events
-- share a latch. A fresh press by the same source is allowed immediately.
local held,last={},{}
-- ELEC R3 only: the live tester polls SDL/key state, but the catalog used
-- exclusively callbacks. Recover missing edges and release lost aliases.
-- L3, FN and all other firmware paths retain the previous implementation.
local r3={sources={},latched=false,last=-math.huge}
local function dispatch(act)
  local s=App and App.current()
  if not s or App.dialog then return end
  if s.name=="padtest" then
    if not s.cal then s.tested[names[act]]=true; s.flash[names[act]]=0.25 end
  elseif s.name~="tester" and s.name~="analog" and (act=="shot" or s.name=="store" and s:game_catalog()
      or s.name=="menu" and (act=="l3" or act=="r3")
        and require("ui.theme").style.layout=="windowsvista") then
    local input=require("core.input")
    if input.handler then input.handler(act) end
  end
end
local function r3_edge(source,down)
  if not down then
    r3.sources[source]=nil
    if not next(r3.sources) then r3.latched=false end
    return
  end
  if r3.sources[source] then return end
  r3.sources[source]=true
  if r3.latched then return end
  r3.latched=true
  local t=love.timer.getTime()
  -- Delayed mapper/SDL aliases can arrive after a release. Never toggle
  -- twice within 120 ms, including when a callback and poll both see R3.
  if t-r3.last<0.12 then return end
  r3.last=t
  local s=App and App.current()
  if s and s.name=="store" and s:game_catalog() and not App.dialog then
    print("[r3] "..firmware.." edge "..source:match("^%a+"))
  end
  dispatch("r3")
end
function M.edge(act,source,down)
  if elec and act=="r3" then r3_edge(source,down);return end
  local set=held[act] or {}
  held[act]=set
  if not down then set[source]=nil; return end
  if set[source] then return end
  local busy=next(set)
  set[source]=true
  local t=love.timer.getTime()
  local prev=last[act]
  if busy or (prev and prev.source~=source and t-prev.t<0.045) then return end
  last[act]={source=source,t=t}
  dispatch(act)
end

function M.linux(d,n,down)
  local src="linux"..d.path..":"..n
  local s=App and App.current()
  local live=s and s.name=="padtest"
  if not down then
    for act in pairs(names) do M.edge(act,src,false) end
    if live and s.cal and s.cal.j==d and s.cal.wait==n then s.cal.wait=nil end
    return
  end
  local act=M.resolve(d,n)
  if live then
    s.events.linux=act or tostring(n)
    s.linuxDevice=d
    print("[teste] Linux "..s.events.linux)
    local c=s.cal
    if c and not c.restore and not d.ambiguous and act~="leftshoulder" and act~="rightshoulder" then
      if not c.first and not c.left and not c.wait and identity(d) and (not act or act==c.act) then c.j=d end
      sample(s,d,n)
    end
  end
  if names[act] then M.edge(act,src,true) end
end

function M.sdl_action(j,value)
  local act=sticks[value]
  if elec and act and j then
    local n=slot(j,value)
    if n then return M.resolve(j,n) or act end
  end
  if value=="guide" and j and j.getGamepadMapping then
    local ok,kind0,index=pcall(j.getGamepadMapping,j,"guide")
    if ok and kind0=="button" then
      local alias=binding(j,index)
      if alias=="l3" or alias=="r3" then return alias end
    end
  end
  return act
end
local rocknix=firmware=="rocknix"
function M.key_action(value)
  if rocknix and value=="f12" then return "blocked" end
  if elec and value=="f12" then
    local j=single_pad()
    -- A mapper F12 accompanying the proven guide-as-R3 profile must
    -- not cause a second (screenshot) action. Distinct FN needs its own event.
    if j and M.sdl_action(j,"guide")=="r3" then return "r3" end
  end
  return ({q="l3",e="r3",f3="l3",f4="r3",f12="shot"})[value]
end
function M.event(j,kind,value,down)
  local mapped=kind=="sdl" and M.sdl_action(j,value)
  local s=App and App.current()
  local live=s and s.name=="padtest"
  if live and down then
    if j and not s.cal then s.device=j end
    if kind~="key" or M.key_action(value) then s.events[kind]=value end
    if elec and (kind=="raw" or kind=="key" and M.key_action(value)) then
      print("[teste] "..kind.." "..tostring(value).." -> "..tostring(kind=="raw" and M.resolve(j,value) or M.key_action(value)))
    end
    if kind=="sdl" and (sticks[value] or value=="leftshoulder" or value=="rightshoulder") then
      print("[teste] SDL "..value)
    end
    if kind=="sdl" and not s.cal and mapped~="blocked" and mapped~="reserved" then
      local id=names[mapped] or value
      s.tested[id]=true; s.flash[id]=0.18
    end
  end
  local act
  if kind=="raw" then
    if live and s.cal then
      if down then sample(s,j,value)
      elseif s.cal.j==j and s.cal.wait==value then s.cal.wait=nil end
    end
    if not down then
      for a in pairs(names) do M.edge(a,"raw"..tostring(j)..":"..value,false) end
      return
    end
    act=M.resolve(j,value)
    if act=="reserved" or act=="blocked" then return true end
  elseif kind=="sdl" then act=mapped
  elseif kind=="key" then
    act=M.key_action(value)
  end
  if act=="blocked" or act=="reserved" then return true end
  if act then M.edge(act,kind..tostring(j)..":"..value,down);return true end
end

-- Read only the same semantic R3 sources already accepted by the test
-- screen, plus an explicitly calibrated raw slot. No new button mapping.
local function pressed(obj,method,value)
  if not obj or not obj[method] then return nil end
  local ok,on=pcall(obj[method],obj,value)
  if ok and type(on)=="boolean" then return on end
end
function M.poll_r3()
  if not elec then return end
  local s=App and App.current()
  if not s or s.name=="analog" then return end
  if love.window and love.window.hasFocus and not love.window.hasFocus() then return end
  local known,on=false,false
  local function observe(v)
    if v~=nil then known=true;on=on or v end
  end
  local j=single_pad()
  if j then
    for _,id in ipairs({"rightstick","guide"}) do
      if M.sdl_action(j,id)=="r3" then
        observe(pressed(j,"isGamepadDown",id))
        local n=slot(j,id)
        if n then observe(pressed(j,"isDown",n)) end
      end
    end
    local key=identity(j)
    if key then
      local _,n=(Prefs.get(key) or ""):match("^(%d+),(%d+)$")
      n=tonumber(n)
      if n and n>=1 and n<=j:getButtonCount() and M.resolve(j,n)=="r3" then
        observe(pressed(j,"isDown",n))
      end
    end
  end
  if love.keyboard and love.keyboard.isDown then
    for _,key in ipairs({"e","f4","f12"}) do
      if M.key_action(key)=="r3" then
        local ok,v=pcall(love.keyboard.isDown,key)
        if ok and type(v)=="boolean" then observe(v) end
      end
    end
  end
  if not known then return end
  if on then
    r3_edge("poll",true)
  else
    -- An observed release clears orphaned aliases even if a mapper never
    -- delivered key-up. The debounce timestamp survives the release.
    r3.sources={};r3.latched=false
  end
end

function M.reset()
  held,last={},{}
  r3={sources={},latched=false,last=-math.huge}
end
return M
