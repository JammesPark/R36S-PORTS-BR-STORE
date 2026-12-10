-- Aero renderer: Vista Aurora, green-tinted glass and dark taskbar, native 640x480.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
local function h(s)return T.parse_hex(s)end
M.hex=h;M.white=h("#FFFFFF");M.ink=h("#203B35");M.blue=h("#25694D")
local W,I=M.white,M.ink
function M.rect(x,y,w,hh,c,r)if w>0 and hh>0 then lg.setColor(c);lg.rectangle("fill",x,y,w,hh,r or 0,r or 0)end end
function M.edge(x,y,w,hh,c,r)if w>1 and hh>1 then lg.setColor(c);lg.setLineWidth(1);lg.rectangle("line",x+.5,y+.5,w-1,hh-1,r or 0,r or 0)end end
function M.grad(x,y,w,hh,a,b)
 if w<=0 or hh<=0 then return end
 local n=math.min(24,math.ceil(hh))
 for i=0,n-1 do local k=i/math.max(1,n-1);M.rect(x,y+math.floor(i*hh/n),w,math.ceil((i+1)*hh/n)-math.floor(i*hh/n),{a[1]+(b[1]-a[1])*k,a[2]+(b[2]-a[2])*k,a[3]+(b[3]-a[3])*k,(a[4] or 1)+((b[4] or 1)-(a[4] or 1))*k})end
end
function M.gloss(x,y,w,hh,a,b,c,d)
 M.grad(x,y,w,hh*.48,a,b);M.grad(x,y+math.floor(hh*.48),w,hh-math.floor(hh*.48),c,d)
end
function M.txt(f,s,x,y,w,c)G.text_fit(f,s or "",x,y,w,c or I)end
-- The background is rendered once into the existing GFX background canvas.
function M.background()
 -- Aurora wallpaper: layered translucent waves on a blue-green desktop.
 -- Render once into GFX's background canvas, never every frame.
 M.grad(0,0,640,480,h("#071C3D"),h("#155B60"))
 local function glow(cx,cy,r,col)
  for i=24,1,-1 do
   lg.setColor(col[1],col[2],col[3],.025)
   lg.circle("fill",cx,cy,r*i/24,48)
  end
 end
 glow(510,88,270,h("#459ED0"))
 glow(120,420,250,h("#18B879"))
 glow(520,440,290,h("#3674A0"))
 local bands={
  {offset=76,amp=82,width=66,col={.10,.62,.71,.24}},
  {offset=35,amp=64,width=55,col={.18,.83,.62,.32}},
  {offset=4,amp=53,width=40,col={.52,.95,.35,.42}},
  {offset=-22,amp=42,width=25,col={.65,1,.78,.28}},
 }
 for _,v in ipairs(bands) do
  local function point(t)
   return 422-330*t+math.sin(t*math.pi*1.55)*v.amp+v.offset
  end
  for i=0,63 do
   local t,u=i/64,(i+1)/64
   local x,y=t*640,point(t);local xx,yy=u*640,point(u)
   lg.setColor(v.col)
   lg.polygon("fill",x,y,xx,yy,xx,yy+v.width,x,y+v.width)
  end
  for j=1,3 do
   local pts={}
   for i=0,64 do local t=i/64;pts[#pts+1]=t*640;pts[#pts+1]=point(t)+j*3 end
   lg.setColor(.73,1,.86,.14/j);lg.setLineWidth(4-j);lg.line(pts)
  end
 end
 lg.setLineWidth(1);lg.setColor(1,1,1,1)
end
function M.glass(x,y,w,hh,dark)
 M.rect(x+3,y+4,w,hh,{0,.08,.10,.52},7)
 M.rect(x,y,w,hh,dark and {.08,.18,.20,.96} or {.64,.79,.76,.94},7)
 M.grad(x+2,y+2,w-4,hh-4,dark and h("#385456") or h("#E1EEE4"),dark and h("#14292D") or h("#9CBFBA"))
 M.edge(x,y,w,hh,h("#D4EBDE"),7);M.edge(x+2,y+2,w-4,hh-4,{1,1,1,.38},5)
end
function M.button(x,y,w,hh,on)
 M.grad(x,y,w,hh,on and h("#F1FFF6") or h("#FFFFFF"),on and h("#C1E5D5") or h("#E6F0E9"))
 M.edge(x,y,w,hh,on and h("#73AE96") or h("#9BB9AA"),3)
 M.rect(x+2,y+2,w-4,1,W)
end
function M.panel(x,y,w,hh,o)
 o=o or {};local on=o.border==T.c.accent or o.border==T.c.accent2
 M.rect(x,y,w,hh,o.bg or T.c.bg1,3);M.edge(x,y,w,hh,o.border or h("#B0C9C0"),3)
 if on then M.edge(x+2,y+2,w-4,hh-4,h("#D0F1DC"),2)end
end
function M.card(x,y,w,hh,on,k,r,tint)
 M.button(x,y,w,hh,on)
 return {text=I,dim=h("#405C51"),faint=h("#60766C"),icon=M.blue,light=true},x,y,w,hh
end
function M.controls(x,y)
 for i=0,2 do local w=i==2 and 34 or 24;local xx=x+i*24
  M.gloss(xx,y,w,18,i==2 and h("#F7C3B1") or h("#F2FAFF"),i==2 and h("#DF775F") or h("#91C7EC"),i==2 and h("#B73525") or h("#5698C9"),i==2 and h("#E7866C") or h("#9CD1F5"))
  M.edge(xx,y,w,18,h("#376B93"),2)
  G.text(T.f.bodyb,({"−","□","×"})[i+1],xx,y+1,W,"center",w)
 end
end
function M.header(title,right)
 M.gloss(0,0,640,27,h("#E0F2E9"),h("#A5CDC0"),h("#80AEA4"),h("#CEE8D9"))
 G.brand_in_box(5,1,103,25);M.txt(T.f.bodyb,title,112,5,right and 260 or 434,I)
 if right then M.txt(T.f.small,right,385,7,161,I)end
 M.controls(554,3)
 M.grad(0,28,640,13,h("#F5FBF7"),h("#D4E6DF"));M.rect(0,40,640,1,h("#90AEA6"))
end
function M.window_base()
 M.glass(2,2,636,444,false);M.rect(5,42,630,403,h("#FFFFFF"));M.edge(5,42,630,403,h("#90AEA6"))
end
function M.bar(y)
 M.gloss(0,y,640,32,h("#738E90"),h("#3F5E62"),h("#10292F"),h("#29474A"));M.rect(0,y,640,1,h("#B9D6D3"))
end
function M.key(btn,x,y,w,label)
 M.button(x,y,w,16,false)
 if btn=="dpad" then M.rect(x+6,y+3,4,10,I);M.rect(x+3,y+6,10,4,I)
 else G.text(T.f.pix8,label,x+(w-T.f.pix8:getWidth(label))/2,y+(16-T.f.pix8:getHeight())/2,I)end
 return w
end
function M.progress(x,y,w,hh,f)
 M.rect(x,y,w,hh,h("#EDF4EF"));M.edge(x,y,w,hh,h("#7F9DB9"),2)
 M.gloss(x+2,y+2,math.max(0,(w-4)*(f or 0)),hh-4,h("#E5F9CE"),h("#82D440"),h("#3C9D1E"),h("#A2E16B"))
end
function M.busy(x,y,w,hh,t)
 M.rect(x,y,w,hh,h("#EDF4EF"));M.edge(x,y,w,hh,h("#7F9DB9"),2)
 local span=math.max(0,w-4);local start=(t*.5%1)*span
 M.grad(x+2+start,y+2,math.min(span-start,span*.25),hh-4,h("#B9E986"),h("#4FA52A"))
end
function M.dialog(d)
 local w=510;local n=#d.buttons;local rh=math.min(34,math.floor(210/math.max(1,n)))
 local reserve=d.list and n*(rh+4)+16 or 48
 local f,lines,lh=G.fit_lines(T.f.body,d.body or "",w-70,math.max(20,380-reserve-44))
 local hh=54+#lines*lh+reserve;local x,y=(640-w)/2,(480-hh)/2
 M.rect(0,0,640,480,{0,.1,.2,.38});M.glass(x,y,w,hh,false)
 M.rect(x+5,y+27,w-10,hh-32,W);M.edge(x+5,y+27,w-10,hh-32,h("#90AEA6"))
 M.txt(T.f.bodyb,d.title or "",x+9,y+6,w-54,I)
 M.gloss(x+w-39,y+4,33,18,h("#F7C3B1"),h("#DF775F"),h("#B73525"),h("#E7866C"));G.text(T.f.bodyb,"×",x+w-39,y+5,W,"center",33)
 require("ui.vista_icons").draw(d.kind=="error" and "exit" or "about",x+12,y+35,nil,1.25)
 local ty=y+36;for _,line in ipairs(lines)do G.text(f,line,x+50,ty,I);ty=ty+lh end
 M.grad(x+6,y+hh-reserve-3,w-12,reserve-3,h("#F5FBF7"),h("#DFEDE5"))
 if d.list then for i,b in ipairs(d.buttons)do local by=ty+8+(i-1)*(rh+4);M.button(x+16,by,w-32,rh,i==d.sel);M.txt(T.f.bodyb,b.label,x+26,by+math.max(1,(rh-T.f.bodyb:getHeight())/2),w-52,I)end
 else local bw=math.min(150,(w-32)/math.max(1,n)-6);local bx=x+(w-(n*(bw+6)-6))/2
 for i,b in ipairs(d.buttons)do M.button(bx,y+hh-37,bw,27,i==d.sel);G.text(T.f.small,b.label or "",bx+3,y+hh-31,I,"center",bw-6);bx=bx+bw+6 end end
end
return M
