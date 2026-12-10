-- Retry only on a known connection, with a bounded budget per network session.
local R={}
local delays={20,60,120}
function R.new()return {online=nil,tries=0,elapsed=0,due=false}end
function R.network(r,online)
 if type(online)~="boolean" then return end
 if r.online==false and online then
  r.tries=0;r.elapsed=0;r.due=true;r.immediate=true
 end
 r.online=online
end
function R.failed(r)
 r.due=true
end
function R.success(r)
 r.due=false;r.immediate=false;r.tries=0;r.elapsed=0
end
function R.tick(r,dt,enabled,state)
 if not enabled then R.success(r);return false end
 if not r.online or state=="loading" or not r.due then return false end
 if state=="stale" and not r.immediate then R.success(r);return false end
 if r.immediate then r.immediate=false;r.due=false;r.elapsed=0;return true end
 if r.tries>=#delays then return false end
 r.elapsed=r.elapsed+dt
 if r.elapsed<delays[r.tries+1] then return false end
 r.tries=r.tries+1;r.elapsed=0;r.due=false
 return true
end
return R
