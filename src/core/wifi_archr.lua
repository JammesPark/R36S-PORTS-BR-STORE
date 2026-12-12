-- ArchR native Wi-Fi adapter. Never read saved passphrases or log credentials.
-- See archr-linux/Arch-R wifictl and iwd_get-networks (59517406).
-- Radio/mux enable/disable remain under the firmware's own UI.
local U = require("lib.util")
local A = {}
-- Use the firmware environment, not the libraries selected for the LÖVE runtime.
local function native(cmd)
  local original=os.getenv("R36SBR_NATIVE_LD_PATH")
  local prefix=""
  if os.getenv("R36SBR_NATIVE_LD_CAPTURED")=="1" then
    prefix=os.getenv("R36SBR_NATIVE_LD_SET")=="1"
      and ("export LD_LIBRARY_PATH="..U.shq(original or "").."; ")
      or "unset LD_LIBRARY_PATH; "
  end
  return prefix.."export PATH=/usr/bin:/usr/sbin:/bin:/sbin:$PATH; "..cmd
end
local function has(cmd) return U.exec_ok(native("command -v " .. cmd .. " >/dev/null 2>&1")) end
function A.available()
  -- The native helper is called by wifictl via its absolute path on ArchR.
  -- Accept it even when the launcher's PATH does not expose it.
  return has("wifictl") and has("iwctl") and has("timeout")
    and (has("iwd_get-networks") or U.exec_ok("test -x /usr/bin/iwd_get-networks"))
end
local function run(cmd)
  local out = U.capture(native("{ LC_ALL=C " .. cmd .. "; } 2>&1; echo \"__EXIT:$?\"")) or ""
  local rc = tonumber(out:match("__EXIT:(%d+)%s*$"))
  out = out:gsub("__EXIT:%d+%s*$", ""):gsub("\27%[[%d;?]*[ -/]*[@-~]", ""):gsub("\r", "")
  return out, rc
end
local function iw(args)
  return run("timeout -k 1 6 iwctl --dont-ask " .. args)
end
local function iface_ok(s) return type(s)=="string" and s:match("^wl[%w_.%-]*$") ~= nil end
local function ssid_ok(s)
  return type(s)=="string" and #s>0 and #s<=32 and not s:find("[%z\1-\31\127]") and s:sub(1,1)~="-"
end
local function decode(s)
  return (s:gsub("\\(.)", function(c) return ({["\\"]="\\",t="\t",n="\n",r="\r"})[c] or "\\"..c end))
end
local function security(s)
  return ({open="",wpa2="WPA2",wpa3="WPA3",wep="WEP",["8021x"]="802.1X",psk="WPA2"})[s]
end
function A.parse_scan(out)
  local list, by = {}, {}
  for line in (out or ""):gmatch("[^\n]+") do
    local name,sec,sig,active,known = line:match("^([^\t]+)\t([^\t]+)\t(%d+)\t([01])\t([01])$")
    if name then
      name=decode(name)
      local kind=security(sec)
      if ssid_ok(name) and kind~=nil then
        local row={ssid=name,security=kind,signal=math.max(0,math.min(100,tonumber(sig))),in_use=active=="1",known=known=="1"}
        local prev=by[name]
        if not prev then by[name]=row;list[#list+1]=row
        else
          if row.signal>prev.signal then prev.signal=row.signal;prev.security=row.security end
          prev.in_use=prev.in_use or row.in_use;prev.known=prev.known or row.known
        end
      end
    end
  end
  table.sort(list,function(a,b) if a.in_use~=b.in_use then return a.in_use end;return a.signal>b.signal end)
  return list
end
function A.status()
  local st={backend="archr",available=true,running=U.exec_ok(native("pidof iwd >/dev/null 2>&1")),dns={},connected=false}
  local out=U.capture(native("ls -1 /sys/class/net 2>/dev/null")) or ""
  for name in out:gmatch("[^\n]+") do if iface_ok(name) then st.iface=name;break end end
  if not st.iface or not st.running then return st end
  local q=U.shq(st.iface)
  local dev,rc=iw("device "..q.." show")
  local powered=dev:match("Powered%s+(%S+)")
  if rc==0 and powered then if powered=="on" or powered=="yes" then st.radio=true elseif powered=="off" or powered=="no" then st.radio=false end end
  local show,sc=iw("station "..q.." show")
  if sc==0 then
    st.dev_state=show:match("State%s+(%S+)")
    local ssid=show:match("Connected network[ \t]+([^\n]+)")
    if ssid then st.connection=U.trim(ssid) end
    if st.radio==nil and st.dev_state then st.radio=true end
  end
  local ip=U.capture(native("ip -4 -o addr show dev "..q.." 2>/dev/null")) or ""
  st.ip=ip:match("inet%s+(%d+%.%d+%.%d+%.%d+)/")
  if st.ip and (st.ip:match("^127%.") or st.ip=="0.0.0.0" or st.ip:match("^169%.254%.")) then st.ip=nil end
  st.connected=st.dev_state=="connected" and st.ip~=nil
  if st.connected then st.radio=true end
  for server in (U.read_file("/etc/resolv.conf") or ""):gmatch("nameserver%s+([%x%.:]+)") do st.dns[#st.dns+1]=server end
  return st
end
function A.scan(iface)
  if not iface_ok(iface) then return nil,"noadapter" end
  local out,rc=run("timeout -k 2 45 wifictl scanlist --detail")
  local list=A.parse_scan(out)
  if rc==0 and (#list>0 or U.trim(out)=="") then return list end
  -- A broken wrapper or an older wrapper returning plain names must not
  -- turn secured networks into open networks. Ask the native detailed
  -- helper directly after a bounded scan, retaining security metadata.
  local _,sc=iw("station "..U.shq(iface).." scan")
  if sc~=0 then return nil,"ArchR: scan failed ("..tostring(sc or "?")..")" end
  love.timer.sleep(2)
  out,rc=run("timeout -k 1 15 iwd_get-networks --detail")
  list=A.parse_scan(out)
  if rc==0 and (#list>0 or U.trim(out)=="") then return list end
  return nil,"ArchR: detailed scan unavailable"
end
-- Read only KnownNetwork properties from IWD's D-Bus ObjectManager using the
-- ravel module bundled with ArchR. No access to saved password files.
local known_script=[[
import ravel
bus=ravel.system_bus()
obj=bus.get_proxy_object("net.connman.iwd","/").get_interface("org.freedesktop.DBus.ObjectManager")
for props in obj.GetManagedObjects()[0].values():
    k=props.get("net.connman.iwd.KnownNetwork")
    if not k: continue
    n=k.get("Name",(None,""))[1]
    if n: print(n.replace("\\","\\\\").replace("\t","\\t").replace("\r","\\r").replace("\n","\\n"))
]]
function A.saved()
  local out,rc=run("timeout -k 1 10 python3 -c "..U.shq(known_script))
  if rc~=0 then return nil,"ArchR: saved networks unavailable" end
  local st=A.status()
  local list,seen={},{}
  for line in out:gmatch("[^\n]+") do
    local name=decode(line)
    if ssid_ok(name) and not seen[name] then
      seen[name]=true;list[#list+1]={name=name,ssid=name,uuid=name,active=st.dev_state=="connected" and st.connection==name}
    end
  end
  table.sort(list,function(a,b) if a.active~=b.active then return a.active end;return a.name<b.name end)
  return list
end
local function confirm(ssid,iface)
  -- Never accept an old association or a different network as success.
  for i=1,10 do
    local st=A.status()
    if st.iface==iface and st.connected and st.connection==ssid then return {ok=true,state="connected",ssid=ssid,ip=st.ip} end
    love.timer.sleep(0.5)
  end
  return {state="timeout",ssid=ssid}
end
function A.connect(net,opts)
  local ssid,iface=net.ssid,opts.iface
  if not ssid_ok(ssid) then return {state="unavailable"} end
  if not iface_ok(iface) then return {state="noadapter"} end
  if opts.uuid and opts.uuid~=ssid then return {state="unavailable"} end
  if opts.uuid and not opts.psk then return A.reconnect(ssid,iface) end
  local sec=(net.security or ""):upper()
  if sec:find("802.1X",1,true) then return {state="enterprise"} end
  if sec:find("WEP",1,true) then return {state="wep"} end
  local psk=opts.psk or ""
  if sec~="" and (#psk<8 or #psk>63 or psk:find("[^\32-\126]")) then return {state="auth"} end
  -- The native tool takes its password as argv. Feed through a pipe to a
  -- fixed shell reader, never interpolate the password into shell source,
  -- capture tool output, or write it to a store-owned file. Native argv
  -- may still be visible to privileged local processes during the call.
  -- Only an exit-code file, never a password file. LuaJIT's pclose
  -- result does not reliably expose the subprocess exit status.
  local rcfile=os.tmpname()
  local cmd="IFS= read -r ssid; IFS= read -r psk; timeout -k 3 180 wifictl connect \"$ssid\" \"$psk\" >/dev/null 2>&1; printf '%s' \"$?\" > "..U.shq(rcfile)
  local p=io.popen(native(cmd),"w")
  if not p then os.remove(rcfile);return {state="failed"} end
  local ok=pcall(function() assert(p:write(ssid,"\n",psk,"\n")) end)
  pcall(function() p:close() end);psk=nil
  local rc=tonumber(U.read_file(rcfile) or "")
  os.remove(rcfile)
  if not ok or rc~=0 then return {state=rc==124 and "timeout" or (rc==2 and "auth" or "failed"),ssid=ssid} end
  return confirm(ssid,iface)
end
function A.reconnect(ssid,iface)
  if not ssid_ok(ssid) then return {state="unavailable"} end
  if not iface_ok(iface) then return {state="noadapter"} end
  -- Rejoin precisely this saved network, without reading its saved key.
  local _,rc=run("timeout -k 2 60 iwctl --dont-ask station "..U.shq(iface).." connect "..U.shq(ssid))
  if rc~=0 then return {state=rc==124 and "timeout" or "failed",ssid=ssid} end
  return confirm(ssid,iface)
end
function A.disconnect(iface)
  if not iface_ok(iface) then return false,"noadapter" end
  local _,rc=run("timeout -k 2 20 wifictl disconnect")
  return rc==0,rc==0 and "" or "ArchR: disconnect failed"
end
function A.forget(ssid)
  if not ssid_ok(ssid) then return false,"invalid network" end
  local _,rc=run("timeout -k 2 20 wifictl forget "..U.shq(ssid))
  return rc==0,rc==0 and "" or "ArchR: forget failed"
end
return A
