-- =============================================================================
--  Identificacao do sistema operacional do console (somente leitura)
--  Nunca decide por uma informacao isolada: soma evidencias e informa o nivel
--  de confianca. So "alta" (2+ evidencias independentes) conta como confirmado.
--    dArkOSRE / dArkOS / ArkOS: /usr/share/plymouth/themes/text.plymouth (title=...)
--        + /home/ark/.config/.VERSION + /etc/emulationstation/themes -> /roms/themes
--    AmberELEC / ROCKNIX / JELOS / KNULLI / Batocera: /etc/os-release (NAME/ID)
--        + pastas e arquivos proprios de cada sistema
--  R36SBR_ROOTFS (so testes) prefixa todos os caminhos.
-- =============================================================================
local L = require("lib.i18n").L
local U = require("lib.util")

local D = {}
local R = os.getenv("R36SBR_ROOTFS") or ""

D.NAMES = { darkosre = "dArkOSRE", darkos = "dArkOS", arkos = "ArkOS", amberelec = "AmberELEC",
  rocknix = "ROCKNIX", knulli = "KNULLI", jelos = "JELOS", batocera = "Batocera", archr = "ArchR" }
D.ORDER = { "darkosre", "darkos", "arkos", "archr", "amberelec", "rocknix", "knulli", "jelos", "batocera" }

local function read(p, n)
  local f = io.open(R .. p, "r")
  if not f then return nil end
  local s = f:read(n or "*a")
  f:close()
  return s
end
local function exists(p) return U.exec_ok("test -e " .. U.shq(R .. p)) end
local function is_dir(p) return U.exec_ok("test -d " .. U.shq(R .. p)) end
local function link_target(p)
  local t = U.capture("readlink " .. U.shq(R .. p) .. " 2>/dev/null") or ""
  return U.trim(t)
end

local function os_release(reader)
  local t = {}
  for line in (reader("/etc/os-release") or ""):gmatch("[^\n]+") do
    local k, v = line:match("^([%w_]+)=(.*)$")
    if k then t[k] = (v:gsub('^"(.*)"$', "%1")) end
  end
  return t
end

--- Devolve { id, name, version, confidence = "alta"|"media"|"baixa"|nil,
---           confirmed = bool, evidence = { textos } }
function D.detect(probe)
  -- Injectable read-only probes for synthetic firmware fixtures.
  probe=probe or {}
  local read=probe.read or read
  local exists=probe.exists or exists
  local link_target=probe.link_target or link_target
  local ev = {}
  local scores = {}
  local versions = {}
  local function add(id, pts, why)
    scores[id] = (scores[id] or 0) + pts
    ev[id] = ev[id] or {}
    ev[id][#ev[id] + 1] = why
  end

  -- familia ArkOS: titulo de boot gravado pelo proprio sistema
  local title = (read("/usr/share/plymouth/themes/text.plymouth") or ""):match("title=([^\n]*)")
  local ark_ver = U.trim(read("/home/ark/.config/.VERSION") or "")
  local fam,variant
  if title then
    local tl = U.trim(title):lower()
    if tl:match("^darkosre") then fam = "darkosre"
    elseif tl:match("^darkos") then
      fam = "darkos"
      if tl:match("^darkosen") or tl:match("^darkos%s+enhanced") then variant="dArkOSen" end
    elseif tl:match("^arkos") then fam = "arkos"
    elseif tl:match("^archr%f[%W]") or tl=="archr" then fam="archr" end
    if fam then
      add(fam, 2, L("título do sistema: ") .. U.trim(title))
      versions[fam] = title:match("%(([^%)]+)%)") or title:match("(%d%d+[%d%.]*)")
    end
  end
  if fam and fam~="archr" then
    if ark_ver ~= "" then add(fam, 1, L("versão em /home/ark/.config/.VERSION: ") .. ark_ver); versions[fam] = versions[fam] or ark_ver end
    local lt = link_target("/etc/emulationstation/themes")
    if lt:match("/roms/themes") then add(fam, 1, L("temas do EmulationStation apontam para /roms/themes")) end
  end

  -- sistemas baseados em os-release
  local osr = os_release(read)
  local name = ((osr.NAME or "") .. " " .. (osr.ID or "")):lower()
  local function osr_match(id, pat, extra_paths)
    if name:find(pat) then
      add(id, 2, "/etc/os-release: " .. (osr.PRETTY_NAME or osr.NAME or id))
      versions[id] = osr.VERSION_ID or osr.VERSION
      for _, p in ipairs(extra_paths or {}) do
        if exists(p) then add(id, 1, L("encontrado ") .. p) break end
      end
    end
  end
  -- Explicit branding only; generic Arch Linux is not ArchR.
  local osid=(osr.ID or ""):lower()
  local osname=U.trim(osr.NAME or ""):lower()
  -- Explicit Ark-family branding also works without a Plymouth title.
  local ark_ids={arkos="arkos",darkos="darkos",darkosre="darkosre",darkosen="darkos"}
  local branded=ark_ids[osid] or ark_ids[osname]
  if branded then
    add(branded,2,"/etc/os-release: "..(osr.PRETTY_NAME or osr.NAME or branded))
    versions[branded]=osr.VERSION_ID or osr.VERSION or versions[branded]
    if branded=="darkos" and (osid=="darkosen" or osname=="darkosen") then variant="dArkOSen" end
    if fam~=branded and ark_ver~="" then add(branded,1,L("versão em /home/ark/.config/.VERSION: ")..ark_ver) end
  end
  if osid=="archr" or osname=="archr" then
    add("archr",2,"/etc/os-release: "..(osr.PRETTY_NAME or osr.NAME or "ArchR"))
    versions.archr=osr.VERSION_ID or osr.VERSION or versions.archr
  end
  osr_match("amberelec", "amberelec", { "/storage/.config/emulationstation", "/storage/roms" })
  osr_match("rocknix", "rocknix", { "/storage/.emulationstation", "/storage/roms" })
  osr_match("jelos", "jelos", { "/storage/.config/emulationstation", "/storage/roms" })
  osr_match("knulli", "knulli", { "/userdata/themes", "/userdata/roms" })
  if not name:find("knulli") then
    osr_match("batocera", "batocera", { "/usr/share/batocera/batocera.version", "/userdata/roms" })
  end
  local bv = U.trim(read("/usr/share/batocera/batocera.version") or "")
  if bv ~= "" and not scores.knulli then add("batocera", 1, L("batocera.version: ") .. bv); versions.batocera = versions.batocera or bv end

  -- melhor resultado
  local best, bs = nil, 0
  for _, id in ipairs(D.ORDER) do
    if (scores[id] or 0) > bs then best, bs = id, scores[id] end
  end
  if not best then return { confidence = nil, confirmed = false, evidence = {} } end
  local conf = bs >= 3 and "alta" or (bs == 2 and "media" or "baixa")
  -- Conflicting independently branded systems cannot be confirmed by score alone.
  for id,score in pairs(scores) do
    if id~=best and score>=2 then conf="baixa";break end
  end
  return { id = best, name = (best=="darkos" and variant) or D.NAMES[best], version = versions[best], confidence = conf,
    confirmed = conf == "alta", evidence = ev[best] or {} }
end

--- pasta de temas do EmulationStation para um sistema, so se existir de fato
function D.themes_dir(id, catalog_dir)
  local dir = catalog_dir
  if not dir then return nil, L("pasta de temas não definida para este sistema") end
  if not is_dir(dir) then return nil, L("a pasta ") .. dir .. L(" não existe neste console") end
  return R .. dir
end

--- tema em uso no EmulationStation (ThemeSet do es_settings.cfg), se encontrado
function D.active_theme()
  for _, p in ipairs({ "/home/ark/.emulationstation/es_settings.cfg", "/storage/.config/emulationstation/es_settings.cfg",
      "/storage/.emulationstation/es_settings.cfg", "/userdata/system/configs/emulationstation/es_settings.cfg" }) do
    local s = read(p)
    if s then
      local v = s:match('name="ThemeSet"%s+value="([^"]*)"')
      if v then return v end
    end
  end
  return nil
end

return D
