-- =============================================================================
--  Catalogo de ports: leitura, validacao e normalizacao do JSON
--  Formato documentado em docs/CATALOGO.md
-- =============================================================================
local L = require("lib.i18n").L
local json = require("lib.json")
local U = require("lib.util")
local C = require("config")
local Cats = require("core.categories")
local Lang = require("core.port_language")

local Catalog = {
  ports = {},          -- lista normalizada
  by_id = {},
  categories = {},     -- { {id=, name=, count=} }
  source = "none",     -- "online" | "cache" | "local" | "example" | "none"
  title = "",
  updated = "",
  warnings = {},
  remote_url = nil,
  remote_state = "idle", -- idle | loading | ok | failed
  remote_error = "",
  news = {},
}

local function current_source() return "r36sbr" end
function Catalog.catalog_source() return current_source() end
function Catalog.catalog_source_label()
  return "R36SPORTSBR"
end
local function cache_file()
  -- Um cache por catalogo: nunca mostrar os ports de uma fonte como os da outra.
  return "catalog_cache_r36sbr.json"
end

--- texto do port no idioma atual (description/short); sem traducao, usa o original
function Catalog.text(p, field)
  local lang = require("lib.i18n").lang
  local t = p.i18n and p.i18n[lang]
  local v = t and t[field]
  local text = require("core.catalog_text")
  if not v or v == "" then v = text.translate(p, field, lang) end
  return text.hide_source(v)
end

-- Nomes amigaveis para categorias comuns (quando o catalogo nao define)
local DEFAULT_CAT_NAMES = {
  acao = "Ação", aventura = "Aventura", plataforma = "Plataforma", corrida = "Corrida",
  rpg = "RPG", tiro = "Tiro", fps = "FPS", puzzle = "Puzzle", estrategia = "Estratégia",
  luta = "Luta", esporte = "Esporte", terror = "Terror", metroidvania = "Metroidvania",
  indie = "Indie", classicos = "Clássicos", ferramentas = "Ferramentas", outros = "Outros",
}

local function str(v)
  if v == nil then return "" end
  if type(v) == "number" then
    if v % 1 == 0 then return string.format("%d", v) end
    return tostring(v)
  end
  if type(v) ~= "string" then return "" end
  return U.safe_utf8(U.trim(v))
end

--- Gera a URL a partir dos campos do catalogo (link completo ou caminho local)
local function build_url(t, direct_keys)
  for _, k in ipairs(direct_keys) do
    local v = str(t[k])
    if v ~= "" then
      if v:match("^https?://") then return (v:gsub(" ", "%%20")) end
      return v -- caminho local relativo (capas)
    end
  end
  return ""
end

local function normalize_port(raw, idx, cat_names)
  if type(raw) ~= "table" then return nil, L("item ") .. idx .. L(" nao e objeto") end
  local p = {}
  p.name = str(raw.name or raw.nome or raw.title)
  local ext=p.name:match("%.([%w]+)$")
  local url=str(raw.download_url or raw.downloadUrl or raw.url)
  local actual=(url:match("^[^?#]+") or ""):match("%.([%w]+)$")
  if ext and actual and ext:lower()==actual:lower() and ({zip=true,rar=true,["7z"]=true,tar=true,sh=true})[ext:lower()] then p.name=p.name:sub(1,-#ext-2) end
  if p.name == "" then return nil, L("item ") .. idx .. L(" sem nome") end
  p.id = str(raw.id or raw.identificador)
  if p.id == "" then p.id = U.slug(p.name) end
  p.slug = U.slug(p.id)
  p.description = str(raw.description or raw.descricao or raw.desc)
  p.short = str(raw.short or raw.resumo)
  if p.short == "" then
    p.short = p.description:match("^([^\n]+)") or ""
  end
  -- textos opcionais em outros idiomas (description_en, description_es, short_ru...)
  p.i18n = {}
  for _, lang in ipairs({ "en", "es", "ru" }) do
    local d, sh = str(raw["description_" .. lang]), str(raw["short_" .. lang])
    local notes = str(raw["notes_" .. lang])
    if d ~= "" or sh ~= "" or notes ~= "" then
      p.i18n[lang] = { description = d, short = sh ~= "" and sh or (d:match("^([^\n]+)") or ""), notes=notes }
    end
  end
  p.version = str(raw.version or raw.versao)
  p.author = str(raw.author or raw.porter or raw.autor)
  p.notes = str(raw.notes or raw.observacoes)
  p.requires_files = raw.requires_files == true or raw.requer_arquivos == true
  p.featured = raw.featured == true or raw.destaque == true
  -- ordem opcional na vitrine EM DESTAQUE (sem ela, vale a ordem do catalogo)
  p.featured_order = tonumber(raw.featured_order or raw.destaque_ordem)
  p.allow_no_script = raw.allow_no_script == true
  -- requisitos para o Verificador de compatibilidade (opcionais; nada e deduzido)
  p.compat = type(raw.compat) == "table" and raw.compat or nil
  p.attr = type(raw.attr) == "table" and raw.attr or nil
  p.pm_name = str(raw.pm_name or raw.portmaster_name)
  -- Novidades (opcionais): datas no formato AAAA-MM-DD
  p.added = str(raw.added or raw.added_at or raw.adicionado_em)
  -- Anuncio de port ainda sem download: data opcional para a aba Em Breve.
  p.announced_at = str(raw.announced_at or raw.anunciado_em)
  p.updated_at = str(raw.updated or raw.updated_at or raw.atualizado_em)
  p.changelog = str(raw.changelog or raw.notas_versao or raw.whats_new)

  local cat = str(raw.category or raw.categoria or raw.genre)
  if cat == "" then cat = "outros" end
  local test_from_cat
  p.category_id, test_from_cat = Cats.resolve(cat)
  if p.category_id == "testes_de_controles" then
    -- os tres testes continuam separados: tipo proprio dentro da categoria unica
    p.test_type = Cats.test_type(str(raw.test_type or raw.tipo_teste or raw.subtype), test_from_cat)
  end
  local official = Cats.BY_ID[p.category_id]
  p.category_key = official and official._i18n_source.name or cat_names[p.category_id] or DEFAULT_CAT_NAMES[p.category_id] or cat
  p.category = L(p.category_key)
  -- area da loja: "games" (Ports de Jogos) ou "tools" (Utilitarios & Ferramentas)
  p.section = Cats.section_of(str(raw.section or raw.area or raw.type or raw.tipo), p.category_id)
  p.pt_br = Lang.normalize(raw)

  p.size = U.parse_size(raw.size_bytes or raw.sizeBytes or raw.size or raw.tamanho)
  p.size_label = str(raw.size_label)
  if p.size_label == "" then p.size_label = p.size and U.format_bytes(p.size) or "?" end
  -- se o tamanho veio como texto aproximado ("150 MB"), nao usar para verificacao exata
  p.size_exact = type(raw.size_bytes or raw.sizeBytes or raw.size) == "number"

  p.download_url = build_url(raw, { "download_url", "downloadUrl", "url", "download", "rip_url" })
  -- informacoes extras opcionais (exibidas nos detalhes)
  p.platform = str(raw.platform or raw.plataforma)
  p.origin = str(raw.source or raw.origem)
  p.file_type = str(raw.file_type or raw.formato):upper()
  p.cover = build_url(raw, { "cover", "cover_url", "capa", "image" })
  local fallback=str(raw.cover_archive)
  if p.cover:match("^https://r36s%-ports%-br%-covers%.james%-spanico%.workers%.dev/covers/") and fallback:match("^https://archive%.org/download/[^/]+/[^/]+$") and not fallback:find("[%c%s]") then p.cover_archive=fallback end
  p.sha256 = str(raw.sha256):lower()
  p.md5 = str(raw.md5):lower()

  p.install_check = {}
  if type(raw.install_check) == "table" then
    for _, v in ipairs(raw.install_check) do
      local s = str(v)
      if s ~= "" and not s:find("%.%.") and s:sub(1, 1) ~= "/" then p.install_check[#p.install_check + 1] = s end
    end
  elseif type(raw.install_check) == "string" and raw.install_check ~= "" then
    p.install_check[1] = str(raw.install_check)
  end
  return p
end

--- Interpreta o texto JSON. Devolve (dados normalizados) ou (nil, erro)
function Catalog.parse(text)
  local data, err = json.decode(text)
  if data == nil then return nil, L("JSON inválido: ") .. tostring(err) end
  local list, meta = nil, {}
  if type(data) == "table" and data[1] ~= nil then
    list = data                         -- formato simples: lista de ports
  elseif type(data) == "table" then
    meta = data
    list = data.ports or data.games or data.jogos
  end
  if type(list) ~= "table" then return nil, L("o catálogo não tem a lista \"ports\"") end

  local cat_names, cat_order = {}, {}
  if type(meta.categories) == "table" then
    for _, c in ipairs(meta.categories) do
      if type(c) == "table" then
        local id = U.slug(str(c.id or c.name))
        cat_names[id] = str(c.name or c.nome or c.id)
        cat_order[#cat_order + 1] = id
      elseif type(c) == "string" then
        local id = U.slug(c)
        cat_names[id] = str(c)
        cat_order[#cat_order + 1] = id
      end
    end
  end

  local res = { ports = {}, by_id = {}, warnings = {}, title = str(meta.title or meta.titulo),
    updated = str(meta.updated or meta.atualizado), news = {} }
  -- lista opcional de novidades: [{ "id": "...", "type": "new"|"update", "date": "AAAA-MM-DD", "text": "..." }]
  if type(meta.news or meta.novidades) == "table" then
    for _, n in ipairs(meta.news or meta.novidades) do
      if type(n) == "table" and n.id then
        res.news[#res.news + 1] = { id = str(n.id), type = (str(n.type) == "update" or str(n.type) == "atualizacao") and "update" or "new",
          date = str(n.date or n.data), text = str(n.text or n.texto) }
      end
    end
  end
  for i, raw in ipairs(list) do
    local p, perr = normalize_port(raw, i, cat_names)
    if not p then
      res.warnings[#res.warnings + 1] = perr
    elseif res.by_id[p.id] then
      res.warnings[#res.warnings + 1] = L("id repetido ignorado: ") .. p.id
    else
      res.ports[#res.ports + 1] = p
      res.by_id[p.id] = p
    end
  end

  -- categorias: lista oficial das duas areas (sempre presente, mesmo vazia)
  -- + categorias extras que aparecerem no catalogo (na area do port)
  local counts = {}
  for _, p in ipairs(res.ports) do
    local k = p.section .. "|" .. p.category_id
    counts[k] = (counts[k] or 0) + 1
    for _,id in ipairs({Lang.ALL,Lang.DUB,Lang.SUB}) do
      if Lang.matches(p,id) then local key="games|"..id;counts[key]=(counts[key] or 0)+1 end
    end
  end
  local cats, seen = {}, {}
  for _, sec in ipairs(Cats.SECTIONS) do
    if sec.id=="games" then
      cats[#cats+1]={id=Lang.ALL,name="PT-BR",name_key="PT-BR",section="games",icon="generic",virtual=true,count=counts["games|"..Lang.ALL] or 0}
      seen["games|"..Lang.ALL]=true
    end
    for _, c in ipairs(Cats.LIST) do
      if c.section == sec.id then
        cats[#cats + 1] = { id = c.id, name = c.name, name_key = c._i18n_source.name, section = sec.id, icon = c.icon,
          count = counts[sec.id .. "|" .. c.id] or 0 }
        seen[sec.id .. "|" .. c.id] = true
      end
    end
    local extra = {}
    for _, p in ipairs(res.ports) do
      local k = p.section .. "|" .. p.category_id
      if p.section == sec.id and not seen[k] then
        seen[k] = true
        local key = cat_names[p.category_id] or p.category_key
        extra[#extra + 1] = { id = p.category_id, name = L(key), name_key = key,
          section = sec.id, icon = "generic", count = counts[k] }
      end
    end
    table.sort(extra, function(x, y) return x.name:lower() < y.name:lower() end)
    for _, c in ipairs(extra) do cats[#cats + 1] = c end
  end
  local _ = cat_order
  res.categories = cats
  return res
end

-- Atualiza rotulos sem tocar nos identificadores, nomes dos jogos ou JSON.
function Catalog.relocalize()
  for _, p in ipairs(Catalog.ports) do
    if p.category_key then p.category = L(p.category_key) end
  end
  for _, c in ipairs(Catalog.categories) do
    if c.name_key then c.name = L(c.name_key) end
  end
end

local function apply(res, source)
  Catalog.ports = res.ports
  Catalog.by_section={}
  Catalog.by_category={}
  Catalog.by_section_category={}
  Catalog.indexed_ports=res.ports
  local function append(index,key,p)
    if key==nil then return end
    local rows=index[key] or {};index[key]=rows;rows[#rows+1]=p
  end
  for _,p in ipairs(res.ports) do
    append(Catalog.by_section,p.section,p)
    append(Catalog.by_category,p.category_id,p)
    local index=Catalog.by_section_category[p.section]
    if not index then index={};Catalog.by_section_category[p.section]=index end
    append(index,p.category_id,p)
    for _,id in ipairs({Lang.ALL,Lang.DUB,Lang.SUB}) do
      if Lang.matches(p,id) and id~=p.category_id then append(Catalog.by_category,id,p);append(index,id,p) end
    end
  end
  Catalog.by_id = res.by_id
  Catalog.categories = res.categories
  Catalog.warnings = res.warnings
  Catalog.title = res.title
  Catalog.updated = res.updated
  Catalog.news = res.news or {}
  Catalog.source = source
  for _, w in ipairs(res.warnings) do U.log("catalogo:", w) end
  U.log(string.format("catalogo carregado (%s): %d ports, %d categorias", source, #res.ports, #res.categories))
end

--- URL do catalogo online (config.lua ou catalog_url.txt)
function Catalog.remote_urls()
  local url=Catalog.get_remote_url()
  if not url then return {} end
  local urls={url}
  local function add(candidate)
    if type(candidate) ~= "string" or not candidate:match("^https://[%w%.%-]+/") or candidate:find("[%c%s]") then return end
    for _, existing in ipairs(urls) do if existing == candidate then return end end
    urls[#urls+1] = candidate
  end
  if url=="https://raw.githubusercontent.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/main/catalog/catalog.json" then
    add("https://cdn.jsdelivr.net/gh/JammesPark/R36S-PORTS-BR-STORE-UPDATES@main/catalog/catalog.json")
  end
  add(C.CATALOG_MIRROR_URL)
  return urls
end

function Catalog.get_remote_url()
  local chosen = C.CATALOG_URL
  if chosen and chosen:match("^https://[%w%.%-]+/") and not chosen:find("[%c%s]") then return chosen end
  return nil
end

--- Carrega a melhor fonte local disponivel (sem rede)
-- Experimental: a cópia embutida mais recente não pode ser substituída
-- pelo catálogo online oficial ou por um cache antigo.
local function catalog_date(res)
  local d=res and res.updated or ""
  return d:match("^(%d%d%d%d%-%d%d%-%d%d)") or ""
end
local BACKUP="catalog_last_valid_r36sbr.json"
local MAX_BYTES=8*1024*1024
-- Only complete, structurally valid catalogs can replace a working copy.
-- Ports retirados pelo responsável do acervo; remover desta lista apenas após novo upload validado.
local TEMP_REMOVED={["aestheta"]=true,["farming-simulator-14"]=true,["star-wars-jedi-knight-jedi-academy"]=true}
-- Remoção autorizada de The Escapists: não aceitar reintrodução por mirror antigo.
local WITHDRAWN={["the-escapists"]=true}
function Catalog.validate_raw(raw)
  if type(raw)~="string" or #raw<2 or #raw>MAX_BYTES then return nil,"invalid catalog size" end
  local ok,d=pcall(json.decode,raw)
  if not ok or type(d)~="table" or type(d.ports)~="table" or #d.ports==0 or #d.ports>50000
      or type(d.updated)~="string" or not d.updated:match("^%d%d%d%d%-%d%d%-%d%d$") then return nil,"invalid catalog structure" end
  local seen={}
  for _,p in ipairs(d.ports) do
    if type(p)~="table" or type(p.id)~="string" or p.id=="" or seen[p.id] or type(p.name)~="string" or p.name=="" then return nil,"invalid or duplicate port" end
    if TEMP_REMOVED[p.id] or WITHDRAWN[p.id] then return nil,"temporarily withdrawn port" end
    seen[p.id]=true
    local url=p.download_url
    if url~=nil and url~="" and (type(url)~="string" or not url:match("^https://[%w%.%-]+/") or url:find("[%c%s]")) then return nil,"invalid download URL" end
    if p.size_bytes~=nil and (type(p.size_bytes)~="number" or p.size_bytes<0 or p.size_bytes%1~=0) then return nil,"invalid size" end
    if p.sha256 and p.sha256~="" and (type(p.sha256)~="string" or #p.sha256~=64 or not p.sha256:match("^%x+$")) then return nil,"invalid SHA256" end
    if p.md5 and p.md5~="" and (type(p.md5)~="string" or #p.md5~=32 or not p.md5:match("^%x+$")) then return nil,"invalid MD5" end
  end
  local res,err=Catalog.parse(raw)
  if not res or #res.ports~=#d.ports or #res.warnings>0 then return nil,err or "invalid normalized catalog" end
  return res
end
local function read_candidate(path)
  local ok,raw=pcall(love.filesystem.read,path)
  if ok then
    local res=Catalog.validate_raw(raw)
    if res then return res,raw end
    -- Older local caches may still contain the withdrawn title. Preserve the
    -- other records; require the complete structural validation after removal.
    if path~="catalog/catalog.json" and type(raw)=="string" and #raw<=MAX_BYTES then
      local parsed,d=pcall(json.decode,raw)
      if parsed and type(d)=="table" and type(d.ports)=="table" then
        local kept,removed={},0
        for _,p in ipairs(d.ports) do
          if type(p)=="table" and WITHDRAWN[p.id] then removed=removed+1
          else kept[#kept+1]=p end
        end
        if removed>0 then
          d.ports=kept
          local encoded,clean=pcall(json.encode,d)
          if encoded then
            local valid=Catalog.validate_raw(clean)
            if valid then return valid,clean end
          end
        end
      end
    end
  end
end
local function atomic(path,raw)
  local base=love.filesystem.getSaveDirectory()
  local temp=base.."/"..path..".tmp"
  if not U.write_file(temp,raw) or U.read_file(temp)~=raw then os.remove(temp);return false end
  local ok=os.rename(temp,base.."/"..path)
  if not ok then os.remove(temp);return false end
  return true
end
local function adopt(res,raw,source)
  apply(res,source);Catalog.raw=raw
end
-- A remote mirror must not silently remove ports approved in the private build.
-- Deliberate removal requires a new reviewed bundled catalog.
local function includes_all(candidate,reference)
  if not reference or not reference.by_id then return true end
  for id in pairs(reference.by_id) do if not WITHDRAWN[id] and not candidate.by_id[id] then return false end end
  return true
end
function Catalog.load_local()
  Catalog.remote_url=Catalog.get_remote_url()
  local bundled,bundled_raw=read_candidate("catalog/catalog.json")
  local best,raw,source=bundled,bundled_raw,"example"
  for _,candidate in ipairs({{cache_file(),"cache"},{BACKUP,"backup"}}) do
    local res,bytes=read_candidate(candidate[1])
    if res and includes_all(res,bundled) and (not best or catalog_date(res)>catalog_date(best) or (catalog_date(res)==catalog_date(best) and #res.ports>#best.ports)) then best,raw,source=res,bytes,candidate[2] end
  end
  if best then
    if Catalog.raw~=raw then adopt(best,raw,source) end
    if source=="backup" or source=="cache" then
      local disk=U.read_file(love.filesystem.getSaveDirectory().."/"..cache_file())
      if disk~=raw then atomic(cache_file(),raw) end
      local backup=U.read_file(love.filesystem.getSaveDirectory().."/"..BACKUP)
      if backup~=raw then atomic(BACKUP,raw) end
    end
    return true
  end
  if #Catalog.ports>0 then return false end
  Catalog.ports,Catalog.by_id,Catalog.categories,Catalog.by_section={},{},{},{}
  Catalog.by_category,Catalog.by_section_category,Catalog.indexed_ports={},{},nil
  Catalog.source="none"
  return false
end

function Catalog.on_remote(ok,path,reason)
  if not ok then
    if path then os.remove(path) end
    Catalog.remote_state="failed";Catalog.remote_error=reason or ""
    return false,L("Sem conexão com o catálogo online.")
  end
  local size=U.file_size(path)
  local raw=size and size<=MAX_BYTES and U.read_file(path)
  os.remove(path)
  if raw and raw==Catalog.raw then
    Catalog.remote_state="ok";Catalog.remote_error="";return true,nil,false
  end
  local res,err=Catalog.validate_raw(raw)
  if not res then Catalog.remote_state="failed";Catalog.remote_error=err;return false,L("Catálogo online inválido: ")..tostring(err) end
  if catalog_date(res)<catalog_date(Catalog) or not includes_all(res,Catalog) then
    Catalog.remote_state="stale";Catalog.remote_error=""
    return false,L("Catálogo online mais antigo: catálogo local preservado.")
  end
  if Catalog.raw and not atomic(BACKUP,Catalog.raw) then
    Catalog.remote_state="failed";return false,L("Não foi possível salvar o backup do catálogo.")
  end
  if not atomic(cache_file(),raw) then Catalog.remote_state="failed";return false,L("Não foi possível salvar o catálogo.") end
  adopt(res,raw,"online")
  -- Keep a second copy of the current valid catalog; previous backup remains if this write fails.
  if not atomic(BACKUP,raw) then U.log("catalogo: backup atualizado indisponivel") end
  Catalog.remote_state="ok";Catalog.remote_error=""
  return true,nil,true
end

function Catalog.source_label()
  local s = Catalog.source
  if s == "online" then return L("Online") .. " — " .. Catalog.catalog_source_label() end
  if s == "backup" then return L("Cópia recuperada do catálogo") end
  if s == "cache" then return L("Cache (último baixado)") .. " — " .. Catalog.catalog_source_label() end
  if s == "local" then return L("Catálogo local") end
  if s == "example" then return L("Catálogo embutido") end
  return L("Sem catálogo")
end

--- Filtra ports. filter = "all" | "installed" | "cat:<id>"
--- section: "games" | "tools" | nil (todas). As areas nunca se misturam.
function Catalog.filter(filter, status_fn, section)
  local out = {}
  local category=filter and filter:sub(1,4)=="cat:" and filter:sub(5)
  local source=Catalog.ports
  if Catalog.indexed_ports==Catalog.ports then
    if category and section then
      source=(Catalog.by_section_category[section] or {})[category] or {}
    elseif category then
      source=Catalog.by_category[category] or {}
    elseif section then
      source=Catalog.by_section[section] or {}
    end
  end
  for _, p in ipairs(source) do
    local keep = (section == nil) or (p.section == section)
    if keep and filter == "favs" then
      keep = require("core.favorites").is(p)
    elseif keep and filter == "installed" then
      keep = status_fn and status_fn(p) ~= "none"
    elseif keep and filter and filter:sub(1, 4) == "cat:" then
      keep = Lang.matches(p,filter:sub(5))
    end
    if keep then out[#out + 1] = p end
  end
  if filter == "installed" or filter == "favs" then
    -- inclui os ports do cartao que nao estao no catalogo (contam como jogos)
    local Manifest = require("core.manifest")
    local Fav = require("core.favorites")
    for _, lp in ipairs(Manifest.local_ports(Catalog.ports)) do
      if (section == nil or section == (lp.section or "games")) and (filter == "installed" or Fav.is(lp)) then
        out[#out + 1] = lp
      end
    end
  end
  -- Testes de controles: agrupa pelos tres tipos (analogicos, botoes, completo)
  if filter == "cat:testes_de_controles" then
    local Cats = require("core.categories")
    table.sort(out, function(a, b)
      local ta = Cats.TEST_TYPE_BY_ID[a.test_type or "completo"].order
      local tb = Cats.TEST_TYPE_BY_ID[b.test_type or "completo"].order
      if ta ~= tb then return ta < tb end
      return a.name:lower() < b.name:lower()
    end)
  end
  return out
end

-- ---------------------------------------------------------------------------
-- Selo NOVO: port com "added" (AAAA-MM-DD) nos ultimos NEW_DAYS dias.
-- A data de referencia e a maior entre a data do console e o "added" mais
-- novo do catalogo: assim um relogio atrasado (sem internet) nao some com o
-- selo, e um catalogo antigo nao marca tudo como novo para sempre.
Catalog.NEW_DAYS = 7
local function day_num(s)
  local y, m, d = tostring(s or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
  if not y then return nil end
  return math.floor(os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }) / 86400)
end
local new_ref_cache
local function new_ref()
  local n, today = #(Catalog.ports or {}), os.date("%Y-%m-%d")
  local c = new_ref_cache
  if c and c.n == n and c.day == today and c.ports == Catalog.ports then return c.ref end
  local ref = day_num(today) or 0
  for _, p in ipairs(Catalog.ports or {}) do
    local a = day_num(p.added)
    if a and a > ref then ref = a end
  end
  new_ref_cache = { n = n, day = today, ports = Catalog.ports, ref = ref }
  return ref
end
-- Data numerica usada no modo Recentes; campos invalidos ficam no fim.
function Catalog.added_day(p)
  if not p then return nil end
  return day_num(p.added)
end

function Catalog.is_new(p)
  if not p or p.builtin then return false end
  local a = day_num(p.added)
  if not a then return false end
  local diff = new_ref() - a
  return diff >= 0 and diff <= Catalog.NEW_DAYS
end

return Catalog
