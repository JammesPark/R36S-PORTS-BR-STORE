-- =============================================================================
--  Instalacao de tema do EmulationStation (thread)
--  baixar -> conferir ZIP -> conferir entradas (ZIP Slip, links) -> espaco ->
--  extrair em pasta temporaria -> validar theme.xml -> backup da pasta antiga
--  (se existir) -> mover para a pasta de temas. Nenhum script e executado.
-- =============================================================================
require("love.timer")
local job = ...
require("love.filesystem")
local I18N = require("lib.i18n")
I18N.set(job.lang or "pt-BR")
local L = I18N.L
local OUT = love.thread.getChannel(job.out)
local IN = love.thread.getChannel(job.inn)

local function shq(s) return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'" end
local function sh(cmd) local r = os.execute(cmd); return r == 0 or r == true end
local function capture(cmd)
  local h = io.popen(cmd)
  if not h then return "" end
  local s = h:read("*a") or ""
  h:close()
  return s
end
local function fsize(p)
  local f = io.open(p, "rb")
  if not f then return 0 end
  local s = f:seek("end")
  f:close()
  return s or 0
end
local function fail(msg) OUT:push({ t = "error", msg = msg }); error("__stop__", 0) end

local W = job.tmp_dir .. "/estheme_job"
local ZIP = W .. "/theme.zip"
local STAGE = W .. "/stage"

local function run()
  if type(job.folder)~="string" or not job.folder:match("^[%w%._%-]+$") or job.folder=="." or job.folder==".." then fail(L("Nome de pasta do tema inválido.")) end
  if not sh("test -d " .. shq(job.dest)) then fail(L("A pasta de temas ") .. job.dest .. L(" não existe.")) end
  local function target_ok()
    local real=capture("readlink -f -- "..shq(job.dest).." 2>/dev/null"):gsub("%s+$","")
    return real~="" and real==job.expected_root and not sh("test -L "..shq(job.dest.."/"..job.folder))
      and not (job.expected_existing==false and sh("test -e "..shq(job.dest.."/"..job.folder)))
  end
  if not target_ok() then fail(L("O caminho do tema mudou: nada foi apagado.")) end
  local dst=job.dest.."/"..job.folder
  if sh("test -L "..shq(dst)) or sh("test -L "..shq(W)) then fail(L("Pasta do tema ou temporária é um link.")) end
  if not sh("rm -rf " .. shq(W) .. " && mkdir -p " .. shq(STAGE)) then fail(L("Não foi possível criar a pasta temporária.")) end

  -- 1) download para a pasta temporaria
  OUT:push({ t = "phase", phase = "download", total = job.size > 0 and job.size or nil })
  local rcf, pidf = W .. "/dl.rc", W .. "/dl.pid"
  sh("( sh " .. shq(job.fetch_sh) .. " get " .. shq(job.url) .. " " .. shq(ZIP) .. " " .. shq(pidf) .. " "
    .. shq(rcf) .. " 0 >/dev/null 2>&1 & )")
  local total = job.size > 0 and job.size or nil
  while true do
    local rc = io.open(rcf, "r")
    if rc then
      local code = tonumber((rc:read("*a") or ""):match("%d+") or "1")
      rc:close()
      if code == 143 or code == 137 then OUT:push({ t = "cancelled" }); error("__stop__", 0) end
      if code ~= 0 then fail(L("Falha no download do tema (código ") .. code .. L("). Verifique o Wi-Fi.")) end
      break
    end
    if IN:pop() == "cancel" then
      local p = io.open(pidf, "r")
      local pid = p and (p:read("*a") or ""):match("%d+")
      if p then p:close() end
      if pid then sh("kill " .. pid .. " 2>/dev/null") end
      love.timer.sleep(0.3)
      OUT:push({ t = "cancelled" })
      error("__stop__", 0)
    end
    OUT:push({ t = "progress", done = fsize(ZIP), total = total })
    love.timer.sleep(0.25)
  end
  local got = fsize(ZIP)
  OUT:push({ t = "progress", done = got, total = total })

  -- 2) arquivo integro?
  OUT:push({ t = "phase", phase = "verify" })
  if got == 0 then fail(L("O arquivo baixado veio vazio.")) end
  if job.size > 0 and got ~= job.size then fail(L("Download incompleto: o tamanho não confere.")) end
  if job.sha256 ~= "" then
    local sum = capture("sha256sum " .. shq(ZIP) .. " 2>/dev/null"):match("^(%x+)")
    if not sum or sum:lower() ~= job.sha256 then fail(L("O arquivo baixado não confere (sha256).")) end
  end
  local F=require("core.updater.formats")
  if F.detect_magic(ZIP)~="zip" then fail(L("O arquivo baixado não é um ZIP válido.")) end
  local tool={kind="unzip",bin="unzip"}
  if not sh("unzip -Z1 "..shq(ZIP).." >/dev/null 2>&1 && unzip -Zl "..shq(ZIP).." >/dev/null 2>&1") then
    tool=F.detect_tools({bundled=job.bundled,env=os.getenv("PORTSSTORE_OFFICIAL_7Z")}).zip
    if not tool or tool.kind~="7z" then fail(L("O comando unzip não está disponível no sistema.")) end
  end
  if not F.test(tool,ZIP) then fail(L("O ZIP está corrompido (teste de integridade falhou).")) end
  local entries=F.list(tool,ZIP)
  if not entries or #entries==0 then fail(L("O ZIP está vazio.")) end
  local tops,unc,xml={},0,false
  for _,e in ipairs(entries) do
    local name=e.path
    if e.link then fail(L("O ZIP contém links simbólicos. Instalação recusada.")) end
    if name=="" or name:sub(1,1)=="/" or name:find("\\",1,true) or name:find("%c") or name:match("^%a:")
        or ("/"..name.."/"):find("/../",1,true) then
      fail(L("O ZIP tem um caminho inseguro (")..name..L("). Instalação recusada."))
    end
    if not e.dir and (name=="theme.xml" or name:match("/theme%.xml$")) then xml=true end
    tops[name:match("^([^/]+)") or name]=true
    unc=unc+(e.size or 0)
  end
  if not xml then fail(L("O pacote não tem theme.xml: não parece um tema do EmulationStation.")) end
  if job.archive then
    if not target_ok() or not sh("mv -n "..shq(ZIP).." "..shq(dst).." && test ! -e "..shq(ZIP)) then
      fail(L("O caminho do tema mudou: nada foi apagado."))
    end
    sh("rm -rf "..shq(W))
    OUT:push({t="done",archive=dst})
    return
  end

  local avail = tonumber(capture("df -Pk " .. shq(job.dest) .. " 2>/dev/null | tail -n 1"):match("^%S+%s+%d+%s+%d+%s+(%d+)") or "0") * 1024
  if avail > 0 and avail < unc + job.margin then
    fail(string.format(L("Espaço insuficiente: o tema precisa de %.0f MB livres."), (unc + job.margin) / 1048576))
  end

  -- 5) extrair na pasta temporaria
  OUT:push({ t = "phase", phase = "extract" })
  if not F.extract(tool,ZIP,STAGE) then fail(L("Falha ao extrair o tema (arquivo corrompido ou cartão cheio).")) end
  local count = 0
  for _ in pairs(tops) do count = count + 1 end
  local root = STAGE
  if count == 1 then
    local only = next(tops)
    if sh("test -d " .. shq(STAGE .. "/" .. only)) then root = STAGE .. "/" .. only end
  end
  -- links criados de alguma forma? recusa
  if capture("find " .. shq(STAGE) .. " -type l 2>/dev/null | head -n 1"):match("%S") then
    fail(L("O tema contém links simbólicos. Instalação recusada."))
  end
  -- estrutura: theme.xml na raiz ou em pastas de sistema (1 nivel)
  local has_xml = sh("test -f " .. shq(root .. "/theme.xml"))
    or capture("find " .. shq(root) .. " -mindepth 2 -maxdepth 2 -name theme.xml 2>/dev/null | head -n 1"):match("%S")
  if not has_xml then fail(L("O pacote não tem theme.xml: não parece um tema do EmulationStation.")) end

  -- 6) instalar (backup da pasta existente, troca por renomeacao)
  if not target_ok() then fail(L("O caminho do tema mudou: nada foi apagado.")) end
  OUT:push({ t = "phase", phase = "install" })
  local dst = job.dest .. "/" .. job.folder
  local backup
  if sh("test -L "..shq(dst)) then fail(L("A pasta do tema é um link.")) end
  if sh("test -e " .. shq(dst)) then
    -- Preserve user-created wallpaper slots only, when both themes use the same layout.
    local oldbg,newbg=dst.."/_inc/background",root.."/_inc/background"
    if sh("test -d "..shq(oldbg).." -a -d "..shq(newbg).." && test ! -L "..shq(dst.."/_inc").." && test ! -L "..shq(oldbg).." && test ! -L "..shq(newbg)) then
      for n=2,20 do
        for _,ext in ipairs({"png","mp4"}) do
          local file="bg_"..n.."."..ext
          local src,target=oldbg.."/"..file,newbg.."/"..file
          if sh("test -f "..shq(src).." && test ! -L "..shq(src)) then
            if not sh("cp -p "..shq(src).." "..shq(target)) then fail(L("Não foi possível preservar o papel de parede. Nada foi alterado.")) end
          end
        end
      end
    end
    if sh("test -L "..shq(job.tmp_dir.."/estheme_backups")) or not sh("mkdir -p " .. shq(job.tmp_dir .. "/estheme_backups")) then fail(L("Não foi possível fazer o backup do tema existente.")) end
    local base=job.tmp_dir .. "/estheme_backups/" .. job.folder .. "-" .. os.date("%Y%m%d%H%M%S")
    backup=base
    local n=0
    while sh("test -e "..shq(backup).." || test -L "..shq(backup)) do n=n+1;backup=base.."-"..n end
    if not sh("mv " .. shq(dst) .. " " .. shq(backup)) then fail(L("Não foi possível fazer o backup do tema existente.")) end
  end
  if not sh("mv " .. shq(root) .. " " .. shq(dst)) then
    -- outra particao: copia
    if not sh("cp -a " .. shq(root) .. " " .. shq(dst)) then
      sh("rm -rf " .. shq(dst))
      if backup then sh("mv " .. shq(backup) .. " " .. shq(dst)) end
      fail(L("Não foi possível copiar o tema para ") .. job.dest .. L(". Nada foi alterado."))
    end
  end
  -- confirma a instalacao: o tema precisa estar no destino com o theme.xml
  local placed = sh("test -f " .. shq(dst .. "/theme.xml"))
    or capture("find " .. shq(dst) .. " -mindepth 2 -maxdepth 2 -name theme.xml 2>/dev/null | head -n 1"):match("%S")
  if not placed then
    sh("rm -rf " .. shq(dst))
    if backup then sh("mv " .. shq(backup) .. " " .. shq(dst)) end
    fail(L("O tema não ficou completo no destino. A versão anterior (se havia) foi restaurada."))
  end
  local mk = io.open(dst .. "/.r36sbr_theme", "w")
  if mk then mk:write(job.id .. "\n"); mk:close() end
  sh("rm -rf " .. shq(W))
  OUT:push({ t = "done", backup = backup })
end

local ok, err = pcall(run)
if not ok and err ~= "__stop__" then OUT:push({ t = "error", msg = L("Erro interno: ") .. tostring(err) }) end
if not ok and not sh("test -L "..shq(W)) then sh("rm -rf " .. shq(W)) end
