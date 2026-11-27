-- Etapa 1: fila unica de ports e temas, progresso, cancelamento e historico.
package.path="game/?.lua;game/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s) return s end, tr=function(s) return s end}
package.loaded["lib.json"]={decode=function()return nil end, encode=function()return "{}" end}
package.loaded["lib.util"]={clamp=function(v,a,b)return math.max(a,math.min(b,v)) end,log=function()end}
local t=0
local writes=0
love={timer={getTime=function()t=t+1;return t end},filesystem={
  read=function()return nil end,write=function()writes=writes+1;return true end}}
local Installer={job=nil,starts=0}
function Installer.busy()return Installer.job~=nil and not Installer.job.finished end
function Installer.start(p,opts)
  Installer.starts=Installer.starts+1
  Installer.job={phase="download",done=0,total=100,speed=5,eta=20,finished=false}
  return true
end
function Installer.cancel() if Installer.job then Installer.job.finished=true end end
package.loaded["core.installer"]=Installer
package.loaded["core.catalog"]={catalog_source=function()return "r36sbr" end,by_id={}}
local ES={job=nil,install_revision=0,starts=0,cancels=0}
function ES.start_install(th,dir,osid,folder)
  ES.starts=ES.starts+1
  ES.job={theme=th,dir=dir,folder=folder,phase="download",done=10,total=100,speed=20,
    finished=false,thread={isRunning=function()return false end}}
  return true
end
function ES.update()end
function ES.cancel()ES.cancels=ES.cancels+1 end
package.loaded["core.esthemes"]=ES
local D=require("core.downloads")
local theme={id="test-theme",name="Tema teste",folder="es-theme-test",download_url="https://example.org/theme.zip",compat={arkos="compativel"}}
local ok,msg=D.enqueue_theme(theme,"/roms/themes","arkos","es-theme-test")
assert(ok and #D.list==1 and D.list[1].section=="themes")
assert(not D.enqueue_theme(theme,"/roms/themes","arkos","es-theme-test"))
assert(not D.enqueue_theme(theme,"/roms/themes","arkos","../escape"))
local game={id="port-x",name="Port X",section="games",size=100}
assert(D.enqueue(game,{dest_dir="/roms/ports"}))
assert(#D.list==2)
-- O tema inicia primeiro; port nao pode iniciar em paralelo.
assert(D.pump() and ES.starts==1 and Installer.starts==0)
local active=D.active()
assert(active and active.pid=="estheme:test-theme" and active.ext)
D.update_theme()
assert(active.phase=="download" and active.done==10 and active.total==100 and active.speed==20)
assert(active.eta==4.5 and D.percent(active)==10)
assert(D.target(active,{by_id={}})=="esthemes")
-- Cancelar chama o instalador de temas, nao o instalador de ports.
D.cancel(active)
assert(ES.cancels==1 and Installer.starts==0)
ES.job.finished=true
ES.job.ok=false
ES.job.cancelled=true
D.update_theme()
assert(active.state=="cancelled" and active.job==nil and ES.job==nil)
assert(ES.install_revision==1 and writes>0)
-- Depois de concluir o tema, o port da mesma fila pode iniciar.
local entry=D.pump()
assert(entry and entry.pid=="port-x" and Installer.starts==1)
assert(D.target(entry,{by_id={["port-x"]=game}})=="details")
-- Nao chamar ES nem alterar a contagem de ports por operacoes de tema.
assert(ES.starts==1 and #D.list==2)
-- Uma instalacao de tema concluida tambem entra no historico.
local second={id="test-theme-2",name="Tema 2",folder="es-theme-second",
  download_url="https://example.org/second.zip",compat={arkos="testado"}}
assert(D.enqueue_theme(second,"/roms/themes","arkos","es-theme-second"))
Installer.job.finished=true
Installer.job.result="done"
D.on_finished(Installer.job)
assert(D.pump() and ES.starts==2)
local good=D.active()
ES.job.phase="install"
ES.job.done=0
ES.job.total=nil
ES.job.finished=true
ES.job.ok=true
D.update_theme()
assert(good.state=="done" and not good.job)
assert(ES.install_revision==2 and D.history_count()==3)
print("CENTRAL UNIFICADA: OK - temas e ports na mesma fila, sem concorrencia, com progresso, cancelamento e historico")
