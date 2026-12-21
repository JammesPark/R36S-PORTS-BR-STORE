-- Deliberately narrow scope: abandoned installer scratch only. Never transfers,
-- recovery journals, PM/runtimes staging, saves, unknown files or mounted trees.
local U=require("lib.util")
local C=require("config")
local M={}
local function q(s)return U.shq(s) end
local function capture_ok(cmd)
 local h=io.popen(cmd.." 2>/dev/null")
 if not h then return nil end
 local out=h:read("*a")
 local ok=h:close()
 return (ok==true or ok==0) and out or nil
end
local function root()
 local expected=C.APP_DIR.."/tmp"
 if C.TMP_DIR~=expected or C.APP_DIR:sub(1,1)~="/" or not C.APP_DIR:match("/r36sportsbrstore$") then return nil end
 if not U.exec_ok("test -d "..q(expected).." && test ! -L "..q(expected).." && test ! -L "..q(C.APP_DIR)) then return nil end
 local real=U.trim(capture_ok("readlink -f -- "..q(expected)) or "")
 return real==expected and real or nil
end
local function mounted_under(path)
 local f=io.open("/proc/self/mountinfo","rb")
 if not f then return true end
 local seen=false
 for l in f:lines() do
  local mp=l:match("^%S+ %S+ %S+ %S+ (%S+)")
  if mp then
   seen=true
   mp=mp:gsub("\\(%d%d%d)",function(o)return string.char(tonumber(o,8))end)
   if mp==path or mp:sub(1,#path+1)==path.."/" then f:close();return true end
  end
 end
 f:close();return not seen
end
-- Called on the UI thread both before preview and immediately before deletion.
function M.blocked()
 for _,name in ipairs({"core.installer","core.runtimes","core.pmmanager"}) do
  local ok,mod=pcall(require,name)
  if not ok or type(mod.busy)~="function" or mod.busy() then return true end
 end
 local ok,d=pcall(require,"core.downloads")
 if not ok or not pcall(d.load) then return true end
 for _,e in ipairs(d.list or {}) do
  if e.job or e.state=="waiting" or e.state=="paused" or e.state=="downloading" or e.state=="extracting" or e.state=="installing" then return true end
 end
 local ftp=package.loaded["core.ftp"]
 if ftp and ftp.running and ftp.running() then return true end
 -- Unloaded/corrupt partial metadata must not permit cleanup.
 local save=love.filesystem.getSaveDirectory()
 local transfer=save.."/transfers"
 if U.exec_ok("test -L "..q(transfer)) then return true end
 if U.exec_ok("test -e "..q(transfer)) then
  local listing=capture_ok("find "..q(transfer).." -mindepth 1 -maxdepth 1 -print")
  if listing==nil or listing~="" then return true end
 end
 return false
end
local function fingerprint(path)
 local s=capture_ok("stat -c '%d:%i:%Y:%s' -- "..q(path))
 return s and s:match("^(%d+:%d+:%-?%d+:%d+)%s*$")
end
local function candidate(base,name)
 if not name:match("^job_[%w_%-%.]+$") or #name>180 or name:find("..",1,true) then return nil end
 local p=base.."/"..name
 if not U.exec_ok("test -d "..q(p).." && test ! -L "..q(p).." && test -d "..q(p.."/stage").." && test ! -L "..q(p.."/stage")) then return nil end
 -- Only actual installer scratch with evidence of a previous download.
 if not U.exec_ok("test -f "..q(p.."/dl.rc").." && test ! -L "..q(p.."/dl.rc")) then return nil end
 if mounted_under(p) then return nil end
 -- Refuse writers (including recycled PIDs, ambiguous status, and native Aria2 sidecars).
 if not U.exec_ok("sh "..q(C.FETCH_SH).." idle "..q(p.."/download.zip.part").." >/dev/null 2>&1") then return nil end
 local pidfile=p.."/dl.pid"
 if U.exec_ok("test -e "..q(pidfile).." || test -L "..q(pidfile)) then
  if not U.exec_ok("test -f "..q(pidfile).." && test ! -L "..q(pidfile)) then return nil end
  local pid=U.trim(U.read_file(pidfile) or "")
  if not pid:match("^%d+$") or U.exec_ok("test -d /proc/"..pid) then return nil end
 end
 -- Every descendant must be at least 48 h old, ordinary, and on this filesystem.
 local unsafe=capture_ok("find "..q(p).." -xdev \\( ! -type d ! -type f -o -type f -links +1 -o -mtime -2 -o -name '*.busy' -o -name '*.aria2*' -o -name '*.multi*' -o -name '*recovery*' -o -name '*backup*' \\) -print")
 if unsafe==nil or unsafe~="" then return nil end
 -- Names at the top level are known installer artifacts; unknown files are preserved.
 local top=capture_ok("find "..q(p).." -mindepth 1 -maxdepth 1 -print")
 if not top then return nil end
 local allowed={stage=true,["download.zip"]=true,["download.zip.part"]=true,["dl.pid"]=true,["dl.rc"]=true,["fetch.log"]=true,["dl.pid.stop"]=true,["dl.pid.go"]=true}
 for l in top:gmatch("[^\n]+") do
  local n=l:sub(#p+2)
  if not allowed[n] then return nil end
 end
 local id=fingerprint(p)
 local kb=tonumber((capture_ok("du -sk "..q(p)) or ""):match("^(%d+)"))
 if not id or not kb then return nil end
 return {name=name,id=id,bytes=kb*1024}
end
function M.scan()
 if M.blocked() then return nil,"busy" end
 local base=root()
 if not base then return nil,"unsafe" end
 local names=capture_ok("find "..q(base).." -mindepth 1 -maxdepth 1 -type d -print")
 if not names then return nil,"unsafe" end
 local plan={items={},bytes=0,base=base}
 for path in names:gmatch("[^\n]+") do
  local item=candidate(base,path:sub(#base+2))
  if item then plan.items[#plan.items+1]=item;plan.bytes=plan.bytes+item.bytes end
 end
 return plan
end
function M.clean(plan)
 if M.blocked() then return nil,"busy" end
 local base=root()
 if type(plan)~="table" or type(plan.items)~="table" or not base or base~=plan.base then return nil,"unsafe" end
 local n,bytes,skipped=0,0,0
 for _,old in ipairs(plan.items) do
  local fresh=type(old.name)=="string" and candidate(base,old.name)
  if fresh and fresh.id==old.id and fresh.bytes==old.bytes and root()==base then
   local path=base.."/"..fresh.name
   -- No recursive rm: unlink only regular files; rmdir only empty directories.
   local ok=U.exec_ok("find "..q(path).." -xdev -type f -links 1 -exec rm -f -- {} + && find "..q(path).." -xdev -depth -type d -exec rmdir -- {} \\; 2>/dev/null")
   if ok and not U.exec_ok("test -e "..q(path).." || test -L "..q(path)) then n=n+1;bytes=bytes+fresh.bytes else skipped=skipped+1 end
  else skipped=skipped+1 end
 end
 return {removed=n,bytes=bytes,skipped=skipped}
end
function M.open()
 local L=require("lib.i18n").L
 local plan,why=M.scan()
 if not plan then App.toast(L(why=="busy" and "Limpeza indisponível enquanto houver transferências ou manutenção pendentes." or "Diretório temporário não confirmado."),"warn");return end
 if #plan.items==0 then App.toast(L("Nenhum temporário abandonado seguro para limpar."),"info");return end
 local items={}
 for _,i in ipairs(plan.items) do items[#items+1]={text=i.name,sub=U.format_bytes(i.bytes)} end
 App.push("infolist",{title=L("Limpeza segura de temporários"),sub=U.format_bytes(plan.bytes),items=items,
  keys={{key="x",label=L("Limpar"),fn=function()
   App.show_dialog({title=L("Limpar temporários?"),kind="warn",body=string.format(L("%d pasta(s) confirmada(s) • %s estimados. Downloads, jogos e saves serão preservados."),#plan.items,U.format_bytes(plan.bytes)),sel=2,
    buttons={{label=L("EXECUTAR"),fn=function()
     local r=M.clean(plan)
     if not r then App.toast(L("Limpeza bloqueada por segurança."),"warn");return end
     App.update_free_space()
     App.pop()
     App.show_dialog({title=L("Limpeza segura de temporários"),kind="info",body=string.format(L("%d pasta(s) removida(s) • %s estimados • %d preservada(s)."),r.removed,U.format_bytes(r.bytes),r.skipped)})
    end},{label=L("CANCELAR")}}})
  end}}})
end
return M
