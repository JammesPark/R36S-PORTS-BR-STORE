package.path="src/?.lua;src/?/init.lua;"..package.path
local V=require("core.port_view")
local function cycle(s)
 local start=V.current(s,nil);local mode=start
 for i=1,#V.order(s)do mode=V.next(mode,1,s)end
 assert(mode==start and V.next(V.next(start,1,s),-1,s)==start)
end
for _,layout in ipairs({"voltage","force","aurora","metro360","frame","rebel","dashboard","channels","carousel"})do
 local s={layout=layout}
 assert(V.enabled(s) and V.has_3d(s))
 for _,v in ipairs({"list","grid","coverflow"})do assert(V.current(s,v)==v)end
 assert(V.current(s,nil)=="coverflow");cycle(s)
end
for _,layout in ipairs({"windows7","windowsvista","windowsxp","ubuntu","xbox360metro","seriesx","ps4","ps5"})do
 local s={layout=layout}
 local default=layout=="xbox360metro" and "native" or "grid"
 assert(V.enabled(s) and not V.has_3d(s) and not V.valid("coverflow",s))
 assert(V.current(s,nil)==default and V.current(s,"coverflow")==default)
 for _,mode in ipairs(V.order(s))do assert(mode~="coverflow" and V.current(s,mode)==mode)end
 cycle(s)
end
assert(V.key({layout="force"})=="port_view_v2_force")
local function read(p)local f=assert(io.open(p));local s=f:read("*a");f:close();return s end
for _,name in ipairs({"screens/menu","force_dash","neon_dash","xdash","channels","ubuntu_menu","carousel"})do
 local source=read("src/ui/"..name..".lua")
 assert(source:find("esthemes",1,true),name)
 assert(not source:find('L("Temas Store")',1,true) and not source:find('label="Temas Store"',1,true),name)
end
assert(read("src/ui/screens/menu.lua"):find('App.push("esthemes", { from = "menu" })',1,true))
assert(read("src/ui/screens/themes.lua"):find('App.push("theme_store")',1,true))
print("Port views and EmulationStation home routes OK")
