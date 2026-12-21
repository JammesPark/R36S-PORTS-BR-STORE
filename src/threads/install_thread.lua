-- =============================================================================
--  R36S PORTS STORE - thread de instalacao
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
  print("[install] " .. require("lib.log_privacy").scrub(table.concat(t, " ")))
  io.stdout:flush()
end
local function send(msg) OUT:push(msg) end
local AriaProgress=require("core.aria_progress")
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

assert(type(job.slug)=="string" and not job.slug:find("[/\\%c]"),"slug inválido")
local WORK = job.tmp_dir .. "/job_" .. job.slug
local ZIP = WORK .. "/download.zip"
local PART = job.partial or ZIP .. ".part"
local STAGE = WORK .. "/stage"
local PIDF = WORK .. "/dl.pid"
local RCF = WORK .. "/dl.rc"

local cancelled,pausing = false,false
local extract_7z
local function check_cancel()
  local m = IN:pop()
  while m do
    if m.t=="pause" and job.partial then pausing=true end
    if m.t == "cancel" then cancelled = true end
    m = IN:pop()
  end
  return cancelled
end

local function cleanup()
  sh("rm -rf " .. shq(WORK) .. " 2>/dev/null")
end

-- download que terminou "ok" mas bem menor que o catalogo (servidor sem
-- tamanho): se a extracao falhar, o erro mostrado e "download incompleto"
local SHORT_DL
local target, routing, legacy_guard
local function target_ok()
  if job.target_ref==nil and job.legacy_target_ref==nil then return true end
  local t=routing.guard(job.target_ref or job.legacy_target_ref,target or legacy_guard)
  return t~=nil
end

local function writer_idle()
  return sh("sh "..shq(job.fetch_sh).." idle "..shq(PART).." >/dev/null 2>&1")
end
local function unsafe_stop()
  log("encerramento do escritor não confirmado; temporários preservados")
  if job.partial then
    send({t="paused",done=AriaProgress.done(PART,fsize(PART) or 0),detail="Encerramento não confirmado. Aguarde antes de retomar ou excluir."})
  else
    send({t="error",code="stop_unconfirmed",detail=""})
  end
end
local function pause_done(detail)
  local done=AriaProgress.done(PART,fsize(PART) or 0)
  cleanup()
  send({t="paused",done=done,detail=detail})
end
local function fail(code, detail)
  if (code=="no_space" or code=="target_changed") and job.partial and not fsize(PART) and fsize(ZIP) then
    os.rename(ZIP,PART)
  end
  if job.partial and ((fsize(PART) or 0)>0 or AriaProgress.pending(PART)) then
    if code=="no_space" then return pause_done("Espaço insuficiente") end
    if code=="target_changed" then return pause_done("Restaure o cartão e destino originais") end
    if code=="no_hash" then return pause_done("Verificador ausente. Instalação bloqueada") end
    if code=="session_unavailable" then return pause_done("Sessão protegida indisponível. Download preservado.") end
    if code=="net_error" or code=="http_error" or code=="size_mismatch" then
      return pause_done("Transferência interrompida")
    end
  end
  if code == "bad_zip" and SHORT_DL then code, detail = "size_mismatch", SHORT_DL end
  log("ERRO", code, detail or "")
  cleanup()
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

-- Account for staging and destination when they are different filesystems.
local function extract_free()
  if not target then return free_bytes(job.ports_dir) end
  local a,b=free_bytes(job.tmp_dir),free_bytes(job.ports_dir)
  if a and b then return math.min(a,b) end
  return a or b
end

local function lower(s) return (s or ""):lower() end

-- Preserve ordinary files/directories; never install archive links or special
-- entries. The official 0.7.2 already used this security boundary.
local function safe_archive_path(path)
  path=path:gsub("\\", "/")
  if path=="" or path:sub(1,1)=="/" or path:match("^%a:") or path:find("%c") then return false end
  for part in path:gmatch("[^/]+") do if part==".." then return false end end
  return true
end

-- ---------------------------------------------------------------------------
-- Extrator para RAR e 7z. Prefere o 7-Zip incluso (bin/7zzs, aarch64 estatico),
-- copiado para /tmp porque o cartao pode nao permitir executar binarios.
local function find_7z()
  local cands = {}
  if job.sevenzip and job.sevenzip ~= "" then cands[#cands + 1] = job.sevenzip end
  if job.bundled_7z and sh("test -f " .. shq(job.bundled_7z)) then
    -- /tmp pode ser "noexec" em alguns sistemas: tenta tambem a pasta do usuario
    local home = os.getenv("HOME")
    for _, d in ipairs({ "/tmp", "/dev/shm", home and (home .. "/.cache") or nil }) do
      local tmpbin = d .. "/r36sportsbrstore-7zzs"
      sh("mkdir -p " .. shq(d) .. " 2>/dev/null; cp -f " .. shq(job.bundled_7z) .. " " .. shq(tmpbin) .. " 2>/dev/null && chmod 755 " .. shq(tmpbin))
      cands[#cands + 1] = tmpbin
    end
    cands[#cands + 1] = job.bundled_7z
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
local function popt(pw) return pw and ("-p" .. shq(pw)) or "-p-" end

extract_7z = function(fmt)
  local X = find_7z()
  local unrar = (not X and fmt == "rar") and capture("command -v unrar 2>/dev/null"):match("^(%S+)") or nil
  if not X and not unrar then fail("no_extractor", fmt:upper()); return false end

  local entries, unpacked = 0, 0
  if X then
    log("extrator:", X)
    -- lista tecnica: caminhos, tamanhos, pastas, criptografia
    local function lst(pw) return capture(shq(X) .. " l -slt -ba " .. popt(pw) .. " " .. shq(ZIP) .. " 2>&1; echo __PHX:$?") end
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
        local okt = sh(shq(X) .. " t " .. popt(pw) .. " -bso0 -bse0 -bsp0 " .. shq(ZIP)
          .. (test and (" " .. shq(test)) or "") .. " >/dev/null 2>&1")
        if okt then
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
        if not safe_archive_path(path) or block:find("\nSymbolic Link = ",1,true) or block:find("\nHard Link = ",1,true) then
          fail("unsafe_zip", path); return false
        end
        unpacked = unpacked + (tonumber(block:match("\nSize = (%d+)")) or 0)
      end
    end
  else
    log("extrator: unrar", unrar)
    local listing = capture(shq(unrar) .. " lb -p- " .. shq(ZIP) .. " 2>/dev/null")
    if listing == "" then
      for _, pw in ipairs(job.passwords or {}) do
        local l2 = capture(shq(unrar) .. " lb -p" .. shq(pw) .. " " .. shq(ZIP) .. " 2>/dev/null")
        if l2 ~= "" and sh(shq(unrar) .. " t -idq -p" .. shq(pw) .. " " .. shq(ZIP) .. " >/dev/null 2>&1") then
          PWD, listing = pw, l2
          break
        end
      end
    end
    for line in listing:gmatch("[^\n]+") do
      entries = entries + 1
      if not safe_archive_path(line) then fail("unsafe_zip", line); return false end
    end
  end
  if entries == 0 then fail("bad_zip"); return false end

  local avail = extract_free()
  if avail and avail < unpacked + job.margin then
    fail("no_space", string.format("%d|%d", unpacked + job.margin, avail)); return false
  end

  send({ t = "phase", phase = "extract", total = entries })
  local cmd
  if X then
    -- -mmt1: um processo de descompactacao (menos memoria no R36S)
    cmd = shq(X) .. " x -y " .. popt(PWD) .. " -mmt1 -bb1 -bso1 -bse1 -bsp0 -o" .. shq(STAGE) .. " " .. shq(ZIP) .. " 2>&1; echo __PHX:$?"
  else
    cmd = "cd " .. shq(STAGE) .. " && " .. shq(unrar) .. " x -o+ -y " .. popt(PWD) .. " " .. shq(ZIP) .. " 2>&1; echo __PHX:$?"
  end
  local h = io.popen(cmd)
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
  if cancelled then cancel_done(); return false end
  -- 7-Zip: 0 = ok, 1 = aviso; 2 = erro fatal; 8 = sem memoria. unrar: 0 = ok
  if code == nil or code > 1 then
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
  SHORT_DL = nil
  if job.legacy_target_ref~=nil then
    routing=require("core.install_target")
    legacy_guard=routing.guard(job.legacy_target_ref)
    local root=capture("readlink -f -- "..shq(job.ports_dir).." 2>/dev/null"):gsub("[\r\n]+$","")
    if job.target_ref or not legacy_guard or legacy_guard.data~=root or legacy_guard.scripts~=root then
      if job.partial then send({t="paused",done=fsize(PART) or 0,detail="Restaure o cartão e destino originais"})
      else send({t="error",code="target_changed"}) end
      return
    end
  end
  if job.target_ref~=nil then
    routing=require("core.install_target")
    if job.mode=="extract" then send({t="error",code="target_changed"});return end
    target=routing.guard(job.target_ref)
    if not target or target.data~=job.ports_dir then
      if job.partial then send({t="paused",done=fsize(PART) or 0,detail="Restaure o cartão e destino originais"})
      else send({t="error",code="target_changed"}) end
      return
    end
  end

  if job.local_snapshot and not require("core.local_archive").check(job.local_file,job.local_snapshot) then
    send({t="error",code="source_changed"});return
  end
  -- 0) preparacao -----------------------------------------------------------
  send({ t = "phase", phase = "prepare" })
  if not sh("test -d " .. shq(job.ports_dir)) then
    return fail("no_ports_dir", job.ports_dir)
  end
  if not sh("test -w " .. shq(job.ports_dir)) then
    return fail("no_write", job.ports_dir)
  end
  if not job.local_file and not writer_idle() then return unsafe_stop() end
  cleanup()
  if not sh("mkdir -p " .. shq(STAGE)) then
    return fail("no_write", job.tmp_dir)
  end

  local expected, got
  if job.local_file then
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
  local h = capture("FETCH_HEAD_TIMEOUT=8 sh " .. shq(job.fetch_sh) .. " head " .. shq(job.url) .. " 2>/dev/null")
  local server_size = tonumber(h:match("(%d+)"))
  if server_size and server_size <= 0 then server_size = nil end
  if server_size and catalog_size and server_size ~= catalog_size then
    log("tamanho do catalogo (" .. catalog_size .. ") difere do servidor (" .. server_size .. "): usando o do servidor")
  end
  expected = server_size or catalog_size
  job.server_size = server_size

  -- 1) espaco para o ZIP ----------------------------------------------------
  local saved=job.partial and (fsize(PART) or 0) or 0
  if saved>0 and expected and saved>expected then return pause_done("Tamanho mudou. Cancele e reinicie") end
  local avail=free_bytes(job.tmp_dir)
  local allocated=0
  if job.partial and AriaProgress.pending(PART) then
    local blocks=tonumber(capture("du -k "..shq(PART..".multi").." 2>/dev/null"):match("^(%d+)"))
    allocated=math.max(0,(blocks or 0)*1024-4096)
    if expected then allocated=math.min(allocated,expected) end
  end
  local need=expected and expected-saved-allocated+job.margin
  if need and avail and avail<need then
    return fail("no_space",string.format("%d|%d",need,avail))
  end
  if check_cancel() then return cancel_done() end
  if pausing then return pause_done() end

  -- 2) download (em segundo plano, com acompanhamento) ---------------------
  send({ t = "phase", phase = "download", total = expected })
  if not job.partial then os.remove(PART) end

  -- uma passada do fetch.sh; com PART ja existente ele retoma (-C -)
  local function fetch_pass()
    os.remove(RCF); os.remove(PIDF); os.remove(PIDF..".stop"); os.remove(PIDF..".go")
    local strict=job.partial and " 0 4 persistent guarded" or " 0 4 transient guarded"
    local sha=type(job.sha256)=="string" and #job.sha256==64 and job.sha256:match("^%x+$") and job.sha256 or ""
    local cmd="FETCH_ARIA_SHA256="..shq(sha).." FETCH_ARIA_SIZE="..shq(tostring(server_size or ""))..
      " sh "..shq(job.fetch_sh).." get "..shq(job.url).." "..shq(PART).." "
      ..shq(PIDF).." "..shq(RCF)..strict
    -- The supervisor also records abnormal shell exits. A missing rc file
    -- must never be interpreted as success just because bytes reached 99%.
    local wrapper="( "..cmd.."; rc=$?; test -s "..shq(RCF).." || echo $rc > "..shq(RCF).." )"
    if not sh(wrapper.." 2>&1 | "..require("lib.log_privacy").native_filter(job.fetch_sh).." >"..shq(WORK.."/fetch.log").." &") then return 1 end
    local last_push, stopping, idle_polls = -1,0,0
    while true do
      love.timer.sleep(0.25)
      check_cancel()
      local s = read_all(RCF)
      local rc = s and s:match("^%d+%s*$") and tonumber(s)
      if rc==76 or rc==75 then return "unsafe" end
      if rc and writer_idle() then
        log("escritor encerrado rc=",rc)
        if cancelled then return "cancel" end
        if pausing then return "pause" end
        return rc
      end
      if cancelled or pausing or rc or idle_polls>=720 or stopping>0 then
        stopping=stopping+1
        if stopping==1 then log(cancelled and "pedido cancelamento" or pausing and "pedido pausa" or "aguardando escritor") end
        local stop=io.open(PIDF..".stop","w")
        if stop then stop:close() end
        if stopping>=60 then return "unsafe" end
      end
      local done = AriaProgress.update(PART,WORK.."/fetch.log",fsize(PART) or 0,expected)
      if done ~= last_push then
        send({ t = "progress", phase = "download", done = done, total = expected })
        last_push = done
        idle_polls=0
      else
        idle_polls=idle_polls+1
      end
    end
  end

  local rc=0
  if saved==0 or saved~=expected or AriaProgress.pending(PART) then rc=fetch_pass() end
  if rc=="unsafe" then return unsafe_stop() end
  if rc=="pause" then return pause_done() end
  if rc==33 and job.partial then return pause_done(AriaProgress.pending(PART) and "Parcial Aria2 preservado. Tente retomar ou cancele para reiniciar." or "Sem retomada. Cancele e reinicie") end
  if rc==75 and job.partial then return pause_done("Transferência ocupada") end
  if rc == "cancel" then return cancel_done() end
  got = fsize(PART) or 0
  if rc ~= 0 then
    local flog = read_all(WORK .. "/fetch.log") or ""
    log("fetch rc=",rc,"bytes=",got)
    if rc==18 and expected and got==expected and job.partial then return pause_done("Conexão interrompida. Retome para verificar") end
    if rc == 78 then return fail("session_unavailable", "") end
    if rc == 22 then return fail("http_error", flog:match("error:%s*([^\n]+)") or "") end
    if rc == 127 then return fail("no_curl") end
    if rc == 23 then return fail("no_space", "") end
    return fail("net_error", tostring(rc))
  end

  -- Servidor sem tamanho (sem Content-Length): se a conexao cai no meio, o
  -- curl acha que terminou e devolve 0 com o arquivo cortado. Se ficou bem
  -- abaixo do tamanho do catalogo, retoma de onde parou (ate 3 vezes).
  if not server_size and catalog_size then
    for pass = 1, 3 do
      if got >= catalog_size * 0.95 then break end
      log(string.format("download parece incompleto (%d de %d bytes); retomando (%d/3)", got, catalog_size, pass))
      local r = fetch_pass()
      if r=="unsafe" then return unsafe_stop() end
      if r=="pause" then return pause_done() end
      if r == "cancel" then return cancel_done() end
      local now = fsize(PART) or 0
      if r ~= 0 then log("retomada falhou (codigo " .. tostring(r) .. ")"); got = now; break end
      if now <= got then got = now; break end -- nao avancou
      got = now
    end
  end
  send({ t = "progress", phase = "download", done = got, total = expected })
  SHORT_DL = nil
  if not server_size and catalog_size and got < catalog_size * 0.95 then
    SHORT_DL = string.format("%d|%d", got, catalog_size)
  end
  end -- fim do download

  -- 3) verificacao ----------------------------------------------------------
  if check_cancel() then return cancel_done() end
  if pausing then return pause_done() end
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
  log("formato do pacote:",fmt,"recebido=",got,"esperado=",expected or "?")
  if job.server_size and got ~= job.server_size then
    -- o servidor informou o tamanho e o arquivo veio diferente: download incompleto
    return fail("size_mismatch", string.format("%d|%d", got, job.server_size))
  elseif not job.local_file and not job.server_size and expected and got ~= expected then
    -- sem tamanho do servidor: o download terminou sem erro (curl/wget), mas o
    -- tamanho difere do catalogo, que pode estar arredondado. O hash (se houver)
    -- e a extracao (que falha com arquivo cortado), logo abaixo, conferem.
    log("aviso: tamanho baixado " .. got .. " difere do catalogo " .. expected .. " (servidor nao informou o tamanho)")
  end
  if job.sha256 and job.sha256 ~= "" then
    local sum = capture("sha256sum " .. shq(PART) .. " 2>/dev/null"):match("^(%x+)")
    if not sum then
      return fail("no_hash")
    elseif lower(sum) ~= lower(job.sha256) then
      return fail("checksum")
    end
  elseif job.md5 and job.md5 ~= "" then
    local sum = capture("md5sum " .. shq(PART) .. " 2>/dev/null"):match("^(%x+)")
    if not sum then return fail("no_hash") end
    if lower(sum) ~= lower(job.md5) then return fail("checksum") end
  end
  if job.local_file then
    ZIP = PART      -- usa o arquivo no lugar (so e excluido apos sucesso)
  elseif not os.rename(PART, ZIP) then
    return fail("no_write", WORK)
  end
  if check_cancel() then return cancel_done() end

  -- ZIP com senha ou dividido em partes: o 7-Zip (incluso no hub) cuida, como
  -- no PC. O unzip nao abre ZIP dividido nem testa varias senhas.
  local zip_pw = false
  if fmt == "zip" and not job.multipart then
    -- unzip ausente ou limitado (o do BusyBox, comum no ROCKNIX, muOS e
    -- Knulli, nao lista com -Z1 nem abre ZIP64): usa o 7-Zip incluso
    local full_unzip = sh("command -v unzip >/dev/null 2>&1") and sh("unzip -Z1 " .. shq(ZIP) .. " >/dev/null 2>&1")
    if not full_unzip and find_7z() then
      log("unzip ausente ou limitado (BusyBox?): extraindo o ZIP com o 7-Zip")
      fmt = "zip7"
    end
  end
  if fmt == "zip" then
    if job.multipart then
      if find_7z() then fmt = "zip7" else return fail("no_extractor", "ZIP") end
    elseif sh("unzip -Z -v " .. shq(ZIP) .. " 2>/dev/null | grep -qiE 'file security status:[[:space:]]+encrypted'") then
      if find_7z() then fmt = "zip7" else zip_pw = true end
    end
  end
  if fmt == "zip" then
    if not sh("command -v unzip >/dev/null 2>&1") then return fail("no_unzip") end
    if zip_pw then
      for i, pw in ipairs(job.passwords or {}) do
        if sh("unzip -P " .. shq(pw) .. " -tqq " .. shq(ZIP) .. " >/dev/null 2>&1") then
          PWD = pw
          log("arquivo com senha: senha salva n." .. i .. " funcionou")
          break
        end
      end
      if not PWD then return fail("encrypted") end
    end
    -- lista do ZIP: tamanho descompactado, quantidade de itens, caminhos perigosos
    local listing = capture("unzip -Z1 " .. shq(ZIP) .. " 2>/dev/null")
    local entries = 0
    for line in listing:gmatch("[^\n]+") do
      entries = entries + 1
      if not safe_archive_path(line) then
        return fail("unsafe_zip", line)
      end
    end
    if entries == 0 then return fail("bad_zip") end
    -- Check Unix modes before extracting with Info-ZIP, as in official 0.7.2.
    local modes=capture("unzip -Z -l "..shq(ZIP).." 2>/dev/null && printf '__SCAN_OK__'")
    if modes:sub(-11)~="__SCAN_OK__" then return fail("bad_zip","ZIP listing") end
    for line in modes:gmatch("[^\n]+") do
      if line:match("^[lbcp s][rwxstST%-][rwxstST%-]") then return fail("unsafe_zip","ZIP special entry") end
    end
    local summary = capture("unzip -l " .. shq(ZIP) .. " 2>/dev/null | tail -n 1")
    local unpacked = tonumber(summary:match("^%s*(%d+)")) or 0

    -- 4) espaco para extrair ---------------------------------------------------
    local avail = extract_free()
    if avail and avail < unpacked + job.margin then
      return fail("no_space", string.format("%d|%d", unpacked + job.margin, avail))
    end

    -- 5) extracao para a pasta temporaria ------------------------------------
    send({ t = "phase", phase = "extract", total = entries })
    local h = io.popen("unzip -o " .. (PWD and ("-P " .. shq(PWD) .. " ") or "") .. shq(ZIP) .. " -d " .. shq(STAGE) .. " 2>&1; echo __PHX:$?")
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
    -- unzip: 0 = ok, 1 = avisos (ok); >1 = erro (arquivo corrompido, disco cheio...)
    if code == nil or code > 1 then
      local detail = errlines[1] or (L("codigo ") .. tostring(code))
      if code == 50 then return fail("no_space", "") end
      -- antes de dizer que esta corrompido, tenta de novo com o 7-Zip
      if find_7z() then
        log("unzip falhou (" .. tostring(detail) .. "); tentando com o 7-Zip")
        sh("rm -rf " .. shq(STAGE) .. " && mkdir -p " .. shq(STAGE))
        local ok7 = extract_7z("zip")
        if not ok7 then return false end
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
        if line:sub(1,1)~="-" and line:sub(1,1)~="d" then return fail("unsafe_zip","TAR: link nao permitido") end
        if not safe_archive_path(name) then
          return fail("unsafe_zip", name)
        end
      end
    end
    if entries == 0 then return fail("bad_zip", "TAR") end
    local avail = extract_free()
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

  -- Defense in depth for all extractors, including unrar fallback. Refuse
  -- links/special files before moving anything from staging to the card.
  local staged=capture("find "..shq(STAGE).." ! -type d ! -type f -print -quit 2>/dev/null && printf '__SCAN_OK__'")
  if staged~="__SCAN_OK__" then return fail("unsafe_zip","arquivo especial na extracao") end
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
    local n=lower(it.name)
    if job.mode ~= "extract" and (job.protected[n] or (target and (n=="libs" or n=="runtimes" or n=="portmaster" or n=="portmaster.sh" or n=="gamelist.xml"))) then
      skipped[#skipped + 1] = it.name
    else
      install[#install + 1] = it
    end
  end
  if #install == 0 then return fail("empty_pkg") end

  -- Shared artwork: merge only real directories, never replace a directory
  -- or follow links. Validate the corresponding destination paths before any
  -- ordinary install writes. Non-artwork conflicts keep the existing dialog.
  local function shared_art(it)
    local n = lower(it.name)
    return job.mode ~= "extract" and it.dir and (n == "image" or n == "images")
  end
  local function art_safe(src, dst)
    return sh("find " .. shq(src) .. " -exec sh -c " .. shq([[
      src=$1; dst=$2; shift 2
      for p do
        rel=${p#"$src"}; t=$dst$rel
        [ ! -L "$t" ] || exit 1
        if [ -e "$t" ]; then
          if [ -d "$p" ]; then [ -d "$t" ] || exit 1
          else [ -f "$t" ] || exit 1; fi
        fi
      done
    ]]) .. " sh " .. shq(src) .. " " .. shq(dst) .. " {} +")
  end
  local function art_merge(src, dst)
    if not art_safe(src, dst) then return false end
    -- Copy per file through a temporary sibling: no in-place writes to
    -- existing hardlinks, no recursive removal, no unrelated file changes.
    return sh("find " .. shq(src) .. " -type d -exec sh -c " .. shq([[
      src=$1; dst=$2; shift 2
      for p do
        t=$dst${p#"$src"}
        [ ! -L "$t" ] && mkdir -p -- "$t" || exit 1
      done
    ]]) .. " sh " .. shq(src) .. " " .. shq(dst) .. " {} + && find " .. shq(src)
      .. " -type f -exec sh -c " .. shq([[
      src=$1; dst=$2; shift 2
      for p do
        t=$dst${p#"$src"}
        [ ! -L "$t" ] && { [ ! -e "$t" ] || [ -f "$t" ]; } || exit 1
        tmp=$(mktemp "${t%/*}/.ports-art.XXXXXX") || exit 1
        if ! cp -p -- "$p" "$tmp" || ! mv -f -- "$tmp" "$t"; then
          rm -f -- "$tmp"; exit 1
        fi
      done
    ]]) .. " sh " .. shq(src) .. " " .. shq(dst) .. " {} +")
  end

  if job.local_snapshot and not require("core.local_archive").check(job.local_file,job.local_snapshot) then return fail("source_changed") end
  -- 7) conflitos com o que ja esta instalado ------------------------------
  if not target_ok() then return fail("target_changed") end
  local conflicts = {}
  local function mount_safe(dst)
    if not target then return true end
    local E=require("core.environment")
    local raw=read_all("/proc/self/mountinfo")
    return raw and routing.no_mounts(dst,E.mounts(raw))
  end
  local function destination(it)
    if target then return routing.route(target,it) end
    return job.ports_dir.."/"..it.name
  end
  local function validate_destination(it,dst)
    if not target then return true end
    if not dst or not mount_safe(dst) or sh("test -L "..shq(dst)) then return false end
    if sh("test -e "..shq(dst)) then
      if it.dir then
        if not sh("test -d "..shq(dst)) then return false end
        local found=capture("find "..shq(dst).." ! -type d ! -type f -print -quit 2>/dev/null && printf '__SCAN_OK__'")
        if found~="__SCAN_OK__" then return false end
      elseif not sh("test -f "..shq(dst)) then return false end
    end
    return true
  end
  for _, it in ipairs(install) do
    local dst,role=destination(it)
    if not dst or not validate_destination(it,dst) then return fail("install_failed",it.name) end
    if job.local_snapshot then
      for _,src in ipairs(job.local_snapshot) do
        if src.path==dst or src.path:sub(1,#dst+1)==dst.."/" then return fail("source_changed") end
      end
    end
    it.dst,it.role=dst,role
    if job.reserved and job.reserved[(target and (role.."/") or "")..lower(it.name)] then
      return fail("install_failed",it.name.." (outro port registrado)")
    end
    if sh("test -e " .. shq(dst) .. " -o -L " .. shq(dst)) then
      it.exists = true
      if shared_art(it) then
        if not art_safe(root .. "/" .. it.name, dst) then
          return fail("install_failed", it.name)
        end
        log("mesclagem automatica de imagens:", it.name)
      else
        conflicts[#conflicts + 1] = target and (it.role.."/"..it.name) or it.name
      end
    end
  end
  if #conflicts > 0 and job.preapproved and not target then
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

  -- For an alternate filesystem, the extracted archive still occupies the
  -- app's card. Check actual staged bytes before any destination writes.
  if target then
    if not target_ok() then return fail("target_changed") end
    local bytes=tonumber(capture("du -sk "..shq(root).." 2>/dev/null"):match("^(%d+)"))
    local avail=free_bytes(target.data)
    if not bytes or not avail then return fail("no_space","") end
    if avail<bytes*1024+job.margin then
      return fail("no_space",string.format("%d|%d",bytes*1024+job.margin,avail))
    end
  end
  -- 8) instalacao -------------------------------------------------------------
  send({ t = "phase", phase = "install", total = #install })
  local installed, scoped = {}, {}
  for i, it in ipairs(install) do
    if not target_ok() then return fail("target_changed") end
    local src = root .. "/" .. it.name
    local dst = it.dst
    if not validate_destination(it,dst) then return fail("install_failed",it.name) end
    if target and not shared_art(it) and not it.exists and sh("test -e "..shq(dst)) then return fail("install_failed",it.name) end
    local okmv
    if shared_art(it) then
      okmv = art_merge(src, dst)
    elseif target and it.exists and it.dir then
      okmv=art_merge(src,dst)
    elseif it.exists and it.dir and sh("test -d " .. shq(dst) .. " -a ! -L " .. shq(dst)) then
      -- Atualizacao: mescla, mantendo arquivos extras do usuario (saves, dados do jogo)
      okmv = sh("cp -a " .. shq(src) .. "/. " .. shq(dst) .. "/ 2>/dev/null || cp -rf "
        .. shq(src) .. "/. " .. shq(dst) .. "/")
    else
      if it.exists and not target then sh("rm -rf " .. shq(dst)) end
      okmv = sh("mv -f " .. shq(src) .. " " .. shq(dst))
    end
    if not okmv then
      return fail("install_failed", it.name)
    end
    installed[#installed + 1] = it.name
    if target and not shared_art(it) then scoped[#scoped+1]={root=it.role,name=it.name} end
    send({ t = "progress", phase = "install", done = i, total = #install })
  end

  -- scripts executaveis
  for _, it in ipairs(install) do
    if not target_ok() then return fail("target_changed") end
    if not it.dir and lower(it.name):match("%.sh$") then
      sh("chmod +x " .. shq(it.dst) .. " 2>/dev/null")
    end
  end
  -- RAR/7z feitos no Windows nao guardam a permissao de execucao:
  -- devolve +x aos scripts .sh e aos binarios ELF dentro das pastas do port
  if fmt ~= "zip" and job.mode ~= "extract" then
    for _, it in ipairs(install) do
      if not target_ok() then return fail("target_changed") end
      local name,d=it.name,it.dst
      if not (lower(name) == "image" or lower(name) == "images") and sh("test -d " .. shq(d) .. " -a ! -L " .. shq(d)) then
        -- pastas precisam de permissao de acesso (x) para o usuario do console
        sh("find " .. shq(d) .. " -type d -exec chmod u+rwx,go+rx {} + 2>/dev/null")
        sh("find " .. shq(d) .. " -type f \\( -name '*.sh' -o ! -name '*.*' -o -name '*.bin' -o -name '*.aarch64' -o -name '*.arm64' -o -name '*.elf' \\) "
          .. "-exec sh -c 'for f; do case \"$f\" in *.sh) chmod +x \"$f\";; *) [ \"$(head -c 4 \"$f\" 2>/dev/null)\" = \"$(printf \"\\177ELF\")\" ] && chmod +x \"$f\";; esac; done' sh {} + 2>/dev/null")
      end
    end
  end
  if not target_ok() then return fail("target_changed") end
  sh("sync")

  -- 9) limpeza (remove o ZIP temporario e a pasta de trabalho) ----------------
  cleanup()
  local deleted = false
  if job.local_file and job.delete_source and not target and
      (not job.local_snapshot or require("core.local_archive").check(job.local_file,job.local_snapshot)) then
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
  send({ t = "done", remote_verified = not job.local_file, entries = installed, target_entries = target and scoped or nil, skipped = skipped, deleted = deleted, source = source, porthub = porthub_txt })
end

local okrun, err = pcall(run)
if not okrun then
  log("falha interna:", err)
  pcall(cleanup)
  send({ t = "error", code = "internal", detail = tostring(err) })
end
