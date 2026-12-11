-- =============================================================================
--  Registro dos ports instalados pelo hub (installed.json no diretorio de dados)
--  Tambem detecta ports instalados por fora (PortMaster/KMP/manual) pelo nome
--  do script .sh, do mesmo jeito que o KMP faz.
-- =============================================================================
local L = require("lib.i18n").L
local json = require("lib.json")
local U = require("lib.util")
local C = require("config")
local Scan = require("core.scan")
local Storage = require("core.portstorage")
local Paths = require("core.ports_paths")

local M = { data = {}, cache = {} }
local FILE = "installed.json"

function M.load()
  local ok, text = pcall(love.filesystem.read, FILE)
  if ok and text then
    local d = json.decode(text)
    if type(d) == "table" then M.data = d end
  end
  M.cache = {}
end

function M.save()
  pcall(love.filesystem.write, FILE, json.encode(M.data, true))
end

-- O registro guarda o cartao escolhido (versoes antigas sem esse campo
-- continuam usando a pasta de ports ativa).
local function record_dir(rec)
  local dir = type(rec) == "table" and rec.ports_dir or nil
  if Paths.token(dir) or (dir and Storage.card_for and Storage.card_for(dir)) then return dir end
  if not dir and Paths.token(C.PORTS_DIR) then return C.PORTS_DIR end
  return nil
end

function M.record(p, entries, ports_dir, files,scripts_dir)
  local old=M.data[p.id]
  local dir=ports_dir or C.PORTS_DIR
  local copies=type(old)=="table" and old.copies or nil
  copies=type(copies)=="table" and copies or {}
  if type(old)=="table" then
    local old_dir=record_dir(old)
    if old_dir and old_dir~=dir then
      local previous={}
      for k,v in pairs(old) do if k~="copies" then previous[k]=v end end
      copies[old_dir]=previous
    end
  end
  copies[dir]=nil
  M.data[p.id] = {
    copies=copies,
    name = p.name,
    version = p.version,
    entries = entries,
    files = files,
    scripts_dir = scripts_dir,
    ports_dir = ports_dir or C.PORTS_DIR,
    date = os.date("%Y-%m-%d %H:%M"),
  }
  M.save()
  M.cache[p.id] = nil
  M.location_cache={}
end

-- Registro por pasta: preservar outra cópia quando um port é instalado em
-- ambos os cartões. Registros antigos continuam válidos sem migração.
function M.record_at(id,dir)
  local rec=M.data[id]
  if type(rec)~="table" then return nil end
  if record_dir(rec)==dir then return rec end
  local other=type(rec.copies)=="table" and rec.copies[dir]
  if type(other)=="table" and record_dir(other)==dir then return other end
end
function M.remove_at(id,dir)
  local rec=M.data[id]
  if not M.record_at(id,dir) then return false end
  local copies=type(rec.copies)=="table" and rec.copies or {}
  if record_dir(rec)==dir then
    local next_dir,next_rec=next(copies)
    if next_dir then copies[next_dir]=nil;next_rec.copies=copies;M.data[id]=next_rec
    else M.data[id]=nil end
  else copies[dir]=nil end
  M.save()
  M.cache={};M.location_cache={}
  return true
end
local function scoped(p)
  if not p.mine_card then return nil end
  local snap=M.storage_scans and M.storage_scans[p.mine_card]
  if Storage.path(p.mine_card)~=p.mine_dir or not snap or not snap.by_script[p.mine_script] then return nil end
  local rec=p.mine_record_id and M.record_at(p.mine_record_id,p.mine_dir)
  local items={}
  if rec then
    for _,n in ipairs(rec.entries or {}) do
      if type(n)=="string" and snap.entries[n] then items[#items+1]=n end
    end
  else
    local lp=snap.by_script[p.mine_script]
    for _,n in ipairs(lp.items or {p.mine_script}) do
      if snap.entries[n] then items[#items+1]=n end
    end
  end
  return items,rec,snap.by_script[p.mine_script]
end
function M.mine_ports(catalog)
  local by_id={}
  for _,p in ipairs(catalog or {}) do by_id[p.id]=p end
  local ids={}
  for id in pairs(M.data) do if type(id)=="string" then ids[#ids+1]=id end end
  table.sort(ids)
  local result={}
  for _,card in ipairs({"sd1","sd2"}) do
    local snap=M.storage_scans and M.storage_scans[card]
    if snap then
      local dir=snap.scan_dir or Storage.path(card)
      local owners={}
      for _,id in ipairs(ids) do
        local rec=M.record_at(id,dir)
        for _,n in ipairs(rec and rec.entries or {}) do
          if (not rec.scripts_dir or rec.scripts_dir==(snap.scan_scripts or dir)) and type(n)=="string" and snap.by_script[n] and not owners[n] then owners[n]=id end
        end
      end
      local emitted={}
      for _,lp in ipairs(snap.ports or {}) do
        if not C.PROTECTED_NAMES[lp.script:lower()] then
          local id=owners[lp.script]
          if not id or not emitted[id] then
            if id then emitted[id]=true end
            local source=id and by_id[id]
            local rec=id and M.record_at(id,dir)
            local item={}
            if source then for k,v in pairs(source) do item[k]=v end
            else
              item={id=id or ("local:"..lp.script),slug=U.slug("local_"..lp.script),is_local=true,
                name=(rec and rec.name) or lp.title,version=(rec and rec.version) or lp.version or "",
                section="games",category=L("No console"),category_id="_local",download_url="",
                cover=lp.cover or "",size_label="—",author="",notes="",install_check={}}
            end
            item.mine_card,item.mine_dir,item.mine_script=card,dir,lp.script
            item.mine_record_id=id
            item.mine_key=card..":"..(id or lp.script)
            item.mine_origin=id and "store" or "external"
            item.mine_source=id and L("Instalado pela Port Store") or
              (lp.source=="PortMaster" and "PortMaster" or L("Manual / outros"))
            if not source then
              item.short=item.mine_source
              item.description=item.mine_source.."\n\n"..L("Script: ")..lp.script..
                (lp.dir and ("\n"..L("Pasta: ")..lp.dir) or "")
            end
            result[#result+1]=item
          end
        end
      end
    end
  end
  return result
end

--- Situacao do port no console: "none" | "installed" | "update"
--- Usa o registro do hub e, se nao houver, a varredura de /roms/ports
--- (reconhece ports instalados pelo PortMaster, KMP ou copia manual).
function M.status(p)
  if p.mine_card then
    local items,rec=scoped(p)
    if not items then return "none" end
    if rec and not p.is_local and p.version and p.version~="" and rec.version and rec.version~="" and p.version~=rec.version then return "update" end
    return "installed"
  end
  if p.is_local then
    M.cache[p.id] = M.cache[p.id] or { st = "installed", found = p.local_items, by = "console" }
    return "installed"
  end
  local c = M.cache[p.id]
  if c then return c.st end
  local st, found, by = "none", nil, nil
  local rec = M.data[p.id]
  if rec and type(rec.entries) == "table" then
    local f = {}
    local dir = record_dir(rec)
    local card=dir and Storage.card_for(dir)
    local snap=M.storage_scans and M.storage_scans[card]
    local d=not M.storage_scans and card and Storage.get_cached and Storage.get_cached(card)
    local scripts=snap and snap.scan_scripts or (d and d.scripts) or dir
    local readable=card and (not M.storage_scans or snap~=nil) and (not rec.scripts_dir or rec.scripts_dir==scripts)
    for _, e in ipairs(rec.entries) do
      if readable and type(e) == "string" and not e:find("/", 1, true) and not e:find("..", 1, true)
          and ((M.storage_scans and M.storage_scans[card] and M.storage_scans[card].entries[e]) or (not M.storage_scans and U.exists(require("core.storage_layout").target(dir,scripts,e,false)))) then f[#f + 1] = e end
    end
    if #f > 0 then
      st, found, by = "installed", f, "hub"
      if p.version ~= "" and rec.version and rec.version ~= "" and rec.version ~= p.version then st = "update" end
    end
  end
  if st == "none" and M.storage_scans then
    local cards = M.location_cards(p)
    local active = Storage.card_for(C.PORTS_DIR) or "sd1"
    local chosen = cards[active] and active or (cards.sd1 and "sd1" or (cards.sd2 and "sd2" or nil))
    if chosen then
      found = Scan.find_in_snapshot(p, M.storage_scans[chosen])
      if not found then
        local recdir = M.storage_scans[chosen].scan_dir or Storage.path(chosen)
        local r = M.record_at(p.id,recdir)
        if r then
          found = {}
          for _, name in ipairs(r.entries or {}) do
            if type(name) == "string" and not name:find("/", 1, true) and M.storage_scans[chosen].entries[name] then
              found[#found + 1] = name
            end
          end
        end
      end
      st, by = "installed", "console"
    end
  end
  if st == "none" and not M.storage_scans then
    local ver
    found, ver = Scan.find(p)
    if found then
      st, by = "installed", "console"
      -- so marca atualizacao quando a versao instalada e conhecida
      if ver and ver ~= "" and p.version ~= "" and ver ~= p.version then st = "update" end
      M.console_versions = M.console_versions or {}
      M.console_versions[p.id] = ver
    end
  end
  M.cache[p.id] = { st = st, found = found, by = by }
  return st
end

-- Consulta pontual: confere o port no SD1 ou SD2 isoladamente, antes de
-- iniciar o download. Detecta tanto registros do Hub quanto instalacoes
-- manuais/PortMaster/KMP identificaveis pelos scripts ou metadados.
-- Devolve itens, versao e origem, ou nil quando nao ha evidencia suficiente.
function M.on_card(p, dir)
  if p.mine_card then
    if dir~=p.mine_dir then return nil end
    local items,rec,lp=scoped(p)
    if items then return items,rec and rec.version or lp.version,rec and "hub" or "console" end
    return nil
  end
  local d=Storage.from_path(dir)
  if not d or not d.readable then return nil end
  local rec = M.record_at(p.id,dir)
  if rec and (not rec.scripts_dir or rec.scripts_dir==(d.scripts or d.real)) and type(rec.entries) == "table" then
    local found = {}
    for _, e in ipairs(rec.entries) do
      if type(e) == "string" and e ~= "" and not e:find("/", 1, true)
          and not e:find("..", 1, true) and U.exists(require("core.storage_layout").target(dir,d.scripts,e,false)) then
        found[#found + 1] = e
      end
    end
    if #found > 0 then return found, rec.version, "hub" end
  end
  local found, version = Scan.find_in_dir(p, dir,d.scripts)
  if found and #found > 0 then return found, version, "console" end
  return nil
end

-- Inventarios lidos de cada cartão ao abrir/retornar a Meus Ports.
-- Não depende exclusivamente do installed.json: detecta também scripts
-- registrados pelo PortMaster e cópias manuais reconhecíveis.
function M.refresh_locations(display_only, freshly_scanned)
  local now=love and love.timer and love.timer.getTime and love.timer.getTime() or os.time()
  if display_only and M.storage_scans and M.scan_at and now-M.scan_at<3 then return end
  local scans = {}
  for _, card in ipairs({ "sd1", "sd2" }) do
    local d = display_only and Storage.get_cached and Storage.get_cached(card) or Storage.get(card)
    if d and d.readable then
      local snap
      if freshly_scanned and d.path==C.PORTS_DIR and Scan.current_snapshot then
        snap=Scan.current_snapshot(d.path,d.scripts)
      end
      scans[card]=snap or Scan.snapshot(d.path,d.scripts)
    end
  end
  M.storage_scans = scans
  M.scan_at=now
  if not display_only and Storage.invalidate then Storage.invalidate() end
  M.location_cache = {}
  M.cache = {}
end

function M.location_cards(p)
  if p.mine_card then return scoped(p) and {[p.mine_card]=true} or {} end
  if p.is_local then return p.local_cards or {} end
  if not M.storage_scans then return {} end
  M.location_cache = M.location_cache or {}
  if M.location_cache[p.id] then return M.location_cache[p.id] end
  local cards = {}
  for _, card in ipairs({ "sd1", "sd2" }) do
    local snap = M.storage_scans[card]
    if snap then
      local dir = snap.scan_dir or Storage.path(card)
      local rec=M.record_at(p.id,dir)
      local found = Scan.find_in_snapshot(p, snap)
      if found and #found > 0 then cards[card] = true end
      if not cards[card] and rec and record_dir(rec) == dir and type(rec.entries) == "table" then
        for _, name in ipairs(rec.entries) do
          if type(name) == "string" and name ~= "" and not name:find("/", 1, true)
              and not name:find("..", 1, true) and snap.entries[name] then
            cards[card] = true; break
          end
        end
      end
    end
  end
  M.location_cache[p.id] = cards
  return cards
end

function M.location_label(p)
  local cards = M.location_cards(p)
  if cards.sd1 and cards.sd2 then return "SD1 + SD2" end
  if cards.sd1 then return "SD1" end
  if cards.sd2 then return "SD2" end
  return nil
end

--- Pasta de ports em que o hub instalou este jogo; sem registro, pasta ativa.
function M.installed_dir(p)
  if p.mine_dir then return p.mine_dir end
  if p.is_local and p.local_cards then
    if p.local_cards.sd1 then return Storage.path("sd1") end
    if p.local_cards.sd2 then return Storage.path("sd2") end
  end
  local rec = M.data[p.id]
  if rec then
    local dir = record_dir(rec)
    local card=dir and Storage.card_for(dir)
    if card and not M.storage_scans then return dir end
    local cards = M.location_cards(p)
    if card and cards[card] then return dir end
    -- Um registro antigo pode apontar para um cartão já removido.
  end
  if M.storage_scans then
    local cards = M.location_cards(p)
    local active=Storage.card_for(C.PORTS_DIR)
    if active and cards[active] then return Storage.path(active) end
    if cards.sd1 then return Storage.path("sd1") end
    if cards.sd2 then return Storage.path("sd2") end
  end
  return Storage.path("sd1")
end

--- Itens encontrados no console para este port (lista de nomes) e a origem
function M.found(p)
  if p.mine_card then
    local items,rec=scoped(p)
    return items,rec and "hub" or "console"
  end
  M.status(p)
  local c = M.cache[p.id]
  return c and c.found, c and c.by
end

function M.installed_version(p)
  if p.mine_card then local _,rec,lp=scoped(p);return rec and rec.version or (lp and lp.version) end
  local rec = M.data[p.id]
  if rec and rec.version and rec.version ~= "" then return rec.version end
  return M.console_versions and M.console_versions[p.id] or nil
end

--- Ports do cartao que NAO correspondem a nenhum port do catalogo
--- (instalados pelo PortMaster, KMP ou manualmente). Viram itens "locais".
function M.local_ports(catalog_ports)
  -- Meus Ports: une os scripts de SD1 e SD2 sem duplicar o mesmo
  -- port, mas guarda a localização de cada cópia separadamente.
  if M.storage_scans then
    local used = { sd1 = {}, sd2 = {} }
    local by_name = {sd1={},sd2={}}
    for _,card in ipairs({"sd1","sd2"}) do
      local snap=M.storage_scans[card]
      local function add(name,script)
        if not name then return end
        local list=by_name[card][name] or {}
        by_name[card][name]=list;list[#list+1]=script:lower()
      end
      for _,lp in ipairs(snap and snap.ports or {}) do
        add(lp.script,lp.script)
        if lp.dir~=lp.script then add(lp.dir,lp.script) end
      end
    end
    for _, p in ipairs(catalog_ports) do
      for _, card in ipairs({ "sd1", "sd2" }) do
        local items = Scan.find_in_snapshot(p, M.storage_scans[card])
        for _, name in ipairs(items or {}) do
          if name:lower():match("%.sh$") then used[card][name:lower()] = true end
          for _,script in ipairs(by_name[card][name] or {}) do used[card][script]=true end
        end
      end
    end
    local grouped, order = {}, {}
    for _, card in ipairs({ "sd1", "sd2" }) do
      local snap = M.storage_scans[card]
      for _, lp in ipairs(snap and snap.ports or {}) do
        if not used[card][lp.script:lower()] then
          local key = lp.script:lower()
          local group = grouped[key]
          if not group then
            group = { source = lp, cards = {} }
            grouped[key] = group
            order[#order + 1] = key
          end
          group.cards[card] = true
        end
      end
    end
    local result = {}
    for _, key in ipairs(order) do
      local group = grouped[key]
      local lp = group.source
      local desc = L("Port encontrado no cartão SD, instalado fora da loja (") .. lp.source .. ").\n\n"
        .. L("Script: ") .. lp.script .. (lp.dir and (L("\nPasta: ") .. lp.dir) or "")
        .. L("\n\nEle não está no catálogo da loja, por isso não pode ser baixado ou atualizado por aqui.")
      result[#result + 1] = {
        id = "local:" .. lp.script,
        slug = U.slug("local_" .. lp.script),
        is_local = true, local_cards = group.cards,
        name = lp.title,
        short = L("Instalado no console • ") .. lp.source,
        description = desc,
        category = L("No console"),
        category_id = "_local", section = "games",
        version = lp.version or "", size_label = "—",
        download_url = "", cover = lp.cover or "", author = "", notes = "",
        install_check = {}, local_items = lp.items,
      }
    end
    return result
  end

  local used = {}
  for _, p in ipairs(catalog_ports) do
    if M.status(p) ~= "none" then
      local f = M.found(p)
      for _, n in ipairs(f or {}) do used[n] = true end
    end
  end
  local out = {}
  for _, lp in ipairs(Scan.ports) do
    if not used[lp.script] then
      local desc = L("Port encontrado no cartão SD, instalado fora da loja (") .. lp.source .. ").\n\n"
        .. L("Script: ") .. lp.script .. (lp.dir and (L("\nPasta: ") .. lp.dir) or "")
        .. L("\n\nEle não está no catálogo da loja, por isso não pode ser baixado ou atualizado por aqui.")
      out[#out + 1] = {
        id = "local:" .. lp.script,
        slug = U.slug("local_" .. lp.script),
        is_local = true,
        name = lp.title,
        short = L("Instalado no console • ") .. lp.source,
        description = desc,
        category = L("No console"),
        category_id = "_local",
        version = lp.version or "",
        size_label = "—",
        download_url = "",
        cover = lp.cover or "",
        author = "", notes = "",
        install_check = {}, local_items = lp.items,
      }
    end
  end
  return out
end

function M.invalidate() M.cache = {}; M.storage_scans = nil; M.location_cache = {}; if Storage.invalidate then Storage.invalidate() end end

--- Reexamina a pasta de ports (depois de instalar, ao voltar para a loja etc.)
function M.rescan(force)
  local before = Scan.time
  local d=Storage.get_cached and Storage.get_cached("sd1")
  Scan.refresh(force,d and d.readable and d.path or nil,d and d.readable and d.scripts or nil)
  local refreshed=force or Scan.time~=before
  if refreshed or not M.storage_scans then M.refresh_locations(not force,refreshed) end
end

return M
