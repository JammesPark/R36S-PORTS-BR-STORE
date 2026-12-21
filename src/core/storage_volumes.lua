-- Read-only presentation. Deduplicate actual devices, not directory names.
-- Display is not permission to install or remove: targets.lua guards writes.
local M={}
function M.select(env)
  local selected,order={},{}
  for _,t in ipairs(env.targets or {}) do
    if t.mount~="/" and t.device and t.source and t.source:match("^/dev/") then
      local old=selected[t.device]
      if not old then order[#order+1]=t.device end
      -- Prefer a known physical slot, then the full filesystem mount.
      if not old or (not old.slot and t.slot) or
          (old.slot==t.slot and old.root~="/" and t.root=="/") then
        selected[t.device]=t
      end
    end
  end
  local rows={}
  for _,dev in ipairs(order) do rows[#rows+1]=selected[dev] end
  table.sort(rows,function(a,b)
    local x,y=a.slot or "ZZ",b.slot or "ZZ"
    if x~=y then return x<y end
    return a.data<b.data
  end)
  return rows
end
function M.collect(env,measure,active)
  local rows={}
  for _,t in ipairs(M.select(env)) do
    local label=t.slot or ("Volume ("..t.mount..")")
    rows[#rows+1]=measure(t.data,label)
  end
  -- Preserve older firmware's configured-path diagnostics, without inventing SD1.
  if #rows==0 and active and active~="" then rows[1]=measure(active,"Pasta atual") end
  return rows
end
return M
