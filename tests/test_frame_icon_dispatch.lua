package.path="src/?.lua;src/?/init.lua;"..package.path
local hits=0
local nop=function()end
love={graphics=setmetatable({rectangle=function()hits=hits+1 end},{__index=function()return nop end}),filesystem={getInfo=function()return nil end}}
local theme={style={layout="force"}}
package.loaded["ui.theme"]=theme
local I=require("ui.icons")
local c={1,1,1,1}
_G.T=nil
I.draw("set_grid",0,0,c,1);assert(hits>0,"original theme icon must still render")
hits=0;theme.style.layout="frame"
I.draw("set_grid",0,0,c,1);assert(hits>0,"Frame icon must render")
hits=0;theme.style.layout="force"
I.draw("set_grid",0,0,c,1);assert(hits>0,"switch back must render")
print("Frame icon dispatch: local theme, isolated rendering and switch-back OK")
