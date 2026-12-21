-- Read-only labels; never use this cached display state for filesystem writes.
local M={labels={},generation=0}
function M.build(rows)
  local slots={}
  for _,row in ipairs(rows or {}) do
    local id=row.catalog_id
    local slot=row.target_slot
    if id and (slot=="SD1" or slot=="SD2") then
      slots[id]=slots[id] or {}
      slots[id][slot]=true
    end
  end
  local labels={}
  for id,s in pairs(slots) do
    labels[id]=s.SD1 and s.SD2 and "SD1 + SD2" or (s.SD1 and "SD1" or "SD2")
  end
  return labels
end
function M.label(p)
  if not p or p.builtin then return nil end
  if p.scoped_instance or p.target_label then return p.target_slot or p.target_label end
  return M.labels[p.id]
end
function M.invalidate()
  M.generation=M.generation+1
  M.labels={}; M.rows=nil; M.migration=nil; M.active=nil; M.ready=false
end
function M.request(ports)
  M.requested=true
  if M.thread or M.ready or not love or not love.thread then return end
  local ok,err=pcall(function()
    local ch=love.thread.getChannel("hub_location_labels")
    ch:clear()
    M.thread=love.thread.newThread("threads/location_labels_thread.lua")
    M.running_generation=M.generation
    M.thread:start({ports=ports,generation=M.generation,ports_dir=require("config").PORTS_DIR})
  end)
  if not ok then M.thread=nil;M.ready=true end
end
function M.update(ports)
  if not M.thread then return end
  local ch=love.thread.getChannel("hub_location_labels")
  local result=ch:pop()
  if result or M.thread:getError() or not M.thread:isRunning() then
    local generation=M.running_generation
    M.thread=nil;M.running_generation=nil
    if result and result.generation==M.generation then
      M.migration=result.migration; M.labels=result.labels or {};M.rows=result.rows;M.active=result.active;M.ready=true
      return true
    elseif not result and generation==M.generation then M.ready=true;return true
    else M.request(ports) end
  end
end
return M
