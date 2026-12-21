package.path="src/?.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end}
package.loaded["lib.util"]={clamp=function(n,a,b)return math.max(a,math.min(b,n))end,log=function()end}
package.loaded["core.catalog"]={catalog_source=function()return "r36sbr" end,by_id={}}
package.loaded["core.netlog"]={add=function()end}
local I={busy=function()return false end}
package.loaded["core.installer"]=I
local saved
local tm=1
love={filesystem={read=function()return saved end,write=function(_,v)saved=v;return true end},timer={getTime=function()return tm end}}
package.loaded.config={TMP_DIR=os.tmpname()}
package.loaded["core.partial"]={load=function()end,drop=function()return true end,prepare=function()return true end,check=function()return true end}
package.loaded["lib.log_privacy"]={scrub=function(s)return s end}
local D=require("core.downloads")
local started={}
local cancelled=0
local function add(pid)
  return D.enqueue_external({pid=pid,name=pid,section="store_themes",cancel=function()cancelled=cancelled+1 end,
    can_cancel=function()return true end},function(e) started[#started+1]=e.pid;return true end)
end
assert(add("theme:a"));assert(add("theme:b"));assert(not add("theme:a"))
assert(D.waiting_count()==2 and not D.pump(function()return false end))
local a=D.pump();assert(a.pid=="theme:a" and #started==1 and not D.pump())
D.ext_progress(a,"download",50,100,10,5);assert(D.percent(a)==50 and a.dl_total==100)
tm=2;D.ext_progress(a,"verify",0,nil);D.ext_progress(a,"extract",0,nil)
D.ext_progress(a,"install",1,2);assert(D.percent(a)==50)
D.ext_finish(a,"done");assert(a.state=="done" and a.stages.install.state=="ok")
local b=D.pump();assert(b.pid=="theme:b");D.cancel(b);assert(cancelled==1)
D.ext_finish(b,"cancelled");assert(b.state=="cancelled")
assert(add("theme:c"));local c=D.pending("theme:c");D.cancel(c);assert(c.state=="cancelled" and not D.pump())
assert(D.history_count()==3 and saved:find("theme:a",1,true))
D.clear_history();assert(D.history_count()==0)
print("Unified FIFO, cancellation, actual progress and history OK")

I.start=function()return false,"Erro interno." end
assert(D.enqueue({id="broken",name="Broken",section="games"}))
assert(add("theme:next"))
local failed=D.pump()
assert(failed.state=="error" and failed.error=="Erro interno.")
local next_job=D.pump()
assert(next_job.pid=="theme:next")
D.ext_finish(next_job,"done")
assert(not saved:find("private details",1,true))
print("PASS: failed installer startup does not block queue or persist exception details")
