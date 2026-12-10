-- Ranking Force Nexus: capas reais no Top 5 da Central de Conteudo.
-- Renderizado somente sob themes Jedi/Sith; demais temas mantem a tela anterior.
local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local M={}
local Page=require("core.ranking_page")
local function source_port(row,catalog)
  if type(row)~="table" or row.catalog~=catalog then return nil end
  return Catalog.by_id[row.port_id]
end
local function paint_cover(p,x,y,w,h)
  if p then
    G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
  else
    G.rect(x,y,w,h,T.c.bg2,6)
    G.frame(x,y,w,h,T.c.line,6,1)
    G.text(T.f.pix16,"?",x,y+h/2-9,T.c.dim,"center",w)
  end
end
function M.draw(self,list,catalog)
  G.header(L("Central de Conteúdo"),L("Ranking"))
  G.text_fit(T.f.h3,L("TOP DOWNLOADS"),14,46,335,T.c.text)
  G.text_fit(T.f.small,tostring(self.sel).."/"..tostring(#list).."  •  "..L("Ranking"),374,51,247,T.c.dim)
  local left={x=14,y=74,w=207,h=353}
  local right={x=230,y=74,w=396,h=353}
  G.panel(left.x,left.y,left.w,left.h,{bg=T.c.bg1,border=T.c.line})
  G.panel(right.x,right.y,right.w,right.h,{bg=T.c.bg1,border=T.c.line})
  local current=list[self.sel]
  local cp=source_port(current,catalog)
  paint_cover(cp,24,84,187,229)
  G.text_fit(T.f.small,L("CAPA SELECIONADA"),24,318,187,T.c.accent2)
  G.text_fit(T.f.bodyb,cp and cp.name or (current and current.port_id or L("Desconhecido")),
    24,339,186,T.c.text)
  if cp and cp.category then G.text_fit(T.f.small,cp.category,24,364,186,T.c.dim) end
  if current then
    local total=math.max(0,math.floor(tonumber(current.downloads) or 0))
    G.text_fit(T.f.small,tostring(total).." "..L("downloads"),24,399,186,T.c.accent)
  end
  local first=Page.first(self.sel,#list)
  for i=first,math.min(first+Page.VISIBLE-1,#list) do
    local item=list[i]
    if item.catalog==catalog then
      local p=source_port(item,catalog)
      local x,y,w,h=240,90+(i-first)*62,376,56
      local on=i==self.sel
      G.rect(x,y,w,h,on and T.c.bg3 or T.c.bg2,7)
      G.frame(x,y,w,h,on and T.c.accent or T.c.line,7,on and 2 or 1)
      G.text(T.f.pix16,string.format("%02d",i),246,y+17,on and T.c.accent2 or T.c.dim)
      paint_cover(p,284,y+5,45,46)
      G.text_fit(T.f.bodyb,p and p.name or item.port_id,338,y+7,174,T.c.text)
      if p and p.category then G.text_fit(T.f.small,p.category,338,y+31,154,T.c.dim) end
      local total=math.max(0,math.floor(tonumber(item.downloads) or 0))
      G.text_fit(T.f.small,tostring(total).."↓",540,y+18,68,on and T.c.green or T.c.dim)
    end
  end
  G.text_fit(T.f.small,L("Selecione um jogo para ver detalhes"),240,405,376,T.c.dim)
end
return M
