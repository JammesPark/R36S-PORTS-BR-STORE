-- Native visual primitives for the approved Voltage concept.
-- No executable code is loaded from downloaded theme directories.
local T=require("ui.theme")
local V={}
local lg=love.graphics
function V.active() return T.style and T.style.layout=="voltage" end
local function color(c,a) lg.setColor(c[1],c[2],c[3],(c[4] or 1)*(a or 1)) end
function V.shape(mode,x,y,w,h,c,a,cut)
  if w<=0 or h<=0 then return end
  cut=math.min(cut or 9,w/4,h/3)
  color(c,a)
  lg.polygon(mode,x,y,x+w-cut,y,x+w,y+cut,x+w,y+h,x,y+h)
end
function V.background()
  lg.clear(T.c.bg0)
  lg.setLineWidth(1)
  lg.setColor(1,1,1,.025)
  for x=-T.H,T.W,49 do lg.line(x,0,x+T.H,T.H) end
end
local function line(...) lg.line(...) end
local function box(x,y,w,h) lg.rectangle("line",x,y,w,h) end
local function dot(x,y) lg.circle("fill",x,y,1.25) end
local icons={}
icons.roms=function() box(4,3,16,18);box(8,7,8,6);line(8,17,10,17);line(14,17,16,17) end
icons.bios=function()
  box(5,5,14,14);box(9,9,6,6)
  for _,v in ipairs({8,12,16}) do line(v,1,v,5);line(v,19,v,23);line(1,v,5,v);line(19,v,23,v) end
end
icons.library=function()
  lg.polygon("line",4,8,20,8,22,18,17,20,13,16,11,16,7,20,2,18)
  line(5,12,11,12);line(8,9,8,15);dot(17,11);dot(19,14)
end
icons.installed=function() box(3,5,18,15);line(3,10,21,10);line(8,15,11,18,16,12) end
icons.downloads=function() line(12,2,12,15);line(7,10,12,15,17,10);line(3,15,3,21,21,21,21,15) end
icons.favorites=function() lg.polygon("line",12,2,15,8,22,9,17,14,18,21,12,18,6,21,7,14,2,9,9,8) end
icons.esthemes=function() box(3,4,18,13);box(6,7,12,7);line(12,17,12,21);line(8,21,16,21) end
icons.tools=function() box(4,8,16,12);line(8,8,8,4,16,4,16,8);line(4,13,20,13);box(10,12,4,3) end
icons.settings=function() lg.polygon("line",9,2,14,2,15,6,19,6,22,11,19,14,20,19,15,21,12,18,8,21,4,18,5,13,2,10,5,6,9,6);lg.circle("line",12,12,3) end
icons.about=function() lg.polygon("line",12,2,21,7,21,17,12,22,3,17,3,7);dot(12,7);line(12,10,12,17) end
icons.exit=function() lg.arc("line","open",12,13,9,-.85,4.05);line(12,2,12,12) end
icons.search=function() lg.circle("line",10,10,6);line(15,15,21,21) end
icons.bolt=function() lg.polygon("fill",14,1,4,14,11,14,10,23,20,10,13,10) end
icons.cats=function() for i=0,1 do for j=0,1 do box(3+i*10,3+j*10,7,7) end end end
local aliases={cats="cats",categories="cats",themes="esthemes",set_store="roms",store="roms",roms_bios_chip="bios",games="library",set_grid="installed",mine="installed",download="downloads",set_favorites="favorites",roms_es_monitor="esthemes",es_themes="esthemes",roms_tools_kit="tools",set_about="about",set_exit="exit",refresh="downloads",generic="roms"}
function V.icon(id,x,y,c,scale)
  local fn=icons[id] or icons[aliases[id]]
  if not fn then return false end
  lg.push();lg.translate(x,y);lg.scale(scale or 1)
  color(c);lg.setLineWidth(1.7);fn();lg.pop();lg.setLineWidth(1)
  return true
end
-- Use the approved shared artwork instead of a ROM STORE wordmark.
function V.brand(G,x,y)
  return G.logo(x,y,"header")
end
function V.header(G,title,right)
  G.rect(0,0,T.W,40,T.c.bg0,0)
  G.rect(0,39,T.W,1,T.c.line)
  G.rect(0,39,165,2,T.c.accent)
  local lw=V.brand(G,12,1)
  local start=math.max(155,12+(lw or 140)+10)
  local cf=T.base_font(T.f.bodyb)
  local clock=require("core.clock").time()
  local cx=T.W-14-cf:getWidth(clock)
  G.text(cf,clock,cx,11,T.c.text)
  local limit=cx-12
  if right and right~="" and limit-start>100 then
    local rw=math.min(math.floor((limit-start)*.40),T.f.small:getWidth(right))
    G.text_fit(T.f.small,right,limit-rw,13,rw,T.c.dim)
    limit=limit-rw-10
  end
  if title and limit>start then G.text_fit(T.f.h3,title,start,10,limit-start,T.c.text) end
end
return V
