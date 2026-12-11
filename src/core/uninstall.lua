-- =============================================================================
--  Exclusao de um jogo instalado (Meus Ports, botao X)
--
--  Reaproveita a identificacao de ports ja existente (registro do hub + varredura
--  de /roms/ports) e so permite excluir quando os arquivos do jogo estao
--  identificados com SEGURANCA:
--    - registro do hub (o hub sabe exatamente o que instalou), ou
--    - itens declarados pelo PortMaster (port.json) ou por um arquivo .port, ou
--    - a pasta declarada no GAMEDIR= do proprio script.
--  Uma pasta reconhecida apenas pelo nome parecido NAO basta.
--  Nunca apaga: a pasta /roms/ports, PortMaster, runtimes/bibliotecas, o proprio
--  hub, pastas usadas por outro jogo ou qualquer coisa fora de /roms/ports.
-- =============================================================================
local L = require("lib.i18n").L
local C = require("config")
local U = require("lib.util")
local Scan = require("core.scan")
local Manifest = require("core.manifest")

local X = { job = nil, seq = 0 }

-- nomes que nunca sao apagados, mesmo que algum metadado os cite
local NEVER = {
  ["r36sporthub"] = true, ["portmaster"] = true, ["portmaster.sh"] = true, ["r36sportsbrstore"] = true, ["r36sportsbrstore_experimental"] = true, ["r36sportsbr store.sh"] = true, ["r36s ports br store.sh"] = true, ["r36s port hub.sh"] = true, ["r36sportsbr store experimental.sh"] = true, ["r36s ports br store experimental.sh"] = true,
  ["gamelist.xml"] = true, ["images"] = true, ["videos"] = true, ["manuals"] = true,
  ["libs"] = true, ["runtimes"] = true, ["ports"] = true, ["bios"] = true, ["themes"] = true,
  ["tools"] = true, ["roms"] = true, ["roms2"] = true, ["."] = true, [".."] = true,
}

local function valid_name(n)
  return type(n) == "string" and n ~= "" and not n:find("/") and not n:find("%z") and not NEVER[n:lower()]
    and not C.PROTECTED_NAMES[n:lower()]
end

local function mounts()
  local t = {}
  local s = U.read_file("/proc/mounts") or ""
  for line in s:gmatch("[^\n]+") do
    local mp = line:match("^%S+%s+(%S+)")
    if mp then t[#t + 1] = (mp:gsub("\\040", " ")) end
  end
  return t
end

-- Cria o plano exclusivamente para o cartao escolhido, inclusive para ports
-- manuais, de PortMaster e de outros instaladores, sem depender do installed.json.
-- Nenhum alvo e apagado aqui: esta funcao e apenas leitura.
function X.plan(p, selected_dir)
  local Storage = require("core.portstorage")
  local dir = selected_dir or Manifest.installed_dir(p)
  local card = Storage.card_for(dir)
  if not card then return nil, L("Selecione SD1 ou SD2 para desinstalar.") end
  local sd = Storage.get(card)
  if not sd or not sd.readable then
    return nil, L("O cartao selecionado nao esta montado separadamente: ") .. card
  end
  if not U.exec_ok("test -w " .. U.shq(dir)) then
    return nil, L("Sem permissao para remover arquivos no ") .. card
  end
  local base = U.trim(U.capture("readlink -f " .. U.shq(dir) .. " 2>/dev/null") or "")
  if (not sd.mount_id and not require("core.ports_paths").canonical_card(base)) or base~=sd.real or not U.is_dir(base) then
    return nil, L("Caminho de instalacao nao seguro. Nada foi apagado.")
  end
  local snap = Scan.snapshot(dir,sd.scripts)
  if not snap then return nil, L("Nao foi possivel verificar os arquivos do cartao.") end

  local found, by = {}, "console"
  if p.mine_card then
    if p.mine_dir~=dir or not snap.by_script[p.mine_script] then return nil,L("Port não encontrado no cartão selecionado.") end
    found={p.mine_script}
  elseif p.is_local then
    -- O ID de ports locais contem o nome EXATO do .sh; nao usar a lista de
    -- itens do outro cartao para evitar excluir pastas diferentes.
    local script = type(p.id) == "string" and p.id:match("^local:(.+)$")
    if script and snap.by_script[script] then found = { script } end
  else
    found = Scan.find_in_snapshot(p, snap) or {}
  end
  local record_id=p.mine_card and p.mine_record_id or (not p.mine_card and p.id or nil)
  local rec=record_id and Manifest.record_at(record_id,dir)
  if rec and rec.scripts_dir and rec.scripts_dir~=(sd.scripts or sd.real) then
    return nil,L("Arquivos alterados. Confira novamente antes de remover.")
  end
  if p.mine_card and p.mine_record_id then
    local match=false
    for _,n in ipairs(rec and rec.entries or {}) do if n==p.mine_script then match=true end end
    if not match then return nil,L("Arquivos alterados. Confira novamente antes de remover.") end
  end
  if rec and type(rec.entries) == "table" then
    local recorded = {}
    local has_sh = false
    for _, n in ipairs(rec.entries) do
      if type(n) == "string" and snap.entries[n] then
        recorded[#recorded + 1] = n
        if n:lower():match("%.sh$") and snap.entries[n] == "file" then has_sh = true end
      end
    end
    if has_sh then found, by = recorded, "hub" end
  end
  if not found or #found == 0 then
    return nil, L("Nenhum script deste port foi localizado no ") .. card, { nothing = true }
  end
  local targets, set, scripts, evidence = {}, {}, {}, {}
  local preserved, preserved_set = {}, {}
  local function add(n)
    if type(n) == "string" and snap.entries[n] and not set[n] then
      -- The top-level EmulationStation artwork directory is shared.
      -- Preserve it even if an old installation manifest or port.json
      -- lists it. Never send this directory (or any of its contents) to rm.
      if n:lower()=="images" and snap.entries[n]=="dir" then
        if not preserved_set[n] then
          preserved_set[n]=true
          preserved[#preserved+1]=n
        end
        return
      end
      set[n] = true
      targets[#targets + 1] = n
    end
  end
  for _, n in ipairs(found) do
    if type(n) == "string" and n:lower():match("%.sh$") and snap.entries[n] == "file" then
      scripts[#scripts + 1] = n
    end
  end
  if #scripts == 0 then
    return nil, L("O arquivo .sh nao foi identificado com seguranca. Nada foi apagado.")
  end
  if by == "hub" then
    for _, n in ipairs(found) do add(n) end
    evidence[#evidence + 1] = L("registro de instalacao da loja")
  end
  for _, sh in ipairs(scripts) do
    add(sh)
    local lp = snap.by_script[sh]
    if lp then
      if lp.pm_items then
        for _, n in ipairs(lp.pm_items) do add(n) end
        evidence[#evidence + 1] = "port.json PortMaster"
      elseif lp.port_items then
        for _, n in ipairs(lp.port_items) do add(n) end
        evidence[#evidence + 1] = L("arquivo .port")
      elseif lp.gamedir and snap.entries[lp.gamedir] == "dir" then
        add(lp.gamedir)
        evidence[#evidence + 1] = "GAMEDIR"
      elseif lp.refdir and snap.entries[lp.refdir] == "dir" then
        add(lp.refdir)
        evidence[#evidence + 1] = L("pasta citada no script")
      elseif lp.dir and snap.entries[lp.dir] == "dir" then
        -- Nome parecido é só uma sugestão: exige seleção manual da pasta.
        if by=="hub" and set[lp.dir] then evidence[#evidence+1]=L("pasta correspondente ao .sh") end
      end
    end
  end
  -- Registro e metadados podem conter nomes indevidos: validar TUDO antes
  -- de mostrar a confirmacao ou criar uma thread de remocao.
  local selected_scripts={};for _,sh in ipairs(scripts) do selected_scripts[sh]=true end
  local function target(n)
    return require("core.storage_layout").target(base,sd.scripts,n,snap.entries[n]=="dir")
  end
  local mts = mounts()
  for _, n in ipairs(targets) do
    if snap.by_script[n] and not selected_scripts[n] then return nil,L("Arquivo protegido ou inseguro: ")..n end
    if not valid_name(n) then
      return nil, L("Arquivo protegido ou inseguro: ") .. tostring(n)
    end
    for id in pairs(Manifest.data) do
      local other=Manifest.record_at(id,dir)
      if id~=record_id and other then
        for _,name in ipairs(other.entries or {}) do if name==n then return nil,L("Arquivo protegido ou inseguro: ")..n end end
        for _,name in ipairs(other.files or {}) do if type(name)=="string" and (name==n or name:sub(1,#n+1)==n.."/") then return nil,L("Arquivo protegido ou inseguro: ")..n end end
      end
    end
    local path = target(n)
    if U.exec_ok("test -L " .. U.shq(path)) then
      return nil, L("Link simbolico nao pode ser removido por esta ferramenta: ") .. n
    end
    if snap.entries[n] == "dir" then
      for _, mp in ipairs(mts) do
        if mp == path or mp:sub(1, #path + 1) == path .. "/" then
          return nil, L("Pasta montada ou em uso: ") .. n
        end
      end
      for _, other in ipairs(snap.ports) do
        if not set[other.script] then
          local uses = other.dir == n or other.gamedir == n or other.refdir == n
          for _, it in ipairs(other.pm_items or other.port_items or {}) do
            if it == n then uses = true end
          end
          if uses then
            return nil, L("Pasta compartilhada com outro port: ") .. n
          end
        end
      end
      for id in pairs(Manifest.data) do
        local other=Manifest.record_at(id,dir)
        if id ~= record_id and other then
          for _, name in ipairs(other.entries or {}) do
            if name == n then return nil, L("Pasta registrada por outro port: ") .. n end
          end
        end
      end
    end
  end
  local sizes = {}
  for _, n in ipairs(targets) do
    local kb = tonumber((U.capture("timeout 4 du -sk " .. U.shq(target(n)) .. " 2>/dev/null") or ""):match("^(%d+)"))
    sizes[n] = kb and kb * 1024 or nil
  end
  table.sort(targets, function(a, b)
    local da, db = snap.entries[a] == "dir", snap.entries[b] == "dir"
    if da ~= db then return not da end
    return a:lower() < b:lower()
  end)
  local has_dir = false
  local expected
  for _, n in ipairs(targets) do if snap.entries[n] == "dir" then has_dir = true end end
  for _, sh in ipairs(scripts) do
    local lp = snap.by_script[sh]
    expected = expected or (lp and (lp.gamedir or lp.refdir or lp.dir))
  end
  return { port = p, record_id=record_id, base = base, selected_dir = dir, device=sd.device, scripts_base=sd.scripts or base, layout=Storage.layout and Storage.layout(sd), scan = snap, targets = targets,
    sizes = sizes, evidence = evidence, scripts = scripts, set = set, preserved = preserved,
    missing_dir = not has_dir, expected_dir = expected,
    is_dir = function(n) return snap.entries[n] == "dir" end }
end

--- Pasta escolhida a mao para um port cujo .sh existe mas a pasta nao foi
--- localizada. So aceita uma pasta DIRETAMENTE dentro da pasta de ports, que
--- nao seja link, protegida, montada ou usada por outro jogo.
--- Devolve nome (relativo a pasta de ports) ou nil, motivo
function X.check_folder(plan, abs)
  if type(abs) ~= "string" or abs == "" then return nil, L("Nenhuma pasta escolhida.") end
  abs = abs:gsub("/+$", "")
  local name = abs:match("([^/]+)$")
  local parent = abs:match("^(.*)/[^/]+$") or ""
  if abs == "" or abs == "/" or not name then return nil, L("A raiz do cartão não pode ser apagada.") end
  if U.exec_ok("test -L " .. U.shq(abs)) then
    return nil, L("A pasta escolhida é um link simbólico. Por segurança, ela não é apagada.")
  end
  if not U.is_dir(abs) then return nil, L("A pasta escolhida não existe mais.") end
  local rp = U.trim(U.capture("readlink -f -- " .. U.shq(parent) .. " 2>/dev/null") or "")
  if rp ~= plan.base then
    return nil, L("Só uma pasta que esteja diretamente dentro da pasta de ports pode ser apagada: ") .. plan.base
  end
  if not valid_name(name) then
    return nil, L("A pasta \"") .. name .. L("\" é protegida (sistema, PortMaster, runtimes ou o próprio hub) e não pode ser apagada.")
  end
  local real = U.trim(U.capture("readlink -f -- " .. U.shq(abs) .. " 2>/dev/null") or "")
  if real == "" or real == plan.base or real:sub(1, #plan.base + 1) ~= plan.base .. "/" then
    return nil, L("A pasta escolhida fica fora da pasta de ports.")
  end
  for _, mp in ipairs(mounts()) do
    if mp == real or mp:sub(1, #real + 1) == real .. "/" then
      return nil, L("A pasta \"") .. name .. L("\" está em uso (há algo montado nela). Nada foi apagado.")
    end
  end
  for _, other in ipairs(plan.scan.ports) do
    if not plan.set[other.script] then
      local uses = other.dir == name or other.gamedir == name or other.refdir == name
      for _, it in ipairs(other.pm_items or other.port_items or {}) do if it == name then uses = true end end
      if uses then
        return nil, L("A pasta \"") .. name .. L("\" é usada por outro jogo (\"") .. other.script .. L("\"). Nada foi apagado.")
      end
    end
  end
  for id in pairs(Manifest.data) do
    local other=Manifest.record_at(id,plan.selected_dir)
    if id~=plan.record_id and other then
      for _,n in ipairs(other.entries or {}) do if n==name then return nil,L("Pasta registrada por outro port: ")..name end end
      for _,n in ipairs(other.files or {}) do if type(n)=="string" and (n==name or n:sub(1,#name+1)==name.."/") then return nil,L("Pasta registrada por outro port: ")..name end end
    end
  end
  return name
end

--- acrescenta a pasta escolhida ao plano (depois de check_folder)
function X.add_folder(plan, name)
  if plan.set[name] then return end
  plan.set[name] = true
  plan.targets[#plan.targets + 1] = name
  plan.manual_dir = name
  plan.missing_dir = false
  plan.evidence[#plan.evidence + 1] = L("pasta escolhida manualmente")
  local out = U.capture("timeout 4 du -sk " .. U.shq(plan.base .. "/" .. name) .. " 2>/dev/null") or ""
  local kb = tonumber(out:match("^(%d+)"))
  plan.sizes[name] = kb and kb * 1024 or nil
  local is_dir = plan.is_dir
  plan.is_dir = function(n) return n == name or is_dir(n) end
end

--- limpa o registro de um jogo que nao existe mais no cartao
function X.clear_record(p)
  local had = Manifest.data[p.id] ~= nil
  if had and Manifest.data[p.id].gamelist then
    pcall(require("core.esgamelist").remove_port, Manifest.data[p.id].gamelist)
  end
  if had then Manifest.data[p.id] = nil; Manifest.save() end
  Manifest.invalidate()
  Manifest.rescan(true)
  return had
end

function X.busy() return X.job ~= nil and not X.job.finished end

function X.start(plan)
  if X.busy() then return false end
  local d=require("core.portstorage").from_path(plan.selected_dir)
  if not d or not d.available or not d.readable or d.real~=plan.base or d.device~=plan.device then
    if App and App.toast then App.toast(L("Cartão indisponível"),"warn") end
    return false
  end
  -- Refaça o plano imediatamente antes da exclusão; mudanças exigem nova confirmação.
  local fresh=X.plan(plan.port,plan.selected_dir)
  if not fresh or fresh.device~=plan.device or fresh.base~=plan.base or fresh.scripts_base~=plan.scripts_base then return false end
  if plan.manual_dir then
    local name=X.check_folder(fresh,fresh.base.."/"..plan.manual_dir)
    if not name then return false end
    X.add_folder(fresh,name)
  end
  if #fresh.targets~=#plan.targets then return false end
  for _,n in ipairs(plan.targets) do if not fresh.set[n] then return false end end
  plan=fresh
  X.seq = X.seq + 1
  local j = { plan = plan, finished = false, out = "r36sbr_del_out_" .. X.seq }
  j.ch = love.thread.getChannel(j.out)
  j.ch:clear()
  j.thread = love.thread.newThread("threads/delete_thread.lua")
  local protected={}
  for n,v in pairs(C.PROTECTED_NAMES or {}) do if v then protected[n]=true end end
  for n,v in pairs(NEVER) do if v then protected[n]=true end end
  local launchers={}
  for _,name in ipairs(plan.targets) do
    if not plan.is_dir(name) and name:lower():match("%.sh$") then launchers[name]=true end
  end
  j.thread:start({ layout=plan.layout, scripts_base=plan.scripts_base, launchers=launchers, out_channel = j.out, base = plan.base, device=plan.device, items = plan.targets, protected=protected })
  X.job = j
  U.log("excluindo:", plan.port.name, table.concat(plan.targets, ", "))
  if #(plan.preserved or {})>0 then
    U.log("desinstalacao: pastas compartilhadas preservadas:",table.concat(plan.preserved,", "))
  end
  return true
end

function X.update()
  local j = X.job
  if not j or j.finished then return end
  local err = j.thread:getError()
  if err then
    j.finished, j.ok, j.error = true, false, L("Erro interno: ") .. tostring(err)
    return
  end
  local m = j.ch:pop()
  while m do
    if m.t == "done" then
      j.finished, j.ok, j.failed = true, (#(m.failed or {}) == 0), m.failed or {}
      -- remove o registro do hub so se tudo foi apagado; atualiza a lista de instalados
      local p = j.plan.port
      -- desfaz a capa que o hub colocou no gamelist.xml (so o que ele criou)
      local rec = j.plan.record_id and Manifest.record_at(j.plan.record_id,j.plan.selected_dir)
      if j.ok and rec and rec.gamelist then
        local ok, err = pcall(require("core.esgamelist").remove_port, rec.gamelist)
        if not ok then U.log("gamelist.xml: erro ao remover a capa:", tostring(err)) end
      end
      if j.ok and rec then Manifest.remove_at(j.plan.record_id,j.plan.selected_dir) end
      Manifest.rescan(true)
      Manifest.refresh_locations()
    end
    m = j.ch:pop()
  end
  if not j.finished and not j.thread:isRunning() and j.ch:getCount()==0 then
    j.finished, j.ok, j.error = true, false, L("Erro interno: ") .. "worker ended without completion"
    Manifest.invalidate()
    Manifest.rescan(true)
  end
end

function X.clear() if X.job and X.job.finished then X.job = nil end end

return X
