package.path="src/?.lua;"..package.path
local Z=require("core.runtime_zip")
local dir=assert(arg[1])
local path=dir.."/test.zip"
local names,py=Z.list(path,dir,print)
assert(names:find("libs/demo.squashfs",1,true))
assert(Z.extract(path,"libs/demo.squashfs",dir.."/result",4,py))
local h=assert(io.open(dir.."/result","rb"))
assert(h:read("*a")=="hsqs")
h:close()
assert(Z.list(dir.."/broken.zip",dir,print)=="")
local id=function(x) return x end
package.loaded["lib.i18n"]={L=id,tr=id}
package.loaded.config={}
package.loaded["lib.util"]={clamp=function(x,a,b)return math.max(a,math.min(x,b)) end}
package.loaded["lib.json"]={encode=id}
package.loaded["core.installer"]={busy=function()return false end}
package.loaded["core.partial"]={drop=function()return true end}
package.loaded["lib.log_privacy"]={scrub=id}
love={timer={getTime=os.clock},filesystem={write=id}}
local D=require("core.downloads")
local R=require("core.runtimes")
D.loaded=true
for _,mode in ipairs({"popular","all","individual"}) do
 local info={pid=mode,name=mode}
 assert(D.enqueue_external(info,function(e)
   R.job={dl=e,thread={getError=function()end},out_ch={pop=function()end}}
   return true
 end))
 assert(not D.enqueue_external(info,id))
end
for _,mode in ipairs({"popular","all","individual"}) do
 local e=assert(D.pump())
 assert(e.pid==mode and not D.pump())
 local j=R.job
 local function send(m)
   j.out_ch.pop=function()local out=m;m=nil;return out end
   R.update()
 end
 send({t="confirm"})
 assert(R.modal())
 j.confirm=nil
 assert(not R.modal())
 for _,phase in ipairs({"download","validate","extract","install"}) do
   send({t="phase",phase=phase,total=2})
   send({t="progress",phase=phase,done=1,total=2})
   if phase~="validate" then assert(e.stages[phase].pct==50) end
 end
 local result=mode=="popular" and "done" or mode=="all" and "cancelled" or "error"
 send({t=result,code="bad_zip"})
 assert(e.state==result and not D.active())
 R.clear()
end
print("PASS exp114")
