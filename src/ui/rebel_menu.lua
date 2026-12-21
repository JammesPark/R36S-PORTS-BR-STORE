-- Native fan menu, adapted from Rebel 0.1.0. Routes are the actual Store.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.rebel_gfx")
local L=require("lib.i18n").L
local C=require("config")
local lg=love.graphics
local M={}
local hero,brand,topquad,bottomquad
-- Never duplicate the route table: read the real native menu, including OS mode.
local function items(S) return S.items end
local RI=require("ui.rebel_icons")
function M.update(_,s,dt)
  s.rebel_sel=math.max(1,math.min(#_.items,s.rebel_sel or s.sel or 1))
  s.sel=s.rebel_sel
  local anim=App and App.animations and App.animations()
  s.rebel_fan=anim and ((s.rebel_fan or s.rebel_sel)+(s.rebel_sel-(s.rebel_fan or s.rebel_sel))*math.min(1,dt*15)) or s.rebel_sel
  s.rebel_phase=anim and ((s.rebel_phase or 0)+dt*.35)%6.28318 or 0
end
function M.draw(S,s)
  local a=items(S)
  s.rebel_sel=s.rebel_sel or 1
  R.poly(R.dark,0,75,330,49,300,432,0,405)
  if not hero then local ok,img=pcall(lg.newImage,"themes/rebel/hero.jpg");if ok then hero=img end end
  if hero then
    local k=math.max(318/hero:getWidth(),198/hero:getHeight())
    G.clip(0,78,318,198);lg.setColor(1,1,1,1)
    lg.draw(hero,(318-hero:getWidth()*k)/2,78+(198-hero:getHeight()*k)/2,0,k,k);G.unclip()
  end
  R.poly(R.black,0,260,318,231,318,281,0,310)
  R.poly(R.red,0,277,308,248,296,284,0,313)
  R.slash(13,17,243,47,R.white,nil,12)
  R.slash(6,61,266,35,R.red,nil,13)
  if not brand then
    brand=lg.newImage("assets/logo/logo_wordmark_hd.png")
    brand:setFilter("linear","linear")
    local iw,ih=brand:getDimensions()
    local split=math.floor(ih*.66)
    topquad=lg.newQuad(0,0,iw,split,iw,ih)
    bottomquad=lg.newQuad(0,split,iw,ih-split,iw,ih)
  end
  local iw,ih=brand:getDimensions()
  local _,_,_,th=topquad:getViewport()
  local z=math.min(243/iw,84/ih)
  local ox=13+(243-iw*z)/2
  local oy=12+(84-ih*z)/2
  local rz=math.min(208/iw,43/th)
  lg.setColor(1,.19,.22,1);lg.draw(brand,topquad,13+(243-iw*rz)/2,18,0,rz,rz)
  lg.setColor(1,1,1,1);lg.draw(brand,bottomquad,ox,oy+th*z,0,z,z)
  R.text("REBEL",16,300,284,52,R.white,nil,true)
  R.slash(12,360,253,37,R.white,nil,15)
  R.text("E D I T I O N",27,365,220,23,R.black,nil,true)
  R.text(C.VERSION_NUM,20,407,240,14,R.gray)
  local cx,cy=298,229
  for i=0,2 do R.circle(cx,cy,39+i*7,i==1 and R.red or R.gray,false) end
  for i=0,17 do
    local angle=i/18*math.pi*2+(s.rebel_phase or 0)
    R.line(i%3==0 and R.red or R.gray,i%3==0 and 3 or 1,cx+62*math.cos(angle),cy+62*math.sin(angle),cx+72*math.cos(angle),cy+72*math.sin(angle))
  end
  R.circle(cx,cy,35,R.black,true);R.crown(cx-17,cy-10,.9,R.red)
  R.text(string.format("%02d / %02d",s.rebel_sel,#a),355,17,114,15,R.white,nil,true)
  local bw=s:draw_battery(17,625);local wx=625-bw-29
  R.text(require("core.clock").time(),wx-85,16,73,14,R.white,"right")
  local _,wifi,off=S.wifi_state();S.wifi_icon(wx,17,wifi,off)
  for i,it in ipairs(a) do
    local y=48+(i-1)*47
    local on=i==s.rebel_sel
    local move=math.max(0,1-math.abs(i-(s.rebel_fan or s.rebel_sel)))*15
    local x=350+math.abs(i-4.5)*7-move
    local w=624-x
    if on then
      R.slash(x-6,y-3,w+12,46,R.black,R.white,15,2)
      R.poly(R.red,x-23,y+20,x-8,y+11,x-8,y+29)
    end
    R.slash(x,y,w,40,on and R.red or R.white,nil,16)
    if it.id=="esthemes" then require("ui.symbols").draw(it.id,x+14,y+9,on and R.white or R.black,.92) else RI.draw(it.id,x+14,y+9,on and R.white or R.black,.92) end
    R.text(it.label,x+46,y+8,w-62,20,on and R.white or R.black,nil,true)
  end
  local hints={{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Sair")},{"x",L("Catálogo")},{"y",L("Ranking")},{"l1",L("Categorias")},{"r1",L("Novidades")},{"start",L("Downloads")}}
  if require("core.updnotice").pending() then hints[#hints+1]={"select",L("Atualizar")} end
  G.hints(hints)
end
function M.action(S,s,act)
  local a=items(S);local i=s.rebel_sel or 1
  if act=="up" or act=="left" then i=(i-2)%#a+1
  elseif act=="down" or act=="right" then i=i%#a+1
  elseif act=="a" then S.open(a[i].id)
  elseif act=="x" then App.push("store",{section="games",filter="all"})
  elseif act=="y" then S.open("ranking")
  elseif act=="l1" then S.open("categories")
  elseif act=="r1" then S.open("news")
  elseif act=="start" then S.open("downloads")
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  end
  s.rebel_sel=i;s.sel=i
end
return M
