-- =============================================================================
--  R36SPORTSBR STORE HUB - thread de instalacao
--  Roda fora da thread principal para nao travar a interface.
--  Etapas: espaco -> download -> verificacao -> extracao (pasta temporaria)
--          -> analise da estrutura -> confirmacao de sobrescrita -> instalacao
--  Comunicacao: canal de saida (mensagens para a interface) e canal de entrada
--  (cancelar / resposta da confirmacao).
-- =============================================================================
require("love.timer")

local job = ...
require("love.filesystem")
local I18N = require("lib.i18n")
I18N.set(job.lang or "pt-BR")
local L = I18N.L
local OUT = love.thread.getChannel(job.out_channel)
local IN = love.thread.getChannel(job.in_channel)

local function shq(s) return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'" end
local function ok(r) return r == 0 or r == true end
local function sh(cmd) return ok(os.execute(cmd)) end
local function capture(cmd)
  local h = io.popen(cmd)
  if not h then return "" end
  local s = h:read("*a") or ""
  h:close()
  return s
end
local function log(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end
  print("[install] " .. require("lib.log_privacy").text(table.concat(t, " ")))
  io.stdout:flush()
end
local function send(msg) OUT:push(msg) end
local function fsize(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local s = f:seek("end")
  f:close()
  return s
end
local function read_all(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local WORK = job.tmp_dir .. "/job_" .. job.slug
-- Fixed, per-card recovery directory; never removed by ordinary job cleanup.
local TX = job.tmp_dir .. "/install_transaction"
local Tx=require("core.install_transaction")
local Recovery=require("core.port_download_recovery")
local recovered_download=false
local ZIP = WORK .. "/download.zip"
local PART = ZIP .. ".part"
local STAGE = WORK .. "/stage"
local PIDF = WORK .. "/dl.pid"
local RCF = WORK .. "/dl.rc"
local SUPF = WORK .. "/dl.supervisor"
local CONTROL, FINAL, WORKER
local preserve_download=false
local cache_ready=false
local CACHE=WORK.."/retry.json"
local Workspace=require("core.download_workspace")
local matching_pid=Workspace.pid
local function active_fetch()
  return matching_pid(SUPF, RCF) or (CONTROL and matching_pid(CONTROL.."/started",RCF)) or (WORKER and matching_pid(WORKER, PART)) or matching_pid(PIDF, PART)
end
local function stop_fetch()
  if CONTROL then local f=io.open(SUPF..".cancel","w");if f then f:close() end end
  local signalled=false
  local worker=WORKER and matching_pid(WORKER, PART)
  local supervisor=matching_pid(SUPF, RCF) or (CONTROL and matching_pid(CONTROL.."/started",RCF))
  local child=matching_pid(PIDF, PART)
  for _,pid in pairs({worker=worker,supervisor=supervisor,child=child}) do
    if sh("kill -TERM " .. pid .. " 2>/dev/null") then signalled=true end
  end
  for _ = 1, 50 do
    if not active_fetch() then return true,signalled end
    love.timer.sleep(0.1)
  end
  return not active_fetch(),signalled
end

local cancelled = false
local extract_7z
local function check_cancel()
  local m = IN:pop()
  while m do
    if m.t == "cancel" then cancelled = true end
    m = IN:pop()
  end
  return cancelled
end

local Layout=require("core.storage_layout")
local function destination_ok()
  if job.mode=="extract" then return true end
  if job.storage_layout then
    local d=job.storage_layout
    return d.real==job.ports_real and d.scripts==job.scripts_dir and Layout.matches(d)
      and capture("readlink -f "..shq(job.ports_dir).." 2>/dev/null"):gsub("%s+$","")==d.real
  end
  local paths=require("core.ports_paths")
  local root=paths.root(job.ports_dir)
  if not root or not job.ports_device or paths.canonical_card(job.ports_real)~=paths.card(job.ports_dir) then return false end
  local real=capture("readlink -f " .. shq(root) .. " 2>/dev/null"):gsub("%s+$","")
  local df=capture("df -Pk " .. shq(root) .. " 2>/dev/null | tail -n 1")
  local dev,mount=df:match("^(%S+)%s+%d+%s+%d+%s+%d+%s+%S+%s+(%S+)")
  if not mount or mount=="/" then return false end
  if real~=job.ports_root_real or dev~=job.ports_device or job.ports_real~=real.."/ports" then return false end
  if sh("test -L " .. shq(job.ports_dir)) then return false end
  if sh("test -d " .. shq(job.ports_dir)) then
    local pdev=capture("df -Pk " .. shq(job.ports_dir) .. " 2>/dev/null | tail -n 1"):match("^(%S+)")
    if pdev~=dev then return false end
  end
  return true
end
local function safe_workspace()
  if not Tx.valid_name(job.slug) then return false end
  if job.mode=="extract" then return not sh("test -L "..shq(job.tmp_dir).." -o -L "..shq(WORK)) end
  if not destination_ok() or job.tmp_dir~=(job.ports_dir:match("^(.*)/[^/]+$") or "").."/.r36sportsbrstore_tmp" then return false end
  if sh("test -L "..shq(job.tmp_dir).." -o -L "..shq(WORK)) then return false end
  if not sh("test -e "..shq(job.tmp_dir)) then return true end
  local real=capture("readlink -f "..shq(job.tmp_dir).." 2>/dev/null"):gsub("%s+$","")
  local dev=capture("df -Pk "..shq(job.tmp_dir).." 2>/dev/null | tail -n 1"):match("^(%S+)")
  local mounts=read_all("/proc/mounts")
  return mounts and real==job.ports_root_real.."/.r36sportsbrstore_tmp"
    and dev==job.ports_device and not require("core.install_safety").mounted_under(job.tmp_dir,mounts)
end
local function cleanup()
  if preserve_download or active_fetch() or Workspace.busy(WORK) then
    log("workspace: active writer",WORK);return false,"busy"
  end
  if not safe_workspace() or not destination_ok() then
    log("workspace: path or device validation failed",WORK);return false,"no_write"
  end
  if CONTROL then sh("rm -rf -- " .. shq(CONTROL)); CONTROL=nil end
  if not sh("rm -rf " .. shq(WORK) .. " 2>/dev/null") then
    log("workspace: cleanup failed",WORK);return false,"no_write"
  end
  return true
end

-- Cache only complete archives. Bind the cache to this exact catalog URL
-- and checksum metadata, and verify its actual bytes again on every retry.
local function digest(path)
  local h=capture("sha256sum "..shq(path).." 2>/dev/null"):match("^(%x+)")
  return h and #h==64 and h:lower() or nil
end
local function identity()
  return capture("printf '%s' "..shq(require("lib.json").encode({job.url or "",job.sha256 or "",job.md5 or "",tonumber(job.expected_size) or 0}))..
    " | sha256sum"):match("^(%x+)")
end
local function regular(path)
  return sh("test -f "..shq(path).." -a ! -L "..shq(path))
end
local function cache_safe()
  return job.mode=="port" and not job.local_file and safe_workspace() and destination_ok()
    and not active_fetch() and not Workspace.busy(WORK)
end
local function cached()
  if not cache_safe() or not regular(ZIP) or not regular(CACHE) then return nil end
  local ok,rec=pcall(require("lib.json").decode,read_all(CACHE) or "")
  if not ok or type(rec)~="table" then return nil end
  local key=identity()
  if not key or rec.key~=key or type(rec.size)~="number" or rec.size<=0 or rec.size~=fsize(ZIP) then return nil end
  local h=digest(ZIP)
  if not h or h~=rec.sha256 then return nil end
  return rec
end
local function retain_cache()
  if not cache_ready or not cache_safe() or not regular(ZIP) then return false end
  local key,h,size=identity(),digest(ZIP),fsize(ZIP)
  if not key or not h or not size or size<=0 then return false end
  local tmp=CACHE..".tmp"
  if sh("test -e "..shq(tmp).." -o -L "..shq(tmp)) then return false end
  local f=io.open(tmp,"wb")
  if not f then return false end
  local wrote=f:write(require("lib.json").encode({key=key,sha256=h,size=size}))
  local closed=f:close()
  if not wrote or not closed or not os.rename(tmp,CACHE) then os.remove(tmp);return false end
  if CONTROL then sh("rm -rf -- "..shq(CONTROL));CONTROL=nil end
  sh("rm -rf -- "..shq(STAGE))
  log("pacote preservado para nova tentativa:",size,"bytes")
  return true
end
local retryable_error={no_space=true,no_write=true,install_failed=true,no_ports_dir=true,no_extractor=true,no_unzip=true,internal=true}
local function fail(code, detail)
  log("ERRO", code, detail or "")
  if not (retryable_error[code] and retain_cache()) then cleanup() end
  send({ t = "error", code = code, detail = detail or "" })
end

local function cancel_done()
  log("cancelado pelo usuario")
  cleanup()
  send({ t = "cancelled" })
end

local function free_bytes(path)
  local out = capture("df -Pk " .. shq(path) .. " 2>/dev/null | tail -n 1")
  local avail = out:match("^%S+%s+%d+%s+%d+%s+(%d+)")
  return avail and tonumber(avail) * 1024 or nil
end

local function lower(s) return (s or ""):lower() end

-- ---------------------------------------------------------------------------
-- Extrator para RAR e 7z. Prefere o 7-Zip incluso (bin/7zzs, aarch64 estatico),
-- copiado para /tmp porque o cartao pode nao permitir executar binarios.
local function find_7z()
  local cands = {}
  if job.sevenzip and job.sevenzip ~= "" then cands[#cands + 1] = job.sevenzip end
  local tmpbin = "/tmp/r36sportsbrstore-7zzs"
  if job.bundled_7z and sh("test -f " .. shq(job.bundled_7z)) then
    sh("cp -f " .. shq(job.bundled_7z) .. " " .. shq(tmpbin) .. " 2>/dev/null && chmod 755 " .. shq(tmpbin))
    cands[#cands + 1] = tmpbin
  end
  for _, n in ipairs({ "7zz", "7zzs", "7z", "7za" }) do
    local pth = capture("command -v " .. n .. " 2>/dev/null"):match("^(%S+)")
    if pth then cands[#cands + 1] = pth end
  end
  for _, c in ipairs(cands) do
    if sh(shq(c) .. " i >/dev/null 2>&1") then return c end
  end
  return nil
end

-- senha que abriu o arquivo (nil = sem senha). Nunca vai para o log.
local PWD = nil
local TARF = ""   -- opcao de compressao do tar ("", "z", "J" ou "j")
-- O helper recebe a senha em /dev/shm por arquivo privado 0600, le e apaga
-- imediatamente; o 7-Zip recebe '-p' interativamente via terminal PTY.
-- Nunca passar senha nos argumentos do processo ou nos logs.
local function open_7z(exe, action, args, pw)
  local cmd, secret
  if pw then
    if type(job.secure_7z) ~= "string" or not sh("test -f " .. shq(job.secure_7z))
        or not sh("command -v python3 >/dev/null 2>&1") then
      return nil
    end
    secret = capture("mktemp /dev/shm/r36sbr-password.XXXXXX 2>/dev/null"):match("^(%S+)")
      or capture("mktemp /tmp/r36sbr-password.XXXXXX 2>/dev/null"):match("^(%S+)")
    if not secret then return nil end
    local sf = io.open(secret, "wb")
    if not sf then os.remove(secret); return nil end
    sf:write(pw, "\n")
    sf:close()
    cmd = "python3 " .. shq(job.secure_7z) .. " " .. shq(secret)
      .. " " .. shq(exe) .. " " .. action .. " " .. args
  else
    cmd = shq(exe) .. " " .. action .. " -p- " .. args
  end
  local h = io.popen(cmd .. " 2>&1; echo __PHX:$?")
  if not h then
    if secret then os.remove(secret) end
    return nil
  end
  return h, function() if secret then os.remove(secret) end end
end
local function call_7z(exe, action, args, pw)
  local h, done = open_7z(exe, action, args, pw)
  if not h then return "__PHX:127" end
  local out=h:read("*a") or ""
  h:close()
  done()
  return out
end

extract_7z = function(fmt)
  local X = find_7z()
  local unrar = (not X and fmt == "rar") and capture("command -v unrar 2>/dev/null"):match("^(%S+)") or nil
  if not X and not unrar then fail("no_extractor", fmt:upper()); return false end

  local entries, unpacked = 0, 0
  if X then
    log("extrator:", X)
    -- lista tecnica: caminhos, tamanhos, pastas, criptografia
    local function lst(pw) return call_7z(X, "l", "-slt -ba " .. shq(ZIP), pw) end
    local listing = lst(nil)
    local lcode = tonumber(listing:match("__PHX:(%d+)")) or 2
    local pwlist = job.passwords or {}
    if lcode > 1 and (listing:find("Wrong password") or listing:find("Can not open encrypted")) then
      -- nomes tambem criptografados: so lista com a senha certa
      local found = false
      for i, pw in ipairs(pwlist) do
        local l2 = lst(pw)
        local c2 = tonumber(l2:match("__PHX:(%d+)")) or 2
        if c2 <= 1 and not l2:find("Wrong password") then
          PWD, listing, lcode, found = pw, l2, c2, true
          log("arquivo com senha: senha salva n." .. i .. " funcionou")
          break
        end
      end
      if not found then fail("encrypted"); return false end
    elseif listing:find("Encrypted = %+") then
      -- conteudo criptografado: testa a senha num arquivo pequeno do pacote
      local test, tsz
      for block in (listing .. "\n\n"):gmatch("(Path = .-)\n\n") do
        if block:find("\nEncrypted = %+") and not block:find("\nFolder = %+") then
          local sz = tonumber(block:match("\nSize = (%d+)")) or 0
          if not tsz or sz < tsz then test, tsz = block:match("^Path = ([^\n]*)"), sz end
        end
      end
      local found = false
      for i, pw in ipairs(pwlist) do
        local testout = call_7z(X, "t", "-bso0 -bse0 -bsp0 " .. shq(ZIP)
          .. (test and (" " .. shq(test)) or ""), pw)
        local code = tonumber(testout:match("__PHX:(%d+)")) or 2
        if code == 0 or code == 1 then
          PWD, found = pw, true
          log("arquivo com senha: senha salva n." .. i .. " funcionou")
          break
        end
      end
      if not found then fail("encrypted"); return false end
    end
    if lcode > 1 then fail("bad_zip", (listing:match("ERROR: ([^\n]+)") or ""):sub(1, 80)); return false end
    for block in (listing .. "\n\n"):gmatch("(Path = .-)\n\n") do
      local path = block:match("^Path = ([^\n]*)")
      if path and path ~= "" then
        entries = entries + 1
        path = path:gsub("\\", "/")
        if not Recovery.safe_relative(path) or block:find("\nSymbolic Link = ") or block:find("\nHard Link = ") then
          fail("unsafe_zip", path); return false
        end
        unpacked = unpacked + (tonumber(block:match("\nSize = (%d+)")) or 0)
      end
    end
  else
    log("extrator: unrar", unrar)
    local listing = capture(shq(unrar) .. " lb -p- " .. shq(ZIP) .. " 2>/dev/null")
    if listing == "" then
      -- O unrar exige senha em argumentos: nao permitir vazamento via ps.
      fail("no_extractor", "7-Zip/Python3 necessario para RAR com senha")
      return false
    end
    for line in listing:gmatch("[^\n]+") do
      entries = entries + 1
      if not Recovery.safe_relative(line) then fail("unsafe_zip", line); return false end
    end
  end
  if entries == 0 then fail("bad_zip"); return false end

  local avail = free_bytes(job.ports_dir)
  if avail and avail < unpacked + job.margin then
    fail("no_space", string.format("%d|%d", unpacked + job.margin, avail)); return false
  end

  send({ t = "phase", phase = "extract", total = entries })
  local h, cleanup_password
  if X then
    -- -mmt1 limita uso de RAM/CPU; senha via PTY protegido quando necessaria.
    h, cleanup_password = open_7z(X, "x", "-y -mmt1 -bb1 -bso1 -bse1 -bsp0 -o"
      .. shq(STAGE) .. " " .. shq(ZIP), PWD)
  else
    h = io.popen("cd " .. shq(STAGE) .. " && " .. shq(unrar)
      .. " x -o+ -y -p- " .. shq(ZIP) .. " 2>&1; echo __PHX:$?")
  end
  local count, code, lastpct, errl = 0, nil, -1, nil
  if h then
    for line in h:lines() do
      local c = line:match("^__PHX:(%d+)")
      if c then code = tonumber(c)
      else
        if line:match("^%- ") or line:match("^Extracting%s") or line:match("^Creating%s") then
          count = count + 1
        elseif not errl and (line:find("ERROR") or line:find("Error")) then
          errl = line
        end
        local pct = math.floor(count / entries * 100)
        if pct ~= lastpct then
          send({ t = "progress", phase = "extract", done = math.min(count, entries), total = entries })
          lastpct = pct
        end
        if count % 25 == 0 and check_cancel() then break end
      end
    end
    h:close()
  end
  if cleanup_password then cleanup_password() end
  if cancelled then cancel_done(); return false end
  -- Somente codigo 0 confirma extracao integral, inclusive downloads normais.
  if not Recovery.extracted(code) then
    if errl and (errl:find("[Ww]rong password") or errl:find("encrypted")) then fail("encrypted"); return false end
    if errl and errl:lower():find("space") then fail("no_space", ""); return false end
    if code == 8 then fail("no_memory"); return false end
    fail("bad_zip", (errl or (L("codigo ") .. tostring(code))):sub(1, 80)); return false
  end
  return true
end

-- ---------------------------------------------------------------------------
local function run()
  log("iniciando:", job.name, "->", job.ports_dir)

  -- 0) preparacao -----------------------------------------------------------
  send({ t = "phase", phase = "prepare" })
  -- Revalidar o dispositivo antes de criar ou gravar arquivos.
  if not destination_ok() then return fail("no_ports_dir",job.ports_dir) end
  if not safe_workspace() then return fail("no_write",job.tmp_dir) end
  -- Criar a pasta ports apenas no SD previamente validado pelo PortStorage.
  if not sh("test -d " .. shq(job.ports_dir)) then
    if job.ports_dir ~= "/roms/ports" and job.ports_dir ~= "/roms2/ports" then
      return fail("no_ports_dir", job.ports_dir)
    end
    if not sh("mkdir -p " .. shq(job.ports_dir)) then return fail("no_ports_dir", job.ports_dir) end
  end
  if not sh("test -w " .. shq(job.ports_dir)) then
    return fail("no_write", job.ports_dir)
  end
  if job.mode~="extract" then
    if sh("test -L "..shq(job.tmp_dir)) then return fail("no_write",job.tmp_dir) end
    if sh("test -e "..shq(TX).." -o -L "..shq(TX)) then
      -- Preserve recovery data across reboots. Never guess whether external
      -- modifications happened after an interrupted install.
      log("transacao pendente; pacote e dados de recuperacao preservados:",TX)
      send({t="error",code="install_failed",detail=TX})
      return
    end
  end
  local saved=cached()
  if saved then
    cache_ready=true
    if not sh("rm -rf -- "..shq(STAGE)) then return fail("no_write",STAGE) end
  else
    local clean, reason=cleanup()
    if not clean then return fail(reason or "no_write",WORK) end
  end
  if not sh("mkdir -p " .. shq(STAGE)) then
    return fail("no_write", job.tmp_dir)
  end

  local expected, got
  if saved then
    PART=ZIP
    got=saved.size
    expected=saved.size
    log("reutilizando pacote validado:",got,"bytes")
  elseif job.local_file then
    -- arquivo que ja esta no cartao (Gerenciador de arquivos): sem download
    PART = job.local_file
    got = fsize(PART) or 0
    log("arquivo local:", PART, got, "bytes")
  else

  -- tamanho esperado: o que o SERVIDOR informa vale mais que o do catalogo.
  -- Catalogos costumam trazer o tamanho arredondado (ex.: 1.6 GB em bytes) e
  -- isso fazia um download completo ser recusado como "incompleto".
  local catalog_size = tonumber(job.expected_size)
  if catalog_size and catalog_size <= 0 then catalog_size = nil end
  if check_cancel() then return cancel_done() end
  local h = capture("sh " .. shq(job.fetch_sh) .. " head " .. shq(job.url) .. " 2>/dev/null")
  local server_size = tonumber(h:match("(%d+)"))
  if server_size and server_size <= 0 then server_size = nil end
  if server_size and catalog_size and server_size ~= catalog_size then
    return fail("size_mismatch",server_size.."|"..catalog_size)
  end
  expected = server_size or catalog_size
  job.server_size = server_size

  -- 1) espaco para o ZIP ----------------------------------------------------
  local avail = free_bytes(job.ports_dir)
  if expected and avail and avail < expected + job.margin then
    return fail("no_space", string.format("%d|%d", expected + job.margin, avail))
  end
  if check_cancel() then return cancel_done() end

  -- 2) download (em segundo plano, com acompanhamento) ---------------------
  send({ t = "phase", phase = "download", total = expected })
  CONTROL=capture("umask 077; mktemp -d /tmp/r36s-port-download.XXXXXXXX"):match("^(/tmp/r36s%-port%-download%.[%w]+)%s*$")
  if not CONTROL or not Workspace.register(CONTROL,PART) then return fail("no_write","/tmp") end
  PIDF,RCF,SUPF,FINAL,WORKER=CONTROL.."/pid",CONTROL.."/rc",CONTROL.."/supervisor",CONTROL.."/final",CONTROL.."/worker"
  os.remove(PART); os.remove(RCF); os.remove(PIDF)
  local connections=1
  if job.mode=="port" and expected and expected>=32*1024*1024 then
    if job.download_engine=="turbo" then connections=4
    elseif job.download_engine=="auto" or job.download_engine=="accelerated" then connections=2 end
  end
  log("DOWNLOAD PERF: mode="..tostring(job.download_engine or "auto").." requested_connections="..connections)
  local wrapper=[[
printf '%s\n' "$$" > "$6" || exit 23
[ ! -f "$6.cancel" ] || exit 143
sh "$1" get "$2" "$3" "$4" "$5" 0 "$9" &
worker=$!
printf '%s\n' "$worker" > "$8" || { kill "$worker"; wait "$worker"; exit 23; }
trap 'kill -TERM "$worker" 2>/dev/null; wait "$worker"; exit 143' TERM INT
wait "$worker"
r=$?
printf '%s\n' "$r" > "$7.tmp" && mv "$7.tmp" "$7"
exit "$r"
]]
  if not sh("sh -c "..shq(wrapper).." r36s-port-download "..shq(job.fetch_sh).." "..shq(job.url).." "..shq(PART).." "..shq(PIDF).." "..shq(RCF).." "..shq(SUPF).." "..shq(FINAL).." "..shq(WORKER).." "..tostring(connections).." >"..shq(WORK.."/fetch.log").." 2>&1 & printf '%s\n' $! > "..shq(CONTROL.."/started")) then
    return fail("net_error", "could not launch download")
  end

  local last_push = -1
  local last_change = love.timer.getTime()
  local download_started=last_change
  local rc,full_since
  local function status()
    local a,b=Recovery.status(read_all(FINAL)),Recovery.status(read_all(RCF))
    if a~=nil and a~=0 then return a end
    if b~=nil and b~=0 then return b end
    return a or b
  end
  while true do
    love.timer.sleep(0.25)
    rc=status()
    if rc~=nil then break end
    if check_cancel() then
      if not stop_fetch() then preserve_download=true; return fail("net_error", "download process still active") end
      return cancel_done()
    end
    local now=love.timer.getTime()
    local done = fsize(PART) or 0
    if read_all(RCF..".aria2") then
      -- Segmented file length may include unwritten ranges; use actual reported bytes.
      local progress=read_all(RCF..".progress") or ""
      local count
      count=tonumber(progress)
      done=math.min(count or math.max(last_push,0),server_size or math.huge)
    end
    if done ~= last_push then
      send({ t = "progress", phase = "download", done = done, total = expected })
      last_push = done
      last_change = love.timer.getTime()
    end
    -- Aria2 writes only into .accel; the final PART exists only after promotion.
    -- Never treat preallocation or the displayed percentage as proof of completeness.
    local complete=job.mode=="port" and Recovery.complete(fsize(PART),expected)
    if complete then full_since=full_since or now else full_since=nil end
    local missing_worker=now-download_started>=5 and not active_fetch()
    local stalled=now-last_change>=360
    local full_stalled=full_since and now-full_since>=15
    if missing_worker or stalled or full_stalled then
      rc=status()
      if rc~=nil then break end
      if check_cancel() then
        if not stop_fetch() then preserve_download=true; return fail("net_error","download process still active") end
        return cancel_done()
      end
      if not complete then
        if not stop_fetch() then preserve_download=true; return fail("net_error","download process still active") end
        return fail("net_error",missing_worker and "download worker ended without completion" or "timeout")
      end
      local stopped,signalled=stop_fetch()
      if not stopped then preserve_download=true; return fail("net_error","download process still active") end
      if check_cancel() then return cancel_done() end
      rc=status()
      if rc==0 then break end
      if not Recovery.eligible(rc,signalled,fsize(PART),expected) then
        return fail("net_error",tostring(rc))
      end
      -- Rename the stopped transfer inside the same workspace. Unlike copying
      -- multi-GB ports, this needs no additional space or full SD write.
      local snapshot=WORK.."/recovered.part"
      if not safe_workspace() or not destination_ok() or active_fetch()
        or not sh("test -f "..shq(PART).." && test ! -L "..shq(PART).." && test ! -e "..shq(snapshot).." && test ! -L "..shq(snapshot))
        or not os.rename(PART,snapshot) or not Recovery.complete(fsize(snapshot),expected) then
        return fail("size_mismatch","")
      end
      PART=snapshot
      recovered_download=true
      log("fetch: missing completion; isolated archive for strict verification")
      break
    end
  end

  -- A completion event must not win a race against cancellation or a live writer.
  if check_cancel() then
    if not stop_fetch() then preserve_download=true; return fail("net_error","download process still active") end
    return cancel_done()
  end
  if rc and rc~=0 and active_fetch() and not stop_fetch() then preserve_download=true;return fail("net_error","download process still active") end
  if rc==0 then
    for _=1,20 do
      if not active_fetch() then break end
      love.timer.sleep(0.1)
    end
    if active_fetch() then preserve_download=true; return fail("net_error","download process still active") end
  end
  if not safe_workspace() or not destination_ok() then return fail("no_write",job.tmp_dir) end
  got = fsize(PART) or 0
  local engine=(read_all(RCF..".engine") or ""):match("^([%w%-]+)") or "unknown"
  log("download",engine,"exit",rc or "missing","recovered",recovered_download)
  if rc==0 then
    local elapsed=math.max(0.001,love.timer.getTime()-download_started)
    log(string.format("DOWNLOAD PERF: bytes=%d seconds=%.2f bytes_per_second=%.0f",got,elapsed,got/elapsed))
  end
  send({ t = "progress", phase = "download", done = got, total = expected })
  if not recovered_download and rc ~= 0 then
    local flog = (read_all(WORK .. "/fetch.log") or ""):sub(1,2048):gsub("https?://%S+","[URL]")
    log("fetch rc=", rc)
    if rc == 22 then return fail("http_error", flog:match("error:%s*([^\n]+)") or "") end
    if rc == 127 then return fail("no_curl") end
    if rc == 23 then return fail("no_space", "") end
    return fail("net_error", tostring(rc))
  end
  end -- fim do download

  -- 3) verificacao ----------------------------------------------------------
  send({ t = "phase", phase = "verify" })
  if got <= 0 then return fail("empty_file") end
  local f = io.open(PART, "rb")
  local head = f and f:read(512) or ""
  if f then f:close() end
  -- formato pela assinatura do arquivo (nao pela extensao do link)
  local fmt
  if head:sub(1, 2) == "PK" then fmt = "zip"
  elseif head:sub(1, 7) == "Rar!\26\7\0" or head:sub(1, 8) == "Rar!\26\7\1\0" then fmt = "rar"
  elseif head:sub(1, 6) == "7z\188\175\39\28" then fmt = "7z"
  elseif head:sub(258, 262) == "ustar" then fmt = "tar"; TARF = ""            -- .tar
  elseif head:sub(1, 2) == "\31\139" then fmt = "tar"; TARF = "z"            -- .tar.gz / .tgz
  elseif head:sub(1, 6) == "\253\55\122\88\90\0" then fmt = "tar"; TARF = "J" -- .tar.xz
  elseif head:sub(1, 3) == "BZh" then fmt = "tar"; TARF = "j"                -- .tar.bz2
  end
  if not fmt then
    local low = lower(head):gsub("^%s+", "")
    local what = "desconhecido"
    if low:find("^<!doct") or low:find("^<html") then
      what = (head:match("<[Tt][Ii][Tt][Ll][Ee]>%s*(.-)%s*</") or L("página HTML")):sub(1, 60)
    elseif low:sub(1, 1) == "{" or low:sub(1, 1) == "[" then
      what = L("resposta JSON")
    end
    return fail("not_zip", what)
  end
  log("formato do pacote:", fmt)
  if recovered_download and not Recovery.accept_format(fmt,job.sha256) then
    return fail("net_error","Download sem confirmação: arquivo sem verificação de integridade")
  end
  if job.server_size and got ~= job.server_size then
    -- o servidor informou o tamanho e o arquivo veio diferente: download incompleto
    return fail("size_mismatch", string.format("%d|%d", got, job.server_size))
  elseif not job.local_file and not job.server_size and expected and got ~= expected then
    return fail("size_mismatch",string.format("%d|%d",got,expected))
  end
  if job.sha256 and job.sha256 ~= "" then
    local sum = capture("sha256sum " .. shq(PART) .. " 2>/dev/null"):match("^(%x+)")
    if not sum then
      return fail("checksum_unavailable", "SHA-256")
    elseif lower(sum) ~= lower(job.sha256) then
      return fail("checksum")
    end
  elseif job.md5 and job.md5 ~= "" then
    local sum = capture("md5sum " .. shq(PART) .. " 2>/dev/null"):match("^(%x+)")
    if not sum then return fail("checksum_unavailable", "MD5") end
    if lower(sum) ~= lower(job.md5) then return fail("checksum") end
  end
  if job.local_file then
    ZIP = PART      -- usa o arquivo no lugar (so e excluido apos sucesso)
  elseif PART~=ZIP and not os.rename(PART, ZIP) then
    return fail("no_write", WORK)
  end
  -- Exact server/catalog size or a catalog digest establishes a complete
  -- transfer. Without either, only enable retention after successful extraction.
  if job.mode=="port" and not job.local_file then
    cache_ready=cache_ready or (expected and expected==got) or
      (job.sha256 and job.sha256~="") or (job.md5 and job.md5~="") or false
  end
  if check_cancel() then return cancel_done() end

  -- ZIP com senha ou dividido em partes: o 7-Zip (incluso no hub) cuida, como
  -- no PC. O unzip nao abre ZIP dividido nem testa varias senhas.
  local zip_pw = false
  if fmt == "zip" then
    if job.multipart then
      if find_7z() then fmt = "zip7" else return fail("no_extractor", "ZIP") end
    elseif not sh("command -v unzip >/dev/null 2>&1") and find_7z() then
      log("unzip indisponivel; usando 7-Zip")
      fmt = "zip7"
    elseif sh("unzip -Z -v " .. shq(ZIP) .. " 2>/dev/null | grep -qiE 'file security status:[[:space:]]+encrypted'") then
      if find_7z() then fmt = "zip7" else zip_pw = true end
    end
  end
  if fmt == "zip" then
    if not sh("command -v unzip >/dev/null 2>&1") then return fail("no_unzip") end
    if zip_pw then
      -- 7-Zip/Python3 evitam expor a senha no ps (unzip -P exporia).
      return fail("no_extractor", "7-Zip necessario para ZIP com senha")
    end
    -- lista do ZIP: tamanho descompactado, quantidade de itens, caminhos perigosos
    local listing = capture("unzip -Z1 " .. shq(ZIP) .. " 2>/dev/null")
    local entries = 0
    for line in listing:gmatch("[^\n]+") do
      entries = entries + 1
      if not Recovery.safe_relative(line) then
        return fail("unsafe_zip", line)
      end
    end
    if entries == 0 then return fail("bad_zip") end
    -- Unix-mode symlinks and special entries must be refused before unzip.
    local modes=capture("unzip -Z -l "..shq(ZIP).." 2>/dev/null && printf '__SCAN_OK__'")
    if modes:sub(-11)~="__SCAN_OK__" then return fail("bad_zip","ZIP listing") end
    for line in modes:gmatch("[^\n]+") do
      if line:match("^[lbcp s][rwxstST%-][rwxstST%-]") then return fail("unsafe_zip","ZIP special entry") end
    end
    local summary = capture("unzip -l " .. shq(ZIP) .. " 2>/dev/null | tail -n 1")
    local unpacked = tonumber(summary:match("^%s*(%d+)")) or 0

    -- 4) espaco para extrair ---------------------------------------------------
    local avail = free_bytes(job.ports_dir)
    if avail and avail < unpacked + job.margin then
      return fail("no_space", string.format("%d|%d", unpacked + job.margin, avail))
    end

    -- 5) extracao para a pasta temporaria ------------------------------------
    send({ t = "phase", phase = "extract", total = entries })
    local h = io.popen("unzip -o " .. shq(ZIP) .. " -d " .. shq(STAGE) .. " 2>&1; echo __PHX:$?")
    local count, code, lastpct = 0, nil, -1
    local errlines = {}
    if h then
      for line in h:lines() do
        local c = line:match("^__PHX:(%d+)")
        if c then
          code = tonumber(c)
        else
          if line:match("^%s+inflating:") or line:match("^%s+extracting:") or line:match("^%s+creating:")
              or line:match("^%s+linking:") then
            count = count + 1
          elseif line:lower():find("error") or line:lower():find("bad") then
            errlines[#errlines + 1] = line
          end
          local pct = math.floor(count / entries * 100)
          if pct ~= lastpct then
            send({ t = "progress", phase = "extract", done = count, total = entries })
            lastpct = pct
          end
          if count % 25 == 0 and check_cancel() then break end
        end
      end
      h:close()
    end
    if cancelled then return cancel_done() end
    -- Avisos do unzip podem indicar arquivos omitidos; nunca instalar parcialmente.
    if not Recovery.extracted(code) then
      local detail = errlines[1] or (L("codigo ") .. tostring(code))
      if code == 50 then return fail("no_space", "") end
      -- 81: metodo de compressao/decifragem nao suportado pelo unzip.
      -- Nao repetir falhas de integridade, disco ou caminhos inseguros.
      if code == 81 and find_7z() then
        if check_cancel() then return cancel_done() end
        if not sh("rm -rf " .. shq(STAGE)) or not sh("mkdir -p " .. shq(STAGE)) then
          return fail("no_write", STAGE)
        end
        log("metodo ZIP nao suportado pelo unzip; tentando 7-Zip")
        if not extract_7z("zip") then return end
      else
        return fail("bad_zip", detail)
      end
    end
  elseif fmt == "tar" then
    -- TAR (.tar, .tar.gz, .tar.xz, .tar.bz2): o tar do sistema
    if not sh("command -v tar >/dev/null 2>&1") then return fail("no_extractor", "TAR") end
    -- lista: quantidade de itens, tamanho descompactado e caminhos perigosos
    local listing = capture("tar -tv" .. TARF .. "f " .. shq(ZIP) .. " 2>/dev/null")
    local entries, unpacked = 0, 0
    for line in listing:gmatch("[^\n]+") do
      -- "-rwxr-xr-x user/grupo 1234 2024-01-01 12:00 caminho" (links: "a -> b")
      local size, name = line:match("^%S+%s+%S+%s+(%d+)%s+%S+%s+%S+%s+(.+)$")
      if name then
        entries = entries + 1
        unpacked = unpacked + (tonumber(size) or 0)
        name = name:gsub(" %-> .*$", ""):gsub(" link to .*$", "")
        if line:sub(1,1) ~= "-" and line:sub(1,1) ~= "d" then
          return fail("unsafe_zip", "TAR: link nao permitido")
        end
        if not Recovery.safe_relative(name) then
          return fail("unsafe_zip", name)
        end
      end
    end
    if entries == 0 then return fail("bad_zip", "TAR") end
    local avail = free_bytes(job.ports_dir)
    if avail and avail < unpacked + job.margin then
      return fail("no_space", string.format("%d|%d", unpacked + job.margin, avail))
    end
    send({ t = "phase", phase = "extract", total = entries })
    local h = io.popen("tar -xv" .. TARF .. "f " .. shq(ZIP) .. " -C " .. shq(STAGE) .. " 2>&1; echo __PHX:$?")
    local count, code, lastpct = 0, nil, -1
    local errlines = {}
    if h then
      for line in h:lines() do
        local c = line:match("^__PHX:(%d+)")
        if c then
          code = tonumber(c)
        else
          if line:lower():find("^tar:") then errlines[#errlines + 1] = line else count = count + 1 end
          local pct = math.floor(math.min(count, entries) / entries * 100)
          if pct ~= lastpct then
            send({ t = "progress", phase = "extract", done = math.min(count, entries), total = entries })
            lastpct = pct
          end
          if count % 25 == 0 and check_cancel() then break end
        end
      end
      h:close()
    end
    if cancelled then return cancel_done() end
    if code ~= 0 then
      local detail = errlines[1] or (L("codigo ") .. tostring(code))
      if detail:find("No space") then return fail("no_space", "") end
      return fail("bad_zip", detail)
    end
  else
    -- RAR / 7z: extrator 7-Zip (incluso no hub) ou o do sistema
    local ok7, err7 = extract_7z(fmt == "zip7" and "zip" or fmt)
    if not ok7 then return end
  end

  -- Validate the staged tree before inspecting paths, metadata or saves.
  -- Reject links, devices, pipes and failed scans for all extraction modes.
  if not safe_workspace() or not destination_ok() then return fail("no_write",job.tmp_dir) end
  local staged=capture("find "..shq(STAGE).." ! -type d ! -type f -print -quit 2>/dev/null && printf '__SCAN_OK__'")
  if staged~="__SCAN_OK__" then return fail("unsafe_zip",STAGE) end
  if job.mode=="port" and not job.local_file then cache_ready=true end
  -- 6) analise da estrutura ------------------------------------------------
  send({ t = "phase", phase = "analyze" })
  local JUNK = { ["__macosx"] = true, [".ds_store"] = true, ["thumbs.db"] = true, ["desktop.ini"] = true }

  local function list(dir)
    local items = {}
    local out = capture("cd " .. shq(dir) .. " && for f in * .[!.]* ..?*; do "
      .. "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; "
      .. "if [ -d \"$f\" ] && [ ! -L \"$f\" ]; then echo \"D:$f\"; else echo \"F:$f\"; fi; done")
    for line in out:gmatch("[^\n]+") do
      local kind, name = line:match("^([DF]):(.+)$")
      if name and not JUNK[lower(name)] then
        items[#items + 1] = { name = name, dir = (kind == "D") }
      end
    end
    table.sort(items, function(a, b) return a.name < b.name end)
    return items
  end
  local function has_script(items)
    for _, it in ipairs(items) do
      if not it.dir and lower(it.name):match("%.sh$") then return true end
    end
    return false
  end

  -- Remove pastas "embrulho" para nao criar diretorios duplicados:
  --   roms/ports/Jogo.sh  ->  Jogo.sh
  --   ports/Jogo.sh       ->  Jogo.sh
  --   Jogo/Jogo.sh + Jogo/jogo/  ->  Jogo.sh + jogo/   (so se nao houver .sh na raiz)
  local root = STAGE
  for _ = 1, (job.mode == "extract" and 0 or 4) do
    local items = list(root)
    if #items == 1 and items[1].dir then
      local n = lower(items[1].name)
      local inner = root .. "/" .. items[1].name
      if n == "roms" or n == "roms2" or n == "ports" then
        root = inner
      elseif not has_script(items) and has_script(list(inner)) then
        root = inner
      else
        break
      end
    else
      break
    end
  end

  local items = list(root)
  if #items == 0 then return fail("empty_pkg") end

  -- porthub.txt (creditos do port: desenvolvedor, grupo, versao...) ao lado do
  -- .sh: o hub le e guarda dentro da pasta do jogo, para nao ficar solto na
  -- pasta ports (cada port traria o seu e um apagaria o do outro)
  local porthub_txt
  if job.mode ~= "extract" then
    local keep = {}
    local dirs = {}
    for _, it in ipairs(items) do if it.dir then dirs[#dirs + 1] = it.name end end
    for _, it in ipairs(items) do
      if not it.dir and lower(it.name) == "porthub.txt" then
        porthub_txt = read_all(root .. "/" .. it.name)
        if #dirs == 1 then
          sh("mv -f " .. shq(root .. "/" .. it.name) .. " " .. shq(root .. "/" .. dirs[1] .. "/porthub.txt"))
        else
          os.remove(root .. "/" .. it.name)
        end
        log("porthub.txt encontrado no pacote")
      else
        keep[#keep + 1] = it
      end
    end
    items = keep
  end
  if job.mode ~= "extract" and not has_script(items) and not job.allow_no_script then
    return fail("no_script")
  end

  -- Itens protegidos (PortMaster, o proprio hub, gamelist.xml) sao ignorados
  local install, skipped = {}, {}
  for _, it in ipairs(items) do
    if job.mode ~= "extract" and job.protected[lower(it.name)] then
      skipped[#skipped + 1] = it.name
    else
      install[#install + 1] = it
    end
  end
  if #install == 0 then return fail("empty_pkg") end

  local function target(it)
    return Layout.target(job.ports_dir,job.scripts_dir,it.name,it.dir)
  end
  -- 7) conflitos com o que ja esta instalado ------------------------------
  if not destination_ok() then return fail("no_ports_dir",job.ports_dir) end
  local conflicts = {}
  for _, it in ipairs(install) do
    if sh("test -e " .. shq(target(it)) .. " -o -L " .. shq(target(it))) then
      conflicts[#conflicts + 1] = it.name
      it.exists = true
    end
  end
  if #conflicts > 0 then log("conflitos de arquivos:",table.concat(conflicts,", ")) end
  if #conflicts > 0 and job.preapproved then
    log("substituicao ja confirmada pelo usuario:", table.concat(conflicts, ", "))
  elseif #conflicts > 0 then
    send({ t = "confirm", items = conflicts })
    local answer
    while answer == nil do
      local m = IN:demand(0.5)
      if m then
        if m.t == "answer" then answer = m.yes and true or false
        elseif m.t == "cancel" then answer = false end
      end
    end
    if not answer then return cancel_done() end
  end

  if check_cancel() then return cancel_done() end
  -- Preflight every target before mutating the card. Never traverse existing
  -- symlinks or mounts, replace a different type, or overwrite a shared root.
  if job.mode~="extract" then
    local Safety=require("core.install_safety")
    local mounts=read_all("/proc/mounts")
    if not mounts then return fail("install_failed",job.ports_dir) end
    for _,it in ipairs(install) do
      if check_cancel() then return cancel_done() end
      local src=root.."/"..it.name
      local dst=target(it)
      if (job.shared_roots or {})[lower(it.name)] then return fail("install_failed",it.name) end
      if Safety.mounted_under(dst,mounts) or sh("test -L "..shq(dst)) then return fail("unsafe_zip",it.name) end
      if it.exists then
        if it.dir then
          if not sh("test -d "..shq(dst)) then return fail("install_failed",it.name) end
          local special=capture("find "..shq(dst).." ! -type d ! -type f -print -quit 2>/dev/null && printf '\\n__SCAN_OK__'")
          if special~="\n__SCAN_OK__" then return fail("unsafe_zip",it.name) end
        elseif not sh("test -f "..shq(dst)) then return fail("install_failed",it.name) end
      end
      if it.dir and it.exists then
        local listed=capture("find "..shq(src).." -type f -print0 2>/dev/null && printf '__SCAN_OK__'")
        if listed:sub(-11)~="__SCAN_OK__" then return fail("install_failed",it.name) end
        for path in listed:sub(1,-12):gmatch("([^%z]+)%z") do
          local rel=path:sub(#root+2)
          if Safety.is_save(rel) and sh("test -e "..shq(job.ports_dir.."/"..rel)) then
            if not os.remove(path) then return fail("install_failed",rel) end
            log("save preservado:",rel)
          end
        end
      elseif not it.dir and it.exists and Safety.is_save(it.name) then
        it.preserve=true
        log("save preservado:",it.name)
      end
    end
  end
  if check_cancel() then return cancel_done() end
  -- Inventory only staged package files, not saves already on the card.
  local inventory={}
  if job.mode~="extract" then
    for _,it in ipairs(install) do
      local src=root.."/"..it.name
      if it.dir then
        local out=capture("find "..shq(src).." -type f -print0 2>/dev/null")
        for name in out:gmatch("([^%z]+)%z") do
          if name:sub(1,#root+1)~=root.."/" then return fail("unsafe_zip",name) end
          local rel=name:sub(#root+2)
          if rel:find("%c") or #rel>2048 then return fail("unsafe_zip",rel) end
          inventory[#inventory+1]=rel
          if #inventory>30000 then inventory=nil;break end
        end
      elseif not it.preserve then inventory[#inventory+1]=it.name end
      if not inventory then break end
    end
  end
  -- 8) instalacao -------------------------------------------------------------
  send({ t = "phase", phase = "install", total = #install })
  local installed = {}
  if job.mode~="extract" then
    local json=require("lib.json")
    local Safety=require("core.install_safety")
    local txitems={}
    local function txsafe()
      return safe_workspace() and not sh("test -L "..shq(TX).." -o -L "..shq(TX.."/old").." -o -L "..shq(TX.."/new"))
    end
    local function txcheck(it)
      if not Tx.valid_name(it.name) then return false end
      local dst=target(it)
      local mounts=read_all("/proc/mounts")
      if not mounts or Safety.mounted_under(dst,mounts) or sh("test -L "..shq(dst)) then return false end
      if it.exists then
        if it.dir then
          if not sh("test -d "..shq(dst)) then return false end
          return capture("find "..shq(dst).." ! -type d ! -type f -print -quit 2>/dev/null && printf '__SCAN_OK__'")=="__SCAN_OK__"
        end
        return sh("test -f "..shq(dst))
      end
      return not sh("test -e "..shq(dst).." -o -L "..shq(dst))
    end
    local function discard_tx()
      return txsafe() and sh("rm -rf "..shq(TX))
    end
    local function write_journal(state)
      local f=io.open(TX.."/journal.tmp","wb")
      if not f then return false end
      local ok=f:write(json.encode({state=state,device=job.ports_device,ports_dir=job.ports_dir,scripts_dir=job.scripts_dir,items=txitems}))
      local closed=f:close()
      return ok and closed and os.rename(TX.."/journal.tmp",TX.."/journal.json") and sh("sync")
    end
    -- Keep launchers last: an incomplete installation should not expose a
    -- new launcher before its data directory is ready.
    for _,it in ipairs(install) do if not it.preserve then txitems[#txitems+1]=it end end
    table.sort(txitems,function(a,b)
      local as=not a.dir and lower(a.name):match("%.sh$")~=nil
      local bs=not b.dir and lower(b.name):match("%.sh$")~=nil
      if as~=bs then return not as end
      return a.name<b.name
    end)
    -- Approximate additional allocation: existing directories and their staged
    -- overlay may coexist with the archive and extracted files.
    local extra=0
    for _,it in ipairs(txitems) do
      if it.exists and it.dir then
        for _,dir in ipairs({target(it),root.."/"..it.name}) do
          local size=tonumber(capture("du -sk "..shq(dir).." 2>/dev/null"):match("^(%d+)"))
          if not size then return fail("install_failed",it.name) end
          extra=extra+size*1024
        end
      end
    end
    if extra>0 then
      local free=free_bytes(job.tmp_dir)
      local need=extra+(job.margin or 0)
      if not free or free<need then return fail("no_space",free and (need.."|"..free) or "") end
    end
    if not txsafe() or not sh("mkdir "..shq(TX)) then return fail("install_failed",TX) end
    if not sh("mkdir "..shq(TX.."/new").." "..shq(TX.."/old")) or not write_journal("preparing") then
      discard_tx();return fail("install_failed",TX)
    end
    -- Prepare a complete replacement for each existing directory, including
    -- files not in the package. On large updates this needs extra SD space.
    for _,it in ipairs(txitems) do
      if check_cancel() then discard_tx();return cancel_done() end
      if not txsafe() or not txcheck(it) then discard_tx();return fail("install_failed",it.name) end
      local src=root.."/"..it.name
      local dst=target(it)
      local new=TX.."/new/"..it.name
      local prepared
      if it.exists and it.dir then
        prepared=sh("mkdir "..shq(new).." && cp -a "..shq(dst).."/. "..shq(new).."/ && cp -a "..shq(src).."/. "..shq(new).."/")
      else
        prepared=os.rename(src,new)
      end
      if not prepared then discard_tx();return fail("install_failed",it.name) end
    end
    if check_cancel() then discard_tx();return cancel_done() end
    if not txsafe() or not write_journal("applying") then discard_tx();return fail("install_failed",TX) end
    local success,reason,recovered=Tx.apply(txitems,{
      safe=txsafe,check=txcheck,rename=os.rename,sync=function()return sh("sync")end,
      paths=function(it)return target(it),TX.."/new/"..it.name,TX.."/old/"..it.name end,
      commit=function()return write_journal("committed")end,
      progress=function(it)
        installed[#installed+1]=it.name
        send({t="progress",phase="install",done=#installed,total=#txitems})
      end
    })
    if not success then
      if recovered then discard_tx() end
      return fail("install_failed",recovered and reason or TX)
    end
    if not discard_tx() then log("transaction committed; cleanup pending:",TX) end
  else
  for i, it in ipairs(install) do
    if not destination_ok() then return fail("no_ports_dir",job.ports_dir) end
    local src = root .. "/" .. it.name
    local dst = target(it)
    local okmv
    if job.mode~="extract" and sh("test -L "..shq(dst)) then return fail("unsafe_zip",it.name) end
    if it.preserve then
      okmv=true
    elseif it.exists and it.dir and sh("test -d " .. shq(dst) .. " -a ! -L " .. shq(dst)) then
      -- Preserve existing user data; no recursive forced deletion on update.
      okmv = sh("cp -a " .. shq(src) .. "/. " .. shq(dst) .. "/ 2>/dev/null || cp -r "
        .. shq(src) .. "/. " .. shq(dst) .. "/")
    else
      if job.mode=="extract" and it.exists then sh("rm -rf " .. shq(dst)) end
      if job.mode~="extract" and it.exists and not sh("test -f "..shq(dst)) then return fail("install_failed",it.name) end
      if job.mode~="extract" and not it.exists and sh("test -e "..shq(dst)) then return fail("install_failed",it.name) end
      okmv = sh("mv -f " .. shq(src) .. " " .. shq(dst))
    end
    if not okmv then
      return fail("install_failed", it.name)
    end
    if not it.preserve then installed[#installed + 1] = it.name end
    send({ t = "progress", phase = "install", done = i, total = #install })
  end

  end -- extract-only keeps its existing behavior

  -- scripts executaveis
  for _, name in ipairs(installed) do
    if lower(name):match("%.sh$") then
      sh("chmod +x " .. shq(Layout.target(job.ports_dir,job.scripts_dir,name,false)) .. " 2>/dev/null")
    end
  end
  -- RAR/7z feitos no Windows nao guardam a permissao de execucao:
  -- devolve +x aos scripts .sh e aos binarios ELF dentro das pastas do port
  if fmt ~= "zip" and job.mode ~= "extract" then
    for _, name in ipairs(installed) do
      local d = job.ports_dir .. "/" .. name
      if sh("test -d " .. shq(d) .. " -a ! -L " .. shq(d)) then
        -- pastas precisam de permissao de acesso (x) para o usuario do console
        sh("find " .. shq(d) .. " -type d -exec chmod u+rwx,go+rx {} + 2>/dev/null")
        sh("find " .. shq(d) .. " -type f \\( -name '*.sh' -o ! -name '*.*' -o -name '*.bin' -o -name '*.aarch64' -o -name '*.arm64' -o -name '*.elf' \\) "
          .. "-exec sh -c 'for f; do case \"$f\" in *.sh) chmod +x \"$f\";; *) [ \"$(head -c 4 \"$f\" 2>/dev/null)\" = \"$(printf \"\\177ELF\")\" ] && chmod +x \"$f\";; esac; done' sh {} + 2>/dev/null")
      end
    end
  end
  sh("sync")

  log("integrity verified",fmt,job.sha256 and "sha256" or (job.md5 and "md5" or "archive"),got,"bytes")
  -- 9) limpeza (remove o ZIP temporario e a pasta de trabalho) ----------------
  cleanup()
  local deleted = false
  if job.local_file and job.delete_source then
    deleted = os.remove(job.local_file) and true or false
    -- arquivo em partes: as outras partes saem junto
    for _, ptn in ipairs(job.parts or {}) do
      if ptn ~= job.local_file then os.remove(ptn) end
    end
    log(deleted and L("arquivo compactado excluido:") or L("nao foi possivel excluir:"), job.local_file)
  end
  log("instalado:", table.concat(installed, ", "))
  -- origem: a senha dos grupos de ports e o proprio nome do grupo
  local source
  if PWD then
    for _, g in ipairs(job.groups or {}) do if g == PWD then source = g end end
  end
  send({ t = "done", entries = installed, files=inventory, skipped = skipped, deleted = deleted, source = source, porthub = porthub_txt })
end

local okrun, err = pcall(run)
if not okrun then
  log("falha interna:", err)
  local kept,retained=pcall(retain_cache)
  if not kept or not retained then pcall(cleanup) end
  send({ t = "error", code = "internal", detail = tostring(err) })
end
