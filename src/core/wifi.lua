-- All calls that inspect a device or use the system bus run in wifi_thread.
local U=require("lib.util")
local W={cancelled=function() return false end}
local q=U.shq
function W.ip(value)
  local ip=(value or ""):match("^(%d+%.%d+%.%d+%.%d+)")
  if not ip or (value~=ip and not value:match("^%d+%.%d+%.%d+%.%d+/%d+$")) then return end
  local a,b=ip:match("^(%d+)%.(%d+)")
  for n in ip:gmatch("%d+") do if tonumber(n)>255 then return end end
  if tonumber(a)>0 and tonumber(a)<224 and tonumber(a)~=127 and not (tonumber(a)==169 and tonumber(b)==254) then return ip end
end
function W.failure(out,code)
  local s=(out or ""):lower()
  if code==124 or code==3 or s:find("timed out") then return "timeout" end
  if s:find("denied") or s:find("not authorized") or s:find("privileges") then return "permission" end
  if s:find("secret") or s:find("password") or s:find("auth") then return "auth" end
  if s:find("dhcp") or s:find("ip config") then return "dhcp" end
  if code==10 then return "unavailable" end
  if code==8 or code==127 then return "service" end
  return "association"
end

-- LuaJIT io.popen():close() discards the command status. pclose returns the
-- actual wait status. Only a pipe carries credentials, both outputs discarded.
local function private_up(cmd,pass)
  local ok,ffi=pcall(require,"ffi")
  if not ok then return "",127 end
  ffi.cdef[[
    void *popen(const char*,const char*);
    size_t fwrite(const void*,size_t,size_t,void*);
    int pclose(void*);
  ]]
  local line="802-11-wireless-security.psk:"..pass.."\n"
  local pipe=ffi.C.popen(cmd.." passwd-file /dev/stdin >/dev/null 2>&1","w")
  if pipe==nil then return "",127 end
  local count=ffi.C.fwrite(line,1,#line,pipe)
  local status=ffi.C.pclose(pipe)
  if count~=#line or status<0 or status%256~=0 then return "",1 end
  return "",math.floor(status/256)
end

local function run(args,pass,priv)
  local cmd="LC_ALL=C timeout 38 "..(priv and "sudo -n " or "").."nmcli "..args
  if pass then return private_up(cmd,pass) end
  local out=U.capture(cmd.." 2>&1; printf '\\n__rc=%s' $?") or ""
  return out:gsub("\n__rc=%d+$",""),tonumber(out:match("__rc=(%d+)$")) or 127
end
W.run=run
local function nmrun(args,pass)
  local out,code=W.run(args,pass,W.SUDO)
  if code~=0 and not W.SUDO and W.failure(out,code)=="permission" then
    local check,c=W.run("-t -f RUNNING general status",nil,true)
    if c==0 and U.trim(check)=="running" then
      W.SUDO=true
      return W.run(args,pass,true)
    end
  end
  return out,code
end
function W.split(line)
  local t, cur, i = {}, {}, 1
  while i <= #line do
    local ch = line:sub(i, i)
    if ch == "\\" and i < #line then
      cur[#cur + 1] = line:sub(i + 1, i + 1); i = i + 2
    elseif ch == ":" then
      t[#t + 1] = table.concat(cur); cur = {}; i = i + 1
    else
      cur[#cur + 1] = ch; i = i + 1
    end
  end
  t[#t + 1] = table.concat(cur)
  return t
end

local function lines(s)
  local t = {}
  for l in (s or ""):gmatch("[^\n]+") do t[#t + 1] = l end
  return t
end

-- ---------------------------------------------------------------------------
local function nmstatus(prefer)
  local out,code=nmrun("-t -f RUNNING general status")
  if code~=0 or U.trim(out)~="running" then
    local reason=W.failure(out,code)
    if reason=="permission" or reason=="timeout" then return nil,reason end
    return nil,"service"
  end
  local devices,c=nmrun("-t -f DEVICE,TYPE,STATE,CONNECTION device status")
  if c~=0 then return nil,W.failure(devices,c) end
  local best,score=nil,-1
  for _,line in ipairs(lines(devices)) do
    local f=W.split(line)
    if f[2]=="wifi" and f[3]~="unmanaged" and f[1]:match("^[%w._%-]+$") then
      local rank=(prefer==f[1] and 10 or 0)+(f[3]:match("^connected") and 4 or f[3]=="unavailable" and 0 or 2)
      if rank>score then best,score=f,rank end
    end
  end
  if not best then return nil,"noadapter" end
  local st={backend="NetworkManager",iface=best[1],dev_state=best[3],dns={}}
  local radio=U.trim((nmrun("radio wifi")))
  if radio=="enabled" or radio=="disabled" then st.radio=radio=="enabled" end
  local info,rc=nmrun("-t -f GENERAL.STATE,GENERAL.CON-UUID,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show "..q(st.iface))
  if rc~=0 then
    info,rc=nmrun("-t -f GENERAL,IP4 device show "..q(st.iface))
    if rc~=0 then return nil,W.failure(info,rc) end
  end
  for _,l in ipairs(lines(info)) do
    local k,v=l:match("^([^:]+):(.*)$")
    if k=="GENERAL.STATE" then st.state_code=tonumber(v:match("^%d+"))
    elseif k=="GENERAL.CON-UUID" then st.uuid=v
    elseif k and k:match("^IP4%.ADDRESS") then st.ip=st.ip or W.ip(v)
    elseif k=="IP4.GATEWAY" then st.gateway=v
    elseif k and k:match("^IP4%.DNS") then table.insert(st.dns,v) end
  end
  if st.state_code==100 then
    local active=nmrun("-t -f IN-USE,SSID,SIGNAL device wifi list ifname "..q(st.iface).." --rescan no")
    for _,l in ipairs(lines(active)) do
      local f=W.split(l)
      if f[1]=="*" and f[2]~="" then st.connection=f[2];st.signal={quality=tonumber(f[3]) or 0} end
    end
  end
  st.connected=st.connection~=nil and st.ip~=nil
  return st
end
function W.status(prefer)
  W.close()
  local st,err=nmstatus(prefer)
  if not st or st.dev_state=="unavailable" and st.radio~=false then
    local ok,B=pcall(require,"core.wifi_native")
    if ok then
      local native,why=B.detect(prefer,W)
      if native then st=native elseif why and err~="permission" then err=why end
    end
  end
  W.current=st or {reason=err or "service"}
  return W.current
end
function W.scan(iface)
  if W.native then return W.native:scan() end
  local base = "-t -f IN-USE,SSID,SIGNAL,SECURITY,BSSID device wifi list" .. (iface and (" ifname " .. U.shq(iface)) or "")
  local out, code = nmrun(base .. " --rescan yes")
  if W.cancelled() then return nil,"cancelled" end
  if code ~= 0 then out, code = nmrun(base) end           -- sem permissao de nova pesquisa: lista atual
  if code ~= 0 then return nil, W.failure(out,code) end
  local by = {}
  local list = {}
  for _, l in ipairs(lines(out)) do
    local f = W.split(l)
    local ssid = f[2]
    if ssid and ssid ~= "" and ssid ~= "--" then
      local e = {
        ssid = ssid, signal = tonumber(f[3]) or 0, security = (f[4] ~= "--" and f[4] or ""),
        in_use = U.trim(f[1] or "") == "*", bssid = f[5],
      }
      local cur = by[ssid]
      if not cur then by[ssid] = e; list[#list + 1] = e
      else
        if e.signal > cur.signal then cur.signal, cur.bssid = e.signal, e.bssid end
        cur.in_use = cur.in_use or e.in_use
        if cur.security == "" then cur.security = e.security end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.in_use ~= b.in_use then return a.in_use end
    return a.signal > b.signal
  end)
  return list
end

--- Redes salvas (perfis Wi-Fi do NetworkManager). Nao le senhas.
function W.saved()
  if W.native then return W.native:saved() end
  local out, code = nmrun("-t -f NAME,UUID,TYPE,DEVICE connection show")
  if code ~= 0 then return nil, W.failure(out,code) end
  local t = {}
  for _, l in ipairs(lines(out)) do
    local f = W.split(l)
    if W.cancelled() then return nil,"cancelled" end
    if f[3] == "802-11-wireless" or f[3] == "wifi" then
      local ssid = W.ssid(f[2])
      t[#t + 1] = { name = f[1], uuid = f[2], active = f[4] == (W.current or {}).iface, device = f[4], ssid = ssid ~= "" and ssid or f[1] }
    end
  end
  return t
end

--- tipo de seguranca para o NetworkManager (nil = sem suporte aqui)
function W.key_mgmt(security)
  local s = (security or ""):upper()
  if s == "OWE" then return nil,"unsupported" end
  if s == "" then return "none" end
  if s:find("802.1X", 1, true) or s:find("EAP", 1, true) then return nil, "enterprise" end
  if s:find("WPA2", 1, true) or s:find("WPA1", 1, true) or s:match("WPA[^3]") or s == "WPA" then return "wpa-psk" end
  if s:find("WPA3", 1, true) or s:find("SAE", 1, true) then return "sae" end
  if s:find("WEP", 1, true) then return nil, "wep" end
  return "wpa-psk"
end

function W.ssid(id)
  local s,code=nmrun("-g 802-11-wireless.ssid connection show uuid "..q(id))
  if code~=0 then return "" end
  return W.split((s:gsub("[\r\n]+$","")))[1]
end
function W.valid(pass)
  return not pass or (#pass>=8 and #pass<=63 and not pass:find("[%z\r\n]"))
end
function W.verify(status,iface,ssid,id)
  if not status or status.iface~=iface or status.connection~=ssid or (id and status.uuid~=id) then return "association" end
  if not W.ip(status.ip) then return "dhcp" end
  return status.connected and "connected" or "association"
end
local function result(state,st)
  return {state=state,ok=state=="connected",ip=st and st.ip}
end
function W.connect(net,opts)
  local iface,pass,id=opts.iface,opts.psk,opts.uuid
  if not W.valid(pass) then return result("auth") end
  local st=W.current or W.status(iface)
  if not iface or iface~=st.iface then return result("noadapter") end
  if W.cancelled() then return result("cancelled") end
  local ssid=net.ssid
  if W.native then return W.native:connect(net,opts) end
  if id then
    local saved=W.ssid(id)
    if saved=="" or ssid and saved~=ssid then return result("unavailable") end
    ssid=saved
  end
  if not ssid or ssid=="" or ssid:find("[%z\r\n]") then return result("unavailable") end
  if W.verify(st,iface,ssid,id)=="connected" then return result("connected",st) end
  local created
  if not id or pass then
    local km,err=W.key_mgmt(net.security)
    if not km then return result(err) end
    if km~="none" and not pass then return result("auth") end
    local args="connection add save no type wifi ifname "..q(iface).." con-name "..q(ssid)..
      " ssid "..q(ssid).." connection.autoconnect no"
    if km~="none" then args=args.." wifi-sec.key-mgmt "..km end
    local out,code=nmrun(args)
    id=out:match("%(([%x%-]+)%)%.?%s*$") or out:match("%((%x%x%x%x%x%x%x%x%-%x+%-%x+%-%x+%-%x+)%)%s+successfully")
    if code~=0 or not id then return result(W.failure(out,code)) end
    created=id
  end
  local reason="cancelled"
  if not W.cancelled() then
    local out,code=nmrun("--wait 30 connection up uuid "..q(id).." ifname "..q(iface),pass)
    reason=W.failure(out,code)
    for i=1,code==0 and 8 or 1 do
      st=nmstatus(iface)
      local phase=W.verify(st,iface,ssid,id)
      if phase=="connected" then
        if created then nmrun("connection modify uuid "..q(created).." connection.autoconnect yes") end
        return result(phase,st)
      end
      if W.cancelled() then reason="cancelled";break end
      if phase=="dhcp" or st and st.state_code==70 then reason="dhcp"
      elseif code==0 then reason="association"
      elseif pass and code==4 then
        local detail=nmrun("-g GENERAL.REASON device show "..q(iface))
        if detail:lower():match("secret") or detail:lower():match("auth") then reason="auth" end
      end
      if code==0 then love.timer.sleep(0.4) end
    end
  end
  -- Never delete a pre-existing profile or a live/pending connection.
  if created then
    local active,rc=nmrun("-g UUID connection show --active")
    if rc==0 and not active:find(created,1,true) then nmrun("connection delete uuid "..q(created)) end
  end
  return result(reason)
end
function W.reconnect(uuid,iface)
  return W.connect({},{iface=iface,uuid=uuid})
end
function W.disconnect(iface,id)
  if W.native then return W.native:disconnect(id) end
  if not id or W.current.uuid~=id or W.current.iface~=iface then return false,"unavailable" end
  local o,c=nmrun("--wait 12 connection down uuid "..q(id))
  return c==0,W.failure(o,c)
end
function W.forget(id)
  if W.native then return W.native:forget(id) end
  if W.ssid(id)=="" then return false,"unavailable" end
  local o,c=nmrun("connection delete uuid "..q(id))
  return c==0,W.failure(o,c)
end
function W.close()
  if W.native then W.native.bus:close();W.native=nil end
end
return W
