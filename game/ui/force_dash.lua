-- Force Nexus Jedi/Sith (640x480): porta os conceitos HTML V4 ao LÖVE.
-- Os dados do carrossel, ranking e botoes sao reais, nunca mockados.
local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local U=require("lib.util")
local C=require("config")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local Stats=require("core.download_stats")
local Icons=require("ui.icons")
local lg=love.graphics
local M={}
local LINKS={
  {id="installed",label=L("Meus Ports"),icon="set_myports"},
  {id="favorites",label=L("Favoritos"),icon="set_favorites"},
  {id="downloads",label=L("Downloads"),icon="download"},
}
local TILES={
  {id="store",label=L("Central de Conteúdo"),icon="set_store"},
  {id="library",label=L("Biblioteca"),icon="games"},
  {id="categories",label=L("Categorias"),icon="set_grid"},
  {id="settings",label=L("Configurações"),icon="settings"},
  {id="about",label=L("Sobre"),icon="set_about"},
  {id="exit",label=C.OS_MODE and L("Energia") or L("Sair"),icon="set_exit"},
}
local function recent_ports()
  local out,seen={},{}
  local function add(id)
    local p=Catalog.by_id[id]
    if p and not p.builtin and not seen[id] then
      seen[id]=true;out[#out+1]=p
    end
  end
  for id in (require("core.prefs").get("recent_ports") or ""):gmatch("[^,]+") do add(id) end
  local data=require("core.manifest").data or {}
  local installed={}
  for id,rec in pairs(data) do installed[#installed+1]={id=id,date=rec.date or ""} end
  table.sort(installed,function(a,b)return a.date>b.date end)
  for _,rec in ipairs(installed) do add(rec.id) end
  if #out==0 then
    -- Primeira abertura: lista ports reais do catalogo, nao nomes ficticios.
    for _,p in ipairs(Catalog.ports) do if p.section=="games" then add(p.id) end end
  end
  return out
end
local function cover(p,x,y,w,h)
  G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
end
local function panel(x,y,w,h,selected)
  G.rect(x+2,y+3,w,h,T.c.shadow,8)
  G.rect(x,y,w,h,selected and T.c.bg3 or T.c.bg1,8,.98)
  G.frame(x,y,w,h,selected and (T.style.focus or T.c.accent) or T.c.line,8,selected and 2 or 1)
end
function M.update(S,self,dt)
  if self.dash_dirty or not self.fn_recent then
    self.fn_recent=recent_ports()
    self.fn_i=math.min(self.fn_i or 1,math.max(1,#self.fn_recent))
    self.dash_dirty=false
  end
  local source=Catalog.catalog_source()
  if self.fn_source~=source then
    self.fn_source=source
    Stats.refresh_top(source)
  end
  self.fn_zone=self.fn_zone or "hero"
  self.fn_link=self.fn_link or 1
  self.fn_tile=self.fn_tile or 1
  self.fn_top=self.fn_top or 1
end
local function draw_head(S,self)
  G.rect(8,6,624,42,T.c.bg1,6,.95)
  G.frame(8,6,624,42,T.c.line,6)
  local width=G.logo(16,10,"header")
  local th=require("core.themes").by_id[require("core.themes").current]
  local label=th and th.name or "Force Nexus"
  G.text_fit(T.f.bodyb,label,20+width,13,222,T.c.text)
  G.text(T.f.pix8,C.VERSION,20+width,31,T.c.faint)
  local bw=S.draw_battery(self,17,T.W-19)
  local wx=T.W-19-bw-27
  local _,wc,off=S.wifi_state()
  S.wifi_icon(wx,16,wc,off)
  local clk=require("core.clock").time()
  G.text(T.f.small,clk,wx-63,20,T.c.text)
end
local function draw_left(S,self)
  local x,y,w,h=14,55,183,383
  panel(x,y,w,h,self.fn_zone=="recent")
  G.text(T.f.pix8,L("PORTS RECENTES"),x+12,y+13,T.c.accent)
  local arr=self.fn_recent or {}
  local p=arr[self.fn_i or 1]
  if p then
    local cx=x+43
    cover(p,cx,y+37,98,131)
    if self.fn_zone=="recent" then G.frame(cx-2,y+35,102,135,T.c.accent,5,2) end
    G.text_fit(T.f.bodyb,p.name,x+10,y+177,w-20,T.c.text)
    G.text_fit(T.f.small,p.category or "",x+10,y+197,w-20,T.c.dim)
  else
    G.text(T.f.small,L("Nenhum port recente"),x+14,y+120,T.c.dim,"center",w-28)
  end
  G.text(T.f.bodyb,"<",x+15,y+116,T.c.accent)
  G.text(T.f.bodyb,">",x+w-28,y+116,T.c.accent)
  local frac=(self.fn_i or 1).."/"..math.max(1,#arr)
  G.text(T.f.small,frac,x+10,y+221,T.c.faint,"center",w-20)
  G.text(T.f.pix8,L("ATALHOS"),x+12,y+249,T.c.accent2)
  for i,it in ipairs(LINKS) do
    local yy=y+272+(i-1)*30
    local on=self.fn_zone=="links" and self.fn_link==i
    if on then G.rect(x+6,yy-4,w-12,27,T.c.bg3,4);G.frame(x+6,yy-4,w-12,27,T.c.accent,4) end
    Icons.draw(it.icon,x+15,yy,on and T.c.accent or T.c.dim,19/24)
    G.text_fit(T.f.bodyb,it.label,x+43,yy-1,w-50,on and T.c.text or T.c.dim)
  end
end
local function hero(self)
  local f=self.featured and self.featured[self.feat_i]
  if f then return f end
  return self.fn_recent and self.fn_recent[1] or nil
end
local function draw_hero(S,self)
  local x,y,w,h=210,81,416,126
  local selected=self.fn_zone=="hero"
  panel(x,y,w,h,selected)
  local p=hero(self)
  G.text_fit(T.f.pix8,L("EM DESTAQUE"),x+136,y+13,w-150,T.c.accent)
  if not p then
    G.text_fit(T.f.bodyb,L("Escolha um jogo no catálogo"),x+24,y+59,w-48,T.c.text)
    return
  end
  G.clip(x+7,y+7,113,h-14)
  cover(p,x+7,y+7,113,151)
  G.unclip()
  G.text_fit(T.f.h3,p.name,x+136,y+35,w-152,T.c.text)
  G.text_fit(T.f.small,p.category or "",x+136,y+65,w-152,T.c.dim)
  G.text_fit(T.f.small,L("A  •  Ver detalhes"),x+136,y+93,w-152,T.c.accent2)
end
local function draw_top(self)
  local x,y,w,h=210,215,416,119
  panel(x,y,w,h,self.fn_zone=="top")
  G.text(T.f.pix8,L("TOP 5 DOWNLOADS"),x+12,y+10,T.c.accent)
  local list=Stats.get_top(Catalog.catalog_source()) or {}
  if #list==0 then
    G.text(T.f.body,L("Nenhum download confirmado ainda"),x+20,y+65,T.c.dim)
    return
  end
  for i=1,math.min(5,#list) do
    local item=list[i]
    local p=item and Catalog.by_id[item.port_id]
    local cx=x+12+(i-1)*80
    if p then
      cover(p,cx,y+28,55,65)
    else
      G.rect(cx,y+28,55,65,T.c.bg2,4)
      G.text(T.f.small,tostring(i),cx,y+43,T.c.faint,"center",55)
    end
    local selected=self.fn_zone=="top" and self.fn_top==i
    if selected then G.frame(cx-2,y+26,59,69,T.c.accent,4,2) end
    local total=tostring(item.downloads or 0)
    G.text(T.f.pix8,tostring(i)..". "..total,cx+2,y+98,selected and T.c.accent or T.c.dim)
  end
end
local function draw_tiles(self)
  local x,y,w,h,gap=210,342,133,43,8
  for i,it in ipairs(TILES) do
    local col=(i-1)%3
    local row=math.floor((i-1)/3)
    local xx=x+col*(w+gap)
    local yy=y+row*(h+gap)
    local selected=self.fn_zone=="tiles" and self.fn_tile==i
    panel(xx,yy,w,h,selected)
    Icons.draw(it.icon,xx+10,yy+11,selected and T.c.accent or T.c.dim,20/24)
    G.text_fit(T.f.small,it.label,xx+37,yy+14,w-44,selected and T.c.text or T.c.dim)
  end
end
function M.draw(S,self)
  M.update(S,self,0)
  draw_head(S,self)
  draw_left(S,self)
  G.text(T.f.h2,L("INÍCIO"),210,54,T.c.text)
  draw_hero(S,self)
  draw_top(self)
  draw_tiles(self)
  local hints={{"dpad",L("Navegar")},{"a",L("Selecionar")},{"b",L("Sair")},{"y",L("Pesquisar")}}
  if require("core.updnotice").pending() then hints[#hints+1]={"select",L("Atualizar")} end
  G.hints(hints)
end
function M.action(S,self,act)
  M.update(S,self,0)
  local z=self.fn_zone
  if act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit()
    else S.exit_dialog() end
    return
  elseif act=="select" and require("core.updnotice").pending() then App.push("update");return
  elseif act=="y" then App.push("search");return
  elseif act=="l1" or act=="r1" then
    if z=="recent" then
      local n=#(self.fn_recent or {})
      if n>0 then self.fn_i=(self.fn_i-1+(act=="r1" and 1 or -1))%n+1 end
    else S.feat_go(self,act=="r1" and 1 or -1,true) end
    return
  end
  if act=="a" then
    if z=="hero" then
      local p=hero(self)
      if p then App.push("details",{port=p}) else S.open("store") end
    elseif z=="recent" then
      local p=(self.fn_recent or {})[self.fn_i]
      if p then App.push("details",{port=p}) else S.open("store") end
    elseif z=="links" then S.open(LINKS[self.fn_link].id)
    elseif z=="tiles" then S.open(TILES[self.fn_tile].id)
    elseif z=="top" then
      local item=(Stats.get_top(Catalog.catalog_source()) or {})[self.fn_top]
      local p=item and Catalog.by_id[item.port_id]
      if p then App.push("details",{port=p}) else S.open("store") end
    end
    return
  end
  if z=="hero" then
    if act=="down" then self.fn_zone="top"
    elseif act=="left" then self.fn_zone="recent"
    end
  elseif z=="recent" then
    local n=#(self.fn_recent or {})
    if act=="up" and n>0 then self.fn_i=(self.fn_i-2)%n+1
    elseif act=="down" and n>0 then self.fn_i=self.fn_i%n+1
    elseif act=="right" then self.fn_zone="hero"
    elseif act=="left" then self.fn_zone="links"
    end
  elseif z=="links" then
    if act=="up" then self.fn_link=math.max(1,self.fn_link-1)
    elseif act=="down" then self.fn_link=math.min(#LINKS,self.fn_link+1)
    elseif act=="right" then self.fn_zone="tiles"
    elseif act=="left" then self.fn_zone="recent" end
  elseif z=="top" then
    local n=math.min(5,#(Stats.get_top(Catalog.catalog_source()) or {}))
    if act=="left" then
      if self.fn_top>1 then self.fn_top=self.fn_top-1 else self.fn_zone="recent" end
    elseif act=="right" then self.fn_top=math.min(math.max(1,n),self.fn_top+1)
    elseif act=="up" then self.fn_zone="hero"
    elseif act=="down" then self.fn_zone="tiles";self.fn_tile=math.min(6,self.fn_top) end
  elseif z=="tiles" then
    local i=self.fn_tile
    local col=(i-1)%3
    local row=math.floor((i-1)/3)
    if act=="left" then
      if col>0 then self.fn_tile=i-1 else self.fn_zone="links" end
    elseif act=="right" and col<2 then self.fn_tile=i+1
    elseif act=="up" then
      if row==1 then self.fn_tile=i-3 else self.fn_zone="top";self.fn_top=math.min(5,col+1) end
    elseif act=="down" and row==0 then self.fn_tile=i+3 end
  end
end
return M
