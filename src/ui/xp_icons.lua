-- Colorful, hand-drawn XP-era icons. All graphics are original.
local lg=love.graphics
local T=require("ui.theme")
local M={}
local function c(s)return T.parse_hex(s)end
local function r(x,y,w,h,col,rad)lg.setColor(c(col));lg.rectangle("fill",x,y,w,h,rad or 0)end
local function e(x,y,w,h,col)lg.setColor(c(col));lg.setLineWidth(1);lg.rectangle("line",x+.5,y+.5,w-1,h-1)end
local function p(col,...)lg.setColor(c(col));lg.polygon("fill",...)end
local function o(x,y,a,col)lg.setColor(c(col));lg.circle("fill",x,y,a)end
local function folder()r(1,4,10,5,"#D28A0A",1);r(1,7,22,15,"#B77908",2);r(2,8,20,13,"#F9CC5B",2);p("#FFE39A",2,9,22,9,20,19,3,19);r(3,10,18,2,"#FFF0BD")end
local function monitor()r(2,2,20,15,"#557899",2);r(3,3,18,13,"#C9DBED",1);r(5,5,14,9,"#3989C4");p("#83C6EF",5,5,19,5,5,14);r(10,17,4,4,"#8E9BA4");r(6,21,12,2,"#637E96",1)end
local function gear()for i=0,7 do lg.push();lg.translate(12,12);lg.rotate(i*math.pi/4);r(-3,-11,6,7,"#91A9BD",1);lg.pop() end;o(12,12,9,"#A6BBCD");o(12,12,7,"#D7E3ED");o(12,12,4,"#568DC0");o(12,12,2,"#C8F0FE")end
local function game()r(2,7,20,11,"#8C9EA9",4);r(3,6,18,10,"#EEF2F4",4);o(6,13,4,"#BFCBD5");r(5,9,2,8,"#465769");r(2,12,8,2,"#465769");o(17,10,2,"#66B942");o(20,13,2,"#E26B44")end
local function down()r(3,15,18,7,"#849FB5",2);r(4,16,16,4,"#D8E4EA");p("#328D25",8,2,16,2,16,12,22,12,12,21,2,12,8,12);p("#86D359",9,3,15,3,15,13,19,13,12,19,5,13,9,13)end
local function info()o(12,12,11,"#2B6FA8");o(12,11,10,"#589BD6");o(12,7,3,"#E2F4FF");r(10,11,4,8,"#FFFFFF",1)end
local function exit()r(1,1,22,22,"#AB2C18",4);r(2,2,20,20,"#ED633D",3);lg.setColor(1,1,1);lg.setLineWidth(2);lg.arc("line","open",12,13,6,-.8,4);lg.line(12,4,12,13);lg.setLineWidth(1)end
local function cats()folder();r(7,10,15,12,"#F1F5FB");for i=0,1 do for j=0,1 do r(8+i*7,11+j*5,6,4,"#5898CA") end end end
local function search()o(9,9,7,"#566C83");o(9,9,5,"#BCE7FA");lg.setColor(c("#77603A"));lg.setLineWidth(4);lg.line(14,14,21,21);lg.setLineWidth(1)end
local map={store=folder,library=game,cats=cats,categories=cats,mine=monitor,installed=monitor,download=down,downloads=down,settings=gear,about=info,exit=exit,search=search,update=down,games=game,tools=gear,storage=monitor,system=monitor,console=monitor,network=monitor,wifi=monitor,theme=cats,themes=cats,appearance=cats,language=info,clock=info,battery=monitor,folder=folder,files=folder}
function M.draw(id,x,y,col,scale)
  lg.push();lg.translate(x,y);lg.scale(scale or 1)
  local f=map[id] or folder;f();lg.pop();lg.setLineWidth(1);return true
end
return M
