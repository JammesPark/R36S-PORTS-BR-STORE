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
  leftstick = "l3", rightstick = "r3",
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
  -- F12 sintetico nao identifica o FN fisico de forma confiavel.
  f3 = "l3", f4 = "r3",
}

local REPEATABLE = { up = true, down = true, left = true, right = true, l1 = true, r1 = true }
local DELAY, RATE = 0.32, 0.075
local DEDUP = 0.06
local EXIT_HOLD = 1.5
local SHOT_GUARD = 0.12
local pending_shot, last_stick
local guide_logged=setmetatable({},{__mode="k"})
local CHORD = { start=true, select=true }
local chord_since, chord_used, chord_fired = nil,false,false

local function fire(act)
  local now = love.timer.getTime()
  if Input.last[act] and now - Input.last[act] < DEDUP then return end
  Input.last[act] = now
  if Input.handler then Input.handler(act) end
end

-- SDL mappings can assign guide (FN) to the same physical button as a stick.
-- Resolve the physical binding rather than guessing a button number per firmware.
local function binding(j,button)
  if not j or not j.getGamepadMapping then return nil end
  local ok,kind,index,hat=pcall(j.getGamepadMapping,j,button)
  if ok and kind and type(index)=="number" then return kind..":"..index..":"..tostring(hat or "") end
end
function Input.guide_alias(j)
  local guide=binding(j,"guide")
  if not guide then return nil end
  for _,button in ipairs({"rightstick","leftstick"}) do
    if binding(j,button)==guide then return button end
  end
end
local function pad_action(j,button)
  if button=="guide" then
    local alias=Input.guide_alias(j)
    if alias then
      if j and not guide_logged[j] then
        guide_logged[j]=true
        print("[r36sbr] FN/SDL guide compartilha "..alias.."; captura bloqueada para esse botao")
      end
      return PAD[alias]
    end
  end
  return PAD[button]
end

local function press(act, src)
  if not act then return end
  if act=="l3" or act=="r3" then
    last_stick=love.timer.getTime()
    pending_shot=nil
    if Input.held[act] then return end
  elseif act=="shot" then
    if Input.held.shot then return end
    Input.held.shot=1
    local now=love.timer.getTime()
    if not last_stick or now-last_stick>=SHOT_GUARD then pending_shot=now end
    return
  end
  Input.held[act] = (Input.held[act] or 0) + 1
  if CHORD[act] then
    -- Acoes individuais somente ao soltar; nenhuma interfere no combo.
    if Input.held.start and Input.held.select and not chord_used then
      chord_since=love.timer.getTime(); chord_used=true; chord_fired=false
      Input.rep=nil
    end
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
  if CHORD[act] then
    if n>0 then return end
    local used=chord_used
    chord_since=nil
    if not Input.held.start and not Input.held.select then
      chord_used=false; chord_fired=false
    end
    if was and not used then fire(act) end
    return
  end
  if Input.rep and Input.rep.act == act then Input.rep = nil end
end

function Input.gamepadpressed(j, button)
  if not PAD[button] then print("[r36sbr] botao sem funcao: " .. tostring(button)) end
  press(pad_action(j,button), "pad")
end
function Input.gamepadreleased(j, button) release(pad_action(j,button), "pad") end

function Input.keypressed(key, _, isrepeat)
  if isrepeat then return end
  press(KEYS[key], "key")
end
function Input.keyreleased(key) release(KEYS[key], "key") end

-- Analogico esquerdo funciona como direcional
function Input.gamepadaxis(_, axis, value)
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
  if pending_shot and love.timer.getTime()-pending_shot>=SHOT_GUARD then
    pending_shot=nil
    if not Input.held.l3 and not Input.held.r3 then fire("shot") end
  end
  if chord_since and not chord_fired and Input.held.start and Input.held.select
      and love.timer.getTime()-chord_since>=EXIT_HOLD then
    chord_fired=true
    fire("exit_hold")
    return
  end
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
  Input.held = {}
  Input.rep = nil
  pending_shot=nil
  -- Keep last_stick across screen changes: a duplicate guide event may arrive after App.push/reset.
  chord_since=nil; chord_used=false; chord_fired=false
end

return Input
