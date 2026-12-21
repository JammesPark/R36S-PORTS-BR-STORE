package.path="src/?.lua;"..package.path
local dir=arg[1]
local id=function(x)return x end
package.loaded["lib.i18n"]={L=id,tr=id,set=id}
package.loaded["love.timer"]={}
package.loaded["lib.log_privacy"]={scrub=id,native_filter=function() return "cat" end}
local T=require("core.runtime_transfer")
local pm,signature
package.loaded["core.environment"]={pm_paths=function()return {pm} end,runtime_storage=function()return pm,signature end}
local latest,pause,confirm
local out={push=function(_,m)
 latest=m
 if m.t=="confirm" then confirm=confirm+1 end
 if m.t=="progress" and m.phase=="download" and m.done==10 and pause then pause="send" end
end}
local input={pop=function()
 if pause=="send" then pause=false;return {t="pause"} end
end,demand=function()return {t="answer",yes=true} end}
love={thread={getChannel=function(n) return n=="out" and out or input end},timer={sleep=function()os.execute("sleep .03") end,getTime=os.clock}}
for _,mode in ipairs({"all","popular","individual"}) do
 local individual=mode=="individual" and "demo.squashfs" or nil
 local file=individual or "test.zip"
 local key=individual or mode
 pm=dir.."/"..mode
 signature="original"
 os.execute("mkdir -p "..pm.."/libs")
 local job={tmp_dir=dir,pm_dirs={pm},out_channel="out",in_channel="in",mode=mode,individual=individual,
  zip_url="https://github.com/PortsMaster/PortMaster-New/releases/download/tag/"..file,zip_name=file,
  index_url="index",fetch_sh=dir.."/fetch",margin=0,arch="aarch64"}
 local function run(expected)
   confirm=0
   assert(loadfile("src/threads/runtimes_thread.lua"))(job)
   assert(latest.t==expected,tostring(latest.t).." "..tostring(latest.code).." "..tostring(latest.detail))
 end
 pause=true
 run("paused")
 local base=T.path(dir,key)
 assert(T.saved(base)==10)
 signature="other"
 run("paused")
 assert(confirm==0 and T.saved(base)==10)
 signature="original"
 run("done")
 assert(not T.saved(base) and confirm==(mode=="popular" and 2 or 1))
 assert(io.open(pm.."/libs/demo.squashfs","rb"):read("*a")=="hsqs"..string.rep("A",100))
end
print("PASS runtime workers")
package.loaded.config={TMP_DIR=dir,FETCH_SH=dir.."/fetch"}
package.loaded["core.installer"]={busy=function() return false end}
package.loaded["core.partial"]={load=id,check=function()return true end,drop=function()return true end}
package.loaded["lib.util"]={clamp=function(x,a,b)return math.max(a,math.min(x,b)) end}
package.loaded["ui.theme"]={c={}}
for _,k in ipairs({"ui.gfx","core.catalog","core.covers","ui.icons"}) do package.loaded[k]={} end
love.filesystem={read=function()end,write=id}
local D=require("core.downloads")
local R=require("core.runtimes")
local O=require("ui.overlay")
local S=require("ui.screens.downloads")
local msg,command
R.start=function()
 R.job={thread={getError=function()end},in_ch={push=function(_,m)command=m.t end},
 out_ch={pop=function() local m=msg;msg=nil;return m end}}
 return true
end
local base=T.path(dir,"popular")
os.execute("mkdir -p "..base.."; echo 100 > "..base.."/resume; printf 12345 > "..base.."/data")
D.load()
local e=assert(D.list[1])
assert(e.state=="paused" and e.done==5 and e.total==100)
S.sel,S.scroll=1,0
S:action("a")
assert(D.pump()==e)
msg={t="phase",phase="download",total=100}
R.update()
assert(R.modal())
O.runtimes_action({toast=id},"y")
assert(not R.modal())
S:action("a")
assert(R.modal())
O.runtimes_action({},"b")
assert(R.job.ask_cancel)
O.runtimes_action({},"b")
O.runtimes_action({toast=id},"y")
S:action("y")
assert(command=="pause")
msg={t="paused",done=20,total=100}
R.update()
assert(e.state=="paused" and e.done==20 and not D.active())
R.clear()
S:action("a")
assert(D.pump()==e)
msg={t="phase",phase="install",total=1}
R.update()
command=nil
S:action("y")
assert(not command)
msg={t="done"}
R.update()
assert(e.state=="done")
print("PASS restore and controls")
