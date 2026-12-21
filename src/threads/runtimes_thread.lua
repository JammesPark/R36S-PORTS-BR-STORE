-- =============================================================================
--  R36S PORTS STORE - thread de atualizacao dos runtimes do PortMaster
--
--  Estrutura real do pacote (verificada): runtimes.all.aarch64.zip contem apenas
--  arquivos *.squashfs na raiz (sem pastas). O PortMaster carrega esses arquivos
--  de <PortMaster>/libs/. O ports.json da mesma release traz md5 e tamanho de
--  cada runtime, usados para validar tudo ANTES de mexer na pasta libs.
--
--  Etapas: verificacao (internet, PortMaster, runtimes atuais) -> confirmacao
--  -> download -> validacao do ZIP -> extracao para pasta temporaria + md5
--  -> backup + troca -> limpeza. Em caso de falha na troca, o backup e restaurado.
--  Arquivos que nao sao runtimes nunca sao tocados.
-- =============================================================================
require("love.timer")

local job = ...
local Recovery=require("core.pm_recovery")
local I18N = require("lib.i18n")
I18N.set(job.lang or "pt-BR")
local L = function(t) return I18N.tr(t) end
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
  print("[runtimes] " .. require("lib.log_privacy").scrub(table.concat(t, " ")))
  io.stdout:flush()
end
local function send(m) OUT:push(m) end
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
local function free_bytes(path)
  local out = capture("df -Pk " .. shq(path) .. " 2>/dev/null | tail -n 1")
  local avail = out:match("^%S+%s+%d+%s+%d+%s+(%d+)")
  return avail and tonumber(avail) * 1024 or nil
end
local function device_of(path)
  return capture("df -P " .. shq(path) .. " 2>/dev/null | tail -n 1"):match("^(%S+)")
end

local WORK = job.tmp_dir .. "/runtimes_job"
local ZIP = WORK .. "/" .. job.zip_name
local Transfer=require("core.runtime_transfer")
local AriaProgress=require("core.aria_progress")
local base=Transfer.path(job.tmp_dir,job.individual or job.mode or "all")
local PART=base.."/data"
local PIDF, RCF = base .. "/dl.pid", base .. "/dl.rc"
local pausing=false

local cancelled = false
local function check_cancel()
  local m = IN:pop()
  while m do
    if m.t == "cancel" then cancelled = true elseif m.t=="pause" then pausing=true end
    m = IN:pop()
  end
  return cancelled
end

local staging -- pasta temporaria dentro de libs
local storage_valid -- recheck exact physical mount before cleaning staging
local function cleanup()
  sh("rm -rf " .. shq(WORK) .. " 2>/dev/null")
  if staging and storage_valid and storage_valid() then sh("rm -rf " .. shq(staging) .. " 2>/dev/null") end
end
local function fail(code, detail)
  log("ERRO", code, detail or "")
  cleanup()
  send({ t = "error", code = code, detail = detail or "" })
end
local function cancel_done()
  if not Transfer.drop(base,job.fetch_sh) then return fail("internal","writer busy") end
  log("cancelado pelo usuario")
  cleanup()
  send({ t = "cancelled" })
end

--- download bloqueante pequeno (indice/API)
local function fetch_small(url, out, maxt)
  os.remove(out)
  local rcf, pidf = out .. ".rc", out .. ".pid"
  sh("sh " .. shq(job.fetch_sh) .. " get " .. shq(url) .. " " .. shq(out) .. " " .. shq(pidf) .. " "
    .. shq(rcf) .. " " .. tostring(maxt or 60) .. " >/dev/null 2>&1")
  local rc = tonumber((read_all(rcf) or ""):match("%d+") or "1")
  os.remove(rcf); os.remove(pidf)
  return rc == 0 and (fsize(out) or 0) > 0, rc
end

-- Same fetch.sh persistent/guarded protocol and stop handshake as the port installer.
local function fetch_big(url,expected,sha)
  local saved=fsize(PART) or 0
  local function writer_idle() return Transfer.idle(base,job.fetch_sh) end
  local function fetch_pass()
    os.remove(RCF); os.remove(PIDF); os.remove(PIDF..".stop"); os.remove(PIDF..".go")
    local strict=" 0 4 persistent guarded"
    local cmd="FETCH_ARIA_SHA256="..shq(sha).." FETCH_ARIA_SIZE="..shq(tostring(expected))..
      " sh "..shq(job.fetch_sh).." get "..shq(url).." "..shq(PART).." "
      ..shq(PIDF).." "..shq(RCF)..strict
    -- The supervisor also records abnormal shell exits. A missing rc file
    -- must never be interpreted as success just because bytes reached 99%.
    local wrapper="( "..cmd.."; rc=$?; test -s "..shq(RCF).." || echo $rc > "..shq(RCF).." )"
    if not sh(wrapper.." 2>&1 | "..require("lib.log_privacy").native_filter(job.fetch_sh).." >"..shq(base.."/fetch.log").." &") then return 1 end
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
      local done = AriaProgress.update(PART,base.."/fetch.log",fsize(PART) or 0,expected)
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
  return rc
end

local function release_hash(url,size)
  local tag=url:match("^https://github%.com/PortsMaster/PortMaster%-New/releases/download/([%w_.%-]+)/[^/]+$")
  if not tag then return "" end
  local hash=Transfer.digest(read_all(WORK.."/releases.json") or "",url,size)
  if not hash and fetch_small("https://api.github.com/repos/PortsMaster/PortMaster-New/releases/tags/"..tag,WORK.."/tag.json",12) then
    hash=Transfer.digest(read_all(WORK.."/tag.json") or "",url,size)
  end
  return hash or ""
end

-- md5 de um arquivo (md5sum do coreutils/busybox)
local function md5(path)
  return (capture("md5sum " .. shq(path) .. " 2>/dev/null"):match("^(%x+)") or ""):lower()
end

-- ---------------------------------------------------------------------------
local function run()
  send({ t = "phase", phase = "check", label = L("Localizando o PortMaster") })
  cleanup()
  if not sh("mkdir -p " .. shq(WORK)) then return fail("no_write", job.tmp_dir) end
  for _, c in ipairs({ "md5sum" }) do
    if not sh("command -v " .. c .. " >/dev/null 2>&1") then return fail("missing_tool", c) end
  end

  -- Use the same selected installation as the UI, not a second score.
  local pm=job.pm_dirs and job.pm_dirs[1]
  if not pm or require("core.environment").pm_paths()[1]~=pm then return fail("no_pm") end
  local E=require("core.environment")
  local physical,signature=E.runtime_storage(pm)
  if not physical then return fail("storage_unconfirmed",tostring(signature)) end
  local LIBS = physical .. "/libs"
  storage_valid=function()
    if E.pm_paths()[1]~=pm then return false end
    local p,sig=E.runtime_storage(pm)
    return p==physical and sig==signature
  end
  log("PortMaster:", pm,"destino físico:",physical)
  log("runtimes: armazenamento confirmado",signature)
  send({ t = "info", pm = pm, libs = LIBS })
  if check_cancel() then return cancel_done() end

  local stage_path=LIBS.."/.porthub_staging"
  local journal=LIBS.."/.porthub_rt_recovery"
  local function rt_destination(n)
    if n:match("^[%w_.%-]+%.squashfs$") or n:match("^[%w_.%-]+%.squashfs%.md5$") then
      if not n:find("..",1,true) then return LIBS.."/"..n end
    end
  end
  local function recovery_options()
    return {root=LIBS,journal=journal,signature=signature,guard=storage_valid,
      destination=rt_destination,backup=function(_,n) return journal.."/backup/"..n end}
  end
  local function clean_verified()
    if not storage_valid() or sh("test -L "..shq(journal)) or sh("test -L "..shq(stage_path)) then return false end
    return sh("rm -rf "..shq(stage_path).." "..shq(journal)) and storage_valid()
  end
  local legacy= capture("find "..shq(LIBS).." -mindepth 1 -maxdepth 1 -name '.porthub_backup_*' -print 2>/dev/null | head -n 1")~=""
  if legacy then return fail("recovery_required",LIBS) end
  if job.mode=="recover" then
    local has_journal=Recovery.exists(journal)
    local has_stage=Recovery.exists(stage_path)
    if not has_journal and not has_stage then
      cleanup();return send({t="done",nothing=true,recovery=true,libs=LIBS})
    end
    send({t="confirm",recovery=true,libs=LIBS})
    local yes
    while yes==nil do
      local m=IN:demand(0.5)
      if m then if m.t=="answer" then yes=m.yes and true or false elseif m.t=="cancel" then yes=false end end
    end
    if not yes then return cancel_done() end
    send({t="phase",phase="install"})
    local state=read_all(journal.."/state")
    if not has_journal then
      if sh("test -L "..shq(stage_path)) or read_all(stage_path.."/.mount")~=signature then return fail("recovery_required",stage_path) end
    elseif state=="done\n" then
      -- A completed transaction can only be cleaned on its original mount.
      local raw=read_all(journal.."/transaction.json")
      local ok,d=pcall(require("lib.json").decode,raw or "")
      if not ok or type(d)~="table" or d.format~=1 or d.signature~=signature then return fail("recovery_required",journal) end
    elseif state~="applying\n" or not Recovery.restore(recovery_options()) then
      return fail("recovery_required",journal)
    end
    if not clean_verified() then return fail("recovery_required",journal) end
    cleanup();return send({t="done",recovery=true,libs=LIBS})
  end
  if Recovery.exists(journal) or Recovery.exists(stage_path) then return fail("recovery_required",journal) end
  -- 2) URL (fixa ou mais recente) + indice com md5/tamanho
  local zip_url, index_url = job.zip_url, job.index_url
  if job.auto_latest and job.api_url ~= "" then
    send({ t = "phase", phase = "check", label = L("Procurando a versão mais recente") })
    local api = WORK .. "/releases.json"
    if fetch_small(job.api_url, api, 30) then
      local text = read_all(api) or ""
      local pat = '"browser_download_url"%s*:%s*"(https://github%.com/PortsMaster/PortMaster%-New/releases/download/([%w_.%-]+)/' .. job.zip_name:gsub("%.", "%%.") .. ')"'
      local u, tag = text:match(pat)
      if u then
        zip_url = u
        index_url = u:gsub("/[^/]+$", "/ports.json")
        log("versao mais recente:", tag)
      end
    end
  end

  send({ t = "phase", phase = "check", label = L("Verificando a conexão com a internet") })
  local INDEX = WORK .. "/ports.json"
  local got, rc = fetch_small(index_url, INDEX, 90)
  if not got then
    if rc == 22 then return fail("index_missing", index_url) end
    return fail("no_internet", tostring(rc))
  end
  local text = read_all(INDEX) or ""
  local index=require("core.runtime_catalog").parse_index(text,job.arch,job.individual)
  if not index then return fail("bad_index") end
  text=nil
  local names = {}
  for n in pairs(index) do names[#names + 1] = n end
  table.sort(names)
  if #names == 0 then return fail("bad_index") end
  if check_cancel() then return cancel_done() end

  -- 3) compara com os runtimes instalados (tamanho, depois md5)
  local todo, uptodate, newc, updc = {}, {}, 0, 0
  for i, n in ipairs(names) do
    send({ t = "progress", phase = "check", done = i - 1, total = #names, label = L("Conferindo runtimes instalados") })
    local cur = LIBS .. "/" .. n
    local regular = sh("test -f "..shq(cur).." && ! test -L "..shq(cur))
    local s = regular and fsize(cur) or nil
    local e = index[n]
    if not s and not Recovery.exists(cur) then
      todo[#todo + 1] = { name = n, kind = "new" }
      newc = newc + 1
    elseif s ~= e.size or md5(cur) ~= e.md5 then
      todo[#todo + 1] = { name = n, kind = "update" }
      updc = updc + 1
    else
      uptodate[#uptodate + 1] = n
    end
    if check_cancel() then return cancel_done() end
  end
  send({ t = "progress", phase = "check", done = #names, total = #names })
  -- Verification is independent of the package download. No HEAD request,
  -- extraction, confirmation or filesystem modification in libs here.
  if job.mode=="verify" then
    if not storage_valid() then return fail("storage_unconfirmed","mount_changed") end
    cleanup()
    return send({t="done",verified=true,total=#names,ok=#uptodate,new=newc,update=updc,pending=todo,libs=LIBS})
  end
  if #todo == 0 and job.mode~="popular" then
    Transfer.drop(base,job.fetch_sh)
    cleanup()
    send({ t = "done", uptodate = true, total = #names, libs = LIBS })
    return
  end

  -- 4) espaco: ZIP na pasta temporaria + runtimes novos na pasta libs
  local zip_size = tonumber(capture("sh " .. shq(job.fetch_sh) .. " head " .. shq(zip_url) .. " 2>/dev/null"):match("(%d+)"))
  if not zip_size or zip_size<=0 then return fail("no_internet", "sem tamanho do pacote") end
  if job.individual and zip_size~=index[job.individual].size then return fail("size_mismatch",job.individual) end
  if check_cancel() then return cancel_done() end
  if not Transfer.idle(base,job.fetch_sh) then return fail("internal","writer busy") end
  local sha=release_hash(zip_url,zip_size)
  local stamp=table.concat({tostring(zip_size),signature,md5(INDEX),zip_url:match("^https://github%.com/PortsMaster/PortMaster%-New/releases/download/[%w_.%-]+/[%w_.%-]+$") or "override"},"\n")
  local prior=read_all(base.."/resume")
  local function pause(reason)
    local n,total=Transfer.saved(base)
    cleanup()
    send({t="paused",done=n or 0,total=total or zip_size,detail=reason})
  end
  if prior then
    local old,oldhash=prior:match("^(.*)\n(%x*)$")
    if old~=stamp or (oldhash~="" and sha~="" and oldhash~=sha) or (fsize(PART) or 0)>zip_size then
      return pause("Pacote ou destino mudou. Cancele e reinicie.")
    end
    if sha=="" and #oldhash==64 then sha=oldhash end
  elseif not Transfer.drop(base,job.fetch_sh) then return fail("internal","writer busy") end
  local reserved=fsize(PART) or 0
  if AriaProgress.pending(PART) then
    reserved=(tonumber(capture("du -k "..shq(PART..".multi").." 2>/dev/null"):match("^%d+")) or 0)*1024
  end
  local remaining=math.max(0,zip_size-reserved)
  local need_libs = 0
  if job.mode~="popular" then
    for _, t in ipairs(todo) do need_libs = need_libs + index[t.name].size end
  end
  local space_root=sh("test -d "..shq(LIBS)) and LIBS or physical
  local same_fs = device_of(job.tmp_dir) == device_of(space_root)
  local free_tmp, free_libs = free_bytes(job.tmp_dir), free_bytes(space_root)
  if same_fs then
    if free_tmp and free_tmp < remaining + need_libs + job.margin then
      return fail("no_space", string.format("%d|%d", remaining + need_libs + job.margin, free_tmp))
    end
  else
    if free_tmp and free_tmp < remaining + job.margin then
      return fail("no_space", string.format("%d|%d", remaining + job.margin, free_tmp))
    end
    if free_libs and free_libs < need_libs + job.margin then
      return fail("no_space", string.format("%d|%d", need_libs + job.margin, free_libs))
    end
  end

  if check_cancel() then return cancel_done() end
  -- 5) autorizacao do usuario (nada e substituido sem confirmacao)
  local list = {}
  for _, t in ipairs(todo) do list[#list + 1] = "• " .. t.name .. (t.kind == "new" and L("  (novo)") or L("  (atualização)")) end
  if job.mode=="popular" then list={L("Pacote popular")};newc,updc=0,0 end
  send({ t = "confirm", new = newc, update = updc, ok = #uptodate, download = zip_size,
    package_only=job.mode=="popular", need = need_libs, libs = LIBS, items = list })
  local answer
  while answer == nil do
    local m = IN:demand(0.5)
    if m then
      if m.t == "answer" then answer = m.yes and true or false
      elseif m.t == "cancel" then cancelled=true;answer = false end
    end
  end
  if not answer then
    if prior and not cancelled then return pause() end
    return cancel_done()
  end
  if not storage_valid() then return fail("storage_unconfirmed","mount_changed") end

  if not sh("mkdir -p "..shq(base)) or not Recovery.atomic(base.."/resume",stamp.."\n"..sha) then
    return fail("no_write",base)
  end
  send({t="phase",phase="download",total=zip_size})
  local r=fetch_big(zip_url,zip_size,sha)
  if r=="cancel" then return cancel_done() end
  if r=="pause" then return pause() end
  if r=="unsafe" then return pause("Aguarde a transferência encerrar") end
  if r~=0 then
    log("download interrompido",r)
    return pause(r==33 and "Sem retomada. Cancele e reinicie" or "Transferência interrompida ("..tostring(r)..")")
  end
  if check_cancel() then return cancel_done() end
  if pausing then return pause() end
  if not storage_valid() then return pause("Restaure o cartão e destino originais") end
  if (fsize(PART) or 0)~=zip_size or AriaProgress.pending(PART) then return pause("Transferência interrompida") end
  if sha~="" and (capture("sha256sum "..shq(PART).." 2>/dev/null"):match("^%x+") or ""):lower()~=sha then
    Transfer.drop(base,job.fetch_sh)
    return fail("checksum",job.zip_name)
  end
  if not os.rename(PART,ZIP) then return fail("no_write",WORK) end
  Transfer.drop(base,job.fetch_sh)

  -- 7) integridade e estrutura do ZIP
  send({ t = "phase", phase = "validate", label = L("Verificando o pacote") })
  local got_size = fsize(ZIP) or 0
  if got_size ~= zip_size then return fail("size_mismatch", string.format("%d|%d", got_size, zip_size)) end
  local f = io.open(ZIP, "rb")
  local head = f and f:read(4) or ""
  if f then f:close() end
  if job.individual then
    if head~="hsqs" or md5(ZIP)~=index[job.individual].md5 then return fail("checksum",job.individual) end
  elseif head:sub(1, 2) ~= "PK" then return fail("not_zip") end


  local members = {}      -- nome do runtime -> caminho dentro do zip
  local ignored = 0
  local archive=require("core.runtime_zip")
  local listing,python=job.individual,false
  if not listing then listing,python=archive.list(ZIP,WORK,log) end
  local count = 0
  for line in listing:gmatch("[^\n]+") do
    count = count + 1
    if line:sub(1, 1) == "/" or line:find("%.%.") then return fail("unsafe_zip", line) end
    local base = line:match("([^/]+)$")
    if base and base:match("%.squashfs$") and not line:match("/$") then
      -- aceita na raiz ou dentro de uma pasta (ex.: libs/x.squashfs); destino e sempre libs/x
      if not line:match("^[%w_./ +%-]+$") or line:sub(1,1)=="-" then return fail("unsafe_zip",line) end
      if members[base] then return fail("dup_runtime", base) end
      members[base] = line
    else
      ignored = ignored + 1
    end
  end
  if not next(members) then return fail("bad_zip","listagem ZIP sem squashfs: "..count) end
  log(string.format("pacote: %d itens, %d ignorados (nao sao runtimes)", count, ignored))
  local missing = {}
  local final = {}
  for _, t in ipairs(todo) do
    if members[t.name] then final[#final + 1] = t else missing[#missing + 1] = t.name end
  end
  if job.mode=="popular" then
    -- Only the subset actually included in the official archive is installed.
    -- A separate confirmation lists its exact new/changed files.
    local n,u,already,need=0,0,0,0
    local rows={}
    for member in pairs(members) do
      if not index[member] then return fail("bad_index",member) end
    end
    for _,t in ipairs(final) do
      if t.kind=="new" then n=n+1 else u=u+1 end
      need=need+index[t.name].size
      rows[#rows+1]=t.name
    end
    for _,name in ipairs(uptodate) do if members[name] then already=already+1 end end
    missing={}
    if #final==0 then cleanup();send({t="done",uptodate=true,total=already,libs=LIBS});return end
    local free=free_bytes(space_root)
    if not free or free<need+job.margin then return fail("no_space",string.format("%d|%d",need+job.margin,free or 0)) end
    send({t="confirm",new=n,update=u,ok=already,download=0,need=need,libs=LIBS,items=rows})
    local yes
    while yes==nil do
      local m=IN:demand(0.5)
      if m then if m.t=="answer" then yes=m.yes and true or false elseif m.t=="cancel" then yes=false end end
    end
    if not yes then return cancel_done() end
  elseif #final == 0 or #missing>0 then return fail("nothing_in_zip") end
  if check_cancel() then return cancel_done() end

  -- 8) extracao para pasta temporaria dentro de libs + md5 de cada arquivo
  if not storage_valid() then return fail("storage_unconfirmed","mount_changed") end
  if not sh("mkdir -p "..shq(LIBS)) or not storage_valid() then return fail("no_write",LIBS) end
  if not sh("mkdir "..shq(stage_path).." 2>/dev/null") then return fail("no_write",stage_path) end
  staging=stage_path
  if not Recovery.atomic(staging.."/.mount",signature) then return fail("no_write",staging) end
  send({ t = "phase", phase = "extract", total = #final })
  for i, t in ipairs(final) do
    send({ t = "progress", phase = "extract", done = i - 1, total = #final, label = t.name })
    local dst = staging .. "/" .. t.name
    local extract_ok
    if job.individual then extract_ok=sh("cp -- "..shq(ZIP).." "..shq(dst))
    else extract_ok=archive.extract(ZIP,members[t.name],dst,index[t.name].size,python) end
    if not extract_ok then
      return fail("bad_zip", t.name)
    end
    local e = index[t.name]
    if fsize(dst) ~= e.size or md5(dst) ~= e.md5 then return fail("checksum", t.name) end
    if check_cancel() then return cancel_done() end
  end
  send({ t = "progress", phase = "extract", done = #final, total = #final })
  -- o ZIP ja nao e necessario: libera espaco antes da troca
  os.remove(ZIP)

  if not storage_valid() then return fail("storage_unconfirmed","mount_changed") end
  -- 9) backup + troca (sem cancelamento a partir daqui)
  send({ t = "phase", phase = "install", total = #final })
  -- Durable plan BEFORE moving any old file. Backups remain until commit.
  local rows={}
  for _,t in ipairs(final) do
    for _,n in ipairs({t.name,t.name..".md5"}) do
      local cur=rt_destination(n)
      if not cur or sh("test -L "..shq(cur)) or (Recovery.exists(cur) and not sh("test -f "..shq(cur))) then return fail("unsafe_zip",n) end
      local old=Recovery.exists(cur) and Recovery.hash(cur) or false
      if Recovery.exists(cur) and not old then return fail("checksum",n) end
      if n==t.name or old then
        local staged=staging.."/"..n
        if n~=t.name then
          local f=io.open(staged,"wb");if not f then return fail("no_write",staged) end
          local ok=f:write(index[t.name].md5.."  "..t.name.."\n");f:close()
          if not ok then return fail("no_write",staged) end
        end
        local new=Recovery.hash(staged)
        if not new then return fail("checksum",n) end
        rows[#rows+1]={rel=n,old=old,new=new}
      end
    end
  end
  if not storage_valid() or not sh("mkdir "..shq(journal)) or not sh("mkdir "..shq(journal.."/backup")) then return fail("recovery_required",journal) end
  if not Recovery.prepare(journal.."/transaction.json",signature,rows) or not Recovery.atomic(journal.."/state","applying\n") then return fail("recovery_required",journal) end
  local function restore()
    return Recovery.restore(recovery_options()) and clean_verified()
  end
  for i,e in ipairs(rows) do
    if not storage_valid() then return fail("recovery_required",journal) end
    local cur=LIBS.."/"..e.rel
    if sh("test -L "..shq(cur)) or (e.old and Recovery.hash(cur)~=e.old) or (not e.old and Recovery.exists(cur)) then return fail("recovery_required",journal) end
    local bk=journal.."/backup/"..e.rel
    if e.old and (not os.rename(cur,bk) or not sh("sync")) then
      local ok=restore();return fail(ok and "install_failed" or "recovery_required",ok and e.rel or journal)
    end
    if not storage_valid() then return fail("recovery_required",journal) end
    if not os.rename(staging.."/"..e.rel,cur) or Recovery.hash(cur)~=e.new then
      local ok=restore();return fail(ok and "install_failed" or "recovery_required",ok and e.rel or journal)
    end
    if job.test_fail=="interrupt" and i==1 then
      sh("sync");return send({t="error",code="recovery_required",detail=journal})
    end
    send({t="progress",phase="install",done=i,total=#rows,label=e.rel})
  end
  if not sh("sync") or not storage_valid() or not Recovery.atomic(journal.."/state","done\n") then return fail("recovery_required",journal) end
  if not clean_verified() then return fail("recovery_required",journal) end
  staging=nil
  cleanup()
  local newn, updn = 0, 0
  for _, t in ipairs(final) do if t.kind == "new" then newn = newn + 1 else updn = updn + 1 end end
  log(string.format("concluido: %d novos, %d atualizados em %s", newn, updn, LIBS))
  send({ t = "done", new = newn, update = updn, ok = #uptodate, missing = missing, libs = LIBS })
end

local okrun, err = pcall(run)
if not okrun then
  log("falha interna:", err)
  pcall(cleanup)
  send({ t = "error", code = "internal", detail = tostring(err) })
end
