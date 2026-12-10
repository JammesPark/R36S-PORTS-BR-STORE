-- Aurora 3D case: shared original shell, existing artwork textures, no per-port files.
-- Pure geometry is exposed for tests; draw allocates only two shared textures and one mesh.
local M={}
local W,H=256,352
-- Full bleed behind the transparent branding/plastic overlay. A small overlap prevents seams.
local AP={x=5/W,y=6/H,w=246/W,h=340/H}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function lerp(a,b,t)return a+(b-a)*t end
local function point(q,u,v)
  return lerp(lerp(q[1],q[3],u),lerp(q[7],q[5],u),v),
         lerp(lerp(q[2],q[4],u),lerp(q[8],q[6],u),v)
end
function M.subquad(q,x,y,w,h)
  local a,b=point(q,x,y);local c,d=point(q,x+w,y)
  local e,f=point(q,x+w,y+h);local g,i=point(q,x,y+h)
  return {a,b,c,d,e,f,g,i}
end
function M.aperture(q) return M.subquad(q,AP.x,AP.y,AP.w,AP.h) end
-- Crop in texture coordinates, NOT in the destination geometry. The entire
-- print area is always covered; no letterboxing, no stretching of the source.
function M.crop(iw,ih,aspect)
  aspect=aspect or (AP.w*W)/(AP.h*H)
  if not iw or not ih or iw<=0 or ih<=0 or aspect<=0 then return {0,0,1,1} end
  local ratio=iw/ih
  local u,v=1,1
  if ratio>aspect then u=aspect/ratio else v=ratio/aspect end
  -- Center horizontally; a slight upper bias on tall art helps preserve titles.
  local x=(1-u)/2;local y=(1-v)*.40
  return {x,y,x+u,y+v}
end
function M.uv(crop,flip)
  local x,y,r,b=crop[1],crop[2],crop[3],crop[4]
  return flip and {x,b,r,b,r,y,x,y} or {x,y,r,y,r,b,x,b}
end
function M.geometry(cx,bottom,w,h,d)
  d=clamp(d or 0,-3,3)
  local x=cx-w/2;local y=bottom-h
  local depth=w*(.075+.055*math.min(1,math.abs(d)))
  local l=math.max(0,-d)*h*.065
  local r=math.max(0,d)*h*.045+h*.018
  local front={x+depth,y+l+2,x+w,y+r,x+w,bottom-r*.20,x+depth,bottom-l*.20}
  local spine={x,y+l+depth*.29,x+depth,y+l+2,x+depth,bottom-l*.20,x,bottom-l*.20-depth*.30}
  return front,spine
end
local function reflect(q,bottom,height)
  -- Fold front and spine vertically about the floor; squash to the old reflection height.
  local miny=math.min(q[2],q[4],q[6],q[8])
  local maxy=math.max(q[2],q[4],q[6],q[8])
  local scale=height/math.max(1,maxy-miny)
  local function ry(y)return bottom+3+(maxy-y)*scale end
  return {q[7],ry(q[8]),q[5],ry(q[6]),q[3],ry(q[4]),q[1],ry(q[2])}
end
local mesh,front_tex,spine_tex
local function assets(lg)
  if not front_tex then
    front_tex=lg.newImage("assets/aurora_case/front.png")
    spine_tex=lg.newImage("assets/aurora_case/spine.png")
    front_tex:setFilter("linear","linear");spine_tex:setFilter("linear","linear")
  end
  if not mesh then mesh=lg.newMesh(4,"fan","dynamic") end
end
local function quad(lg,image,q,alpha,flip,shade,crop)
  local uvs=M.uv(crop or {0,0,1,1},flip)
  shade=shade or 1
  for i=1,4 do local j=i*2
    mesh:setVertex(i,q[j-1],q[j],uvs[j-1],uvs[j],shade,shade,shade,alpha[i] or 1)
  end
  mesh:setTexture(image);lg.setColor(1,1,1,1);lg.draw(mesh);mesh:setTexture()
end
local full={1,1,1,1}
local fade={.15,.15,0,0}
function M.draw(p,cx,bottom,w,h,d,placeholder,reflection,focus)
  local lg=love.graphics
  local T=require("ui.theme")
  local G=require("ui.gfx")
  if w<12 or h<16 then return end
  assets(lg)
  local front,spine=M.geometry(cx,bottom,w,h,d)
  local shade=1-.12*math.min(1,math.abs(d or 0))
  local img=p and (p.builtin and require("ui.tool_covers").get(p) or require("core.covers").get(p)) or nil
  local artq=M.aperture(front)
  local crop
  if img then
    -- Base aspect on the upright front dimensions; tilt is the existing 3D projection.
    local width=(front[3]-front[1])*AP.w
    local height=(h-2)*AP.h
    crop=M.crop(img:getWidth(),img:getHeight(),width/math.max(1,height))
  end
  if reflection~=false then
    local rh=math.min(32,h*.15)
    local rf=reflect(front,bottom,rh)
    quad(lg,spine_tex,reflect(spine,bottom,rh),fade,true,.75)
    if img then
      local rq=M.subquad(rf,AP.x,1-AP.y-AP.h,AP.w,AP.h)
      quad(lg,img,rq,fade,true,shade,crop)
    end
    -- Transparent overlay is drawn LAST in the reflection, as on the real face.
    quad(lg,front_tex,rf,fade,true,shade)
  end
  quad(lg,spine_tex,spine,full,false,shade*.83)
  if img then
    -- Dark printed spine from the same cover, bounded inside the plastic edge.
    local sc=M.subquad(spine,.12,.04,.76,.92)
    local u=crop[1]; local r=math.min(crop[3],u+(crop[3]-u)*.10)
    quad(lg,img,sc,full,false,shade*.48,{u,crop[2],r,crop[4]})
    quad(lg,img,artq,full,false,shade,crop)
  else
    G.color(T.c.bg2);lg.polygon("fill",artq)
  end
  -- Plastic, top brand banner and lower-right seal sit above the artwork.
  quad(lg,front_tex,front,full,false,shade)
  if not img and placeholder then
    local a=M.subquad(front,.08,.19,.84,.57)
    local x=math.max(a[1],a[7])+4;local y=math.max(a[2],a[4])+5
    local pw=math.min(a[3],a[5])-x-4;local ph=math.min(a[6],a[8])-y-5
    if pw>12 and ph>18 then placeholder(p,x,y,pw,ph) end
  end
  if focus~=false and math.abs(d or 0)<.1 then
    G.color(T.c.accent,.72);lg.setLineWidth(1.5);lg.polygon("line",front);lg.setLineWidth(1)
  end
end
return M
