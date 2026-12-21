-- Original Yaru-inspired squircle icons, rendered as vector paths.
local T=require("ui.theme")
local lg=love.graphics
local M={}
local function col(s)lg.setColor(T.parse_hex(s))end
local function rect(x,y,w,h,c,r)col(c);lg.rectangle("fill",x,y,w,h,r or 0,r or 0)end
local function circle(x,y,r,c)col(c);lg.circle("fill",x,y,r,24)end
local function line(c,w,...)col(c);lg.setLineWidth(w);lg.line(...)end
local function poly(c,...)col(c);lg.polygon("fill",...)end
local white="#FFF8F0"
local specs={
 store={"#E95420","bag"},games={"#786473","pad"},cats={"#6C6576","tiles"},categories={"#6C6576","tiles"},
 mine={"#537E63","check"},installed={"#537E63","check"},downloads={"#368BAA","down"},download={"#368BAA","down"},
 settings={"#777178","gear"},about={"#377DAA","info"},exit={"#B64339","power"},pm={"#3D8490","sail"},tools={"#AD8249","wrench"},
 themes={"#C15B34","display"},theme={"#8D5AA5","shirt"},esthemes={"#C15B34","display"},star={"#BA8B39","star"},ranking={"#C88A3F","trophy"},news={"#A35D68","news"},
 folder={"#AE846D","folder"},files={"#AE846D","folder"},search={"#787078","search"},network={"#677B8C","wifi"},wifi={"#677B8C","wifi"},
 audio={"#7C647C","audio"},battery={"#537E63","battery"},clock={"#827183","clock"},appearance={"#8D5AA5","shirt"},
 system={"#777178","gear"},controls={"#786473","pad"},apps={"#514052","dots"}
}
local function glyph(k)
 if k=="bag"then rect(6,10,20,18,white,4);col(white);lg.setLineWidth(3);lg.arc("line","open",16,10,6,math.pi,2*math.pi);rect(11,15,10,3,"#E95420",1);rect(11,21,10,2,"#E95420",1)
 elseif k=="pad"then poly(white,5,11,10,8,22,8,27,11,29,23,25,26,19,21,13,21,7,26,3,23);rect(9,12,3,9,"#504653");rect(6,15,9,3,"#504653");circle(23,13,2,"#E95420");circle(25,18,2,"#6CA978")
 elseif k=="tiles"then for j=0,3 do rect(6+j%2*11,6+math.floor(j/2)*11,9,9,({"#E99855","#E6BD67","#86B390","#80A1B7"})[j+1],2)end
 elseif k=="check"or k=="disk"then rect(5,10,22,15,white,3);rect(7,13,18,5,"#9EC2A6",1);circle(22,20,6,"#42875C");line(white,2,18,20,21,23,26,17)
 elseif k=="down"then poly(white,12,4,20,4,20,17,27,17,16,27,5,17,12,17);rect(6,28,20,2,white)
 elseif k=="gear"then for j=0,7 do lg.push();lg.translate(16,16);lg.rotate(j*math.pi/4);rect(-3,-13,6,9,white,1);lg.pop()end;circle(16,16,10,white);circle(16,16,5,"#777178")
 elseif k=="info"then circle(16,16,12,white);circle(16,9,2,"#377DAA");rect(14,13,4,11,"#377DAA",1)
 elseif k=="power"then col(white);lg.setLineWidth(3);lg.arc("line","open",16,17,10,-.8,3.94);line(white,3,16,4,16,16)
 elseif k=="sail"then poly(white,15,5,15,21,4,21);poly("#E6F0EC",18,9,26,21,18,21);poly(white,4,23,28,23,24,27,9,27);circle(25,7,3,"#F7C75D")
 elseif k=="wrench"then line(white,7,7,25,21,11);circle(22,10,7,white);poly("#AD8249",23,2,30,3,30,9,24,14,21,10)
 elseif k=="display"then rect(3,5,26,18,white,3);rect(6,8,20,12,"#6E466D",1);rect(8,10,8,8,"#E7A05A",1);rect(18,10,6,8,"#86B390",1);rect(14,23,4,4,white);rect(9,27,14,2,white,1)
 elseif k=="shirt"then poly(white,5,7,12,5,16,10,20,5,27,7,30,15,23,18,23,27,9,27,9,18,2,15);rect(12,19,8,5,"#E95420",1)
 elseif k=="star"then local p={};for j=0,9 do local a=j*math.pi/5-math.pi/2;local rr=j%2==0 and 13 or 6;p[#p+1]=16+rr*math.cos(a);p[#p+1]=16+rr*math.sin(a)end;poly("#FFF1C8",unpack(p))
 elseif k=="trophy"then rect(9,5,14,12,white,2);line(white,2,9,7,4,7,4,12,9,15);line(white,2,23,7,28,7,28,12,23,15);rect(14,15,4,9,white);rect(9,24,14,3,white,1)
 elseif k=="news"then rect(5,5,22,22,white,3);rect(9,9,14,6,"#B46F70",1);for j=0,2 do rect(9,18+j*3,14-j*2,1,"#A35D68")end
 elseif k=="folder"then rect(2,6,12,6,"#CFA68B",2);rect(2,10,28,17,"#D7B197",2);rect(3,11,26,3,"#F1D3BD",1)
 elseif k=="search"then col(white);lg.setLineWidth(3);lg.circle("line",13,13,7);line(white,3,18,18,25,25)
 elseif k=="wifi"then col(white);lg.setLineWidth(2);for i=1,3 do lg.arc("line","open",16,23,i*5,3.85,5.57)end;circle(16,23,2,white)
 elseif k=="audio"then poly(white,5,12,11,12,19,5,19,27,11,20,5,20);col(white);lg.setLineWidth(2);lg.arc("line","open",19,16,8,-1.2,1.2)
 elseif k=="battery"then rect(4,9,22,14,white,3);rect(26,13,3,6,white);rect(7,12,15,8,"#4B8660",1)
 elseif k=="clock"then circle(16,16,12,white);line("#6D5D70",2,16,8,16,16,23,16)
 elseif k=="dots"then for j=0,8 do circle(7+j%3*9,7+math.floor(j/3)*9,2,white)end end
end
function M.draw(id,x,y,c,scale)
 local sym=require("ui.symbols")
 if id=="pm" then require("ui.central_icons").draw("pm",x,y,24*(scale or 1),c);return true end
 if sym.has(id) and not specs[id] then
   local size=math.floor((scale or 1)*24+.5)
   x,y=math.floor(x+.5),math.floor(y+.5)
   lg.push("all")
   local col=T.parse_hex("#893B64")
   lg.setColor(col);lg.rectangle("fill",x,y,size,size,size*.21)
   lg.setColor(1,1,1,.14);lg.rectangle("fill",x+1,y+1,size-2,size*.43,size*.17)
   sym.draw(id,x+size*.1,y+size*.1,{1,1,1,1},size/30)
   lg.pop();return true
 end
 
 local q=specs[id]or specs[(id or ""):gsub("^set_","")]
 if not q then return false end
 lg.push("all");lg.translate(x,y);lg.scale((scale or 1)*.75)
 rect(0,3,32,29,"#271925",7)
 rect(0,0,32,30,q[1],7)
 -- subtle top light, darker lower edge, crisp pictogram in generous inset.
 rect(2,2,28,13,"#FFFFFF15",6);rect(3,26,26,3,"#23152336",2)
 col("#FFFFFF55");lg.setLineWidth(.8);lg.rectangle("line",.8,.8,30.4,28.4,7,7)
 lg.push();lg.translate(1,0);lg.scale(.94,.94);glyph(q[2]);lg.pop()
 lg.pop();return true
end
return M
