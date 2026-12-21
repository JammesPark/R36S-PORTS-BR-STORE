require("love.filesystem")
local job=...
local ch=love.thread.getChannel("hub_location_labels")
local U=require("lib.util")
local C=require("config")
if type(job.ports_dir)=="string" and job.ports_dir~="" then C.PORTS_DIR=job.ports_dir end
local start=os.clock()
local ok,result=pcall(function()
  local inv=require("core.port_inventory").inspect()
  local reg=require("core.installed_targets").open()
  if not reg then return nil end
  local active=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
  local rows=require("core.my_ports").build(inv,reg.list(),job.ports,{},nil)
  local migration_ok,migration=pcall(require("core.official_migration").review,inv,reg)
  return {migration=migration_ok and migration or nil,rows=rows,active=active,labels=require("core.location_labels").build(rows)}
end)
if ok and result then
  result.generation=job.generation
  ch:push(result)
else ch:push({generation=job.generation,failed=true}) end
U.log("inventário de cartões em background",string.format("%.3fs CPU",os.clock()-start))
