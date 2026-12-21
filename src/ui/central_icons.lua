-- Central de Conteúdo: pictogramas vetoriais em duas cores, sem fundo opaco.
-- Apenas este módulo muda; os ícones dos outros menus permanecem intactos.
-- Marca PortMaster redesenhada a partir do símbolo fornecido pelo usuário.
local lg=love.graphics
local M={}
local NAVY={.035,.09,.16,1}
local LIGHT={.91,.96,1,1}
local GOLD={1,.60,.12,1}
local SOFT={1,.79,.42,1}

local function ink(c,a)
  c=type(c)=="table" and c or LIGHT
  lg.setColor(c[1],c[2],c[3],(c[4] or 1)*(a or 1))
end
local function rect(c,x,y,w,h,r)
  ink(c);lg.rectangle("fill",x,y,w,h,r or 0,r or 0)
end
local function stroke(c,w,...)
  ink(c);lg.setLineWidth(w);lg.line(...)
end
local function ring(c,w,x,y,r)
  ink(c);lg.setLineWidth(w);lg.circle("line",x,y,r)
end
local function disk(c,x,y,r)
  ink(c);lg.circle("fill",x,y,r)
end
local function poly(c,...)
  ink(c);lg.polygon("fill",...)
end
local function outline(c,x,y,w,h,r)
  ink(c);lg.setLineWidth(1.8);lg.rectangle("line",x,y,w,h,r,r)
end

-- Silhuetas sólidas e contornos claros: leitura a 28 e 56 px.
local function gamepad(c)
  rect(NAVY,5,15,38,24,11);outline(LIGHT,5,15,38,24,11)
  rect(c,8,18,32,18,8)
  stroke(LIGHT,3.2,16,21,16,33);stroke(LIGHT,3.2,10,27,22,27)
  disk(NAVY,33,23,3.5);disk(GOLD,33,23,2.4)
  disk(NAVY,37,30,3.5);disk(GOLD,37,30,2.4)
  stroke(LIGHT,2,21,14,21,10,27,10,27,14)
end

local function portmaster(c)
  -- Sol, barco com guindaste e monograma PM: sem fundo azul.
  -- A cor da marca fica fixa; a borda clara garante contraste em Jedi/Sith.
  disk(GOLD,25,20,15)
  stroke(LIGHT,2.7,11,5,31,23)
  stroke(NAVY,1.6,11,5,31,23)
  stroke(NAVY,1.2,11,5,15,13,19,13,19,18,25,18,25,23)
  stroke(LIGHT,1.7,11,6,11,19)
  stroke(NAVY,.8,11,6,11,19)
  rect(NAVY,6,19,10,8,1);outline(LIGHT,6,19,10,8,1)
  rect(GOLD,8,21,5,3,.5);disk(GOLD,13,25,0.8)
  poly(NAVY,29,18,38,18,40,27,27,27)
  rect(GOLD,31,20,5,3,0)
  poly(LIGHT,3,26,45,24,39,33,9,33)
  poly(NAVY,5,27.5,43,25.5,38,31.5,10,31.5)
  stroke(GOLD,1.5,12,35,36,35)
  -- PM desenhado em traços, sem fonte externa.
  stroke(LIGHT,4,11,44,11,36,18,36,20,38,20,40,11,40)
  stroke(NAVY,2,11,44,11,36,18,36,20,38,20,40,11,40)
  stroke(LIGHT,4,27,44,27,36,33,42,39,36,39,44)
  stroke(NAVY,2,27,44,27,36,33,42,39,36,39,44)
end

local function toolbox(c)
  stroke(LIGHT,2.8,17,17,17,10,31,10,31,17)
  rect(NAVY,5,17,38,25,4);outline(LIGHT,5,17,38,25,4)
  rect(c,7,19,34,9,2);stroke(LIGHT,1.8,7,29,41,29)
  rect(GOLD,20,26,8,7,1.5);stroke(LIGHT,2,12,35,17,35);stroke(LIGHT,2,31,35,36,35)
end
local function search(c)
  stroke(LIGHT,7,28,28,40,40);stroke(c,4,28,28,40,40)
  disk(NAVY,20,20,13);ring(LIGHT,2,20,20,13);ring(c,3,20,20,10)
  ink(GOLD);lg.setLineWidth(2.6);lg.arc("line","open",20,20,7,3.3,5.1)
end
local function favorites(c)
  -- Same star meaning as the quick menus; retain the two-tone content-card style.
  local pts={}
  for j=0,9 do
    local a=j*math.pi/5-math.pi/2
    local r=j%2==0 and 19 or 9
    pts[#pts+1]=24+r*math.cos(a);pts[#pts+1]=24+r*math.sin(a)
  end
  for j=0,9 do
    local k=(j+1)%10
    poly(j%2==0 and c or GOLD,24,24,pts[j*2+1],pts[j*2+2],pts[k*2+1],pts[k*2+2])
  end
  pts[#pts+1]=pts[1];pts[#pts+1]=pts[2]
  stroke(LIGHT,2.5,unpack(pts))
end
local function newspaper(c)
  rect(NAVY,7,6,34,37,4);outline(LIGHT,7,6,34,37,4)
  rect(c,10,9,28,8,2);rect(GOLD,11,20,10,10,1)
  stroke(LIGHT,2.4,25,22,36,22);stroke(LIGHT,2.4,25,27,36,27)
  stroke(LIGHT,2.4,11,35,36,35);stroke(LIGHT,2,11,39,29,39)
end
local function download(c)
  rect(NAVY,6,31,36,11,3);outline(LIGHT,6,31,36,11,3)
  rect(c,10,34,28,5,2)
  poly(LIGHT,15,21,33,21,24,32)
  rect(LIGHT,20,5,8,20,1)
  rect(GOLD,22,7,4,17,1);poly(GOLD,19,23,29,23,24,29)
end
local function theme_display(c)
  rect(NAVY,5,7,38,28,4);outline(LIGHT,5,7,38,28,4)
  rect(c,9,11,12,20,2);rect(GOLD,24,11,15,9,2);rect(SOFT,24,23,15,8,2)
  stroke(LIGHT,3,24,35,24,41);stroke(LIGHT,3,15,41,33,41)
end
local function trophy(c)
  stroke(LIGHT,3,14,12,6,12,6,19,10,24,17,24)
  stroke(LIGHT,3,34,12,42,12,42,19,38,24,31,24)
  rect(GOLD,14,8,20,21,5);outline(LIGHT,14,8,20,21,5)
  poly(SOFT,18,12,30,12,24,24)
  stroke(LIGHT,4,24,29,24,37)
  rect(NAVY,13,36,22,7,2);outline(LIGHT,13,36,22,7,2);rect(c,16,38,16,3,1)
end
local RENDER={games=gamepad,pm=portmaster,tools=toolbox,search=search,
  favs=favorites,news=newspaper,downloads=download,esthemes=theme_display,ranking=trophy}

function M.has(id) return RENDER[id]~=nil end
function M.draw(id,x,y,size,color)
  local fn=RENDER[id]
  if not fn then return false end
  local z=(size or 48)/48
  lg.push("all")
  lg.translate(x,y);lg.scale(z,z)
  fn(color or LIGHT)
  lg.pop()
  return true
end
return M
