-- Ajusta a STORE ao painel real, mesmo quando SDL2/KMSDRM apresenta
-- framebuffer 640x480 que o firmware estica para um painel 720x720.
-- Preserva os renderizadores 640x480 e usa uma extensao nativa em paineis quadrados.
local M = {
  logical_w = 640, logical_h = 480, base_h = 480, layout = "classic",
  width = 640, height = 480, -- superficie SDL em coordenadas LÖVE
  physical_w = 640, physical_h = 480, -- painel (Linux framebuffer/DRM)
  scale = 1, scale_x = 1, scale_y = 1,
  x = 0, y = 0, source = "fallback", detected = false,
  physical_source = "unknown",
}

local function valid(w, h)
  return type(w) == "number" and type(h) == "number"
    and w == w and h == h and w >= 160 and h >= 120
    and w <= 8192 and h <= 8192
end

local function pair(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok,w,h = pcall(fn, ...)
  if ok and valid(w,h) then return math.floor(w), math.floor(h) end
end

local function parse_mode(s)
  if type(s) ~= "string" then return nil end
  local w,h = s:match("(%d+)%s*x%s*(%d+)")
  w,h = tonumber(w),tonumber(h)
  if valid(w,h) then return w,h end
end

local function read_file(path)
  local f = io.open(path,"rb")
  if not f then return nil end
  local data = f:read(512)
  f:close()
  return data
end

local function drm_connectors()
  local ok, process = pcall(io.popen, "ls -1d /sys/class/drm/card*-* 2>/dev/null")
  if not ok or not process then return {} end
  local paths = {}
  for line in process:lines() do
    if line:match("^/sys/class/drm/card[%w%-]+$") then paths[#paths+1]=line end
  end
  process:close()
  return paths
end

-- O Linux permite obter a resolucao do painel sem depender da janela SDL.
-- Preferir fb0/mode (modo atual) a /modes (lista de suportados).
-- Se houver apenas /modes, selecionar conector DRM conectado, nao qualquer
-- saida HDMI desconectada. virtual_size e usado somente como ultimo recurso.
function M.probe_physical(read, list)
  read = read or read_file
  list = list or drm_connectors
  local fw,fh=parse_mode(read("/sys/class/graphics/fb0/mode"))
  local dw,dh,dp
  local ok, connectors = pcall(list)
  if ok and type(connectors)=="table" then
    local function priority(base)
      if type(base)~="string" then return 3 end
      if base:match("%-DSI%-") or base:match("%-eDP%-") or base:match("%-LVDS%-") or base:match("%-DPI%-") then return 0 end
      return 1
    end
    table.sort(connectors,function(a,b)
      local pa,pb=priority(a),priority(b)
      if pa~=pb then return pa<pb end
      return tostring(a)<tostring(b)
    end)
    for _,base in ipairs(connectors) do
      if type(base)=="string" and base:match("^/sys/class/drm/card[%w%-]+$") then
        local status=(read(base.."/status") or ""):match("^%s*(%S+)")
        if status=="connected" then
          dw,dh=parse_mode(read(base.."/modes"))
          if dw then dp=base.."/modes"; break end
        end
      end
    end
  end
  -- Modo fb0 pode refletir framebuffer LOGICO 640x480, escalado pelo
  -- KMS para um painel 720x720. Quando as proporcoes divergem, a saida
  -- DRM conectada representa melhor a resolucao FISICA do painel.
  if dw and fw and math.abs(dw/dh-fw/fh)>0.04 then return dw,dh,dp end
  if fw then return fw,fh,"/sys/class/graphics/fb0/mode" end
  if dw then return dw,dh,dp end
  local mw,mh=parse_mode(read("/sys/class/graphics/fb0/modes"))
  if mw then return mw,mh,"/sys/class/graphics/fb0/modes" end
  local fbs = read("/sys/class/graphics/fb0/virtual_size")
  if type(fbs)=="string" then
    local w,h=fbs:match("(%d+)%s*,%s*(%d+)")
    w,h=tonumber(w),tonumber(h)
    if valid(w,h) then return w,h,"/sys/class/graphics/fb0/virtual_size" end
  end
  return nil
end

function M.fit(w,h,lw,lh)
  lw,lh=lw or M.logical_w,lh or M.logical_h
  if not valid(w,h) or not valid(lw,lh) then w,h,lw,lh=640,480,640,480 end
  local sc=math.min(w/lw,h/lh)
  return sc,math.floor((w-lw*sc)/2+0.0001),math.floor((h-lh*sc)/2+0.0001)
end

-- O desenho acontece nas unidades de coordenada da janela LÖVE, mas pode
-- ser esticado pelo firmware quando o painel fisico tem outra proporcao.
-- Por isso os fatores X e Y podem ser DIFERENTES nas coordenadas SDL:
-- depois da conversao do firmware, a imagem fica corretamente em 4:3.
local active_driver
local function video_driver()
  if active_driver then return active_driver end
  local ok,driver=pcall(function()
    local ffi=require("ffi")
    pcall(ffi.cdef,"const char *SDL_GetCurrentVideoDriver(void);")
    local ptr=ffi.C.SDL_GetCurrentVideoDriver()
    if ptr~=nil then return ffi.string(ptr):lower() end
  end)
  if ok and driver then active_driver=driver;return driver end
  local explicit=os.getenv("SDL_VIDEODRIVER")
  if explicit then return explicit:lower() end
  if os.getenv("WAYLAND_DISPLAY") then return "wayland" end
  if os.getenv("DISPLAY") then return "x11" end
end
local function desktop_dimensions(window)
  if not window then return end
  local flags
  if window.getMode then
    local ok,_,_,mode=pcall(window.getMode)
    if ok and type(mode)=="table" then flags=mode end
  end
  local w,h=pair(window.getDesktopDimensions,flags and flags.display or 1)
  if w then return w,h end
  return pair(window.getDesktopDimensions)
end
function M.detect(graphics,window,resize_w,resize_h,read,list,driver)
  local w,h,source
  if valid(resize_w,resize_h) then
    w,h,source=math.floor(resize_w),math.floor(resize_h),"resize"
  else
    w,h=pair(graphics and graphics.getDimensions)
    if w then source="love.graphics"
    else
      w,h=pair(window and window.getMode)
      if w then source="love.window"
      else
        w,h=pair(window and window.getDesktopDimensions)
        if w then source="desktop"
        else w,h,source=640,480,"fallback" end
      end
    end
  end
  local pw,ph,p_source=M.probe_physical(read,list)
  local full=window and window.getFullscreen and window.getFullscreen() or false
  local dw,dh=desktop_dimensions(window)
  driver=driver or video_driver()
  -- A compositor can host multiple displays or a nested X server. Its active
  -- SDL output is authoritative. Host DRM/fb0 may describe an unrelated GPU.
  if full and dw and (driver=="x11" or driver=="wayland" or driver=="windows" or driver=="cocoa") then
    pw,ph,p_source=dw,dh,"SDL desktop"
  elseif full and dw==w and dh==h and pw and p_source:find("/fb0/",1,true)
      and w*h>pw*ph and ((w>=h)==(pw>=ph)) then
    pw,ph,p_source=w,h,"SDL desktop"
  end
  if not pw then pw,ph,p_source=w,h,source end
  local native_w,native_h=pw,ph
  -- DRM often reports the native portrait panel while SDL already rotates it.
  -- Use the surface orientation when the reciprocal aspect matches. Also
  -- accept the desktop mode as corroboration for a lower-resolution surface.
  -- Do not infer rotation from a mere difference in aspect (e.g. RGB30).
  local rotated=false
  if source~="fallback" and ((pw<ph and w>h) or (pw>ph and w<h)) then
    local function same_aspect(a,b)
      return math.abs(a/b - 1) <= 0.02
    end
    local desktop_matches=dw and ((dw>dh and w>h) or (dw<dh and w<h))
      and same_aspect(dw/dh,ph/pw)
    if same_aspect(w/h,ph/pw) or desktop_matches then
      pw,ph=ph,pw
      rotated=true
    end
  end
  -- The extra native region is display-only; the classic theme and recorder
  -- retain their original 640x480 geometry.
  -- SDL sometimes exposes the native portrait scanout to a landscape handheld.
  -- Rotate only the final presentation; games, themes and recordings stay 4:3.
  local turn=0
  if full and pw<ph and w<h and math.abs(pw/ph-1)>0.04 then
    local orientation=(read or read_file)("/sys/class/graphics/fbcon/rotate")
    turn=tonumber(orientation)==3 and -1 or 1
  end
  local view_w,view_h=pw,ph
  local surface_w,surface_h=w,h
  if turn~=0 then view_w,view_h=ph,pw;surface_w,surface_h=h,w end
  local square=math.abs(pw/ph-1)<=0.04
  local lh=square and math.floor(640*ph/pw+0.5) or 480
  local layout=square and "square" or "classic"
  local changed=(turn~=M.turn or full~=M.fullscreen or lh~=M.logical_h or layout~=M.layout or native_w~=M.native_w or native_h~=M.native_h or rotated~=M.rotated or w~=M.width or h~=M.height or pw~=M.physical_w
    or ph~=M.physical_h or source~=M.source or p_source~=M.physical_source)
  M.native_w,M.native_h,M.rotated=native_w,native_h,rotated
  M.width,M.height,M.source=w,h,source
  M.turn,M.fullscreen,M.driver=turn,full,driver
  M.physical_w,M.physical_h,M.physical_source=pw,ph,p_source
  M.detected = source~="fallback" or p_source~="fallback"
  M.logical_h,M.layout=lh,layout
  M.scale,M.physical_x,M.physical_y=M.fit(view_w,view_h,640,lh)
  M.scale_x=M.scale*surface_w/view_w
  M.scale_y=M.scale*surface_h/view_h
  M.x=M.physical_x*surface_w/view_w
  M.y=M.physical_y*surface_h/view_h
  return changed
end

function M.orient(graphics)
  if M.turn==1 then graphics.translate(M.width,0);graphics.rotate(math.pi/2)
  elseif M.turn==-1 then graphics.translate(0,M.height);graphics.rotate(-math.pi/2) end
end
-- Draw at the final physical origin in one operation. The same rotation
-- and viewport are used by the inverse input transform, including offsets.
function M.present(graphics,drawable,sx,sy)
  local x,y,angle=M.x,M.y,0
  if M.turn==1 then x,y,angle=M.width-y,x,math.pi/2
  elseif M.turn==-1 then x,y,angle=y,M.height-x,-math.pi/2 end
  graphics.draw(drawable,x,y,angle,sx,sy)
end
function M.needs_canvas()
  return (M.turn or 0)~=0 or M.layout=="square" or math.abs(M.scale_x-1)>0.0001 or math.abs(M.scale_y-1)>0.0001
    or math.abs(M.x)>0.0001 or math.abs(M.y)>0.0001
end
function M.dimensions() return M.physical_w,M.physical_h end
function M.label() return string.format("%dx%d",M.physical_w,M.physical_h) end
function M.to_logical(px,py)
  if type(px)~="number" or type(py)~="number"
      or M.scale_x<=0 or M.scale_y<=0 then return nil end
  if M.turn==1 then px,py=py,M.width-px elseif M.turn==-1 then px,py=M.height-py,px end
  local x,y=(px-M.x)/M.scale_x,(py-M.y)/M.scale_y
  if x<0 or y<0 or x>=M.logical_w or y>=M.base_h then return nil end
  return x,y
end
return M
