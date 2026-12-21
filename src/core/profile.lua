-- =============================================================================
--  Perfil do usuario: foto (avatar) e data de aniversario
--    P.avatars()          lista de avatares: os do hub (assets/avatars) e os do
--                         usuario (pasta "avatares" dentro de r36sportsbrstore/conf)
--    P.is_hub_avatar(path) o avatar e um dos que acompanham o hub?
--    P.avatar() / P.set_avatar(path)
--    P.avatar_image()     imagem do avatar escolhido (ou nil)
--    P.birthday()         dia, mes (ou nil) | P.set_birthday(d, m)
--    P.is_birthday()      hoje e o aniversario?
--  Salvo nas preferencias: "avatar" (caminho) e "birthday" ("DD/MM").
-- =============================================================================
local Prefs = require("core.prefs")
local L = require("lib.i18n").L
local P = {}
local DIRS = { "assets/avatars", "avatares" }
local cache = {}

-- Os avatares do hub ficam em assets/avatars (pack do R36S PORTS STORE). As fotos
-- online (DiceBear, ate a 0.5.5) sairam: P.migrate() apaga a pasta
-- "avatares_online" e, se o usuario usava uma delas, pede uma foto do pack.
local OLD_ONLINE = "avatares_online"

--- 0.5.6: remove as fotos online antigas. Devolve true se o usuario precisa
--- escolher uma foto nova (preferencia "avatar_pick_needed").
function P.migrate()
  local cur = Prefs.get("avatar") or ""
  if cur:sub(1, #OLD_ONLINE + 1) == OLD_ONLINE .. "/" then
    Prefs.set("avatar", "")
    Prefs.set("avatar_pick_needed", "1")
  end
  if love.filesystem.getInfo(OLD_ONLINE, "directory") then
    for _, f in ipairs(love.filesystem.getDirectoryItems(OLD_ONLINE)) do love.filesystem.remove(OLD_ONLINE .. "/" .. f) end
    love.filesystem.remove(OLD_ONLINE)
  end
  return Prefs.get("avatar_pick_needed") == "1"
end
local EXT = { png = true, jpg = true, jpeg = true }

function P.avatars()
  local out = {}
  for _, dir in ipairs(DIRS) do
    local ok, items = pcall(love.filesystem.getDirectoryItems, dir)
    if ok and items then
      table.sort(items)
      for _, f in ipairs(items) do
        local ext = (f:match("%.(%w+)$") or ""):lower()
        if EXT[ext] then out[#out + 1] = dir .. "/" .. f end
      end
    end
  end
  return out
end

function P.is_hub_avatar(path)
  return type(path) == "string" and path:sub(1, #"assets/avatars/") == "assets/avatars/"
end

function P.avatar()
  local v = Prefs.get("avatar")
  if v and v ~= "" and love.filesystem.getInfo(v) then return v end
  return nil
end

function P.set_avatar(path)
  Prefs.set("avatar", path or "")
  if path and path ~= "" then Prefs.set("avatar_pick_needed", "") end
end

function P.image(path)
  if not path then return nil end
  if cache[path] == nil then
    local ok, img = pcall(love.graphics.newImage, path, { mipmaps = true })
    if ok and img then pcall(function() img:setFilter("linear", "linear") end) end
    cache[path] = ok and img or false
  end
  return cache[path] or nil
end

function P.avatar_image() return P.image(P.avatar()) end

--- desenha o avatar num quadrado arredondado (com moldura); sem avatar, um icone
function P.draw(x, y, size, border)
  local G, T = require("ui.gfx"), require("ui.theme")
  local img = P.avatar_image()
  G.rect(x, y, size, size, T.c.bg0, 8)
  if img then
    local k = size / math.max(img:getWidth(), img:getHeight())
    G.clip(x, y, size, size)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(img, x + (size - img:getWidth() * k) / 2, y + (size - img:getHeight() * k) / 2, 0, k, k)
    G.unclip()
  else
    require("ui.icons").draw("set_profile", x + size / 2 - 12, y + size / 2 - 12, T.c.faint, 1)
  end
  G.frame(x, y, size, size, border or T.c.line, 8, 2)
end

-- ---------------------------------------------------------------- aniversario
function P.birthday()
  local d, m = tostring(Prefs.get("birthday") or ""):match("^(%d+)/(%d+)$")
  d, m = tonumber(d), tonumber(m)
  if d and m and d >= 1 and d <= 31 and m >= 1 and m <= 12 then return d, m end
  return nil
end

function P.set_birthday(d, m)
  if d and m then Prefs.set("birthday", string.format("%02d/%02d", d, m)) else Prefs.set("birthday", "") end
end

function P.birthday_label()
  local d, m = P.birthday()
  return d and string.format("%02d/%02d", d, m) or nil
end

function P.is_birthday()
  local d, m = P.birthday()
  if not d then return false end
  return tonumber(os.date("%d")) == d and tonumber(os.date("%m")) == m
end

return P
