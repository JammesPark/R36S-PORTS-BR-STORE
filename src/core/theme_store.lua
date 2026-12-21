-- Port Store theme catalog. Only metadata ships with the app. The Experimental
-- host serves the exact data files listed here, never Lua or shell scripts.
local Themes=require("core.themes")
local T=require("ui.theme")
local U=require("lib.util")
local L=require("lib.i18n").L
local JSON=require("lib.json")
local M={items={},revision=0}
local allowed={["theme.json"]=true,["music/nav.ogg"]=true,["music/main.ogg"]=true,["music/download.ogg"]=true}
local builtin={rebel=true,voltage=true,forcejedi=true,forcesith=true}
local index=JSON.decode(assert(love.filesystem.read("catalog/store_themes.json")))
local lookup={}
for _,th in ipairs(index) do
  assert(th.id:match("^[a-z0-9]+$") and not builtin[th.id] and not lookup[th.id])
  local colors={}
  for i,k in ipairs({"bg0","bg1","accent","accent2"}) do colors[k]=assert(T.parse_hex(th.colors[i])) end
  th.colors,th.bytes=colors,0
  for _,f in ipairs(th.files) do
    assert(allowed[f.path] and f.size>0 and f.size<=1048576 and #f.sha256==64)
    th.bytes=th.bytes+f.size
  end
  lookup[th.id]=th
  M.items[#M.items+1]={theme=th}
end
local host=require("config").THEMES_CATALOG_URL
local function clean(job)
  for _,f in ipairs(job.th.files) do love.filesystem.remove(job.stage.."/"..f.path) end
  love.filesystem.remove(job.stage.."/music")
  love.filesystem.remove(job.stage)
end
local function publish(job)
  local fs=love.filesystem
  local dir=Themes.USER_DIR
  local dest=dir.."/"..job.th.id
  local root=fs.getSaveDirectory().."/"
  if not fs.createDirectory(dir) or fs.getInfo(dest) or Themes.by_id[job.th.id] then return false end
  if not U.exec_ok("test ! -L "..U.shq(root..dir).." && test ! -L "..U.shq(root..dest)) then return false end
  local parsed=Themes.read_staged(job.stage)
  if not parsed or parsed.id~=job.th.id or parsed.version~=job.th.version then return false end
  if not os.rename(root..job.stage,root..dest) then return false end
  Themes.scan()
  return Themes.by_id[job.th.id]~=nil
end
function M.start(th)
  if not host or M.job or lookup[th.id]~=th or Themes.by_id[th.id] then return false end
  local stage="theme-part-"..th.id.."-"..os.time().."-"..math.random(100000,999999)
  if love.filesystem.getInfo(stage) or not love.filesystem.createDirectory(stage) then return false end
  local job={stage=stage,th=th,done=0,channel=love.thread.newChannel()}
  job.thread=love.thread.newThread("threads/theme_store_thread.lua")
  job.thread:start(job.channel,host,th.id,stage)
  M.job=job
  return true
end
local function finish(job,ok,reason)
  M.job=nil
  if not ok then clean(job) end
  M.revision=M.revision+1
  M.last={id=job.th.id,ok=ok,msg=ok and L("Instalado. Pressione A para aplicar.") or
    (reason=="network" and L("Confira a conexão e tente novamente.") or
     reason=="integrity" and L("Falha de integridade.") or L("Não foi possível instalar o tema."))}
  App.toast(M.last.msg,ok and "ok" or "error")
end
function M.update()
  local j=M.job
  if not j then return end
  local event=j.channel:pop()
  if not event then
    if j.thread:getError() then finish(j,false,"network") end
    return
  end
  if event.error then finish(j,false,event.error);return end
  if event.done then
    local ok,installed=pcall(publish,j)
    finish(j,ok and installed)
    return
  end
  j.done=event.bytes
end
return M
