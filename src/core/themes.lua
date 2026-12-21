-- =============================================================================
--  Temas visuais (Configuracoes > Temas)
--  Cada tema e SO DADOS (theme.json: cores, botoes, estilo + preview.png).
--  Nenhum codigo e executado a partir de um tema.
--    - Temas que acompanham o app:  themes/<id>/            (dentro do game.love)
--    - Temas opcionais:     <dados do app>/user_themes/<id>/
--      (fora dos arquivos do app; instalar/remover nunca toca nos temas inclusos)
--  O tema escolhido fica salvo em theme.txt (pasta de dados do app).
-- =============================================================================
local L = require("lib.i18n").L
local C = require("config")
local U = require("lib.util")
local json = require("lib.json")
local T = require("ui.theme")

local M = { list = {}, current = "rebel", DEFAULT = "rebel", FIRST = "rebel" }
-- ids antigos -> ids atuais (quem usava o tema antigo continua com ele, ja renomeado)
M.ALIASES = { xbox = "rebel", kaiju = "rebel", ninja = "rebel", showa = "rebel", cosmos = "rebel" }   -- temas removidos na 0.5.5: quem usava volta ao Padrao
local function resolve(id) return M.ALIASES[id] or id end
M.resolve = resolve
local PREF = "theme.txt"
local BUILTIN_DIR = "themes"
M.USER_DIR = "user_themes"

local COLOR_KEYS = { "bg0", "bg1", "bg2", "bg3", "line", "text", "dim", "faint", "accent", "accent2",
  "yellow", "green", "red", "orange", "black", "shadow" }
local BUTTON_KEYS = { "a", "b", "x", "y", "l1", "r1", "start", "select", "dpad" }

--- le e valida um theme.json. Devolve tema ou nil, motivo
local function load_def(dir, builtin)
  local ok, text = pcall(love.filesystem.read, dir .. "/theme.json")
  if not ok or not text then return nil, L("theme.json não encontrado") end
  local d = json.decode(text)
  if type(d) ~= "table" then return nil, L("theme.json inválido") end
  if type(d.id) ~= "string" or not d.id:match("^[%w_%-]+$") then return nil, L("id inválido") end
  if type(d.colors) ~= "table" then return nil, L("sem cores") end
  local th = { id = d.id, name = tostring(d.name or d.id), description = tostring(d.description or ""),
    version = tostring(d.version or ""), author = tostring(d.author or ""), dir = dir, builtin = builtin,
    colors = {}, buttons = {}, style = {} }
  -- todas as cores sao obrigatorias: um tema incompleto nao e aplicado
  for _, k in ipairs(COLOR_KEYS) do
    local c = T.parse_hex(d.colors[k])
    if not c then return nil, L("cor \"") .. k .. L("\" ausente ou inválida") end
    th.colors[k] = c
  end
  for _, k in ipairs(BUTTON_KEYS) do
    local c = T.parse_hex(type(d.buttons) == "table" and d.buttons[k] or nil)
    if c then th.buttons[k] = c end
  end
  local st = type(d.style) == "table" and d.style or {}
  local BGS = { voltage = true, rebel=true, frame=true, aurora=true, metro360=true, windowsxp=true, windows7=true, windowsvista=true, ubuntu=true, modern = true, neongrid = true, wii = true, pastel = true, xdash = true, sky = true, blade = true }
  th.style.background = BGS[st.background] and st.background or "retro"
  -- layout da tela inicial: "channels" (grade de canais: Wii Blue e NEON GRID),
  -- "dashboard" (painel NEON GRID antigo) ou o classico (lista)
  local LAYS = { voltage = true, force = true, rebel=true, frame=true, aurora=true, metro360=true, windowsxp=true, windows7=true, windowsvista=true, ubuntu=true, dashboard = true, channels = true, carousel = true, xdash = true, sky = true, blade = true }
  th.style.layout = LAYS[st.layout or ""] and st.layout or nil
  -- listas de ports: "grid" = grade de capas com o port escolhido em destaque (Neon Grid)
  -- "bars" = barras inclinadas com painel de detalhes (Sky Warriors)
  -- "blades" = laminas de espada com painel de detalhes (Moonlight Blade)
  local LISTS = { grid = true, bars = true, blades = true }
  th.style.list = LISTS[st.list or ""] and st.list or nil
  -- barras do topo e do rodape: "pill" = pilulas brancas flutuantes (Pastel Pop)
  th.style.chrome = (st.chrome == "pill") and "pill" or nil
  -- cartoes (canais, areas, categorias, cartoes de configuracao): cores proprias
  -- opcionais. Sem elas, o cartao usa as cores dos paineis do tema.
  if type(st.card) == "table" then
    local cd = {}
    for _, k in ipairs({ "fill", "line", "text", "dim", "faint", "icon" }) do cd[k] = T.parse_hex(st.card[k]) end
    if cd.fill and cd.text then th.style.card = cd end
  end
  -- foco (cartao selecionado): cor e efeito ("soft" = halo suave e leve
  -- aumento; "neon" = contorno luminoso e cantos de mira)
  th.style.focus = T.parse_hex(st.focus) or th.colors.accent
  local EFX = { neon = true, soft = true, pop = true, glow = true }
  th.style.effect = EFX[st.effect or ""] and st.effect or nil
  th.style.round = U.clamp(tonumber(st.round) or 1, 0, 1.5)
  th.style.glow = T.parse_hex(st.glow) or th.colors.accent
  th.style.scanlines = st.scanlines ~= false
  -- logo propria do tema (opcional): logo_header.png, logo_menu.png, logo_about.png
  if love.filesystem.getInfo(dir .. "/logo_menu.png") then th.style.logo_dir = dir end
  -- icones proprios do tema (opcional): <tema>/icons/<icone>.png
  if love.filesystem.getInfo(dir .. "/icons", "directory") then th.style.icon_dir = dir .. "/icons" end
  -- trilha propria do tema (music/main.ogg, nav.ogg, download.ogg); o que faltar usa a do hub
  if love.filesystem.getInfo(dir .. "/music", "directory") then th.style.music_dir = dir .. "/music" end
  if C.THEME_PREVIEW_ART_APPROVED and type(d.preview) == "string" and d.preview:match("^[%w_%-%.]+%.png$") then
    th.preview = dir .. "/" .. d.preview
  end
  return th
end

--- procura os temas inclusos e os instalados pelo usuario
function M.read_staged(dir) return load_def(dir,false) end

function M.scan()
  M.list, M.by_id, M.errors = {}, {}, {}
  local function add(dir, builtin)
    local th, err = load_def(dir, builtin)
    if th and not M.by_id[th.id] then
      M.list[#M.list + 1] = th
      M.by_id[th.id] = th
    elseif not th then
      M.errors[#M.errors + 1] = dir .. ": " .. tostring(err)
      U.log("tema ignorado:", dir, err)
    end
  end
  -- Ordem do pacote principal e dos temas instalados separadamente.
  local FIXED = { "rebel", "voltage", "forcejedi", "forcesith" }
  local fixed = {}
  for _, n in ipairs(FIXED) do
    fixed[n] = true
    if love.filesystem.getInfo(BUILTIN_DIR .. "/" .. n, "directory") then add(BUILTIN_DIR .. "/" .. n, true) end
  end
  for _, n in ipairs(love.filesystem.getDirectoryItems(BUILTIN_DIR)) do
    if not fixed[n] then add(BUILTIN_DIR .. "/" .. n, true) end
  end
  -- O pacote opcional entra no diretório de dados da Experimental.
  if love.filesystem.getInfo(M.USER_DIR, "directory") then
    for _, n in ipairs(love.filesystem.getDirectoryItems(M.USER_DIR)) do add(M.USER_DIR .. "/" .. n, false) end
  end
end

--- aplica um tema (sem reiniciar). Devolve true ou false, motivo
function M.apply(id, save)
  id = resolve(id)
  local th = M.by_id and M.by_id[id]
  if not th then return false, L("tema não encontrado") end
  if save then
    local ok,written=pcall(love.filesystem.write,PREF,id)
    if not ok or not written then return false,L("Não foi possível salvar o tema.") end
  end
  local colors,style=th.colors,th.style
  if style and style.layout=="ubuntu" then colors,style=require("ui.ubuntu_palette").resolve(colors,style,T.parse_hex) end
  T.apply_palette(colors, th.buttons, style)
  require("ui.gfx").build_background()
  local changed = M.current ~= id
  M.current = id
  if save then
    -- conquista "Repaginado": o usuario trocou de tema
    if changed and rawget(_G, "App") then pcall(function() require("core.achievements").unlock("theme_change") end) end
  end
  return true
end

--- na abertura: aplica o ultimo tema escolhido; se falhar, volta ao padrao
--- Devolve uma mensagem de aviso (ou nil)
function M.init()
  M.scan()
  local ok, saved = pcall(love.filesystem.read, PREF)
  saved = ok and saved and U.trim(saved) or (M.by_id[M.FIRST] and M.FIRST or M.DEFAULT)
  if saved == "" then saved = M.by_id[M.FIRST] and M.FIRST or M.DEFAULT end
  -- migracao: tema salvo com o id antigo (ex.: xbox -> neongrid) e regravado com o novo
  if M.ALIASES[saved] then
    U.log("tema: id antigo", saved, "migrado para", resolve(saved))
    saved = resolve(saved)
    pcall(love.filesystem.write, PREF, saved)
  end
  if saved ~= M.DEFAULT then
    local applied = M.apply(saved, false)
    if applied then return nil end
    U.log("tema salvo indisponivel:", saved)
    -- Preserve the preference until the optional theme is installed.
    M.apply(M.DEFAULT, false)
    return L("Tema indisponível. Usando Rebel Edition.")
  end
  if not M.apply(M.DEFAULT, false) then
    -- sem o theme.json padrao: continua com as cores embutidas em ui/theme.lua
    M.current = M.DEFAULT
  end
  return nil
end

return M
