-- Pagina individual do port
local L = require("lib.i18n").L
local I18N = require("lib.i18n")
local Compat = require("core.compat")
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local C = require("config")
local Covers = require("core.covers")
local Manifest = require("core.manifest")
local Catalog = require("core.catalog")
local Favorites = require("core.favorites")
local Downloads = require("core.downloads")
local Cats = require("core.categories")
local Icons = require("ui.icons")

local S = {}
local Stats = require("core.statistics")

local DX, DY, DW, DH = 240, 152, 386, 196 -- caixa da descricao
-- NEON GRID (layout "dashboard"): outra apresentacao, mesmas funcoes
local NX, NY, NW, NH = 180, 204, 448, 182 -- caixa da descricao no NEON GRID
local function neon() return false end -- layout clássico do projeto base em todos os temas   -- dashboard, channels ou carousel

function S:enter(params)
  Manifest.rescan()
  require("core.location_labels").request(Catalog.ports)
  self.port = params.port
  self.mine = params.mine==true
  self.external=self.mine and require("core.my_ports").origin(self.port,Manifest)=="external"
  self.btn = 1
  self.scroll = 0
  self:layout()
end

function S:on_catalog()
  -- o catalogo pode ter sido atualizado: pega a versao nova do mesmo port
  local p = Catalog.by_id[self.port.id]
  if p and not self.external and not self.port.scoped_instance then self.port = p end
  self:layout()
end

function S:resume() self:layout() end
function S:update() if not self.external then Stats.poll_port(self.port) end end
local RATING_LABELS={"Sem avaliações","Crítico / Ruim","Regular","Bom","Muito bom","Obra-prima / Excelente"}
local function rating_eligible(self) return not self.external and Stats.eligible(self.port) end
function S:change_rating(delta)
  local p=self.port
  local current=Stats.my_vote(p.id)
  local value=U.clamp(current+delta,0,5)
  if value~=current and not Stats.vote(p,value) then App.toast(L("Falha ao salvar avaliação."),"warn") end
end
-- Pixel mask rendered with rectangles (independent of font glyphs).
local STAR={"00000100000","00001110000","00001110000","00011111000","11111111111","01111111110","00111111100","00111111100","00111011100","01110001110","01100000110"}
local function stars(x,y,scale,gap,score)
  for i=1,5 do
    local fraction=math.max(0,math.min(1,score-i+1))
    for row,mask in ipairs(STAR) do
      for col=1,#mask do
        if mask:sub(col,col)=="1" then
          local xx=x+(i-1)*(11*scale+gap)+(col-1)*scale
          local yy=y+(row-1)*scale
          G.color(T.c.dim);love.graphics.rectangle("fill",xx,yy,scale,scale)
          local fill=math.max(0,math.min(scale,11*scale*fraction-(col-1)*scale))
          if fill>0 then
            G.color(row<=3 and {1,0.94,0.59,1} or row>=9 and {0.90,0.61,0.14,1} or {1,0.81,0.33,1})
            love.graphics.rectangle("fill",xx,yy,fill,scale)
          end
        end
      end
    end
  end
end
local function centered_fit(font,label,y,color)
  local w=math.min(200,font:getWidth(I18N.tr(label)))
  G.text_fit(font,label,20+math.floor((200-w)/2),y,200,color)
end
function S:draw_rating()
  local p=self.port
  local score=Stats.score(p.id)
  local total=score and score.rating_count or 0
  local average=total>0 and score.rating_sum/total or 0
  stars(34,272,2,4,average)
  local number=score and total>0 and string.format("%.1f",average) or "—"
  if I18N.lang~="en" then number=number:gsub("%.",",") end
  G.text_fit(T.f.small,number,164,275,54,T.c.yellow)
  centered_fit(T.f.small,score and (total==1 and L("1 avaliação") or string.format(L("%d avaliações"),total)) or L("Avaliações indisponíveis"),296,T.c.text)
  G.rect(24,315,192,1,T.c.dim,0,0.6)
  centered_fit(T.f.small,L("Sua avaliação"),319,T.c.dim)
  local vote=Stats.my_vote(p.id)
  G.button_icon("l1",30,339)
  stars(63,340,1.5,3,vote)
  G.button_icon("r1",185,339)
  local label=vote==0 and L("Sem avaliações") or tostring(vote).."/5 · "..L(RATING_LABELS[vote+1])
  centered_fit(T.f.small,label,358,T.c.yellow)
  if Stats.is_pending(p.id) then centered_fit(T.f.pix8,L("Voto pendente"),375,T.c.dim) end
end

--- Espaco REAL ocupado pelos arquivos instalados deste port (script + pasta
--- propria). Nao entram runtimes/bibliotecas do PortMaster nem outros jogos.
function S:calc_size()
  local p = self.port
  self.disk = nil
  if p.scoped_instance then return end
  if App.status(p) == "none" then return end
  local found = Manifest.found(p) or {}
  local items = {}
  for _, n in ipairs(found) do
    if not n:find("/") and not n:find("%.%.") and not C.PROTECTED_NAMES[n:lower()] then
      items[#items + 1] = U.shq(n)
    end
  end
  if #items == 0 then return end
  local out = U.capture("cd " .. U.shq(C.PORTS_DIR) .. " 2>/dev/null && find " .. table.concat(items, " ")
    .. " -type f -exec stat -c '%s' {} + 2>/dev/null") or ""
  local total, files = 0, 0
  for n in out:gmatch("%d+") do total = total + tonumber(n); files = files + 1 end
  self.disk = { bytes = total, files = files }
end

function S:layout()
  local p = self.port
  self:calc_size()
  local LN = {}
  local function head(t) LN[#LN + 1] = { t = t, h = true } end
  local function para(t)
    for _, l in ipairs(G.wrap(T.f.body, t, DW - 28)) do LN[#LN + 1] = { t = l } end
  end
  local function item(k, v)
    for i, l in ipairs(G.wrap(T.f.body, k .. ": " .. v, DW - 40)) do LN[#LN + 1] = { t = l, bullet = i == 1, k = i == 1 and k or nil } end
  end
  -- compatibilidade (resumo; detalhes com Y)
  self.compat = (not p.builtin) and Compat.evaluate(p) or nil
  if self.compat then
    head(L("COMPATIBILIDADE"))
    para(I18N.tr(Compat.LABEL[self.compat.status]) .. ": " .. I18N.tr(self.compat.reason))
    para(I18N.tr(L("Y: ver detalhes da compatibilidade")))
    LN[#LN + 1] = { t = "" }
  end
  head(L("DESCRIÇÃO"))
  local desc = Catalog.text(p, "description")
  para(desc ~= "" and desc or L("Sem descrição."))
  LN[#LN + 1] = { t = "" }
  head(L("INFORMAÇÕES"))
  if (p.platform or "") ~= "" then item(L("Plataforma"), p.platform) end
  item(L("Categoria"), p.category)
  -- espaco ocupado: so numeros reais
  local st = App.status(p)
  if st ~= "none" then
    if self.disk then
      item(L("Espaço ocupado"), U.format_bytes(self.disk.bytes) .. L(" no cartão SD (") .. self.disk.files .. L(" arquivos)"))
    else
      item(L("Espaço ocupado"), L("não foi possível calcular"))
    end
  elseif p.size then
    item(L("Espaço ocupado"), L("não instalado (download de ") .. U.format_bytes(p.size) .. L("; o tamanho instalado aparece após a instalação)"))
  else
    item(L("Espaço ocupado"), L("não instalado (calculado após a instalação)"))
  end
  if p.scoped_instance then
    item(L("Script"),p.target_scripts.."/"..p.instance_script)
    if p.instance_dir then item(L("Pasta"),p.target_data.."/"..p.instance_dir) end
  end
  if (p.origin or "") ~= "" then
    item(L("Origem"), p.origin .. (((p.archive_id or "") ~= "") and (" (" .. p.archive_id .. ")") or ""))
  end
  if (p.file_type or "") ~= "" then item(L("Formato do arquivo"), p.file_type) end
  if p.notes ~= "" then
    LN[#LN + 1] = { t = "" }
    head(L("OBSERVAÇÕES"))
    para(Catalog.text(p, "notes"))
  end
  self.lines = LN
  -- NEON GRID: descricao e observacoes (as informacoes ficam na grade ao lado)
  local NL = {}
  local function npara(t) for _, l in ipairs(G.wrap(T.f.body, t, NW - 28)) do NL[#NL + 1] = { t = l } end end
  NL[#NL + 1] = { t = L("DESCRIÇÃO"), h = true }
  npara(desc ~= "" and desc or L("Sem descrição."))
  if self.compat then
    NL[#NL + 1] = { t = "" }
    NL[#NL + 1] = { t = L("COMPATIBILIDADE"), h = true }
    npara(I18N.tr(Compat.LABEL[self.compat.status]) .. ": " .. I18N.tr(self.compat.reason))
  end
  if p.notes ~= "" then
    NL[#NL + 1] = { t = "" }
    NL[#NL + 1] = { t = L("OBSERVAÇÕES"), h = true }
    npara(Catalog.text(p, "notes"))
  end
  if neon() then
    LN = NL
    self.lines = NL
  end
  self.lh = T.f.body:getHeight() * T.f.body:getLineHeight()
  self.max_lines = math.floor(((neon() and NH or DH) - 20) / self.lh)
  self.scroll = U.clamp(self.scroll, 0, math.max(0, #self.lines - self.max_lines))
end

--- botoes do layout classico: principal, INICIAR (port instalado com script) e VOLTAR
function S:classic_buttons()
  local label, enabled = self:primary()
  local p = self.port
  local installed = App.status(p) ~= "none"
  local list={}
  if installed then
    if p.scoped_instance or App.port_script(p) then list[#list+1]={id="start",label=L("INICIAR"),enabled=true} end
    if not p.builtin then list[#list+1]={id="remove",label=L("REMOVER"),enabled=true,danger=true} end
  end
  list[#list+1]={id="primary",label=label,enabled=enabled}
  if self.external and require("core.external_covers").candidate(p) then
    list[#list+1]={id="cover",label=L("BAIXAR CAPA"),enabled=true}
  end
  list[#list+1]={id="back",label=L("VOLTAR"),enabled=true}
  return list
end
--- "Tempo de jogo: 1h 05min · 3 sessões · última vez 22/11" (so instalado)
function S:playtime_line()
  local p = self.port
  if App.status(p) == "none" and not p.is_local then return nil end
  local PT = require("core.playtime")
  local g = PT.get("port:" .. tostring(p.id))
  if not g or (g.secs or 0) <= 0 then return I18N.tr(L("Tempo de jogo: ainda não jogado pelo hub")) end
  local s = I18N.tr(L("Tempo de jogo: ")) .. PT.format(g.secs)
  s = s .. "  ·  " .. ((g.sessions or 0) == 1 and I18N.tr(L("1 sessão")) or string.format(I18N.tr(L("%d sessões")), g.sessions or 0))
  if g.last then s = s .. "  ·  " .. I18N.tr(L("última vez: ")) .. os.date("%d/%m", g.last) end
  return s
end

function S:primary()
  local p = self.port
  local st = App.status(p)
  if self.external or p.is_local or p.scoped_instance then return L("INSTALADO"), false end
  local pend = Downloads.pending(p.id)
  if pend then return pend.state == "waiting" and L("NA FILA") or L("BAIXANDO"), false end
  if not p.download_url:match("^https?://") then return L("EM BREVE"), false end
  if st == "update" then return L("ATUALIZAR"), true end
  if st == "installed" then return L("REINSTALAR"), true end
  return L("INSTALAR"), true
end

function S:draw()
  if neon() then return self:draw_neon() end
  local p = self.port
  G.header(L("Detalhes do port"))

  -- capa
  local rated=rating_eligible(self)
  if rated then G.cover(Covers.get(p),p,41,56,158,210,Covers.is_loading(p),App.t)
  else G.cover(Covers.get(p), p, 20, 56, 200, 267, Covers.is_loading(p), App.t) end

  -- titulo
  local tl = G.wrap(T.f.h2, p.name, 386)
  local y = 52
  for i = 1, math.min(2, #tl) do
    G.text(T.f.h2, tl[i], DX, y, T.c.text)
    y = y + 24
  end
  y = y + 4
  local x = DX
  x = x + G.tag(p.section == "tools" and L("UTILITÁRIO") or L("JOGO"), x, y, p.section == "tools" and T.c.green or T.c.accent, T.c.bg0, T.f.bodyb) + 6
  x = x + G.tag(U.upper(p.category), x, y, T.c.accent2, T.c.bg0) + 6
  if p.test_type and Cats.TEST_TYPE_BY_ID[p.test_type] then
    x = x + G.tag(Cats.TEST_TYPE_BY_ID[p.test_type].short, x, y, T.c.bg3, T.c.text, T.f.bodyb) + 6
  end
  if (p.platform or "") ~= "" then x = x + G.tag(U.upper(p.platform), x, y, T.c.bg3, T.c.text) + 6 end
  if p.version ~= "" then x = x + G.tag("V" .. U.upper(p.version), x, y, T.c.bg3, T.c.text) + 6 end
  if p.size_label ~= "?" then x = x + G.tag(p.size_label, x, y, T.c.bg3, T.c.text) + 6 end
  if App.status(p) ~= "none" then G.tag(L("INSTALADO"), x, y, T.c.green, T.c.bg0) end

  -- status
  local st = App.status(p)
  local sy = y + 28
  local stc, stt
  if st == "installed" then
    stc, stt = T.c.green, L("Instalado") .. (Manifest.installed_version(p) and (" (v" .. Manifest.installed_version(p) .. ")") or "")
  elseif st == "update" then
    stc, stt = T.c.yellow, L("Atualização disponível: v") .. (Manifest.installed_version(p) or "?") .. " → v" .. p.version
  else
    stc, stt = T.c.dim, L("Não instalado")
  end
  local loc=require("core.location_labels").label(p)
  if loc then stt=(st=="none" and L("Instalado") or stt).." • "..loc;stc=st=="update" and T.c.yellow or T.c.green end
  G.color(stc); love.graphics.circle("fill", DX + 5, sy + 8, 4)
  G.text_fit(T.f.small, stt, DX + 16, sy, DW - 16, stc)
  local found, by = Manifest.found(p)
  if found then
    local where = (by == "hub" and L("Instalado pelo hub: ") or L("Encontrado no console: ")) .. table.concat(found, ", ")
    G.text_fit(T.f.small, where, DX + 16, sy + 15, DW - 16, T.c.faint)
  end

  -- descricao (rolavel)
  G.panel(DX, DY, DW, DH, { bg = T.c.bg1 })
  G.clip(DX + 2, DY + 2, DW - 4, DH - 4)
  local ty = DY + 10
  for i = self.scroll + 1, math.min(#self.lines, self.scroll + self.max_lines) do
    local l = self.lines[i]
    if l.h then
      G.text(T.f.pix8, l.t, DX + 14, ty + 5, T.c.accent2)
    elseif l.k then
      -- "Rotulo: valor" com o rotulo apagado
      G.color(T.c.accent); love.graphics.rectangle("fill", DX + 16, ty + 8, 4, 4)
      local kw = T.f.body:getWidth(l.k .. ": ")
      G.text(T.f.body, l.k .. ":", DX + 26, ty, T.c.dim)
      G.text(T.f.body, l.t:sub(#l.k + 3), DX + 26 + kw, ty, T.c.text)
    else
      G.text(T.f.body, l.t, DX + (l.bullet == false and 26 or 14), ty, T.c.text)
    end
    ty = ty + self.lh
  end
  G.unclip()
  if #self.lines > self.max_lines then
    local track = DH - 12
    local h = math.max(16, track * self.max_lines / #self.lines)
    local yy = DY + 6 + (track - h) * (self.scroll / (#self.lines - self.max_lines))
    G.rect(DX + DW - 6, yy, 3, h, T.c.accent2, 1, 0.7)
  end

  -- aviso de arquivos do jogo
  local by = DY + DH + 12
  local ry = rated and 405 or 334
  if self.compat then
    local r = self.compat
    local col = T.c[Compat.COLOR[r.status]] or T.c.dim
    local label = Compat.LABEL[r.status]
    local tw = T.f.pix8:getWidth(I18N.tr(label)) + 12
    G.tag(label, 20 + (200 - tw) / 2, rated and 388 or 330, col, T.c.bg0)
    ry = rated and 409 or 356
  end
  if p.requires_files then
    G.rect(20, ry, 200, rated and 34 or 46, T.c.yellow, 6, 0.14)
    G.frame(20, ry, 200, rated and 34 or 46, T.c.yellow, 6)
    G.text(T.f.small, L("Requer arquivos do\njogo original"), 30, ry + (rated and 1 or 6), T.c.yellow)
  end

  if rated then self:draw_rating() end
  -- botoes
  local buttons = self:classic_buttons()
  self.btn=U.clamp(self.btn or 1,1,#buttons)
  local widths={}
  for i=1,#buttons do widths[i]=math.floor((DW-(#buttons-1)*6)/#buttons) end
  -- texto: fonte grande quando todos cabem; senao a pixelada menor em todos
  local f = T.f.pix16
  for i, b in ipairs(buttons) do
    if T.f.pix16:getWidth(I18N.tr(b.label)) > widths[i] - 12 then f = T.f.pix8 end
  end
  local bx = DX
  for i, b in ipairs(buttons) do
    local w = widths[i]
    local on = i == self.btn
    local c = (not b.enabled) and T.c.faint or (b.id == "back" and T.c.accent2 or (b.danger and T.c.red or T.c.accent))
    local ty = by + math.floor((40 - f:getHeight()) / 2)
    if on then
      G.rect(bx - 3, by - 3, w + 6, 46, c, 9, App.pulse(0.3, 0.15, 5))
      G.rect(bx, by, w, 40, c, 8)
      G.text(f, b.label, bx, ty, T.c.bg0, "center", w)
    else
      G.rect(bx, by, w, 40, T.c.bg2, 8)
      G.frame(bx, by, w, 40, c, 8)
      G.text(f, b.label, bx, ty, c, "center", w)
    end
    bx = bx + w + 6
  end
  local info = p.is_local and (L("Instalado em ") .. C.PORTS_DIR .. L(" (fora do catálogo)"))
    or (p.download_url:match("^https?://") and (L("Destino: ") .. C.PORTS_DIR)
    or L("O link de download deste port ainda não foi cadastrado."))
  -- instalado: no lugar do destino, o tempo de jogo deste port
  local ptl = self:playtime_line()
  if ptl then
    Icons.draw("set_clock", DX - 2, by + 45, T.c.accent, 0.75)
    G.text_fit(T.f.small, ptl, DX + 18, by + 48, DW - 18, T.c.text)
  else
    G.text_fit(T.f.small, info, DX, by + 48, DW, T.c.faint)
  end

  if Favorites.is(p) then
    Icons.draw("generic", 20 + 200 - 30, 62, T.c.yellow, 1)
  end
  local hs = { { "a", L("Confirmar") }, { "select", Favorites.is(p) and L("Desfavoritar") or L("Favoritar") } }
  if self.compat then hs[#hs + 1] = { "y", L("Compatibilidade") } end
  if not self.external and Stats.eligible(p) then hs[#hs+1]={"l1r1",L("Avaliar port")} end
  hs[#hs + 1] = { "b", L("Voltar") }
  hs[#hs + 1] = { "dpad", L("Rolar / escolher") }
  G.hints(hs)
end

-- ---------------------------------------------------------------------------
-- NEON GRID: capa em destaque, grade de informacoes, descricao e acoes
-- (Instalar / Iniciar / Remover / Favoritar) conforme o estado do port
-- ---------------------------------------------------------------------------
function S:neon_buttons()
  local p = self.port
  local label, enabled = self:primary()
  local installed = App.status(p) ~= "none"
  local list = {}
  if installed then
    -- instalado: Iniciar, Desinstalar, Reinstalar/Atualizar (e Favoritar)
    list[#list + 1] = { id = "start", label = L("INICIAR"), enabled = App.port_script(p) ~= nil }
    list[#list + 1] = { id = "remove", label = L("DESINSTALAR"), enabled = not p.builtin, danger = true }
    list[#list + 1] = { id = "primary", label = label, enabled = enabled }
  else
    list[#list + 1] = { id = "primary", label = label, enabled = enabled }

  end
  list[#list + 1] = { id = "fav", label = Favorites.is(p) and L("DESFAVORITAR") or L("FAVORITAR"), enabled = not p.builtin }
  return list
end

local function info_cell(k, v, x, y, w)
  G.text(T.f.pix8, k, x, y, T.c.faint)
  G.text_fit(T.f.small, v, x, y + 11, w, T.c.text)
end

function S:draw_neon()
  local p = self.port
  G.header(L("Detalhes do port"))
  local acc = p.section == "tools" and T.c.green or T.c.accent
  -- capa em destaque com moldura neon
  local cx, cy, cw, ch = 16, 52, 150, 200
  G.rect(cx - 4, cy - 4, cw + 8, ch + 8, T.c.bg1, 9)
  G.cover(Covers.get(p), p, cx, cy, cw, ch, Covers.is_loading(p), App.t)
  G.frame(cx - 2, cy - 2, cw + 4, ch + 4, acc, 8, 2, App.animations() and App.pulse(0.7, 0.25, 2.2) or 0.9)
  if Favorites.is(p) then Icons.draw("set_favorites", cx + cw - 26, cy + 6, T.c.yellow, 0.85) end
  -- nome e etiquetas
  local tx, tw = NX, NW
  local tl = G.wrap(T.f.h2, p.name, tw)
  local y = 48
  for i = 1, math.min(2, #tl) do G.text(T.f.h2, tl[i], tx, y, T.c.text); y = y + 24 end
  y = y + 2
  local x = tx
  x = x + G.tag(p.section == "tools" and L("UTILITÁRIO") or L("JOGO"), x, y, acc, T.c.bg0, T.f.bodyb) + 6
  if self.compat then
    local col = T.c[Compat.COLOR[self.compat.status]] or T.c.dim
    x = x + G.tag(Compat.LABEL[self.compat.status], x, y, col, T.c.bg0) + 6
  end
  if p.version ~= "" then G.tag("V" .. U.upper(p.version), x, y, T.c.bg3, T.c.text) end
  -- grade de informacoes (so dados reais; "nao informado" quando o catalogo nao traz)
  local gy = y + 30
  local cwid = (tw - 12) / 3
  local st = App.status(p)
  local stt
  if p.builtin then stt = L("Ferramenta do hub")
  elseif st == "installed" then stt = L("Instalado") .. (Manifest.installed_version(p) and (" (v" .. Manifest.installed_version(p) .. ")") or "")
  elseif st == "update" then stt = L("Atualização disponível")
  else stt = L("Não instalado") end
  local loc=require("core.location_labels").label(p)
  if loc then stt=(st=="none" and L("Instalado") or stt).." • "..loc end
  local ptg = require("core.playtime").get("port:" .. tostring(p.id))
  if ptg then stt = require("lib.i18n").tr(stt) .. "  ·  " .. require("core.playtime").format(ptg.secs) end
  local none = L("não informado")
  local cells = {
    { L("PLATAFORMA"), (p.platform or "") ~= "" and p.platform or none },
    { L("CATEGORIA"), p.category },
    { L("TAMANHO"), (p.size_label and p.size_label ~= "?") and p.size_label or none },
    { L("DESENVOLVEDOR"), (p.author or "") ~= "" and p.author or none },
    { L("COMPATIBILIDADE"), self.compat and Compat.LABEL[self.compat.status] or none },
    { L("ESTADO"), stt },
  }
  G.rect(tx, gy - 4, tw, 74, T.c.bg1, 6, 0.9)
  for i, c in ipairs(cells) do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    info_cell(c[1], c[2], tx + 10 + col * (cwid + 2), gy + 2 + row * 34, cwid - 12)
  end
  -- descricao (rolavel)
  G.panel(NX, NY, NW, NH, { bg = T.c.bg1 })
  G.clip(NX + 2, NY + 2, NW - 4, NH - 4)
  local ty = NY + 10
  for i = self.scroll + 1, math.min(#self.lines, self.scroll + self.max_lines) do
    local l = self.lines[i]
    if l.h then G.text(T.f.pix8, l.t, NX + 14, ty + 5, T.c.accent)
    else G.text(T.f.body, l.t, NX + 14, ty, T.c.text) end
    ty = ty + self.lh
  end
  G.unclip()
  if #self.lines > self.max_lines then
    local track = NH - 12
    local h = math.max(16, track * self.max_lines / #self.lines)
    local yy = NY + 6 + (track - h) * (self.scroll / (#self.lines - self.max_lines))
    G.rect(NX + NW - 6, yy, 3, h, T.c.accent, 1, 0.7)
  end
  -- coluna da capa: origem e aviso de arquivos do jogo
  local ly = cy + ch + 12
  local found, by = Manifest.found(p)
  if found then
    G.text_fit(T.f.small, by == "hub" and L("Instalado pelo hub") or L("Encontrado no console"), cx, ly, cw, T.c.green)
    ly = ly + 16
  end
  if p.requires_files then
    G.rect(cx, ly, cw, 46, T.c.yellow, 6, 0.14)
    G.frame(cx, ly, cw, 46, T.c.yellow, 6)
    G.text(T.f.small, L("Requer arquivos do\njogo original"), cx + 8, ly + 6, T.c.yellow)
  end
  -- acoes
  local btns = self:neon_buttons()
  self.nbtn = U.clamp(self.nbtn or 1, 1, #btns)
  local bx, by2 = 16, 396
  local gap = 8
  local bw = (T.W - 32 - gap * (#btns - 1)) / #btns
  for i, b in ipairs(btns) do
    local on = i == self.nbtn
    local c = (not b.enabled) and T.c.faint or (b.danger and T.c.red or T.c.accent)
    if on then
      G.rect(bx - 2, by2 - 2, bw + 4, 42, c, 9, App.animations() and App.pulse(0.35, 0.15, 4) or 0.4)
      G.rect(bx, by2, bw, 38, b.enabled and c or T.c.bg2, 8)
      G.text(T.f.pix8, b.label, bx, by2 + 15, b.enabled and T.c.bg0 or T.c.faint, "center", bw)
    else
      G.rect(bx, by2, bw, 38, T.c.bg1, 8)
      G.frame(bx, by2, bw, 38, c, 8, 1)
      G.text(T.f.pix8, b.label, bx, by2 + 15, c, "center", bw)
    end
    bx = bx + bw + gap
  end
  local hs = { { "dpad", L("Escolher / rolar") }, { "a", L("Confirmar") } }
  if self.compat then hs[#hs + 1] = { "y", L("Compatibilidade") } end
  hs[#hs + 1] = { "select", Favorites.is(p) and L("Desfavoritar") or L("Favoritar") }
  hs[#hs + 1] = { "b", L("Voltar") }
  G.hints(hs)
end

function S:neon_action(act)
  local btns = self:neon_buttons()
  local n = #btns
  self.nbtn = U.clamp(self.nbtn or 1, 1, n)
  if act == "left" then self.nbtn = math.max(1, self.nbtn - 1); return true end
  if act == "right" then self.nbtn = math.min(n, self.nbtn + 1); return true end
  if act ~= "a" then return false end
  local b = btns[self.nbtn]
  if not b.enabled then
    if b.id == "start" then
      App.toast(App.status(self.port) == "none" and L("Instale o port para poder iniciá-lo pelo hub.")
        or L("Não encontrei o script deste port na pasta de ports."), "warn")
    elseif b.id == "remove" then
      App.toast(L("Este port não está instalado."), "info")
    elseif b.id == "primary" then
      return false   -- mesmo aviso do botao principal classico
    end
    return true
  end
  if b.id == "start" then App.launch_port(self.port); return true end
  if b.id == "remove" then App.ask_uninstall(self.port); return true end
  if b.id == "fav" then return self:action("select") or true end
  return false        -- primario: segue o fluxo normal de instalar
end

function S:action(act)
  if (act=="l1" or act=="r1") and rating_eligible(self) then self:change_rating(act=="l1" and -1 or 1);return end
  if neon() and self:neon_action(act) then return end
  if neon() and act == "a" then self.btn = 1 end
  if act == "select" then
    local on = Favorites.toggle(self.port)
    App.toast(on and (self.port.name .. L(" adicionado aos favoritos")) or (self.port.name .. L(" removido dos favoritos")), "info")
    return
  end
  if act == "y" and self.compat then App.push("compat", { port = self.port }); return end
  local cb = self:classic_buttons()
  self.btn = U.clamp(self.btn or 1, 1, #cb)
  if act == "left" then self.btn = math.max(1, self.btn - 1)
  elseif act == "right" then self.btn = math.min(#cb, self.btn + 1)
  elseif act == "up" then self.scroll = math.max(0, self.scroll - 1)
  elseif act == "down" then self.scroll = math.min(math.max(0, #self.lines - self.max_lines), self.scroll + 1)
  elseif act == "l1" then self.scroll = math.max(0, self.scroll - self.max_lines)
  elseif act == "r1" then self.scroll = math.min(math.max(0, #self.lines - self.max_lines), self.scroll + self.max_lines)
  elseif act == "b" then App.pop()
  elseif act == "a" then
    local cur = cb[self.btn]
    if cur and cur.id == "back" then App.pop(); return end
    if cur and cur.id == "cover" then
      require("core.external_covers").download(self.port,function(ok)
        App.toast(ok and L("Capa baixada") or L("Capa indisponível"),ok and "ok" or "warn")
        self:layout()
      end)
      return
    end
    if cur and cur.id=="primary" and (self.external or self.port.is_local or self.port.scoped_instance) then return end
    if cur and cur.id == "start" then App.launch_port(self.port); return end
    if cur and cur.id == "remove" then App.ask_uninstall(self.port); return end
    local _, enabled = self:primary()
    if not enabled and Downloads.pending(self.port.id) then
      App.toast(self.port.name .. L(" já está na Central de Downloads."), "info")
      return
    end
    if not enabled then
      App.toast(self.port.is_local and L("Este port foi instalado fora da loja e já está no console.")
        or L("Este port ainda não tem link de download."), "warn")
      return
    end
    local p = self.port
    App.choose_install_destination(p,function(opts)
    App.update_free_space()
    if p.size and App.free and App.free < p.size + C.SPACE_MARGIN then
      App.show_dialog({
        title = L("Espaço insuficiente"),
        kind = "error",
        body = string.format(L("O download precisa de pelo menos %s livres (mais o espaço para extrair).\nLivre agora: %s."),
          U.format_bytes(p.size + C.SPACE_MARGIN), U.format_bytes(App.free)),
      })
      return
    end
    local st = App.status(p)
    if st ~= "none" then
      local found = Manifest.found(p) or {}
      local list = {}
      for i, n in ipairs(found) do
        if i > 3 then list[#list + 1] = string.format(L("… e mais %d"), #found - 3); break end
        list[#list + 1] = "• " .. C.PORTS_DIR .. "/" .. n
      end
      local title, intro
      if st == "update" then
        title = L("Atualização disponível")
        intro = string.format(L("%s já está no seu console (v%s). A versão do catálogo é v%s."),
          p.name, Manifest.installed_version(p) or "?", p.version)
      else
        title = L("Jogo já instalado")
        intro = p.name .. L(" já está instalado no seu console.")
      end
      App.show_dialog({
        title = title,
        kind = "warn",
        body = intro .. "\n" .. table.concat(list, "\n")
          .. L("\n\nSe clicar em OK, o port será baixado, extraído e instalado novamente. Seus saves e arquivos extras serão mantidos."),
        buttons = {
          { label = "OK", fn = function() opts.preapproved=true;App.install(p,opts) end },
          { label = L("CANCELAR") },
        },
        sel = 2,
      })
      return
    end
    App.install(p,opts)
    end)
  end
end

return S
