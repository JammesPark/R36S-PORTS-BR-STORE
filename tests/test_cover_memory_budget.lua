package.path="src/?.lua;"..package.path
local released={}
love={timer={getTime=function()return 0 end},filesystem={createDirectory=function()end,getSaveDirectory=function()return "/save"end,getInfo=function()return true end},graphics={newImage=function(path)return {getDimensions=function()return 1024,1024 end,setFilter=function()end,release=function()released[path]=true end}end}}
package.loaded.config={APP_DIR="/app",COVER_CACHE_MAX=14,COVER_CACHE_BYTES=8*1024*1024}
package.loaded["lib.util"]={log=function()end}
package.loaded["core.fetcher"]={}
local C=require("core.covers");C.init()
for i=1,3 do assert(C.get({slug="c"..i,cover="https://example.test/"..i..".jpg"}))end
assert(#C.order==2 and C.memory_bytes==8*1024*1024 and next(released))
C.trim_memory(0)
assert(#C.order==0 and C.memory_bytes==0 and not next(C.mem))
assert(C.get({slug="c3",cover="https://example.test/3.jpg"}))
print("PASS: texture byte budget and memory-pressure eviction retain disk cache")

-- Large source textures used to evict visible neighbors every frame.
C.trim_memory(0)
local g=love.graphics
local no_op=function()end
g.push=no_op;g.pop=no_op;g.origin=no_op;g.setScissor=no_op
g.setShader=no_op;g.setBlendMode=no_op;g.clear=no_op;g.setColor=no_op;g.draw=no_op
g.newCanvas=function(w,h,opts)
 assert(w<=512 and h<=512 and opts.dpiscale==1)
 return {getDimensions=function()return w,h end,setFilter=no_op,
  renderTo=function(self,fn)fn()end,release=no_op}
end
package.loaded.config.COVER_CACHE_BYTES=24*1024*1024
local ports={}
for i=1,12 do ports[i]={slug="grid"..i,cover="https://example.test/grid"..i..".jpg"} end
for frame=1,8 do
 C.begin_frame()
 for i=1,12 do C.get(ports[i])end
end
assert(#C.order==12 and C.memory_bytes==12*512*512*4)
C.begin_frame()
for i=1,12 do assert(C.get(ports[i]),"visible cover disappeared")end
assert(C.decode_budget==2,"stable grid must not decode cached covers again")
print("PASS: 12 oversized source covers remain stable across frames")
