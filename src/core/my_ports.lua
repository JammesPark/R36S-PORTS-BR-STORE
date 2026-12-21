-- Build explicit installed instances for the Meus Ports screen. Never mutate
-- catalog objects or infer that a legacy registration belongs to another card.
local I=require("core.port_inventory")
local M={}
local function encode(s)
  return (s:gsub(".",function(c)return string.format("%02x",c:byte())end))
end
local function copy(p)
  local t={}
  local mt=getmetatable(p or {})
  if mt and type(mt.__index)=="table" then t=copy(mt.__index) end
  for k,v in pairs(p or {}) do t[k]=v end
  return t
end
function M.build(inv,records,catalog,legacy,active)
  local out,covered={},{}
  local active_labels={}
  local active_scoped={}
  local byid={}
  for _,p in ipairs(catalog or {}) do byid[p.id]=p end
  for _,v in ipairs(inv.volumes or {}) do
    local t=v.target
    local k=I.key(t.ref)
    local is_active=t.data==active and t.scripts==active
    local claims={}
    -- Prefer a real matching scoped record, but do not trust two owners
    -- claiming the same script. Ambiguous associations become external rows.
    for _,rec in ipairs(records or {}) do
      if I.key(rec.target)==k then
        for _,e in ipairs(rec.entries or {}) do
          if e.root=="scripts" and v.scan.by_script[e.name] then
            if claims[e.name]~=nil then claims[e.name]=false
            else claims[e.name]=rec end
          end
        end
      end
    end
    local matches={}
    for _,p in ipairs(catalog or {}) do
      local entries=v.scan.find(p)
      for _,n in ipairs(entries or {}) do
        if v.scan.by_script[n] then
          if matches[n]~=nil then matches[n]=false else matches[n]=p end
        end
      end
    end
    for _,lp in ipairs(v.scan.ports or {}) do
      local rec=claims[lp.script]
      local p=(rec and byid[rec.id]) or (claims[lp.script]==nil and matches[lp.script]) or nil
      local row=copy(p)
      local name=(p and p.name) or (rec and rec.name) or lp.title
      row.id="instance:"..encode(k.."\0"..lp.script)
      row.catalog_id=p and p.id or (rec and rec.id) or nil
      row.name=name
      -- Covers already hashes its URL/path; keep the cache filename bounded.
      row.slug="installed_"..t.ref.uuid:sub(1,64)
      row.section=row.section or "games"
      row.category=row.category or "No console"
      row.category_id=row.category_id or "_local"
      row.size_label=row.size_label or "—"
      row.version=row.version or ""
      row.short=row.short or ""
      row.description=row.description or ""
      row.author=row.author or ""
      row.notes=row.notes or ""
      row.download_url=row.download_url or ""
      row.cover=lp.cover or row.cover or ""
      row.install_check=row.install_check or {}
      row.scoped_instance=true
      row.target_ref=t.ref
      row.target_slot=t.slot
      row.target_label=t.slot or ("Volume "..t.ref.uuid:sub(-8))
      row.target_data=t.data
      row.target_scripts=t.scripts
      row.instance_script=lp.script
      row.instance_dir=lp.dir
      row.instance_version=(rec and rec.version) or lp.version
      row.scoped_owned=rec and true or false
      row.install_origin=rec and not rec.id:match('^file:') and 'store' or 'external'
      row.scoped_claimed=claims[lp.script]~=nil
      row.is_local=not p
      row.local_items=lp.items
      row.instance_status="installed"
      if p and row.instance_version and row.instance_version~="" and p.version and p.version~="" and row.instance_version~=p.version then row.instance_status="update" end
      -- For now only the legacy active-root rows have working actions.
      -- Scoped instances are informational until launch/delete are integrated.
      if is_active then
        active_labels[lp.script]=row.target_label
        if claims[lp.script]~=nil then
          active_scoped[lp.script]=true
          out[#out+1]=row
        else
          -- Preserve legacy actions for the approved single-root layout.
          -- Only attach a read-only label to a matching legacy row below.
          covered[lp.script]=row
        end
      else out[#out+1]=row end
    end
  end
  -- Preserve current legacy entries that are not replaced by a verified
  -- active-volume scan; never remove a row because another card has its name.
  for _,p in ipairs(legacy or {}) do
    local scoped=false
    local labels={}
    for _,n in ipairs(p._legacy_found or {}) do
      if active_scoped[n] then scoped=true end
      if covered[n] then labels[#labels+1]=active_labels[n];covered[n]=nil end
    end
    if not scoped then
      local row=copy(p)
      if #labels>0 then row.target_label=labels[1] end
      out[#out+1]=row
    end
  end
  -- A verified active port missing from legacy recognition is still shown,
  -- but cannot be passed to the legacy destructive operations.
  for _,row in pairs(covered) do out[#out+1]=row end
  return out
end
-- Merge worker's plain-table instances with the established active-root list.
-- No shell, mount lookup or disk access in this presentation-only operation.
function M.merge(rows,legacy,active)
  local out,covered,claimed={},{},{}
  for _,row in ipairs(rows or {}) do
    if row.target_data==active and row.target_scripts==active then
      if row.scoped_claimed then
        claimed[row.instance_script]=true
        out[#out+1]=row
      else covered[row.instance_script]=row end
    else out[#out+1]=row end
  end
  for _,p in ipairs(legacy or {}) do
    local matched,scoped
    for _,n in ipairs(p._legacy_found or {}) do
      if claimed[n] then scoped=true end
      if covered[n] then matched=covered[n];covered[n]=nil end
    end
    if not scoped then
      local row=copy(p)
      if matched then
        row.target_slot=matched.target_slot
        row.target_label=matched.target_label
      end
      out[#out+1]=row
    end
  end
  for _,row in pairs(covered) do out[#out+1]=row end
  return out
end
-- A catalog match is NOT proof that a port was installed by the store.
function M.origin(p,manifest)
  if p.scoped_instance then return p.install_origin or "external" end
  if not p.id or p.id:match("^file:") or p.is_local then return "external" end
  local found,by=manifest.found(p)
  if by=="hub" then
    for _,name in ipairs(found or {}) do
      if name:lower():match("%.sh$") then return "store" end
    end
  end
  return "external"
end
function M.filter_origin(rows,filter,manifest)
  if filter=="installed" then return rows end
  local out={}
  local want=filter=="installed_store" and "store" or "external"
  for _,p in ipairs(rows) do
    if M.origin(p,manifest)==want then out[#out+1]=p end
  end
  return out
end
return M
