-- =============================================================================
--  Primitivas de desenho reutilizadas por todas as telas
-- =============================================================================
local L = require("lib.i18n").L
local T = require("ui.theme")
local I18N = require("lib.i18n")
local U = require("lib.util")
local lg = love.graphics

local G = { sx = 1, ox = 0, oy = 0 }

--- Recorte em coordenadas logicas (640x480), respeitando a escala da tela
-- Recortes aninhados: um recorte dentro de outro fica so na intersecao, e o
-- unclip volta ao recorte de fora (ex.: G.cover dentro da coluna de capas).
local CLIPS = {}
function G.clip(x, y, w, h)
  CLIPS[#CLIPS + 1] = { lg.getScissor() }
  local sx, sy = math.floor(G.ox + x * G.sx), math.floor(G.oy + y * G.sx)
  local sw, sh = math.ceil(w * G.sx), math.ceil(h * G.sx)
  if #CLIPS > 1 and CLIPS[#CLIPS][1] then
    lg.intersectScissor(sx, sy, math.max(0, sw), math.max(0, sh))
  else
    lg.setScissor(sx, sy, math.max(0, sw), math.max(0, sh))
  end
end
function G.unclip()
  local prev = table.remove(CLIPS)
  if prev and prev[1] then lg.setScissor(prev[1], prev[2], prev[3], prev[4]) else lg.setScissor() end
end
--- inicio de cada quadro: descarta recortes que ficaram abertos
function G.clip_reset()
  CLIPS = {}
  lg.setScissor()
end

function G.color(c, a)
  if a then lg.setColor(c[1], c[2], c[3], (c[4] or 1) * a) else lg.setColor(c) end
end

-- cantos: o tema pode deixar tudo mais reto (T.style.round < 1)
local function rr(r) return (r or 0) * (T.style.round or 1) end

function G.rect(x, y, w, h, c, r, a)
  if T.style.layout=="voltage" and (r or 0)>=3 and w>=24 and h>=22 then return require("ui.voltage").shape("fill",x,y,w,h,c,a) end
  G.color(c, a)
  r = rr(r)
  lg.rectangle("fill", x, y, w, h, r, r)
end

function G.frame(x, y, w, h, c, r, lw, a)
  if T.style.layout=="voltage" and (r or 0)>=3 and w>=24 and h>=22 then lg.setLineWidth(lw or 1);return require("ui.voltage").shape("line",x+.5,y+.5,w-1,h-1,c,a) end
  G.color(c, a)
  lg.setLineWidth(lw or 1)
  r = rr(r)
  lg.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r, r)
end

local NATIVE_SKINS={frame="ui.frame_skin",rebel="ui.rebel_gfx",aurora="ui.aurora_skin",metro360="ui.aurora_skin",windowsxp="ui.xp_skin",windows7="ui.win7_skin",windowsvista="ui.vista_skin",ubuntu="ui.ubuntu_skin"}
local function native_skin()
  local mod=NATIVE_SKINS[T.style.layout or ""]
  return mod and require(mod) or nil
end
--- Painel com sombra e borda
function G.panel(x, y, w, h, opts)
  if T.style.layout=="voltage" then
    local V=require("ui.voltage");opts=opts or {};V.shape("fill",x,y,w,h,opts.bg or T.c.bg1)
    lg.setLineWidth(opts.lw or 1);V.shape("line",x+.5,y+.5,w-1,h-1,opts.border or T.c.line)
    if w>16 and h>5 then G.rect(x+1,y+1,math.min(w-12,56),2,T.c.accent,0) end
    return
  end
  local ns=native_skin()
  if T.style.layout=="frame" then return require("ui.modern_skin").panel(x,y,w,h,opts) end
  if T.style.layout=="rebel" then
    opts=opts or {};return ns.slash(x,y,w,h,opts.bg or T.c.bg1,opts.border or T.c.line,math.min(8,h/5),opts.lw or 1)
  end
  if ns and ns.panel then return ns.panel(x,y,w,h,opts) end
  opts = opts or {}
  local r = opts.r or 8
  G.rect(x + 3, y + 4, w, h, T.c.shadow, r)
  G.rect(x, y, w, h, opts.bg or T.c.bg1, r)
  G.frame(x, y, w, h, opts.border or T.c.line, r, opts.lw or 1)
end

--- Texto (align: left/center/right) com limite de largura opcional
-- A fonte pixelada nao tem algumas maiusculas acentuadas (ex.: Í, Á):
-- troca so essas letras pela versao sem acento, para nao sumirem/aparecerem minusculas.
local FOLD = { ["Á"] = "A", ["À"] = "A", ["Â"] = "A", ["Ã"] = "A", ["É"] = "E", ["Ê"] = "E", ["Í"] = "I",
  ["Ó"] = "O", ["Ô"] = "O", ["Õ"] = "O", ["Ú"] = "U", ["Ç"] = "C" }
local function pixel_safe(font, s)
  if not (font == T.f.pix8 or font == T.f.pix16 or font == T.f.pix24) then return s end
  return (s:gsub("[\195][\128-\191]", function(ch)
    -- Á, Í, Ó, Ú e É existem na fonte, mas aparecem sem acento/minusculos: sempre troca
    if (ch == "Á" or ch == "Í" or ch == "Ó" or ch == "Ú" or ch == "É") or (FOLD[ch] and not font:hasGlyphs(ch)) then return FOLD[ch] end
    return ch
  end))
end

-- ---------------------------------------------------------------------------
-- Tamanho do texto maior que o padrao: quando o texto nao cabe no espaco que a
-- tela reservou, a fonte desce (ate o tamanho padrao) antes de cortar o texto.
-- No tamanho padrao nada muda: a lista de fontes menores tem so a propria fonte.

--- maior fonte da familia (do tamanho atual ao padrao) em que `s` cabe em `maxw`
function G.fit(font, s, maxw)
  local chain = T.shrink_chain(font)
  for _, f in ipairs(chain) do
    if f:getWidth(s) <= maxw then return f, true end
  end
  return chain[#chain], false
end

--- numero de linhas de `s` quebrado em `w`
local function nlines(font, s, w)
  local _, lines = font:getWrap(s, w)
  return math.max(1, #lines)
end

--- Texto quebrado em linhas dentro de uma caixa de altura `maxh`.
--- Devolve fonte, linhas, altura da linha e se precisou cortar. Desce a fonte
--- ate caber; se nem no tamanho padrao couber, corta e termina com "…".
--- plain = true: altura da linha sem o espacamento extra da fonte (getHeight).
function G.fit_lines(font, s, w, maxh, plain)
  s = U.safe_utf8(I18N.tr(s or ""))
  local chain = T.shrink_chain(font)
  local f, lines, lh
  for _, ff in ipairs(chain) do
    f = ff
    lh = plain and ff:getHeight() or ff:getHeight() * ff:getLineHeight()
    local _, ls = ff:getWrap(s, w)
    lines = ls
    -- palavra mais larga que a caixa seria cortada no meio: tenta a fonte menor
    local word_ok = true
    for wd in s:gmatch("%S+") do
      -- so palavras comuns (caminhos e links longos podem quebrar)
      if #wd <= 24 and not wd:find("[/\\_%.]") and ff:getWidth(wd) > w then word_ok = false; break end
    end
    if word_ok and #ls * lh <= maxh + 0.5 then return f, lines, lh, false end
  end
  local maxl = math.max(1, math.floor((maxh + 0.5) / lh))
  local out = {}
  for k = 1, math.min(#lines, maxl) do out[k] = lines[k] end
  if #lines > maxl then out[maxl] = U.ellipsize(f, out[maxl] .. " …", w) end
  return f, out, lh, #lines > maxl
end

function G.text(font, s, x, y, c, align, w)
  s = U.safe_utf8(I18N.tr(s))
  if T.font_info[font] and T.base_font(font) ~= font then
    if align and w then
      -- caixa com largura: nao usa mais linhas do que o tamanho padrao usaria
      local want = nlines(T.base_font(font), s, w)
      for _, f in ipairs(T.shrink_chain(font)) do
        font = f
        if nlines(f, s, w) <= want then break end
      end
    elseif x + font:getWidth(s) > T.W - 4 then
      -- sem largura: nao deixa o texto sair da tela
      font = G.fit(font, s, T.W - 4 - x)
    end
  end
  lg.setFont(font)
  G.color(c or T.c.text)
  s = pixel_safe(font, s)
  if align and w then
    lg.printf(s, math.floor(x), math.floor(y), w, align)
  else
    lg.print(s, math.floor(x), math.floor(y))
  end
end

-- Reuse layout only, never coordinates/colors/actual drawing. Bound both
-- entries and string size; invalidate when font family or level changes.
local FitCache=require("ui.text_fit_cache").new(256)
function G.text_fit(font, s, x, y, maxw, c)
  s = I18N.tr(s)
  local fitted,display=FitCache:get(font,s,maxw,T.font_family,T.font_level,function()
    local f=G.fit(font,s,maxw)
    return f,pixel_safe(f,U.ellipsize(f,s,maxw))
  end)
  lg.setFont(fitted)
  G.color(c or T.c.text)
  lg.print(display, math.floor(x), math.floor(y))
end

--- Espaco entre linhas de uma tela feita para o tamanho padrao (px): cresce na
--- mesma proporcao da fonte quando o texto esta maior. No padrao devolve px.
function G.step(font, px)
  local base = T.base_font(font)
  if base == font then return px end
  return math.max(px, math.floor(px * font:getHeight() / base:getHeight() + 0.5))
end

--- Linha de lista com titulo e texto menor embaixo, feita para o tamanho padrao
--- (titulo em `ty`, texto de baixo em `sy`, dentro de `rowh` px). Devolve as
--- fontes e as posicoes que cabem: com texto maior, as fontes crescem enquanto
--- couberem (o titulo sobe um pouco se preciso); senao descem ate o padrao.
function G.row_fonts(rowh, ty, sy, tfont, sfont)
  tfont, sfont = tfont or T.f.bodyb, sfont or T.f.small
  local tb, sb = T.base_font(tfont), T.base_font(sfont)
  if tb == tfont and sb == sfont then return tfont, sfont, ty, sy end
  local gap = sy - ty - tb:getHeight()
  local limit = math.max(sy + sb:getHeight(), rowh - 1)
  local tc, sc = T.shrink_chain(tfont), T.shrink_chain(sfont)
  for i = 1, math.max(#tc, #sc) do
    local ft, fs = tc[math.min(i, #tc)], sc[math.min(i, #sc)]
    local total = ft:getHeight() + gap + fs:getHeight()
    local top = math.min(ty, limit - total)
    if top >= math.min(ty, 2) then return ft, fs, top, top + ft:getHeight() + gap end
  end
  return tb, sb, ty, sy
end

--- Quebra texto em linhas (para rolagem)
function G.wrap(font, s, w)
  local _, lines = font:getWrap(U.safe_utf8(I18N.tr(s)), w)
  return lines
end

--- Etiqueta arredondada (ex.: INSTALADO, categoria)
function G.tag(s, x, y, bg, fg, font)
  font = font or T.f.pix8
  s = I18N.tr(s)
  local w = font:getWidth(s) + 12
  local h = font:getHeight() + 8
  G.rect(x, y, w, h, bg, 4)
  G.text(font, s, x + 6, y + 4 + (font == T.f.pix8 and 0 or -1), fg or T.c.bg0)
  return w, h
end

--- Botao do controle desenhado (circulo com letra)
local HINT_LABEL = { l1="L1", r1="R1", l1r1="L1/R1", ["l1/r1"]="L1/R1", l2="L2", r2="R2", l3="L3", r3="R3", fn="FN", start="START", select="SELECT" }
local function hint_label(btn) return HINT_LABEL[btn] or btn:upper() end
local function key_width(btn)
  if btn=="a" or btn=="b" or btn=="x" or btn=="y" or btn=="dpad" then return 16 end
  return T.f.pix8:getWidth(hint_label(btn))+10
end
function G.button_icon(btn, x, y, override)
  local c = override or T.btn[btn] or T.c.dim
  local ns=native_skin()
  if not override and ns and ns.key then return ns.key(btn,x,y,key_width(btn),hint_label(btn)) end
  if btn == "a" or btn == "b" or btn == "x" or btn == "y" then
    G.color(c)
    lg.circle("fill", x + 8, y + 8, 8)
    G.text(T.f.pix8, btn:upper(), x + 4, y + 4, T.c.bg0)
    return 16
  end
  if btn == "dpad" then
    -- direcional (cruz) com setinhas nas quatro pontas
    G.color(c)
    lg.rectangle("fill", x + 5, y, 6, 16, 1.5, 1.5)
    lg.rectangle("fill", x, y + 5, 16, 6, 1.5, 1.5)
    G.color(T.c.bg0)
    lg.polygon("fill", x + 8, y + 1.5, x + 6.5, y + 3.5, x + 9.5, y + 3.5)       -- cima
    lg.polygon("fill", x + 8, y + 14.5, x + 6.5, y + 12.5, x + 9.5, y + 12.5)    -- baixo
    lg.polygon("fill", x + 1.5, y + 8, x + 3.5, y + 6.5, x + 3.5, y + 9.5)       -- esquerda
    lg.polygon("fill", x + 14.5, y + 8, x + 12.5, y + 6.5, x + 12.5, y + 9.5)    -- direita
    lg.circle("fill", x + 8, y + 8, 1.2)
    return 16
  end
  local label = hint_label(btn)
  local f = T.f.pix8
  local w = f:getWidth(label) + 10
  G.rect(x, y + 1, w, 14, c, 7)
  G.text(f, label, x + 5, y + 4, T.c.bg0)
  return w
end

--- Medir o texto realmente traduzido e reservar todos os botões.
local HintLayout=require("ui.hint_layout")
local function hint_items(list,font)
  local items,i={},1
  while i<=#list do
    local key,label=list[i][1],list[i][2] or ""
    -- Algumas telas desenhavam L1 sem legenda seguido de R1 com legenda;
    -- combinar a dupla somente quando ambas representam a mesma ação.
    if key=="l1" and label=="" and list[i+1] and list[i+1][1]=="r1" then
      key,label="l1r1",list[i+1][2] or "";i=i+1
    end
    label=I18N.tr(label)
    items[#items+1]={button=key,label=label,key=key_width(key),text=font:getWidth(label)}
    i=i+1
  end
  return items
end
function G.hints_width(list,font)
  local items=hint_items(list,font)
  return HintLayout.width(items,1,#items,14,16)+2*#items
end

-- Always draw a single centered row, measuring the translated strings.
function G.hints(list,y,maxx,inside)
  y=y or T.H-26
  maxx=math.min(maxx or T.W-10,T.W-10)
  local ns=native_skin()
  local start=inside or 14
  if inside then -- Native taskbar already painted.
  elseif ns and ns.bar then ns.bar(y-6)
  elseif T.style.chrome=="pill" then
    G.rect(8,y-4,T.W-16,28,T.c.shadow,14)
    G.rect(8,y-6,T.W-16,28,T.c.bg1,14)
    G.frame(8,y-6,T.W-16,28,T.c.line,14,1)
  else
    G.rect(0,y-6,T.W,32,T.c.bg0,0,.92)
    G.rect(0,y-6,T.W,1,T.c.line)
  end
  if #list==0 then return 14 end
  local font,items,gap
  for px=13,10,-1 do
    font=T.text_font("small",px)
    items=hint_items(list,font)
    local free=maxx-HintLayout.width(items,1,#items,start,0)
    gap=math.max(5,math.min(13,math.floor(free/math.max(1,#items-1))))
    if free>=5*(#items-1) then break end
  end
  local width=HintLayout.width(items,1,#items,0,gap)
  local fixed=width
  for _,it in ipairs(items) do fixed=fixed-it.text end
  local limit=math.max(1,maxx-start)
  local sx=math.min(1,(limit-fixed)/math.max(1,width-fixed))
  local scale=1
  if sx<.75 then sx=.75;scale=math.min(1,limit/(fixed+(width-fixed)*sx)) end
  local span=(fixed+(width-fixed)*sx)*scale
  local left=math.floor(start+(limit-span)/2)
  lg.push("all");lg.translate(left,y+2);lg.scale(scale,1)
  local x=0
  for _,it in ipairs(items) do
    G.button_icon(it.button,x,0)
    x=x+it.key+4
    if it.text>0 then
      G.color(ns and ns.bar and {1,1,1,1} or T.c.dim)
      lg.setFont(font)
      lg.print(it.label,x,math.floor((16-font:getHeight())/2),0,sx,1)
    end
    x=x+it.text*sx+gap
  end
  lg.pop()
  return math.ceil(left+span)
end

function G.progress(x, y, w, h, frac, c)
  frac = U.clamp(frac or 0, 0, 1)
  local ns=native_skin()
  if T.style.layout=="frame" then return require("ui.modern_skin").progress(x,y,w,h,frac,c) end
  if ns and ns.progress then return ns.progress(x,y,w,h,frac,c) end
  G.rect(x, y, w, h, T.c.bg0, h / 2)
  G.frame(x, y, w, h, T.c.line, h / 2)
  if frac > 0 then
    local fw = math.max(h, (w - 4) * frac)
    G.rect(x + 2, y + 2, fw, h - 4, c or T.c.accent2, (h - 4) / 2)
    -- brilho
    G.rect(x + 4, y + 3, math.max(0, fw - 4), math.max(1, math.floor((h - 4) / 3)), T.c.text, 1, 0.18)
  end
end

--- Barra indeterminada (quando nao se sabe o total)
function G.progress_busy(x, y, w, h, t, c)
  local ns=native_skin();if ns and ns.busy then return ns.busy(x,y,w,h,t,c) end
  G.rect(x, y, w, h, T.c.bg0, h / 2)
  G.frame(x, y, w, h, T.c.line, h / 2)
  local seg = w * 0.25
  local pos = (t * 0.6 % 1) * (w + seg) - seg
  G.clip(x + 2, y + 2, w - 4, h - 4)
  G.rect(x + pos, y + 2, seg, h - 4, c or T.c.accent2, (h - 4) / 2)
  G.unclip()
end

-- Paleta para capas "genericas" (quando o port nao tem capa)
local PLACE = {
  { "#ff4f8b", "#5b2a86" }, { "#38d6ff", "#1f3a93" }, { "#ffd447", "#c0392b" },
  { "#3ddc84", "#16697a" }, { "#ff9f43", "#6d214f" }, { "#a29bfe", "#2d3436" },
}

local function initials(name)
  local out = {}
  for w in U.safe_utf8(name):gmatch("[%w]+") do
    out[#out + 1] = w:sub(1, 1):upper()
    if #out >= 2 then break end
  end
  return #out > 0 and table.concat(out) or "?"
end

--- Desenha a capa (imagem com ajuste "cover") ou uma capa gerada
function G.cover_fit(img,p,x,y,w,h,loading,t)
  if not img then return G.cover(nil,p,x,y,w,h,loading,t) end
  G.rect(x,y,w,h,T.c.bg2,3)
  local iw,ih=img:getDimensions();local z=math.min(w/iw,h/ih)
  lg.setColor(1,1,1,1);lg.draw(img,x+(w-iw*z)/2,y+(h-ih*z)/2,0,z,z)
  G.frame(x,y,w,h,T.c.line,3)
end
function G.cover(img, p, x, y, w, h, loading, t)
  if img then
    local iw, ih = img:getDimensions()
    local s = math.max(w / iw, h / ih)
    local dw, dh = iw * s, ih * s
    G.clip(x, y, w, h)
    lg.setColor(1, 1, 1, 1)
    lg.draw(img, x + (w - dw) / 2, y + (h - dh) / 2, 0, s, s)
    G.unclip()
    G.frame(x, y, w, h, T.c.line, 4)
    return
  end
  G.clip(x, y, w, h)
  local seed = 0
  local name = p and p.name or "?"
  for i = 1, #name do seed = seed + name:byte(i) end
  local pal = PLACE[seed % #PLACE + 1]
  local c1, c2 = T.hex(pal[1]), T.hex(pal[2])
  -- gradiente simples em faixas (leve)
  local bands = 12
  for i = 0, bands - 1 do
    local k = i / (bands - 1)
    lg.setColor(c2[1] + (c1[1] - c2[1]) * k * 0.55, c2[2] + (c1[2] - c2[2]) * k * 0.55, c2[3] + (c1[3] - c2[3]) * k * 0.55, 1)
    lg.rectangle("fill", x, y + h * i / bands, w, h / bands + 1)
  end
  -- grade retro
  G.color(c1, 0.25)
  lg.setLineWidth(1)
  for gx = x + w / 6, x + w - 1, w / 6 do lg.line(gx, y + h * 0.62, x + w / 2 + (gx - x - w / 2) * 2.2, y + h) end
  for k = 0, 3 do
    local gy = y + h * 0.62 + (h * 0.38) * (k / 3) ^ 1.6
    lg.line(x, gy, x + w, gy)
  end
  -- sol
  G.color(c1, 0.9)
  lg.circle("fill", x + w / 2, y + h * 0.5, math.min(w, h) * 0.18)
  local f = w >= 120 and T.f.pix24 or (w >= 70 and T.f.pix16 or T.f.pix8)
  local s = initials(name)
  G.text(f, s, x + 1, y + h * 0.28 - f:getHeight() / 2 + 1, T.c.black, "center", w)
  G.text(f, s, x, y + h * 0.28 - f:getHeight() / 2, T.c.text, "center", w)
  if loading then
    local a = 0.5 + 0.5 * math.sin((t or 0) * 6)
    G.rect(x + w / 2 - 12, y + h - 12, 24, 4, T.c.text, 2, 0.3 + 0.5 * a)
  end
  G.unclip()
  G.frame(x, y, w, h, T.c.line, 4)
end

--- Fundo com grade e linhas de varredura (pre-renderizado uma vez)
--- Fundo "moderno": preto, brilho suave e faixas diagonais
local function background_modern(cv)
  lg.clear(T.c.bg0)
  local g = T.style.glow or T.c.accent
  -- brilho no canto superior direito (circulos concentricos bem suaves)
  for i = 30, 1, -1 do
    lg.setColor(g[1], g[2], g[3], 0.012)
    lg.circle("fill", T.W * 0.82, -40, i * 14)
  end
  -- faixa de luz na base
  for i = 0, 24 do
    lg.setColor(g[1], g[2], g[3], 0.018 * (1 - i / 24))
    lg.rectangle("fill", 0, T.H - i * 5, T.W, 5)
  end
  -- diagonais finas
  lg.setLineWidth(1)
  lg.setColor(1, 1, 1, 0.025)
  for x = -T.H, T.W, 26 do lg.line(x, T.H, x + T.H, 0) end
end

--- Fundo NEON GRID: quase preto, grade fina em perspectiva no chao, brilho
--- verde suave atras do cabecalho e uma linha de horizonte iluminada.
--- Desenhado uma vez num canvas (custo zero por quadro).
local function background_neongrid(cv)
  lg.clear(T.c.bg0)
  local g = T.style.glow or T.c.accent
  local a = T.c.accent
  -- brilho no alto, centralizado
  for i = 26, 1, -1 do
    lg.setColor(g[1], g[2], g[3], 0.010)
    lg.ellipse("fill", T.W * 0.5, -30, i * 20, i * 8)
  end
  -- grade do chao (perspectiva) abaixo do horizonte
  local hz = 300
  lg.setLineWidth(1)
  for i = -14, 14 do
    lg.setColor(a[1], a[2], a[3], 0.045)
    lg.line(T.W / 2 + i * 18, hz, T.W / 2 + i * 110, T.H)
  end
  for k = 1, 9 do
    local yy = hz + (T.H - hz) * (k / 9) ^ 1.9
    lg.setColor(a[1], a[2], a[3], 0.03 + 0.035 * (k / 9))
    lg.line(0, yy, T.W, yy)
  end
  -- horizonte iluminado
  for i = 0, 10 do
    lg.setColor(g[1], g[2], g[3], 0.05 * (1 - i / 10))
    lg.rectangle("fill", 0, hz - i, T.W, 1)
    lg.rectangle("fill", 0, hz + i, T.W, 1)
  end
  -- pontos da grade no alto (bem discretos)
  lg.setColor(1, 1, 1, 0.035)
  for y = 40, hz - 20, 24 do
    for x = 12, T.W, 24 do lg.rectangle("fill", x, y, 1, 1) end
  end
end

--- Fundo Wii Blue: azul profundo em degrade, luz suave no alto, faixas
--- horizontais bem discretas (como o menu de canais) e um arco claro na base.
--- Desenhado uma vez num canvas (custo zero por quadro).
--- Fundo do painel verde (Neon Grid Edition): quase preto esverdeado, luz verde
--- no alto a esquerda e faixas diagonais de luz bem discretas embaixo a direita.
local function background_xdash(cv)
  local top, bot = T.c.bg3 or T.c.bg1, T.c.bg0
  for i = 0, T.H - 1, 4 do
    local k = (i / T.H) ^ 0.8
    lg.setColor(top[1] + (bot[1] - top[1]) * k, top[2] + (bot[2] - top[2]) * k, top[3] + (bot[3] - top[3]) * k, 1)
    lg.rectangle("fill", 0, i, T.W, 4)
  end
  local g = T.style.glow or T.c.accent
  for i = 24, 1, -1 do
    lg.setColor(g[1], g[2], g[3], 0.012)
    lg.ellipse("fill", 90, 40, i * 16, i * 10)
  end
  -- faixas diagonais de luz (canto inferior direito)
  for j = 0, 5 do
    lg.setColor(g[1], g[2], g[3], 0.018 + 0.006 * (j % 2))
    local x0 = 330 + j * 46
    lg.polygon("fill", x0, T.H, x0 + 26, T.H, x0 + 26 + 300, T.H - 260, x0 + 300, T.H - 260)
  end
  -- vinheta nas bordas
  for i = 0, 14 do
    lg.setColor(0, 0, 0, 0.022)
    lg.rectangle("line", i, i, T.W - 2 * i, T.H - 2 * i)
  end
end

--- Fundo Sky Warriors (arte original do hub): ceu azul em degrade, sol suave,
--- nuvens fofas, horizonte com mar e ilhas e ornamentos dourados de nuvem em
--- espiral nos cantos. Tudo desenhado em codigo.
local function sky_swirl(cx, cy, r, dir, c)
  -- espiral de nuvem estilizada (linha dupla dourada)
  lg.setLineWidth(3)
  for pass = 1, 2 do
    if pass == 1 then lg.setColor(0.45, 0.25, 0.05, 0.55) else lg.setColor(c[1], c[2], c[3], 1) end
    local pts = {}
    for i = 0, 40 do
      local t = i / 40 * math.pi * 2.6
      local rr = r * (1 - i / 48)
      pts[#pts + 1] = cx + math.cos(t) * rr * dir
      pts[#pts + 1] = cy + math.sin(t) * rr + (pass == 1 and 1.5 or 0)
    end
    lg.line(pts)
  end
  lg.setLineWidth(1)
end

local function background_sky(cv)
  -- ceu: azul forte no alto ate azul claro no horizonte
  local top, hor = { 0.13, 0.42, 0.82 }, { 0.62, 0.84, 0.98 }
  local HY = 330
  for i = 0, HY, 3 do
    local k = (i / HY) ^ 1.3
    lg.setColor(top[1] + (hor[1] - top[1]) * k, top[2] + (hor[2] - top[2]) * k, top[3] + (hor[3] - top[3]) * k, 1)
    lg.rectangle("fill", 0, i, T.W, 3)
  end
  -- sol suave (alto, direita)
  for i = 20, 1, -1 do
    lg.setColor(1, 0.97, 0.8, 0.025)
    lg.circle("fill", 540, 70, i * 6)
  end
  -- nuvens: desenhadas por cima, andando (ui/skyfx.lua)
  -- ilhas ao longe
  lg.setColor(0.32, 0.62, 0.55, 1)
  lg.ellipse("fill", 150, HY + 2, 90, 14)
  lg.ellipse("fill", 520, HY + 2, 130, 18)
  lg.setColor(0.42, 0.74, 0.45, 1)
  lg.ellipse("fill", 520, HY + 6, 110, 10)
  -- mar
  for i = HY, T.H, 3 do
    local k = (i - HY) / (T.H - HY)
    lg.setColor(0.10 + 0.0 * k, 0.48 - 0.22 * k, 0.78 - 0.30 * k, 1)
    lg.rectangle("fill", 0, i, T.W, 3)
  end
  -- brilhos na agua
  for j = 0, 26 do
    local x = (j * 97) % T.W
    local y = HY + 10 + (j * 37) % (T.H - HY - 20)
    lg.setColor(1, 1, 1, 0.18)
    lg.rectangle("fill", x, y, 10 + (j % 4) * 6, 2)
  end
  -- ornamentos dourados de nuvem nos cantos (arte original)
  local gold = { 1.0, 0.80, 0.25 }
  sky_swirl(34, 30, 20, 1, gold)
  sky_swirl(70, 22, 13, -1, gold)
  sky_swirl(T.W - 34, T.H - 52, 20, -1, gold)
  sky_swirl(T.W - 70, T.H - 44, 13, 1, gold)
  -- leve escurecimento embaixo (rodape legivel)
  for i = 0, 30 do
    lg.setColor(0.02, 0.10, 0.25, 0.012 * i)
    lg.rectangle("fill", 0, T.H - 60 + i * 2, T.W, 2)
  end
end

--- Fundo Moonlight Blade (arte original do hub): noite azul-escura quase
--- preta, lua grande com halo, nevoa vermelha no horizonte, telhados ao longe
--- e tracos de pincel de nanquim nas bordas. Tudo desenhado em codigo.
local function ink_stroke(x0, y0, x1, y1, w0, c, a, seed)
  -- traco de pincel: largo no comeco, afinando, com bordas irregulares
  local n = 40
  local dx, dy = x1 - x0, y1 - y0
  local len = math.sqrt(dx * dx + dy * dy)
  local nx, ny = -dy / len, dx / len
  for i = 0, n - 1 do
    local t = i / n
    local w = w0 * (1 - t) ^ 0.7 * (0.85 + 0.15 * math.sin(i * 1.7 + seed))
    local px, py = x0 + dx * t, y0 + dy * t
    lg.setColor(c[1], c[2], c[3], a * (0.75 + 0.25 * math.sin(i * 2.3 + seed)))
    lg.circle("fill", px + nx * math.sin(i * 0.9 + seed) * 2, py + ny * math.sin(i * 0.9 + seed) * 2, w / 2)
  end
end

local function background_blade(cv)
  local top, mid = { 0.03, 0.04, 0.09 }, { 0.10, 0.07, 0.14 }
  for i = 0, T.H, 3 do
    local k = (i / T.H) ^ 1.1
    lg.setColor(top[1] + (mid[1] - top[1]) * k, top[2] + (mid[2] - top[2]) * k, top[3] + (mid[3] - top[3]) * k, 1)
    lg.rectangle("fill", 0, i, T.W, 3)
  end
  -- estrelas
  for j = 0, 60 do
    local x, y = (j * 211) % T.W, (j * 97) % 260
    lg.setColor(1, 1, 1, 0.15 + (j % 5) * 0.08)
    lg.rectangle("fill", x, y, j % 7 == 0 and 2 or 1, j % 7 == 0 and 2 or 1)
  end
  -- lua grande com halo (alto, direita)
  local mx, my, mr = 500, 120, 74
  for i = 24, 1, -1 do
    lg.setColor(0.95, 0.92, 0.85, 0.018)
    lg.circle("fill", mx, my, mr + i * 5)
  end
  lg.setColor(0.97, 0.95, 0.90, 1)
  lg.circle("fill", mx, my, mr)
  -- crateras suaves
  lg.setColor(0.86, 0.84, 0.80, 0.55)
  lg.circle("fill", mx - 22, my - 14, 14)
  lg.circle("fill", mx + 18, my + 20, 10)
  lg.circle("fill", mx + 30, my - 26, 7)
  lg.circle("fill", mx - 8, my + 34, 6)
  -- nevoa vermelha no horizonte
  for i = 0, 50 do
    lg.setColor(0.65, 0.05, 0.10, 0.010 * (i / 50) * 2)
    lg.rectangle("fill", 0, 250 + i * 3, T.W, 3)
  end
  -- telhados ao longe (silhuetas)
  lg.setColor(0.02, 0.02, 0.05, 1)
  local roofs = { { 20, 360, 120 }, { 150, 375, 90 }, { 260, 350, 140 }, { 420, 370, 110 }, { 540, 355, 130 } }
  for _, r in ipairs(roofs) do
    local x, y, w = r[1], r[2], r[3]
    lg.polygon("fill", x - 10, y, x + w + 10, y, x + w - 10, y - 16, x + 10, y - 16)
    lg.rectangle("fill", x, y, w, T.H - y)
    lg.polygon("fill", x + w * 0.3, y - 16, x + w * 0.7, y - 16, x + w * 0.6, y - 28, x + w * 0.4, y - 28)
  end
  lg.rectangle("fill", 0, 400, T.W, T.H - 400)
  -- tracos de nanquim (cantos) e respingos vermelhos
  local ink = { 0.0, 0.0, 0.0 }
  ink_stroke(-20, 60, 230, 18, 46, ink, 0.85, 1.3)
  ink_stroke(T.W + 20, 440, 380, 470, 54, ink, 0.9, 2.1)
  local red = { 0.80, 0.06, 0.12 }
  ink_stroke(-10, 78, 140, 52, 10, red, 0.85, 3.7)
  ink_stroke(T.W + 10, 428, 470, 448, 12, red, 0.85, 0.4)
  for j = 0, 9 do
    lg.setColor(0.80, 0.06, 0.12, 0.7)
    lg.circle("fill", 150 + j * 9 + (j % 3) * 4, 30 + (j * 7) % 18, 1 + (j % 3))
  end
end



local function background_wii(cv)
  local top, bot = T.c.bg1, T.c.bg0
  for i = 0, T.H - 1, 4 do
    local k = i / T.H
    lg.setColor(top[1] + (bot[1] - top[1]) * k, top[2] + (bot[2] - top[2]) * k, top[3] + (bot[3] - top[3]) * k, 1)
    lg.rectangle("fill", 0, i, T.W, 4)
  end
  local g = T.style.glow or T.c.accent
  -- luz suave no alto
  for i = 24, 1, -1 do
    lg.setColor(g[1], g[2], g[3], 0.014)
    lg.ellipse("fill", T.W * 0.5, -60, i * 22, i * 9)
  end
  -- faixas horizontais discretas
  lg.setColor(1, 1, 1, 0.022)
  for y = 0, T.H, 6 do lg.rectangle("fill", 0, y, T.W, 2) end
  -- arcos claros na base (lembra a barra curva do menu do Wii)
  lg.setLineWidth(2)
  for i = 0, 2 do
    lg.setColor(g[1], g[2], g[3], 0.10 - i * 0.03)
    lg.arc("line", "open", T.W / 2, T.H + 560 - i * 10, 640, -math.pi * 0.86, -math.pi * 0.14, 48)
  end
  lg.setLineWidth(1)
end

--- Fundo Pastel Pop: moldura em degrade (ciano -> azul -> roxo), area clara
--- arredondada com grade de pontos e formas pastel desfocadas nos cantos.
--- Desenhado uma vez num canvas (custo zero por quadro).
local function background_pastel(cv)
  -- moldura em degrade diagonal
  local c1, c2, c3 = { 0.33, 0.80, 0.98 }, { 0.40, 0.55, 0.98 }, { 0.68, 0.45, 0.97 }
  for y = 0, T.H - 1, 2 do
    for x = 0, T.W - 1, 16 do
      local k = (x / T.W + y / T.H) / 2
      local a, b, t
      if k < 0.5 then a, b, t = c1, c2, k * 2 else a, b, t = c2, c3, (k - 0.5) * 2 end
      lg.setColor(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 1)
      lg.rectangle("fill", x, y, 16, 2)
    end
  end
  -- area clara arredondada
  G.rect(4, 4, T.W - 8, T.H - 8, T.c.bg0, 16)
  -- grade de pontos
  lg.setColor(T.c.faint[1], T.c.faint[2], T.c.faint[3], 0.16)
  for y = 14, T.H - 10, 10 do
    for x = 14, T.W - 10, 10 do lg.rectangle("fill", x, y, 1, 1) end
  end
  -- formas pastel "desfocadas" (camadas com pouca opacidade)
  local function blob(x, y, w, h, c, rot)
    lg.push(); lg.translate(x + w / 2, y + h / 2); lg.rotate(rot or 0)
    for i = 10, 1, -1 do
      lg.setColor(c[1], c[2], c[3], 0.045)
      local g = i * 2.4
      lg.rectangle("fill", -w / 2 - g, -h / 2 - g, w + 2 * g, h + 2 * g, 14 + g, 14 + g)
    end
    lg.setColor(c[1], c[2], c[3], 0.20)
    lg.rectangle("fill", -w / 2, -h / 2, w, h, 14, 14)
    lg.pop()
  end
  blob(548, 26, 62, 56, { 0.86, 0.55, 0.98 }, 0.12)    -- roxo/rosa (alto, direita)
  blob(12, 300, 52, 60, { 0.98, 0.55, 0.60 }, -0.2)    -- vermelho claro (esquerda)
  blob(500, 330, 70, 50, { 0.45, 0.90, 0.65 }, 0.05)   -- verde (direita, baixo)
  blob(200, 18, 46, 40, { 0.45, 0.85, 0.95 }, -0.1)    -- ciano (alto)
end

function G.build_background()
  if G.bg and G.bg.release then G.bg:release() end
  local cv = lg.newCanvas(T.W, T.H)
  lg.setCanvas(cv)
  if T.style.background=="voltage" then require("ui.voltage").background();lg.setCanvas();G.bg=cv;return end
  local ns=native_skin()
  if T.style.layout=="frame" then require("ui.modern_skin").background();lg.setCanvas();G.bg=cv;return end
  if ns and ns.background then ns.background();lg.setCanvas();G.bg=cv;return end
  if T.style.background == "pastel" then
    background_pastel(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "wii" then
    background_wii(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "blade" then
    background_blade(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "sky" then
    background_sky(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "xdash" then
    background_xdash(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "neongrid" then
    background_neongrid(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  if T.style.background == "modern" then
    background_modern(cv)
    lg.setCanvas()
    G.bg = cv
    return
  end
  lg.clear(T.c.bg0)
  -- brilho superior
  local g = T.style.glow or { 0.22, 0.12, 0.4 }
  for i = 0, 40 do
    local k = 1 - i / 40
    lg.setColor(g[1], g[2], g[3], 0.035 * k)
    lg.rectangle("fill", 0, 0, T.W, 8 + i * 6)
  end
  -- grade de perspectiva no rodape
  lg.setLineWidth(1)
  lg.setColor(T.c.accent[1], T.c.accent[2], T.c.accent[3], 0.06)
  for i = -12, 12 do
    lg.line(T.W / 2 + i * 22, 300, T.W / 2 + i * 120, T.H)
  end
  for k = 0, 8 do
    local yy = 300 + (T.H - 300) * (k / 8) ^ 1.8
    lg.line(0, yy, T.W, yy)
  end
  -- scanlines
  if T.style.scanlines ~= false then
    lg.setColor(0, 0, 0, 0.16)
    for yy = 0, T.H, 3 do lg.rectangle("fill", 0, yy, T.W, 1) end
  end
  lg.setCanvas()
  G.bg = cv
end

function G.background()
  lg.setColor(1, 1, 1, 1)
  lg.draw(G.bg, 0, 0)
  -- Sky Warriors: nuvens andando e rastro de luz (ui/skyfx.lua)
  local bgs = T.style.background
  if bgs == "sky" or bgs == "blade" then require("ui.skyfx").draw_back() end
end

--- Logo do hub (texto pixelado com sombra colorida)
-- Logo oficial (imagem). Tamanhos pre-gerados para ficar nitido em 640x480.
local LOGOS = {}
local LOGO_SIZES = {header={96,34},menu={174,62},about={238,90},splash={440,164}}
--- Identidade global aprovada: cabeçalhos/menu sem console; Sobre/load com console.
-- Os temas não podem reativar antigas marcas BR/HUB nem trocar as variantes.
local function logo_img(variant)
  if not require("config").BRAND_ART_APPROVED then return nil end
  local asset = (variant=="about" or variant=="splash") and "console_hd" or "wordmark_hd"
  if LOGOS[asset] == nil then
    local ok, im = pcall(love.graphics.newImage, "assets/logo/logo_" .. asset .. ".png")
    if ok then im:setFilter("linear", "linear") end
    LOGOS[asset] = ok and im or false
  end
  return LOGOS[asset] or nil
end

--- Marca da exp.99 dimensionada no espaço reservado de cada tema.
function G.brand_in_box(x,y,w,h,variant)
  -- Menu, cabeçalho e perfil nunca exibem a carcaça.
  local img=logo_img(variant=="splash" and "splash" or variant=="about" and "about" or "header")
  if not img then return G.text_fit(T.f.small,"R36S PORTS STORE",x,y,w,T.c.text) end
  local iw,ih=img:getDimensions();local z=math.min(w/iw,h/ih)
  lg.setColor(1,1,1,1)
  lg.draw(img,math.floor(x+(w-iw*z)/2),math.floor(y+(h-ih*z)/2),0,z,z)
end

--- Larguras reservadas no cabeçalho preservam o espaço dos títulos.
function G.logo(x, y, variant)
  variant = variant or "menu"
  local img = logo_img(variant)
  if img then
    lg.setColor(1, 1, 1, 1)
    local size=LOGO_SIZES[variant] or LOGO_SIZES.menu
    lg.draw(img, math.floor(x), math.floor(y),0,size[1]/img:getWidth(),size[2]/img:getHeight())
    if variant == "header" then
      local f=T.base_font(T.f.pix8)
      local label=pixel_safe(f,I18N.tr("OFICIAL"))
      lg.setFont(f)
      G.color(T.c.accent2)
      lg.print(label,math.floor(x+102),math.floor(y+11),0,math.min(1,126/math.max(1,f:getWidth(label))),1)
      return 230, size[2], true
    elseif variant == "menu" then
      G.text(T.base_font(T.f.pix8), "OFICIAL", x+5, y+63, T.c.accent2)
      return 252, 77, true
    end
    return size[1], size[2], true
  end
  -- Mantém a identidade textual se uma imagem estiver ausente ou ilegível.
  local f = variant == "header" and T.f.pix8 or T.f.h3
  local w = variant == "header" and 230 or 252
  G.text_fit(f, "R36S PORTS STORE", x, y + 4, w, T.c.text)
  G.text(T.f.pix8, "OFICIAL", x, y + (variant == "header" and 17 or 32), T.c.accent2)
  return w, variant == "header" and 20 or 56, false
end

-- ---------------------------------------------------------------------------
-- Cartoes do tema (componente compartilhado pelos temas)
-- Canais da tela inicial, areas da Central, categorias e cartoes de
-- configuracao usam o mesmo cartao. O tema decide a aparencia:
--   style.card   = cores proprias do cartao (Wii Blue: branco com texto escuro)
--   style.effect = "soft" (halo azul e leve aumento) | "neon" (contorno luminoso
--                  e cantos de mira) | nil (moldura simples, Tema Padrao)
-- A funcao devolve a paleta que o conteudo do cartao deve usar.

local FK = {}
--- animacao do foco (0..1) de um cartao identificado por `key`
function G.focus_k(key, on)
  local target = on and 1 or 0
  if not (App and App.animations and App.animations()) then FK[key] = target; return target end
  local v = FK[key] or target
  v = v + (target - v) * math.min(1, love.timer.getDelta() * 14)
  if math.abs(v - target) < 0.01 then v = target end
  FK[key] = v
  return v
end

--- paleta do conteudo dos cartoes (sem desenhar)
function G.card_palette(on)
  local cd = T.style.card
  if cd then
    return { text = cd.text, dim = cd.dim or cd.text, faint = cd.faint or cd.dim or cd.text,
      icon = on and (T.style.focus or cd.icon or T.c.accent) or (cd.icon or T.c.accent), light = (cd.fill[1] + cd.fill[2] + cd.fill[3]) > 2 }
  end
  return { text = on and T.c.text or T.c.dim, dim = on and T.c.dim or T.c.faint, faint = T.c.faint,
    icon = on and T.c.accent or T.c.dim }
end

--- cor de status legivel dentro do cartao: em cartao claro (Wii Blue) a cor
--- fica mais escura para manter o contraste com o fundo branco
function G.ink(c, pal)
  if not (pal and pal.light) then return c end
  return { c[1] * 0.62, c[2] * 0.62, c[3] * 0.62, c[4] or 1 }
end

--- Desenha o cartao. on = selecionado; k = animacao do foco (0..1, opcional).
--- Devolve paleta, x, y, w, h (posicao final, ja com o aumento do foco).
function G.card(x, y, w, h, on, k, r, tint)
  local ns=native_skin()
  if T.style.layout=="frame" then return require("ui.modern_skin").card(x,y,w,h,on,k,r,tint) end
  if ns and ns.card then return ns.card(x,y,w,h,on,k,r,tint) end
  if T.style.layout=="rebel" then local fg=ns.tile(x,y,w,h,on);return {text=fg,dim=fg,faint=fg,icon=fg,light=not on},x,y,w,h end
  k = k or (on and 1 or 0)
  r = r or 10
  local st, cd = T.style, T.style.card
  local fc = st.focus or T.c.accent
  if st.effect == "soft" and k > 0 then
    local g = 3 * k
    x, y, w, h = x - g, y - g, w + 2 * g, h + 2 * g
  elseif st.effect == "pop" then
    -- Pastel Pop: cartao "salta" (sobe e cresce um pouco), borda colorida
    local g = 2 * k
    x, y, w, h = x - g, y - g - 3 * k, w + 2 * g, h + 2 * g
    r = r + 4
    G.rect(x + 1, y + 5 + 3 * k, w, h, T.c.shadow, r)
    G.rect(x + 2, y + 3, w - 4, h, T.c.shadow, r)
    if k > 0 then
      local c2 = T.c.accent2
      for i = 5, 1, -1 do G.frame(x - i * 1.6, y - i * 1.6, w + i * 3.2, h + i * 3.2, i % 2 == 0 and fc or c2, r + i * 1.6, 2, 0.07 * k) end
    end
    G.rect(x, y, w, h, cd and cd.fill or T.c.bg1, r)
    local bc = tint or (cd and cd.line) or T.c.line
    G.frame(x, y, w, h, bc, r, tint and 2 or 1, tint and 0.75 or 1)
    if k > 0 then
      G.frame(x, y, w, h, fc, r, 3, k)
      G.frame(x + 3, y + 3, w - 6, h - 6, T.c.accent2, r - 3, 1, 0.5 * k)
    end
    return G.card_palette(on), x, y, w, h
  end
  -- sombra
  G.rect(x + 2, y + 4, w, h, T.c.shadow, r)
  -- halo do foco (por baixo do cartao)
  if k > 0 and st.effect == "soft" then
    for i = 4, 1, -1 do G.frame(x - i * 1.5, y - i * 1.5, w + i * 3, h + i * 3, fc, r + i, 2, 0.10 * k) end
  elseif k > 0 and st.effect == "neon" then
    for i = 3, 1, -1 do G.frame(x - i * 2, y - i * 2, w + i * 4, h + i * 4, fc, r + i * 2, 2, 0.09 * k) end
  elseif k > 0 and st.effect == "glow" then
    -- Neon Grid (painel verde): brilho largo e suave em volta do cartao
    for i = 6, 1, -1 do G.frame(x - i * 1.5, y - i * 1.5, w + i * 3, h + i * 3, fc, r + i * 1.5, 2, 0.06 * k) end
  end
  if cd then
    G.rect(x, y, w, h, cd.fill, r)
    if on and (st.effect == "neon" or st.effect == "glow") then G.rect(x, y, w, h, fc, r, (st.effect == "glow" and 0.05 or 0.07) * k) end
    G.frame(x, y, w, h, cd.line or T.c.line, r, 1)
  else
    G.rect(x, y, w, h, on and T.c.bg2 or T.c.bg1, r)
    G.frame(x, y, w, h, T.c.line, r, 1)
  end
  if k > 0 then
    G.frame(x, y, w, h, fc, r, 2, (st.effect == "neon" and App and App.pulse) and App.pulse(0.85, 0.15, 2.2) * k or k)
    if st.effect == "neon" then
      -- cantos de mira
      local c, l = 10, 2
      G.color(fc, k)
      lg.rectangle("fill", x - 3, y - 3, c, l); lg.rectangle("fill", x - 3, y - 3, l, c)
      lg.rectangle("fill", x + w + 3 - c, y - 3, c, l); lg.rectangle("fill", x + w + 1, y - 3, l, c)
      lg.rectangle("fill", x - 3, y + h + 1, c, l); lg.rectangle("fill", x - 3, y + h + 3 - c, l, c)
      lg.rectangle("fill", x + w + 3 - c, y + h + 1, c, l); lg.rectangle("fill", x + w + 1, y + h + 3 - c, l, c)
    end
  end
  return G.card_palette(on), x, y, w, h
end

--- Cabecalho padrao das telas da loja
function G.header(title, right)
  if T.style.layout=="voltage" then return require("ui.voltage").header(G,title,right) end
  local ns=native_skin();if ns and ns.header then return ns.header(title,right) end
  if T.style.chrome == "pill" then
    G.rect(8, 6, T.W - 16, 36, T.c.shadow, 18)
    G.rect(8, 4, T.W - 16, 36, T.c.bg1, 18)
    G.frame(8, 4, T.W - 16, 36, T.c.line, 18, 1)
  else
    G.rect(0, 0, T.W, 40, T.c.bg0, 0, 0.85)
    G.rect(0, 40, T.W, 1, T.c.line)
    G.rect(0, 40, 120, 1, T.c.accent)
    G.rect(120, 40, 80, 1, T.c.accent2)
  end
  local pill = T.style.chrome == "pill"
  local lw = G.logo(pill and 20 or 12, pill and 6 or 4, "header")
  if pill then lw = lw + 8 end
  -- relogio (hora do sistema do console) sempre no canto direito
  local clock = require("core.clock").time()
  local cf = T.base_font(T.f.bodyb)   -- a faixa tem 40 px: relogio no tamanho padrao
  local cw = cf:getWidth(clock)
  G.text(cf, clock, T.W - (pill and 24 or 14) - cw, 11, T.c.text)
  if pill then cw = cw + 10 end
  local tx = 12 + lw + 24
  local limit = T.W - 14 - cw - 12          -- onde o texto da faixa precisa parar
  local room = limit - tx
  local tw = title and T.f.h3:getWidth(I18N.tr(title)) or 0
  if right and right ~= "" then
    -- se titulo e texto da direita nao couberem juntos, a direita fica com no
    -- maximo 40% da faixa (encolhe a fonte e, se preciso, corta com "…")
    local rwf = T.f.small:getWidth(I18N.tr(right))
    local maxr = rwf
    if tw + 12 + rwf > room then maxr = math.max(math.floor(room * 0.4), room - 12 - tw) end
    local rf = G.fit(T.f.small, right, maxr)
    local rw = math.min(maxr, rf:getWidth(I18N.tr(right)))
    local rx = limit - rw
    G.text_fit(rf, right, rx, 13 + math.floor((T.f.small:getHeight() - rf:getHeight()) / 2), maxr, T.c.dim)
    G.rect(T.W - 14 - cw - 7, 13, 1, 14, T.c.line)
    limit = rx - 12
  end
  if title then
    G.rect(12 + lw + 12, 10, 1, 20, T.c.line)
    local tf = G.fit(T.f.h3, title, limit - tx)
    G.text_fit(tf, title, tx, 10 + math.floor((T.base_font(T.f.h3):getHeight() - tf:getHeight()) / 2), limit - tx, T.c.text)
  end
end

return G
