-- Cover every pixel without cropping. Scale along the logical axes before rotation.
-- Actual SDL drawable dimensions are authoritative: a physically rotated
-- panel already presented in landscape must NOT be rotated a second time.
local V={}
function V.rotation(w,h,mode)
  if mode=="cw" then return math.pi/2 end
  if mode=="ccw" then return -math.pi/2 end
  if mode=="normal" then return 0 end
  return h>w and math.pi/2 or 0
end
function V.fit(w,h,lw,lh,mode)
  local a=V.rotation(w,h,mode)
  local x,y=w/lw,h/lh
  if a~=0 then x,y=h/lw,w/lh end
  return {cx=w/2,cy=h/2,angle=a,sx=x,sy=y,ox=-lw/2,oy=-lh/2,
    width=w,height=h}
end
return V
