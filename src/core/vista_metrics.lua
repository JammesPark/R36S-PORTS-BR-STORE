-- Read-only cached metrics. No privileged commands and no estimated values.
local M={values={},last={},previous=nil}
local function read(path)
 local f=io.open(path,"r");if not f then return nil end
 local s=f:read("*a");f:close();return s
end
M.read=read
local function pct(x)return math.max(0,math.min(100,x))end
function M.cpu_sample(raw)
 local line=raw and raw:match("^cpu%s+([^\n]+)")
 if not line then return nil end
 local v={};for n in line:gmatch("%d+")do v[#v+1]=tonumber(n)end
 if #v<4 then return nil end
 local total=0;for i=1,math.min(#v,8)do total=total+v[i]end
 return {total=total,idle=v[4]+(v[5] or 0)}
end
function M.cpu_percent(a,b)
 if not a or not b then return nil end
 local dt=b.total-a.total;local di=b.idle-a.idle
 if dt<=0 or di<0 or di>dt then return nil end
 return pct(100*(dt-di)/dt)
end
function M.memory(raw)
 if not raw then return nil end
 local total=tonumber(raw:match("MemTotal:%s+(%d+)"))
 local available=tonumber(raw:match("MemAvailable:%s+(%d+)"))
 if not total or total<=0 or not available or available>total then return nil end
 return {pct=pct((total-available)*100/total),used=(total-available)*1024,total=total*1024}
end
function M.temperature()
 -- Use thermal zones explicitly identified as CPU/SoC, not battery or GPU.
 for i=0,15 do
  local base="/sys/class/thermal/thermal_zone"..i.."/"
  local kind=(M.read(base.."type") or ""):lower()
  if kind:find("cpu",1,true) or kind:find("soc",1,true) or kind:find("rockchip",1,true) then
   local t=tonumber(M.read(base.."temp") or "")
   if t and math.abs(t)>200 then t=t/1000 end
   if t and t>=-20 and t<=150 then return t end
  end
 end
end
function M.wireless(raw)
 if not raw then return nil end
 local best
 for line in raw:gmatch("[^\n]+")do
  local name,quality,dbm=line:match("^%s*([^%s:]+):%s+%x+%s+([%d%.]+)%s+([%-%.%d]+)")
  if name then
   local signal=tonumber(dbm);local link=tonumber(quality)
   if signal and signal<0 and (not best or signal>best.dbm)then best={name=name,dbm=signal,quality=link}end
  end
 end
 return best
end
local function sample(key,interval,now,fn)
 if M.last[key] and now-M.last[key]<interval then return end
 M.last[key]=now
 local ok,v=pcall(fn);if ok then M.values[key]=v else M.values[key]=nil end
end
function M.get(id,now)
 now=now or love.timer.getTime()
 if id=="cpu" then
  sample(id,2,now,function()
   local cur=M.cpu_sample(M.read("/proc/stat"));local result=M.cpu_percent(M.previous,cur);M.previous=cur;return result
  end)
 elseif id=="ram" then sample(id,3,now,function()return M.memory(M.read("/proc/meminfo"))end)
 elseif id=="temp" then sample(id,10,now,M.temperature)
 elseif id=="storage" then
  sample(id,30,now,function()
   local P=require("core.sysinfo");local out={}
   for _,x in ipairs(P.collect_storage().storage or {}) do
    local card=tostring(x.label):lower()
    if (card=="sd1" or card=="sd2") and x.ok and type(x.free)=="number" then out[card]=x.free end
   end
   return out
  end)
 elseif id=="network" then sample(id,5,now,function()
   local wireless=M.wireless(M.read("/proc/net/wireless"))
   local st=require("core.net").current()
   return {connected=st and st.connected,known=st~=nil,iface=st and st.iface or (wireless and wireless.name),dbm=wireless and wireless.dbm}
  end)
 elseif id=="downloads" then
  sample(id,1,now,function()
   local D=require("core.downloads");local e=D.active()
   if not e then return {active=false,waiting=D.waiting_count()}end
   local p=e.total and e.total>0 and pct(100*(e.done or 0)/e.total) or nil
   return {active=true,pct=p,phase=e.phase,waiting=D.waiting_count(),speed=e.phase=="download" and type(e.speed)=="number" and e.speed>=0 and e.speed or nil}
  end)
 elseif id=="battery" then sample(id,5,now,function()return require("core.battery").get()end)
 end
 return M.values[id]
end
return M
