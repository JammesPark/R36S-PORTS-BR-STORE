package.path="src/?.lua;src/?/init.lua;"..package.path
local CT=require("core.catalog_text")
assert(CT.hide_source("Metadados extraídos do Internet Archive; compatibilidade não testada.")=="Metadados extraídos; compatibilidade não testada.")
assert(CT.hide_source("Jogo do acervo R36SPORTSBR.")=="Jogo do acervo.")
assert(CT.hide_source("Autor: Example; GPL-3.0")=="Autor: Example; GPL-3.0")
local function read(p)local f=assert(io.open(p));local s=f:read("*a");f:close();return s end
for _,path in ipairs({"settings_extra","screens/about","screens/details","screens/ranking","frame_pages","rebel_pages","force_ranking","square_context","screens/categories","screens/sections","screens/store"}) do
 local s=read("src/ui/"..path..".lua")
 assert(not s:find("Catalog.source_label()",1,true) and not s:find("Catalog.catalog_source_label()",1,true) and not s:find("Catalog.remote_url",1,true),path)
end
local settings=read("src/ui/settings_extra.lua")
assert(not settings:find("detail = t.url",1,true) and not settings:find(".. e.host",1,true))
local main=read("src/main.lua")
assert(not main:find('on_done(false, err ..',1,true))
assert(main:find('Fetcher.get("catalog", url',1,true))
print("PASS hidden source labels and URLs, preserved author credit and network path")
