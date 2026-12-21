-- Game catalog modes: the six original Store themes default to 3D.
-- Save each original Store and Lira theme independently. System modes unchanged.
local Prefs = require("core.prefs")
local M = {}
local L = require("lib.i18n").L
M.options = {
  {id="grid5", label="Grid 5x2", cols=5},
  {id="grid6", label="Grid 6x2", cols=6},
  {id="showcase", label="Vitrine vertical"},
  {id="list", label="Lista"},
  {id="carousel", label="Carrossel 3D"},
}

-- Localizar cada parte antes de compor o cabecalho, preservando IDs.
function M.display_label(mode, compact)
  return L(compact and mode.id == "showcase" and "Vitrine" or mode.label)
end

-- System themes retain their own view and density. Never overwrite the
-- carousel setting of an ordinary theme when switching to a file manager.
local desktops={windowsxp=true,windows7=true,windowsvista=true,ubuntu=true}
function M.desktop()
  local t=package.loaded["ui.theme"]
  local layout=t and t.style and t.style.layout
  return desktops[layout] and layout or nil
end
-- Explicit IDs, not author labels or layout guesses: inherited and third-party
-- themes may share names/layouts with our own. Gridline (metro360) is a system
-- theme and is deliberately not included.
local owned={rebel=true,voltage=true,forcejedi=true,forcesith=true,frame=true,aurora=true}
function M.owned()
  local themes=package.loaded["core.themes"]
  return themes and owned[themes.current]==true or false
end
local lira={default=true,wiiblue=true,pastel=true,neongrid=true,skywarriors=true,moonblade=true}
local native_grid={id="themegrid",label="Grade de capas"}
local function theme_id()
  local themes=package.loaded["core.themes"]
  return themes and themes.current
end
local function lira_grid()
  local t=package.loaded["ui.theme"]
  return lira[theme_id()] and t and t.style and t.style.list=="grid"
end
local function key(k)
  local id=M.desktop()
  if id then return k.."_"..id end
  id=theme_id()
  -- Never import the previous shared preference: we cannot tell which
  -- individual theme it belonged to. New keys start at each native default.
  if owned[id] or lira[id] then return k.."_theme_"..id end
  return k
end
function M.choices()
  if M.desktop() then return {M.options[1],M.options[2],M.options[4],M.options[3]} end
  if lira_grid() then return {native_grid,M.options[1],M.options[2],M.options[3],M.options[4],M.options[5]} end
  return M.options
end
function M.default()
  if M.desktop() then return M.options[1] end
  if M.owned() then return M.options[5] end
  if lira[theme_id()] then
    local t=package.loaded["ui.theme"]
    if lira_grid() then return native_grid end
    if t and t.style and t.style.layout=="carousel" then return M.options[3] end
    return M.options[4]
  end
  return M.options[1]
end
function M.current()
  local id = Prefs.get(key("catalog_mode"))
  for _, option in ipairs(M.choices()) do
    if option.id == id then return option end
  end
  return M.default()
end

function M.reset_theme_preferences()
  for id in pairs(owned) do
    Prefs.set("catalog_mode_theme_"..id,nil)
    Prefs.set("catalog_grid_theme_"..id,nil)
  end
  for id in pairs(lira) do
    Prefs.set("catalog_mode_theme_"..id,nil)
    Prefs.set("catalog_grid_theme_"..id,nil)
  end
end

function M.last_grid()
  local mode = M.current()
  if mode.cols then return mode.id end
  return Prefs.get(key("catalog_grid")) == "grid6" and "grid6" or "grid5"
end

function M.set(id)
  local valid
  for _, option in ipairs(M.choices()) do
    if option.id == id then valid = option; break end
  end
  if not valid or (id=="carousel" and M.desktop()) then return false end
  local grid = valid.cols and id or M.last_grid()
  if Prefs.get(key("catalog_grid")) ~= grid then Prefs.set(key("catalog_grid"), grid) end
  Prefs.set(key("catalog_mode"), id)
  return true
end

function M.toggle_view()
  local mode = M.current()
  if mode.cols then M.set("list")
  elseif mode.id == "list" then M.set(M.desktop() and "showcase" or "carousel")
  elseif mode.id == "carousel" then M.set("showcase")
  elseif mode.id == "showcase" and lira_grid() then M.set("themegrid")
  else M.set(M.last_grid()) end
end

function M.toggle_grid()
  local mode = M.current()
  M.set(mode.cols and (mode.cols == 5 and "grid6" or "grid5") or M.last_grid())
end

function M.page(sel, cols)
  local count = cols * 2
  local first = math.floor((sel - 1) / count) * count + 1
  return first, first + count - 1
end

function M.move(mode, sel, n, key, rows)
  if n < 2 then return 1 end
  local horizontal = key == "left" or key == "right"
  local delta = (key == "left" or key == "up") and -1 or 1
  local cols = mode.cols or (mode.id=="themegrid" and 6)
  if cols then
    if not horizontal then
      if delta < 0 and sel <= cols then return sel end
      if delta > 0 and math.floor((sel-1)/cols) == math.floor((n-1)/cols) then return sel end
      delta = delta * cols
    end
  elseif mode.id == "showcase" and horizontal and not M.desktop() then
    return sel
  elseif mode.id == "carousel" or mode.id=="showcase" or not horizontal then
    return (sel - 1 + delta) % n + 1
  else
    delta = delta * rows
  end
  return math.min(n, math.max(1, sel + delta))
end

function M.restore(items, id, fallback)
  for i, item in ipairs(items) do
    if item.id == id then return i end
  end
  return math.max(1, math.min(#items, fallback or 1))
end

return M
