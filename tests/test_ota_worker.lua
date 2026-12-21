-- Actual updater worker, OS archive and filesystem operations; LOVE channels/hash adapter.
local dir,root,archive,sha=arg[1],arg[2],arg[3],arg[4]
package.path=dir.."/?.lua;"..package.path
local app=root.."/ports/r36sportsbrstore"
package.loaded["config"]={APP_UPDATES_ENABLED=true}
package.loaded["love.timer"]=true;package.loaded["love.data"]=true;package.loaded["love.filesystem"]=true
local out={};local input={pop=function()return nil end}
love={timer={sleep=function()end},filesystem={},thread={getChannel=function(n)
 if n=="in" then return input end
 return {push=function(_,x)out[#out+1]=x;if x.t=="error" then print("worker error:",x.code,x.detail, x.report and require("lib.json").encode(x.report.problems)) end end}
 end},data={hash=function(_,b)
 local p=os.tmpname();local f=assert(io.open(p,"wb"));f:write(b);f:close()
 local h=assert(io.popen("sha256sum "..p));local s=h:read("*l"):match("^%x+");h:close();os.remove(p);return s
 end,encode=function(_,_,s)return s end}}
local base={op="install",out_channel="out",in_channel="in",app_dir=app,ports_dir=root.."/ports",tmp_dir=app.."/tmp",current_version="0.7.2",current_label="0.7.2",
 tools={zip={kind="unzip",bin="/usr/bin/unzip",name="unzip"}},origin="rede",expected="0.7.3",sha256=sha,archive=archive,package="full.zip"}
local worker=assert(loadfile(dir.."/threads/updater_thread.lua"))
worker(base)
local r=out[#out];assert(r.t=="done",r.code)
print("worker install complete",r.backup)
base.op="restore";base.backup=r.backup;out={};worker(base)
assert(out[#out].t=="done",out[#out].code)
print("worker backup restored")
