package.path="src/?.lua;src/?/init.lua;"..package.path
package.loaded["lib.i18n"]={L=function(s)return s end,lang="pt-BR"}
package.loaded["utf8"]={len=function(s)return #s end,char=function(cp)
 if cp<128 then return string.char(cp) end
 if cp<2048 then return string.char(192+math.floor(cp/64),128+cp%64) end
 return string.char(224+math.floor(cp/4096),128+math.floor(cp/64)%64,128+cp%64)
end}
package.loaded["config"]={CATALOG_URL="https://example.com/catalog.json"}
local f=assert(io.open("src/catalog/catalog.json","rb"));local raw=f:read("*a");f:close()
local json=require("lib.json")
local data=json.decode(raw)
assert(#data.ports==249)
local ids,new,verified={},0,0
for _,p in ipairs(data.ports) do
 assert(not ids[p.id]);ids[p.id]=true
 if p.added=="2026-11-30" then
  new=new+1
  assert(p.size_bytes>0 and #p.md5==32 and p.cover:match("^https://") and p.download_url:match("^https://"))
 end
end
assert(new==98 and not ids["the-escapists"])
local old=json.encode({updated="2026-11-27",ports={{id="old",name="Old"}}})
local incomplete=json.encode({updated="2026-12-01",ports={{id="fresh",name="Fresh"}}})
data.updated="2026-12-10";data.ports[#data.ports+1]={id="fresh",name="Fresh"}
local fresh=json.encode(data)
data.ports[#data.ports+1]={id="aestheta",name="Aestheta"}
local withdrawn=json.encode(data)
table.remove(data.ports)
local tmp=os.tmpname();os.remove(tmp);assert(os.execute("mkdir -p "..tmp)==0)
local function write(p,s) local h=assert(io.open(tmp.."/"..p,"wb"));h:write(s);h:close();return true end
local function read(p) if p=="catalog/catalog.json" then return raw end;local h=io.open(tmp.."/"..p,"rb");if h then local s=h:read("*a");h:close();return s end end
write("catalog_cache_r36sbr.json",old)
love={filesystem={getSaveDirectory=function()return tmp end,read=read,write=write}}
local C=require("core.catalog")
assert(C.load_local() and #C.ports==249 and C.source=="example")
local function remote(s)
 local file=os.tmpname();local f=assert(io.open(file,"wb"));f:write(s);f:close()
 return C.on_remote(true,file)
end
assert(not remote(old) and C.remote_state=="stale" and #C.ports==249)
assert(not remote(incomplete) and C.remote_state=="stale" and #C.ports==249)
assert(not remote(withdrawn) and #C.ports==249 and not C.by_id.aestheta)
write("catalog_cache_r36sbr.json",withdrawn)
write("catalog_last_valid_r36sbr.json",withdrawn)
assert(C.load_local() and #C.ports==249 and not C.by_id.aestheta)
-- A stale in-memory reference may still contain the deliberately withdrawn ID.
C.by_id["the-escapists"]={id="the-escapists"}
assert(remote(fresh) and not C.by_id["the-escapists"] and C.source=="online" and C.by_id.fresh and #C.ports==250)
assert(C.load_local() and C.by_id.fresh)
assert(read("catalog_last_valid_r36sbr.json")==fresh)
local legacy=json.decode(fresh)
legacy.ports[#legacy.ports+1]={id="the-escapists",name="The Escapists"}
local legacy_raw=json.encode(legacy)
assert(not remote(legacy_raw) and not C.by_id["the-escapists"])
write("catalog_cache_r36sbr.json",legacy_raw)
write("catalog_last_valid_r36sbr.json",legacy_raw)
package.loaded["core.catalog"]=nil; C=require("core.catalog")
assert(C.load_local() and C.by_id.fresh and not C.by_id["the-escapists"] and #C.ports==250)
assert(not read("catalog_cache_r36sbr.json"):find("the-escapists",1,true))
assert(not read("catalog_last_valid_r36sbr.json"):find("the-escapists",1,true))
assert(remote(fresh))
write("catalog_cache_r36sbr.json","broken")
package.loaded["core.catalog"]=nil; C=require("core.catalog")
assert(C.load_local() and C.source=="backup" and C.by_id.fresh)
assert(read("catalog_cache_r36sbr.json")==fresh)
assert(not C.validate_raw(json.encode({updated="2026-12-01",ports={{id="x",name="X"},{id="x",name="Duplicate"}}})))
assert(#C.by_section.games==250 and (not C.by_section.tools or #C.by_section.tools==0) and C.by_id.kplayer.section=="games" and C.by_id.fresh.id=="fresh")
-- Indexed filtering must preserve the order and contents of a linear scan.
for _, section in ipairs({"games","tools","missing"}) do
 for _, category in ipairs(C.categories) do
  local actual=C.filter("cat:"..category.id,nil,section)
  local expected={}
  for _,p in ipairs(C.ports) do
   if p.section==section and require("core.port_language").matches(p,category.id) then expected[#expected+1]=p end
  end
  if category.id~="testes_de_controles" then
   assert(#actual==#expected)
   for i,p in ipairs(expected) do assert(actual[i]==p) end
  end
 end
end
assert(#C.filter("cat:nonexistent")==0)
os.execute("rm -rf "..tmp)
print("PASS 249 catalog entries, 98 additions, old cache and online rejected, newer online accepted")
