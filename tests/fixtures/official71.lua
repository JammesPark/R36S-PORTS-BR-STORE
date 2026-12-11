-- Drive the real installer and removal workers with local filesystem channels.
package.path="src/?.lua;"..package.path
local ffi=require("ffi")
ffi.cdef[[struct r36stime {long sec; long nsec;}; int clock_gettime(int,struct r36stime*); int usleep(unsigned int);]]
local function now()
  local t=ffi.new("struct r36stime[1]");assert(ffi.C.clock_gettime(1,t)==0)
  return tonumber(t[0].sec)+tonumber(t[0].nsec)*1e-9
end
local function sleep(n) ffi.C.usleep(math.floor(n*1000000/8)) end
local root,games,scripts,action,url,fetch,sha,len,peer=unpack(arg)
local function read(p)
  local f=io.open(p,"rb");if not f then return end
  local value=f:read("*a");f:close();return value
end
local function write(p,s)
  local f=assert(io.open(p,"wb"));assert(f:write(s));return f:close()
end
package.loaded["utf8"]={char=function(cp)
  if cp<128 then return string.char(cp) end
  return string.char(192+math.floor(cp/64),128+cp%64)
end}
package.loaded["lib.i18n"]={L=function(s)return s end,tr=function(s)return s end,set=function()end}
local C={PORTS_DIR=games,TMP_DIR=root.."/tmp",PROTECTED_NAMES={portmaster=true},APP_DIR=root}
package.loaded.config=C
local latest,started,cancelled
local out={push=function(_,m) latest=m;if m.phase=="download" then started=started or now() end end}
local input={demand=function()return {t="answer",yes=true} end,pop=function()
  if action:match("^cancel") and started and now()-started>.18 and not cancelled then cancelled=true;return {t="cancel"} end
end}
love={thread={getChannel=function(n)return n=="out" and out or input end},
  filesystem={read=function(n)return read(root.."/"..n) end,write=function(n,s)return write(root.."/"..n,s) end,getSaveDirectory=function()return root end},
  timer={sleep=sleep,getTime=function()return now()*8 end}}
package.loaded["love.timer"]=love.timer
package.loaded["love.filesystem"]=love.filesystem
local Storage=require("core.portstorage")
local Layout=require("core.storage_layout")
local U=require("lib.util")
if action:match("^runtime") or action:match("^pm_") then
  local common={out_channel="out",in_channel="in",tmp_dir=root.."/downloads",fetch_sh=fetch,
    pm_dirs={root.."/runtime-fixture"},tools=root.."/tools",arch="aarch64",os_id="arkos",
    margin=0,app_dir=root,manifest_file=root.."/pm-manifest.json",ports_dir=games,op="install"}
  assert(U.exec_ok("mkdir -p "..U.shq(common.tmp_dir).." "..U.shq(common.tools)))
  if action:match("^runtime") then
    local pm=common.pm_dirs[1]
    assert(U.exec_ok("mkdir -p "..U.shq(pm.."/libs")))
    write(pm.."/control.txt","fixture")
    common.zip_name="runtimes.zip";common.zip_url=url.."/runtimes.zip";common.index_url=url.."/index.json"
    assert(loadfile("src/threads/runtimes_thread.lua"))(common)
    if action=="runtime_bad" then assert(latest.code=="checksum",tostring(latest.code))
    else assert(latest.t=="done" and read(pm.."/libs/fixture.squashfs")=="runtime bytes") end
  else
    common.pm_dirs={common.tools.."/PortMaster"}
    assert(loadfile("src/threads/pm_thread.lua"))(common)
    if action=="pm_bad" then assert(latest.code=="checksum",tostring(latest.code))
    else assert(latest.t=="done" and read(common.tools.."/PortMaster/version") and read(common.tools.."/PortMaster.sh"),
      tostring(latest.code).." "..tostring(latest.detail)) end
  end
  return
end
if action:match("^supervisor") then
  os.remove(root.."/package")
  local began=now()
  local result=require("core.pm_download_supervisor").run({now=function()
    local elapsed=now()-began
    return elapsed*8+(action=="supervisor_idle" and elapsed>.3 and 310 or 0)
  end,sleep=sleep,
    fetch=fetch,url=url,out=root.."/package",expected=tonumber(len),logfile=root.."/fetch.log",
    cancel=function()return action=="supervisor_cancel" and now()-began>.15 end,progress=function()end,log=print})
  if action=="supervisor_badrc" then assert(result==23,tostring(result));return end
  if action=="supervisor_idle" then assert(result~=0 and result~="active",tostring(result));return end
  if action=="supervisor_cancel" then assert(result=="cancel",tostring(result));return end
  assert(result==0 and read(root.."/package"),tostring(result))
  assert(U.exec_ok("unzip -tqq "..U.shq(root.."/package")))
  return
end
if action=="map" then
  -- Drive the existing controller folder picker with its real directory entries.
  package.loaded["ui.theme"]={};package.loaded["ui.gfx"]={}
  package.loaded["core.downloads"]={active=function()return false end,waiting_count=function()return 0 end}
  for _,name in ipairs({"installer","uninstall","update"}) do package.loaded["core."..name]={busy=function()return false end} end
  package.loaded["core.manifest"]={invalidate=function()end,rescan=function()end}
  local dialog,current
  App={show_dialog=function(d)dialog=d end,pop=function()current=nil end,
    toast=function(_,kind)assert(kind~="warn")end,on_catalog_changed=function()end,
    push=function(name,params)
      assert(name=="folderpick");current=require("ui.screens.folderpick");current:enter(params)
    end}
  require("ui.storage_settings").open({rebuild=function()end},"sd1")
  local mount=assert(Layout.inspect(games,scripts)).mount
  for _,button in ipairs(dialog.buttons) do if button.label==mount then button.fn();break end end
  local function select_path(target)
    while current do
      local next_path=target:match("^"..current.dir:gsub("(%W)","%%%1").."(/[^/]+)")
      assert(next_path,"folder outside browser root")
      local path=current.dir..next_path
      local index
      for i,it in ipairs(current.list) do if it.path==path then index=i end end
      assert(index,"folder not listed")
      while current.sel~=index do current:action("down") end
      if path==target then current:action("y");return end
      current:action("a")
    end
    error("folder picker closed")
  end
  select_path(games);select_path(scripts)
  assert(Storage.get("sd1").method=="manual")
  assert(not Storage.set_layout("sd1",games,root.."/alias"))
  assert(not Storage.set_layout("sd1",games,games.."/nested"))
  assert(not Storage.set_layout("sd1","/etc","/etc"))
  if peer then
    assert(Storage.set_layout("sd2",peer.."/ports",peer.."/ports_scripts"))
    assert(Storage.get("sd2").device~=Storage.get("sd1").device)
  end
  return
end
local sd=assert(Storage.get("sd1"))
if action=="launcher" then
  local helper="port/r36sportsbrstore/bin/launcher_root.sh"
  local req=table.concat({"mapped_sd1",sd.real,sd.scripts,sd.mount,sd.mount_id},"|")
  assert(U.trim(U.capture("sh "..U.shq(helper).." "..U.shq(req).." "..U.shq(root.."/settings.txt")))==scripts)
  assert(not U.exec_ok("sh "..U.shq(helper).." "..U.shq(req.."0").." "..U.shq(root.."/settings.txt").." >/dev/null"))
  return
end
if action=="restore" then
  assert(Storage.set_layout("sd1"))
  assert(Storage.get("sd1").scripts==(scripts:match("/ports_scripts$") and scripts or games))
  assert(Storage.get("sd1").method~="manual")
  return
end
assert(sd.readable and sd.method=="manual" and sd.path==games and sd.scripts==scripts)
if peer then
  local second=Storage.get("sd2")
  assert(second.readable and second.scripts==peer.."/ports_scripts" and second.method=="manual")
end
if action=="remove" or action=="guard" or action=="remove_external" then
  local Manifest=require("core.manifest");Manifest.load();Manifest.refresh_locations()
  local item={id="qa",slug="qa",name="QA",version="1"}
  if action=="remove_external" then
    assert(not Manifest.record_at("qa",games))
    item={id="local:QA.sh",is_local=true,name="QA external"}
    write(games.."/game/port.json",'{"name":"qa.zip","title":"QA","items":["QA.sh","game","images"]}')
  else
    assert(Manifest.on_card(item,games))
  end
  local X=require("core.uninstall")
  if action=="remove" then
    assert(U.exec_ok("mkdir -p "..U.shq(games.."/images")))
    local f=assert(io.open(games.."/images/other-port.png","wb"))
    assert(f:write("unrelated artwork"));assert(f:close())
    local rec=assert(Manifest.record_at("qa",games))
    local entries={}
    for _,n in ipairs(rec.entries) do entries[#entries+1]=n end
    entries[#entries+1]="images"
    Manifest.record(item,entries,games,rec.files,scripts)
    Manifest.record({id="other",name="Other"},{ "images" },games,{"images/other-port.png"},scripts)
  end
  local plan=assert(X.plan(item,games))
  assert(plan.set["QA.sh"] and plan.set["game"])
  if action=="remove" or action=="remove_external" then
    assert(not plan.set["images"] and #plan.preserved==1 and plan.preserved[1]=="images")
    assert(not X.check_folder(plan,games.."/images"),"manual shared folder deletion must remain blocked")
  end
  if action=="guard" then
    assert(os.rename(scripts,scripts..".saved"))
    assert(U.exec_ok("ln -s "..U.shq(root.."/outside").." "..U.shq(scripts)))
    assert(not X.start(plan))
  else
    love.thread.newThread=function(path)return {start=function(_,job)job.out_channel="out";assert(loadfile("src/"..path))(job) end} end
    love.thread.getChannel=function()return {clear=function()end,push=out.push} end
    assert(X.start(plan))
    assert(latest.t=="done" and #latest.failed==0)
    assert(read(games.."/images/other-port.png")=="unrelated artwork")
    assert(not read(scripts.."/QA.sh") and not read(games.."/game/data.txt"))
    if action=="remove" then assert(Manifest.remove_at("qa",games)) end
  end
  assert(read(root.."/outside/QA.sh")=="keep")
  return
end
local job={mode="port",lang="pt-BR",out_channel="out",in_channel="in",slug="qa",name="QA",
  url=url,fetch_sh=fetch,download_engine="normal",margin=0,protected=C.PROTECTED_NAMES,
  ports_dir=sd.path,scripts_dir=sd.scripts,ports_device=sd.device,ports_real=sd.real,
  ports_root_real=sd.root_real,storage_layout=Storage.layout(sd),tmp_dir=Storage.tmp_dir(sd.path,sd),
  expected_size=tonumber(len),sha256=sha~="-" and sha or nil,preapproved=true,passwords={}}
if action=="retry_install" then
  job.shared_roots={game=true}
  assert(loadfile("src/threads/install_thread.lua"))(job)
  assert(latest.t=="error" and latest.code=="install_failed",tostring(latest.code))
  local work=job.tmp_dir.."/job_qa"
  assert(read(work.."/download.zip") and read(work.."/retry.json"),"missing retry cache")
  job.shared_roots={}
  -- Make network access impossible: a real retry must read the validated archive.
  job.fetch_sh="/nonexistent-retry-fetch.sh"
  assert(loadfile("src/threads/install_thread.lua"))(job)
  assert(latest.t=="done",tostring(latest.code).." "..tostring(latest.detail))
  assert(read(games.."/game/data.txt")=="real file" and read(scripts.."/QA.sh"))
  assert(not read(work.."/download.zip") and not read(work.."/retry.json"))
  return
end
assert(loadfile("src/threads/install_thread.lua"))(job)
if action:match("^cancel") then
  assert(latest.t=="cancelled",latest.t)
  if action=="cancel_installed" then assert(read(games.."/game/data.txt")=="real file" and read(scripts.."/QA.sh")) end
elseif action=="bad" or action=="partial" or action=="wronghash" or action=="badrc" then
  assert(latest.t=="error",latest.t);assert(not read(scripts.."/QA.sh"))
else
  assert(latest.t=="done",tostring(latest.code).." "..tostring(latest.detail))
  assert(read(scripts.."/QA.sh") and read(games.."/game/data.txt")=="real file")
  assert(read(games.."/game/internal.sh"))
  if games~=scripts then assert(not read(games.."/QA.sh")) end
  local M=require("core.manifest")
  M.load();M.record({id="qa",name="QA",version="1"},latest.entries,games,latest.files,scripts)
end
