-- The optional theme has one identity; dark preference does not modify its manifest.
local M={}
local Prefs=require("core.prefs")
local dark={bg0="#242124",bg1="#302D30",bg2="#393539",bg3="#4D4148",line="#514A50",text="#F5F0F3",dim="#D4C9D0",faint="#B7AAB3",accent="#F16B39",accent2="#FF956B",yellow="#EFC164",green="#87C99A",red="#FF8E87",orange="#FF9366",black="#111013",shadow="#00000080"}
function M.dark()return Prefs.get("ubuntu_dark")=="1"end
function M.resolve(colors,style,parse)
 if not M.dark()then return colors,style end
 local c,s={},{};for k,v in pairs(colors)do c[k]=v end;for k,v in pairs(style)do s[k]=v end
 for k,v in pairs(dark)do c[k]=parse(v)end
 s.card={fill=c.bg1,line=c.line,text=c.text,dim=c.dim,faint=c.faint,icon=c.accent}
 s.focus=c.accent
 return c,s
end
function M.set(v)
 Prefs.set("ubuntu_dark",v and "1"or"0")
 local Themes=require("core.themes")
 if Themes.current=="ubuntu"then Themes.apply("ubuntu",false)end
end
return M
