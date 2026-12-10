-- Original Luna-inspired native renderer. No external OS assets.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
local function h(s)return T.parse_hex(s) end
local white,ink,blue,edge,beige=h("#FFFFFF"),h("#102C55"),h("#2368CE"),h("#1045A0"),h("#ECE9D8")
M.white,M.ink,M.blue=white,ink,blue
function M.rect(x,y,w,h,c,r) if w>0 and h>0 then lg.setColor(c);lg.rectangle("fill",x,y,w,h,r or 0,r or 0) end end
function M.line(x,y,w,hh,c) if w>0 and hh>0 then lg.setColor(c);lg.setLineWidth(1);lg.rectangle("line",x+.5,y+.5,math.max(0,w-1),math.max(0,hh-1)) end end
function M.gradient(x,y,w,hh,a,b)
  if w<=0 or hh<=0 then return end
  local n=math.min(24,math.ceil(hh))
  for i=0,n-1 do local k=i/math.max(1,n-1);M.rect(x,y+math.floor(i*hh/n),w,math.ceil((i+1)*hh/n)-math.floor(i*hh/n),{a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k,a[3]+(b[3]-a[3])*k,1}) end
end
local function poly(c,...)lg.setColor(c);lg.polygon("fill",...)end
local function oval(c,x,y,rx,ry)lg.setColor(c);lg.ellipse("fill",x,y,rx,ry)end
function M.wallpaper()
  M.gradient(0,0,640,480,h("#145DB5"),h("#7EC8F0"))
  for _,p in ipairs({{422,49,85,12},{450,40,40,15},{502,58,55,9},{541,135,72,8},{520,139,90,6}}) do
    for i=4,1,-1 do oval({1,1,1,.045+i*.028},p[1],p[2],p[3]+i*7,p[4]+i*2) end
  end
  local function hill(base,amp,phase,c)
    local pts={0,480,0,base+math.sin(phase)*amp}
    for x=16,640,16 do pts[#pts+1]=x;pts[#pts+1]=base+math.sin(x/640*4.5+phase)*amp end
    pts[#pts+1]=640;pts[#pts+1]=480
    poly(c,unpack(pts))
  end
  hill(268,29,2.1,h("#639D25"));hill(300,47,3.8,h("#508D13"));hill(354,56,3.6,h("#4E8B16"))
  for i=0,8 do hill(365+i*17,26,3.1+i*.13,h(i%2==0 and "#418111" or "#39770F")) end
  for i=0,220 do local x=(i*97)%640;local y=320+(i*41)%155;M.rect(x,y,1,2,{.68,.84,.2,.13}) end
end
function M.background() M.wallpaper() end
function M.window_base()
  M.rect(0,0,640,480,edge);M.rect(3,30,634,417,beige);M.rect(5,42,630,403,h("#F7F6F0"))
  M.rect(5,42,1,403,white);M.rect(634,42,1,403,h("#ACA899"))
end
function M.flag(x,y,s)
  s=s or 1
  lg.push();lg.translate(x,y);lg.scale(s,s)
  poly(h("#F05324"),0,2,9,0,10,9,1,11)
  poly(h("#80BC06"),11,0,20,2,20,11,12,9)
  poly(h("#278ED6"),1,13,10,11,11,20,2,22)
  poly(h("#FBC321"),12,11,20,13,19,22,13,20)
  lg.pop()
end
local function button(x,y,w,hh,on,c)
  M.gradient(x,y,w,hh,on and h("#D7E9FF") or white,on and h("#83B4F0") or h("#D9D5C8"))
  M.line(x,y,w,hh,c or (on and h("#2869C8") or h("#7F9DB9")))
  M.rect(x+2,y+2,w-4,1,white)
end
M.button=button
function M.panel(x,y,w,hh,o)
  o=o or {};local focused=o.border==T.c.accent or o.border==T.c.accent2
  M.rect(x,y,w,hh,o.bg or T.c.bg1,2);M.line(x,y,w,hh,o.border or h("#A4B5CB"))
  M.rect(x+1,y+1,w-2,1,white)
  if focused then M.rect(x+2,y+2,3,hh-4,blue) end
end
function M.card(x,y,w,hh,on,k,r,tint)
  button(x,y,w,hh,on)
  return {text=ink,dim=h("#294F7B"),faint=h("#4D657D"),icon=blue,light=true},x,y,w,hh
end
function M.titlebar(title,right)
  M.gradient(0,0,640,28,h("#388BF3"),h("#064CB9"))
  M.rect(0,0,640,2,h("#84B8FE"));G.brand_in_box(5,2,103,24)
  G.text_fit(T.f.bodyb,title or "",112,5,right and 260 or 434,white)
  if right then G.text_fit(T.f.small,right,385,7,165,white) end
  for i=0,2 do local x=570+i*22;M.gradient(x,4,20,20,i==2 and h("#F68A62") or h("#78B5FE"),i==2 and h("#C43720") or h("#175FC4"));M.line(x,4,20,20,white)
    local c=white;M.rect(x+5,17,10,2,c)
    if i==1 then M.line(x+5,9,10,10,c) elseif i==2 then lg.setColor(c);lg.setLineWidth(2);lg.line(x+6,9,x+14,18);lg.line(x+14,9,x+6,18);lg.setLineWidth(1) end
  end
  M.gradient(0,28,640,13,white,beige);M.rect(0,40,640,1,h("#A9B8CB"))
end
M.header=M.titlebar
function M.bar(y)
  M.gradient(0,y,640,32,h("#408EF3"),h("#1248AF"));M.rect(0,y,640,2,h("#76B7FE"))
end
function M.key(btn,x,y,w,label)
  button(x,y,w,16,false,h("#FFFFFF"))
  if btn=="dpad" then M.rect(x+6,y+3,4,10,ink);M.rect(x+3,y+6,10,4,ink)
  else G.text(T.f.pix8,label,x+(w-T.f.pix8:getWidth(label))/2,y+(16-T.f.pix8:getHeight())/2,ink) end
  return w
end
function M.progress(x,y,w,hh,f)
  M.rect(x,y,w,hh,white);M.line(x,y,w,hh,h("#7F9DB9"))
  local width=math.max(0,(w-4)*(f or 0))
  local step=math.max(5,hh*.65)
  for i=0,math.ceil(width/step)-1 do local ww=math.min(step-2,width-i*step);M.gradient(x+2+i*step,y+2,ww,hh-4,h("#97DD5E"),h("#369525")) end
end
function M.busy(x,y,w,hh,t)
  M.rect(x,y,w,hh,white);M.line(x,y,w,hh,h("#7F9DB9"))
  local span=math.max(0,w-4);local start=(t*.5%1)*span
  M.gradient(x+2+start,y+2,math.min(span-start,span*.28),hh-4,h("#97DD5E"),h("#369525"))
end
function M.dialog(d)
  local w=510;local list=d.list;local n=#d.buttons;local rh=math.min(34,math.floor(210/math.max(1,n)))
  local reserve=list and n*(rh+4)+16 or 48
  local f,lines,lh=G.fit_lines(T.f.body,d.body or "",w-70,math.max(20,380-reserve-44))
  local hh=54+#lines*lh+reserve;local x,y=(640-w)/2,(480-hh)/2
  M.rect(0,0,640,480,{0,0,0,.35});M.rect(x+3,y+4,w,hh,{0,0,0,.3});M.rect(x,y,w,hh,edge,4)
  M.rect(x+3,y+25,w-6,hh-28,beige)
  M.gradient(x+2,y+2,w-4,23,h("#4595FA"),h("#0754C7"));G.text_fit(T.f.bodyb,d.title or "",x+9,y+5,w-36,white)
  M.gradient(x+w-25,y+4,20,19,h("#F58B63"),h("#C6301C"));G.text(T.f.bodyb,"×",x+w-21,y+4,white)
  require("ui.xp_icons").draw(d.kind=="error" and "exit" or "about",x+11,y+34,nil,1.2)
  local ty=y+35;for _,line in ipairs(lines) do G.text(f,line,x+49,ty,ink);ty=ty+lh end
  if list then
    for i,b in ipairs(d.buttons) do local by=ty+8+(i-1)*(rh+4);button(x+16,by,w-32,rh,i==d.sel);G.text_fit(T.f.bodyb,b.label or "",x+26,by+math.max(1,(rh-T.f.bodyb:getHeight())/2),w-52,ink) end
  else
    local bw=math.min(150,(w-32)/math.max(1,n)-6);local total=n*(bw+6)-6;local bx=x+(w-total)/2
    for i,b in ipairs(d.buttons) do button(bx,y+hh-37,bw,27,i==d.sel);G.text(T.f.small,b.label or "",bx+3,y+hh-31,ink,"center",bw-6);bx=bx+bw+6 end
  end
end
return M
