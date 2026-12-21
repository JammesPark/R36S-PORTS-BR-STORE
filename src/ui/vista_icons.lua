-- Vista vector icon set: warm folders, glass badges, controller and colored start orb.
local lg=love.graphics
local T=require("ui.theme")
local M={}
local function c(s)return T.parse_hex(s)end
local function r(x,y,w,h,col,rad)lg.setColor(c(col));lg.rectangle("fill",x,y,w,h,rad or 0,rad or 0)end
local function o(x,y,a,col)lg.setColor(c(col));lg.circle("fill",x,y,a)end
local function p(col,...)lg.setColor(c(col));lg.polygon("fill",...)end
local function shine(x,y,rx,ry)lg.setColor(1,1,1,.48);lg.ellipse("fill",x,y,rx,ry)end
local function bag()
 r(3,7,18,16,"#1C649D",3);r(4,8,16,13,"#37A6E0",2);r(5,9,14,3,"#A5E7FD",1)
 lg.setColor(c("#476781"));lg.setLineWidth(2);lg.arc("line","open",12,8,5,math.pi,2*math.pi)
 r(7,13,10,5,"#F2FAFF",2);r(9,12,1.5,5,"#3284B8");r(7,14,5,1.5,"#3284B8");o(15,14,1,"#3284B8")
end
local function books()
 for i=0,2 do local y=16-i*6;local a=({"#245E9B","#BA4F32","#42894A"})[i+1];r(2+i,y,20-i,6,a,1);r(5+i,y+1,14-i,3,"#FFFAE8");r(4+i,y,2,6,a)end
end
local function tiles()
 for i=0,3 do local x=2+i%2*11;local y=2+math.floor(i/2)*11;r(x,y,9,9,({"#D64D39","#E8AF35","#3AA7D8","#63B759"})[i+1],2);shine(x+4,y+2,3,1)end
end
local function disk()p("#7D99AC",5,4,19,4,23,19,1,19);r(1,17,22,5,"#58758A",2);p("#D8E7EE",6,5,18,5,20,15,4,15);o(17,18,1,"#72CB52");o(18,16,5,"#329C3F");lg.setColor(1,1,1);lg.setLineWidth(2);lg.line(15,16,17,18,21,13)end
local function down()r(2,17,20,5,"#8CA9BC",2);r(4,18,16,2,"#D9E7EE");p("#2F942E",8,2,16,2,16,12,22,12,12,21,2,12,8,12);p("#91D960",9,3,15,3,15,13,19,13,12,19,5,13,9,13)end
local function gear()
 for i=0,7 do lg.push();lg.translate(12,12);lg.rotate(i*math.pi/4);r(-2.5,-11,5,6,"#6E93B5",1);lg.pop()end
 o(12,12,9,"#4C719B");o(12,12,7.5,"#9CC7E5");o(12,12,4,"#4C719B");o(12,12,2.5,"#E3F2FD");shine(10,6,4,2)
end
local function info()o(12,12,11,"#23518B");o(12,12,9.5,"#388ED1");shine(9,6,6,2.5);o(12,7,1.5,"#FFFFFF");r(10.5,10,3,8,"#FFFFFF",1)end
local function exit()r(2,2,20,20,"#A93625",3);r(3,3,18,18,"#D84622",3);shine(12,6,7,2);lg.setColor(1,1,1);lg.setLineWidth(2);lg.arc("line","open",12,13,6,-.8,4);lg.line(12,4,12,13)end
local function search()o(9,9,7,"#30668E");o(9,9,5,"#C5EBFA");lg.setColor(c("#355D7A"));lg.setLineWidth(4);lg.line(14,14,21,21)end
local function folder()r(1,4,10,5,"#D49A2A",1);r(1,7,22,15,"#B77B20",2);r(2,8,20,13,"#F7C956",2);shine(11,10,8,1.5)end
local function star()local a={};for j=0,9 do local rr=j%2==0 and 11 or 5;local t=j*math.pi/5-math.pi/2;a[#a+1]=12+rr*math.cos(t);a[#a+1]=12+rr*math.sin(t)end;p("#E9A921",unpack(a));shine(12,8,4,2)end
local function news()r(3,2,18,20,"#5B84AA",2);r(4,3,16,18,"#F4FAFF",1);r(6,6,12,4,"#4D90C5");for i=0,2 do r(6,12+i*3,12-i*2,1,"#6C8CA9")end end
local function orb()
 o(12,12,11.8,"#DAF6E7");o(12,12,10.8,"#123F48");o(12,12,9.6,"#397C91");shine(10,6,7,3)
 p("#F36B32",5,6,10,5,10,11,5,12);p("#78BE3D",12,5,18,6,17,12,12,11)
 p("#32A3DC",5,13,10,12,10,18,5,19);p("#F0C73D",12,12,17,13,17,19,12,18)
end
local function controller()
 p("#536A79",2,9,5,5,9,5,11,7,14,7,16,5,20,6,23,17,21,20,17,15,7,15,3,20,1,17)
 p("#DFE8EA",3,9,6,6,9,6,11,8,14,8,16,6,19,7,22,16,20,18,16,14,7,14,4,18,2,16)
 r(6,8,2,7,"#354A59");r(3.5,10.5,7,2,"#354A59")
 o(17,9,1.7,"#E65F39");o(20,12,1.7,"#7BBE42");o(14,12,1.7,"#329FDA");o(17,15,1.7,"#E6BD3D")
end
local map={store=bag,library=books,cats=tiles,categories=tiles,mine=disk,installed=disk,download=down,downloads=down,settings=gear,about=info,exit=exit,search=search,update=nil,games=controller,tools=nil,system=nil,console=nil,network=nil,wifi=nil,theme=tiles,themes=tiles,appearance=tiles,language=nil,clock=nil,battery=nil,folder=folder,files=folder,star=star,set_favorites=star,news=news,orb=orb}
function M.draw(id,x,y,col,scale)
 if id=="themes" then id="esthemes" end
 local sym=require("ui.symbols")
 if id=="pm" then require("ui.central_icons").draw("pm",x,y,24*(scale or 1),col);return true end
 if sym.has(id) and not map[id] then
   local size=math.floor((scale or 1)*24+.5)
   x,y=math.floor(x+.5),math.floor(y+.5)
   lg.push("all")
   local col=T.parse_hex("#1865A1")
   lg.setColor(col);lg.rectangle("fill",x,y,size,size,size*.21)
   lg.setColor(1,1,1,.14);lg.rectangle("fill",x+1,y+1,size-2,size*.43,size*.17)
   sym.draw(id,x+size*.1,y+size*.1,{1,1,1,1},size/30)
   lg.pop();return true
 end
 local fn=map[id] or map[(id or ""):gsub("^set_","")]
 if not fn then return false end
 lg.push("all");lg.translate(x,y);lg.scale(scale or 1);fn();lg.pop();return true end
return M
