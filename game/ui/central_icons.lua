-- Icones da Central, ajustados para renderizacao Mali-G31 em 28/56px.
-- Evitar arcos, contornos fracionarios e poligonos concavos na GPU.
local lg=love.graphics
local I={}
local icons={games=true,bios=true,tools=true,search=true,favs=true,
 news=true,downloads=true,ranking=true}
local function col(c,a)
 if type(c)=="table" then lg.setColor(c[1] or 1,c[2] or 1,c[3] or 1,(c[4] or 1)*(a or 1))
 else lg.setColor(1,1,1,a or 1) end
end
local function b(x,y,w,h,r)lg.rectangle("fill",x,y,w,h,r or 0,r or 0)end
local function o(x,y,r)lg.circle("fill",x,y,r)end
local function base(c)
 col(c,.08);b(1,1,46,46,11)
 col(c,.38);b(6,5,36,2,1);b(6,41,36,2,1)
 col(c,.65);o(39,9,2)
end
local function pad(c)
 col(c,.24);b(5,16,38,25,11)
 col(c,1);b(13,23,4,13,1);b(9,27,12,4,1);o(32,25,3);o(37,32,3)
 col(c,.7);b(20,14,8,4,2)
end
local function chip(c)
 col(c,.92);b(12,12,24,24,4)
 for i=0,3 do local p=15+i*6
   b(p,7,3,6,1);b(p,35,3,6,1);b(7,p,6,3,1);b(35,p,6,3,1)
 end
 col(c,.18);b(17,17,14,14,3);col(c,1);o(24,24,3)
end
local function tool(c)
 col(c,.94);b(8,19,32,23,5);b(16,12,5,10,2);b(27,12,5,10,2)
 b(19,11,10,4,2);col(c,.24);b(11,27,26,3,1)
 col(c,1);b(21,24,6,8,2)
end
local function magnifier(c)
 col(c,.96);o(21,20,13);col(c,.17);o(21,20,8)
 col(c,.95);lg.polygon("fill",28,28,32,25,41,36,37,40)
end
local function heart(c)
 col(c,.96);o(17,20,9);o(31,20,9)
 lg.polygon("fill",9,24,39,24,24,42)
 col(c,.2);o(17,18,2);o(31,18,2)
end
local function paper(c)
 col(c,.96);b(9,9,30,32,4);col(c,.20);b(13,13,22,24,2)
 col(c,.9);b(15,16,8,8,2);b(26,17,8,3,1);b(26,23,8,3,1)
 b(15,29,19,2,1);b(15,34,15,2,1)
end
local function download(c)
 col(c,.96);b(21,9,6,22,3)
 lg.polygon("fill",13,24,35,24,24,37)
 b(10,37,28,5,2);col(c,.24);b(12,14,5,3,1)
end
local function cup(c)
 col(c,.95);b(16,13,16,18,3);b(10,17,8,6,3);b(30,17,8,6,3)
 b(22,29,4,9,2);b(16,37,16,4,2);col(c,.2);o(24,20,4)
end
local render={games=pad,bios=chip,tools=tool,search=magnifier,
 favs=heart,news=paper,downloads=download,ranking=cup}
function I.has(id)return icons[id]==true end
function I.draw(id,x,y,size,color)
 local fn=render[id];if not fn then return false end
 local z=math.max(1,math.min(112,tonumber(size) or 48))/48
 lg.push("all")
 lg.translate(math.floor(x+.5),math.floor(y+.5))
 lg.scale(z,z)
 base(color);fn(color)
 lg.pop()
 return true
end
return I
