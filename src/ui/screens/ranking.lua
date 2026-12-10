-- Ranking ampliado, Top 5 reservado para a tela inicial.
-- Somente catalogo proprio.
local L = require("lib.i18n").L
local T = require("ui.theme")
local G = require("ui.gfx")
local Catalog = require("core.catalog")
local Stats = require("core.download_stats")

local S = {}
local Page = require("core.ranking_page")
local ROW_Y, ROW_H, ROW_GAP = 73, 66, 6

local function source()
  return Catalog.catalog_source()
end

function S:enter()
  self.sel = 1
  self.source = source()
  Stats.refresh_top(self.source)
end

function S:resume()
  if self.source ~= source() then
    self.source, self.sel = source(), 1
  end
  Stats.refresh_top(self.source)
end

function S:on_catalog()
  self.source, self.sel = source(), 1
  Stats.refresh_top(self.source)
end

function S:draw()
  local catalog = self.source or source()
  local list = Stats.get_top(catalog) or {}
  self.sel=Page.clamp(self.sel,#list)
  if T.style and T.style.layout=="frame" then return require("ui.frame_pages").ranking(self,list,catalog,Catalog,Page) end
  if T.style and T.style.layout=="rebel" then return require("ui.rebel_pages").ranking(self,list,catalog,Catalog,Page) end
  -- Force tem cabeçalho próprio em ui.force_ranking. Não sobrepor dois
  -- títulos ("Top Downloads" e "Central de Conteúdo") no mesmo lugar.
  if T.style.layout == "force" and #list > 0 then
    require("ui.force_ranking").draw(self, list, catalog)
    G.hints({ { "dpad", L("Navegar") }, { "l1", "" }, { "r1", L("Página") }, { "a", L("Detalhes") }, { "b", L("Voltar") } })
    return
  end

  G.header(L("Top Downloads"))
  G.text_fit(T.f.small, L("Ranking de downloads") .. "  •  " .. tostring(self.sel) .. "/" .. tostring(#list),
    18, 48, T.W - 36, T.c.dim)

  if #list == 0 then
    G.panel(14, ROW_Y, T.W - 28, 344, { bg = T.c.bg1 })
    G.text(T.f.pix16, L("SEM DOWNLOADS REGISTRADOS"),
      24, 194, T.c.dim, "center", T.W - 48)
    G.text(T.f.body, L("O ranking sera exibido quando houver downloads confirmados.\nA lista atualiza quando a API estiver disponivel."),
      30, 234, T.c.faint, "center", T.W - 60)
    G.hints({ { "b", L("Voltar") } })
    return
  end

  local first=Page.first(self.sel,#list)
  for i = first, math.min(first+Page.VISIBLE-1, #list) do
    local item = list[i]
    -- O servidor e o cache ja validam a fonte; protege tambem contra dados antigos.
    if item.catalog == catalog then
      local p = Catalog.by_id[item.port_id]
      local y = ROW_Y + (i - first) * (ROW_H + ROW_GAP)
      local on = (i == self.sel)
      local accent = i == 1 and T.c.yellow or T.c.accent
      G.panel(14, y, T.W - 28, ROW_H, {
        bg = on and T.c.bg3 or T.c.bg1,
        border = on and accent or T.c.line,
        lw = on and 2 or 1
      })
      G.rect(14, y + 8, 4, ROW_H - 16, accent, 2)
      G.text(T.f.pix16, tostring(i), 30, y + 20, accent)
      G.text_fit(T.f.bodyb, (p and p.name) or item.port_id,
        72, y + 10, 400, T.c.text)
      if p and p.category then
        G.text_fit(T.f.small, p.category, 72, y + 36, 350, T.c.dim)
      end
      local total = math.max(0, math.floor(tonumber(item.downloads) or 0))
      local number = tostring(total)
      G.text(T.f.h3, number,
        T.W - 34 - T.f.h3:getWidth(number), y + 9, T.c.green)
      G.text(T.f.small, L("downloads"),
        T.W - 108, y + 39, T.c.dim, "right", 74)
    end
  end
  G.hints({ { "dpad", L("Navegar") }, { "l1", "" }, { "r1", L("Página") }, { "a", L("Detalhes") }, { "b", L("Voltar") } })
end

function S:action(act)
  local list = Stats.get_top(self.source or source()) or {}
  local n = #list
  self.sel=Page.clamp(self.sel,n)
  if act == "up" then
    self.sel = math.max(1, self.sel - 1)
  elseif act == "down" then
    self.sel = math.min(math.max(1, n), self.sel + 1)
  elseif act == "l1" then self.sel=Page.clamp(self.sel-Page.VISIBLE,n)
  elseif act == "r1" then self.sel=Page.clamp(self.sel+Page.VISIBLE,n)
  elseif act == "a" and n > 0 then
    local item = list[self.sel]
    local p = item and item.catalog == (self.source or source())
      and Catalog.by_id[item.port_id]
    if p then App.push("details", { port = p }) end
  elseif act == "b" then
    App.pop()
  end
end

return S
