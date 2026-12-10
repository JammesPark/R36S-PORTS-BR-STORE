-- Original angular pictograms for Rebel. Other themes never call these.
local lg=love.graphics
local M={}
local function line(...)lg.line(...)end
local function poly(...)lg.polygon("fill",...)end
local function outline(...)lg.polygon("line",...)end
local D={}
D.store=function()outline(3,9,22,9,19,22,1,22);line(7,9,9,3,17,3,18,9);line(7,14,17,14)end
D.library=function()outline(4,2,21,2,19,18,2,18);line(6,22,19,22);line(8,7,16,7);line(12,3,12,11)end
D.categories=function()for i=0,2 do for j=0,1 do local x=2+i*7;local y=3+j*10;poly(x+2,y,x+6,y,x+4,y+7,x,y+7)end end end
D.installed=function()outline(3,4,22,4,20,21,1,21);line(6,12,10,16,18,8)end
D.downloads=function()poly(9,1,15,1,15,11,21,11,12,20,3,11,9,11);line(2,19,2,23,22,23,22,19)end
D.settings=function()outline(8,2,16,2,22,8,22,16,16,22,8,22,2,16,2,8);outline(9,8,15,8,17,12,15,16,9,16,7,12)end
D.about=function()outline(4,2,22,2,20,22,2,22);poly(11,5,15,5,14,9,10,9);poly(10,11,14,11,12,19,8,19)end
D.exit=function()line(10,2,3,2,1,22,10,22);poly(15,4,23,12,14,20,14,15,6,15,7,9,15,9)end
D.games=function()outline(5,5,19,5,23,19,17,20,13,15,10,15,5,20,1,19);line(5,10,11,10);line(8,7,8,13);poly(16,8,19,8,18,11,15,11)end
D.tools=function()outline(13,2,10,8,14,12,21,8,22,14,17,18,12,17,5,23,1,19,9,11,8,7);end
D.search=function()outline(5,2,15,2,19,6,19,14,13,18,5,16,2,10);line(15,16,22,23)end
D.favorites=function()poly(12,1,15,8,23,8,17,14,20,23,12,18,4,23,7,14,1,8,9,8)end
D.news=function()outline(4,2,23,2,20,22,1,22);poly(6,5,18,5,17,9,5,9);line(5,13,17,13);line(5,17,13,17)end
D.themes=function()outline(3,2,23,2,20,17,0,17);line(10,17,9,22,18,22);poly(5,5,11,5,9,14,3,14);line(14,6,20,6,13,14)end
D.ranking=function()poly(1,23,2,14,8,14,7,23);poly(9,23,10,2,16,2,15,23);poly(17,23,18,9,24,9,23,23)end
D.clock=function()outline(7,2,18,2,22,10,18,21,6,21,2,13);line(12,5,12,12,18,14)end
D.wifi=function()line(1,7,7,3,17,3,23,7);line(5,12,9,9,15,9,19,12);poly(9,15,15,15,12,21)end
D.audio=function()poly(1,8,6,8,13,2,13,22,6,16,1,16);line(16,7,21,12,16,17)end
D.storage=function()outline(5,1,20,1,23,5,21,22,1,22,3,5);line(7,3,6,8);line(12,3,11,8);line(17,3,16,8)end
D.update=function()line(3,10,6,4,17,4,21,9);poly(16,9,23,9,23,2);line(21,14,18,20,7,20,3,15);poly(1,22,1,15,8,15)end
D.check=function()outline(4,2,22,2,20,22,2,22);line(6,11,10,16,19,7)end
D.ftp=function()outline(3,2,22,2,20,22,1,22);line(4,9,21,9);line(3,16,20,16);poly(7,5,10,5,9,7,6,7);poly(6,12,9,12,8,14,5,14);poly(5,19,8,19,7,21,4,21)end
D.stream=function()outline(3,3,21,3,19,20,1,20);poly(9,7,15,11,8,16);line(7,23,16,23)end
D.record=function()outline(5,2,19,2,23,7,21,17,16,22,4,22,1,17,2,7);poly(8,6,17,6,19,11,17,17,8,18,5,12)end
D.stop=function()outline(4,3,22,3,19,21,1,21);poly(8,7,17,7,15,17,6,17)end
D.pause=function()poly(5,3,11,3,9,21,3,21);poly(15,3,21,3,19,21,13,21)end
local A={theme_store="themes",set_store="store",set_grid="categories",set_myports="installed",download="downloads",set_prefs="settings",set_about="about",set_exit="exit",set_tools="tools",manutencao="tools",testes_de_controles="games",set_favorites="favorites",favs="favorites",set_appearance="themes",esthemes="themes",set_clock="clock",generic="favorites",set_wifi="wifi",set_network="wifi",set_audio="audio",set_music="audio",set_storage="storage",set_sd="storage",set_update="update"}
function M.draw(id,x,y,c,scale)
  local fn=D[A[id] or id]
  if not fn then return false end
  lg.push("all");lg.translate(x,y);lg.scale(scale or 1);lg.setColor(c or {1,1,1,1});lg.setLineWidth(1.7);fn();lg.pop();return true
end
return M
