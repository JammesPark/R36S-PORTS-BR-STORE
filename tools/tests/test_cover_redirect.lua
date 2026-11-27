package.path="./game/?.lua;./game/?/init.lua;"..package.path
local C=require("core.cover_urls")
assert(C.count==134, "quantidade de capas R2 verificadas nao bate")
local action="https://archive.org/download/action-squad-1795482224/Action%20Squad.png"
local mapped=C.rewrite(action,"r36sbr")
assert(mapped:match("^https://r36s%-ports%-br%-covers%.james%-spanico%.workers%.dev/covers/action%-squad_"))
assert(C.rewrite(action,"lira")==action, "nunca redirecionar catalogo Lira")
assert(C.rewrite(action,"outro")==action)
assert(C.rewrite("https://archive.org/download/novo-jogo/capa.png","r36sbr")
  =="https://archive.org/download/novo-jogo/capa.png", "nao alterar novas URLs")
local webp="https://archive.org/download/farming-simulator-14/Farming%20Simulator%2014.webp"
assert(C.rewrite(webp,"r36sbr")==webp, "WebP deve aguardar conversao para PNG/JPEG")
assert(C.rewrite(nil,"r36sbr")==nil)
local aestheta="https://archive.org/download/aestheta/Aestheta.png"
assert(C.rewrite(aestheta,"r36sbr")==aestheta,"origem pendente deve ficar no Archive")
local limbo="https://archive.org/download/limbo-1795778669/Limbo.png"
local r2_limbo=C.rewrite(limbo,"r36sbr")
assert(r2_limbo:find("r36s-ports-br-covers.james-spanico.workers.dev/covers/limbo_",1,true), "Limbo nao usa R2")
assert(C.rewrite(limbo,"lira")==limbo, "Lira nao deve ser redirecionado")
local am2r="https://archive.org/download/am2r-1795485521/AM2R.png"
assert(C.rewrite(am2r,"r36sbr"):find("r36s-ports-br-covers.james-spanico.workers.dev/covers/am2r_",1,true))
print("COVER R2 REDIRECT: OK - 134 imagens, 4 origens pendentes, Lira preservado")
