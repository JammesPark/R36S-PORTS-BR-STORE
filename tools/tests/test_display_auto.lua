-- Teste sem runtime gráfico: LÖVE/SDL2 e formatos de painel simulados.
package.path = "game/?.lua;game/?/init.lua;" .. package.path
local D = require("core.display")
local w, h = 640, 480
local graphics = {getDimensions=function() return w,h end}
local window = {
  getMode=function() return 800,480 end,
  getDesktopDimensions=function() return 1024,600 end,
}
local function near(a, b) assert(math.abs(a-b) < 0.000001, tostring(a).." ~= "..tostring(b)) end
local function sample(pw, ph, s, ox, oy, canvas)
  w,h=pw,ph
  D.detect(graphics, window)
  assert(D.width==pw and D.height==ph and D.label()==pw.."x"..ph)
  assert(D.source=="love.graphics" and D.detected)
  near(D.scale,s)
  assert(D.x==ox and D.y==oy,"viewport incorreto para "..D.label())
  assert(D.needs_canvas()==canvas)
  local x,y = D.to_logical(ox+s*320,oy+s*240)
  near(x,320);near(y,240)
  assert(D.to_logical(-1,-1)==nil,"nao clicar fora da tela")
end
sample(640,480,1,0,0,false)       -- R36S original
sample(720,720,1.125,0,90,true)   -- quadrada, sem esticar
sample(1280,720,1.5,160,0,true)   -- widescreen, sem cortar
sample(800,480,1,80,0,true)       -- barras laterais
sample(1024,600,1.25,112,0,true) -- escala fracionaria
assert(D.to_logical(20,300)==nil, "barras nao devem ativar botao")
-- Redimensionamento em tempo real nao consulta modo antigo.
D.detect(graphics,window,480,640)
near(D.scale,0.75)
assert(D.x==0 and D.y==140 and D.source=="resize")
-- Se a GPU ainda nao informa dimensoes, tentar modo SDL, depois desktop.
D.detect({getDimensions=function()return 0,0 end},window)
assert(D.label()=="800x480" and D.source=="love.window")
D.detect({}, {getDesktopDimensions=function()return 1024,600 end})
assert(D.label()=="1024x600" and D.source=="desktop")
D.detect({}, {})
assert(D.label()=="640x480" and D.source=="fallback" and not D.detected)
D.detect({getDimensions=function()error("SDL not ready")end}, {})
assert(D.label()=="640x480" and D.source=="fallback")
-- Garante a ligacao com o fluxo real de inicializacao e a tela de diagnostico.
local f=assert(io.open("game/main.lua","rb"));local main=f:read("*a");f:close()
for _,s in ipairs({"local Display = require(\"core.display\")",
 "function App.configure_display(width, height)", "function love.resize(w, h)",
 "local sc, ox, oy = Display.scale, Display.x, Display.y",
 "if real_w ~= Display.width or real_h ~= Display.height then"}) do
  assert(main:find(s,1,true),"integracao ausente: "..s)
end
print("Deteccao automatica 640x480, 720x720, 1280x720, 800x480 e fallback: OK")
