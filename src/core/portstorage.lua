-- Escolha de destino dos ports. Nao confunde /roms2 com um segundo SD
-- quando a pasta existe mas esta no mesmo sistema de arquivos de /roms.
local L = require("lib.i18n").L
local C = require("config")
local U = require("lib.util")
local S = {}
local Paths = require("core.ports_paths")
local selected,selected2,missing_until
local function now() return love and love.timer and love.timer.getTime() or os.time() end
local Layout=require("core.storage_layout")
local inspect
local display_cache={}
function S.invalidate() display_cache={};selected2=nil;missing_until=nil end
local function pref()
  local ok, value=pcall(function()
    local prefs=require("core.prefs")
    if prefs.get("ports_layout_sd1")=="auto" then return "auto" end
    return prefs.get("ports_primary")
  end)
  return ok and value or "auto"
end
function S.primary()
  if selected then return selected end
  local saved=pref()
  if Paths.card(saved)=="sd1" then selected=saved;return selected end
  local candidates={C.PORTS_DIR}
  for _,path in ipairs(Paths.primary) do candidates[#candidates+1]=path end
  local fallback, seen
  seen = {}
  for _,path in ipairs(candidates) do
    if Paths.card(path)=="sd1" and not seen[path] then
      seen[path] = true
      local d=inspect("sd1",path,path)
      if d and d.available and d.readable then selected=path;return selected end
      if d and d.available and not fallback then fallback=path end
    end
  end
  selected=fallback or "/roms/ports";return selected
end
local function legacy_path(card)
  if card=="sd1" then return S.primary() end
  if card=="sd2" then
    if selected2 then return selected2 end
    if missing_until and now()<missing_until then return Paths.secondary[1] end
    local primary=S.primary()
    local fallback
    for _,path in ipairs(Paths.secondary) do
      local d=inspect("sd2",path,primary)
      if d and d.available and d.readable then selected2=path;return selected2 end
      if d and d.available and not fallback then fallback=path end
    end
    selected2=fallback
    if not selected2 then missing_until=now()+5 end
    return selected2 or Paths.secondary[1]
  end
end
local function fsinfo(root)
  if not root or not U.is_dir(root) then return nil end
  local txt = U.capture("df -Pk " .. U.shq(root) .. " 2>/dev/null | tail -n 1") or ""
  local dev, total, used, free, pct, mounted = txt:match("^(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%S+)%s+([^\r\n]+)")
  if not dev then return nil end
  local real = U.trim(U.capture("readlink -f " .. U.shq(root) .. " 2>/dev/null") or "")
  return { device = dev, free = tonumber(free) * 1024, real = real, mount = mounted }
end

inspect = function(card,path,primary_path)
  local root = Paths.root(path)
  if not root then return nil end
  local data = { card = card, root = root, path = path, label = card == "sd1" and "SD1" or "SD2" }
  local info = fsinfo(root)
  local primary = card == "sd2" and fsinfo(Paths.root(primary_path)) or info
  local exists = U.is_dir(path)
  local path_info = exists and fsinfo(path) or nil
  local not_link = U.exec_ok("test ! -L " .. U.shq(path))
  local separate = card ~= "sd2" or (primary and info and info.device ~= primary.device
    and info.mount ~= "/" and (info.real == "" or info.real ~= primary.real))
  local safe_root=info and Paths.canonical_card(info.real .. "/ports")==card and info.mount~="/"
  local safe_path=info and path_info and Paths.canonical_card(path_info.real)==card and path_info.real==info.real.."/ports" and not_link
  data.readable = (info and safe_root and separate and safe_path and path_info.device == info.device) and true or false
  data.device=info and info.device
  data.real=path_info and path_info.real or (info and info.real.."/ports")
  data.root_real=info and info.real
  data.mount=info and info.mount
  if not info then
    data.reason = L("cartão não encontrado")
  elseif not safe_root or not not_link or (exists and not safe_path) then
    data.reason = L("Destino inválido: escolha SD1 ou SD2.")
  elseif not exists and (info.mount == "/" or (card ~= "sd2" and path ~= "/roms/ports")) then
    data.reason = L("pasta de ports não encontrada")
  elseif card == "sd2" and (not primary or (info.device == primary.device) or info.mount == "/"
      or (info.real ~= "" and info.real == primary.real)) then
    data.reason = L("segundo cartão não montado separadamente")
  elseif exists and path_info and path_info.device ~= info.device then
    data.reason = L("a pasta ports aponta para outro cartão")
  elseif exists and not U.exec_ok("test -w " .. U.shq(path)) then
    data.reason = L("pasta de ports sem permissão de gravação")
  elseif not exists and not U.exec_ok("test -w " .. U.shq(root)) then
    data.reason = L("cartão sem permissão de gravação")
  else
    data.available = true
    data.free = info.free
  end
  return data
end

local function saved(card)
  local value=require("core.prefs").get("ports_layout_"..card)
  if type(value)=="string" then return value:match("^([^|]+)|([^|]+)$") end
end
local function describe(d,card,method)
  d.card=card
  d.label=card:upper()
  d.root_real=d.root
  d.method=method
  local info=fsinfo(d.real)
  d.layout_device=d.device
  d.device=info and info.device or d.device
  d.free=info and info.free
  return d
end
local function resolve(card)
  if card~="sd1" and card~="sd2" then return nil end
  local games,scripts=saved(card)
  local primary=card=="sd2" and S.get("sd1") or nil
  if games then
    local mapped=Layout.inspect(games,scripts)
    if mapped and (not primary or primary.device~=mapped.device) then return describe(mapped,card,"manual") end
    return {path=games,scripts=scripts,card=card,label=card:upper(),method="manual",reason=L("Cartão indisponível")}
  end
  local path=legacy_path(card)
  local d=inspect(card,path,primary and primary.path or path)
  if d and d.available and not (primary and primary.device==d.device) then
    local sibling=d.root_real.."/ports_scripts"
    if U.is_dir(sibling) then
      local pair=Layout.inspect(d.real,sibling)
      if not pair then d.available=false;d.readable=false;d.reason=L("Cartão indisponível");return d end
      d.scripts=sibling;d.mount_id=pair.mount_id;d.layout_device=pair.device;d.layout_mount=pair.mount
    else d.scripts=d.real end
    d.method=d.scripts~=d.real and "auto:ports_scripts" or "auto:ports"
    return d
  end
  if not primary or primary.readable then
    local other=card=="sd1" and saved("sd2") or nil
    local other_layout=other and Layout.inspect(other,other)
    local found=Layout.auto(card,primary and primary.device or (other_layout and other_layout.device),C.PORTS_DIR)
    if found then return describe(found,card,"auto:mount") end
  end
  if primary and d and primary.device==d.device then d.available=false;d.readable=false end
  return d
end
function S.get(card)
  if card=="sd2" then missing_until=nil end
  return resolve(card)
end
function S.path(card)
  local d=S.get_cached(card)
  return d and d.path
end
function S.card_for(path)
  if type(path)~="string" then return nil end
  local known=Paths.card(path)
  if known and S.path(known)==path then return known end
  if known then return nil end
  for _,card in ipairs({"sd1","sd2"}) do if S.path(card)==path then return card end end
end
function S.layout(d)
  if not d or not d.mount_id then return nil end
  return {real=d.real,scripts=d.scripts,device=d.layout_device or d.device,
    mount=d.layout_mount or d.mount,mount_id=d.mount_id}
end
function S.set_layout(card,games,scripts)
  if card~="sd1" and card~="sd2" then return false end
  local value="auto"
  if games or scripts then
    local d=Layout.inspect(games,scripts)
    if not d then return false end
    local peer=S.get(card=="sd1" and "sd2" or "sd1")
    if peer and peer.readable and peer.device==d.device then return false end
    value=games.."|"..scripts
  end
  local prefs=require("core.prefs")
  local key="ports_layout_"..card
  local old=prefs.get(key)
  if prefs.set(key,value)==false then prefs.set(key,old);return false end
  selected=nil;S.invalidate()
  return true
end
function S.get_cached(card)
  local now=love and love.timer and love.timer.getTime() or os.time()
  local key=card;local hit=display_cache[key]
  if hit and now-hit.t<5 then return hit.value end
  local value=S.get(card);display_cache[key]={t=now,value=value};return value
end

function S.from_path(path)
  if Paths.card(path)=="sd2" then missing_until=nil end
  local card=S.card_for(path)
  if card then return S.get(card) end
end

function S.options()
  local out={{path="auto",available=true}}
  for _,path in ipairs(Paths.primary) do out[#out+1]=inspect("sd1",path,path) end
  return out
end
function S.choice() return pref() end
function S.select(path)
  if path~="auto" then
    if Paths.card(path)~="sd1" then return false end
    local d=inspect("sd1",path,path)
    if not d or not d.available or not d.readable then return false end
  end
  local prefs=require("core.prefs")
  if prefs.set("ports_primary",path)==false then return false end
  if prefs.get("ports_layout_sd1") and prefs.set("ports_layout_sd1",nil)==false then return false end
  selected=nil;S.invalidate()
  return true
end

function S.validate(path)
  local d = S.from_path(path)
  if not d then return false, L("Destino inválido: escolha SD1 ou SD2.") end
  if not d.available then return false, d.label .. ": " .. (d.reason or L("indisponível")) end
  return true, d
end

-- Arquivos temporarios ficam no MESMO cartao selecionado. Assim mover os
-- arquivos extraidos nao depende de copiar dados entre cartoes.
function S.tmp_dir(path,validated)
  -- Reuse the fresh result from the same install operation; the worker
  -- independently checks device and real paths before writing.
  local d=validated
  if not d or d.path~=path or not d.available or (not d.mount_id and d.root~=Paths.root(path)) then d=S.from_path(path) end
  return d and d.available and (d.root .. "/.r36sportsbrstore_tmp") or C.TMP_DIR
end

return S
