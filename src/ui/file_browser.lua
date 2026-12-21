-- Use the same catalogue, tabs and action handlers as the console layouts.
local G,T=require("ui.gfx"),require("ui.theme")
local L=require("lib.i18n").L
local Covers=require("core.covers")
local Icons=require("ui.icons")
local Catalog=require("core.catalog")
local M={}
local shell={windowsxp="xp",windows7="win7",windowsvista="vista",ubuntu="ubuntu"}
local function cover(p,x,y,w,h)
 if p.builtin then
  Icons.draw(p.icon or "tools",x+(w-24)/2,y+(h-24)/2,T.c.accent,1)
 else
  local img=Covers.get(p)
  if img then
   local iw,ih=img:getDimensions()
   local z=math.min(w/iw,h/ih)
   love.graphics.setColor(1,1,1,1)
   love.graphics.draw(img,x+(w-iw*z)/2,y+(h-ih*z)/2,0,z,z)
  else
   -- Keep a native file icon until the cover is ready.
   local size=math.min(w,h,42)
   Icons.draw("folder",x+(w-size)/2,y+(h-size)/2,T.c.accent,size/24)
  end
 end
end
local function label(p,s)
 if s.mine then return require("ui.portrow").location(p) or "" end
 return p.size_label or ""
end
local function tabs(s,sk,x,y,w,ink,xp,linux)
 local first=math.max(1,math.min(s.tab-4,#s.tabs-8))
 for i=first,math.min(#s.tabs,first+8) do
  local yy=y+(i-first)*31
  local on=i==s.tab
  if on then sk.button(x,yy,w,28,true) end
  local k=s.tabs[i].id:match("^cat:(.*)") or (s.mine and "mine" or "folder")
  Icons.draw(k,x+5,yy+5,ink,.75)
  G.text_fit(T.base_font(T.f.small),s.tabs[i].label,x+28,yy+7,w-31,on and linux and {1,1,1,1} or ink)
 end
 G.button_icon("l1",x+7,y+283);G.button_icon("r1",x+w-42,y+283)
end
local function chrome(s,id,sk,view,right,ink,dim)
 local title,cat=s:title(),s.tabs[s.tab].label
 if id=="xp" then
  sk.titlebar(title,right)
  sk.rect(0,28,640,44,T.parse_hex("#ECE9D8"))
  sk.button(7,36,33,27,false)
  G.text(T.f.h3,"‹",16,38,sk.blue)
  sk.rect(46,36,418,27,sk.white);sk.line(46,36,418,27,sk.blue)
  Icons.draw("folder",51,39,sk.blue,.86)
  G.text_fit(T.f.small,title.."  ›  "..cat,79,42,378,ink)
  Icons.draw("search",477,39,ink,.84)
  G.text_fit(T.f.small,view,505,42,129,ink)
  sk.gradient(0,72,156,374,T.parse_hex("#6997E8"),T.parse_hex("#4163BF"))
  sk.rect(8,83,140,347,T.parse_hex("#E5EDFF"),5)
  sk.gradient(8,83,140,27,sk.white,T.parse_hex("#BECFFF"))
  G.text_fit(T.f.bodyb,L("Categorias"),16,87,125,sk.blue)
  tabs(s,sk,11,115,134,ink,true,false)
  sk.rect(156,72,484,374,sk.white)
  sk.rect(156,419,484,27,T.parse_hex("#ECE9D8"))
  return 161,77,474,338,162,425
 elseif id=="ubuntu" then
  sk.window(L("Arquivos").."  ›  "..title.."  ›  "..cat,"",4)
  G.text_fit(T.f.bodyb,L("Categorias"),78,92,132,dim)
  tabs(s,sk,73,115,137,ink,false,true)
  G.text_fit(T.f.bodyb,view,229,91,234,ink)
  G.text_fit(T.f.small,right,488,94,131,dim)
  sk.rect(218,418,410,26,T.c.bg2)
  return 223,116,400,300,228,424
 else
  require("ui."..id.."_views").explorer(title,view.."     •     "..cat.."     •     "..right)
  tabs(s,sk,15,101,124,ink,false,false)
  return 148,95,478,318,17,420
 end
end
local function preview(s,p,id,sk,x,y,w,h,ink,dim)
 local xp,linux,vista=id=="xp",id=="ubuntu",id=="vista"
 local pw=math.floor(w*(linux and .48 or .44))
 local tx=x+pw+12
 if xp or vista then
  -- Filmstrip in XP, Photo Gallery lightbox in Vista.
  local hh=h-66
  sk.rect(x,y,w,hh,vista and T.parse_hex("#173132") or T.parse_hex("#EAF2FF"),4)
  cover(p,x+8,y+5,w-16,hh-10)
  local a=math.max(1,math.min(s.sel-3,#s.items-6))
  local step=math.floor(w/7)
  for i=a,math.min(a+6,#s.items) do
   local xx=x+(i-a)*step
   sk.button(xx,y+hh+4,step-3,59,i==s.sel)
   cover(s.items[i],xx+3,y+hh+7,step-9,53)
  end
  return
 end
 -- Files uses a split inspector. Explorer 7 keeps the preview on the right.
 if not linux then tx=x+9;x=x+w-pw end
 sk.card(x+2,y+6,pw-4,h-12,false)
 cover(p,x+8,y+13,pw-16,h-26)
 local tw=w-pw-22
 local f,ls,lh=G.fit_lines(T.f.bodyb,p.name,tw,61,true)
 for i,line in ipairs(ls) do G.text(f,line,tx,y+15+(i-1)*lh,ink) end
 G.text_fit(T.f.small,p.category or "",tx,y+82,tw,dim)
 G.text_fit(T.f.small,label(p,s),tx,y+103,tw,dim)
 local summary=Catalog.text(p,"short") or ""
 local ff,rows,step=G.fit_lines(T.f.small,summary,tw,h-147,true)
 for i,line in ipairs(rows) do G.text(ff,line,tx,y+132+(i-1)*step,ink) end
end
function M.draw(s,layout,mode,right)
 local id=shell[layout]
 local sk=require("ui."..id.."_skin")
 local linux=id=="ubuntu"
 local ink=linux and T.c.text or sk.ink
 local dim=linux and T.c.dim or sk.blue
 local p=s.items[s.sel]
 local cols=mode and mode.cols
 local strip=mode and mode.id=="showcase"
 local view=cols and ((id=="xp" and L("Miniaturas") or linux and L("Ícones") or L("Ícones grandes")).."  "..cols.."×2") or strip and L("Pré-visualização") or L("Lista")
 local x,y,w,h,sx,sy=chrome(s,id,sk,view,right,ink,dim)
 local tiny=T.base_font(T.f.small)
 if not p then
  G.text_fit(T.f.bodyb,L("Nenhum port encontrado"),x+18,y+h/2,w-36,dim)
  return
 end
 G.clip(x,y,w,h)
 if cols then
  local first=math.floor((s.sel-1)/(cols*2))*cols*2+1
  local cw,ch=math.floor(w/cols),math.floor(h/2)
  for i=first,math.min(first+cols*2-1,#s.items) do
   local k=i-first
   local xx,yy=x+(k%cols)*cw,y+math.floor(k/cols)*ch
   local q=s.items[i]
   if i==s.sel then sk.card(xx+1,yy+1,cw-3,ch-3,true) end
   local ph=math.min(ch-34,math.floor((cw-12)*1.37))
   cover(q,xx+6,yy+math.floor((ch-25-ph)/2),cw-12,ph)
   G.text_fit(tiny,q.name,xx+5,yy+ch-22,cw-11,ink)
  end
 elseif strip then preview(s,p,id,sk,x,y,w,h,ink,dim)
 else
  local first=math.max(1,math.min(s.sel-3,#s.items-7))
  local dy=math.floor(h/8)
  for i=first,math.min(first+7,#s.items) do
   local q=s.items[i];local yy=y+(i-first)*dy
   if i==s.sel then sk.card(x+2,yy+1,w-5,dy-2,true)
   elseif i%2==0 then sk.rect(x+2,yy+1,w-5,dy-2,linux and T.c.bg2 or T.parse_hex("#F2F7FA")) end
   cover(q,x+8,yy+3,25,dy-6)
   G.text_fit(T.base_font(T.f.bodyb),q.name,x+43,yy+math.floor((dy-17)/2),w-148,ink)
   G.text_fit(tiny,label(q,s),x+w-94,yy+math.floor((dy-14)/2),88,dim)
  end
 end
 G.unclip()
 G.text_fit(tiny,p.name,sx,sy,622-sx,ink)
end
return M
