-- Game catalog only. Tools and My Ports keep their original theme renderers.
local G, T = require("ui.gfx"), require("ui.theme")
local Covers, Fav = require("core.covers"), require("core.favorites")
local Modes = require("ui.catalog_modes")
local lg = love.graphics
local Art = {}
local Case=require("ui.catalog_case")
local function caption(s)
  local p = s.items[s.sel]
  local x = 16
  if Fav.is(p) then
    require("ui.icons").draw("generic", x, 417, T.c.yellow, 0.7)
    x = x + 24
  end
  G.text_fit(T.base_font(T.f.h3),p.name,x,414,624-x,T.c.text)
end

function Art.grid(s, cols)
  local first, last = Modes.page(s.sel, cols)
  local pitch = 620/cols
  local h = 154
  Covers.get(s.items[s.sel],true)
  for i=first,math.min(last,#s.items) do
    local p, k = s.items[i], i-first
    local cx, y = 10 + (k%cols+0.5)*pitch, 87 + math.floor(k/cols)*162
    local img = Covers.get(p)
    local w = pitch-12
    local x = math.floor(cx-w/2)
    Case.flat(img,p,x,y,w,h)
    if Fav.is(p) then G.tag("FAV",x+3,y+4,T.c.yellow,T.c.bg0) end
    if i==s.sel then
      G.frame(x-4,y-4,w+8,h+8,T.c.accent,6,3)
      G.rect(cx-14,y+h+2,28,4,T.c.accent,2)
    end
  end
  caption(s)
end

-- Lightweight 3D case: rotate a cuboid, project its corners and reuse one
-- textured mesh for the front artwork. No additional cover downloads.
local mesh
local function card(p, d)
  local a = math.abs(d)
  local turn = math.min(a,1)
  local cx = 320 + (d<0 and -1 or 1)*(turn*155+math.max(0,a-1)*95)
  local cy = 237 + 5*math.min(a,2)
  local h = 255/(1+0.28*a)
  local w, depth = h*0.710, h*0.146
  local yaw = d<0 and (0.53+0.26*turn) or (0.53-1.29*turn)
  local pitch = -0.045
  local cs,sn,cp,sp = math.cos(yaw),math.sin(yaw),math.cos(pitch),math.sin(pitch)
  local function project(x,y,z)
    local xx,zz = x*cs+z*sn,-x*sn+z*cs
    local yy = y*cp-zz*sp
    zz = y*sp+zz*cp
    local scale = 940/(940-zz)
    return cx+xx*scale,cy+yy*scale
  end
  local function point(x,y,z) return {project(x,y,z)} end
  local function quad(p1,p2,p3,p4) return {p1[1],p1[2],p2[1],p2[2],p3[1],p3[2],p4[1],p4[2]} end
  local x,y,z = w/2,h/2,depth/2
  local tl,tr,br,bl = point(-x,-y,z),point(x,-y,z),point(x,y,z),point(-x,y,z)
  local btl,btr,bbr,bbl = point(-x,-y,-z),point(x,-y,-z),point(x,y,-z),point(-x,y,-z)
  local face = quad(tl,tr,br,bl)
  local side = yaw>=0 and quad(btl,tl,bl,bbl) or quad(tr,btr,bbr,br)
  local top = quad(btl,btr,tr,tl)
  if math.max(tr[1],btr[1],br[1],bbr[1])<0 or math.min(tl[1],btl[1],bl[1],bbl[1])>640 then return end
  local light = 1-0.24*turn
  local img=Covers.get(p)
  Case.reflection(img,face,side,light)
  Case.projected(img,face,side,top,light,yaw>=0)
  if not img then
    local left,right=math.max(tl[1],bl[1]),math.min(tr[1],br[1])
    if right-left>20 then G.text_fit(T.f.small,p.name,left+5,cy-8,right-left-10,{.92,.94,.96,1}) end
  end
  lg.setLineWidth(1)
end

function Art.carousel(s)
  local n, offset = #s.items, s.offset or 0
  if n == 0 then return end
  local near = {}
  -- One copy per ID, even for a single favorite or a two-game category.
  for k=-math.min(3,math.floor(n/2)),math.min(3,math.floor((n-1)/2)) do
    local d = k+offset
    if d < -n/2 then d=d+n elseif d > n/2 then d=d-n end
    near[#near+1]={p=s.items[(s.sel-1+k)%n+1],d=d}
  end
  table.sort(near,function(a,b) return math.abs(a.d)>math.abs(b.d) end)
  Covers.get(s.items[s.sel],true)
  G.clip(4,84,632,324)
  for _,entry in ipairs(near) do card(entry.p,entry.d) end
  G.unclip()
  caption(s)
end

return Art
