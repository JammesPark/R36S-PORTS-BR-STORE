-- Theme-independent 24-unit masters. Draw using the active theme's foreground.
-- Segments are centered in a 20-unit optical box, including at small list sizes.
local g=love.graphics
local M={}
local D={}
local function line(...)g.line(...)end
local function box(x,y,w,h,r)g.rectangle("line",x,y,w,h,r or 1,r or 1)end
local function dot(x,y,r)g.circle("fill",x,y,r or 1.5,20)end
local function ring(x,y,r)g.circle("line",x,y,r,32)end
local function arc(x,y,r,a,b)g.arc("line","open",x,y,r,a,b,24)end
local function poly(...)g.polygon("line",...)end
local function pad()
 box(2,6,20,13,5);line(5,12,11,12);line(8,9,8,15);dot(15,14,1.2);dot(18,11,1.2)
end
D.pt_br=function()box(2,5,20,14);poly(4,12,12,7,20,12,12,17);dot(12,12,2.4)end
D.acao=function()poly(14,2,4,14,11,14,10,22,20,9,13,9)end
D.aventura=function()ring(12,12,9.5);poly(17,6,14,14,6,18,10,10);dot(12,12,1)end
D.rpg=function()poly(5,3,19,3,20,12,17,18,12,22,7,18,4,12);line(12,6,12,17);line(8,13,16,13)end
D.plataforma=function()line(2,21,2,17,9,17,9,12,16,12,16,7,22,7,22,21,2,21);dot(6,7,3)end
D.corrida=function()
 line(4,22,4,3,20,3,20,15,4,15)
 for i=0,3 do for j=0,2 do if (i+j)%2==0 then g.rectangle("fill",4+i*4,3+j*4,4,4) end end end
end
D.luta=function()box(6,16,13,5);line(6,16,3,11,3,7,7,7,8,11,8,5,10,3,18,3,21,6,21,12,19,16);line(12,3,12,8);line(16,3,16,8)end
D.tiro=function()ring(12,12,8);dot(12,12);line(1,12,7,12);line(17,12,23,12);line(12,1,12,7);line(12,17,12,23)end
D.terror=function()arc(12,11,8,-math.pi,0);line(4,11,4,21,8,18,12,21,16,18,20,21,20,11);dot(9,11);dot(15,11)end
D.puzzle=function()line(3,4,9,4);arc(12,4,3,-math.pi,0);line(15,4,20,4,20,10);arc(20,13,3,math.pi/2,3*math.pi/2);line(20,16,20,21,3,21,3,4)end
D.estrategia=function()poly(4,3,8,3,8,7,10,7,10,3,14,3,14,7,16,7,16,3,20,3,20,10,17,12,17,17,20,21,4,21,7,17,7,12,4,10);line(7,12,17,12);line(7,17,17,17)end
D.arcade=function()box(2,15,20,6,2);ring(9,6,3.8);line(9,10,9,15);line(15,12,20,12)end
D.esportes=function()ring(12,12,10);poly(12,7,17,11,15,16,9,16,7,11);line(12,7,12,2);line(7,11,3,9);line(17,11,21,9);line(9,16,6,20);line(15,16,18,20)end
D.classicos=function()box(3,2,18,20,2);box(7,3,10,7);box(7,15,10,6);line(10,6,14,6)end
-- Extra categories present in the remote and bundled catalogs.
D.metroidvania=function()
 box(2,3,8,6);box(15,3,7,6);box(8,15,8,6);line(10,6,15,6);line(19,9,19,18,16,18);line(5,9,5,13)
end
D.multimidia=function()box(2,4,20,16,2);poly(10,8,16,12,10,16);line(5,4,5,20);line(19,4,19,20)end
D.outros=function()poly(2,6,9,6,11,9,22,9,22,20,2,20);for i=7,17,5 do dot(i,14.5,1.1)end end
D.indie=function()poly(2,9,7,4,17,4,22,9,12,21);line(2,9,22,9);line(7,4,12,21,17,4)end
D.set_catalog=function()box(3,3,18,18,2);for y=7,17,5 do dot(7,y,1);line(11,y,17,y)end end
D.set_ftp=function()box(2,3,20,7,2);dot(6,6.5,1);line(10,6.5,18,6.5);line(12,10,12,15);line(5,18,5,15,19,15,19,18);box(2,18,6,3);box(16,18,6,3)end
D.set_sdmaint=function()poly(4,7,9,2,20,2,20,22,4,22);for i=10,17,3.5 do line(i,4,i,8)end;line(8,15,11,18,17,12)end
D.set_updates=function()arc(12,12,9,-2.9,-.3);arc(12,12,9,.25,2.88);line(15,9,21,10,21,4);line(3,20,3,14,9,15)end
D.search=function()ring(10,10,7);line(15,15,22,22)end
D.set_favorites=function()poly(12,2,15,8,22,9,17,14,18,21,12,18,6,21,7,14,2,9,9,8)end
D.news=function()box(3,3,18,18);box(6,6,5,5);line(14,7,18,7);line(14,11,18,11);line(6,15,18,15);line(6,18,16,18)end
D.manutencao=function()poly(20,4,16,8,13,5,16,2,11,2,8,6,9,11,2,18,6,22,13,15,18,15,22,10,22,6)end
D.diagnostico_do_sistema=function()box(2,4,20,14,2);line(5,12,8,12,10,8,13,14,15,11,19,11);line(8,21,16,21)end
D.testes_de_controles=pad
D.set_diag=D.diagnostico_do_sistema
D.ferramentas_de_sistema=function()for i=0,2 do local x=5+7*i;local y=i==1 and 16 or 8;line(x,2,x,y-3);ring(x,y,2.5);line(x,y+3,x,22)end end
D.set_battery=function()box(2,6,18,12,2);line(22,9,22,15);g.rectangle("fill",5,9,10,6)end
D.set_network=function()for r=5,15,5 do arc(12,19,r,3.96,5.46)end;dot(12,19,1.8)end
D.set_audio=function()poly(2,9,6,9,12,4,12,20,6,15,2,15);arc(12,12,5,-.86,.86);arc(12,12,9,-.86,.86)end
D.set_notify=function()arc(12,10,7,-math.pi,0);line(5,10,5,14,3,17,21,17,19,14,19,10);arc(12,18,3,.25,2.89)end
D.set_console=function()box(5,2,14,20,2);box(8,5,8,7);line(7,16,11,16);line(9,14,9,18);dot(15,16,1.4)end
D.set_backup=function()arc(12,12,9,-2.9,2.46);line(2,4,3,11,9,9);line(12,6,12,12,16,15)end
D.set_clock=function()ring(12,12,9.5);line(12,5,12,12,17,15)end
D.set_text=function()line(3,9,3,4,21,4,21,9);line(12,4,12,20);line(7,20,17,20)end
D.set_profile=function()ring(12,7,4);arc(12,21,8,math.pi,2*math.pi);line(4,21,20,21)end
D.set_appearance=function()ring(12,12,9.5);dot(7,10);dot(11,6.5);dot(16,8);dot(18,13);ring(10,16,2)end
D.set_downloads=function()line(12,2,12,15);line(6,9,12,15,18,9);line(3,15,3,21,21,21,21,15)end
D.set_store=function()box(3,7,18,14,2);arc(12,7,4,math.pi,2*math.pi);line(8,14,16,14);line(12,10,12,18)end
D.set_myports=function()box(3,3,18,18,3);line(7,12,11,16,18,8)end
D.set_grid=function()for i=0,3 do box(3+i%2*11,3+math.floor(i/2)*11,7,7)end end
D.esthemes=function()box(2,3,20,15,2);line(8,21,16,21);line(12,18,12,21);line(4,15,10,9,14,13,17,11,21,15);dot(16,7,1.35)end
D.ranking=function()line(6,3,18,3,18,10,15,14,12,15,9,14,6,10,6,3);line(6,5,2,5,3,10,7,12);line(18,5,22,5,21,10,17,12);line(12,15,12,21);line(6,21,18,21)end
D.set_exit=function()arc(12,13,9,-.99,4.13);line(12,2,12,13)end
D.set_about=function()ring(12,12,10);dot(12,7);line(10,11,12,11,12,17);line(9,17,15,17)end
D.set_controls=pad
D.set_analyzer=D.diagnostico_do_sistema
D.set_music=D.set_audio
D.set_wifi=D.set_network
D.set_prefs=D.ferramentas_de_sistema
D.set_storage=function()poly(4,7,9,2,20,2,20,22,4,22);for i=10,17,3.5 do line(i,4,i,9)end;line(8,17,16,17)end
D.set_sd=D.set_storage
D.set_tools=D.manutencao
D.force_star=D.set_favorites
D.settings=D.set_prefs
D.download=D.set_downloads
-- exp.106: distinct semantic masters for controls, system and content.
D.testes_de_analogicos=function()ring(12,12,9);ring(12,12,5);line(12,2,12,5);line(12,19,12,22);line(2,12,5,12);line(19,12,22,12);dot(12,12,2)end
D.testes_de_botoes=function()ring(12,5,2.7);ring(19,12,2.7);ring(12,19,2.7);ring(5,12,2.7)end
D.set_lang=function()ring(12,12,9);g.ellipse("line",12,12,4,9);line(3,12,21,12);line(5,7,19,7);line(5,17,19,17)end
D.set_led=function()arc(12,11,5,math.pi,2*math.pi);line(7,11,7,16,17,16,17,11);line(9,16,9,22);line(15,16,15,20);line(12,2,12,4);line(3,5,5,7);line(21,5,19,7)end
D.set_analyzer=function()box(3,3,12,12);box(6,6,6,6);ring(15,15,5);line(19,19,22,22)end
D.bios=function()box(5,5,14,14);box(9,9,6,6);for i=8,16,4 do line(i,2,i,5);line(i,19,i,22);line(2,i,5,i);line(19,i,22,i)end end
D.games=pad
D.tools=function()box(2,8,20,13,2);line(8,8,8,3,16,3,16,8);line(2,13,22,13);box(10,11,4,4)end
D.generic=function()box(3,3,18,18,2);arc(12,9,3,math.pi,2*math.pi);line(15,9,12,13,12,15);dot(12,18,1)end
D.set_settings=function()ring(12,12,5);ring(12,12,8);for i=0,7 do local a=i*math.pi/4;line(12+8*math.cos(a),12+8*math.sin(a),12+10*math.cos(a),12+10*math.sin(a))end end
D.set_trophy=D.ranking
D.set_language=D.set_lang
-- Semantic variants: avoid reusing an unrelated glyph for settings and status.
D.set_resolution=function()box(2,4,20,14,1);line(8,21,16,21);line(12,18,12,21);line(5,9,5,7,9,7);line(15,15,19,15,19,13)end
D.set_brightness=function()ring(12,12,5);for i=0,7 do local a=i*math.pi/4;line(12+7*math.cos(a),12+7*math.sin(a),12+10*math.cos(a),12+10*math.sin(a))end end
D.set_errorlog=function()box(4,2,16,20);poly(12,5,6,15,18,15);line(12,8,12,11);dot(12,13,.7);line(7,19,17,19)end
D.set_report=function()box(3,3,18,15,2);line(6,18,6,22,11,18);line(12,7,12,12);dot(12,15,1)end
D.set_integrity=function()poly(12,2,21,5,20,14,17,19,12,22,7,19,4,14,3,5);line(7,12,11,16,17,8)end
D.set_achievements=function()ring(12,9,6.5);poly(7,14,5,22,12,19,19,22,17,14);dot(12,9,2.5)end
D.set_music=function()line(9,18,9,5,20,3,20,16);g.ellipse("fill",6,18,3.4,2.5);g.ellipse("fill",17,16,3.4,2.5)end
D.set_files=function()poly(2,5,9,5,12,8,22,8,22,20,2,20);line(5,12,19,12)end
D.set_library=function()box(2,4,5,17,1);box(9,4,5,17,1);poly(15,6,19,4,23,19,19,21);line(3,8,6,8);line(10,8,13,8)end
D.set_apps=function()for y=5,19,7 do for x=5,19,7 do dot(x,y,1.8)end end end
D.set_pm=function()poly(2,15,22,15,18,20,6,20);line(5,15,5,10,9,10,9,15);line(12,15,12,3,19,7,19,12);line(2,22,22,22)end
D.set_record=function()ring(12,12,9);dot(12,12,4.5)end
D.set_stream=function()box(2,4,20,14);poly(9,7,16,11,9,15);line(7,21,17,21)end
D.set_pause=function()box(6,3,4,18);box(14,3,4,18)end
D.set_stop=function()box(5,5,14,14)end
D.set_check=function()box(3,3,18,18);line(6,12,10,16,18,8)end
D.set_exit=function()line(9,3,3,3,3,21,9,21);line(8,12,21,12,16,7);line(21,12,16,17)end
D.set_power=function()arc(12,13,9,-.99,4.13);line(12,2,12,13)end
-- Correct pointer-like category artwork; keep it readable without color.
D.arcade=function()box(2,14,20,7,2);ring(8,5,3);line(8,8,8,14);dot(15,17,1.2);dot(19,17,1.2)end
D.classicos=function()box(4,2,16,20,2);box(7,5,10,8);line(7,17,13,17);line(10,14,10,20);dot(16,18,1)end
D.indie=function()poly(12,2,15,9,22,12,15,15,12,22,9,15,2,12,9,9);dot(12,12,1.2)end
D.set_sdmaint=function()poly(4,7,9,2,20,2,20,22,4,22);for i=10,17,3.5 do line(i,4,i,8)end;line(8,15,11,18,17,12)end
local alias={
 mine="set_myports",store="set_store",cats="set_grid",themes="esthemes",theme="set_appearance",
 download="set_downloads",downloads="set_downloads",settings="set_settings",about="set_about",exit="set_exit",
 installed="set_myports",categories="set_grid",library="set_library",favorites="set_favorites",favs="set_favorites",star="set_favorites",
 storage="set_storage",system="set_diag",console="set_console",network="set_network",wifi="set_wifi",language="set_lang",
 clock="set_clock",battery="set_battery",audio="set_audio",appearance="set_appearance",controls="set_controls",
 update="set_updates",refresh="set_updates",set_update="set_updates",folder="set_files",files="set_files",
 apps="set_apps",pm="set_pm",check="set_check",ftp="set_ftp",record="set_record",stream="set_stream",
 pause="set_pause",stop="set_stop",brightness="set_brightness",es_themes="esthemes",theme_store="esthemes",
 esporte="esportes",sports="esportes",classico="classicos",multimedia="multimidia",set_language="set_lang"
}
function M.has(id)return D[alias[id] or id]~=nil end
function M.draw(id,x,y,c,scale,aliases)
 local fn=D[alias[id] or id]
 if not fn then return false end
 local size=math.max(1,math.floor(24*(scale or 1)+.5))
 g.push("all");g.translate(math.floor(x+.5),math.floor(y+.5));g.scale(size/24)
 g.setColor(c or {1,1,1,1});g.setLineStyle("smooth");g.setLineJoin("bevel");g.setLineWidth(size<21 and 2.1 or 1.8)
 fn();g.pop();return true
end
return M
