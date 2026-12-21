-- =============================================================================
--  R36S PORTS STORE - thread de downloads pequenos (catalogo e capas)
--  Recebe pedidos pelo canal "hub_fetch_req" e responde em "hub_fetch_res".
--  Pedido: { id=, url=, out=, kind="catalog"|"cover", part=BYTES (opcional) }
-- =============================================================================
require("love.timer")

local fetch_sh, request_channel = ...
local REQ = love.thread.getChannel(request_channel or "hub_fetch_req")
local RES = love.thread.getChannel("hub_fetch_res")

local function shq(s) return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'" end

local function fsize(p)
  local f = io.open(p, "rb")
  if not f then return 0 end
  local s = f:seek("end")
  f:close()
  return s or 0
end

-- erros comuns do curl, para o diagnostico dizer o que houve
local CURL = {
  [6] = "DNS: nao achou o servidor", [7] = "sem conexao com o servidor", [22] = "o servidor recusou (HTTP)",
  [28] = "tempo esgotado", [35] = "falha na conexao segura (TLS)", [47] = "redirecionamentos demais",
  [52] = "servidor nao respondeu", [56] = "conexao caiu", [60] = "certificado invalido (data/hora?)",
  [127] = "curl/wget nao encontrado",
}

-- espelhos para o catalogo no GitHub: se o raw.githubusercontent.com falhar
-- (bloqueio de DNS/provedor, rede lenta), tenta o jsDelivr e o github.com
local function mirrors(url)
  local out = { url }
  local o, r, b, path = url:match("^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/([^/]+)/(.+)$")
  if o then
    out[#out + 1] = "https://cdn.jsdelivr.net/gh/" .. o .. "/" .. r .. "@" .. b .. "/" .. path
    out[#out + 1] = "https://github.com/" .. o .. "/" .. r .. "/raw/" .. b .. "/" .. path
  end
  return out
end

local function read_head(p, n)
  local f = io.open(p, "rb")
  if not f then return "" end
  local s = f:read(n) or ""
  f:close()
  return s
end

while true do
  local req = REQ:demand()
  if type(req) == "table" and req.t == "quit" then break end
  if type(req) == "table" and req.url and req.out then
    req.t0 = os.time()
    local tmp = req.out .. ".tmp"
    local rcf = req.out .. ".rc"
    local pidf = req.out .. ".pid"
    os.remove(tmp); os.remove(rcf)
    -- catalogo: 30 s por tentativa, 2 tentativas por endereco (3 enderecos)
    -- e, no fim, uma tentativa so com IPv4: no maximo uns 4 minutos no pior
    -- caso, em vez de ficar "carregando" por mais de 10 minutos
    local cover = req.kind == "cover" or req.kind == "cover_all"
    local short = cover or req.kind == "ranking"
    local maxt = short and 12 or 30
    local tries = short and 1 or (req.kind == "catalog" and 2 or 4)
    local rc
    if req.part then
      -- so o comeco do arquivo (manifesto de um pacote .zip)
      local ok = os.execute("sh " .. shq(fetch_sh) .. " part " .. shq(req.url) .. " " .. shq(tmp) .. " "
        .. math.floor(tonumber(req.part) or 262144) .. " >/dev/null 2>&1")
      rc = (ok == 0 or ok == true) and 0 or 1
    else
      local urls = req.kind == "catalog" and mirrors(req.url) or { req.url }
      if req.kind == "catalog" then urls[#urls + 1] = "ipv4:" .. req.url end
      local tried = {}
      for i, u in ipairs(urls) do
        os.remove(tmp); os.remove(rcf)
        local v4 = u:match("^ipv4:")
        if v4 then u = u:sub(6) end
        local trace = req.kind == "catalog" and ("FETCH_TRACE=" .. shq(req.out:gsub("[^/]+$", "") .. "fetch_trace.txt") .. " ") or ""
        local strict = (req.kind == "ota" or req.kind == "catalog" or req.kind == "ranking") and "FETCH_STRICT_TLS=1 " or ""
        os.execute(trace .. strict .. (v4 and "FETCH_IPV4=1 " or "") .. "sh " .. shq(fetch_sh) .. " get " .. shq(u) .. " " .. shq(tmp) .. " "
          .. shq(pidf) .. " " .. shq(rcf) .. " " .. maxt .. " " .. tries .. " >/dev/null 2>&1")
        local rcs = read_head(rcf, 16)
        rc = tonumber(rcs:match("%d+") or "1")
        if rc == 0 and fsize(tmp) > 0 then break end
        tried[#tried + 1] = (i == 1 and "" or ((v4 and "IPv4 " or "") .. u:match("^https?://([^/]+)") .. ": ")) .. "rc=" .. tostring(rc)
          .. (CURL[rc] and (" " .. CURL[rc]) or "")
        if rc == 143 or rc == 137 then break end
      end
      req.err_detail = table.concat(tried, "; ")
    end
    os.remove(rcf); os.remove(pidf)
    local size = fsize(tmp)
    local okres = (rc == 0 and size > 0)
    local reason = okres and "" or (req.err_detail and req.err_detail ~= "" and req.err_detail or ("rc=" .. tostring(rc)))
    if okres and (req.kind == "cover" or req.kind == "cover_all") then
      local h = read_head(tmp, 12)
      local is_png = h:sub(1, 8) == "\137PNG\r\n\26\n"
      local is_jpg = h:sub(1, 3) == "\255\216\255"
      if not (is_png or is_jpg) then okres = false; reason = "nao e imagem" end
    end
    if okres then
      if not os.rename(tmp, req.out) then os.remove(tmp); okres = false; reason = "falha ao salvar" end
    else
      os.remove(tmp)
    end
    RES:push({ id = req.id, kind = req.kind, ok = okres, out = req.out, reason = reason,
      secs = os.time() - (req.t0 or os.time()) })
  end
end
