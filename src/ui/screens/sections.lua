-- Central de Conteudo (antiga Loja de Ports): Ports de Jogos | PortMaster e runtimes |
-- Utilitarios e Ferramentas; atalhos de pesquisa, favoritos, novidades, temas e ranking.
-- Os ids internos continuam os mesmos ("store", "games", "tools").
local L = require("lib.i18n").L
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local Catalog = require("core.catalog")
local Cats = require("core.categories")
local CentralIcons = require("ui.central_icons")
local Favorites = require("core.favorites")
local News = require("core.news")
local Tools = require("core.tools")

local S = {}

local INFO = {
  games = { color = T.c.accent, desc = L("Jogos portados para o R36S. Detalhes, download e instalação.") },
  pm = { color = T.c.yellow, desc = L("Instalar, atualizar e reparar PortMaster e runtimes dos ports.") },
  tools = { color = T.c.green, desc = L("Manutenção, diagnóstico, testes de controles e ferramentas do sistema.") },
}

-- cartoes da Central (PortMaster e runtimes tem tela propria)
local function cards()
  local out = {}
  for _, sec in ipairs(Cats.SECTIONS) do
    out[#out + 1] = { id = sec.id, name = sec.name }
    if sec.id == "games" then out[#out + 1] = { id = "pm", name = L("PortMaster e runtimes") } end
  end
  return out
end

-- atalhos (linha de baixo)
local SHORTCUTS = {
  { id = "search", label = L("Pesquisar"), icon = "search" },
  { id = "favs", label = L("Favoritos"), icon = "set_favorites" },
  { id = "news", label = L("Novidades"), icon = "news" },
  { id = "esthemes", label = L("Loja de Temas"), icon = "set_appearance" },
  { id = "ranking", label = L("Top Downloads"), icon = "generic" },
}
local function shortcuts() return SHORTCUTS end

function S:enter()
  self.row = self.row or 1   -- 1 = areas, 2 = atalhos
  self.sel = self.sel or 1
  self.sc = self.sc or 1
end

local function count(section)
  local n = 0
  for _, p in ipairs(Catalog.ports) do if p.section == section then n = n + 1 end end
  return n
end

function S:shortcut_info(id)
  if id == "search" then return string.format(L("%d ports"), #Catalog.ports) end
  if id == "favs" then local n = Favorites.count(); return n == 0 and "nenhum" or (n .. L(" marcado") .. (n == 1 and "" or "s")) end
  if id == "news" then local n = News.count(App.status); return n == 0 and L("nenhuma") or tostring(n) end
  if id == "ranking" then return L("Mais baixados") end
  if id == "esthemes" then return "EmulationStation" end
  return ""
end

function S:draw()
  if T.style and T.style.layout=="frame" then return require("ui.frame_views").sections(self,cards(),shortcuts(),INFO,count,CentralIcons) end
  if T.style and T.style.layout=="rebel" then return require("ui.rebel_views").sections(self,cards(),shortcuts(),INFO,count,CentralIcons) end
  if T.style and (T.style.layout=="aurora" or T.style.layout=="metro360") then return require("ui.aurora_views").sections(self,cards(),shortcuts(),INFO,count,CentralIcons) end
  G.header(L("Central de Conteúdo"))
  G.text_fit(T.f.small, L("Ports de Jogos, PortMaster e runtimes, Utilitários e Ferramentas"),
    math.max(14, (T.W - T.f.small:getWidth(require("lib.i18n").tr(L("Ports de Jogos, PortMaster e runtimes, Utilitários e Ferramentas")))) / 2), 47, T.W - 28, T.c.dim)
  local list = cards()
  local gap = 12
  local w = math.floor((T.W - 28 - gap * (#list - 1)) / #list)
  local h = 236
  local x0 = 14
  if self.sel > #list then self.sel = #list end
  for i, card in ipairs(list) do
    local x, y = x0 + (i - 1) * (w + gap), 68
    local on = self.row == 1 and i == self.sel
    local pal, cx, cy, cw, chh = G.card(x, y, w, h, on, G.focus_k("sec" .. i, on), 12)
    local c = G.ink(INFO[card.id].color, pal)
    G.rect(cx, cy, cw, 6, c, 3, on and 1 or 0.5)
    CentralIcons.draw(card.id, cx + cw / 2 - 28, cy + 16, 56, on and pal.icon or c)
    -- nome (ate 2 linhas) e descricao: diminuem ou sao encurtados para caber no cartao
    local nf, nl, nlh = G.fit_lines(T.f.h3, card.name, cw - 20, 2 * T.base_font(T.f.h3):getHeight() + 6)
    local ny = cy + 80
    for k, l in ipairs(nl) do G.text(nf, l, cx + 10, ny + (k - 1) * nlh, pal.text, "center", cw - 20) end
    local dy = ny + #nl * nlh + 6
    local df, dl, dlh = G.fit_lines(T.f.small, INFO[card.id].desc, cw - 20, cy + chh - 47 - dy, true)
    for k, l in ipairs(dl) do G.text(df, l, cx + 10, dy + (k - 1) * dlh, pal.dim, "center", cw - 20) end
    local label, lc
    if card.id == "pm" then
      label, lc = L("GERENCIAR"), G.ink(c, pal)
    else
      local n = count(card.id)
      label = n == 0 and L("NENHUM PORT AINDA") or string.format(n == 1 and L("%d PORT") or L("%d PORTS"), n)
      lc = n == 0 and pal.faint or c
    end
    local lf = T.f.pix8:getWidth(require("lib.i18n").tr(label)) <= cw - 12 and T.f.pix8 or T.f.small
    G.text_fit(lf, label, cx + math.max(6, (cw - lf:getWidth(require("lib.i18n").tr(label))) / 2), cy + chh - 42, cw - 12, lc)
    if on then
      G.button_icon("a", cx + cw / 2 - 34, cy + chh - 26)
      G.text(T.f.small, L("Entrar"), cx + cw / 2 - 12, cy + chh - 25, pal.text)
    end
  end
  -- atalhos
  local list = shortcuts()
  local sgap, sh = 10, 92
  local sw = math.floor((T.W - 30 - sgap * (#list - 1)) / #list)
  local sx0 = (T.W - (sw * #list + sgap * (#list - 1))) / 2
  if self.sc > #list then self.sc = #list end
  for i, sc in ipairs(list) do
    local x, y = sx0 + (i - 1) * (sw + sgap), 314
    local on = self.row == 2 and i == self.sc
    -- Mantem a geometria da grade fixa mesmo quando o tema expande o cartao em foco.
    local pal, cx, cy, cw, ch = G.card(x, y, sw, sh, on, G.focus_k("secs" .. i, on), 10)
    CentralIcons.draw(sc.id == "favs" and "favs" or sc.id,
      cx + cw / 2 - 14, cy + 10, 28, on and pal.icon or G.ink(T.c.accent, pal))
    local title = sc.label
    local font = G.fit(T.f.bodyb, require("lib.i18n").tr(title), cw - 12)
    G.text(font, title, cx + 6, cy + 42, pal.text, "center", cw - 12)
    local info = self:shortcut_info(sc.id)
    G.text_fit(T.f.small, info,
      cx + 8 + math.max(0, (cw - 16 - T.f.small:getWidth(info)) / 2),
      cy + 64, cw - 16, pal.dim)
  end
  G.hints({ { "dpad", L("Navegar") }, { "a", L("Entrar") }, { "b", L("Voltar") }, { "start", L("Downloads") } })
end

function S:action(act)
  -- Frame desenha as três categorias verticalmente; os atalhos ficam abaixo.
  if T.style and T.style.layout == "frame" and (act == "up" or act == "down") then
    if act == "down" then
      if self.row == 1 then
        if self.sel < #cards() then self.sel = self.sel + 1 else self.row = 2 end
      end
    elseif self.row == 2 then
      self.row = 1
      self.sel = #cards()
    else
      self.sel = math.max(1, self.sel - 1)
    end
    return
  end
  if act == "up" then self.row = 1
  elseif act == "down" then self.row = 2
  elseif act == "left" then
    if self.row == 1 then self.sel = math.max(1, self.sel - 1) else self.sc = math.max(1, self.sc - 1) end
  elseif act == "right" then
    if self.row == 1 then self.sel = math.min(#cards(), self.sel + 1) else self.sc = math.min(#shortcuts(), self.sc + 1) end
  elseif act == "a" then
    if self.row == 1 then
      local card = cards()[self.sel]
      if card.id == "pm" then App.push("settings_cat", { id = "tools" })
      else App.push("store", { section = card.id, filter = "all" }) end
    else
      local id = shortcuts()[self.sc].id
      if id == "search" then App.push("search")
      elseif id == "favs" then App.push("store", { favs = true })
      elseif id == "news" then App.push("news")
      elseif id == "esthemes" then App.push("esthemes", { from = "sections" })
      elseif id == "ranking" then App.push("ranking")
      end
    end
  elseif act == "b" then App.pop()
  end
end

return S
