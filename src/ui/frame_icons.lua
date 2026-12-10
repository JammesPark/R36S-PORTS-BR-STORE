-- FRAME: original orthogonal pictograms, independent of all other icon sets.
local lg=love.graphics
local M={}
local function l(...)lg.line(...)end
local function r(x,y,w,h)lg.rectangle("line",x,y,w,h,1,1)end
local function f(x,y,w,h)lg.rectangle("fill",x,y,w,h)end
local function o(x,y,a)lg.circle("line",x,y,a)end
local D={}
D.store=function()r(3,8,18,14);l(7,8,7,3,17,3,17,8);f(7,12,10,2);f(7,16,5,2)end
D.library=function()r(2,3,20,15);l(6,21,18,21);l(12,18,12,21);f(5,6,4,9);f(11,6,8,2);f(11,11,8,2)end
D.categories=function()for x=2,14,12 do for y=2,14,12 do r(x,y,8,8);f(x+2,y+2,2,2)end end end
D.installed=function()r(2,3,20,18);l(2,15,22,15);l(6,9,10,13,18,5);f(16,18,3,1)end
D.downloads=function()l(3,14,3,21,21,21,21,14);l(12,2,12,16,6,10);l(12,16,18,10)end
D.settings=function()for i=0,2 do local y=4+i*8;l(2,y,22,y);r(5+i*5,y-2,4,4)end end
D.about=function()r(3,2,18,20);f(11,5,2,3);f(11,10,2,8)end
D.exit=function()l(10,2,3,2,3,22,10,22);l(9,12,22,12,17,7);l(22,12,17,17)end
D.games=function()r(2,6,20,13);l(5,12,11,12);l(8,9,8,15);f(15,10,3,3);f(18,14,2,2)end
D.tools=function()r(2,8,20,13);l(8,8,8,3,16,3,16,8);l(2,13,22,13);f(10,11,4,4)end
D.search=function()o(9,9,6);l(14,14,22,22)end
D.favorites=function()l(12,2,15,8,22,9,17,14,18,21,12,17,6,21,7,14,2,9,9,8,12,2)end
D.news=function()r(3,2,18,20);f(6,5,12,4);l(6,12,18,12);l(6,16,18,16);l(6,19,14,19)end
D.themes=function()r(2,3,20,15);r(5,6,6,9);f(13,6,6,3);f(13,11,6,4);l(8,22,16,22)end
D.ranking=function()f(2,13,5,9);f(9,3,6,19);f(17,8,5,14);l(1,23,23,23)end
D.clock=function()o(12,12,10);l(12,5,12,12,18,12)end
D.wifi=function()l(2,7,6,3,18,3,22,7);l(6,12,9,9,15,9,18,12);f(10,16,4,4)end
D.audio=function()l(2,8,7,8,13,3,13,21,7,16,2,16,2,8);l(17,8,20,12,17,16)end
D.storage=function()r(4,2,16,20);for i=0,3 do f(6+i*3,4,2,5)end;l(7,18,17,18)end
D.update=function()l(3,9,3,4,18,4,18,9,22,5);l(21,15,21,20,6,20,6,15,2,19)end
D.check=function()r(2,2,20,20);l(6,12,10,16,18,7)end
D.ftp=function()for i=0,2 do r(3,2+i*7,18,6);f(6,4+i*7,3,2);f(15,4+i*7,3,2)end end
D.stream=function()r(2,3,20,15);l(8,7,15,10,8,14,8,7);l(7,22,17,22)end
D.record=function()r(2,2,20,20);lg.circle("fill",12,12,5)end
D.stop=function()r(2,2,20,20);f(7,7,10,10)end
D.pause=function()f(5,3,5,18);f(14,3,5,18)end
D.battery=function()r(2,6,18,12);f(20,10,2,4);f(5,9,11,6)end
D.folder=function()l(2,5,9,5,11,8,22,8,22,21,2,21,2,5)end
D.language=function()o(12,12,10);lg.ellipse("line",12,12,4,10);l(2,12,22,12)end
local A={set_store="store",set_grid="categories",cats="categories",set_myports="installed",mine="installed",download="downloads",set_prefs="settings",set_about="about",set_exit="exit",set_tools="tools",manutencao="tools",testes_de_controles="games",set_favorites="favorites",favs="favorites",set_appearance="themes",esthemes="themes",set_clock="clock",generic="folder",set_wifi="wifi",set_network="wifi",network="wifi",set_audio="audio",set_music="audio",set_storage="storage",set_sd="storage",set_update="update",set_battery="battery",set_language="language",set_text="about",set_controls="games",files="folder"}
function M.draw(id,x,y,c,scale)
 local k=A[id] or id;local fn=D[k] or D[(k or ""):gsub("^set_","")] or D.folder
 lg.push("all");lg.translate(x,y);lg.scale(scale or 1);lg.setColor(c or {1,1,1,1});lg.setLineWidth(1.65);fn();lg.pop();return true
end
return M
