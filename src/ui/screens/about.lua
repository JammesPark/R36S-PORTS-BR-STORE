-- =============================================================================
--  Sobre o projeto
--  Topo fixo: logo do app + versao | botao "Grupo no Telegram" | logo do desenvolvedor
--  Abaixo: texto de apresentacao rolavel (cima/baixo, L1/R1), dados do catalogo
--  e o aviso de direitos autorais no final.
--  A = Grupo no Telegram (navegador, se existir; senao QR Code + endereco) | B = voltar
-- =============================================================================
local L = require("lib.i18n").L
local I18N = require("lib.i18n")
local T = require("ui.theme")
local G = require("ui.gfx")
local U = require("lib.util")
local C = require("config")
local Catalog = require("core.catalog")
local lg = love.graphics

local S = {}

local CHANNEL_NAME = "@r36sportsromstorebr"
local CHANNEL_URL = "https://t.me/r36sportsromstorebr"
local CHANNEL_SHORT = "t.me/r36sportsromstorebr"

-- Apoio ao projeto (START): pagina de doacao do LivePix (o QR abre o link no celular)
local PIX_PAYLOAD = "https://livepix.gg/jammespark"
-- Traduza cada trecho no idioma ativo ANTES de concatenar e quebrar linhas.
-- O modulo e carregado uma vez; nao guarde textos traduzidos no carregamento.
local function pix_text()
  return L("Esta loja é gratuita. Se ela ajudou você, considere apoiar o desenvolvimento da R36S PORTS STORE.")
end
local PIX_HOW = "Leia o QR Code com a câmera do celular para abrir livepix.gg/jammespark. Escolha o valor e conclua o apoio no site. Este não é um QR Pix de pagamento direto."

local TITLE = "Sobre o R36S PORTS STORE"
local PARAGRAPHS = {
  "James Park - Lukaz Alves",
  "Baseado no R36S PORT HUB, por Lag do Lira",
  "O R36S PORTS STORE é um projeto independente desenvolvido para ampliar as possibilidades do console portátil R36S.",
  "Mais do que uma plataforma para descobrir e baixar ports de jogos, o projeto busca reunir em um único ambiente recursos que facilitem o uso, o gerenciamento, a manutenção, a personalização e o aproveitamento do console.",
  "A proposta é oferecer uma experiência prática e organizada, disponibilizando ferramentas para diagnóstico do sistema, testes de controles, gerenciamento de arquivos, conectividade, transferência de dados, informações do dispositivo e muito mais.",
  "O R36S PORTS STORE está em constante evolução, com a intenção de incorporar novos recursos e funcionalidades que tornem o console ainda mais versátil.",
}
local MOTTO = "FEITO PELA COMUNIDADE, PARA A COMUNIDADE!"
local DISCLAIMER = {
  "Este projeto é uma iniciativa independente, criada por fãs e para fãs do console R36S. Não possui vínculo oficial com os fabricantes do dispositivo, com o PortMaster ou com os desenvolvedores dos jogos e ports disponibilizados por terceiros.",
  "Não somos proprietários dos jogos, ports ou demais conteúdos de terceiros. Seus direitos pertencem aos respectivos desenvolvedores e detentores de propriedade intelectual.",
  "Não nos responsabilizamos pela criação, funcionamento, conteúdo ou distribuição de projetos de terceiros. Respeite as licenças e os direitos autorais aplicáveis a cada projeto.",
}

local VIEW_X, VIEW_Y, VIEW_W, VIEW_H = 20, 174, T.W - 40, 264
local TEXT_W = VIEW_W - 44

-- logo do desenvolvedor (imagem fornecida, proporcoes originais)
local dev_logo
local function get_dev_logo()
  if dev_logo == nil then
    local ok, img = pcall(lg.newImage, "assets/logo/dev_logo.png")
    dev_logo = ok and img or false
    if dev_logo then dev_logo:setFilter("linear", "linear") end
  end
  return dev_logo or nil
end

function S:enter(p)
  self.scroll = 0
  self.qr = nil          -- matriz do QR Code (gerada so quando o usuario pede)
  self.show_qr = false
  self:layout()
  if p and p.community then self:open_channel() end
end

--- monta a lista de blocos do conteudo rolavel (texto quebrado para a largura)
function S:layout()
  local blocks = {}
  local function add(kind, font, text, color, gap)
    local lines = G.wrap(font, L(text), TEXT_W)
    blocks[#blocks + 1] = { kind = kind, font = font, lines = lines, color = color, gap = gap or 0 }
  end
  add("text", T.f.h3, TITLE, T.c.accent2, 6)
  for _, p in ipairs(PARAGRAPHS) do add("text", T.f.body, p, T.c.text, 10) end
  add("text", T.f.pix8, MOTTO, T.c.accent, 16)
  blocks[#blocks + 1] = { kind = "info", gap = 16 }
  add("text", T.f.pix8, L("AVISO"), T.c.yellow, 6)
  for i, p in ipairs(DISCLAIMER) do add("text", T.f.small, p, T.c.dim, i < #DISCLAIMER and 6 or 0) end
  -- altura total
  local h = 10
  for _, b in ipairs(blocks) do
    if b.kind == "info" then
      b.h = 4 * G.step(T.f.small, 17)
    else
      local lh = b.font:getHeight() * b.font:getLineHeight()
      if b.font == T.f.pix8 then lh = 14 end
      b.lh = lh
      b.h = #b.lines * lh
    end
    h = h + b.h + b.gap
  end
  self.blocks = blocks
  self.content_h = h + 6
  self.max_scroll = math.max(0, self.content_h - VIEW_H)
  self.scroll = math.min(self.scroll or 0, self.max_scroll)
end

local telegram_image
local function telegram_icon(x,y,w,h)
  if telegram_image == nil then
    local ok,img=pcall(lg.newImage,"assets/icons/telegram_official.png")
    telegram_image=ok and img or false
    if telegram_image then telegram_image:setFilter("linear","linear") end
  end
  local size=math.min(w,h)
  if telegram_image then
    local iw,ih=telegram_image:getDimensions()
    lg.setColor(1,1,1,1)
    lg.draw(telegram_image,x+(w-size)/2,y+(h-size)/2,0,size/iw,size/ih)
  end
end

function S:draw()
  G.header(L("Sobre o projeto"))

  -- topo fixo: logo do app, botao do canal, logo do desenvolvedor
  G.panel(20, 50, T.W - 40, 118, { bg = T.c.bg1 })
  G.logo(30, 56, "about")
  G.text(T.f.pix8, L("VERSÃO ") .. C.VERSION, 34, 151, T.c.yellow)

  -- botao Grupo no Telegram (selecionavel com A): cartao pequeno, sempre no tamanho padrao
  T.with_base_fonts(self.draw_channel, self)

  -- conteudo rolavel
  self:draw_content()
end

function S:draw_channel()
  local bx, by, bw, bh = 300, 74, 308, 68
  local pulse = App.pulse(0.25, 0.15, 4)
  G.rect(bx - 3, by - 3, bw + 6, bh + 6, T.c.accent, 12, pulse)
  G.rect(bx, by, bw, bh, T.c.bg3, 10)
  G.frame(bx, by, bw, bh, T.c.accent, 10, 2)
  telegram_icon(bx + 14, by + 13, 46, 46)
  G.text_fit(T.f.bodyb, L("Grupo no Telegram"), bx + 72, by + 9, bw - 84, T.c.text)
  G.text_fit(T.f.small, CHANNEL_SHORT, bx + 72, by + 30, bw - 84, T.c.dim)
  G.button_icon("a", bx + 72, by + 47)
  G.text(T.f.small, L("Abrir grupo"), bx + 94, by + 48, T.c.faint)
  -- START: apoio ao projeto (em destaque)
  local sx = math.max(bx + 168, bx + 94 + T.f.small:getWidth(L("Abrir grupo")) + 12)
  local sw = G.button_icon("start", sx, by + 47, T.c.yellow)
  -- textos longos (ex.: russo) nao passam da borda do cartao
  local ax, aw = sx + sw + 5, bx + bw - 10 - (sx + sw + 5)
  local af = (T.f.bodyb:getWidth(I18N.tr(L("Apoiar"))) <= aw) and T.f.bodyb or T.f.small
  G.text_fit(af, L("Apoiar"), ax, by + (af == T.f.bodyb and 45 or 48), aw, T.c.yellow)
end

function S:draw_content()
  G.panel(VIEW_X, VIEW_Y, VIEW_W, VIEW_H, { bg = T.c.bg1 })
  G.clip(VIEW_X + 2, VIEW_Y + 2, VIEW_W - 4, VIEW_H - 4)
  local y = VIEW_Y + 10 - self.scroll
  local x = VIEW_X + 20
  for _, b in ipairs(self.blocks) do
    if y + b.h >= VIEW_Y and y <= VIEW_Y + VIEW_H then
      if b.kind == "info" then
        G.rect(x, y - 8, TEXT_W, 1, T.c.line)
        local info = {
          { L("Pasta de ports"), C.PORTS_DIR },
          { L("Catálogo"), Catalog.source_label() .. " (" .. string.format(L("%d ports"), #Catalog.ports) .. ")" },
          { L("Fonte online"), Catalog.remote_url or L("não configurada") },
          { L("Atualizado em"), Catalog.updated ~= "" and Catalog.updated or "—" },
        }
        local st = G.step(T.f.small, 17)
        for i, row in ipairs(info) do
          G.text_fit(T.f.small, row[1], x, y + (i - 1) * st, 114, T.c.faint)
          G.text_fit(T.f.small, row[2], x + 120, y + (i - 1) * st, TEXT_W - 120, T.c.dim)
        end
      else
        for i, l in ipairs(b.lines) do
          G.text(b.font, l, x, y + (i - 1) * b.lh, b.color)
        end
      end
    end
    y = y + b.h + b.gap
  end
  G.unclip()
  -- barra de rolagem
  if self.max_scroll > 0 then
    local track = VIEW_H - 12
    local hh = math.max(24, track * VIEW_H / self.content_h)
    local yy = VIEW_Y + 6 + (track - hh) * (self.scroll / self.max_scroll)
    G.rect(VIEW_X + VIEW_W - 8, yy, 3, hh, T.c.accent2, 1, 0.7)
  end

  G.hints({ { "a", L("Grupo no Telegram") }, { "start", L("Apoiar o projeto") }, { "dpad", L("Rolar") }, { "b", L("Voltar") } })

  if self.show_qr then
    if self.qr_big and self.qr then self:draw_qr_big(self.qr) else T.with_base_fonts(self.draw_qr,self) end
  end
  if self.show_pix then
    if self.pix_big and self.pix_qr then self:draw_qr_big(self.pix_qr) else T.with_base_fonts(self.draw_pix,self) end
  end
end

--- QR Code centralizado com zona de silencio (modulos inteiros)
local function draw_qr_matrix(qr, x, y, max)
  local n = #qr
  local m = math.max(1, math.floor(max / (n + 8)))
  local size = (n + 8) * m
  lg.setColor(1, 1, 1, 1)
  lg.rectangle("fill", x, y, size, size)
  lg.setColor(0, 0, 0, 1)
  for cx = 1, n do
    for cy = 1, n do
      if qr[cx][cy] > 0 then lg.rectangle("fill", x + (cx + 3) * m, y + (cy + 3) * m, m, m) end
    end
  end
  return size
end

--- Janela de apoio (Pix)
function S:draw_pix()
  G.rect(0, 0, T.W, T.H, T.c.black, 0, 0.75)
  local w = 600
  local qrw = 236
  local tw = w - 44 - qrw - 20
  -- mede o texto antes (a altura muda com o tamanho da fonte escolhido)
  local lh_body = math.ceil(T.f.body:getHeight() * 1.05)
  local lh_small = math.ceil(T.f.small:getHeight() * 1.05)
  local body = G.wrap(T.f.body, pix_text(), tw)
  local how = G.wrap(T.f.small, L(PIX_HOW), tw)
  local thanks_h = T.f.bodyb:getHeight()
  local text_h = #body * lh_body + 10 + 24 + #how * lh_small + 10 + thanks_h
  local content_h = math.max(qrw, text_h)
  local h = math.min(T.H - 20, math.max(330, 56 + content_h + 44))
  local x, y = (T.W - w) / 2, (T.H - h) / 2 - 6
  G.panel(x, y, w, h, { bg = T.c.bg1, border = T.c.yellow, lw = 2, r = 10 })
  G.rect(x, y, w, 6, T.c.yellow, 3)
  G.text(T.f.pix16, L("APOIE O PROJETO"), x + 22, y + 22, T.c.yellow)
  local size = 0
  if self.pix_qr then
    size = draw_qr_matrix(self.pix_qr, x + 22, y + 54, qrw)
  else
    G.text(T.f.body, L("Não foi possível gerar o QR Code."), x + 22, y + 120, T.c.red, "left", 230)
  end
  local tx = x + 22 + math.max(size, qrw) + 20
  local ty = y + 56
  for _, l in ipairs(body) do
    G.text(T.f.body, l, tx, ty, T.c.text)
    ty = ty + lh_body
  end
  ty = ty + 10
  G.text_fit(T.f.bodyb,"James Park • livepix.gg/jammespark",tx,ty,tw,T.c.accent2)
  ty = ty + 24
  for _, l in ipairs(how) do
    G.text(T.f.small, l, tx, ty, T.c.dim)
    ty = ty + lh_small
  end
  -- "Obrigado" sempre abaixo do texto (nunca por cima), acima da barra de botoes
  local thy = math.max(ty + 10, y + h - 44 - thanks_h - 6)
  thy = math.min(thy, y + h - 36 - thanks_h)
  G.text(T.f.bodyb, L("Obrigado pelo apoio!"), tx, thy, T.c.accent)
  if self.pix_qr then
    G.button_icon("a", x + 22, y + h - 30)
    G.text(T.f.small, L("Ampliar QR Code"), x + 44, y + h - 29, T.c.dim)
  end
  G.button_icon("b", x + w - 110, y + h - 30)
  G.text(T.f.small, L("Fechar"), x + w - 88, y + h - 29, T.c.dim)
end

--- QR Code de apoio em tela cheia (fundo branco, modulos grandes: mais facil
--- para a camera do celular ler na tela pequena do console)
function S:draw_qr_big(qr)
  lg.setColor(1, 1, 1, 1)
  lg.rectangle("fill", 0, 0, T.W, T.H)
  local n = #qr
  local m = math.max(1, math.floor(430 / (n + 8)))
  local size = (n + 8) * m
  local qx, qy = math.floor((T.W - size) / 2), 6
  draw_qr_matrix(qr, qx, qy, size)
  local hint = I18N.tr(L("Aponte a câmera do celular para o QR Code")) .. "   •   " .. I18N.tr(L("A/B: voltar"))
  G.text(T.f.small, hint, 0, qy + size + 10, { 0.25, 0.25, 0.25, 1 }, "center", T.W)
end

--- START nesta tela: abre a janela de apoio (em vez da Central de Downloads)
function S:on_start()
  self.show_qr = false
  if not self.pix_qr then
    local ok, qrlib = pcall(require, "lib.qrencode")
    if ok then
      local okq, tab = qrlib.qrcode(PIX_PAYLOAD)
      if okq and type(tab) == "table" then self.pix_qr = tab end
    end
  end
  self.show_pix = not self.show_pix
  self.pix_big = false
end

--- Janela com QR Code e endereco (console sem navegador)
function S:draw_qr()
  G.rect(0, 0, T.W, T.H, T.c.black, 0, 0.7)
  local w, h = 520, 330
  local x, y = (T.W - w) / 2, (T.H - h) / 2
  G.panel(x, y, w, h, { bg = T.c.bg1, border = T.c.accent, lw = 2, r = 10 })
  G.rect(x, y, w, 6, T.c.accent, 3)
  telegram_icon(x + 22, y + 22, 34, 24)
  G.text_fit(T.f.pix16, L("GRUPO NO TELEGRAM"), x + 66, y + 26, w-88, T.c.text)
  -- QR Code: modulos inteiros, com margem branca (zona de silencio)
  local qr = self.qr
  if qr then
    local n = #qr
    local m = math.floor(200 / (n + 8))
    local size = (n + 8) * m
    local qx, qy = x + 24, y + 66
    lg.setColor(1, 1, 1, 1)
    lg.rectangle("fill", qx, qy, size, size)
    lg.setColor(0, 0, 0, 1)
    for cx = 1, n do
      for cy = 1, n do
        if qr[cx][cy] > 0 then
          lg.rectangle("fill", qx + (cx + 3) * m, qy + (cy + 3) * m, m, m)
        end
      end
    end
    local tx = qx + size + 20
    local tw = x + w - 24 - tx
    G.text_fit(T.f.bodyb, CHANNEL_NAME, tx, qy, tw, T.c.text)
    G.text_fit(T.f.body, CHANNEL_SHORT, tx, qy + 22, tw, T.c.accent2)
    G.text(T.f.small, L(self.qr_msg or ""), tx, qy + 52, T.c.dim, "left", tw)
  else
    G.text(T.f.body, L("Acesse pelo celular ou computador:\n") .. CHANNEL_URL, x + 24, y + 80, T.c.text, "left", w - 48)
    G.text(T.f.small, L(self.qr_msg or ""), x + 24, y + 140, T.c.dim, "left", w - 48)
  end
  if qr then
    G.button_icon("a", x + 24, y + h - 34)
    G.text(T.f.small, L("Ampliar QR Code"), x + 46, y + h - 33, T.c.dim)
  end
  G.button_icon("b", x + w - 120, y + h - 34)
  G.text(T.f.small, L("Fechar"), x + w - 98, y + h - 33, T.c.dim)
end

--- Tenta abrir o canal em um navegador grafico. Devolve true se conseguiu iniciar.
local function try_browser()
  -- so faz sentido com uma sessao grafica (o R36S/dArkOS normalmente nao tem)
  if os.getenv("PORTSSTORE_OFFICIAL_NO_BROWSER") then return false end -- (testes)
  if not (os.getenv("DISPLAY") or os.getenv("WAYLAND_DISPLAY")) then return false end
  for _, b in ipairs({ "xdg-open", "firefox", "chromium", "chromium-browser", "epiphany", "falkon", "surf", "netsurf-gtk" }) do
    if U.exec_ok("command -v " .. b .. " >/dev/null 2>&1") then
      return U.exec_ok(b .. " " .. U.shq(CHANNEL_URL) .. " >/dev/null 2>&1 &")
    end
  end
  return false
end

function S:open_channel()
  local launched = try_browser()
  -- sempre mostra endereco + QR Code (o R36S/dArkOS normalmente nao tem navegador)
  if not self.qr then
    local ok, qrlib = pcall(require, "lib.qrencode")
    if ok then
      local okq, tab = qrlib.qrcode(CHANNEL_URL)
      if okq and type(tab) == "table" then self.qr = tab end
    end
  end
  if launched then
    self.qr_msg = "Tentando abrir o canal no navegador do sistema. Se ele não aparecer, aponte a câmera do celular para o QR Code ou digite o endereço."
  else
    self.qr_msg = "Não há navegador disponível neste console. Aponte a câmera do celular para o QR Code ou digite o endereço no navegador do celular ou computador."
  end
  self.show_qr = true
  self.qr_big = false
end

function S:action(act)
  if self.show_pix then
    if act == "a" and self.pix_qr then
      self.pix_big = not self.pix_big
      -- conquista "Apoiador do projeto": ampliou o QR Code do Pix
      if self.pix_big then require("core.achievements").unlock("supporter") end
    elseif act == "b" then
      if self.pix_big then self.pix_big = false else self.show_pix = false end
    end
    return
  end
  if self.show_qr then
    if act == "a" and self.qr then
      self.qr_big = not self.qr_big
    elseif act == "b" or act == "a" then
      if self.qr_big then self.qr_big = false else self.show_qr = false end
    end
    return
  end
  -- easter egg: o codigo classico (cima cima baixo baixo esquerda direita
  -- esquerda direita B A) nesta tela chama o mascote Lyro. Com a sequencia em
  -- andamento, B e A nao saem da tela nem abrem o canal.
  local SEQ = { "up", "up", "down", "down", "left", "right", "left", "right", "b", "a" }
  self.egg = self.egg or 0
  if act == SEQ[self.egg + 1] then
    self.egg = self.egg + 1
    if self.egg == #SEQ then
      self.egg = 0
      if not require("core.achievements").unlock("mascot_lyro") then
        App.toast(require("lib.i18n").tr(L("O Lyro manda um oi de novo!")), "ok")
      end
      return
    end
    if (act == "b" or act == "a") and self.egg >= 9 then return end
  else
    self.egg = (act == "up") and 1 or 0
  end
  if act == "b" then App.pop()
  elseif act == "a" then self:open_channel()
  elseif act == "up" then self.scroll = math.max(0, self.scroll - 24)
  elseif act == "down" then self.scroll = math.min(self.max_scroll, self.scroll + 24)
  elseif act == "l1" or act == "left" then self.scroll = math.max(0, self.scroll - (VIEW_H - 40))
  elseif act == "r1" or act == "right" then self.scroll = math.min(self.max_scroll, self.scroll + (VIEW_H - 40))
  end
end

return S
