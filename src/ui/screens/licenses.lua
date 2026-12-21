local L=require("lib.i18n").L
local C=require("config")
local U=require("lib.util")
local base=require("ui.screens.infolist")
local S={}
for k,v in pairs(base) do S[k]=v end
local entries={
 {"R36S PORT HUB / R36S PORTS STORE","LICENSE.R36S-PORT-HUB.txt"},
 {"LÖVE","LICENSE.love2d.txt"},{"7-Zip","7-Zip-License.txt"},{"LuaQRCode","LICENSE.luaqrcode.md"},
 {"Aria2 — COPYING","ARIA2-COPYING.txt"},{"Aria2 — BUILD","ARIA2-BUILD.txt"},
 {"Inter","LICENSE.Inter.txt"},{"Atkinson Hyperlegible","OFL-AtkinsonHyperlegible.txt"},
 {"Barlow","OFL-Barlow.txt"},{"Chakra Petch","OFL-ChakraPetch.txt"},{"Kanit","OFL-Kanit.txt"},
 {"Press Start 2P","OFL-PressStart2P.txt"},{"Titillium Web","OFL-TitilliumWeb.txt"},{"Ubuntu","UFL-Ubuntu.txt"}
}
function S:enter()
 local items={}
 for _,v in ipairs(entries) do
  items[#items+1]={text=v[1],file=v[2]}
 end
 base.enter(self,{title=L("Licenças"),items=items,
  keys={{key="a",label=L("Abrir"),fn=function(_,it)
   if not it or not it.file then return end
   local path=C.APP_DIR.."/licenses/"..it.file
   if U.exec_ok("test -f "..U.shq(path).." && test ! -L "..U.shq(path).." && test ! -L "..U.shq(C.APP_DIR.."/licenses")) then
    local content=U.read_file(path)
    if content and #content<=256*1024 then
     App.push("textview",{title=it.text,text=content})
     return
    end
   end
   App.toast(L("Não foi possível abrir o arquivo."),"warn")
  end}}})
end
return S
