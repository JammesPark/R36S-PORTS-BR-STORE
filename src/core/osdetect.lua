-- =============================================================================
--  Identificacao do sistema operacional do console (somente leitura)
--  Nunca decide por uma informacao isolada: soma evidencias e informa o nivel
--  de confianca. So "alta" (2+ evidencias independentes) conta como confirmado.
--    dArkOSRE / dArkOS / ArkOS: /usr/share/plymouth/themes/text.plymouth (title=...)
--        + /home/ark/.config/.VERSION + /etc/emulationstation/themes -> /roms/themes
--    AmberELEC / ROCKNIX / JELOS / KNULLI / Batocera: /etc/os-release (NAME/ID)
--        + pastas e arquivos proprios de cada sistema
--  PORTSSTORE_OFFICIAL_ROOTFS (so testes) prefixa todos os caminhos.
-- =============================================================================
local L = require("lib.i18n").L
local U = require("lib.util")

local D = {}
local R = os.getenv("PORTSSTORE_OFFICIAL_ROOTFS") or ""

local F=require("core.firmware")
local registry=F.registry()
D.NAMES,D.ORDER={},registry.order
for id,v in pairs(registry.ids) do D.NAMES[id]=v.name end
function D.family(id) return registry.ids[id] and registry.ids[id].family end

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

local function os_release()
  local t = {}
  for line in (read("/etc/os-release") or ""):gmatch("[^\n]+") do
    local k, v = line:match("^([%w_]+)=(.*)$")
    if k then t[k] = (v:gsub('^"(.*)"$', "%1")) end
  end
  return t
end

--- Devolve { id, name, version, confidence = "alta"|"media"|"baixa"|nil,
---           confirmed = bool, evidence = { textos } }
function D.detect()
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
  local fam
  if title then
    local label=U.trim(title):gsub("%s*%b()$",""):gsub("%s+%d.*$","")
    fam=F.select(registry,nil,label,nil)
    if fam then
      add(fam, 2, L("título do sistema: ") .. U.trim(title))
      versions[fam] = title:match("%(([^%)]+)%)") or title:match("(%d%d+[%d%.]*)")
    end
  end
  if fam and D.family(fam)=="arkos" then
    if ark_ver ~= "" then add(fam, 1, L("versão em /home/ark/.config/.VERSION: ") .. ark_ver); versions[fam] = versions[fam] or ark_ver end
    local lt = link_target("/etc/emulationstation/themes")
    if lt:match("/roms/themes") then add(fam, 1, L("temas do EmulationStation apontam para /roms/themes")) end
  end

  -- sistemas baseados em os-release
  local osr = os_release()
  local selected=F.select(registry,osr.ID,osr.NAME,nil)
  local hint=R=="" and F.select(registry,nil,nil,os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE")) or nil
  if selected then
    add(selected,2,"/etc/os-release: "..(osr.PRETTY_NAME or osr.NAME or selected))
    versions[selected]=osr.VERSION_ID or osr.VERSION
    if selected=="archr" and is_dir("/run/archr") then add(selected,1,"/run/archr") end
    if (selected=="rocknix" or selected=="amberelec" or selected=="jelos") and is_dir("/storage/roms") then add(selected,1,"/storage/roms") end
    if (selected=="knulli" or selected=="batocera") and is_dir("/userdata/roms") then add(selected,1,"/userdata/roms") end
  elseif hint then
    -- The launcher hint is not independent evidence of an OS release.
    add(hint,1,"identificação do launcher")
  end
  if selected and fam and selected~=fam then
    local generic,specific
    if F.refines(selected,fam) then generic,specific=selected,fam
    elseif F.refines(fam,selected) then generic,specific=fam,selected end
    if specific then
      scores[specific]=(scores[specific] or 0)+(scores[generic] or 0)
      scores[generic]=0
      ev[specific]=ev[specific] or {}
      for _,v in ipairs(ev[generic] or {}) do ev[specific][#ev[specific]+1]=v end
      versions[specific]=versions[specific] or versions[generic]
    end
  end
  local bv = U.trim(read("/usr/share/batocera/batocera.version") or "")
  if bv ~= "" and not selected and not scores.knulli then add("batocera", 1, L("batocera.version: ") .. bv); versions.batocera = versions.batocera or bv end

  -- melhor resultado
  local best, bs = nil, 0
  for _, id in ipairs(D.ORDER) do
    if (scores[id] or 0) > bs then best, bs = id, scores[id] end
  end
  if selected and (scores[selected] or 0)>0 and (not fam or D.family(selected)~=D.family(fam)) then best,bs=selected,scores[selected] end
  if not best then return { confidence = nil, confirmed = false, evidence = {} } end
  local conf = bs >= 3 and "alta" or (bs == 2 and "media" or "baixa")
  return { id = best, name = D.NAMES[best], version = versions[best], confidence = conf,
    confirmed = conf == "alta", evidence = ev[best] or {} }
end

-- Discover existing ES roots. Never create a guessed system directory, use
-- a firmware-only tree as a destination or trust a path supplied by a feed.
local ark={"/home/ark/.emulationstation/themes","/home/ark/.config/emulationstation/themes","/roms/themes","/roms2/themes"}
local storage={"/storage/.config/emulationstation/themes","/storage/.emulationstation/themes","/storage/roms/themes","/storage/roms2/themes"}
local userdata={"/userdata/themes","/userdata/system/configs/emulationstation/themes"}
local other={"/root/.emulationstation/themes","/etc/emulationstation/themes"}
local groups={batocera=userdata,knulli=userdata,rocknix=storage,amberelec=storage,emuelec=storage,jelos=storage,unofficialos=storage}
function D.theme_paths(id,catalog_dir)
  local paths,seen={},{}
  local function add(d)
    if not seen[d] then paths[#paths+1]=d;seen[d]=true end
  end
  local preferred=groups[id] or ark
  for _,d in ipairs(preferred) do if d==catalog_dir and preferred~=ark then add(d) end end
  for _,group in ipairs({preferred,ark,storage,userdata,other}) do
    for _,d in ipairs(group) do add(d) end
  end
  return paths
end

function D.themes_dir(id,catalog_dir)
  for _,d in ipairs(D.theme_paths(id,catalog_dir)) do
    if d~="/etc/emulationstation/themes" and is_dir(d) then
      local p=R..d
      local target=U.trim(U.capture("readlink -f -- "..U.shq(p).." 2>/dev/null") or "")
      if target:match("/themes$") and target:sub(1,5)~="/etc/" and target:sub(1,5)~="/usr/"
        and U.exec_ok("test -r "..U.shq(p).." && test -w "..U.shq(p).." && test -x "..U.shq(p)) then return p end
    end
  end
  return nil,L("A pasta de temas não pôde ser verificada.")
end

--- tema em uso no EmulationStation (ThemeSet do es_settings.cfg), se encontrado
function D.active_theme()
  local dirs={"/home/ark/.emulationstation","/home/ark/.config/emulationstation",
    "/storage/.config/emulationstation","/storage/.emulationstation","/userdata/system/configs/emulationstation","/root/.emulationstation"}
  if groups[os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE") or ""]==storage then
    dirs={dirs[3],dirs[4],dirs[5]}
  end
  for _,dir in ipairs(dirs) do
    local s=read(dir.."/es_settings.cfg")
    if s and #s>0 then
      s=s:gsub("<!%-%-.-%-%->","")
      for tag in s:gmatch("<string%s[^>]*>") do
        if tag:match('%sname%s*=%s*"ThemeSet"') then return tag:match('%svalue%s*=%s*"([^"]+)"') end
      end
      return nil
    end
  end
end

return D
