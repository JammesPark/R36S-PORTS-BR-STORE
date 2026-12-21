-- Native ConnMan and iwd clients. No service activation, global radio change
-- or access to saved secrets. Object paths come from the current bus owner.
local U=require("lib.util")
local N={}
N.__index=N
local manager,service="net.connman.Manager","net.connman.Service"
local iwd="net.connman.iwd"
local station,network,known=iwd..".Station",iwd..".Network",iwd..".KnownNetwork"
local function ip(iface)
  if not iface or not iface:match("^[%w_.%-]+$") then return end
  return (U.capture("LC_ALL=C timeout 3 ip -4 -o addr show dev "..U.shq(iface).." scope global 2>/dev/null") or ""):match("inet%s+([%d.]+)")
end
local function security(kind)
  return ({none="",open="",psk="WPA2",sae="WPA3",wep="WEP",owe="OWE"})[kind] or "EAP"
end
local function sort(list)
  table.sort(list,function(a,b)
    if a.in_use~=b.in_use then return a.in_use end
    return a.signal>b.signal
  end)
  return list
end
local function add(self,id,ssid,sec,signal,active,profile)
  if not ssid or ssid=="" then return end
  local row={ssid=ssid,security=security(sec),signal=signal or 0,in_use=active==true,path=id}
  table.insert(self.nets,row)
  if profile then self.profiles[profile]={ssid=ssid,name=ssid,uuid=profile,active=row.in_use,path=id} end
  if active then self.st.signal={quality=row.signal};self.st.connection=ssid;self.st.uuid=profile or id;self.active=id end
end
function N:connman(prefer)
  local tech,err=self.bus:call("/",manager,"GetTechnologies")
  if not tech then return nil,err end
  for _,v in ipairs(tech) do
    if v[2].Type=="wifi" then self.tech=v[1];self.st.radio=v[2].Powered end
  end
  if not self.tech then return nil,"noadapter" end
  local devices,why=self.bus:call("/",manager,"GetServices")
  if not devices then return nil,why end
  local st=self.st
  for _,v in ipairs(devices) do
    local p=v[2]
    local iface=(p.Ethernet or {}).Interface
    if p.Type=="wifi" and iface and (not prefer or iface==prefer) then
      if not st.iface or p.State=="online" or p.State=="ready" then st.iface=iface end
    end
  end
  if not st.iface then
    local n=require("core.net").wifi_iface(prefer)
    st.iface=type(n)=="table" and n.name or n
  end
  for _,v in ipairs(devices) do
    local p=v[2]
    local iface=(p.Ethernet or {}).Interface
    if p.Type=="wifi" and (iface==st.iface or not iface and not prefer) then
      local active=(p.State=="online" or p.State=="ready") and iface==st.iface and iface~=nil
      add(self,v[1],p.Name,(p.Security or {})[1],p.Strength,active,p.Favorite and v[1])
      if active then st.ip=self.W.ip((p.IPv4 or {}).Address) end
    end
  end
  return st
end
function N:iwd(prefer)
  local objs,err=self.bus:call("/","org.freedesktop.DBus.ObjectManager","GetManagedObjects")
  if not objs then return nil,err end
  local st=self.st
  for path,obj in pairs(objs) do
    local dev=obj[iwd..".Device"]
    local s=obj[station]
    if dev and s and (not prefer or prefer==dev.Name) and (not self.dev or s.State=="connected") then
      self.dev=path;st.iface=dev.Name;st.radio=dev.Powered;st.dev_state=s.State
      self.scanning=s.Scanning
    end
    if obj[known] then
      local name=obj[known].Name
      self.profiles[path]={uuid=path,name=name,ssid=name,active=false}
    end
  end
  if not self.dev then return nil,"noadapter" end
  local order,why=self.bus:call(self.dev,station,"GetOrderedNetworks")
  if not order then return nil,why end
  for _,pair in ipairs(order) do
    local path=pair[1]
    local p=(objs[path] or {})[network]
    if p then
      local active=st.dev_state=="connected" and objs[self.dev][station].ConnectedNetwork==path
      add(self,path,p.Name,p.Type,math.max(0,math.min(100,math.floor(200+pair[2]/50))),active,p.KnownNetwork)
    end
  end
  return st
end
function N:refresh(prefer)
  self.st={backend=self.cm and "ConnMan" or "iwd"}
  self.nets,self.profiles,self.active,self.dev,self.tech={},{}
  local st,why
  if self.cm then st,why=self:connman(prefer) else st,why=self:iwd(prefer) end
  if not st then return nil,why end
  if st.connection and not st.ip then st.ip=self.W.ip(ip(st.iface)) end
  st.connected=st.ip~=nil and st.connection~=nil
  if not st.iface then st.reason="noadapter" end
  return st
end
function N.detect(prefer,W)
  local ok,B=pcall(require,"core.wifi_bus")
  if not ok then return end
  local bus=B.open()
  if not bus then return end
  local self=setmetatable({bus=bus,W=W},N)
  local reason
  for _,owner in ipairs({"net.connman",iwd}) do
    if bus:select(owner) then
      self.cm=owner=="net.connman"
      local st,why=self:refresh(prefer)
      if st and st.iface then W.native=self;return st end
      if st then why=st.reason end
      reason=why
      if why~="noadapter" then break end
    end
  end
  bus:close()
  return nil,reason
end
function N:scan()
  local _,why=self.bus:call(self.tech or self.dev,self.cm and "net.connman.Technology" or station,"Scan")
  if why and why~="busy" and #self.nets==0 then return nil,why end
  for _=1,12 do
    if self.W.cancelled() then return nil,"cancelled" end
    if not self.cm then love.timer.sleep(0.25) end
    local st,e=self:refresh(self.st.iface)
    if not st then return nil,e end
    if not self.scanning then break end
  end
  return sort(self.nets),why
end
function N:saved()
  local list={}
  for _,p in pairs(self.profiles) do list[#list+1]=p end
  table.sort(list,function(a,b) return a.ssid<b.ssid end)
  return list
end
function N:connect(net,opts)
  local profile=opts.uuid and self.profiles[opts.uuid]
  if opts.uuid and not profile then return {state="unavailable"} end
  local ssid=net.ssid or profile and profile.ssid
  local target
  for _,v in ipairs(self.nets) do
    if v.ssid==ssid and (not profile or profile.path==v.path) and (not net.path or net.path==v.path)
        and (not net.security or net.security==v.security) then target=v;break end
  end
  if not target then return {state="unavailable"} end
  if not profile and not self.W.key_mgmt(target.security) then return {state="enterprise"} end
  local ok,reason=self.bus:connect(self.cm,target.path,opts.psk,self.W.cancelled)
  if not ok then return {state=reason} end
  for _=1,16 do
    local st,e=self:refresh(opts.iface)
    if not st then return {state=e} end
    reason=self.W.verify(st,opts.iface,ssid)
    if reason=="connected" and self.active==target.path then return {ok=true,state=reason,ip=st.ip} end
    if self.W.cancelled() then return {state="cancelled"} end
    love.timer.sleep(0.5)
  end
  return {state=reason=="dhcp" and "dhcp" or "association"}
end
function N:disconnect(id)
  if not id or not self.active or id~=self.st.uuid then return false,"unavailable" end
  return self.bus:call(self.cm and self.active or self.dev,self.cm and service or station,"Disconnect")
end
function N:forget(id)
  if not self.profiles[id] then return false,"unavailable" end
  return self.bus:call(id,self.cm and service or known,self.cm and "Remove" or "Forget")
end
return N
