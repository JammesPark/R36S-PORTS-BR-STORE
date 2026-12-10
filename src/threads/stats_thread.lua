-- HTTPS em background. curl executa apenas na thread, nunca na interface.
require("love.timer")
require("love.filesystem")
local REQ = love.thread.getChannel("r36sbr_stats_req")
local RES = love.thread.getChannel("r36sbr_stats_res")

local function quote(s)
  return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'"
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end

local function write_file(path, text)
  local f = io.open(path, "wb")
  if not f then return false end
  local success = f:write(text)
  f:close()
  return success ~= nil
end

local function command_ok(command)
  local code = os.execute(command)
  return code == 0 or code == true
end

local function execute(request)
  local dir = love.filesystem.getSaveDirectory()
  local input = dir .. "/download_stats_post.tmp"
  local output = dir .. "/download_stats_response.tmp"
  if request.kind == "post" and not write_file(input, request.payload or "") then
    return { kind = request.kind, ok = false, error = "falha ao preparar envio" }
  end

  local command = "curl -fsS --connect-timeout 5 --max-time 12 --retry 0 "
  if request.kind == "post" then
    command = command .. "-X POST -H 'Content-Type: application/json' --data-binary @"
      .. quote(input) .. " "
  end
  command = command .. quote(request.url) .. " > " .. quote(output) .. " 2>/dev/null"
  local success = command_ok(command)
  local text = success and read_file(output) or nil
  os.remove(input)
  os.remove(output)
  return {
    kind = request.kind,
    ok = success and type(text) == "string",
    body = text,
    error = success and nil or "rede indisponivel, limite excedido ou erro HTTP"
  }
end

while true do
  local request = REQ:demand()
  if type(request) == "table" then
    if request.kind == "stop" then break end
    local ok, result = pcall(execute, request)
    RES:push(ok and result or {
      kind = request.kind, ok = false, error = tostring(result)
    })
  end
end
