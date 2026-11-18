-- Avaliar port: tela independente, funciona com todos os temas.
local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local Catalog=require("core.catalog")
local Ratings=require("core.ratings")
local S={}
S.fixed_text=true
function S:enter(p)
 self.port=p.port;self.source=Catalog.catalog_source()
 self.sel=Ratings.get(self.port,self.source)=="down" and 2 or 1
end
local function thumb(x,y,down,c)
 -- Silhueta via retangulos: evita falta do emoji no font e artefatos GPU.
 if down then
  G.rect(x+14,y+18,8,17,c,3);G.rect(x+10,y+7,25,18,c,5);G.rect(x+2,y+8,8,17,c,3)
 else
  G.rect(x+14,y+7,8,17,c,3);G.rect(x+10,y+16,25,18,c,5);G.rect(x+2,y+17,8,17,c,3)
 end
end
function S:draw()
 local p=self.port or {}
 G.header(L("Avaliar port"))
 G.panel(16,65,608,352,{bg=T.c.bg1})
 G.text_fit(T.f.h2,p.name or "",36,86,568,T.c.text)
 G.text(T.f.body,L("Qual sua avaliacao deste port?"),36,132,T.c.dim)
 local vote=Ratings.get(self.port,self.source)
 local titles={L("GOSTEI"),L("NAO GOSTEI")}
 for i=1,2 do
  local x,y,w,h=36+(i-1)*286,178,268,122
  local on=self.sel==i
  local c=i==1 and T.c.green or T.c.red
  G.rect(x,y,w,h,on and T.c.bg3 or T.c.bg2,11)
  G.frame(x,y,w,h,on and c or T.c.line,11,on and 3 or 1)
  thumb(x+21,y+35,i==2,c)
  G.text_fit(T.f.h3,titles[i],x+76,y+43,w-94,on and T.c.text or T.c.dim)
  if vote==(i==1 and "up" or "down") then G.text(T.f.small,L("SEU VOTO"),x+76,y+79,c) end
 end
 G.text(T.f.small,L("Um voto por port, neste console. Pode mudar ou remover."),36,327,T.c.dim)
 G.text(T.f.small,L("Contagem publica ainda nao ativada."),36,349,T.c.faint)
 G.hints({{"dpad",L("Escolher")},{"a",L("Confirmar")},{"x",L("Remover")},{"b",L("Voltar")}})
end
function S:action(a)
 if a=="left" or a=="up" then self.sel=1
 elseif a=="right" or a=="down" then self.sel=2
 elseif a=="b" then App.pop()
 elseif a=="a" or a=="x" then
  local v=a=="x" and nil or (self.sel==1 and "up" or "down")
  local ok,current=Ratings.set(self.port,v,self.source)
  if not ok then App.toast(L("Erro ao salvar avaliacao."),"warn");return end
  App.toast(current and L("Avaliacao salva.") or L("Avaliacao removida."),"info")
 end
end
return S
