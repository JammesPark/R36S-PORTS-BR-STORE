-- Read-only, per-volume port inventory. No fallback to a different card.
-- Legacy Scan/Manifest remain authoritative for current single-root operations
-- until installer, launch and uninstall use this same identity.
local T=require("core.targets")
local I={}
function I.key(ref)
  if not T.valid(ref) then return nil end
  return ref.uuid.."\0"..ref.data.."\0"..ref.scripts
end
function I.scan(targets,make_scan)
  make_scan=make_scan or require("core.scan").new
  local out={volumes={},ports={}}
  local seen={}
  for _,t in ipairs(targets or {}) do
    local k=I.key(t.ref)
    if k and not seen[k] then
      seen[k]=true
      local s=make_scan(t.data,t.scripts)
      s.refresh(true)
      local v={target=t,scan=s,key=k}
      out.volumes[#out.volumes+1]=v
      for _,p in ipairs(s.ports) do
        -- Copy the port so its identity is not shared between scanners.
        local row={}
        for a,b in pairs(p) do row[a]=b end
        row.target_ref=t.ref
        row.slot=t.slot
        row.instance_id=k.."\0"..p.script
        out.ports[#out.ports+1]=row
      end
    end
  end
  return out
end
function I.find(inventory,p)
  local out={}
  for _,v in ipairs(inventory.volumes or {}) do
    local entries,version=v.scan.find(p)
    local scripts={}
    for _,n in ipairs(entries or {}) do
      if v.scan.by_script[n] then scripts[#scripts+1]=n end
    end
    -- A data directory alone is not an installed port.
    if #scripts>0 then
      out[#out+1]={target_ref=v.target.ref,slot=v.target.slot,entries=entries,
        scripts=scripts,version=version,ambiguous=#scripts~=1}
    end
  end
  return out
end
function I.inspect()
  return I.scan(T.inspect())
end
return I
