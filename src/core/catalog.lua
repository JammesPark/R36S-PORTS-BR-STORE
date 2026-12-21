-- =============================================================================
--  Catalogo de ports: leitura, validacao e normalizacao do JSON
--  Formato documentado em docs/CATALOGO.md
-- =============================================================================
local I = require("lib.i18n")
local L = I.L
local CatalogText = require("core.catalog_text")
local json = require("lib.json")
local U = require("lib.util")
local C = require("config")
local Cats = require("core.categories")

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

local CACHE_FILE = "catalog_cache.json"

--- Texto localizado sem alterar os metadados originais.
function Catalog.text(p, field)
  local lang = I.lang
  local t = p.i18n and p.i18n[lang]
  local v = t and t[field]
  if not v or v == "" then v = CatalogText.translate(p, field, lang) end
  return CatalogText.hide_source(v)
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

-- Categoria virtual: preserva o genero original e o ID do port.
-- Somente marcadores explicitos no titulo, nunca o idioma da descricao.
function Catalog.is_ptbr(p)
  local title = " " .. tostring(p.name or ""):lower():gsub("[^%w]+", " ") .. " "
  return title:find(" pt br ", 1, true) ~= nil
    or title:find(" ptbr ", 1, true) ~= nil
    or title:match(" dublad[oa]s? ") ~= nil
    or title:match(" legendad[oa]s? ") ~= nil
end

function Catalog.matches_category(p, id)
  if id == "pt_br" then
    return p.section == "games" and Catalog.is_ptbr(p)
  end
  return p.category_id == id
end

local function normalize_port(raw, idx, cat_names)
  if type(raw) ~= "table" then return nil, L("item ") .. idx .. L(" nao e objeto") end
  local p = {}
  p.name = str(raw.name or raw.nome or raw.title)
  if p.name == "" then return nil, L("item ") .. idx .. L(" sem nome") end
  p.id = str(raw.id or raw.identificador)
  if p.id == "" then p.id = U.slug(p.name) end
  p.slug = U.slug(p.id)
  p.description = str(raw.description or raw.descricao or raw.desc)
  p.short = str(raw.short or raw.resumo)
  if p.short == "" then
    p.short = p.description:match("^([^\n]+)") or ""
  end
  -- textos opcionais em ingles (description_en, short_en)
  p.i18n = {}
  for _, lang in ipairs({ "en", "es", "ru" }) do
    local d, sh, notes = str(raw["description_" .. lang]), str(raw["short_" .. lang]), str(raw["notes_" .. lang])
    if d ~= "" or sh ~= "" or notes ~= "" then
      p.i18n[lang] = { description = d, short = sh ~= "" and sh or (d:match("^([^\n]+)") or ""), notes = notes }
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
  local item=p.cover:match("^https://archive%.org/download/([^/]+)/[^/]+$")
  local secondary=fallback:match("^https://archive%.org/download/([^/]+)/[^/]+$")
  local cdn=p.cover:match("^https://r36s%-ports%-br%-covers%.james%-spanico%.workers%.dev/covers/")
  if secondary and (cdn or item==secondary) and fallback~=p.cover and not fallback:find("[%c%s?#]") then
    p.cover_archive=fallback
  end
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

local function sort_categories(cats)
  table.sort(cats,function(a,b)
    if a.section~=b.section then return a.section=="games" end
    if a.id=="pt_br" or b.id=="pt_br" then return a.id=="pt_br" and b.id~="pt_br" end
    local function sort_key(name)
      -- U.slug substitui bytes cirilicos por "_"; nao usar para russo.
      if I.lang == "ru" then return (I.upper(name):gsub("Ё", "Е")) end
      return U.slug(name)
    end
    local x,y=sort_key(a.name),sort_key(b.name)
    if x==y then return a.id<b.id end
    return x<y
  end)
end

function Catalog.relocalize()
  for _, p in ipairs(Catalog.ports) do p.category = L(p.category_key or p.category) end
  for _, c in ipairs(Catalog.categories) do c.name = L(c.name_key or c.name) end
  sort_categories(Catalog.categories)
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
        local id = Cats.resolve(str(c.id or c.name))
        cat_names[id] = str(c.name or c.nome or c.id)
        cat_order[#cat_order + 1] = id
      elseif type(c) == "string" then
        local id = Cats.resolve(c)
        cat_names[id] = str(c)
        cat_order[#cat_order + 1] = id
      end
    end
  end

  if #list == 0 then return nil, L("Catálogo vazio: mantendo a cópia anterior.") end
  local res = { ports = {}, by_id = {}, warnings = {}, title = C.APP_NAME,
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
      return nil, perr
    elseif not p.download_url:match("^https://") or not p.cover:match("^https://")
        or not p.sha256:match("^" .. ("%x"):rep(64) .. "$") or not p.size or p.size <= 0 then
      return nil, L("Metadados inválidos: ") .. p.id
    elseif res.by_id[p.id] then
      return nil, L("ID repetido: ") .. p.id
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
  end
  local cats, seen = {}, {}
  for _, sec in ipairs(Cats.SECTIONS) do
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
        extra[#extra + 1] = { id = p.category_id, name = p.category, name_key = p.category_key,
          section = sec.id, icon = p.category_id, count = counts[k] }
      end
    end
    table.sort(extra, function(x, y) return x.name:lower() < y.name:lower() end)
    for _, c in ipairs(extra) do
      if not (sec.id == "games" and c.id == "pt_br") then cats[#cats + 1] = c end
    end
    if sec.id == "games" then
      local count = 0
      for _, p in ipairs(res.ports) do
        if Catalog.matches_category(p, "pt_br") then count = count + 1 end
      end
      cats[#cats + 1] = { id = "pt_br", name = "PT-BR", name_key = "PT-BR", section = "games", icon = "pt_br", count = count }
    end
  end
  -- Keep PT-BR first in games; the store prepends "Todos" to this list.
  -- Compare folded visible names, not the internal IDs or server order.
  sort_categories(cats)
  local _ = cat_order
  res.categories = cats
  return res
end

local function apply(res, source)
  Catalog.ports = res.ports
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
function Catalog.get_remote_url()
  return C.CATALOG_URL

end

--- Carrega a melhor fonte local disponivel (sem rede)
function Catalog.load_local()
  Catalog.remote_url = Catalog.get_remote_url()
  local tries = {}
  if Catalog.remote_url then
    tries[#tries + 1] = { "cache", function() return love.filesystem.read(CACHE_FILE) end }
  end
  tries[#tries + 1] = { "local", function() return U.read_file(C.APP_DIR .. "/catalog.json") end }
  if not Catalog.remote_url then
    tries[#tries + 1] = { "cache", function() return love.filesystem.read(CACHE_FILE) end }
  end
  tries[#tries + 1] = { "example", function() return love.filesystem.read("catalog/catalog.json") end }

  for _, t in ipairs(tries) do
    local ok, text = pcall(t[2])
    if ok and type(text) == "string" and #text > 0 then
      local res, err = Catalog.parse(text)
      if res then
        apply(res, t[1])
        return true
      else
        U.log("catalogo", t[1], "invalido:", err)
        Catalog.warnings = { err }
      end
    end
  end
  Catalog.source = "none"
  return false
end

--- Resultado da busca online (chamado pela thread de downloads)
-- Normalized catalog tables contain only JSON-like values.
local function same(a,b)
  if a==b then return true end
  if type(a)~="table" or type(b)~="table" then return false end
  for k,v in pairs(a) do if not same(v,b[k]) then return false end end
  for k in pairs(b) do if a[k]==nil then return false end end
  return true
end
Catalog.same_ports=same
function Catalog.on_remote(ok, path, reason)
  if not ok then
    Catalog.remote_state = "failed"
    Catalog.remote_error = reason or ""
    return false, L("Sem conexão com o catálogo online.")
  end
  local text = U.read_file(path)
  os.remove(path)
  local res, err = Catalog.parse(text or "")
  if not res then
    Catalog.remote_state = "failed"
    Catalog.remote_error = err
    return false, L("Catálogo online inválido: ") .. tostring(err)
  end
  apply(res, "online")
  local okwrite, saved = pcall(love.filesystem.write, CACHE_FILE .. ".tmp", text)
  if okwrite and saved then
    local dir = love.filesystem.getSaveDirectory()
    if not os.rename(dir .. "/" .. CACHE_FILE .. ".tmp", dir .. "/" .. CACHE_FILE) then
      U.log("Não foi possível atualizar o cache; cópia anterior preservada.")
    end
  end
  Catalog.remote_state = "ok"
  return true
end

function Catalog.source_label()
  local s = Catalog.source
  if s == "online" then return L("Online") end
  if s == "cache" then return L("Cache (último baixado)") end
  if s == "local" then return L("Catálogo local") end
  if s == "example" then return L("Catálogo embutido") end
  return L("Sem catálogo")
end

--- Filtra ports. filter = "all" | "installed" | "cat:<id>"
--- section: "games" | "tools" | nil (todas). As areas nunca se misturam.
function Catalog.filter(filter, status_fn, section)
  local out = {}
  for _, p in ipairs(Catalog.ports) do
    local keep = (section == nil) or (p.section == section)
    if keep and filter == "favs" then
      keep = require("core.favorites").is(p)
    elseif keep and filter == "installed" then
      keep = status_fn and status_fn(p) ~= "none"
    elseif keep and filter and filter:sub(1, 4) == "cat:" then
      keep = Catalog.matches_category(p, filter:sub(5))
    end
    if keep and filter=="installed" and (not p.cover or p.cover=="") then
      local found=require("core.manifest").found(p)
      for _,name in ipairs(found or {}) do
        local lp=require("core.scan").by_script[name]
        if lp and lp.cover then p=setmetatable({cover=lp.cover},{__index=p});break end
      end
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
--- dia em que o port entrou no catalogo (campo "added", AAAA-MM-DD) ou nil
function Catalog.added_day(p)
  return p and day_num(p.added) or nil
end

function Catalog.is_new(p)
  if not p or p.builtin then return false end
  local a = day_num(p.added)
  if not a then return false end
  local diff = new_ref() - a
  return diff >= 0 and diff <= Catalog.NEW_DAYS
end

return Catalog
