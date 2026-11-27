-- Testes isolados de capas: sem internet, Love2D ou arquivos reais.
-- Executar: luajit tools/tests/test_covers_experimental.lua
package.path = "./game/?.lua;./game/?/init.lua;" .. package.path

local now, files, queue, active = 0, {}, {}, {}
local made, dropped = 0, 0
love = {
  timer = {getTime = function() return now end},
  filesystem = {
    createDirectory = function() return true end,
    getSaveDirectory = function() return "/save" end,
    getInfo = function(p) return files[p] and {type="file"} or nil end,
    remove = function(p) files[p] = nil; return true end,
    getDirectoryItems = function() return {} end,
  },
  graphics = {
    newImage = function(p)
      assert(files[p] == "valid", "arquivo invalido")
      return {setFilter=function() end, release=function() end}
    end,
  },
}
package.loaded["config"]={APP_DIR="/app",COVER_CACHE_MAX=14}
package.loaded["lib.util"]={log=function() end}
package.loaded["core.fetcher"]={
  get=function(kind,url,out,cb,priority)
    made=made+1
    local req={kind=kind,url=url,out=out,cb=cb,priority=priority}
    queue[#queue+1]=req
    return "mock:"..made
  end,
  drop_covers=function()
    local retained={}
    for _,req in ipairs(queue) do
      if req.kind=="cover" then
        dropped=dropped+1
        req.cb(false,nil,"cancelado")
      else retained[#retained+1]=req end
    end
    queue=retained
  end,
}
local Covers=require("core.covers")
Covers.init()
local function p(slug,url) return {slug=slug,cover=url or ("https://example.org/"..slug..".png")} end
local function complete(req,valid)
  local rel=req.out:gsub("^/save/","")
  files[rel]=valid and "valid" or "bad"
  req.cb(true,req.out)
  return rel
end

-- Falhas de rede nao causam um download a cada quadro.
local a=p("a")
assert(Covers.get(a)==nil and #queue==1)
active=table.remove(queue,1)
Covers.reset_pending()
assert(Covers.get(a)==nil and #queue==0,"download ativo duplicado")
active.cb(false,nil,"rc=28")
assert(Covers.get(a)==nil and #queue==0,"retry prematuro")
now=11
assert(Covers.get(a)==nil and #queue==1,"retry automatico em 10s")
active=table.remove(queue,1)
local file_a=complete(active,false)
assert(Covers.get(a)==nil and files[file_a]==nil,"nao apagou capa corrompida")
now=22
assert(Covers.get(a)==nil and #queue==1,"retry depois da imagem invalida")
active=table.remove(queue,1)
complete(active,true)
Covers.begin_frame()
assert(Covers.get(a)~=nil,"imagem correta nao carregou")
local b=p("a","https://example.org/a-capa-nova.png")
assert(Covers.get(b)==nil and #queue==1,"URL alterada reutilizou imagem antiga")
active=table.remove(queue,1)
complete(active,true)
Covers.begin_frame()
assert(Covers.get(b)~=nil,"imagem nova nao foi aceita")

-- Sem Wi-Fi nao inicia novo download; retorno online habilita retry.
Covers.set_online(false)
local off=p("offline")
Covers.get(off)
assert(#queue==0,"requisicao em estado offline")
Covers.set_online(true)
Covers.get(off)
assert(#queue==1,"sem tentativa apos reconectar")
active=table.remove(queue,1)
active.cb(false,nil,"rc=28")
Covers.set_online(false)
Covers.set_online(true)
Covers.get(off)
assert(#queue==1,"falha nao recuperou ao reconectar")
active=table.remove(queue,1)
complete(active,true)

-- Duas decodificacoes por frame: a terceira fica em disco ate o quadro seguinte.
local trio={}
for i=1,3 do
  trio[i]=p("trio"..i)
  Covers.get(trio[i])
  complete(table.remove(queue,1),true)
end
Covers.begin_frame()
assert(Covers.get(trio[1]) and Covers.get(trio[2]))
assert(Covers.get(trio[3])==nil,"terceira imagem decodificada no mesmo frame")
Covers.begin_frame()
assert(Covers.get(trio[3]),"imagem nao carregou no quadro seguinte")

-- Foco: descartam-se somente requisicoes visuais aguardando na fila.
local owner={}
local first=p("focus-first")
Covers.focus_view(owner,"pag1",first)
active=table.remove(queue,1)
Covers.get(p("focus-old1"))
Covers.get(p("focus-old2"))
assert(#queue==2)
Covers.focus_view(owner,"pag2",p("focus-new"))
assert(#queue==1 and dropped>=2 and queue[1].url:find("focus-new", 1, true),
       "nao priorizou a pagina atual")
assert(Covers.focus_view(owner,"pag2",p("focus-new"))==false,
       "mesma tela reorganizou a fila")
active.cb(false,nil,"cancelado")
active=table.remove(queue,1)
complete(active,true)

-- O lote utiliza tres workers de capa e nao interfere na fila de catalogo.
local bulk={}
for i=1,6 do bulk[i]=p("bulk"..i) end
local done,okjob=nil,nil
assert(Covers.bulk_start(bulk,function(j) done=true;okjob=j end))
assert(#queue==3,"lote nao iniciou tres downloads paralelos")
assert(Covers.bulk~=nil)
for i=1,6 do
  assert(queue[1] and queue[1].kind=="cover_all")
  complete(table.remove(queue,1),true)
end
assert(done and okjob.ok==6 and okjob.failed==0 and okjob.finished,
  "lote nao terminou corretamente")
assert(#queue==0 and Covers.bulk==nil)
-- Cancelamento respeita requisicoes ja iniciadas, sem enviar outras.
local cancel={}
for i=1,5 do cancel[i]=p("cancel"..i) end
local ended=nil
assert(Covers.bulk_start(cancel,function(j) ended=j end))
assert(#queue==3)
Covers.bulk_cancel()
for _=1,3 do complete(table.remove(queue,1),true) end
assert(ended and ended.finished and ended.cancel and ended.i==3,
  "cancelamento iniciou novos downloads")
assert(#queue==0)

-- Reiniciar o modulo deve usar o cache em disco sem novo download.
package.loaded["core.covers"]=nil
Covers=require("core.covers")
Covers.init()
Covers.begin_frame()
assert(Covers.get(a)~=nil and #queue==0,"cache nao persistiu entre sessoes")

-- Falha no Worker deve tentar Archive uma unica vez e manter cache.
local fallback=p("fallback-r2","https://r36s-ports-br-covers.james-spanico.workers.dev/covers/fallback.png")
fallback.cover_archive="https://archive.org/download/fallback/fallback.png"
Covers.get(fallback)
assert(#queue==1 and queue[1].url==fallback.cover)
local primary=table.remove(queue,1)
primary.cb(false,nil,"rc=22")
assert(#queue==1 and queue[1].url==fallback.cover_archive,"sem fallback original")
local backup=table.remove(queue,1)
complete(backup,true)
Covers.begin_frame()
assert(Covers.get(fallback)~=nil and #queue==0,"fallback nao armazenou no cache")

print("CAPAS EXPERIMENTAL: OK - retry, reconexao, cache, foco, decodificacao e 3 workers")
