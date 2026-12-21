-- Restore the project's own Official window shells and native controls without
-- restoring the obsolete 4x2 catalogue or changing L3/R3/carousel behaviour.
local M={}
local skins={windowsxp="ui.xp_skin",windows7="ui.win7_skin",windowsvista="ui.vista_skin",ubuntu="ui.ubuntu_skin"}
local screens={store=true,sections=true,categories=true,details=true,search=true,downloads=true,
 ranking=true,news=true,esthemes=true,themes=true,settings=true,settings_cat=true,about=true,
 files=true,pmmanager=true,compat=true,language=true,pendingports=true}
function M.skin()
 local name=skins[require("ui.theme").style.layout]
 return name and require(name)
end
function M.background(screen)
 local sk=M.skin()
 if sk and screens[screen] and sk.window_base then sk.window_base() end
end
function M.button(x,y,w,h,on)
 local sk=M.skin()
 if sk and sk.card then return sk.card(x,y,w,h,on,0,3) end
end
return M
