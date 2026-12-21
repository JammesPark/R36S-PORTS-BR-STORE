-- =============================================================================
--  Resolucao da tela
--  A interface e sempre desenhada em 640x480 (canvas logico) e ampliada para a
--  tela. Aqui fica a resolucao de saida: reconhecida sozinha no primeiro acesso
--  ou escolhida pelo usuario (Configuracoes > Aparencia > Resolucao da tela).
--  Preferencias:
--    resolution      = "auto" ou "LxA" (so e gravada depois que o usuario
--                      confirma que a imagem ficou certa)
--    resolution_try  = resolucao em teste; se o app fechar no meio do teste,
--                      na proxima abertura ela e descartada
-- =============================================================================
local Prefs = require("core.prefs")
local U = require("lib.util")
local T = require("ui.theme")

local D = { detected = nil }
local V=require("core.viewport")
function D.orientation() return D.orientation_try or Prefs.get("orientation") or "auto" end
function D.viewport(w,h) return V.fit(w,h,T.W,T.H,D.orientation()) end

-- resolucoes comuns de portateis (ordem crescente)
D.LIST = {
  { 480, 320 }, { 640, 480 }, { 720, 480 }, { 720, 720 }, { 854, 480 },
  { 960, 544 }, { 960, 640 }, { 1024, 600 }, { 1024, 768 }, { 1280, 720 },
  { 1280, 800 }, { 1920, 1080 },
}

local function valid(w, h)
  return type(w) == "number" and type(h) == "number" and w >= 240 and h >= 160 and w <= 7680 and h <= 4320
end

function D.key(w, h) return w and (w .. "x" .. h) or "auto" end

function D.parse(s)
  local w, h = tostring(s or ""):match("^(%d+)x(%d+)$")
  w, h = tonumber(w), tonumber(h)
  if valid(w, h) then return w, h end
end

-- consoles conhecidos fora da base de placas (data/console_signatures.json):
-- trecho do nome do aparelho (Device Tree, minusculo, sem espacos) -> tela.
-- A ordem importa: os nomes mais especificos vem antes.
D.KNOWN = {
  { "rg52mini", "RG52 Mini", 1280, 720 },
  { "rgcubexx", "Anbernic RG CubeXX", 720, 720 }, { "rgcube", "Anbernic RG Cube", 720, 720 },
  { "rg34xx", "Anbernic RG34XX", 720, 480 }, { "rg28xx", "Anbernic RG28XX", 640, 480 },
  { "rg35xx", "Anbernic RG35XX", 640, 480 }, { "rg40xxv", "Anbernic RG40XX V", 640, 480 },
  { "rg40xx", "Anbernic RG40XX", 640, 480 }, { "rg353", "Anbernic RG353", 640, 480 },
  { "rg503", "Anbernic RG503", 960, 544 }, { "rg351mp", "Anbernic RG351MP", 640, 480 },
  { "rg351v", "Anbernic RG351V", 640, 480 }, { "rg351", "Anbernic RG351P/M", 480, 320 },
  { "rg552", "Anbernic RG552", 1920, 1152 },
  { "rgb10max3", "Powkiddy RGB10 Max 3", 1280, 720 }, { "rgb10max2", "Powkiddy RGB10 Max 2", 854, 480 },
  { "rgb20sx", "Powkiddy RGB20SX", 720, 720 }, { "rgb20pro", "Powkiddy RGB20 Pro", 1024, 768 },
  { "rgb20s", "Powkiddy RGB20S", 640, 480 }, { "rgb30", "Powkiddy RGB30", 720, 720 },
  { "rk2023", "Powkiddy RK2023", 640, 480 }, { "x55", "Powkiddy X55", 1280, 720 },
  { "r36hpromax", "R36H ProMax", 1024, 768 }, { "r36max2", "R36 Max 2", 1024, 768 },
  { "r36max", "R36 Max", 720, 720 }, { "r36ultrax", "R36 Ultra X", 1024, 768 },
  { "r36ultra", "R36 Ultra", 720, 720 }, { "r36h", "R36H", 640, 480 }, { "r36s", "R36S", 640, 480 },
  { "tg5040", "TrimUI Smart Pro", 1280, 720 }, { "tg3040", "TrimUI Brick", 1024, 768 },
  { "odroidgo3", "ODROID-GO Super", 854, 480 }, { "odroidgo2", "ODROID-GO Advance", 480, 320 },
}

local function read_dt(name)
  for _, base in ipairs({ "/proc/device-tree/", "/sys/firmware/devicetree/base/" }) do
    local s = U.read_file(base .. name)
    if s and s ~= "" then return (s:gsub("%z", " "):gsub("%s+$", "")) end
  end
end

--- reconhece o console pelo nome no Device Tree: primeiro na base de placas
--- do hub (nome exato), depois pela lista de consoles conhecidos
function D.identify()
  D.device = nil
  local model = os.getenv("PORTSSTORE_OFFICIAL_DT_MODEL") or read_dt("model")   -- env: testes
  if not model or model == "" then return nil end
  local okj, json = pcall(require, "lib.json")
  local okr, raw = pcall(love.filesystem.read, "data/console_signatures.json")
  local db = okj and okr and raw and json.decode(raw) or nil
  for _, b in ipairs(db and db.boards or {}) do
    if b.match and b.match.model == model and b.resolution then
      local w, h = D.parse(b.resolution)
      if w then
        if h > w then w, h = h, w end   -- painel em pe: o sistema gira a imagem
        D.device = { name = b.name, model = model, w = w, h = h }
        return D.device
      end
    end
  end
  local key = model:lower():gsub("[%s%-_]", "")
  local compat = (read_dt("compatible") or ""):lower():gsub("[%s%-_]", "")
  for _, k in ipairs(D.KNOWN) do
    if key:find(k[1], 1, true) or compat:find(k[1], 1, true) then
      D.device = { name = k[2], model = model, w = k[3], h = k[4] }
      return D.device
    end
  end
  D.device = { model = model }   -- nome lido, mas tela desconhecida
  return D.device
end

--- reconhece as dimensoes da tela: o modo de video atual (sistema) e, se
--- falhar, a tela do console reconhecido e o framebuffer
function D.detect()
  D.detected = nil
  pcall(D.identify)
  if os.getenv("PORTSSTORE_OFFICIAL_RES_UNKNOWN") then return nil end   -- testes
  local ok, w, h = pcall(love.window.getDesktopDimensions)
  if os.getenv("PORTSSTORE_OFFICIAL_SDL_FAIL") then ok = false end          -- testes
  if ok and valid(w, h) then
    D.detected = { w = w, h = h, src = "SDL" }
    return D.detected
  end
  local dv = D.device
  if dv and dv.w then
    D.detected = { w = dv.w, h = dv.h, src = "device" }
    return D.detected
  end
  local s = U.read_file("/sys/class/graphics/fb0/virtual_size")
  w, h = tostring(s or ""):match("(%d+)%s*,%s*(%d+)")
  w, h = tonumber(w), tonumber(h)
  if valid(w, h) then
    -- o framebuffer as vezes guarda o dobro da altura (buffer duplo)
    if h >= w * 2 and valid(w, h / 2) and not (D.device and D.device.w and w==D.device.h and h==D.device.w) then h = math.floor(h / 2) end
    D.detected = { w = w, h = h, src = "fb0" }
  end
  return D.detected
end

function D.current()
  local w, h = love.graphics.getDimensions()
  return w, h
end

--- refaz o canvas logico 640x480 conforme o tamanho atual da tela
function D.refresh_canvas()
  local w, h = love.graphics.getDimensions()
  if w ~= T.W or h ~= T.H or V.rotation(w,h,D.orientation())~=0 then
    if not App.canvas then
      App.canvas = love.graphics.newCanvas(T.W, T.H)
      App.canvas:setFilter("linear", "linear")
    end
  else
    App.canvas = nil
  end
end

--- aplica uma resolucao (w = nil: automatica). Devolve true se a tela ficou
--- exatamente no tamanho pedido.
function D.apply(w, h)
  local windowed = os.getenv("PORTSSTORE_OFFICIAL_WINDOWED") ~= nil
  local ok, res
  if not w and D.detected and D.detected.src == "device" then
    w, h = D.detected.w, D.detected.h
  end
  if not w then
    if windowed then
      ok, res = pcall(love.window.setMode, 640, 480, { fullscreen = false, vsync = 1 })
    else
      ok, res = pcall(love.window.setMode, 0, 0, { fullscreen = true, fullscreentype = "desktop", vsync = 1 })
    end
  else
    ok, res = pcall(love.window.setMode, w, h,
      { fullscreen = not windowed, fullscreentype = "exclusive", vsync = 1 })
  end
  pcall(love.mouse.setVisible, false)
  for _,id in ipairs({"ui.catalog_case","core.covers","ui.tool_covers","ui.skyfx"}) do
    local mod=package.loaded[id]
    if mod and mod.reset_display then mod.reset_display() end
  end
  -- setMode invalidates the wallpaper canvas too. Repaint it on mode
  -- change while the window is active, including a resolution rollback.
  local gfx=package.loaded["ui.gfx"]
  if gfx and gfx.bg and love.graphics.isActive() then
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    gfx.build_background()
    love.graphics.pop()
  end
  D.refresh_canvas()
  if not ok or res == false then
    U.log("Resolução: falha ao aplicar", D.key(w, h), tostring(res))
    return false
  end
  if w then
    local cw, ch = love.graphics.getDimensions()
    if cw ~= w or ch ~= h then
      U.log("Resolução: pedida", D.key(w, h), "obtida", D.key(cw, ch))
      return false
    end
  end
  U.log("Resolução aplicada:", D.key(w, h), D.key(love.graphics.getDimensions()))
  return true
end

--- aplica uma preferencia ("auto" ou "LxA")
function D.apply_key(k)
  local w, h = D.parse(k)
  return D.apply(w, h)
end

function D.saved() return Prefs.get("resolution") end

--- na abertura do app: reconhece a tela e aplica a resolucao salva
function D.boot()
  D.detect()
  if Prefs.get("resolution_try") then
    -- o app fechou no meio de um teste: a resolucao testada nao vale
    U.log("Resolução: teste interrompido descartado", Prefs.get("resolution_try"))
    Prefs.set("resolution_try", nil)
  end
  local saved = D.saved()
  local w, h = D.parse(saved)
  -- o sistema nao informou a tela, mas o console foi reconhecido: usa a tela
  -- do modelo (se o sistema recusar, fica como esta)
  if not saved and D.detected and D.detected.src == "device" then
    local cw, ch = love.graphics.getDimensions()
    if cw ~= D.detected.w or ch ~= D.detected.h then
      if D.apply(D.detected.w, D.detected.h) then
        U.log("Resolução do console reconhecido aplicada:", D.device and D.device.name, D.key(D.detected.w, D.detected.h))
      else
        U.log("Resolução do console reconhecido recusada:", D.key(D.detected.w, D.detected.h))
      end
    end
  end
  if w then
    local cw, ch = love.graphics.getDimensions()
    if cw ~= w or ch ~= h then
      if not D.apply(w, h) then
        U.log("Resolução salva incompatível, voltando para a automática:", saved)
        Prefs.set("resolution", "auto")
        D.apply(nil)
      end
    end
  end
  D.refresh_canvas()
  local w,h=D.current()
  local v=D.viewport(w,h)
  U.log("Tela:",D.device and (D.device.name or D.device.model) or "?",D.key(w,h),
    "orientacao",D.orientation(),math.floor(math.deg(v.angle)),string.format("escala %.4f x %.4f",v.sx,v.sy))
end

--- primeiro acesso: o console foi reconhecido, mas o sistema esta numa
--- resolucao diferente da tela do modelo -> testar a do console (com volta
--- automatica se a imagem nao ficar certa)
function D.console_res_to_test()
  local dv = D.device
  if D.saved() or not (dv and dv.w) or not D.detected then return nil end
  local cw, ch = love.graphics.getDimensions()
  if (cw == dv.w and ch == dv.h) or (cw==dv.h and ch==dv.w) then return nil end
  return D.key(dv.w, dv.h)
end

--- a tela nao foi reconhecida e o usuario ainda nao escolheu uma resolucao
function D.needs_choice()
  return D.detected == nil and D.saved() == nil
end

return D
