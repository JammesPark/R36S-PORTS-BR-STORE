dofile("tests/test_spanish_i18n.lua")
local I=require("lib.i18n")
package.loaded["config"]={}
package.loaded["lib.util"]={format_bytes=function(n)return tostring(n).." B" end,safe_utf8=function(s)return s end}
package.loaded["core.manifest"]={}
package.loaded["core.portstorage"]={}
I.set("pt-BR")
local Inst=require("core.installer")
local j={error_code="no_space",error_detail="1024|512"}
for _,lang in ipairs({"ru","es","en","pt-BR","ru"}) do
 I.set(lang)
 local msg=Inst.localized_error(j)
 assert(msg:find(I.L("Espaço insuficiente no cartão."),1,true))
 assert(msg:find("1024 B",1,true) and msg:find("512 B",1,true))
 assert(Inst.localized_error({error_code="encrypted",error_wrong_password=true})==I.L("Senha incorreta."))
 assert(Inst.localized_error({error_code="checksum"})==I.L("Arquivo corrompido: a verificação (checksum) falhou."))
end
print("PASS installer errors in current language")
