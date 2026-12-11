-- =============================================================================
--  R36SPORTSBR STORE - thread de exclusao de um jogo (nao trava a interface)
--  Recebe a pasta base (/roms/ports ja resolvida) e os NOMES dos itens da raiz
--  a apagar. Revalida tudo antes de apagar: nomes simples, dentro da base,
--  links simbolicos sao removidos sem seguir o destino.
-- =============================================================================
local job = ...
local OUT = love.thread.getChannel(job.out_channel)

local function shq(s) return "'" .. tostring(s or ""):gsub("'", "'\\''") .. "'" end
local function ok(r) return r == 0 or r == true end
local function sh(cmd) return ok(os.execute(cmd)) end

local base = job.base
local failed, removed = {}, {}
local Safety=require("core.install_safety")
local protected=job.protected or {}
-- Fail closed if an old/incomplete caller did not provide the safety set.
if not next(protected) then
  OUT:push({ t="done", failed=job.items or {}, removed={} })
  return
end
local function mounts()
  local f=io.open("/proc/mounts","rb")
  if not f then return nil end
  local s=f:read("*a");f:close();return s
end

local function safe_base()
  if job.layout then
    return job.layout.real==base and job.layout.scripts==job.scripts_base
      and require("core.storage_layout").matches(job.layout)
  end
  if job.scripts_base and job.scripts_base~=base then return false end
  if not require("core.ports_paths").token(base) then return false end
  if not sh("test -d " .. shq(base) .. " -a ! -L " .. shq(base)) then return false end
  local f=io.popen("df -Pk " .. shq(base) .. " 2>/dev/null | tail -n 1")
  if not f then return false end
  local dev=(f:read("*a") or ""):match("^(%S+)");f:close()
  local r=io.popen("readlink -f " .. shq(base) .. " 2>/dev/null")
  if not r then return false end
  local real=(r:read("*a") or ""):gsub("%s+$","");r:close()
  return job.device and dev==job.device and real==base
end
if not safe_base() then
  OUT:push({ t = "done", failed = { "pasta base inválida" }, removed = {} })
  return
end

for _, name in ipairs(job.items or {}) do
  if not safe_base() or type(name) ~= "string" or name == "" or name == "." or name == ".." or name:find("/") or name:find("%c") or protected[name:lower()] then
    failed[#failed + 1] = tostring(name)
  else
    local launcher=job.launchers and job.launchers[name]
    local p = (launcher and job.scripts_base or base) .. "/" .. name
    local cmd
    local current_mounts=mounts()
    if (launcher and (not name:lower():match("%.sh$") or not sh("test -f "..shq(p)))) or not current_mounts or Safety.mounted_under(p,current_mounts) or sh("test -L " .. shq(p)) then
      failed[#failed+1]=name
    elseif sh("test -d " .. shq(p)) then
      cmd = "rm -rf -- " .. shq(p)
    elseif sh("test -e " .. shq(p)) then
      cmd = "rm -f -- " .. shq(p)
    end
    if cmd then
      sh(cmd .. " 2>/dev/null")
      if sh("test -e " .. shq(p) .. " -o -L " .. shq(p)) then
        failed[#failed + 1] = name
      else
        removed[#removed + 1] = name
      end
    end
  end
end
sh("sync")
print("[excluir] removidos: " .. table.concat(removed, ", ") .. (#failed > 0 and (" | falhas: " .. table.concat(failed, ", ")) or ""))
io.stdout:flush()
OUT:push({ t = "done", failed = failed, removed = removed })
