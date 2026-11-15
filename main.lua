-- SPDX-License-Identifier: GPL-3.0-only
local platform = require("src.platform")
local version = "0.0.4-beta"
local screen, selected, cardIndex = "home", 1, 1
local cards, ports, font, smallFont, titleFont
local menu = {"Loja de Ports", "Meus Ports", "Analisador de SD", "Configuracoes", "Sobre"}
local colors = {
    bg = {0.045, 0.065, 0.11}, panel = {0.085, 0.12, 0.19},
    active = {0.12, 0.32, 0.60}, accent = {0.20, 0.65, 1.00},
    text = {0.92, 0.96, 1.00}, muted = {0.63, 0.72, 0.82}
}
local function color(name) love.graphics.setColor(colors[name]) end
local function text(value, x, y, kind)
    love.graphics.setFont(kind == "title" and titleFont or kind == "small" and smallFont or font)
    color("text")
    love.graphics.print(tostring(value), x, y)
end
local function refresh()
    cards = platform.cards()
    ports = platform.ports(cards)
end
function love.load()
    font = love.graphics.newFont(16)
    smallFont = love.graphics.newFont(12)
    titleFont = love.graphics.newFont(22)
    refresh()
end
local function panel(x, y, w, h, active)
    color(active and "active" or "panel")
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
end
local function heading(title)
    color("bg")
    love.graphics.rectangle("fill", 0, 0, 640, 480)
    color("panel")
    love.graphics.rectangle("fill", 0, 0, 640, 89)
    color("accent")
    love.graphics.rectangle("fill", 0, 86, 640, 3)
    text("R36SPORTSBR", 24, 15, "title")
    text("STORE & HUB   " .. version, 26, 51, "small")
    text(title, 24, 106, "title")
end
local function footer(message)
    color("muted")
    love.graphics.setFont(smallFont)
    love.graphics.print(message, 24, 446)
end
local function home()
    heading("MENU PRINCIPAL")
    for i, item in ipairs(menu) do
        panel(24, 142 + (i - 1) * 54, 592, 46, i == selected)
        text(item, 42, 154 + (i - 1) * 54)
    end
    footer("A/ENTER: abrir   D-PAD: navegar   R: atualizar")
end
local function shop()
    heading("LOJA DE PORTS")
    panel(24, 161, 592, 176)
    text("Catalogo ainda nao configurado", 46, 185)
    text("Downloads e instalacoes serao implementados", 46, 223)
    text("em uma proxima etapa deste novo projeto.", 46, 250)
    footer("B/ESC: voltar")
end
local function myports()
    heading("MEUS PORTS")
    if #ports == 0 then
        panel(24, 160, 592, 80)
        text("Nenhum port encontrado nas pastas verificadas.", 40, 182)
    else
        local start = math.max(1, selected - 7)
        for i = start, math.min(#ports, start + 7) do
            local item = ports[i]
            local y = 144 + (i - start) * 35
            panel(24, y, 592, 31, selected == i)
            text(item.name:sub(1, 44), 36, y + 5, "small")
            local label = item.sd1 and item.sd2 and "SD1 + SD2" or item.sd2 and "SD2" or "SD1"
            text(label, 515, y + 5, "small")
        end
    end
    footer("Encontrados: " .. #ports .. "   R: atualizar   B/ESC: voltar")
end
local function storage()
    heading("ANALISADOR DE SD")
    local card = cards[cardIndex]
    panel(24, 154, 592, 252)
    text("<  " .. card.name .. "  >", 48, 174, "title")
    text(card.root, 48, 216)
    if not card.available then
        text("Cartao indisponivel", 48, 259)
        text(card.reason, 48, 290, "small")
    else
        local space = platform.space(card)
        if space then
            text(string.format("Total: %.2f GiB", space.total), 48, 260)
            text(string.format("Usado: %.2f GiB", space.used), 48, 294)
            text(string.format("Livre: %.2f GiB", space.free), 48, 328)
            color("panel")
            love.graphics.rectangle("fill", 48, 371, 530, 14)
            color("accent")
            local ratio = space.total > 0 and math.min(1, space.used / space.total) or 0
            love.graphics.rectangle("fill", 48, 371, 530 * ratio, 14)
        else
            text("Nao foi possivel ler o espaco do cartao.", 48, 260, "small")
        end
    end
    footer("L1/R1 ou esquerda/direita: trocar SD   B/ESC: voltar")
end
local function settings()
    heading("CONFIGURACOES")
    panel(24, 160, 592, 196)
    text("Modo atual: somente leitura", 44, 186)
    text("SD1: /roms/ports", 44, 230)
    text("SD2: /roms2/ports", 44, 266)
    text("Resolucao base: 640 x 480", 44, 303)
    footer("B/ESC: voltar")
end
local function about()
    heading("SOBRE")
    panel(24, 150, 592, 234)
    text("R36SPORTSBR STORE & HUB", 43, 176)
    text("Versao: " .. version .. "  |  GPL-3.0", 43, 213)
    text("Baseado no R36S PORT HUB, por Lag do Lira", 43, 254, "small")
    text("youtube.com/@lagdolira", 43, 285, "small")
    text("Projeto independente: identidade propria.", 43, 320, "small")
    footer("B/ESC: voltar")
end
function love.draw()
    if screen == "home" then home()
    elseif screen == "shop" then shop()
    elseif screen == "ports" then myports()
    elseif screen == "storage" then storage()
    elseif screen == "settings" then settings()
    else about() end
end
local function navigate(key)
    if key == "r" then refresh(); return end
    if key == "escape" or key == "backspace" then screen, selected = "home", 1; return end
    if screen == "storage" and (key == "left" or key == "right") then
        cardIndex = cardIndex == 1 and 2 or 1
        return
    end
    if screen == "home" or screen == "ports" then
        local maximum = screen == "home" and #menu or #ports
        if key == "up" then selected = math.max(1, selected - 1) end
        if key == "down" then selected = math.min(maximum, selected + 1) end
    end
    if screen == "home" and (key == "return" or key == "space") then
        local nextScreen = {"shop", "ports", "storage", "settings", "about"}
        screen, selected = nextScreen[selected], 1
        refresh()
    end
end
function love.keypressed(key)
    navigate(key)
end
function love.gamepadpressed(_, button)
    local keys = {dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
        a = "return", b = "escape", leftshoulder = "left", rightshoulder = "right",
        start = "return", back = "escape"}
    if keys[button] then navigate(keys[button]) end
end
