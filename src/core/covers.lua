-- =============================================================================
--  Capas: download sob demanda, cache em disco e poucas imagens na memoria
-- =============================================================================
local C = require("config")
local U = require("lib.util")
local Fetcher = require("core.fetcher")

local Covers = { mem = {}, order = {}, state = {}, inflight = {}, retry_at = {}, dir = "covers", bytes = 0, sizes = {} }

function Covers.init()
  love.filesystem.createDirectory(Covers.dir)
  Covers.abs_dir = love.filesystem.getSaveDirectory() .. "/" .. Covers.dir
end

local function hash(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
  return string.format("%08x", h)
end

local keys=setmetatable({},{__mode="k"})
local function file_name(p)
  local k=keys[p]
  if k and k.url==p.cover and k.slug==p.slug then return k.name end
  local name=p.slug.."_"..hash(p.cover)..".img"
  keys[p]={url=p.cover,slug=p.slug,name=name}
  return name
end
local function file_for(p) return Covers.dir .. "/" .. file_name(p) end

-- RGBA8 estimate, not a measurement of driver allocations. Preserve the
-- visible working set even if it exceeds the soft byte limit; otherwise a
-- grid of large covers would decode/evict the same images every frame.
local function trim()
  local maxbytes=C.COVER_CACHE_BYTES or 24*1024*1024
  while #Covers.order > C.COVER_CACHE_MAX or Covers.bytes > maxbytes do
    local index
    for i,k in ipairs(Covers.order) do
      if not Covers.pinned or not Covers.pinned[k] then index=i;break end
    end
    if not index or #Covers.order<=1 then break end
    local old=table.remove(Covers.order,index)
    local img=Covers.mem[old]
    if img and img.release then img:release() end
    Covers.bytes=math.max(0,Covers.bytes-(Covers.sizes[old] or 0))
    Covers.mem[old],Covers.sizes[old]=nil,nil
    if Covers.state[old]=="ready" then Covers.state[old]="disk" end
  end
end
local function touch(key)
  if Covers.pinned and Covers.pinned[key] then return end
  if Covers.pinned then Covers.pinned[key]=true end
  for i,k in ipairs(Covers.order) do
    if k==key then table.remove(Covers.order,i);break end
  end
  table.insert(Covers.order,key)
  if not Covers.pinned then trim() end
end

-- Window mode changes clear LÖVE canvases. Invalidate only derived GPU
-- thumbnails. Keep original disk files, live requests and ordinary images.
function Covers.reset_display()
  for i=#Covers.order,1,-1 do
    local k=Covers.order[i]
    local img=Covers.mem[k]
    if img and img.typeOf and img:typeOf("Canvas") then
      table.remove(Covers.order,i)
      Covers.bytes=math.max(0,Covers.bytes-(Covers.sizes[k] or 0))
      Covers.sizes[k],Covers.mem[k]=nil,nil
      if Covers.pinned then Covers.pinned[k]=nil end
      if Covers.state[k]=="ready" then Covers.state[k]="disk" end
      img:release()
    end
  end
end
function Covers.begin_frame()
  Covers.visible={}; Covers.pinned={}; Covers.promoted={}; Covers.decode_budget=2
end
function Covers.end_frame()
  Fetcher.drop_covers(Covers.visible)
  trim()
  Covers.visible=nil; Covers.pinned=nil; Covers.promoted=nil; Covers.decode_budget=nil
end
function Covers.cache_stats()
  return {entries=#Covers.order,estimated_bytes=Covers.bytes}
end
local failures={}
local function ready(key)
  failures[key],Covers.retry_at[key]=nil,nil
end
local function failed(key,reason)
  local n=math.min(4,(failures[key] or 0)+1)
  failures[key]=n
  Covers.state[key]="failed"
  Covers.retry_at[key]=love.timer.getTime()+10*2^(n-1)
  U.log("capa: falha",key,tostring(reason or "arquivo indisponível"))
end

function Covers.set_online(online)
  if online==nil or online==Covers.online then return end
  local was=Covers.online
  Covers.online=online
  if not online then Fetcher.drop_covers()
  elseif was==false then
    Covers.generation=(Covers.generation or 0)+1
    Covers.retry_failed()
    if Covers.bulk and Covers.bulk.paused then Covers.bulk.step() end
  end
end
-- Keep display textures small enough to retain a full 6x2 grid and 3D
-- carousel on the RK3326. Original artwork remains untouched on disk.
local function display_texture(img)
  local g=love.graphics
  local iw,ih=img:getDimensions()
  local max_side=512
  if math.max(iw,ih)<=max_side or not g.newCanvas or not g.push or not g.pop then return img end
  local scale=max_side/math.max(iw,ih)
  local w,h=math.max(1,math.floor(iw*scale+.5)),math.max(1,math.floor(ih*scale+.5))
  local canvas
  local ok=pcall(function()
    canvas=g.newCanvas(w,h,{format="rgba8",msaa=0,dpiscale=1})
    canvas:renderTo(function()
      g.push("all")
      local drawn,err=pcall(function()
        g.origin();g.setScissor();g.setShader()
        g.setBlendMode("replace");g.clear(0,0,0,0);g.setColor(1,1,1,1)
        g.draw(img,0,0,0,w/iw,h/ih)
      end)
      g.pop()
      if not drawn then error(err) end
    end)
  end)
  if not ok then
    if canvas and canvas.release then canvas:release() end
    return img
  end
  if img.release then img:release() end
  return canvas
end

local function load_image(key, path_in_save, abs)
  if Covers.decode_budget then Covers.decode_budget=Covers.decode_budget-1 end
  local ok, img = pcall(function()
    if abs then
      local data = U.read_file(abs)
      if not data then error("sem arquivo") end
      local fd = love.filesystem.newFileData(data, "cover")
      local ok_data,decoded=pcall(love.image.newImageData,fd)
      if fd.release then fd:release() end
      if not ok_data then error(decoded) end
      local ok_img,texture=pcall(love.graphics.newImage,decoded)
      if decoded.release then decoded:release() end
      if not ok_img then error(texture) end
      return texture
    end
    return love.graphics.newImage(path_in_save)
  end)
  if ok and img then
    img:setFilter("linear", "linear")
    if img.getDimensions then img=display_texture(img) end
    img:setFilter("linear", "linear")
    ready(key)
    local w,h=256,256
    if img.getDimensions then w,h=img:getDimensions() end
    Covers.sizes[key]=w*h*4
    Covers.bytes=Covers.bytes+Covers.sizes[key]
    Covers.mem[key] = img
    Covers.state[key] = "ready"
    touch(key)
    return img
  end
  U.log("capa invalida:", key, tostring(img))
  failed(key)
  return nil
end

local function request(p,kind,cb,priority)
  local key=file_name(p)
  local pending=Covers.inflight[key]
  if pending then
    if priority then pending.priority=true end
    if cb then pending[#pending+1]=cb end
    if kind~="cover" then pending.kind="cover_all" end
    if Fetcher.promote_cover then Fetcher.promote_cover(pending.id,kind~="cover",priority) end
    return
  end
  pending={kind=kind,priority=priority};if cb then pending[1]=cb end
  local generation=Covers.generation or 0
  Covers.inflight[key]=pending
  Covers.state[key]="loading"
  local function finish(ok,path,reason)
    Covers.inflight[key]=nil
    if ok then Covers.state[key]="disk";ready(key)
    elseif reason=="cancelado" or Covers.online==false or generation~=(Covers.generation or 0) then Covers.state[key]=nil
    else failed(key,reason) end
    for _,fn in ipairs(pending) do pcall(fn,ok,path,reason) end
  end
  pending.id=Fetcher.get(kind,p.cover,Covers.abs_dir.."/"..key,function(ok,path,reason)
    if not ok and reason~="cancelado" and Covers.online~=false and generation==(Covers.generation or 0) and p.cover_archive then
      pending.id=Fetcher.get(pending.kind,p.cover_archive,Covers.abs_dir.."/"..key,finish,pending.priority)
    else finish(ok,path,reason) end
  end,priority)
end

--- Devolve a imagem (ou nil enquanto carrega/sem capa). Nunca bloqueia na rede.
function Covers.get(p,priority)
  if not p or type(p.cover)~="string" or p.cover=="" then return nil end
  local key=file_name(p)
  if Covers.visible and p.cover:match("^https?://") then Covers.visible[Covers.abs_dir.."/"..key]=true end
  local img = Covers.mem[key]
  if img then touch(key); return img end
  local st = Covers.state[key]
  if st=="loading" then
    if priority and Covers.inflight[key] and (not Covers.promoted or not Covers.promoted[key]) then
      if Covers.promoted then Covers.promoted[key]=true end
      Fetcher.promote_cover(Covers.inflight[key].id,false,true)
    end
    return nil
  end
  if st=="failed" and love.timer.getTime()<(Covers.retry_at[key] or 0) then return nil end

  -- capa local (caminho relativo a pasta do app)
  if not p.cover:match("^https?://") then
    if Covers.decode_budget and Covers.decode_budget<=0 then return nil end
    local abs = p.cover:sub(1, 1) == "/" and p.cover or (C.APP_DIR .. "/" .. p.cover)
    if p.cover:sub(1, 1) ~= "/" and love.filesystem.getInfo(p.cover) then return load_image(key, p.cover) end
    if U.file_size(abs) then return load_image(key, nil, abs) end
    failed(key)
    return nil
  end

  local f = file_for(p)
  if love.filesystem.getInfo(f) then
    if Covers.decode_budget and Covers.decode_budget<=0 then return nil end
    local img=load_image(key,f)
    if not img then love.filesystem.remove(f) end
    return img
  end
  if Covers.online~=false then request(p,"cover",nil,priority) end
  return nil
end

--- caminho absoluto da capa ja baixada (ou nil)
function Covers.disk_file(p)
  if not p or not p.cover or p.cover == "" then return nil end
  if not p.cover:match("^https?://") then
    local abs = p.cover:sub(1, 1) == "/" and p.cover or (C.APP_DIR .. "/" .. p.cover)
    return U.file_size(abs) and abs or nil
  end
  if love.filesystem.getInfo(file_for(p)) then return Covers.abs_dir .. "/" .. file_name(p) end
  return nil
end

--- garante a capa em disco e chama cb(caminho ou nil)
function Covers.fetch_file(p, cb)
  local f = Covers.disk_file(p)
  if f or not p or not p.cover or not p.cover:match("^https?://") then cb(f); return end
  request(p,"cover_all",function(ok) cb(ok and Covers.disk_file(p) or nil) end,true)
end

function Covers.is_loading(p)
  return p and type(p.cover)=="string" and p.cover~="" and Covers.state[file_name(p)]=="loading"
end

--- Ao trocar de catalogo/tela: libera pedidos pendentes
function Covers.reset_pending()
  Fetcher.drop_covers()
  -- Active requests retain their state; callbacks clear cancelled queued jobs.
end

--- Apaga as capas baixadas (serao baixadas de novo quando aparecerem)
function Covers.clear_disk()
  if next(Covers.inflight) or Covers.bulk then return false end
  for _, f in ipairs(love.filesystem.getDirectoryItems(Covers.dir)) do
    love.filesystem.remove(Covers.dir .. "/" .. f)
  end
  for k, img in pairs(Covers.mem) do if img.release then img:release() end end
  Covers.mem, Covers.order, Covers.state, Covers.retry_at = {}, {}, {}, {}
  Covers.sizes,Covers.bytes,failures={},0,{}
  return true
end

-- ---------------------------------------------------------------------------
-- Baixar todas as capas do catalogo (Configuracoes > Armazenamento)
-- Uma capa por vez, na mesma fila das capas da tela (tipo proprio, para que a
-- troca de tela nao cancele o lote). So capas da internet que ainda nao estao
-- no console. Cancelar: termina a capa em andamento e para.
Covers.bulk = nil

--- ports do catalogo com capa da internet que ainda nao foi baixada
function Covers.missing(ports)
  local list = {}
  for _, p in ipairs(ports or {}) do
    if p.cover and p.cover:match("^https?://") and not Covers.disk_file(p) then list[#list + 1] = p end
  end
  return list
end

--- inicia o lote. on_done(job) ao terminar ou cancelar
function Covers.bulk_start(ports, on_done)
  if Covers.bulk then return false end
  local list = Covers.missing(ports)
  local job = { list = list, total = #list, i = 0, ok = 0, failed = 0, cancel = false, on_done = on_done }
  Covers.bulk = job
  local function step()
    if job.cancel or job.i >= job.total then
      Covers.bulk = nil
      job.finished = true
      U.log("capas: lote terminado", job.ok, "ok,", job.failed, "falhas de", job.total, job.cancel and "(cancelado)" or "")
      if job.on_done then pcall(job.on_done, job) end
      return
    end
    if Covers.online==false then job.paused=true;return end
    job.paused=false
    job.i = job.i + 1
    local p = job.list[job.i]
    job.cur = p
    if Covers.disk_file(p) then job.ok = job.ok + 1; return step() end
    request(p,"cover_all",function(ok)
      if ok then
        job.ok = job.ok + 1
        if Covers.state[file_name(p)] ~= "ready" then Covers.state[file_name(p)] = "disk" end
      else
        if Covers.online==false then job.i=job.i-1 else job.failed = job.failed + 1 end
      end
      step()
    end)
  end
  job.step=step
  step()
  return true
end

function Covers.bulk_cancel()
  if Covers.bulk then
    Covers.bulk.cancel=true
    if Covers.bulk.paused then Covers.bulk.step() end
  end
end

--- Tentar de novo capas que falharam (ex.: depois de reconectar)
function Covers.retry_failed()
  for k, v in pairs(Covers.state) do
    if v == "failed" then Covers.state[k]=nil;ready(k) end
  end
end

return Covers
