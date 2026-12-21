-- =============================================================================
--  Configuracoes > Downloads > Pasta dos ports
--  Para sistemas em que a deteccao automatica erra (muOS, Knulli, ROCKNIX...):
--  lista as pastas de ports conhecidas que existem neste console e grava a
--  escolha em conf/ports_dir.txt (o launcher le ao abrir o hub).
--    cima/baixo: escolher | A: usar | B: voltar
-- =============================================================================
local L = require("lib.i18n").L
local I18N = require("lib.i18n")
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local C = require("config")

local S = {}
local FILE = C.APP_DIR .. "/conf/ports_dir.txt"

-- pastas de ports de cada sistema (as que existirem aparecem na lista)
local KNOWN = {
  { "/roms/ports", "ArkOS / dArkOS / ArkOS4Clone" },
  { "/roms2/ports", L("ArkOS (segundo cartão)") },
  { "/userdata/roms/ports", "Knulli / Batocera" },
  { "/storage/roms/ports", "ROCKNIX / JELOS" },
  { "/mnt/mmc/ROMS/Ports", "muOS" },
  { "/mnt/mmc/ROMS/PORTS", "muOS" },
  { "/mnt/sdcard/ROMS/Ports", L("muOS (segundo cartão)") },
  { "/mnt/union/ROMS/PORTS", "muOS" },
  { "/mnt/mmc/ports", "muOS" },
  { "/mnt/SDCARD/Roms/PORTS", "MinUI / Onion" },
}

local function isdir(p) return os.execute("test -d " .. U.shq(p)) == 0 or os.execute("test -d " .. U.shq(p)) == true end

local function manual()
  local s = U.read_file(FILE)
  s = s and s:match("^%s*(.-)%s*$")
  return (s and s ~= "") and s or nil
end

function S:enter()
  self.items = { { path = nil, label = L("Automático"), sub = C.PORTS_AUTO } }
  local seen = { [C.PORTS_AUTO] = true }
  for _, k in ipairs(KNOWN) do
    if not seen[k[1]] and isdir(k[1]) then
      seen[k[1]] = true
      self.items[#self.items + 1] = { path = k[1], label = k[1], sub = k[2] }
    end
  end
  local m = manual()
  if m and not seen[m] then self.items[#self.items + 1] = { path = m, label = m, sub = L("escolhida antes") } end
  self.sel = 1
  for i, it in ipairs(self.items) do if it.path == m then self.sel = i end end
end

function S:draw()
  G.header(L("Pasta dos ports"), L("Downloads"))
  G.text_fit(T.f.small, I18N.tr(L("Em uso agora: ")) .. C.PORTS_DIR, 16, 54, T.W - 32, T.c.text)
  G.text_fit(T.f.small, I18N.tr(L("Use só se a Central não mostrar os ports instalados ou instalar no lugar errado.")), 16, 72, T.W - 32, T.c.faint)
  local m = manual()
  for i, it in ipairs(self.items) do
    local y = 100 + (i - 1) * 44
    local on = i == self.sel
    G.rect(14, y, T.W - 28, 38, on and T.c.bg3 or T.c.bg1, 8)
    if on then G.frame(14, y, T.W - 28, 38, T.c.accent, 8, 2) end
    G.text_fit(T.f.bodyb, I18N.tr(it.label), 26, y + 3, T.W - 160, T.c.text)
    G.text_fit(T.f.small, I18N.tr(it.sub or ""), 26, y + 20, T.W - 160, T.c.faint)
    local active = (it.path == nil and not m) or (it.path ~= nil and it.path == m)
    if active then G.tag(I18N.tr(L("ESCOLHIDA")), T.W - 120, y + 11, T.c.green, T.c.bg0, T.f.pix8) end
  end
  G.hints({ { "dpad", L("Escolher") }, { "a", L("Usar") }, { "b", L("Voltar") } })
end

function S:action(act)
  local n = #self.items
  if act == "b" then App.pop(); return end
  if act == "up" then self.sel = math.max(1, self.sel - 1)
  elseif act == "down" then self.sel = math.min(n, self.sel + 1)
  elseif act == "a" then
    local it = self.items[self.sel]
    os.execute("mkdir -p " .. U.shq(C.APP_DIR .. "/conf") .. " 2>/dev/null")
    if it.path then U.write_file(FILE, it.path .. "\n") else os.remove(FILE) end
    local target = it.path or C.PORTS_AUTO
    if target == C.PORTS_DIR then App.toast(I18N.tr(L("Essa pasta já está em uso.")), "ok"); return end
    App.show_dialog({ title = L("Pasta dos ports"), kind = "info",
      body = L("Pasta escolhida: ") .. target .. L("\n\nO hub precisa reiniciar para usar a pasta nova."),
      buttons = { { label = L("REINICIAR O APP"), fn = function() require("ui.screens.updmgr").restart_app() end } } })
  end
end

return S
