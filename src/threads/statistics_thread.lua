-- Small HTTPS requests only; fail closed if TLS or curl is unavailable.
local job=...
local J=require("lib.json")
local U=require("lib.util")
local out=love.thread.getChannel(job.channel)
local function finish(ok,data) out:push({ok=ok,data=data}) end
if not job.url:match("^https://[%w%.%-]+$") or not job.port_id:match("^[%w][%w%.%-_]*$") then return finish(false) end
local base=job.save_dir.."/statistics109_request"
local body,resp=base..".json",base..".response"
if U.exec_ok("test -L "..U.shq(body).." || test -L "..U.shq(resp)) then return finish(false) end
os.remove(body);os.remove(resp)
local args
if job.kind=="event" then
  local f=io.open(body,"wb")
  if not f then return finish(false) end
  local wrote=f:write(J.encode(job.payload));local closed=f:close()
  if not wrote or not closed then os.remove(body);return finish(false) end
  args=" -H 'Content-Type: application/json' --data-binary "..U.shq("@"..body).." "..U.shq(job.url.."/v1/event")
else
  args=" "..U.shq(job.url.."/v1/port?port_id="..job.port_id)
end
-- Use native system libs like fetch.sh, but NEVER bypass certificate validation.
local cmd="case \"${PORTSSTORE_OFFICIAL_LD_SET:-}\" in 1) export LD_LIBRARY_PATH=\"$PORTSSTORE_OFFICIAL_LD_ORIG\";; 0) unset LD_LIBRARY_PATH;; esac; unset LD_PRELOAD; curl -q -sS --fail --proto '=https' --connect-timeout 8 --max-time 20 --max-filesize 65536 -o "..U.shq(resp)..args.." 2>/dev/null"
local ok=U.exec_ok(cmd)
os.remove(body)
local data
if ok then
  local f=io.open(resp,"rb")
  if f then local raw=f:read(65537);f:close();if raw and #raw<=65536 then local valid,v=pcall(J.decode,raw);if valid and type(v)=="table" then data=v end end end
end
os.remove(resp)
finish(data~=nil,data)
