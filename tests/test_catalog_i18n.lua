package.path="src/?.lua;src/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end,lang="pt-BR"}
package.loaded["utf8"]={len=function(s)return #s end,char=function(cp)
 if cp<128 then return string.char(cp) end
 if cp<2048 then return string.char(192+math.floor(cp/64),128+cp%64) end
 return string.char(224+math.floor(cp/4096),128+math.floor(cp/64)%64,128+cp%64)
end}
package.loaded["config"]={CATALOG_URL="https://example.com/catalog.json"}
local f=assert(io.open("src/catalog/catalog.json","rb"));local raw=f:read("*a");f:close()
love={filesystem={getSaveDirectory=function()return "/tmp" end,read=function(path)if path=="catalog/catalog.json" then return raw end end}}
local I=require("lib.i18n")
local C=require("core.catalog")
local CT=require("core.catalog_text")
local source=require("lib.json").decode(raw)
assert(C.load_local() and #C.ports==#source.ports and #C.ports==249)
assert(not C.by_id["the-escapists"],"withdrawn port must stay absent")
local n=0
for _,p in ipairs(C.ports) do
 for _,field in ipairs({"short","description","notes"}) do
  I.lang="pt-BR";local source=C.text(p,field);assert(source==CT.hide_source(p[field]))
  for _,lang in ipairs({"en","es","ru"}) do
   I.lang=lang
   local val=C.text(p,field)
   assert(type(val)=="string" and val~="" and val~=source,p.id.." "..field.." "..lang.." untranslated")
   assert(not val:find("Internet Archive",1,true) and not val:find("archive.org/",1,true))
   assert(not val:find("{NAME}",1,true) and not val:find("{SHORT}",1,true))
   if lang=="ru" then assert(val:find("[\208\209]"),"no Cyrillic "..p.id.." "..field) end
   n=n+1
  end
 end
end
local unknown={name="New game",short="Novo texto ainda sem tradução.",description="Descrição nova."}
assert(C.text(unknown,"short")==unknown.short)
unknown.i18n={ru={short="Новый текст."}}
assert(C.text(unknown,"short")=="Новый текст.")
assert(n==#C.ports*3*3,"all three translated fields in all three target languages must be tested")
print("PASS "..n.." translated catalog fields, Portuguese source, new text fallback and remote priority")
