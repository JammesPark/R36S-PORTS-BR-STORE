-- =============================================================================
--  Backup dos saves dos ports
--  Ports do PortMaster guardam o progresso dentro da propria pasta do jogo,
--  quase sempre em conf/ (XDG_DATA_HOME/XDG_CONFIG_HOME apontam para la),
--  savedata/, saves/, save/ ou userdata/, alem de arquivos .sav/.srm/.save.
--  Este modulo procura SO esses itens dentro das pastas do port instalado e
--  guarda um .tar.gz em <pasta do app>/backups/saves/<id do port>/.
--  Nada do port e alterado no backup; a restauracao so grava por cima dos
--  mesmos caminhos (pede confirmacao antes).
-- =============================================================================
local L = require("lib.i18n").L
local U = require("lib.util")
local C = require("config")

local M = {}
local Storage=require("core.portstorage")
local Paths=require("core.ports_paths")
local Safety=require("core.install_safety")
local function storage(dir)
  for _,card in ipairs({"sd1","sd2"}) do
    local d=Storage.get(card)
    if d and d.available and d.readable and (d.path==dir or d.real==dir) then return d end
  end
end
local function safe_root(n)
  return type(n)=="string" and n~="" and n~="." and n~=".." and not n:find("[/\\%c]") and not (C.PROTECTED_NAMES or {})[n:lower()]
end
local function card_for(dir)
  return Paths.card(dir)
end
local function reject(cb,msg)
  if cb then cb(false,msg) end
end
function M.busy() return M.running==true end
local function run(op,d,path,entries,cb)
  local blocked=M.busy()
  for _,name in ipairs({"core.installer","core.uninstall","core.update","core.updater.manager","core.runtimes","core.pmmanager"}) do
    local mod=package.loaded[name]
    if mod and mod.busy and mod.busy() then blocked=true;break end
  end
  local dl=package.loaded["core.downloads"]
  if blocked or (dl and dl.active and dl.active()) then reject(cb,L("Aguarde a operação atual terminar."));return end
  local args={"python3",U.shq(C.APP_DIR.."/bin/save_archive.py"),U.shq(op),U.shq(d.real),U.shq(d.device),U.shq(path)}
  for _,entry in ipairs(entries) do args[#args+1]=U.shq(entry) end
  M.running=true
  require("core.shjob").start({table.concat(args," ")},function(res,err)
    M.running=false
    local r=res and res[1]
    local ok=r and r.rc==0
    cb(ok,ok and nil or tostring(err or (r and r.out) or "?"))
  end)
end

M.DIRS = { "conf", "savedata", "saves", "save", "userdata", "savestates" }
M.EXTS = { "sav", "srm", "save", "state", "state[0-9]*" }
M.KEEP = 5                         -- backups guardados por port
M.MAX_BYTES = 300 * 1024 * 1024    -- acima disso o hub avisa antes

function M.root() return C.APP_DIR .. "/backups/saves" end
function M.dir(p) return M.root() .. "/" .. U.slug(tostring(p.id)) end

--- pastas do port (relativas a pasta de ports) a partir do registro de instalados
function M.port_dirs(p,base_dir)
  base_dir=base_dir or C.PORTS_DIR
  local Manifest = require("core.manifest")
  local rec = Manifest.record_at(p.id,base_dir)
  local shared=Safety.shared_roots(Manifest,p.id,base_dir)
  local out = {}
  for _, e in ipairs(rec and rec.entries or {}) do
    if safe_root(e) and not shared[e:lower()] and U.is_dir(base_dir .. "/" .. e) then out[#out + 1] = e end
  end
  return out
end

--- comando find que lista os itens de save (caminhos relativos a pasta de ports)
local function find_cmd(dirs, base_dir)
  local dn, ex = {}, {}
  for _, d in ipairs(M.DIRS) do dn[#dn + 1] = "-iname " .. U.shq(d) end
  for _, e in ipairs(M.EXTS) do ex[#ex + 1] = "-iname " .. U.shq("*." .. e) end
  local q = {}
  for _, d in ipairs(dirs) do q[#q + 1] = U.shq("./"..d) end
  return "cd " .. U.shq(base_dir or C.PORTS_DIR) .. " && find " .. table.concat(q, " ")
    .. " -xdev \\( -type d \\( " .. table.concat(dn, " -o ") .. " \\) -prune -print0 \\)"
    .. " -o \\( -type f \\( " .. table.concat(ex, " -o ") .. " \\) -print0 \\) 2>/dev/null && printf '__SAVE_SCAN_OK__'"
end

--- itens de save do port agora (sincrono, leve: so find). Devolve lista, bytes
function M.find(p, dirs, base_dir)
  base_dir = base_dir or C.PORTS_DIR
  dirs = dirs or M.port_dirs(p,base_dir)
  local allowed,clean={},{}
  for _,d in ipairs(dirs) do if safe_root(d) then allowed[d]=true;clean[#clean+1]=d end end
  dirs=clean
  if not Paths.token(base_dir) then return {},0,false end
  if #dirs==0 then return {},0,true end
  local out = U.capture("timeout 5 sh -c " .. U.shq(find_cmd(dirs, base_dir))) or ""
  local marker="__SAVE_SCAN_OK__"
  if out:sub(-#marker)~=marker then return {},0,false end
  local items = {}
  for line in out:sub(1,-#marker-1):gmatch("([^%z]+)%z") do
    -- um item dentro de outro ja listado nao entra duas vezes
    line=line:gsub("^%./","")
    local root=Safety.root(line)
    if not root or not allowed[root] or line:find("[%c\\]") or not Safety.is_save(line) then return {},0,false end
    local dup=false
    for _, it in ipairs(items) do
      if line:sub(1, #it + 1) == it .. "/" then dup = true; break end
    end
    if not dup then items[#items + 1] = line end
  end
  local bytes = 0
  if #items > 0 then
    local q = {}
    for _, it in ipairs(items) do q[#q + 1] = U.shq("./"..it) end
    local du = U.capture("cd " .. U.shq(base_dir) .. " && timeout 5 du -sck " .. table.concat(q, " ") .. " 2>/dev/null | tail -n 1") or ""
    bytes = (tonumber(du:match("^(%d+)")) or 0) * 1024
  end
  return items, bytes,true
end

--- backups ja feitos do port (mais novo primeiro): { {path, name, date, bytes} }
function M.list(p,base_dir)
  local card=card_for(base_dir or C.PORTS_DIR)
  if not card then return {} end
  local d = M.dir(p)
  local out = U.capture("ls -1t " .. U.shq(d) .. " 2>/dev/null") or ""
  local res = {}
  for n in out:gmatch("[^\n]+") do
    if n:match("^saves_"..card.."_%d%d%d%d%d%d%d%d_%d%d%d%d%d%d[%w_]*%.tar%.gz$") then
      local y, mo, da, h, mi = n:match("saves_"..card.."_(%d%d%d%d)(%d%d)(%d%d)_(%d%d)(%d%d)")
      res[#res + 1] = { path = d .. "/" .. n, name = n,
        date = y and string.format("%s/%s/%s %s:%s", da, mo, y, h, mi) or n,
        bytes = U.file_size and U.file_size(d .. "/" .. n) or nil }
    end
  end
  return res
end

--- faz o backup em segundo plano. on_done(ok, path_ou_erro, n_itens)
function M.backup(p,on_done,items,base_dir,dirs)
  base_dir=base_dir or C.PORTS_DIR
  local d=storage(base_dir)
  if not d then reject(on_done,L("Destino inválido: escolha SD1 ou SD2."));return end
  -- Re-scan all intended roots immediately before backup, not a stale UI list.
  local fresh,_,complete=M.find(p,dirs,d.path)
  if not complete then reject(on_done,L("Não foi possível gravar na pasta de backups."));return end
  items=fresh
  local clean={}
  for _,item in ipairs(items) do
    local root=Safety.root(item)
    if not safe_root(root) or not Safety.is_save(item) then reject(on_done,L("Não foi possível gravar na pasta de backups."));return end
    clean[#clean+1]=item
  end
  if #clean==0 then reject(on_done,L("Nenhum save encontrado na pasta deste port."));return end
  M.seq=(M.seq or 0)+1
  local path=M.dir(p).."/saves_"..d.card.."_"..os.date("%Y%m%d_%H%M%S").."_"..M.seq..".tar.gz"
  run("backup",d,path,clean,function(ok,err)
    if ok then
      -- Keep five per card; never prune another card's or unidentified backups.
      local list=M.list(p,d.path)
      for i=M.KEEP+1,#list do if list[i].path~=path then os.remove(list[i].path) end end
      U.log("backup de saves:",p.id,d.card,#clean)
    end
    if on_done then on_done(ok,ok and path or err,#clean) end
  end)
end

function M.restore(p,path,on_done,base_dir)
  base_dir=base_dir or C.PORTS_DIR
  local d=storage(base_dir)
  if not d then reject(on_done,L("Destino inválido: escolha SD1 ou SD2."));return end
  local found=false
  for _,bk in ipairs(M.list(p,d.path)) do if bk.path==path then found=true;break end end
  local roots=M.port_dirs(p,d.path)
  if not found or #roots==0 then reject(on_done,L("Não foi possível restaurar"));return end
  run("restore",d,path,roots,function(ok,err)
    U.log("restaurar saves:",p.id,d.card,ok and "ok" or tostring(err))
    if on_done then on_done(ok,err) end
  end)
end

return M
