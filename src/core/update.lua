-- Experimental OTA uses an HTTPS JSON feed with an exact channel, app ID,
-- version, ZIP size and SHA-256. Private Worker is pinned in production.
local L = require("lib.i18n").L
local C = require("config")
local U = require("lib.util")
local json = require("lib.json")
local Fetcher = require("core.fetcher")

local Rules = require("core.updater.rules")
local M = { state = "idle" }   -- idle | checking | none | uptodate | available | error | working | done

function M.source_url()
  if C.OTA_ENABLED then return C.UPDATE_URL end
end

--- "v0.2.1 BETA" -> {0,2,1}
local function parse_version(s)
  local t = {}
  for n in tostring(s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

--- 1 se a > b, -1 se a < b, 0 se iguais
function M.compare(a, b)
  local x, y = parse_version(a), parse_version(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q and 1 or -1 end
  end
  return 0
end

--- endereco da API do GitHub para um link de repositorio (ou nil)
local function github_api(url)
  local owner, repo = url:match("^https?://github%.com/([%w%-%._]+)/([%w%-%._]+)")
  if owner then
    repo = repo:gsub("%.git$", "")
    return "https://api.github.com/repos/" .. owner .. "/" .. repo .. "/releases/latest"
  end
  if url:match("^https?://api%.github%.com/repos/") then return url end
  return nil
end

--- nome do arquivo no fim do link (sem ?query), ex.: "R36S-PORTS-STORE-update.zip"
local function url_file(url)
  local path = tostring(url or ""):gsub("[?#].*$", "")
  return path:match("([^/]+)$")
end

--- link direto de um pacote .zip?
local function is_package_url(url)
  local name = url_file(url)
  return name ~= nil and name:lower():match("%.zip$") ~= nil
end
M.is_package_url = is_package_url

-- ---------------------------------------------------------------------------
-- Leitura do update_manifest.json no comeco de um .zip (cabecalhos locais)
local function u16(s, i) local a, b = s:byte(i, i + 1); return a + b * 256 end
local function u32(s, i) local a, b, c, d = s:byte(i, i + 3); return a + b * 256 + c * 65536 + d * 16777216 end

--- procura o update_manifest.json nos primeiros bytes de um zip -> texto ou nil, motivo
function M.manifest_from_zip_head(data)
  data = data or ""
  local i = 1
  while i + 30 <= #data and data:sub(i, i + 3) == "PK\3\4" do
    local flags, method = u16(data, i + 6), u16(data, i + 8)
    local csize = u32(data, i + 18)
    local nlen, elen = u16(data, i + 26), u16(data, i + 28)
    local name = data:sub(i + 30, i + 29 + nlen)
    local start = i + 30 + nlen + elen
    if flags % 16 >= 8 then return nil, "zip sem tamanho no cabecalho" end
    if name == "update_manifest.json" or name:match("/r36sportsbrstore_manifest%.json$") then
      if start + csize - 1 > #data then return nil, "manifesto maior que o trecho baixado" end
      local raw = data:sub(start, start + csize - 1)
      if method == 0 then return raw end
      if method == 8 then
        local ok, txt = pcall(love.data.decompress, "string", "deflate", raw)
        if ok and txt then return txt end
        return nil, "falha ao descompactar o manifesto"
      end
      return nil, "compressao nao suportada (" .. method .. ")"
    end
    i = start + csize
  end
  return nil, "manifesto nao encontrado no comeco do pacote"
end

--- texto de novidades a partir das listas do manifesto
local function notes_from_manifest(d)
  local out = {}
  local function add(title, list)
    if type(list) ~= "table" or #list == 0 then return end
    out[#out + 1] = title
    for _, t in ipairs(list) do out[#out + 1] = "• " .. tostring(t) end
  end
  add(L("O que mudou:"), d.changes)
  add(L("Correções:"), d.fixes)
  if #out == 0 and d.description then out[1] = tostring(d.description) end
  return table.concat(out, "\n")
end

--- informacoes da versao a partir do manifesto lido de um link direto
local function info_from_manifest(text, url)
  local d = json.decode(text or "")
  if type(d) ~= "table" or not d.version then return nil, L("o manifesto do pacote não tem a versão") end
  return { version = tostring(d.version), label = d.version_label and tostring(d.version_label) or nil,
    url = url, name = url_file(url), notes = notes_from_manifest(d),
    description = d.description and tostring(d.description) or nil,
    changes = type(d.changes) == "table" and d.changes or nil, fixes = type(d.fixes) == "table" and d.fixes or nil,
    min_version = d.min_version and tostring(d.min_version) or nil }
end

--- interpreta a resposta (Release do GitHub ou JSON proprio)
local function parse_info(text)
  local ok,d=pcall(json.decode,text or "")
  if not ok or type(d)~="table" or d.channel~=Rules.CHANNEL or d.app_id~=Rules.APP_ID
    or d.enabled~=true or d.status=="suspended" or not Rules.valid_version(d.version)
    or type(d.sha256)~="string" or not d.sha256:match("^"..("%x"):rep(64).."$")
    or type(d.size)~="number" or d.size%1~=0 or d.size<=0 or d.size>Rules.MAX_TOTAL
    or type(d.url)~="string" or #d.url>2048 or d.url:find("[%s%c#@]")
    or not d.url:match("^https://[%w%.%-]+/[^%s]+%.zip$") then
    return nil,L("Falha de integridade.")
  end
  return {version=d.version,url=d.url,size=d.size,sha256=d.sha256:lower(),
    notes=tostring(d.notes or d.changelog or "")}
end
M.validate_feed=parse_info

--- conclui a verificacao com as informacoes obtidas
local function finish(info, err)
  if not info then
    M.state, M.error = "error", err
    pcall(function() require("core.netlog").add(L("Atualizações do hub"), M.source_url(), err) end)
  elseif not info.sha256 or not tostring(info.url or ""):match("^https://") then
    M.state, M.error = "error", L("O link do pacote de atualização é inválido.")
  else
    M.info = info
    M.state = M.compare(info.version, C.VERSION_NUM) > 0 and "available" or "uptodate"
  end
end

--- consulta a ultima Release pela API do GitHub (ou um JSON proprio)
local function check_api(url, api, want_name, on_done)
  local out = love.filesystem.getSaveDirectory() .. "/update_info.json"
  Fetcher.get("ota", api or url, out, function(ok, path, reason)
    if not ok then
      finish(nil, L("Não foi possível consultar a atualização (") .. tostring(reason) .. L("). Verifique o Wi-Fi."))
    else
      local info, err = parse_info(U.read_file(path), api ~= nil, want_name)
      os.remove(path)
      if info and want_name and is_package_url(url) and info.name ~= want_name then
        -- a Release nao tem o arquivo do link: baixa pelo proprio link
        info.url, info.name, info.size = url, want_name, nil
      end
      finish(info, info and nil or (L("Resposta inválida: ") .. tostring(err)))
    end
    if on_done then on_done() end
  end, true)
end

--- Verifica se existe versao nova. on_done() e chamado ao terminar
function M.check(on_done)
  local url=M.source_url()
  if not url then M.state="none";if on_done then on_done() end;return end
  M.state,M.error,M.info="checking",nil,nil
  check_api(url,nil,nil,on_done)
end

-- ---------------------------------------------------------------------------
-- O download e a instalacao passam pelo Gerenciador de atualizacoes
-- (core/updater): o pacote baixado vai para a pasta update e e validado,
-- instalado e registrado do mesmo jeito que um pacote local.
local Manager = require("core.updater.manager")

--- nome do arquivo na pasta update para o pacote da versao disponivel
function M.download_name()
  local i = M.info or {}
  local ext = (tostring(i.name or i.url or ""):lower():match("%.(%w+)$")) or "zip"
  if ext ~= "zip" and ext ~= "7z" and ext ~= "rar" then ext = "zip" end
  local v = tostring(i.version or "x"):gsub("[^%w%.]", "")
  return "rede_R36S-PORTS-STORE_v" .. v .. "." .. ext
end

function M.busy() return Manager.busy() end
function M.update() end

return M
