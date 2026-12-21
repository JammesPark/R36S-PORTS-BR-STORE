-- =============================================================================
--  Entrada: botoes fisicos do R36S (gamepad SDL), analogico e teclado.
--  Mesma estrategia do KMP: love.gamepadpressed + mapeamento de teclas
--  (o gptokeyb do PortMaster pode gerar teclas tambem; duplicatas sao filtradas).
--
--  Acoes: up down left right a b x y l1 r1 l2 r2 start select
-- =============================================================================
local Input = { handler = nil, held = {}, rep = nil, last = {}, axis = { x = 0, y = 0 } }

local PAD = {
  dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  a = "a", b = "b", x = "x", y = "y",
  leftshoulder = "l1", rightshoulder = "r1",
  start = "start", back = "select",
  guide = "shot",   -- botao FN do R36S: tira um print da tela
}

-- Mesmo mapeamento de teclas do KMP (compativel com o gptokeyb do PortMaster)
local KEYS = {
  up = "up", down = "down", left = "left", right = "right",
  ["return"] = "a", kpenter = "a", a = "a",
  b = "b", space = "b", backspace = "b",
  x = "x", y = "y",
  pageup = "l1", pagedown = "r1",
  escape = "start", tab = "select",
  f12 = "shot", f3="l3", f4="r3",
}
if os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE")=="rocknix" then KEYS.f12=nil end

local REPEATABLE = { up = true, down = true, left = true, right = true, l1 = true, r1 = true }
local DELAY, RATE = 0.32, 0.075
local DEDUP = 0.06
local chord = {start=true,select=true}
local chord_used=false

local function fire(act)
  local now = love.timer.getTime()
  if Input.last[act] and now - Input.last[act] < DEDUP then return end
  Input.last[act] = now
  if Input.handler then Input.handler(act) end
end

local function press(act, src)
  if not act then return end
  Input.held[act] = (Input.held[act] or 0) + 1
  if chord[act] then
    if Input.held.start and Input.held.select then chord_used=true; Input.rep=nil end
    return
  end
  fire(act)
  if REPEATABLE[act] then Input.rep = { act = act, src = src, t = DELAY } end
end

local function release(act, src)
  if not act then return end
  local was=Input.held[act]
  local n = (was or 1) - 1
  Input.held[act] = n > 0 and n or nil
  if chord[act] then
    if n>0 then return end
    local used=chord_used
    if not Input.held.start and not Input.held.select then chord_used=false end
    if was and not used then fire(act) end
    return
  end
  if Input.rep and Input.rep.act == act then Input.rep = nil end
end

local shoulders={}
local function track(j,b,on)
  if j and (b=="leftshoulder" or b=="rightshoulder") then
    shoulders[j]=shoulders[j] or {}
    shoulders[j][b]=on
  end
end
function Input.shoulder(j,id) return shoulders[j] and shoulders[j][id] end

local Clicks = require("core.stick_clicks")
local function native(j,kind,value,on,act)
  local s=App and App.current()
  if s and s.name=="analog" then s:event(j,kind,value,on,act);return true end
end
function Input.gamepadpressed(j, button)
  if native(j,"SDL",button,true,PAD[button]) then return end
  track(j,button,true)
  if not Clicks.event(j,"sdl",button,true) then press(PAD[button],"pad") end
end
function Input.gamepadreleased(j, button)
  if native(j,"SDL",button,false,PAD[button]) then return end
  track(j,button,false)
  Clicks.event(j,"sdl",button,false)
  release(PAD[button],"pad")
end
function Input.joystickpressed(j,n) if native(j,"raw",n,true) then return end; Clicks.event(j,"raw",n,true) end
function Input.joystickreleased(j,n) if native(j,"raw",n,false) then return end; Clicks.event(j,"raw",n,false) end
function Input.keypressed(key, _, isrepeat)
  if not isrepeat and native(nil,"tecla",key,true,KEYS[key]) then return end
  if not isrepeat and not Clicks.event(nil,"key",key,true) then press(KEYS[key],"key") end
end
function Input.keyreleased(key)
  if native(nil,"tecla",key,false,KEYS[key]) then return end
  Clicks.event(nil,"key",key,false)
  release(KEYS[key],"key")
end

-- Analogico esquerdo funciona como direcional
function Input.gamepadaxis(_, axis, value)
  if App and App.current() and App.current().name=="analog" then return end
  local TH = 0.55
  if axis == "leftx" then
    local prev = Input.axis.x
    local now = value > TH and 1 or (value < -TH and -1 or 0)
    if now ~= prev then
      if prev == 1 then release("right", "axis") elseif prev == -1 then release("left", "axis") end
      if now == 1 then press("right", "axis") elseif now == -1 then press("left", "axis") end
      Input.axis.x = now
    end
  elseif axis == "lefty" then
    local prev = Input.axis.y
    local now = value > TH and 1 or (value < -TH and -1 or 0)
    if now ~= prev then
      if prev == 1 then release("down", "axis") elseif prev == -1 then release("up", "axis") end
      if now == 1 then press("down", "axis") elseif now == -1 then press("up", "axis") end
      Input.axis.y = now
    end
  elseif axis == "triggerleft" or axis == "triggerright" then
    local act = axis == "triggerleft" and "l2" or "r2"
    local key = "trig_" .. act
    local down = value > 0.5
    if down and not Input[key] then Input[key] = true; press(act, "axis")
    elseif not down and Input[key] then Input[key] = false; release(act, "axis") end
  end
end

function Input.update(dt)
  Clicks.poll_r3()
  local r = Input.rep
  if not r then return end
  if not Input.held[r.act] then Input.rep = nil; return end
  r.t = r.t - dt
  if r.t <= 0 then
    r.t = RATE
    Input.last[r.act] = nil
    fire(r.act)
  end
end

function Input.is_held(act) return Input.held[act] ~= nil end

function Input.reset()
  shoulders={}
  Input.held = {}
  Input.rep = nil
  chord_used=false
end

return Input
