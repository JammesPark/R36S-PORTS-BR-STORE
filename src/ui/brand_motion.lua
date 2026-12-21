-- Movimento leve apenas dentro da tela do console da logo de abertura.
-- Coordenadas lógicas relativas ao asset 440×164 (medidas da imagem aprovada).
local M = { W=440, H=164, screen={x=18,y=16,w=78,h=56} }
function M.phase(t)
  return (math.max(0, tonumber(t) or 0) % 1.8) / 1.8
end
function M.rect(x,y)
  local r=M.screen
  return math.floor(x)+r.x,math.floor(y)+r.y,r.w,r.h
end
function M.draw(x,y,t)
  local G=require("ui.gfx")
  local lg=love.graphics
  local x0,y0,w,h=M.rect(x,y)
  local phase=M.phase(t)
  -- Uma onda de luz atravessa diagonalmente o LCD, sem cobrir a carcaça.
  local dx=(w+h+26)*phase-h-13
  G.clip(x0,y0,w,h)
  for i=-8,8 do
    local a=0.24*(1-math.abs(i)/9)
    local x1=x0+dx+i*1.5
    lg.setColor(0.13,0.84,1,a)
    lg.polygon("fill",x1,y0,x1+1.8,y0,x1-h*0.35+1.8,y0+h,x1-h*0.35,y0+h)
  end
  -- Brilho ambiente suave; sem flash e sem atraso artificial no boot.
  lg.setColor(0.07,0.42,0.77,0.025+0.035*(1+math.sin(phase*2*math.pi))/2)
  lg.rectangle("fill",x0,y0,w,h)
  G.unclip()
  lg.setColor(1,1,1,1)
end
return M
