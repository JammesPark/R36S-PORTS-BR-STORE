-- Private system-bus connection per Wi-Fi worker. Only contact running
-- services by unique owner. No agent or match rule survives the worker.
local ffi=require("ffi")
local lib=ffi.load("libsystemd.so.0")
ffi.cdef[[
typedef struct sd_bus sd_bus;
typedef struct sd_bus_message msg;
typedef struct { const char *name,*message; int owned; } wifi_error;
int sd_bus_open_system(sd_bus **);
sd_bus *sd_bus_flush_close_unref(sd_bus *);
int sd_bus_message_new_method_call(sd_bus *,msg **,const char*,const char*,const char*,const char*);
int sd_bus_message_new_method_return(msg*,msg**);
int sd_bus_message_append_basic(msg*,char,const void*);
int sd_bus_message_open_container(msg*,char,const char*);
int sd_bus_message_close_container(msg*);
int sd_bus_message_peek_type(msg*,char*,const char**);
int sd_bus_message_read_basic(msg*,char,void*);
int sd_bus_message_enter_container(msg*,char,const char*);
int sd_bus_message_exit_container(msg*);
int sd_bus_message_skip(msg*,const char*);
int sd_bus_message_get_reply_cookie(msg*,uint64_t*);
const wifi_error *sd_bus_message_get_error(msg*);
const char *sd_bus_message_get_sender(msg*);
const char *sd_bus_message_get_path(msg*);
const char *sd_bus_message_get_member(msg*);
int sd_bus_message_is_method_call(msg*,const char*,const char*);
msg *sd_bus_message_unref(msg*);
int sd_bus_send(sd_bus*,msg*,uint64_t*);
int sd_bus_process(sd_bus*,msg**);
int sd_bus_wait(sd_bus*,uint64_t);
int sd_bus_call(sd_bus*,msg*,uint64_t,wifi_error*,msg**);
void sd_bus_error_free(wifi_error*);
int sd_bus_reply_method_errorf(msg*,const char*,const char*,...);
]]
local B={}
B.__index=B
local function str(p) if p~=nil then return ffi.string(p) end end
local types={y="uint8_t",b="int",n="int16_t",q="uint16_t",i="int32_t",u="uint32_t",
 x="int64_t",t="uint64_t",d="double",h="int",s="const char*",o="const char*",g="const char*"}
local function unpack_one(m,depth)
  assert(depth<18)
  local tp,sig=ffi.new("char[1]"),ffi.new("const char*[1]")
  local r=lib.sd_bus_message_peek_type(m,tp,sig)
  assert(r>=0)
  if r==0 then return nil end
  local k=string.char(tp[0])
  if types[k] then
    local val=ffi.new(types[k].."[1]")
    assert(lib.sd_bus_message_read_basic(m,tp[0],val)>0)
    if k=="s" or k=="o" or k=="g" then return str(val[0]) end
    if k=="b" then return val[0]~=0 end
    return tonumber(val[0])
  end
  assert(lib.sd_bus_message_enter_container(m,tp[0],sig[0])>0)
  local arr={}
  local dict=k=="a" and str(sig[0]):sub(1,1)=="{"
  while true do
    local v=unpack_one(m,depth+1)
    if v==nil then break end
    if dict then arr[v[1]]=v[2] else arr[#arr+1]=v end
    if k=="e" and (v=="Passphrase" or v=="Password" or v=="PreSharedKey") then
      assert(lib.sd_bus_message_skip(m,"v")>0)
      arr[2]=true
      break
    end
  end
  assert(lib.sd_bus_message_exit_container(m)>=0)
  if k=="v" then return arr[1] end
  return arr
end
local function classify(name)
  name=(name or ""):lower()
  if name:find("denied") or name:find("permission") or name:find("authorized") then return "permission" end
  if name:find("passphrase") or name:find("key") or name:find("auth") then return "auth" end
  if name:find("timeout") or name:find("noreply") then return "timeout" end
  if name:find("inprogress") then return "busy" end
  return "association"
end
function B.open()
  local ptr=ffi.new("sd_bus*[1]")
  if lib.sd_bus_open_system(ptr)<0 then return end
  return setmetatable({bus=ffi.gc(ptr[0],lib.sd_bus_flush_close_unref)},B)
end
function B:close()
  if self.bus then lib.sd_bus_flush_close_unref(ffi.gc(self.bus,nil));self.bus=nil end
end
local function message(self,path,iface,method,kind,arg)
  local p=ffi.new("msg*[1]")
  assert(lib.sd_bus_message_new_method_call(self.bus,p,self.owner or "org.freedesktop.DBus",path,iface,method)>=0)
  local m=ffi.gc(p[0],lib.sd_bus_message_unref)
  if kind then assert(lib.sd_bus_message_append_basic(m,kind:byte(),arg)>=0) end
  return m
end
function B:call(path,iface,method,kind,arg)
  local query=message(self,path,iface,method,kind,arg)
  local reply,e=ffi.new("msg*[1]"),ffi.new("wifi_error[1]")
  if lib.sd_bus_call(self.bus,query,4000000,e,reply)<0 then
    local err=classify(str(e[0].name))
    lib.sd_bus_error_free(e)
    return nil,err
  end
  local m=ffi.gc(reply[0],lib.sd_bus_message_unref)
  local data=unpack_one(m,0)
  if data==nil then return true end
  return data
end
function B:select(service)
  self.owner=nil
  self.owner=self:call("/org/freedesktop/DBus","org.freedesktop.DBus","GetNameOwner","s",service)
  return self.owner
end
local agent="/org/r36s/ExperimentalWifi"
local function respond(self,m,cm,pass)
  local p=ffi.new("msg*[1]")
  assert(lib.sd_bus_message_new_method_return(m,p)>=0)
  local r=ffi.gc(p[0],lib.sd_bus_message_unref)
  local function add(v) assert(lib.sd_bus_message_append_basic(r,115,v)>=0) end
  if cm then
    assert(lib.sd_bus_message_open_container(r,97,"{sv}")>=0)
    assert(lib.sd_bus_message_open_container(r,101,"sv")>=0)
    add("Passphrase")
    assert(lib.sd_bus_message_open_container(r,118,"s")>=0)
  end
  if pass then add(pass) end
  if cm then for _=1,3 do assert(lib.sd_bus_message_close_container(r)>=0) end end
  assert(lib.sd_bus_send(self.bus,r,nil)>=0)
end
function B:connect(cm,path,pass,cancel)
  local mgr=cm and "net.connman.Manager" or "net.connman.iwd.AgentManager"
  local root=cm and "/" or "/net/connman/iwd"
  local iface=cm and "net.connman.Service" or "net.connman.iwd.Network"
  local api=cm and "net.connman.Agent" or "net.connman.iwd.Agent"
  if pass then
    local reg,err=self:call(root,mgr,"RegisterAgent","o",agent)
    if not reg then return nil,err end
  end
  local id=ffi.new("uint64_t[1]")
  if lib.sd_bus_send(self.bus,message(self,path,iface,"Connect"),id)<0 then return nil,"service" end
  local deadline=love.timer.getTime()+35
  local used=false
  while love.timer.getTime()<deadline do
    if cancel() then return nil,"cancelled" end
    local pp=ffi.new("msg*[1]")
    local rc=lib.sd_bus_process(self.bus,pp)
    if rc<0 then return nil,"service" end
    if rc==0 then lib.sd_bus_wait(self.bus,100000)
    elseif pp[0]~=nil then
      local m=ffi.gc(pp[0],lib.sd_bus_message_unref)
      local reply=ffi.new("uint64_t[1]")
      if lib.sd_bus_message_get_reply_cookie(m,reply)>=0 and reply[0]==id[0] then
        local e=lib.sd_bus_message_get_error(m)
        if e~=nil then return nil,classify(str(e.name)) end
        return true
      end
      if str(lib.sd_bus_message_get_sender(m))==self.owner and str(lib.sd_bus_message_get_path(m))==agent
          and lib.sd_bus_message_is_method_call(m,api,nil)>0 then
        local op=str(lib.sd_bus_message_get_member(m))
        if op=="Release" or op=="Cancel" then respond(self,m,false,nil)
        elseif op=="ReportError" then
          local target=unpack_one(m,0)
          local reason=unpack_one(m,0)
          respond(self,m,false,nil)
          if target==path then return nil,classify(reason) end
        elseif pass and not used and op==(cm and "RequestInput" or "RequestPassphrase")
            and unpack_one(m,0)==path and (not cm or unpack_one(m,0).Passphrase) then
          respond(self,m,cm,pass);used=true
        else
          lib.sd_bus_reply_method_errorf(m,"org.freedesktop.DBus.Error.AccessDenied","Unsupported request")
          if used then return nil,"auth" end
        end
      end
    end
  end
  return nil,"timeout"
end
return B
