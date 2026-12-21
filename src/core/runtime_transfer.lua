-- Only catalog-derived keys are accepted. Never load a path or URL from disk.
local M={}
local progress=require("core.aria_progress")
local function q(s) return "'"..s:gsub("'","'\\''").."'" end
local function sh(cmd)
  local ok=os.execute(cmd)
  return ok==0 or ok==true
end
function M.path(tmp,key)
  assert(key:match("^[%w_.%-]+$") and not key:find("..",1,true))
  return tmp.."/rt_resume_"..key
end
function M.idle(base,fetch)
  local cmd="test ! -L "..q(base)
  for _,p in ipairs({"resume","resume.new","dl.pid","dl.rc","dl.pid.stop","dl.pid.go","fetch.log"}) do
    cmd=cmd.." && test ! -L "..q(base.."/"..p)
  end
  for _,s in ipairs({"",".busy",".aria2",".multi",".multi.progress",".multi.progress.tmp",".multi.aria2",".multi.aria2__temp"}) do
    cmd=cmd.." && test ! -L "..q(base.."/data"..s)
  end
  return sh(cmd.." && sh "..q(fetch).." idle "..q(base.."/data").." >/dev/null 2>&1")
end
function M.drop(base,fetch)
  return M.idle(base,fetch) and sh("rm -rf "..q(base))
end
function M.saved(base)
  local h=io.open(base.."/resume","rb")
  if not h then return end
  local size=tonumber(h:read("*l"))
  h:close()
  if not size or size<=0 or size>1e12 then return end
  local part=base.."/data"
  h=io.open(part,"rb")
  local n=h and h:seek("end") or 0
  if h then h:close() end
  return progress.done(part,n),size
end
function M.digest(raw,url,size)
  local ok,doc=pcall(require("lib.json").decode,raw)
  if not ok or type(doc)~="table" then return end
  for _,release in ipairs(doc.assets and {doc} or doc) do
    if type(release)=="table" and type(release.assets)=="table" then
      for _,a in ipairs(release.assets) do
        if type(a)=="table" and a.browser_download_url==url and a.size==size then
          local hash=tostring(a.digest):match("^sha256:(%x+)$")
          if hash and #hash==64 then return hash:lower() end
        end
      end
    end
  end
end
function M.enqueue(D,mode,name,restore)
  local C=require("config")
  local L=require("lib.i18n").L
  local R=require("core.runtimes")
  local key=mode=="individual" and name or mode
  local base=M.path(C.TMP_DIR,key)
  local done,total=M.saved(base)
  if restore and not done then return end
  local label=mode=="popular" and L("Pacote popular") or mode=="all" and L("Pacote completo") or name
  local function start(e)
    if not M.idle(base,C.FETCH_SH) then
      D.on_finished({download_entry=e,result="paused",error=L("Aguarde a transferência encerrar"),done=e.done,total=e.total})
      return true
    end
    local started,err=R.start(mode,name)
    if started then
      local j=R.job
      j.dl,j.port,j.background=e,{name=e.name},false
      e.job=j
    end
    return started,err
  end
  local ok,msg,e=D.enqueue_external({
    pid="pm_runtime_"..key,name="PortMaster • "..label,op=L("Baixar runtimes"),
    cancel=R.cancel,can_cancel=function()
      local j=R.job
      return j and not j.finished and not j.cancelling and not j.pausing and j.phase~="install"
    end
  },start)
  if ok then
    e.runtime=base
    e.drop_runtime=function() return M.drop(base,C.FETCH_SH) end
    e.restart_runtime=start
    if done then
      e.done,e.total,e.offset,e.phase=done,total,done,"download"
      if restore then e.state="paused" end
    end
  end
  return ok,msg
end
function M.restore(D)
  for _,item in ipairs(require("core.runtime_catalog").items()) do
    M.enqueue(D,item.mode,item.name,true)
  end
end
return M
