-- Decide which installation destinations may be offered. No implicit switch
-- to another volume if the chosen destination disappears.
local T=require("core.targets")
local M={}
function M.eligible(p)
  if p and p.local_archive==true then return not p.allow_no_script end
  return p and not p.allow_no_script and type(p.sha256)=="string" and #p.sha256==64 and
    p.sha256:match("^%x+$")~=nil and type(p.download_url)=="string" and p.download_url:match("^https?://")~=nil
end
function M.choices(p,env,inventory,active,records)
  local options={}
  local active_seen=false
  local unverified=false
  local scoped_active=false
  local function label(t) return t.slot or ("Volume "..t.ref.uuid:sub(-8)) end
  for _,t in ipairs(env.targets or {}) do
    if t.data==active or t.scripts==active then active_seen=true end
    local found=false
    for _,v in ipairs(inventory) do
      if v.data==t.data and v.scripts==t.scripts then found=true;break end
    end
    if not found then unverified=true end
  end
  -- Existing scoped ownership must never be updated through the legacy route.
  for _,r in ipairs(records or {}) do
    local t=T.resolve(r.target,inventory,false)
    if t and (t.data==active or t.scripts==active) then scoped_active=true end
  end
  for _,t in ipairs(inventory) do
    if t.writable and T.valid(t.ref) then
      local legacy=t.data==active and t.scripts==active and not scoped_active
      if legacy or M.eligible(p) then
        options[#options+1]={label=label(t),data=t.data,scripts=t.scripts,free=t.free,
          ref=t.ref,legacy=legacy}
      else unverified=true end
    end
  end
  local only=env.targets and #env.targets==1 and env.targets[1]
  local single_legacy=only and only.data==active and only.scripts==active and only.writable
    and not (only.mount=="/" and (active=="/roms2/ports" or active=="/roms/ports"))
  if #options==0 and #inventory==0 and (#(env.targets or {})==0 or single_legacy)
      and #(records or {})==0 and active~="" and not active:match("/ports_script$") and not active:match("/port%-scripts$") then
    -- Older firmware without mount discovery: retain its configured single-root
    -- behavior only when there is no detected alternative or scoped ownership.
    return {{label="Pasta atual",data=active,scripts=active,legacy=true}},false
  end
  return options,unverified
end
function M.inspect(p)
  local U=require("lib.util")
  local C=require("config")
  local E=require("core.environment")
  local active=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
  local reg=require("core.installed_targets").open()
  if not reg then return {},true end
  local env=E.inspect({targets_only=true})
  return M.choices(p,env,T.inspect(env),active,reg.list())
end
function M.resolve_choice(choice)
  local U=require("lib.util")
  local C=require("config")
  if not choice.ref then
    local current=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
    if choice.legacy and current==choice.data then return {} end
    return nil
  end
  local t=T.resolve(choice.ref,T.inspect(),true)
  if not t or t.data~=choice.data or t.scripts~=choice.scripts then return nil end
  if choice.legacy then
    local current=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
    if current~=t.data or t.data~=t.scripts then return nil end
    return {legacy_target_ref=t.ref}
  end
  return {target_ref=t.ref}
end
-- A legacy catalog row must not launch/delete a scoped-owned instance.
function M.legacy_conflict(p,inventory,records,active,found)
  local names={}
  for _,n in ipairs(found or {}) do if type(n)=="string" then names[n:lower()]=true end end
  for _,rec in ipairs(records or {}) do
    local t=T.resolve(rec.target,inventory,false)
    if t and (t.data==active or t.scripts==active) then
      if rec.id==p.id then return true end
      for _,e in ipairs(rec.entries or {}) do if names[e.name:lower()] then return true end end
    elseif not t and rec.id==p.id then
      -- Missing target: don't reinterpret its record as the default card.
      return true
    end
  end
  return false
end
function M.block_legacy_action(p,found)
  local U=require("lib.util")
  local C=require("config")
  local reg=require("core.installed_targets").open()
  if not reg then return true end
  local rows=reg.list()
  if #rows==0 then return false end
  local active=U.trim(U.capture("readlink -f -- "..U.shq(C.PORTS_DIR).." 2>/dev/null") or "")
  return M.legacy_conflict(p,T.inspect(),rows,active,found)
end
return M
