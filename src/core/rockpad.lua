-- Linux input.h, little-endian ARM Linux. No event stream, grab or writes.
local R={down={},devices={}}
local clicks=require("core.stick_clicks")
local elec=clicks.elec
local FN_KEY=0x1d0 -- Linux input-event-codes.h: KEY_FN
local codes={[0x136]="leftshoulder",[0x137]="rightshoulder",[0x13c]="shot",[0x13d]="l3",[0x13e]="r3"}
-- KEY_MAX=0x2ff. EVIOCGBIT(EV_KEY,96), EVIOCGKEY(96).
local CAPS,STATE=0x80604521,0x80604518
local function bit(b,n,size)
  local i=math.floor(n/8)
  return i<(size or 96) and math.floor((b[i] or 0)/2^(n%8))%2==1
end
function R.decode(bytes,size)
  local state={}
  for code,id in pairs(codes) do if bit(bytes,code,size) then state[id]=true end end
  return state
end
function R.detect(osr,cfw)
  for line in (osr or ""):lower():gmatch("[^\r\n]+") do
    local k,v=line:match("^%s*([%w_]+)%s*=(.*)")
    if (k=="id" or k=="name" or k=="pretty_name") and v:find("%f[%w]rocknix%f[%W]") then return true end
  end
  return (cfw or ""):lower()=="rocknix"
end
function R.capabilities(b,n,joystick)
  local relevant={}
  for k in pairs(codes) do if bit(b,k,n) then relevant[k]=true end end
  -- TRIGGER_HAPPY is not a semantic mapping. Require explicit calibration.
  for k=0x2c2,0x2e7 do if bit(b,k,n) then relevant[k]=true end end
  local game=joystick or bit(b,0x130,n) or bit(b,0x131,n) or bit(b,0x220,n)
    or relevant[0x136] or relevant[0x137] or relevant[0x13c] or relevant[0x13d] or relevant[0x13e]
    or (bit(b,0x2c0,n) and bit(b,0x2c1,n) and bit(b,0x2c2,n))
  if game and next(relevant) then return relevant end
end
-- ELEC: only accept a dedicated kernel KEY_FN node, never guess that
-- BTN_MODE or F12 is a physical FN. Leave ordinary keyboards/gamepads alone.
function R.fn_capabilities(b,n,tags)
  if not bit(b,FN_KEY,n) or (tags or ""):find("ID_INPUT_KEYBOARD=1",1,true)
      or (tags or ""):find("ID_INPUT_JOYSTICK=1",1,true) then return end
  for k=0x130,0x13f do if bit(b,k,n) then return end end
  for k=16,50 do if bit(b,k,n) then return end end
  for k=0x2c0,0x2e7 do if bit(b,k,n) then return end end
  return {[FN_KEY]=true}
end
local ffi,bytes,enabled,focus,nextScan
local function log(msg) print("[rockpad] "..msg) end
local function query(fd,op)
  ffi.fill(bytes,96)
  local n=ffi.C.ioctl(fd,op,ffi.cast("void *",bytes))
  if n<=0 or n>96 then log("ioctl="..op.." bytes="..n.." errno="..ffi.errno());return end
  return n
end
local function remove(path,d)
  for code in pairs(d.held) do clicks.linux(d,code,false) end
  ffi.C.close(d.fd)
  d.gone=true
  R.devices[path]=nil
end
local function probe(path,U)
  local fd=ffi.C.open(path,0x80800)
  if fd<0 then return nil,"open errno="..ffi.errno() end
  local ok,dev=pcall(function()
    local n=query(fd,CAPS)
    if not n then return end
    local sys="/sys/class/input/"..path:match("event%d+$")
    local num=(U.read_file(sys.."/dev") or ""):match("^(%d+:%d+)")
    local tags=num and U.read_file("/run/udev/data/c"..num) or ""
    tags=tags or ""
    local caps
    if elec then caps=R.fn_capabilities(bytes,n,tags)
    else caps=R.capabilities(bytes,n,tags:find("ID_INPUT_JOYSTICK=1",1,true)) end
    if not caps then log(path:match("event%d+$").." sem botões de jogo relevantes");return end
    local phys=U.read_file(sys.."/device/phys") or ""
    local parent=(U.capture("readlink -f "..sys.."/device") or ""):gsub("/input/input%d+%s*$","")
    local key=parent..phys..(U.read_file(sys.."/device/name") or "")
    if key=="" then key=path end
    local hash=love.data.encode("string","hex",love.data.hash("sha256",key))
    local list={}
    for k in pairs(caps) do list[#list+1]=string.format("%x",k) end
    table.sort(list)
    local group=love.data.encode("string","hex",love.data.hash("sha256",parent)):sub(1,10)
    log("grupo="..group.." selecionado "..path:match("event%d+$").." caps="..table.concat(list,",").." bytes="..n)
    local function number(k)
      local hex=(U.read_file(sys.."/device/id/"..k) or ""):match("%x+")
      return hex and tonumber(hex,16)
    end
    return {fd=fd,vendor=number("vendor"),product=number("product"),linuxKey="linux_"..hash,path=path,caps=caps,held={},mapped=elec and {[FN_KEY]="shot"} or codes}
  end)
  if not dev or not ok then ffi.C.close(fd);return nil,not ok and "falha de identificação" or nil end
  return dev
end
local function discover()
  local U=require("lib.util")
  if not ffi then
    local api=require("ffi")
    api.cdef[[int open(const char*,int,...); int ioctl(int,unsigned long,...); int close(int);]]
    bytes=api.new("unsigned char[96]")
    ffi=api
  end
  local paths=U.capture("printf '%s\\n' /dev/input/event*") or ""
  local count,seen=0,{}
  for path in paths:gmatch("[^\n]+") do
    if path:match("^/dev/input/event%d+$") then
      seen[path]=true
      if not R.devices[path] then
        local d,why=probe(path,U)
        if d then
          for _,other in pairs(R.devices) do
            if other.linuxKey==d.linuxKey then other.ambiguous=true;d.ambiguous=true end
          end
          R.devices[path]=d
        elseif why and not R.warned then log(why);R.warned=true end
      end
      if R.devices[path] then count=count+1 end
    end
  end
  for path,d in pairs(R.devices) do if not seen[path] then remove(path,d) end end
  if R.count~=count then log((elec and "ELEC FN" or "ROCKNIX gamepads").." Linux legíveis="..count);R.count=count end
end
function R.close()
  for path,d in pairs(R.devices) do remove(path,d) end
  R.down,R.combo,R.count,nextScan={},nil,nil,nil
end
function R.publish(d,b,n)
  local left,right=false,false
  for code in pairs(d.caps) do
    local on=bit(b,code,n)
    if on~=d.held[code] then
      d.held[code]=on
      if not elec or not d.ambiguous then clicks.linux(d,code,on) end
    end
    if code==0x136 then left=on elseif code==0x137 then right=on end
  end
  if left then R.down.leftshoulder=true end
  if right then R.down.rightshoulder=true end
  if left and right then R.combo=d end
end
-- Only complement a unique SDL / evdev pair. Shared parents are diagnostic
-- evidence only, never sufficient authority to merge two devices.
function R.partner(j)
  if elec then return end
  if not j or not j.getDeviceInfo then return end
  local v,p=j:getDeviceInfo()
  if not v or not p or v==0 or p==0 then return end
  for _,other in ipairs(love.joystick.getJoysticks()) do
    local a,b=other:getDeviceInfo()
    if other~=j and a==v and b==p then return end
  end
  local found
  for _,d in pairs(R.devices) do
    if d.vendor==v and d.product==p then
      if found or d.ambiguous or d.gone then return end
      found=d
    end
  end
  return found
end
local function poll()
  local t=love.timer.getTime()
  if not nextScan or t>=nextScan then discover();nextScan=t+5 end
  R.down,R.combo={},nil
  for path,d in pairs(R.devices) do
    local n=query(d.fd,STATE)
    if not n then remove(path,d)
    else
      if d.size~=n then log("estado bytes="..n);d.size=n end
      R.publish(d,bytes,n)
    end
  end
end
function R.update()
  if enabled==nil then
    enabled=elec or R.detect(require("lib.util").read_file("/etc/os-release"),os.getenv("CFW_NAME"))
    log((elec and "ELEC FN" or "ROCKNIX").."="..tostring(enabled))
  end
  if not enabled then return end
  local s=App.current()
  local active=love.window.hasFocus() and s and s.name~="tester"
  if focus~=active then log("foco e leitura="..tostring(active));focus=active end
  if not active then R.close();return end
  if not pcall(poll) then
    log("falha FFI/sondagem • leitura suspensa")
    R.close();enabled=false
  end
end
return R
