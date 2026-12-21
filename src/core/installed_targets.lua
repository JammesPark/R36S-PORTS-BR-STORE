-- Per-volume installation records. No deletion or write to a game path.
-- Legacy installed.json is deliberately not migrated by guessing its card.
local T=require("core.targets")
local Inventory=require("core.port_inventory")
local R={}
local FILE="installed_targets.json"
local function name(n)
  return type(n)=="string" and #n>0 and #n<=255 and n~="." and n~=".." and
    not n:find("[/%c|\\]") and not n:find("..",1,true)
end
local function valid_id(id) return type(id)=="string" and #id>0 and #id<=512 and not id:find("%c") end
local function copy_ref(ref) return {schema=1,uuid=ref.uuid,data=ref.data,scripts=ref.scripts} end
local function validate(rec)
  if type(rec)~="table" or not valid_id(rec.id) or not T.valid(rec.target) or type(rec.entries)~="table" then return false end
  local seen,script={},false
  if #rec.entries==0 or #rec.entries>2048 then return false end
  for _,e in ipairs(rec.entries) do
    if type(e)~="table" or not name(e.name) or (e.root~="scripts" and e.root~="data") then return false end
    local k=e.root.."\0"..e.name:lower()
    if seen[k] then return false end
    seen[k]=true
    if e.root=="scripts" then
      if not e.name:lower():match("%.sh$") then return false end
      script=true
    elseif e.name:lower():match("%.sh$") then return false end
    local lower=e.name:lower()
    if lower=="image" or lower=="images" or lower=="portmaster" or lower=="portmaster.sh" or lower=="gamelist.xml" or lower=="libs" or lower=="runtimes" then return false end
    local C=require("config")
    if C.PROTECTED_NAMES[lower] then return false end
  end
  return script
end
local function key(id,ref) return id.."\0"..Inventory.key(ref) end
function R.new(rows,save,migrated)
  local store={records={}}
  migrated=migrated or {}
  for _,rec in ipairs(type(rows)=="table" and rows or {}) do
    if validate(rec) then
      local k=key(rec.id,rec.target)
      if store.records[k]~=nil then store.records[k]=false else store.records[k]=rec end
    end
  end
  local function commit()
    local a={}
    for _,rec in pairs(store.records) do
      if rec==false then return false end -- ambiguous/corrupt record; do not discard silently
      a[#a+1]=rec
    end
    table.sort(a,function(x,y)return key(x.id,x.target)<key(y.id,y.target) end)
    return save(a,migrated)
  end
  function store.migrated(source) return migrated[source]==true end
  function store.import_legacy(rows)
    local previous,old_migrated={},{}
    for k,v in pairs(store.records) do previous[k]=v end
    for k,v in pairs(migrated) do old_migrated[k]=v end
    local function rollback() store.records=previous;migrated=old_migrated;return false end
    for _,x in ipairs(rows) do
      local rec={id=x.id,name=x.name,version=x.version,target=copy_ref(x.target),entries=x.entries,date=os.date("%Y-%m-%d %H:%M")}
      if not validate(rec) or type(x.source)~="string" or migrated[x.source] then return rollback() end
      local k=key(rec.id,rec.target)
      if store.records[k]~=nil then return rollback() end
      for _,r in pairs(store.records) do
        if r==false then return rollback() end
        if Inventory.key(r.target)==Inventory.key(rec.target) then
          for _,a in ipairs(r.entries) do for _,b in ipairs(rec.entries) do
            if a.root==b.root and a.name:lower()==b.name:lower() then return rollback() end
          end end
        end
      end
      store.records[k]=rec;migrated[x.source]=true
    end
    if not commit() then return rollback() end
    return true
  end
  function store.get(id,ref)
    if not valid_id(id) or not T.valid(ref) then return nil end
    return store.records[key(id,ref)] or nil
  end
  function store.put(p,ref,entries)
    if type(p)~="table" or not T.valid(ref) then return false end
    local rec={id=p.id,name=p.name,version=p.version,target=copy_ref(ref),entries={},date=os.date("%Y-%m-%d %H:%M")}
    for _,e in ipairs(type(entries)=="table" and entries or {}) do
      if type(e)~="table" then return false end
      rec.entries[#rec.entries+1]={root=e.root,name=e.name}
    end
    if not validate(rec) then return false end
    local k=key(rec.id,rec.target)
    local prev=store.records[k]
    if prev==false then return false end
    store.records[k]=rec
    if not commit() then store.records[k]=prev;return false end
    return true
  end
  function store.remove(id,ref)
    if not valid_id(id) or not T.valid(ref) then return false end
    local k=key(id,ref)
    local prev=store.records[k]
    if not prev then return false end
    store.records[k]=nil
    if not commit() then store.records[k]=prev;return false end
    return true
  end
  function store.list(id)
    local a={}
    for _,rec in pairs(store.records) do if rec and (not id or rec.id==id) then a[#a+1]=rec end end
    table.sort(a,function(x,y)return key(x.id,x.target)<key(y.id,y.target) end)
    return a
  end
  return store
end
function R.open()
  local U=require("lib.util")
  local json=require("lib.json")
  local base=love.filesystem.getSaveDirectory().."/"
  local file,tmp=base..FILE,base..FILE..".new"
  local function safe()
    return U.exec_ok("test ! -L "..U.shq(file).." && test ! -L "..U.shq(tmp))
  end
  if not safe() then return nil,"Registro indireto recusado" end
  local rows,migrated={},{}
  if U.exists(file) then
    local ok,decoded=pcall(function()return json.decode(assert(U.read_file(file))) end)
    if not ok or type(decoded)~="table" or type(decoded.records)~="table" or decoded.schema~=1 then return nil,"Registro inválido" end
    rows=decoded.records
    if decoded.legacy_migrated~=nil and type(decoded.legacy_migrated)~="table" then return nil end
    migrated=decoded.legacy_migrated or {}
    for k,v in pairs(migrated) do if type(k)~="string" or v~=true then return nil end end
    for _,rec in ipairs(rows) do if not validate(rec) then return nil,"Registro inválido" end end
  end
  return R.new(rows,function(a,m)
    if not safe() then return false end
    local ok,w=pcall(love.filesystem.write,FILE..".new",json.encode({schema=1,records=a,legacy_migrated=m},true))
    if not ok or not w then return false end
    return os.rename(tmp,file) and true or false
  end,migrated)
end
return R
