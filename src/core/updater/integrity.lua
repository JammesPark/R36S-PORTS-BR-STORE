-- =============================================================================
--  Atualizacoes do hub: integridade (SHA-256 de cada arquivo)
--  Calculado pelo proprio LOVE (love.data), sem depender de programas do
--  sistema; so arquivos muito grandes usam o sha256sum, se existir.
-- =============================================================================
require("love.data")

local M = {}
local IN_MEMORY = 96 * 1024 * 1024

local function shq(s) return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'" end

-- Prefer the system streaming implementation for large files. Preserve the
-- existing LÖVE fallback when a firmware does not provide sha256sum.
local STREAM_AT=8*1024*1024
local function streaming(path)
  local h=io.popen("sha256sum "..shq(path).." 2>/dev/null; printf '\\n__RC=%s\\n' \"$?\"")
  if not h then return nil end
  local out=h:read("*a") or "";h:close()
  if out:match("__RC=(%d+)%s*$")~="0" then return nil end
  local sum=out:match("^(%x+)")
  return sum and #sum==64 and sum:lower() or nil
end
function M.sha256_file(path)
  local f=io.open(path,"rb")
  if not f then return nil end
  local size=f:seek("end")
  f:close()
  if not size then return nil end
  if size>=STREAM_AT then
    local sum=streaming(path)
    if sum then return sum end
  end
  if size>IN_MEMORY then return nil end
  f=io.open(path,"rb")
  if not f then return nil end
  local data=f:read("*a");f:close()
  if not data or #data~=size then return nil end
  return love.data.encode("string","hex",love.data.hash("sha256",data)):lower()
end
return M
