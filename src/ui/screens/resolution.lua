-- =============================================================================
--  RESOLUCAO DA TELA (Configuracoes > Aparencia e personalizacao)
--  A testa a resolucao escolhida. Se o sistema recusar, a anterior volta na
--  hora. Se aceitar, o usuario tem 15 s para confirmar (A); sem confirmacao
--  (tela preta ou imagem errada), a resolucao anterior volta sozinha.
--  p.first: primeiro acesso com a tela nao reconhecida (escolha obrigatoria)
-- =============================================================================
local T = require("ui.theme")
local G = require("ui.gfx")
local I18N = require("lib.i18n")
local Prefs = require("core.prefs")
local D = require("core.display")
local L = I18N.L

local S = {}

-- teste automatico do primeiro acesso terminou (mantida ou recusada): segue
local function finish_auto(self)
  if self.p and self.p.done then self.p.done() end
end
local CONFIRM_SECS = 15
local ROW_H, VISIBLE = 32, 6

function S:enter(p)
  self.p = p or {}
  self.first = self.p.first and true or false
  self.confirm = nil
  self.rotation_confirm=nil
  D.detect()
  self.items = {}
  if D.detected then
    self.items[#self.items + 1] = { key = "auto", w = nil,
      label = L("Automática"), sub = D.key(D.detected.w, D.detected.h) }
  end
  local list, seen = {}, {}
  for _, r in ipairs(D.LIST) do list[#list + 1] = { r[1], r[2] } end
  local dv = D.device
  if dv and dv.w then list[#list + 1] = { dv.w, dv.h } end   -- tela do console, se nao estiver na lista
  table.sort(list, function(a, b) return a[1] * a[2] < b[1] * b[2] or (a[1] * a[2] == b[1] * b[2] and a[1] < b[1]) end)
  for _, r in ipairs(list) do
    local k = D.key(r[1], r[2])
    if not seen[k] then
      seen[k] = true
      self.items[#self.items + 1] = { key = k, w = r[1], h = r[2], label = k }
    end
  end
  self.sel, self.top = 1, 1
  local saved = D.saved() or "auto"
  local cw, ch = D.current()
  for i, it in ipairs(self.items) do
    if it.key == saved or (saved == "auto" and not D.detected and it.w == cw and it.h == ch) then self.sel = i end
  end
  self:scroll()
  -- primeiro acesso com console reconhecido: ja testa a tela do console
  self.auto = self.p.auto_try
  if self.auto then
    for i, it in ipairs(self.items) do
      if it.key == self.auto then self.sel = i; self:scroll(); self:try(it); break end
    end
    if self.auto and not self.confirm then self.auto = nil; finish_auto(self) end
  end
end

function S:scroll()
  if self.sel < self.top then self.top = self.sel end
  if self.sel > self.top + VISIBLE - 1 then self.top = self.sel - VISIBLE + 1 end
end

local function finish(self)
  if self.first and self.p.done then self.p.done() elseif not self.first then App.pop() end
end

--- volta para a resolucao que estava antes do teste
function S:revert(msg)
  local old = self.confirm and self.confirm.old or (D.saved() or "auto")
  self.confirm = nil
  Prefs.set("resolution_try", nil)
  D.apply_key(old)
  App.toast(I18N.tr(msg or L("Resolução anterior restaurada.")), "warn")
  if self.auto then self.auto = nil; finish_auto(self) end
end

function S:keep()
  local k = self.confirm.key
  self.confirm = nil
  Prefs.set("resolution", k)
  Prefs.set("resolution_try", nil)
  App.toast(I18N.tr(L("Resolução salva.")), "ok")
  if self.auto then self.auto = nil; finish_auto(self); return end
  if self.first then finish(self) end
end

function S:try(it)
  local cw, ch = D.current()
  local saved = D.saved()
  if it.key == (saved or "") or (it.w and it.w == cw and it.h == ch and not self.first) then
    Prefs.set("resolution", it.key)
    App.toast(I18N.tr(L("Essa resolução já está em uso.")), "ok")
    if self.first then finish(self) end
    return
  end
  local old = saved or "auto"
  Prefs.set("resolution_try", it.key)
  if not D.apply(it.w, it.h) then
    self.confirm = { old = old }
    self:revert(L("Essa resolução não é compatível com o console. A anterior foi mantida."))
    return
  end
  self.confirm = { key = it.key, old = old, t0 = App.t }
end

function S:update()
  if self.rotation_confirm and App.t-self.rotation_confirm.t0>=CONFIRM_SECS then self:finish_rotation(false) end
  if self.confirm and self.confirm.t0 and App.t - self.confirm.t0 >= CONFIRM_SECS then
    self:revert(L("Sem confirmação: a resolução anterior voltou."))
  end
end

function S:finish_rotation(keep)
  if not self.rotation_confirm then return end
  if keep then Prefs.set("orientation",D.orientation_try) end
  D.orientation_try=nil
  self.rotation_confirm=nil
  D.refresh_canvas()
end
function S:try_rotation()
  local current=D.orientation()
  local nextmode=({auto="normal",normal="cw",cw="ccw",ccw="auto"})[current] or "auto"
  D.orientation_try=nextmode
  self.rotation_confirm={t0=App.t}
  D.refresh_canvas()
end

function S:draw()
  G.header(L("Resolução da tela"), self.first and L("Primeiro acesso") or L("Aparência"))
  local cw, ch = D.current()
  local y = 52
  if not D.detected then
    G.rect(14, y, T.W - 28, 46, T.c.bg3, 8)
    G.frame(14, y, T.W - 28, 46, T.c.yellow or T.c.accent, 8, 2)
    local lines = G.wrap(T.f.small, I18N.tr(L("Não foi possível reconhecer as dimensões da tela. Por isso, é necessário escolher uma resolução.")), T.W - 52)
    for i = 1, math.min(2, #lines) do G.text(T.f.small, lines[i], 26, y + 6 + (i - 1) * 17, T.c.text) end
    y = y + 54
  else
    G.text_fit(T.f.small, I18N.tr(L("Tela reconhecida: ")) .. D.key(D.detected.w, D.detected.h), 16, y, T.W - 32, T.c.text)
    y = y + 18
  end
  local dv = D.device
  if dv and dv.name then
    local txt = I18N.tr(L("Console reconhecido: ")) .. dv.name .. "  •  " .. I18N.tr(L("tela de ")) .. D.key(dv.w, dv.h)
    G.text_fit(T.f.small, txt, 16, y, T.W - 32, T.c.text)
    y = y + 18
  end
  G.text_fit(T.f.small, I18N.tr(L("Em uso agora: ")) .. D.key(cw, ch) ..
    "   •   "..I18N.tr(L("Orientação: "))..I18N.tr(({auto=L("Automática"),normal=L("Normal"),cw="90°",ccw="270°"})[D.orientation()] or L("Automática")), 16, y, T.W - 32, T.c.faint)
  y = y + 24

  local saved = D.saved()
  for i = self.top, math.min(#self.items, self.top + VISIBLE - 1) do
    local it = self.items[i]
    local ry = y + (i - self.top) * ROW_H
    local on = i == self.sel
    G.rect(14, ry, T.W - 28, ROW_H - 4, on and T.c.bg3 or T.c.bg1, 8)
    if on then G.frame(14, ry, T.W - 28, ROW_H - 4, T.c.accent, 8, 2) end
    local label = I18N.tr(it.label) .. (it.sub and ("  (" .. it.sub .. ")") or "")
    G.text_fit(T.f.bodyb, label, 26, ry + 5, T.W - 260, T.c.text)
    local tx = T.W - 24
    local function tag(txt, bg)
      local tw = T.f.pix8:getWidth(txt) + 12
      tx = tx - tw
      G.tag(txt, tx, ry + 8, bg, T.c.bg0, T.f.pix8)
      tx = tx - 6
    end
    local chosen = (saved == it.key) or (saved == nil and it.key == "auto")
    if chosen then tag(I18N.tr(L("ESCOLHIDA")), T.c.green) end
    if D.device and D.device.w and it.w == D.device.w and it.h == D.device.h then
      tag(I18N.tr(L("DO CONSOLE")), T.c.accent2 or T.c.accent)
    elseif D.detected and it.w == D.detected.w and it.h == D.detected.h then
      tag(I18N.tr(L("RECONHECIDA")), T.c.accent2 or T.c.accent)
    end
  end
  if #self.items > VISIBLE then
    local bh = VISIBLE * ROW_H - 4
    local th = math.max(16, bh * VISIBLE / #self.items)
    local ty = y + (bh - th) * (self.top - 1) / (#self.items - VISIBLE)
    G.rect(T.W - 10, y, 3, bh, T.c.bg1, 1)
    G.rect(T.W - 10, ty, 3, th, T.c.accent, 1)
  end

  if self.rotation_confirm then
    local left=math.max(0,math.ceil(CONFIRM_SECS-(App.t-self.rotation_confirm.t0)))
    local bx,by,bw,bh=60,150,T.W-120,150
    G.panel(bx,by,bw,bh,{bg=T.c.bg2 or T.c.bg1,border=T.c.accent,lw=2})
    G.text(T.f.h2,I18N.tr(L("Manter esta orientação?")),bx,by+14,T.c.text,"center",bw)
    G.text(T.f.bodyb,string.format(I18N.tr(L("Voltando em %d s")),left),bx,by+bh-34,T.c.accent,"center",bw)
    G.hints({{"a",L("Manter")},{"b",L("Voltar à anterior")}})
  elseif self.confirm and self.confirm.t0 then
    local left = math.max(0, math.ceil(CONFIRM_SECS - (App.t - self.confirm.t0)))
    local bx, by, bw, bh = 60, 150, T.W - 120, 150
    G.panel(bx, by, bw, bh, { bg = T.c.bg2 or T.c.bg1, border = T.c.accent, lw = 2 })
    G.text(T.f.h2, I18N.tr(L("Manter esta resolução?")), bx, by + 14, T.c.text, "center", bw)
    local lines = G.wrap(T.f.small, I18N.tr(L("Se a imagem estiver certa, aperte A. Sem confirmação, a resolução anterior volta sozinha.")), bw - 40)
    for i = 1, math.min(3, #lines) do G.text(T.f.small, lines[i], bx, by + 50 + (i - 1) * 17, T.c.dim, "center", bw) end
    G.text(T.f.bodyb, string.format(I18N.tr(L("Voltando em %d s")), left), bx, by + bh - 34, T.c.accent, "center", bw)
    G.hints({ { "a", L("Manter") }, { "b", L("Voltar à anterior") } })
  elseif self.first then
    G.hints({ { "dpad", L("Escolher") }, { "a", L("Testar") } })
  else
    G.hints({ { "dpad", L("Escolher") }, { "a", L("Testar") }, { "y",L("Orientação") }, { "b", L("Voltar") } })
  end
end

function S:action(act)
  if self.rotation_confirm then
    if act=="a" then self:finish_rotation(true) elseif act=="b" then self:finish_rotation(false) end
    return
  end
  if act=="y" and not self.first and not self.confirm then self:try_rotation();return end
  if self.confirm and self.confirm.t0 then
    if act == "a" then self:keep() elseif act == "b" then self:revert() end
    return
  end
  local n = #self.items
  if act == "b" then if not self.first then App.pop() end; return end
  if act == "up" then self.sel = math.max(1, self.sel - 1)
  elseif act == "down" then self.sel = math.min(n, self.sel + 1)
  elseif act == "l1" then self.sel = math.max(1, self.sel - VISIBLE)
  elseif act == "r1" then self.sel = math.min(n, self.sel + VISIBLE)
  elseif act == "a" then self:try(self.items[self.sel]) end
  self:scroll()
end

return S
