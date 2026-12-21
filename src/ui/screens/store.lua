-- Catalogo de ports: abas de categoria + lista + pre-visualizacao
local L = require("lib.i18n").L
local I18N = require("lib.i18n")
local Compat = require("core.compat")
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local Catalog = require("core.catalog")
local Covers = require("core.covers")
local Manifest = require("core.manifest")
local Cats = require("core.categories")
local PortRow = require("ui.portrow")
local CG = require("ui.covergrid")
local Favorites = require("core.favorites")
local Tools = require("core.tools")
local Icons = require("ui.icons")
local CV = require("ui.coverview")

local Modes = require("ui.catalog_modes")
local Art = require("ui.catalog_art")
local S = {}

function S:game_catalog()
  return self.section == "games" and not self.mine
end

-- Only IDs survive a screen replacement. Never keep catalog or cover objects.
local selection={}
local function remember(s)
  local row=s.items and s.items[s.sel]
  if s:game_catalog() and row then selection[s.filter]=row.id end
end

local ROW_H, LIST_Y, LIST_X, LIST_W = 50, 84, 12, 356
local VISIBLE = 7

local BADGE = {
  installed = { L("INSTALADO"), T.c.green },
  update = { L("ATUALIZAR"), T.c.yellow },
}

-- Modos:
--   area (params.section = "games" | "tools"): Todos + categorias da area + Instalados
--   Meus Ports: Todos | Instalados pela loja | Manual / PortMaster, incluindo jogos e utilitários.
-- As duas areas nunca aparecem na mesma listagem.
function S:enter(params)
  pcall(function() require("core.achievements").unlock("explorer") end)   -- conquista "Explorador"
  self.mine = params.mine and true or false
  self.favs = params.favs and true or false
  self.section = params.section or "games"
  self.filter = params.filter or (self.mine and "installed" or (self.favs and "favs" or "all"))
  self.sel, self.scroll, self.tab_scroll = 1, 0, 0
  Manifest.rescan()
  require("core.location_labels").request(Catalog.ports)
  if self.mine then
    local PP=require("core.pendports")
    PP.request(not PP.thread and PP.scanned)
  end
  self:build_tabs()
  self:refresh()
end

function S:build_tabs()
  local tabs = {}
  if self.mine then
    tabs={{id="installed",section="games",label=L("Todos")},
      {id="installed_store",section="games",label=L("Instalados pela loja")},
      {id="installed_external",section="games",label=L("Manual / PortMaster")}}
  elseif self.favs then
    for _, sec in ipairs(Cats.SECTIONS) do
      tabs[#tabs + 1] = { id = "favs", section = sec.id, label = sec.name }
    end
  else
    tabs[1] = { id = "all", section = self.section, label = L("Todos") }
    for _, c in ipairs(Catalog.categories) do
      if c.section == self.section then
        tabs[#tabs + 1] = { id = "cat:" .. c.id, section = self.section, label = c.name }
      end
    end
    tabs[#tabs + 1] = { id = "installed", section = self.section, label = L("Instalados") }
  end
  self.tabs = tabs
  self.tab = 1
  for i, t in ipairs(tabs) do
    if t.id == self.filter and t.section == self.section then self.tab = i end
  end
  self.filter = tabs[self.tab].id
  self.section = tabs[self.tab].section
end

function S:refresh(changing_tab)
  local cur = self.items and self.items[self.sel]
  self.items = {}
  -- ferramentas integradas (Manutencao) primeiro; depois os ports do catalogo
  if not self.mine and not self.favs then
    for _, t in ipairs(Tools.for_filter(self.section, self.filter)) do self.items[#self.items + 1] = t end
  end
  -- Configuracoes > Catalogo > Ordenacao (favoritos: Favoritos e jogos > Ordenar)
  local ports
  if self.mine then
    local Locations=require("core.location_labels")
    Locations.request(Catalog.ports)
    if Locations.rows then
      local legacy={}
      -- Include both sections before merging; otherwise the active-card
      -- instances from the other section could be mistaken for external ports.
      for _,p in ipairs(Catalog.filter("installed",App.status,nil)) do
        legacy[#legacy+1]=setmetatable({_legacy_found=Manifest.found(p) or {}},{__index=p})
      end
      local rows=require("core.my_ports").merge(Locations.rows,legacy,Locations.active)
      ports=rows
    end
  end
  if self.mine then
    ports=ports or Catalog.filter("installed",App.status,nil)
    local My=require("core.my_ports")
    ports=My.filter_origin(ports,self.filter,Manifest)
    for i,p in ipairs(ports) do
      if not p.builtin and My.origin(p,Manifest)=="external" then
        local row={}
        local mt=getmetatable(p)
        if mt and type(mt.__index)=="table" then for k,v in pairs(mt.__index) do row[k]=v end end
        for k,v in pairs(p) do row[k]=v end
        require("core.external_covers").prepare(row)
        ports[i]=row
      end
    end
  else
    ports=Catalog.filter(self.filter,App.status,self.section)
  end
  if self.filter ~= "cat:testes_de_controles" then   -- esta categoria ja vem agrupada pelo tipo de teste
    ports = require("ui.settings_extra").sort_ports(ports, self.favs and "fav_sort" or "list_sort")
  end
  -- Meus Ports (aba de jogos): arquivos de port soltos na pasta ports
  -- (ex.: baixados do Telegram) viram um atalho "prontos para instalar" no topo
  if self.mine and self.filter=="installed" then
    local PP = require("core.pendports")
    PP.request(false)
    local n = PP.count()
    if n > 0 then
      self.items[#self.items + 1] = { id = "_pendports", builtin = true, screen = "pendports", icon = "download",
        badge = { L("INSTALAR"), T.c.yellow },
        name = string.format(I18N.tr(L("%d arquivo(s) prontos para instalar")), n),
        short = L("Ports (.zip, .rar, .7z, .tar) que estão na pasta ports e ainda não foram instalados. Abra para instalar."),
        category = L("Pasta ports"), category_id = "_pend", size_label = "—", version = "",
        section = "games" }
    end
  end
  for _, p in ipairs(ports) do self.items[#self.items + 1] = p end
  local fallback = not changing_tab and self.favs and self.sel or 1
  if self:game_catalog() then
    self.offset = 0
    local previous=selection[self.filter]
    local index=Modes.restore(self.items,previous,fallback)
    self.sel=Modes.restore(self.items,cur and cur.id,index)
    remember(self)
    self.cv_pos=self.sel
  else
    self.sel = 1
  end
  if cur and not self:game_catalog() and not changing_tab then
    for i, p in ipairs(self.items) do if p.id == cur.id then self.sel = i end end
  end
  self:clamp()
end

function S:on_catalog()
  self:build_tabs()
  self:refresh()
end

function S:resume() self:refresh() end

-- Rebuild translated tabs after the catalog changes language; keep selection by ID.
function S:on_language()
  self:build_tabs()
  self:refresh()
end
function S:on_pending_archives()
  if self.mine and self.filter=="installed" then self:refresh() end
end
function S:on_locations()
  if self.mine then self:refresh() end
end

function S:leave() remember(self); Covers.reset_pending() end

function S:clamp()
  local n = #self.items
  self.sel = U.clamp(self.sel, 1, math.max(1, n))
  if self.sel <= self.scroll then self.scroll = self.sel - 1 end
  if self.sel > self.scroll + VISIBLE then self.scroll = self.sel - VISIBLE end
  self.scroll = U.clamp(self.scroll, 0, math.max(0, n - VISIBLE))
end

function S:title()
  if self.mine then return L("Meus Ports") end
  if self.favs then return L("Favoritos") end
  return Cats.SECTION_BY_ID[self.section].name
end

function S:color()
  return self.section == "tools" and T.c.green or T.c.accent
end

function S:draw_tabs()
  local f = T.f.bodyb
  local x0, y = 12, 48
  local xs, x = {}, 0
  for i, t in ipairs(self.tabs) do
    local w = f:getWidth(t.label) + 24
    xs[i] = { x, w }
    x = x + w + 6
  end
  -- rolagem horizontal das abas
  local cur = xs[self.tab]
  local view = T.W - 24 - 96
  if cur[1] - self.tab_scroll < 0 then self.tab_scroll = cur[1] end
  if cur[1] + cur[2] - self.tab_scroll > view then self.tab_scroll = cur[1] + cur[2] - view end
  G.clip(x0, y - 2, view + 2, 32)
  for i, t in ipairs(self.tabs) do
    local tx = x0 + xs[i][1] - self.tab_scroll
    local w = xs[i][2]
    local on = i == self.tab
    local pal=require("ui.system_shell").button(tx,y,w,26,on)
    if pal then
      G.text(f,t.label,tx,y+4,pal.text,"center",w)
    elseif on then
      G.rect(tx, y, w, 26, self:color(), 13)
      G.text(f, t.label, tx, y + 4, T.c.bg0, "center", w)
    else
      G.rect(tx, y, w, 26, T.c.bg2, 13)
      G.text(f, t.label, tx, y + 4, T.c.dim, "center", w)
    end
  end
  G.unclip()
  G.button_icon("l1", T.W - 80, y + 5)
  G.button_icon("r1", T.W - 44, y + 5)
end

function S:draw_list()
  local n = #self.items
  if n == 0 then
    G.panel(LIST_X, LIST_Y, T.W - 24, 346, { bg = T.c.bg1 })
    local msg, sub
    local area = Cats.SECTION_BY_ID[self.section].name
    if self.filter == "favs" then
      msg, sub = L("Lista vazia"), L("Nenhum favorito em ") .. area .. L(".\nNa loja, pressione SELECT sobre um port para marcar com a estrela.")
    elseif self.mine or self.filter == "installed" then
      msg, sub = L("Nada instalado"), L("Nenhum port instalado nesta categoria.")
    elseif self.filter:sub(1, 4) == "cat:" then
      msg, sub = L("Categoria vazia"), L("Não existem ports disponíveis nesta categoria.")
    else
      msg, sub = L("Nenhum port ainda"), L("Não existem ports disponíveis em ") .. area .. L(".\nEles aparecem aqui quando o catálogo for atualizado (Configurações).")
      -- catalogo online falhou: mostra o motivo, para o usuario (e o suporte) saber o que houve
      local Catalog = require("core.catalog")
      if Catalog.remote_state == "failed" then
        sub = L("O catálogo online não carregou") .. (Catalog.remote_error ~= "" and (" (" .. Catalog.remote_error .. ")") or "")
          .. L(".\nConfira o Wi-Fi e a data e hora do console (data errada bloqueia a conexão segura).\nY tenta de novo. O registro fica em r36sportsbrstore/log.txt.")
      elseif Catalog.remote_state == "loading" then
        sub = L("Carregando o catálogo online...")
      end
    end
    G.text(T.f.pix16, U.upper(msg), LIST_X, LIST_Y + 130, T.c.dim, "center", T.W - 24)
    G.text(T.f.body, sub, LIST_X + 20, LIST_Y + 162, T.c.faint, "center", T.W - 64)
    return
  end
  local width = LIST_W
  G.panel(LIST_X, LIST_Y, width, VISIBLE * ROW_H + 8, { bg = T.c.bg1 })
  for i = self.scroll + 1, math.min(n, self.scroll + VISIBLE) do
    local p = self.items[i]
    local y = LIST_Y + 4 + (i - self.scroll - 1) * ROW_H
    PortRow.draw(p, LIST_X + 4, y, width - 8, ROW_H - 4, i == self.sel, T.c.accent,
      { show_location=self.mine, hide_category = self:game_catalog() and self.filter == "cat:"..p.category_id })
  end
  -- barra de rolagem
  if n > VISIBLE then
    local track = VISIBLE * ROW_H - 4
    local h = math.max(20, track * VISIBLE / n)
    local yy = LIST_Y + 6 + (track - h) * (self.scroll / (n - VISIBLE))
    G.rect(LIST_X + width - 4, yy, 3, h, T.c.accent2, 1, 0.7)
  end
end

function S:draw_preview()
  local p = self.items[self.sel]
  if not p then return end
  local px, py, pw, ph = 380, LIST_Y, 248, VISIBLE * ROW_H + 8
  G.panel(px, py, pw, ph, { bg = T.c.bg1 })
  local cw, ch = 150, 200
  if p.builtin then
    G.rect(px + (pw - cw) / 2, py + 12, cw, ch, T.c.bg0, 10)
    G.frame(px + (pw - cw) / 2, py + 12, cw, ch, T.c.green, 10, 2)
    Icons.draw(p.icon, px + pw / 2 - 36, py + 70, T.c.green, 3)
    G.text(T.f.pix8, (p.badge and p.badge[1]) or L("INTEGRADO"), px, py + ch - 14, (p.badge and p.badge[2]) or T.c.green, "center", pw)
  else
    G.cover(Covers.get(p), p, px + (pw - cw) / 2, py + 12, cw, ch, Covers.is_loading(p), App.t)
  end
  local y = py + ch + 22
  G.text_fit(T.f.h3, p.name, px + 14, y, pw - 28, T.c.text)
  y = y + 24
  local tw = 0
  if not self:game_catalog() or self.filter ~= "cat:"..p.category_id then
    tw = G.tag(U.upper(p.category), px + 14, y, T.c.accent2, T.c.bg0)
  end
  if p.version ~= "" then G.tag("v" .. p.version, px + 20 + tw, y, T.c.bg3, T.c.dim) end
  y = y + 26
  local loc=self.mine and PortRow.location(p)
  if loc then G.tag(loc,px+14,y,T.c.green,T.c.bg0);y=y+21 end
  local short = Catalog.text(p, "short")
  local lines = G.wrap(T.f.small, short ~= "" and short or L("Sem descrição."), pw - 28)
  for i = 1, math.min(3, #lines) do
    G.text(T.f.small, lines[i] .. ((i == 3 and #lines > 3) and "…" or ""), px + 14, y, T.c.dim)
    y = y + 15
  end
  -- compatibilidade do port em foco (resultado em cache; nada pesado aqui)
  if not p.builtin then
    local r = Compat.evaluate(p)
    if r then
      local col = T.c[Compat.COLOR[r.status]] or T.c.dim
      local label = Compat.LABEL[r.status]
      local tw = T.f.pix8:getWidth(I18N.tr(label)) + 12
      G.tag(label, px + (pw - tw) / 2, py + ph - 26, col, T.c.bg0)
    end
  end
end

function S:update(dt)
  if self.mine and not App.dialog then
    local loc=require("core.location_labels")
    local p=loc.migration
    if p and #p.rows>0 and not loc.migration_prompted and not require("core.installer").busy() and not require("core.downloads").active() then
      loc.migration_prompted=true
      App.show_dialog({title=L("Recuperar registros antigos"),kind="warn",
        body=string.format(L("%d registros confirmados pelos arquivos atuais; %d pendentes. Confirme apenas se estes são os cartões originais. Nenhum jogo ou save será alterado."),#p.rows,p.pending),
        buttons={{label=L("Cancelar")},{label=L("Confirmar"),fn=function()
          local ok,done=pcall(require("core.official_migration").confirm,p)
          if ok and done then loc.invalidate();self:refresh();App.toast(L("Registros recuperados."),"ok")
          else App.toast(L("Registros preservados; tente novamente com os cartões originais."),"warn") end
        end}}})
    end
  end
  if self:game_catalog() then
    if Modes.current().id=="showcase" then
      if math.abs((self.cv_pos or self.sel)-self.sel)>2 then self.cv_pos=self.sel end
      CV.update(self,self.sel,dt)
    else self.cv_pos=self.sel end
    if self.offset and self.offset ~= 0 then
      self.offset = App.animations() and self.offset * math.exp(-18*dt) or 0
      if math.abs(self.offset)<0.005 then self.offset=0 end
    end
  elseif CV.active() then CV.update(self, self.sel, dt) end
end

-- Pastel Pop: vitrine de capas (ui/coverview.lua) no lugar da lista + previa
function S:draw_showcase()
  local items = self.items
  local function cover(i, x, y, w, h)
    local p = items[i]
    if p.builtin then
      G.rect(x, y, w, h, T.c.bg1, 10)
      G.rect(x + 4, y + 4, w - 8, h - 8, T.c.green, 8, 0.10)
      local isz = math.min(w, h) * 0.5
      Icons.draw(p.icon, x + (w - isz) / 2, y + (h - isz) / 2, T.c.green, isz / 24)
    else
      if self:game_catalog() then require("ui.catalog_case").flat(Covers.get(p),p,x,y,w,h)
      else G.cover(Covers.get(p), p, x, y, w, h, Covers.is_loading(p), App.t) end
    end
  end
  local p = items[self.sel]
  local pills, tags = {}, {}
  if not self:game_catalog() or self.filter ~= "cat:"..p.category_id then
    pills[#pills + 1] = { PortRow.subtitle(p):match("^(.-)  •") or p.category, T.c.accent2 }
  end
  if not p.builtin then
    if p.size_label and p.size_label ~= "?" then pills[#pills + 1] = { p.size_label, T.c.line } end
    if (p.version or "") ~= "" then pills[#pills + 1] = { "v" .. p.version, T.c.line } end
    local b = PortRow.status_badge(p,self.mine)
    if b then tags[#tags + 1] = { b[1], b[2] }
    elseif Catalog.is_new(p) then tags[#tags + 1] = { PortRow.NEW[1], PortRow.NEW[2] } end
    if Favorites.is(p) then tags[#tags + 1] = { L("FAVORITO"), T.c.yellow } end
  else
    tags[#tags + 1] = p.badge or { L("INTEGRADO"), T.c.green }
  end
  local none = L("não informado")
  local sections = {}
  if p.builtin then
    sections[#sections + 1] = { title = L("Ferramenta integrada"), text = p.short or "" }
  else
    local st = App.status(p)
    local stt = st == "installed" and L("Instalado") or (st == "update" and L("Atualização disponível") or L("Não instalado"))
    sections[#sections + 1] = { title = L("Detalhes"), rows = {
      { L("Plataforma"), (p.platform or "") ~= "" and p.platform or none },
      { L("Versão"), (p.version or "") ~= "" and p.version or none },
      { L("Tamanho"), (p.size_label and p.size_label ~= "?") and p.size_label or none },
      { L("Desenvolvedor"), (p.author or "") ~= "" and p.author or none },
      { L("Estado"), stt, st == "installed" and T.c.green or (st == "update" and T.c.yellow or nil) },
    } }
    local short = Catalog.text(p, "short")
    sections[#sections + 1] = { title = L("Descrição"), text = short ~= "" and short or L("Sem descrição.") }
    local r = Compat.evaluate(p)
    if r then
      local det = {}
      if r.reason then det[1] = r.reason end
      for _, it in ipairs(r.items or {}) do det[#det + 1] = I18N.tr(it.label) .. ": " .. I18N.tr(it.detail or "") end
      sections[#sections + 1] = { title = L("Compatibilidade"), badge = { Compat.LABEL[r.status], T.c[Compat.COLOR[r.status]] or T.c.dim },
        text = table.concat(det, "\n") }
    end
  end
  CV.draw(self, {
    top = 82, n = #items, sel = self.sel, draw_cover = cover,
    bg_cover = (not p.builtin) and function(x, y, w, h) G.cover(Covers.get(p), p, x, y, w, h, false, App.t) end or nil,
    name = p.name, pills = pills, tags = tags, sections = sections,
  })
end

-- Neon Grid: grade de capas (ui/covergrid.lua) com o port escolhido em destaque
function S:draw_grid()
  local items = self.items
  local function cover(i, x, y, w, h)
    local p = items[i]
    if p.builtin then
      G.rect(x, y, w, h, T.c.bg2, 4)
      local isz = math.min(w, h) * 0.5
      Icons.draw(p.icon, x + (w - isz) / 2, y + (h - isz) / 2, T.c.green, isz / 24)
    else
      G.cover(Covers.get(p), p, x, y, w, h, Covers.is_loading(p), App.t)
    end
  end
  local p = items[self.sel]
  local pills, tags = {}, {}
  if not self:game_catalog() or self.filter ~= "cat:"..p.category_id then
    pills[#pills + 1] = { PortRow.subtitle(p):match("^(.-)  •") or p.category, T.c.accent2 }
  end
  if not p.builtin then
    if p.size_label and p.size_label ~= "?" then pills[#pills + 1] = { p.size_label, T.c.line } end
    if (p.version or "") ~= "" then pills[#pills + 1] = { "v" .. p.version, T.c.line } end
    local b = PortRow.status_badge(p,self.mine)
    if b then tags[#tags + 1] = { b[1], b[2] }
    elseif Catalog.is_new(p) then tags[#tags + 1] = { PortRow.NEW[1], PortRow.NEW[2] } end
    if Favorites.is(p) then tags[#tags + 1] = { L("FAVORITO"), T.c.yellow } end
  else
    tags[#tags + 1] = p.badge or { L("INTEGRADO"), T.c.green }
  end
  local short = p.builtin and (p.short or "") or Catalog.text(p, "short")
  CG.draw(self, {
    top = 82, n = #items, sel = self.sel, draw_cover = cover,
    name = p.name, pills = pills, tags = tags, desc = short ~= "" and short or I18N.tr(L("Sem descrição.")),
    is_new = function(i) return Catalog.is_new(items[i]) and App.status(items[i]) == "none" end,
    badge = function(i)
      local q = items[i]
      if q.builtin then return nil end
      local st = App.status(q)
      return self.mine and PortRow.location(q) and T.c.green or (st == "installed" and T.c.green or (st == "update" and T.c.yellow or nil))
    end,
  })
end

function S:draw()
  local selected=self.items[self.sel]
  if selected and not selected.builtin then Covers.get(selected,true) end
  local right = string.format(L("%d de %d"), #self.items > 0 and self.sel or 0, #self.items)
  local mode = self:game_catalog() and Modes.current()
  local desktop=Modes.desktop()
  if desktop then
    require("ui.file_browser").draw(self,desktop,mode,right)
  else
  G.header(mode and (self:title().."  •  "..Modes.display_label(mode, true)) or self:title(), right)
  self:draw_tabs()
  if mode then
    local cur = self.items[self.sel]
    if cur and mode.id=="themegrid" then self:draw_grid()
    elseif cur and mode.cols then Art.grid(self,mode.cols)
    elseif cur and mode.id=="carousel" then Art.carousel(self)
    elseif cur and mode.id=="showcase" then self:draw_showcase()
    else self:draw_list(); if cur then self:draw_preview() end end
  elseif CG.active() and #self.items > 0 then self:draw_grid()
  elseif CV.active() and #self.items > 0 then self:draw_showcase()
  else self:draw_list();self:draw_preview() end
  end
  if mode then
    local cur=self.items[self.sel]
    local hints = {{"dpad",L("Navegar")}}
    if cur then
      hints[#hints+1] = {"a",L("Detalhes")}
      hints[#hints+1] = {"select",Favorites.is(cur) and L("Desfavoritar") or L("Favoritar")}
    end
    if not self.favs then hints[#hints+1] = {"x",L("Pesquisar")} end
    hints[#hints+1] = {"b",L("Voltar")}
    hints[#hints+1] = {"y",L("Atualizar")}
    hints[#hints+1]={"l3",L("Visualização")}
    if (os.getenv("PORTSSTORE_OFFICIAL_FIRMWARE") or ""):lower()~="pan4" then
      hints[#hints+1]={"r3",L("Grade")}
    end
    G.hints(hints)
    return
  end
  local tabword = self.favs and L("Área") or L("Categoria")
  if self.mine or self.filter == "installed" then
    G.hints({ { "a", L("Detalhes") }, { "x", L("Desinstalar") }, { "select", L("Favorito") }, { "b", L("Voltar") } })
  else
    local cur = self.items[self.sel]
    local hints = { { "a", (cur and cur.builtin) and L("Abrir") or L("Ver detalhes") }, { "select", L("Favorito") }, { "b", L("Voltar") } }
    if not self.favs then
      -- X: ordem de visualizacao (catalogo / A-Z / recem adicionados)
      local SX = require("ui.settings_extra")
      hints[#hints + 1] = { "x", SX.sort_short(require("core.prefs").get("list_sort") or "catalog") }
    end
    hints[#hints + 1] = { "y", L("Atualizar") }
    G.hints(hints)
  end
end

function S:switch_tab(d)
  remember(self)
  self.tab = (self.tab - 1 + d) % #self.tabs + 1
  self.filter = self.tabs[self.tab].id
  self.section = self.tabs[self.tab].section
  self.scroll = 0
  Covers.reset_pending()
  self:refresh(true)
end

function S:action(act)
  local n = #self.items
  if self:game_catalog() then
    if act=="r3" then
      local old=Modes.current().id
      Modes.toggle_grid()
      self.offset=0
      if require("core.stick_clicks").elec then
        print("[r3] catálogo "..old.." -> "..Modes.current().id)
      end
      return
    elseif act=="l3" then
      Modes.toggle_view()
      self.cv_pos=self.sel
      self.offset=0
      self:clamp()
      return
    elseif act=="x" and not self.favs then
      App.push("search")
      return
    elseif act=="up" or act=="down" or act=="left" or act=="right" then
      local mode = Modes.current()
      self.sel = Modes.move(mode,self.sel,n,act,Modes.desktop() and 8 or VISIBLE)
      if mode.id=="carousel" and n>1 and App.animations() then
        local step = (act=="left" or act=="up") and -1 or 1
        self.offset = U.clamp((self.offset or 0)+step,-1,1)
      end
      self:clamp()
      return
    end
  elseif not Modes.desktop() and CG.active() and n > 0 and (act == "up" or act == "down" or act == "left" or act == "right") then
    -- grade de capas: esquerda/direita andam 1, cima/baixo uma fileira
    local c = CG.COLS
    if act == "left" then self.sel = math.max(1, self.sel - 1)
    elseif act == "right" then self.sel = math.min(n, self.sel + 1)
    elseif act == "up" then if self.sel > c then self.sel = self.sel - c end
    else self.sel = math.min(n, self.sel + c) end
    self:clamp()
    return
  end
  local page=Modes.desktop() and 8 or VISIBLE
  if act == "up" and n > 0 then self.sel = (self.sel - 2) % n + 1; self:clamp()
  elseif act == "down" and n > 0 then self.sel = self.sel % n + 1; self:clamp()
  elseif act == "right" and n > 0 then self.sel = math.min(n, self.sel + page); self:clamp()
  elseif act == "left" and n > 0 then self.sel = math.max(1, self.sel - page); self:clamp()
  elseif act == "l1" then self:switch_tab(-1)
  elseif act == "r1" then self:switch_tab(1)
  elseif act == "a" and n > 0 and self.items[self.sel].builtin then App.push(self.items[self.sel].screen, { from = "store" })
  elseif act == "a" and n > 0 then App.push("details", { port = self.items[self.sel], mine=self.mine })
  elseif act == "b" then App.pop()
  elseif act == "select" and n > 0 and self.items[self.sel].builtin then
    App.toast(L("Ferramentas integradas já ficam sempre aqui, em Manutenção."), "info")
  elseif act == "select" and n > 0 then
    local p = self.items[self.sel]
    if p.scoped_instance then
      local cp=p.catalog_id and Catalog.by_id[p.catalog_id]
      if not cp then App.toast(L("Favorito indisponível para este item."),"info");return end
      p=cp
    end
    local on = Favorites.toggle(p)
    App.toast(on and (p.name .. L(" adicionado aos favoritos")) or (p.name .. L(" removido dos favoritos")), "info")
    if self.favs then self:refresh() end
  elseif act == "x" and (self.mine or self.filter == "installed") and n > 0 and not self.items[self.sel].builtin then
    App.ask_uninstall(self.items[self.sel])
  elseif act == "x" and not self.mine and not self:game_catalog() and not self.favs and self.filter ~= "installed" then
    local SX = require("ui.settings_extra")
    local m = SX.cycle_view_sort()
    self:refresh()
    self.sel, self.scroll = 1, 0
    self:clamp()
    App.toast(L("Ordem: ") .. SX.sort_label(m), "info")
  elseif act == "y" then
    App.toast(L("Atualizando catálogo..."), "info")
    App.refresh_catalog(true)
  end
end

return S
