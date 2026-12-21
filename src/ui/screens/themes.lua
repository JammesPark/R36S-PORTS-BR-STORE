-- =============================================================================
--  Configuracoes > Temas
--  cima/baixo escolhem | A aplica (na hora, sem reiniciar) | B volta
--  So a pre-visualizacao do item selecionado fica carregada na memoria.
-- =============================================================================
local L = require("lib.i18n").L
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local Themes = require("core.themes")
local lg = love.graphics
local function size(th)
  if th.bytes>=1048576 then return string.format("%.1f MB",th.bytes/1048576) end
  return string.format("%.1f KB",th.bytes/1024)
end

local S = {}
-- Themes inherited from the original Lira 0.5.6 base, plus the adapted Wii theme.
local LIRA = {default=true,moonblade=true,neongrid=true,pastel=true,skywarriors=true,wiiblue=true}
local ROW_H = 58
local ROW_STEP, VISIBLE = ROW_H + 6, 6

function S:follow_selection()
  local max_first = math.max(1,#self.items - VISIBLE + 1)
  local first = math.max(1,math.min(max_first,self.first or 1))
  if self.sel < first then first = self.sel end
  if self.sel >= first + VISIBLE then first = self.sel - VISIBLE + 1 end
  self.first = math.max(1,math.min(max_first,first))
end

function S:enter()
  self.shop=nil
  self.revision=(package.loaded["core.theme_store"] or {}).revision or 0
  Themes.scan()
  self.items = {}
  for _, th in ipairs(Themes.list) do self.items[#self.items + 1] = { theme = th } end
  self.items[#self.items + 1] = { download = true }
  self.sel = 1
  for i, it in ipairs(self.items) do
    if it.theme and it.theme.id == Themes.current then self.sel = i end
  end
  self.first = 1
  self:follow_selection()
  self.preview, self.preview_for = nil, nil
end

function S:open_catalog()
  self:release_preview()
  self.shop=require("core.theme_store")
  self.items,self.sel,self.first=self.shop.items,1,1
end

function S:resume()
  if not self.shop then self:enter() end
end

function S:leave() self:release_preview() end

function S:release_preview()
  if self.preview and self.preview.release then self.preview:release() end
  self.preview, self.preview_for = nil, nil
end

--- carrega so a imagem do item selecionado
function S:get_preview(th)
  if not th or not th.preview then return nil end
  if self.preview_for ~= th.id then
    self:release_preview()
    self.preview_for = th.id
    local ok, img = pcall(lg.newImage, th.preview)
    if ok then self.preview = img; img:setFilter("linear", "linear") end
  end
  return self.preview
end

function S:update()
  local shop=package.loaded["core.theme_store"]
  if not self.shop and shop and shop.revision~=self.revision then
    local old=self.items[self.sel]
    self:enter()
    for i,it in ipairs(self.items) do
      if (old.download and it.download) or (old.theme and it.theme and old.theme.id==it.theme.id) then self.sel=i end
    end
    self:follow_selection()
  end
end

function S:draw()
  local cur = Themes.by_id and Themes.by_id[Themes.current]
  local shop=self.shop
  G.header(shop and L("Baixar Temas") or L("Temas"),shop and (self.sel.." / "..#self.items) or (L("Atual: ") .. (cur and L(cur.name) or "Rebel Edition")))
  -- lista
  local lx, ly, lw = 12, 50, 246
  self:follow_selection()
  G.clip(lx,ly,lw,390)
  for i = self.first, math.min(#self.items,self.first + VISIBLE - 1) do
    local it = self.items[i]
    local y = ly + (i - self.first) * ROW_STEP
    local on = i == self.sel
    G.panel(lx, y, lw, ROW_H, { bg = on and T.c.bg3 or T.c.bg1, border = on and T.c.accent or T.c.line, lw = on and 2 or 1 })
    if on then G.rect(lx, y + 8, 4, ROW_H - 16, T.c.accent, 2) end
    if it.theme then
      local th = it.theme
      -- amostra das cores do proprio tema
      local sx = lx + 14
      for k, key in ipairs({ "bg0", "bg1", "accent", "accent2" }) do
        local c = th.colors[key]
        lg.setColor(c[1], c[2], c[3], 1)
        lg.rectangle("fill", sx + (k - 1) * 9, y + 14, 8, 30)
      end
      G.text_fit(T.f.bodyb, U.upper(th.name), lx + 56, y + 9, lw - 70, on and T.c.text or T.c.dim)
      local sub = th.builtin and L("Incluso no app") or L("Instalado")
      if shop then
        if not Themes.by_id[th.id] then sub=size(th) end
        if shop.job and shop.job.th==th then sub=L("Baixando...") end
      end
      if th.version ~= "" then sub = sub .. "  •  v" .. th.version end
      local tagw = th.id == Themes.current and (T.f.pix8:getWidth(L("EM USO")) + 12) or 0
      G.text_fit(T.f.small, sub, lx + 56, y + 31, lw - 66 - (tagw > 0 and tagw + 8 or 0), T.c.faint)
      if tagw > 0 then G.tag(L("EM USO"), lx + lw - tagw - 6, y + 32, T.c.green, T.c.bg0, T.f.pix8) end
    else
      G.text_fit(T.f.bodyb, L("Baixar Temas"), lx + 16, y + 9, lw - 28, on and T.c.text or T.c.dim)
      G.text_fit(T.f.small, L("Ver catálogo"), lx + 16, y + 31, lw - 28, T.c.faint)
    end
  end

  G.unclip()
  if #self.items > VISIBLE then
    local h = VISIBLE * ROW_STEP - 6
    local thumb = math.max(20, h * VISIBLE / #self.items)
    local offset = (h-thumb)*(self.first-1)/(#self.items-VISIBLE)
    G.rect(263,ly,6,h,T.c.bg3,3)
    G.rect(263,ly+offset,6,thumb,T.c.accent,3)
  end

  -- pre-visualizacao e descricao
  local px, py, pw, ph = 274, 50, T.W - 286, 390
  G.panel(px, py, pw, ph, { bg = T.c.bg1 })
  local it = self.items[self.sel]
  if it and it.theme then
    local th = it.theme
    local img = self:get_preview(th)
    local iw, ih = pw - 24, math.floor((pw - 24) * 3 / 4)
    if shop then
      G.rect(px+12,py+12,iw,ih,T.c.bg0,5)
      local left=px+26
      G.text_fit(T.f.h3,L(th.name),left,py+30,iw-28,T.c.text)
      G.text_fit(T.f.small,"v"..th.version.."   /   "..size(th),left,py+66,iw-28,T.c.dim)
      for i,key in ipairs({"bg0","bg1","accent","accent2"}) do
        G.rect(left+(i-1)*75,py+105,70,52,th.colors[key],6)
        G.frame(left+(i-1)*75,py+105,70,52,T.c.line,6)
      end
      local status=Themes.by_id[th.id] and L("Instalado") or L("Baixar e instalar")
      if shop.job then
        status=L("Baixando...").." "..shop.job.th.name
        G.rect(left,py+218,iw-28,5,T.c.line,2)
        G.rect(left,py+218,math.max(2,(iw-28)*shop.job.done/shop.job.th.bytes),5,T.c.accent,2)
      elseif shop.last and shop.last.id==th.id and Themes.current~=th.id then status=shop.last.msg
      elseif Themes.current==th.id then status=L("TEMA EM USO") end
      G.text_fit(T.f.bodyb,status,left,py+182,iw-28,T.c.accent)
    elseif img then
      lg.setColor(1, 1, 1, 1)
      lg.draw(img, px + 12, py + 12, 0, iw / img:getWidth(), ih / img:getHeight())
      G.frame(px + 12, py + 12, iw, ih, T.c.line, 0)
    else
      G.rect(px + 12, py + 12, iw, ih, T.c.bg0, 4)
      G.text(T.f.small, L("Sem pré-visualização"), px + 12, py + 12 + ih / 2 - 6, T.c.faint, "center", iw)
    end
    local y = py + 24 + ih
    G.text_fit(T.f.h3,shop and L("Temas opcionais") or L(th.name),px+14,y,pw-28,T.c.text)
    y = y + 24
    if LIRA[th.id] then
      G.text_fit(T.f.small, "Lag do Lira (0.5.6)", px+14,y,pw-28,T.c.accent)
      y = y + 16
    end
    -- descricao: com texto maior, diminui ou e encurtada para nao invadir "TEMA EM USO"
    local df, dl, dlh = G.fit_lines(T.f.small, L(th.description), pw - 28, py + ph - 28 - y, true)
    dlh = G.step(df, 15)
    for _, l in ipairs(dl) do
      G.text(df, l, px + 14, y, T.c.dim)
      y = y + dlh
    end
    if th.id == Themes.current then
      G.text(T.f.pix8, L("TEMA EM USO"), px + 14, py + ph - 22, T.c.green)
    end
  elseif it then
    G.text(T.f.pix16, L("Baixar Temas"), px, py + 110, T.c.accent2, "center", pw)
    local msg = L("Escolha um dos 13 temas e pressione A para baixar.")
    G.text(T.f.body, msg, px + 20, py + 150, T.c.dim, "center", pw - 40)
  end
  local hints = { { "dpad", L("Escolher") } }
  if shop and not shop.job and it and not Themes.by_id[it.theme.id] then hints[#hints+1]={"a",L("Baixar")}
  elseif it and it.theme and it.theme.id ~= Themes.current and not (shop and shop.job) then hints[#hints + 1] = { "a", L("Aplicar tema") }
  elseif it and it.download then hints[#hints + 1] = { "a", L("Ver catálogo") } end
  if #self.items > VISIBLE then hints[#hints + 1] = { "l1/r1", L("Página") } end
  hints[#hints + 1] = { "b", L("Voltar") }
  G.hints(hints)
end

function S:action(act)
  local n = #self.items
  if act == "up" then self.sel = (self.sel - 2) % n + 1
  elseif act == "down" then self.sel = self.sel % n + 1
  elseif act == "l1" then self.sel = math.max(1,self.sel-VISIBLE)
  elseif act == "r1" then self.sel = math.min(n,self.sel+VISIBLE)
  elseif act == "b" then
    if self.shop then
      self:enter()
      self.sel=#self.items
    else App.pop();return end
  elseif act == "a" then
    local it = self.items[self.sel]
    if self.shop and self.shop.job then return end
    if self.shop and not Themes.by_id[it.theme.id] then
      if not self.shop.start(it.theme) then App.toast(L("Não foi possível instalar o tema."),"error") end
    elseif it.theme then
      if it.theme.id == Themes.current then App.toast(L("Este tema já está em uso."), "info"); return end
      local ok, why = Themes.apply(it.theme.id, true)
      if ok then App.toast(it.theme.name .. L(" aplicado."), "ok")
      else App.toast(L("Não foi possível aplicar o tema: ") .. tostring(why), "error") end
    else
      self:open_catalog()
    end
  end
  self:follow_selection()
end

return S
