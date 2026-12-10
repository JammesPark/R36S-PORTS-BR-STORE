-- Retired STORE themes: hide safely; never delete user files.
local retired={rebel=true,windowsxp=true,windows7=true,windowsvista=true,ubuntu=true,synthwave=true,prism=true,cinema=true,terminal=true,sakura=true,seriesx=true,ps4=true,ps5=true,everest=true,orbit=true,xbox360metro=true}
return function(id) return type(id)=="string" and retired[id:lower()]==true end
