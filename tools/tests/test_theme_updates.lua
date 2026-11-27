-- Testes da Etapa 2: verificacao real de revisoes e fila de atualizacoes.
package.path="game/?.lua;game/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end}
package.loaded["config"]={APP_DIR="/tmp"}
package.loaded["core.osdetect"]={}
package.loaded["core.esthemes_scan"]={}
package.loaded["core.esgallery"]={}
local body,gets,last_url="valid",0,nil
local old_sha=string.rep("a",40)
local new_sha=string.rep("b",40)
package.loaded["lib.json"]={
  decode=function(raw)
    if raw=="valid" then return {{sha=new_sha,commit={committer={date="2026-11-27T12:00:00Z"}}}} end
    if raw=="invalid-sha" then return {{sha="evil",commit={committer={date="2026-11-27T12:00:00Z"}}}} end
  end,
  encode=function(_)return "{}" end
}
package.loaded["lib.util"]={
  read_file=function(_)return body end,
  trim=function(s)return s end,
}
package.loaded["core.fetcher"]={
  get=function(kind,url,out,cb,priority)
    assert(kind=="theme_revision" and priority==true)
    assert(url:find("https://api.github.com/repos/owner/test-theme/commits?",1,true))
    gets=gets+1;last_url=url
    cb(true,out)
  end
}
love={filesystem={getSaveDirectory=function()return "/tmp" end}}
local M=require("core.esthemes")
local th={id="theme-1",name="Tema",project_url="https://github.com/owner/test-theme",
 download_url="https://github.com/owner/test-theme/archive/refs/heads/main.zip",
 compat={arkos="compativel"},size=2024,sha256=string.rep("a",64)}
local url,base=M.revision_request(th)
assert(url:find("sha=main%%",1,true)==nil)
assert(url:find("sha=main&per_page=1",1,true))
assert(base=="https://github.com/owner/test-theme/archive/")
local rejected={project_url="https://github.com/owner/test-theme",download_url="https://bad.example.org/main.zip"}
assert(M.revision_request(rejected)==nil)
assert(M.decode_revision("invalid-sha",base)==nil)
assert(M.decode_revision("valid",base).url==base..new_sha..".zip")
M.themes={th}
M.installed[th.id]={commit=old_sha,version="2026-11-20T11:00:00Z"}
M.local_for=function(p)
 return p==th and {readable=true,incomplete=false,origin="hub",hub_id=p.id,root="/roms/themes",folder="test-theme"} or nil
end
local count
assert(M.check_updates(false,function(n,failed,total)
 count=n;assert(failed==0 and total==1)
end))
assert(count==1 and gets==1)
local list=M.update_list()
assert(#list==1 and list[1]==th and M.notice_count==1)
assert(M.update_available(th))
local _,_,rev=M.update_available(th)
assert(rev.sha==new_sha)
local snap=M.download_snapshot(th,rev)
assert(snap.id==th.id and snap.installed_commit==new_sha)
assert(snap.download_url==base..new_sha..".zip")
assert(snap.sha256==nil and snap.size==nil)
assert(th.download_url:find("refs/heads/main.zip",1,true))
local passed
package.loaded["core.downloads"]={
 pending=function(_)return false end,
 enqueue_theme=function(p,dir,os,folder)
   assert(p.download_url==snap.download_url and p.installed_commit==new_sha)
   assert(dir=="/roms/themes" and os=="arkos" and folder=="test-theme")
   return true
 end
}
M.queue_install(th,"/roms/themes","arkos","test-theme",function(ok)passed=ok end)
assert(passed==true and gets==1)
-- Nem chamadas diretas do nucleo podem instalar tema em SO nao declarado.
passed=nil
M.queue_install(th,"/roms/themes","darkos","test-theme",function(ok,msg)
  passed=ok;assert(type(msg)=="string" and #msg>0)
end)
assert(passed==false and gets==1)
-- Um tema ja na ultima revisao nao deve disparar aviso falso.
M.installed[th.id].commit=new_sha
assert(not M.update_available(th))
assert(#M.update_list()==0)
-- Se API falhar, nao inventar revisao nem oferecer atualizacao.
body="invalid-sha"
assert(M.check_updates(true,function(n,failed,total)
 assert(n==0 and failed==1 and total==1)
end))
assert(M.notice_count==nil)
assert(M.update_available(th)==false)
-- Temas sem origem GitHub verificavel nao entram na consulta.
local no_remote={id="other",name="Outro",project_url="https://example.com",download_url="https://example.com/t.zip"}
assert(M.revision_request(no_remote)==nil)
print("THEME UPDATES: OK - URL fixada por SHA, revisoes, notificacoes e falha segura")
