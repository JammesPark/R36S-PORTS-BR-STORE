-- Aero renderer: original artwork, geometry based on the approved 640x480 HTML.
local T=require("ui.theme")
local G=require("ui.gfx")
local lg=love.graphics
local M={}
local function h(s)return T.parse_hex(s)end
M.hex=h;M.white=h("#FFFFFF");M.ink=h("#18364E");M.blue=h("#1C5D8D")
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
local function glow(x,y,r,col)
 for i=24,1,-1 do lg.setColor(col[1],col[2],col[3],.025);lg.circle("fill",x,y,r*i/24,48)end
end
function M.background()
 M.grad(0,0,640,480,h("#082C65"),h("#0856A3"))
 glow(565,14,290,h("#1CB8E9"));glow(565,14,125,h("#82F4FF"));glow(155,312,320,h("#0D83D9"))
 local paths={{-60,390,140,230,340,10,700,-80},{-60,440,250,295,710,25},{-30,490,330,310,680,290},{-30,350,180,180,480,20},{-40,460,240,400,680,155}}
 for j,p in ipairs(paths)do
  local curve=love.math.newBezierCurve(p):render(5)
  for k=5,1,-1 do lg.setColor(.63,1,1,.035);lg.setLineWidth(k*3);lg.line(curve)end
  lg.setColor(.71,1,1,j<=3 and .65 or .4);lg.setLineWidth(1.5);lg.line(curve)
 end
 lg.setLineWidth(1)
 for _,v in ipairs({{500,45,36},{532,78,20},{105,232,22},{570,393,45},{410,335,22},{613,117,18}})do glow(v[1],v[2],v[3],h("#D0FFFF"))end
end
function M.glass(x,y,w,hh,dark)
 M.rect(x+3,y+5,w,hh,{0,.13,.3,.42},8)
 M.rect(x,y,w,hh,dark and {.19,.40,.58,.95} or {.53,.77,.91,.88},8)
 M.grad(x+2,y+2,w-4,hh-4,dark and h("#5489B3") or h("#C8EFFF"),dark and h("#163C61") or h("#8BC8ED"))
 M.edge(x,y,w,hh,h("#E2F6FF"),8);M.edge(x+2,y+2,w-4,hh-4,{1,1,1,.42},6)
end
function M.button(x,y,w,hh,on)
 M.grad(x,y,w,hh,on and h("#F1FAFF") or h("#FFFFFF"),on and h("#C3E4FF") or h("#E5EFF7"))
 M.edge(x,y,w,hh,on and h("#78B6E5") or h("#9CB8D0"),3)
 M.rect(x+2,y+2,w-4,1,W)
end
function M.panel(x,y,w,hh,o)
 o=o or {};local on=o.border==T.c.accent or o.border==T.c.accent2
 M.rect(x,y,w,hh,o.bg or T.c.bg1,3);M.edge(x,y,w,hh,o.border or h("#B5CCDE"),3)
 if on then M.edge(x+2,y+2,w-4,hh-4,h("#D1EDFF"),2)end
end
function M.card(x,y,w,hh,on,k,r,tint)
 M.button(x,y,w,hh,on)
 return {text=I,dim=h("#40566D"),faint=h("#647C90"),icon=M.blue,light=true},x,y,w,hh
end
function M.controls(x,y)
 for i=0,2 do local w=i==2 and 34 or 24;local xx=x+i*24
  M.gloss(xx,y,w,18,i==2 and h("#F7C3B1") or h("#F2FAFF"),i==2 and h("#DF775F") or h("#91C7EC"),i==2 and h("#B73525") or h("#5698C9"),i==2 and h("#E7866C") or h("#9CD1F5"))
  M.edge(xx,y,w,18,h("#376B93"),2)
  G.text(T.f.bodyb,({"−","□","×"})[i+1],xx,y+1,W,"center",w)
 end
end
function M.header(title,right)
 M.gloss(0,0,640,27,h("#E4F7FF"),h("#A8D5F1"),h("#77B4DE"),h("#C8E9FA"))
 G.brand_in_box(5,1,103,25);M.txt(T.f.bodyb,title,112,5,right and 260 or 434,I)
 if right then M.txt(T.f.small,right,385,7,161,I)end
 M.controls(554,3)
 M.grad(0,28,640,13,h("#F4FAFF"),h("#C9E1F4"));M.rect(0,40,640,1,h("#8BAAC4"))
end
function M.window_base()
 M.glass(2,2,636,444,false);M.rect(5,42,630,403,h("#FFFFFF"));M.edge(5,42,630,403,h("#8BAAC4"))
end
function M.bar(y)
 M.gloss(0,y,640,32,h("#A6D8F2"),h("#5A9CD0"),h("#103454"),h("#2A679C"));M.rect(0,y,640,1,h("#D3F5FF"))
end
function M.key(btn,x,y,w,label)
 M.button(x,y,w,16,false)
 if btn=="dpad" then M.rect(x+6,y+3,4,10,I);M.rect(x+3,y+6,10,4,I)
 else G.text(T.f.pix8,label,x+(w-T.f.pix8:getWidth(label))/2,y+(16-T.f.pix8:getHeight())/2,I)end
 return w
end
function M.progress(x,y,w,hh,f)
 M.rect(x,y,w,hh,h("#F1F6FA"));M.edge(x,y,w,hh,h("#7F9DB9"),2)
 M.gloss(x+2,y+2,math.max(0,(w-4)*(f or 0)),hh-4,h("#E5F9CE"),h("#82D440"),h("#3C9D1E"),h("#A2E16B"))
end
function M.busy(x,y,w,hh,t)
 M.rect(x,y,w,hh,h("#F1F6FA"));M.edge(x,y,w,hh,h("#7F9DB9"),2)
 local span=math.max(0,w-4);local start=(t*.5%1)*span
 M.grad(x+2+start,y+2,math.min(span-start,span*.25),hh-4,h("#B9E986"),h("#4FA52A"))
end
function M.dialog(d)
 local w=510;local n=#d.buttons;local rh=math.min(34,math.floor(210/math.max(1,n)))
 local reserve=d.list and n*(rh+4)+16 or 48
 local f,lines,lh=G.fit_lines(T.f.body,d.body or "",w-70,math.max(20,380-reserve-44))
 local hh=54+#lines*lh+reserve;local x,y=(640-w)/2,(480-hh)/2
 M.rect(0,0,640,480,{0,.1,.2,.38});M.glass(x,y,w,hh,false)
 M.rect(x+5,y+27,w-10,hh-32,W);M.edge(x+5,y+27,w-10,hh-32,h("#8BAAC4"))
 M.txt(T.f.bodyb,d.title or "",x+9,y+6,w-54,I)
 M.gloss(x+w-39,y+4,33,18,h("#F7C3B1"),h("#DF775F"),h("#B73525"),h("#E7866C"));G.text(T.f.bodyb,"×",x+w-39,y+5,W,"center",33)
 require("ui.win7_icons").draw(d.kind=="error" and "exit" or "about",x+12,y+35,nil,1.25)
 local ty=y+36;for _,line in ipairs(lines)do G.text(f,line,x+50,ty,I);ty=ty+lh end
 M.grad(x+6,y+hh-reserve-3,w-12,reserve-3,h("#F4FAFF"),h("#DBEAF6"))
 if d.list then for i,b in ipairs(d.buttons)do local by=ty+8+(i-1)*(rh+4);M.button(x+16,by,w-32,rh,i==d.sel);M.txt(T.f.bodyb,b.label,x+26,by+math.max(1,(rh-T.f.bodyb:getHeight())/2),w-52,I)end
 else local bw=math.min(150,(w-32)/math.max(1,n)-6);local bx=x+(w-(n*(bw+6)-6))/2
 for i,b in ipairs(d.buttons)do M.button(bx,y+hh-37,bw,27,i==d.sel);G.text(T.f.small,b.label or "",bx+3,y+hh-31,I,"center",bw-6);bx=bx+bw+6 end end
end
return M
