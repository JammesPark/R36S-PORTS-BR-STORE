package.path="src/?.lua;src/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end,lang="pt-BR"}
package.loaded["utf8"]={len=function(s)return #s end,char=function(cp)
 if cp<128 then return string.char(cp) end
 if cp<2048 then return string.char(192+math.floor(cp/64),128+cp%64) end
 return string.char(224+math.floor(cp/4096),128+math.floor(cp/64)%64,128+cp%64)
end}
package.loaded["config"]={CATALOG_URL="https://example.com/catalog.json"}
local Lang=require("core.port_language")
local C=require("core.catalog")
local json=require("lib.json")
local rows={
 {id="dub",name="Jogo Dublado",category="acao"},
 {id="sub",name="Jogo Legendado PT-BR",category="aventura"},
 {id="both",name="Jogo",category="acao",localization={pt_br={dubbed=true,subtitled=true}}},
 {id="unknown",name="Jogo PT_BR",category="rpg"},
 {id="english",name="Jogo Dublado Inglês",category="acao"},
 {id="negated",name="Jogo Não Dublado",category="acao"},
 {id="explicit",name="Jogo Dublado",category="acao",localization={pt_br={dubbed=false,subtitled=false}}},
 {id="description",name="Jogo",description="Descrição traduzida em português",category="acao"},
 {id="tool",name="Ferramenta Dublada",category="manutencao",section="tools"},
 {id="half-life-2-ep1-ep2-lost-portal",name="Half-Life 2",description="indica dublagem de HF2, EP1, Lost e Portal",category="tiro"}
}
local raw=json.encode({ports=rows,updated="2026-12-11"})
local parsed=assert(C.parse(raw))
assert(#parsed.ports==#rows)
local p=parsed.by_id
assert(Lang.label(p.dub)=="Dublado PT-BR")
assert(Lang.label(p.sub)=="Legendado PT-BR")
assert(Lang.label(p.both)=="Dublado e legendado PT-BR")
assert(Lang.label(p.unknown)=="Português BR (tipo não informado)")
assert(Lang.label(p["half-life-2-ep1-ep2-lost-portal"])=="Dublagem parcial PT-BR")
for _,id in ipairs({"english","negated","explicit","description","tool"}) do assert(not Lang.label(p[id]),id) end
assert(p.dub.category_id=="acao" and p.sub.category_id=="aventura")
assert(parsed.categories[1].id==Lang.ALL and parsed.categories[1].name=="PT-BR" and parsed.categories[1].count==5)
local tabs=Lang.filters();assert(#tabs==1 and tabs[1].id==Lang.ALL and tabs[1].name=="PT-BR")
C.ports=parsed.ports
assert(#C.filter("all",nil,"games")==9)
assert(#C.filter("cat:"..Lang.ALL,nil,"games")==5)
assert(#C.filter("cat:"..Lang.DUB,nil,"games")==3)
assert(#C.filter("cat:"..Lang.SUB,nil,"games")==2)
assert(#C.filter("cat:"..Lang.ALL,nil,"tools")==0)
assert(#C.filter("cat:acao",nil,"games")==6)
local ids={}
for _,item in ipairs(C.filter("cat:"..Lang.ALL,nil,"games")) do assert(not ids[item.id]);ids[item.id]=true end
print("PASS PT-BR virtual category, dubbing, subtitles, partial labels, explicit metadata, unknown type, genres and no duplicates")
