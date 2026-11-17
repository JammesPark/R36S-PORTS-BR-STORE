-- Detecta automaticamente a resolucao de video do LÖVE/SDL2.
-- A interface permanece em coordenadas logicas 640x480. O viewport preserva
-- a proporcao original, com barras discretas em paineis largos/quadrados.
-- Nao muda o modo de video do kernel; evita perda de imagem em KMSDRM.
local M = {
  logical_w = 640, logical_h = 480,
  width = 640, height = 480,
  scale = 1, x = 0, y = 0,
  source = "fallback", detected = false,
}

local function valid(w, h)
  return type(w) == "number" and type(h) == "number"
    and w == w and h == h and w >= 160 and h >= 120
    and w <= 8192 and h <= 8192
end

local function call_pair(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, w, h = pcall(fn, ...)
  if ok and valid(w, h) then return math.floor(w), math.floor(h) end
end

function M.fit(w, h, lw, lh)
  lw, lh = lw or M.logical_w, lh or M.logical_h
  if not valid(w, h) or not valid(lw, lh) then w, h, lw, lh = 640, 480, 640, 480 end
  local scale = math.min(w / lw, h / lh)
  -- A margem e calculada da area real desenhada, para nao cortar os cantos.
  local ox = math.floor((w - lw * scale) / 2 + 0.0001)
  local oy = math.floor((h - lh * scale) / 2 + 0.0001)
  return scale, ox, oy
end

-- Prioridade: evento resize > framebuffer real LÖVE > modo da janela SDL >
-- escritorio SDL > fallback seguro 640x480. 'desktop' e apenas emergencia.
function M.detect(graphics, window, resize_w, resize_h)
  local w, h, source
  if valid(resize_w, resize_h) then
    w, h, source = math.floor(resize_w), math.floor(resize_h), "resize"
  else
    w, h = call_pair(graphics and graphics.getDimensions)
    if w then source = "love.graphics"
    else
      w, h = call_pair(window and window.getMode)
      if w then source = "love.window"
      else
        w, h = call_pair(window and window.getDesktopDimensions)
        if w then source = "desktop"
        else w, h, source = 640, 480, "fallback" end
      end
    end
  end
  local changed = w ~= M.width or h ~= M.height or source ~= M.source
  M.width, M.height, M.source = w, h, source
  M.detected = source ~= "fallback"
  M.scale, M.x, M.y = M.fit(w, h)
  return changed
end

function M.needs_canvas()
  return M.width ~= M.logical_w or M.height ~= M.logical_h
end

function M.dimensions()
  return M.width, M.height
end

function M.label()
  return string.format("%dx%d", M.width, M.height)
end

-- Transforma coordenadas fisicas em coordenadas do Hub; pontos nas barras
-- laterais/superiores nao sao tratados como botoes da interface.
function M.to_logical(px, py)
  if type(px) ~= "number" or type(py) ~= "number" or M.scale <= 0 then return nil end
  local x, y = (px - M.x) / M.scale, (py - M.y) / M.scale
  if x < 0 or y < 0 or x >= M.logical_w or y >= M.logical_h then return nil end
  return x, y
end

return M
