package.path="src/?.lua;"..package.path
local T={c={},style={layout="frame"}}
package.loaded["ui.theme"]=T
package.loaded["lib.i18n"]={L=function(s)return s end}
for _,id in ipairs({"ui.gfx","lib.util","core.catalog","ui.central_icons","core.favorites","core.news","core.tools"}) do package.loaded[id]={} end
package.loaded["core.categories"]={SECTIONS={{id="games",name="Ports"},{id="tools",name="Utilitarios"}}}
local S=require("ui.screens.sections")
local function check(row,sel) assert(S.row==row and S.sel==sel, "wrong focus: "..S.row.."/"..S.sel) end
S:enter();check(1,1)
S:action("down");check(1,2)
S:action("down");check(1,3)
S:action("down");check(2,3)
S:action("right");assert(S.sc==2)
S:action("up");check(1,3)
S:action("up");check(1,2)
S:action("up");check(1,1)
S:action("up");check(1,1)
S:action("right");check(1,2)
local route,args
App={push=function(r,a)route,args=r,a end}
S:action("a");assert(route=="settings_cat" and args.id=="tools")
T.style.layout="force"
S:action("down");check(2,2)
S:action("up");check(1,2)
assert(require("core.theme_retired")("orbit"))
assert(require("core.theme_retired")("Orbit"))
assert(not require("core.theme_retired")("forcejedi"))
print("Frame vertical categories, shortcuts, PM route, other layouts and Orbit retirement OK")
