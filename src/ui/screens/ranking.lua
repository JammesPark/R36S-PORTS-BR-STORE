-- Top 5 per page, based on the Official's ranking screen; the existing
-- theme and detail screen are reused. Global ranking is read-only.
local L = require("lib.i18n").L
local T = require("ui.theme")
local G = require("ui.gfx")
local Covers = require("core.covers")
local Ranking = require("core.ranking")
local Page = require("core.ranking_page")
local S = {}
local ROW_Y, ROW_H, ROW_GAP = 73, 66, 6

function S:enter()
  self.sel = 1
  Ranking.poll()
end
function S:update() Ranking.poll() end
function S:resume() Ranking.poll() end
function S:items()
  local list = Ranking.get()
  if self.list ~= list then
    local prior = self.list and self.list[self.sel]
    self.list = list
    if prior then
      for i, item in ipairs(list) do
        if item.port_id == prior.port_id then self.sel = i; break end
      end
    end
  end
  self.sel = Page.clamp(self.sel, #list)
  return list
end

function S:draw()
  local list = self:items()
  G.header(L("Top Downloads"))
  G.text_fit(T.f.small, L(Ranking.status_key()), 18, 48, 425, T.c.dim)
  if #list > 0 then
    G.text(T.f.small, tostring(self.sel) .. "/" .. tostring(#list), 480, 48, T.c.dim, "right", 144)
  end
  if #list == 0 then
    G.panel(14, ROW_Y, T.W - 28, 344, {bg = T.c.bg1})
    local state=Ranking.status_key()
    local key = state=="Ranking atualizado" and "SEM DOWNLOADS REGISTRADOS" or state
    G.text(T.f.h3, L(key), 28, 188, T.c.dim, "center", T.W - 56)
    G.text(T.f.small, L("O ranking sera exibido quando houver downloads confirmados.\nA lista atualiza quando a API estiver disponivel."),
      28, 222, T.c.faint, "center", T.W - 56)
  else
    local first = Page.first(self.sel, #list)
    for i = first, math.min(first + Page.VISIBLE - 1, #list) do
      local item = list[i]
      local p, y, on = item.port, ROW_Y + (i-first) * (ROW_H+ROW_GAP), i == self.sel
      local accent = i == 1 and T.c.yellow or T.c.accent
      G.panel(14,y,T.W-28,ROW_H,{bg=on and T.c.bg3 or T.c.bg1,border=on and accent or T.c.line,lw=on and 2 or 1})
      G.text(T.f.h3,tostring(i),23,y+20,accent,"center",38)
      G.cover(Covers.get(p,on),p,66,y+6,39,54,Covers.is_loading(p),App.t)
      G.text_fit(T.f.bodyb,p.name,116,y+11,365,T.c.text)
      G.text_fit(T.f.small,p.category or "",116,y+36,365,T.c.dim)
      G.text(T.f.h3,tostring(item.downloads),488,y+9,T.c.green,"right",124)
      G.text_fit(T.f.small,L("downloads"),488,y+39,124,T.c.dim)
    end
  end
  T.with_base_fonts(function()
    local hints = #list > 0 and {{"dpad",L("Navegar")},{"l1",""},{"r1",L("Página")},{"a",L("Detalhes")}} or {}
    hints[#hints+1] = {"y",L("Atualizar")}
    hints[#hints+1] = {"b",L("Voltar")}
    G.hints(hints)
  end)
end

function S:action(act)
  local list = self:items()
  local n = #list
  if act == "up" then self.sel = Page.clamp(self.sel-1,n)
  elseif act == "down" then self.sel = Page.clamp(self.sel+1,n)
  elseif act == "l1" then self.sel = Page.clamp(self.sel-Page.VISIBLE,n)
  elseif act == "r1" then self.sel = Page.clamp(self.sel+Page.VISIBLE,n)
  elseif act == "y" then Ranking.poll(true)
  elseif act == "a" and list[self.sel] then App.push("details",{port=list[self.sel].port})
  elseif act == "b" then App.pop() end
end

return S
