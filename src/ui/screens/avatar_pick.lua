-- =============================================================================
--  Meu perfil > Foto de perfil: escolher o avatar
--  Uma grade so: os avatares que acompanham o hub (pack R36S PORTS STORE) e, depois
--  deles, as imagens que o usuario copiou para a pasta avatares. Sem internet.
--  p.required: quem usava uma foto online (ate a 0.5.5) precisa escolher uma
--  foto nova; B e X ficam bloqueados ate aplicar.
--    direcional: escolher | A: aplicar | X: tirar a foto | B: voltar
-- =============================================================================
local L = require("lib.i18n").L
local I18N = require("lib.i18n")
local T = require("ui.theme")
local G = require("ui.gfx")
local P = require("core.profile")
local lg = love.graphics

local S = {}
local COLS, SZ, GAP = 6, 84, 12
local GX = math.floor((640 - (COLS * SZ + (COLS - 1) * GAP)) / 2)
local GY = 92

function S:enter(p)
  self.required = p and p.required or nil
  self.sel, self.top = 1, 0
  self.list = {}
  for _, p in ipairs(P.avatars()) do self.list[#self.list + 1] = { path = p, hub = P.is_hub_avatar(p) } end
  local cur = P.avatar()
  for i, it in ipairs(self.list) do if it.path == cur then self.sel = i end end
end

function S:draw()
  G.header(L("Foto de perfil"), L("Meu perfil"))
  local note = self.required and L("As fotos online saíram do hub. Escolha a sua nova foto de perfil.")
    or L("Escolha um avatar. Para usar uma imagem sua (PNG/JPG), copie para a pasta avatares pelo FTP.")
  G.text_fit(T.f.small, I18N.tr(note), 16, 60, T.W - 32, self.required and T.c.text or T.c.faint)
  if #self.list == 0 then
    G.text(T.f.bodyb, I18N.tr(L("Nenhum avatar encontrado.")), 0, 220, T.c.text, "center", T.W)
    G.hints({ { "b", L("Voltar") } })
    return
  end
  local rows_vis = math.floor((T.H - 40 - GY) / (SZ + GAP))
  local row = math.floor((self.sel - 1) / COLS)
  if row < self.top then self.top = row end
  if row >= self.top + rows_vis then self.top = row - rows_vis + 1 end
  local cur = P.avatar()
  for i, it in ipairs(self.list) do
    local r = math.floor((i - 1) / COLS) - self.top
    if r >= 0 and r < rows_vis then
      local c = (i - 1) % COLS
      local ax, ay = GX + c * (SZ + GAP), GY + r * (SZ + GAP)
      G.rect(ax, ay, SZ, SZ, T.c.bg1, 8)
      local img = P.image(it.path)
      if img then
        local k = SZ / math.max(img:getWidth(), img:getHeight())
        G.clip(ax, ay, SZ, SZ)
        lg.setColor(1, 1, 1, 1)
        lg.draw(img, ax + (SZ - img:getWidth() * k) / 2, ay + (SZ - img:getHeight() * k) / 2, 0, k, k)
        G.unclip()
      else
        G.text(T.f.pix8, "?", ax, ay + SZ / 2 - 4, T.c.faint, "center", SZ)
      end
      local on = i == self.sel
      G.frame(ax, ay, SZ, SZ, on and T.c.accent or T.c.line, 8, on and 3 or 1)
      if it.path == cur then G.tag(I18N.tr(L("EM USO")), ax + 4, ay + SZ - 18, T.c.green, T.c.bg0, T.f.pix8) end
    end
  end
  if self.required then
    G.hints({ { "dpad", L("Escolher") }, { "a", L("Aplicar foto") } })
  else
    G.hints({ { "dpad", L("Escolher") }, { "a", L("Aplicar foto") }, { "x", L("Sem foto") }, { "b", L("Voltar") } })
  end
end

local function done()
  App.toast(I18N.tr(L("Foto de perfil atualizada!")), "ok")
  pcall(function() require("core.assistant").say(I18N.tr(L("Ficou ótima essa foto!")), "happy", 3) end)
end

function S:action(act)
  if self.required and (act == "b" or act == "x") then
    App.toast(I18N.tr(L("Escolha uma foto para continuar.")), "info"); return
  end
  if act == "b" then App.pop(); return end
  if act == "x" then
    P.set_avatar(nil); App.toast(I18N.tr(L("Foto de perfil removida.")), "ok"); return
  end
  local n = #self.list
  if n == 0 then return end
  if act == "left" then self.sel = math.max(1, self.sel - 1)
  elseif act == "right" then self.sel = math.min(n, self.sel + 1)
  elseif act == "up" then if self.sel > COLS then self.sel = self.sel - COLS end
  elseif act == "down" then if self.sel + COLS <= n then self.sel = self.sel + COLS end
  elseif act == "a" then
    P.set_avatar(self.list[self.sel].path); done()
    if self.required then App.pop() end
  end
end

return S
