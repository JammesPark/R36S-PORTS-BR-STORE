-- Conservative deletion plan for an explicit mounted instance. No writes.
-- Require a script and its own data directory, not arbitrary manifest items.
local U=require("lib.util")
local C=require("config")
local T=require("core.targets")
local Routing=require("core.install_target")
local E=require("core.environment")
local R={}
local protected={image=true,images=true,portmaster=true,["portmaster.sh"]=true,libs=true,runtimes=true,
  ports=true,ports_script=true,["port-scripts"]=true,bios=true,roms=true,roms2=true,themes=true,tools=true,
  videos=true,manuals=true,["gamelist.xml"]=true}
local function valid(n)
  return type(n)=="string" and #n>0 and #n<=255 and not n:find("[/%c|\\]") and
    not n:find("..",1,true) and n~="." and not protected[n:lower()] and
    not C.PROTECTED_NAMES[n:lower()] and not n:lower():match("^r36s.*store.*%.sh$")
end
local function safe(abs,dir,rows)
  if not Routing.no_mounts(abs,rows) then return false end
  if not U.exec_ok("test ! -L "..U.shq(abs).." && test "..(dir and "-d " or "-f ")..U.shq(abs)) then return false end
  if dir then
    -- Reject links, device nodes, sockets and other special entries. Never
    -- recursively follow a nested mount or a link inside the owned directory.
    local out=U.capture("find "..U.shq(abs).." ! -type d ! -type f -print -quit 2>/dev/null && printf '__SCAN_OK__'")
    if out~="__SCAN_OK__" then return false end
  end
  return true
end
local function stamp(abs)
  local out=U.trim(U.capture("stat -c '%d:%i:%f' -- "..U.shq(abs).." 2>/dev/null") or "")
  if out:match("^%d+:%d+:%x+$") then return out end
end
local function refers(p,n)
  if p.dir==n or p.gamedir==n or p.refdir==n then return true end
  for _,list in ipairs({p.pm_items or {},p.port_items or {}}) do
    for _,x in ipairs(list) do if x==n then return true end end
  end
  return false
end
function R.plan(p,inventory,registry,make_scan,mountinfo)
  if not p or not p.scoped_instance or not valid(p.instance_script) or not p.instance_script:lower():match("%.sh$") then
    return nil,"Instância inválida"
  end
  local t,why=T.resolve(p.target_ref,inventory or T.inspect(),true)
  if not t then return nil,why end
  local raw=mountinfo or U.read_file("/proc/self/mountinfo")
  if not raw or raw=="" then return nil,"Montagens indisponíveis" end
  local rows=E.mounts(raw)
  if #rows==0 then return nil,"Montagens indisponíveis" end
  local s=(make_scan or require("core.scan").new)(t.data,t.scripts)
  s.refresh(true)
  local lp=s.by_script[p.instance_script]
  if not lp then return nil,"Script não encontrado no cartão selecionado" end
  local dir=lp.dir
  if not valid(dir) or dir:lower():match("%.sh$") or s.entries[dir]~="dir" then
    return nil,"Pasta própria do jogo não confirmada"
  end
  local reg=registry or require("core.installed_targets").open()
  if not reg then return nil,"Registro indisponível" end
  local rec,owner
  for _,r in ipairs(reg.list()) do
    if require("core.port_inventory").key(r.target)==require("core.port_inventory").key(t.ref) then
      for _,e in ipairs(r.entries) do
        if (e.root=="scripts" and e.name==lp.script) or (e.root=="data" and e.name==dir) then
          if owner and owner~=r.id then return nil,"Arquivos com mais de um proprietário" end
          owner=r.id;rec=r
        end
      end
    end
  end
  if rec then
    local sh_ok,dir_ok=false,false
    for _,e in ipairs(rec.entries) do
      if e.root=="scripts" and e.name==lp.script then sh_ok=true
      elseif e.root=="data" and e.name==dir then dir_ok=true
      else return nil,"Registro contém itens adicionais; exclusão automática recusada" end
    end
    if not sh_ok or not dir_ok then return nil,"Registro não confirma os dois itens" end
  elseif lp.dir_source~="port.json" and lp.dir_source~="GAMEDIR" then
    return nil,"Pasta sem evidência suficiente de propriedade"
  end
  for _,other in ipairs(s.ports) do
    if other.script~=lp.script and refers(other,dir) then return nil,"Pasta usada por outro port" end
  end
  local items={{root="scripts",name=lp.script,dir=false},{root="data",name=dir,dir=true}}
  for _,it in ipairs(items) do
    local abs=(it.root=="scripts" and t.scripts or t.data).."/"..it.name
    if not safe(abs,it.dir,rows) then return nil,"Item inseguro ou montado: "..it.name end
    it.stamp=stamp(abs)
    if not it.stamp then return nil,"Identidade do item indisponível: "..it.name end
  end
  return {target=t,items=items,record_id=owner,script=lp.script}
end
-- Rebuild the plan in the worker; the confirmation is only an expected
-- snapshot, not permission to delete an arbitrary supplied absolute path.
local function same(a,b)
  if not a or not b or a.record_id~=b.record_id or a.script~=b.script or #a.items~=#b.items then return false end
  if a.target.data~=b.target.data or a.target.scripts~=b.target.scripts or a.target.device~=b.target.device then return false end
  for i,x in ipairs(a.items) do
    local y=b.items[i]
    if x.root~=y.root or x.name~=y.name or x.dir~=y.dir or x.stamp~=y.stamp then return false end
  end
  return true
end
function R.execute(p,confirmed)
  local fresh,why=R.plan(p)
  local removed={}
  local function fail(msg) return {t="done",failed={msg},removed=removed} end
  if not fresh then return fail(why or "Destino não confirmado") end
  if not same(fresh,confirmed) then return fail("Arquivos ou destino alterados; confirme novamente") end
  -- Data first: if a deletion fails, leave the launcher as recovery evidence.
  for i=#fresh.items,1,-1 do
    local it=fresh.items[i]
    local t=Routing.guard(p.target_ref,fresh.target)
    if not t then return fail("Cartão alterado durante a desinstalação") end
    local raw=U.read_file("/proc/self/mountinfo")
    local rows=E.mounts(raw or "")
    local abs=(it.root=="scripts" and t.scripts or t.data).."/"..it.name
    if #rows==0 or not valid(it.name) or not safe(abs,it.dir,rows) or stamp(abs)~=it.stamp then
      return fail("Item alterado ou inseguro: "..it.name)
    end
    local cmd=(it.dir and "rm -rf -- " or "rm -f -- ")..U.shq(abs).." 2>/dev/null"
    if not U.exec_ok(cmd) or U.exec_ok("test -e "..U.shq(abs).." -o -L "..U.shq(abs)) then
      return fail("Falha ao excluir: "..it.name)
    end
    removed[#removed+1]=it.root.."/"..it.name
  end
  U.exec_ok("sync")
  if not Routing.guard(p.target_ref,fresh.target) then return fail("Cartão alterado antes da confirmação final") end
  return {t="done",failed={},removed=removed}
end
return R
