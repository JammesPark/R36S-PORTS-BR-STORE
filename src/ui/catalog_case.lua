-- Reusable clear case with a separate printed spine.
-- Shared overlay and four-vertex mesh. Existing cover is cropped proportionally.
local M={}
local lg=love.graphics
local unpack=table.unpack or unpack
local W,H=256,394
local mesh,front,spine,brand
local function color(r,g,b,a) lg.setColor(r,g,b,a or 1) end
local function rect(x,y,w,h,r,g,b,a,rad)
 color(r,g,b,a);lg.rectangle("fill",x,y,w,h,rad or 0,rad or 0)
end
local function frame(x,y,w,h,r,g,b,a,lw,rad)
 color(r,g,b,a);lg.setLineWidth(lw);lg.rectangle("line",x,y,w,h,rad or 0,rad or 0)
end
-- setMode clears canvas contents even when returning to the same size.
function M.reset_display()
 if front then front:release();front=nil end
 if spine then spine:release();spine=nil end
 if mesh then mesh:release();mesh=nil end
end
local function assets()
 if front then return end
 brand=brand or lg.newImage("assets/logo/logo_wordmark_hd.png");brand:setFilter("linear","linear")
 -- Build once, preserve colors and transform in the caller.
 local oldCanvas=lg.getCanvas()
 lg.push("all");lg.origin();lg.setScissor();lg.setShader();lg.setBlendMode("alpha")
 front=lg.newCanvas(W,H,{format="rgba8",dpiscale=1});front:setFilter("linear","linear")
 lg.setCanvas(front);lg.clear(0,0,0,0)
 -- Clear outer lip, two ridges and a fine inner seam around the insert.
 frame(4,4,W-8,H-8,.63,.66,.78,1,8,9)
 frame(2,2,W-4,H-4,.97,.96,1,.95,2,10)
 frame(5,5,W-10,H-10,.85,.88,1,.9,2,7)
 frame(8,8,W-16,H-16,.35,.35,.5,.8,2,5)
 frame(10,10,W-20,H-20,.99,.99,1,.96,2,4)
 color(.99,1,1,.95);lg.setLineWidth(1);lg.line(3,48,3,11,10,3,W-48,3)
 lg.line(6,H-48,6,H-12,12,H-6,W-17,H-6)
 -- Top tab occupies the left corner only. Keep the illustration clear.
 color(.31,.04,.70,1);lg.polygon("fill",10,10,121,10,109,33,105,36,10,36)
 color(.52,.18,.99,.96);lg.polygon("fill",10,10,120,10,116,17,10,29)
 color(.93,.82,1,.86);lg.line(10,36,105,36,109,33,121,10)
 local iw,ih=brand:getDimensions();local z=math.min(75/iw,22/ih)
 color(1,1,1);lg.draw(brand,18,12,0,z,z)
 -- Printed lower tab with a small handheld pictogram.
 rect(W-86,H-48,76,38,.055,.04,.09,1,4)
 frame(W-86,H-48,76,38,.67,.38,.96,1,1,4)
 frame(W-81,H-43,16,27,.98,.97,1,1,1.5,2)
 frame(W-79,H-41,12,11,.98,.97,1,1,1,1)
 color(1,1,1);lg.line(W-79,H-25,W-74,H-25);lg.line(W-76,H-27,W-76,H-22)
 lg.circle("fill",W-69,H-25,1.3);lg.circle("fill",W-72,H-21,1.3)
 lg.line(W-61,H-43,W-61,H-16)
 local k=43/iw;lg.draw(brand,W-57,H-36,0,k,k)
 spine=lg.newCanvas(48,H,{format="rgba8",dpiscale=1});spine:setFilter("linear","linear")
 lg.setCanvas(spine);lg.clear(0,0,0,0)
 rect(0,0,48,H,.70,.72,.85,1)
 rect(4,10,40,H-20,.067,.045,.105,1)
 rect(4,10,40,26,.35,.07,.8,1)
 frame(2,3,44,H-6,.99,.97,1,.94,2,4)
 frame(5,7,38,H-14,.89,.87,1,.9,1.5,3)
 color(1,1,1);local bz=math.min(115/iw,29/ih)
 lg.draw(brand,24+(ih*bz)/2,(H-iw*bz)/2,math.pi/2,bz,bz)
 frame(12,H-62,24,40,1,1,1,1,2,3)
 frame(15,H-58,18,17,1,1,1,1,1,1)
 color(1,1,1);lg.line(16,H-34,24,H-34);lg.line(20,H-38,20,H-30);lg.circle("fill",30,H-34,2)
 if oldCanvas then lg.setCanvas(oldCanvas) else lg.setCanvas() end;lg.pop()
 mesh=lg.newMesh(4,"fan","stream")
end
local function pt(q,u,v)
 return (q[1]+(q[3]-q[1])*u)*(1-v)+(q[7]+(q[5]-q[7])*u)*v,
        (q[2]+(q[4]-q[2])*u)*(1-v)+(q[8]+(q[6]-q[8])*u)*v
end
local function sub(q,x,y,w,h)
 local a,b=pt(q,x,y);local c,d=pt(q,x+w,y);local e,f=pt(q,x+w,y+h);local g,i=pt(q,x,y+h)
 return {a,b,c,d,e,f,g,i}
end
local function crop(img)
 local iw,ih=img:getDimensions();local r=iw/ih;local a=(W-20)/(H-20)
 local u,v=1,1
 if r>a then u=a/r else v=r/a end
 return {(1-u)/2,(1-v)*.4,(1+u)/2,(1-v)*.4+v}
end
local full={1,1,1,1}
local function quad(img,q,shade,alpha,flip,uv)
 uv=uv or {0,0,1,1}
 local u,v,r,b=unpack(uv)
 local coord=flip and {u,b,r,b,r,v,u,v} or {u,v,r,v,r,b,u,b}
 for i=1,4 do local j=i*2;mesh:setVertex(i,q[j-1],q[j],coord[j-1],coord[j],shade,shade,shade,alpha[i]) end
 mesh:setTexture(img);color(1,1,1);lg.draw(mesh);mesh:setTexture()
end
-- Mirror each projected column around its own lower edge; the shared hinge
-- stays continuous on both orientations. No extra texture, canvas or shader.
function M.mirror(q,scale)
 local l,r=q[8],q[6]
 return {q[1],l+(l-q[2])*scale,q[3],r+(r-q[4])*scale,q[5],r,q[7],l}
end
function M.reflection(img,face,side,shade)
 assets()
 local f,sp=M.mirror(face,.16),M.mirror(side,.16)
 local a={0,0,.22,.22}
 quad(spine,sp,shade*.8,a,false)
 if img then
  -- Evaluate the fade on the inset, using the original texture coordinates.
  local v=10/H
  quad(img,sub(f,10/W,v,1-20/W,1-2*v),shade,{.22*v,.22*v,.22*(1-v),.22*(1-v)},false,crop(img))
 end
 quad(front,f,shade,a,false)
end
function M.projected(img,face,side,top,shade,spineLeft)
 assets()
 local uv=img and crop(img)
 local inset=10
 color(.83,.84,.93,1);lg.polygon("fill",top)
 color(1,1,1,.95);lg.setLineWidth(1);lg.polygon("line",top)
 quad(spine,side,shade*.94,full,false)
 color(.07,.09,.13,1);lg.polygon("fill",face)
 -- The sleeve is rounded, but the spine and the front share a straight
 -- hinge. Back the transparent corners with the same plastic as the spine.
 local rim=inset/W
 color(.70*shade*.94,.72*shade*.94,.85*shade*.94,1)
 lg.polygon("fill",sub(face,spineLeft and 0 or 1-rim,0,rim,1))
 if img then quad(img,sub(face,inset/W,inset/H,1-2*inset/W,1-2*inset/H),shade,full,false,uv) end
 quad(front,face,shade,full,false)
end
function M.flat(img,p,x,y,w,h)
 assets()
 local z=math.min(w/W,h/H);local ww,hh=W*z,H*z;local xx,yy=x+(w-ww)/2,y+(h-hh)/2
 local q={xx,yy,xx+ww,yy,xx+ww,yy+hh,xx,yy+hh}
 color(.07,.09,.13);lg.polygon("fill",q)
 if img then quad(img,sub(q,10/W,10/H,1-20/W,1-20/H),1,full,false,crop(img))
 else require("ui.gfx").text_fit(require("ui.theme").f.small,p.name,xx+5,yy+hh*.48,ww-10,{.94,.95,1,1}) end
 quad(front,q,1,full,false)
end
return M
