require("love.filesystem")
require("love.timer")
local name,job=...
local W=require("core.wifi")
local cancel=love.thread.getChannel(name.."_cancel")
W.cancelled=function() return cancel:peek()~=nil end
local op=job.op
local r={t="done",op=op,id=job.id}
local ok=pcall(function()
  local st=W.status(job.iface)
  r.status=st
  if op=="status" then return end
  if not st.iface then r.error=st.reason or "noadapter";return end
  if W.cancelled() then r.error="cancelled";return end
  if op=="scan" then
    if st.radio~=false then r.list,r.error=W.scan(st.iface) else r.list={} end
    return
  elseif op=="saved" then
    r.list,r.error=W.saved()
    return
  end
  if st.backend~=job.backend or st.iface~=job.iface then r.error="unavailable";return end
  if op=="connect" then r.result=W.connect(job.net,job)
  elseif op=="reconnect" then r.result=W.reconnect(job.uuid,job.iface)
  elseif op=="disconnect" then r.ok,r.detail=W.disconnect(job.iface,job.uuid)
  elseif op=="forget" then r.ok,r.detail=W.forget(job.uuid);r.list=W.saved() end
  job.psk=nil
  r.status=W.status(job.iface)
end)
job.psk=nil
pcall(W.close)
if not ok then r.error="failed";r.status=r.status or {reason="failed"} end
-- Firmware identity is diagnostic only: the actual Wi-Fi backend is still
-- selected by live NetworkManager/ConnMan/iwd capabilities.
local identified,os=pcall(function() return require("core.osdetect").detect() end)
if identified and r.status then r.status.firmware=os.id;r.status.firmware_confidence=os.confidence end
love.thread.getChannel(name):push(r)
