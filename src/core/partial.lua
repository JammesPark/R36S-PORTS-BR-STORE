-- Persistent catalog transfers. Derive every filename locally; never trust
-- a destination, URL, password or executable from persisted metadata.
local C=require("config")
local U=require("lib.util")
local json=require("lib.json")
local P={}
local AriaProgress=require("core.aria_progress")
local folder="transfers"
local Targets=require("core.targets")

-- Legacy transfers retain the old single-root check. Explicit scoped transfers
-- resolve their saved reference anew, never a persisted absolute path.
local function current_target(ref)
  local ok,inventory=pcall(Targets.inspect)
  if not ok then return nil end
  local real=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
  if real=="" then return nil end
  if ref~=nil then
    if not Targets.valid(ref) then return nil end
    local t=Targets.resolve(ref,inventory,true)
    if t and t.data==real and t.scripts==real then return t end
    return nil
  end
  local found
  for _,t in ipairs(inventory) do
    if t.writable and t.data==real and t.scripts==real then
      if found then return nil end
      found=t
    end
  end
  return found
end
local function scoped_target(ref)
  if not Targets.valid(ref) then return nil end
  local ok,inventory=pcall(Targets.inspect)
  if not ok then return nil end
  return Targets.resolve(ref,inventory,true)
end
local function hash(s)
  return love.data.encode("string","hex",love.data.hash("sha256",s))
end
local function key(id) return hash("ports-v1:"..id) end
local function valid(p)
  return p and type(p.id)=="string" and type(p.sha256)=="string" and #p.sha256==64 and p.sha256:match("^%x+$")
end
local function identity(p)
  return hash(table.concat({p.id,p.download_url,p.sha256,tostring(p.size),p.version or ""},"\0"))
end
local function volume(path)
  path=path or C.PORTS_DIR
  local dir=U.shq(path)
  local tag=U.capture("cd "..dir.." 2>/dev/null && { pwd -P; stat -f -c %i . 2>/dev/null || df -Pk . | tail -1 | awk '{print $1}'; }")
  if tag and tag~="" then return hash(path.."\0"..tag) end
end
local function paths(id)
  local dir=love.filesystem.getSaveDirectory().."/"..folder
  local file=dir.."/"..key(id)
  return file..".json",file..".part",dir
end
local function safe(meta,part,dir)
  local cmd="test -d "..U.shq(dir)
  for _,p in ipairs({dir,meta,meta..".new",part,part..".aria2",part..".busy",part..".multi",part..".multi.aria2",part..".multi.aria2__temp",part..".multi.progress",part..".multi.progress.tmp"}) do cmd=cmd.." && test ! -L "..U.shq(p) end
  return U.exec_ok(cmd)
end
function P.prepare(e)
  local scoped=e.opts.target_ref~=nil
  if e.opts.legacy_target_ref~=nil and (scoped or not current_target(e.opts.legacy_target_ref)) then return false end
  if e.opts.local_file and e.opts.mode~="extract" and (scoped or e.opts.legacy_target_ref or e.opts.local_snapshot) then
    local t=scoped and scoped_target(e.opts.target_ref) or (not scoped and true)
    if not t or e.opts.dest_dir then return false end
    local A=require("core.local_archive")
    if e.opts.local_snapshot then
      if not A.check(e.opts.local_file,e.opts.local_snapshot) then return false end
    else
      e.opts.local_snapshot=A.snapshot(e.opts.local_file)
      if not e.opts.local_snapshot then return false end
    end
    if scoped then e.scoped=true;e.target_slot=t.slot end
    return true
  end
  if scoped and (not valid(e.port) or e.opts.local_file or e.opts.mode=="extract" or e.opts.dest_dir) then return false end
  if not scoped and (e.opts.local_file or not valid(e.port) or (e.opts.dest_dir and e.opts.dest_dir~=C.PORTS_DIR)) then return true end
  local t
  if scoped then
    t=scoped_target(e.opts.target_ref)
    if not t then return false end
  else t=current_target() end
  local meta,part,dir=paths(e.pid)
  if not love.filesystem.createDirectory(folder) or not safe(meta,part,dir) then return false end
  local card=volume(scoped and love.filesystem.getSaveDirectory() or nil)
  if not card then return false end
  if U.exists(meta) or U.exists(part) or AriaProgress.pending(part) then return false end
  local info={id=e.pid,name=e.name,card=card,identity=identity(e.port),total=tonumber(e.port.size) or 0,date=e.date}
  if t then info.target=t.ref end
  if scoped then info.scoped=true;info.slot=t.slot end
  local f=io.open(meta..".new","wb")
  if not f then return false end
  local ok=f:write(json.encode(info))
  if not f:close() or not ok or not os.rename(meta..".new",meta) then return false end
  e.record,e.opts.partial=info,part
  if scoped then e.target_slot=t.slot;e.scoped=true end
  return true
end
local function writing(part)
  return not U.exec_ok("sh "..U.shq(C.FETCH_SH).." idle "..U.shq(part).." >/dev/null 2>&1")
end
function P.check(e)
  if not e.record then
    if e.opts.local_file and e.opts.local_snapshot then
      local t=e.opts.target_ref and scoped_target(e.opts.target_ref)
      if e.opts.target_ref~=nil and not t then return false,"Restaure o cartão e destino originais" end
      if e.opts.legacy_target_ref and not current_target(e.opts.legacy_target_ref) then return false,"Restaure o cartão e destino originais" end
      if not require("core.local_archive").check(e.opts.local_file,e.opts.local_snapshot) then return false,"Arquivo local alterado ou ausente" end
      return true
    end
    return e.opts.target_ref==nil and (e.opts.legacy_target_ref==nil or current_target(e.opts.legacy_target_ref)~=nil)
  end
  local meta,part,dir=paths(e.pid)
  if not safe(meta,part,dir) or not U.exists(meta) then return false,"Parcial indisponível" end
  if writing(part) then return false,"Transferência ainda ativa" end
  if e.record.scoped==true then
    if e.record.card~=volume(love.filesystem.getSaveDirectory()) then return false,"Restaure o cartão da loja" end
    local t=scoped_target(e.record.target)
    if not t then return false,"Restaure o cartão e destino originais" end
    -- The job receives the reference only, not a saved or mutable absolute path.
    e.opts.target_ref=t.ref
    e.opts.dest_dir=nil
    e.target_slot=t.slot
    e.scoped=true
  else
    if e.record.card~=volume() then return false,"Restaure o cartão e destino originais" end
    if e.record.target~=nil and not current_target(e.record.target) then return false,"Restaure o cartão e destino originais" end
    if e.record.target~=nil then e.opts.legacy_target_ref=e.record.target end
    if e.opts.legacy_target_ref~=nil and not current_target(e.opts.legacy_target_ref) then return false,"Restaure o cartão e destino originais" end
    if e.opts.target_ref~=nil then return false,"Destino incompatível com o registro" end
  end
  for _,p in ipairs(require("core.catalog").ports or {}) do
    if p.id==e.pid and valid(p) and identity(p)==e.record.identity then
      e.port=p
      return true
    end
  end
  return false,"Catálogo mudou. Cancele e inicie novamente."
end
-- Assign a durable event identity before starting/resuming an eligible transfer.
function P.statistics_id(e,generate)
  local id=e.stats_id or (e.record and e.record.stats_id)
  if type(id)=="string" and #id==32 and id:match("^%x+$") then e.stats_id=id;return id end
  id=generate()
  if not id then return nil end
  if e.record then
    local meta,part,dir=paths(e.pid)
    if not safe(meta,part,dir) then return nil end
    e.record.stats_id=id
    local f=io.open(meta..".new","wb")
    if not f then e.record.stats_id=nil;return nil end
    local ok=f:write(json.encode(e.record))
    if not f:close() or not ok or not os.rename(meta..".new",meta) then e.record.stats_id=nil;return nil end
  end
  e.stats_id=id;return id
end
function P.load(D)
  if not love.filesystem.getInfo(folder) then return end
  for _,name in ipairs(love.filesystem.getDirectoryItems(folder)) do
    if name:match("^%x+%.json$") and #name==69 then
      local ok,h=pcall(function()
        local data=love.filesystem.read(folder.."/"..name,8192)
        return json.decode(data or "")
      end)
      if ok and type(h)=="table" and type(h.id)=="string" and key(h.id)..".json"==name
          and type(h.name)=="string" and type(h.total)=="number" and not D.pending(h.id) then
        local meta,part,dir=paths(h.id)
        if safe(meta,part,dir) then
          D.seq=D.seq+1
          local e={key=D.seq,pid=h.id,name=h.name,state="paused",phase="download",record=h,
            total=h.total,dl_total=h.total,done=AriaProgress.done(part,U.file_size(part) or 0),opts={partial=part},stages={},
            scoped=h.scoped==true,target_slot=(h.slot=="SD1" or h.slot=="SD2") and h.slot or nil}
          local pct=h.total>0 and math.min(100,math.floor(e.done/h.total*100)) or nil
          e.stages.download={state="active",pct=pct}
          table.insert(D.list,1,e)
        end
      end
    end
  end
end
function P.drop(e)
  if not e.record then return true end
  local meta,part,dir=paths(e.pid)
  if not safe(meta,part,dir) or writing(part) then return false end
  for _,path in ipairs({part..".aria2",part..".multi.aria2__temp",part..".multi.aria2",part..".multi.progress.tmp",part..".multi.progress",part..".multi",part,meta}) do
    if U.exists(path) and not os.remove(path) then return false end
  end
  e.record,e.opts.partial=nil,nil
  return true
end
return P
