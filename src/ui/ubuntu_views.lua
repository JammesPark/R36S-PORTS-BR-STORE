-- Native Files window with all three standard catalogue layouts.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.ubuntu_skin")
local I=require("ui.ubuntu_icons")
local L=require("lib.i18n").L
local Covers=require("core.covers")
local Favorites=require("core.favorites")
local Manifest=require("core.manifest")
local M={}
local white=X.hex("#FFFFFF")
local function cover(p,x,y,w,h)
 local im=not p.builtin and Covers.get(p) or nil
 G.cover_fit(im,p,x,y,w,h,not p.builtin and Covers.is_loading(p),App.t)
end
function M.catalog(s)
 local n=#s.items;local p=s.items[s.sel];local view=s:view_mode();local cols=s:grid_columns()
 Covers.focus_view(s,"ubuntu:"..tostring(s.filter)..":"..view..":"..s.sel,p)
 local names={grid=L("Grade de capas"),list=L("Lista"),showcase=L("Vitrine de capas")}
 X.window(L("Arquivos").."  ›  "..s:title(),string.format(L("%d de %d"),p and s.sel or 0,n).."   •   "..(names[view]or ""),4)
 X.txt(T.f.bodyb,L("Categorias"),78,92,133,T.c.dim)
 local first=math.max(1,math.min(s.tab-4,#s.tabs-9))
 for i=first,math.min(#s.tabs,first+9)do
  local y=113+(i-first)*30;local on=i==s.tab
  if on then X.button(73,y,137,28,true)end
  I.draw("cats",80,y+6,nil,.65);X.txt(T.f.small,s.tabs[i].label,102,y+7,103,on and white or T.c.text)
 end
 G.button_icon("l1",79,421);G.button_icon("r1",149,421)
 X.txt(T.f.h2,s:title(),230,91,389)
 X.txt(T.f.small,names[view]or "",231,117,384,T.c.dim)
 if p then
  if view=="grid"then
   local details=s:grid_details();local dy=details=="full"and 87 or details=="compact"and 42 or 0
   local top=140+dy
   if dy>0 then
    X.panel(230,137,388,dy-5,{bg=T.c.bg2})
    X.txt(T.f.bodyb,p.name,240,144,365)
    if details=="full"then X.txt(T.f.small,p.size_label or "",240,168,365,T.c.dim);X.txt(T.f.small,p.author or "",240,186,365,T.c.dim)end
   end
   local cw=math.floor(390/cols);local ch=math.floor((439-top)/2);local start=math.floor((s.sel-1)/(cols*2))*cols*2+1
   for i=start,math.min(n,start+cols*2-1)do
    local k=i-start;local x=230+k%cols*cw;local y=top+math.floor(k/cols)*ch;local q=s.items[i]
    X.card(x,y,cw-5,ch-5,i==s.sel)
    local hh=math.max(20,ch-31);cover(q,x+4,y+4,cw-13,hh)
    X.txt(T.f.small,q.name,x+6,y+hh+8,cw-17,T.c.text)
   end
  elseif view=="showcase"then
   cover(p,234,146,184,244)
   X.card(428,146,190,244,true)
   local f,lines,lh=G.fit_lines(T.f.bodyb,p.name,170,62,true)
   for i,line in ipairs(lines)do G.text(f,line,438,158+(i-1)*lh,T.c.text)end
   X.txt(T.f.small,p.size_label or "",438,230,168,T.c.dim)
   X.txt(T.f.small,p.author or "",438,251,168,T.c.dim)
   local desc=p.builtin and p.short or require("core.catalog").text(p,"short")
   local ff,ls,hh=G.fit_lines(T.f.small,desc or "",168,101,true)
   for i,line in ipairs(ls)do G.text(ff,line,438,277+(i-1)*hh,T.c.dim)end
   G.text(T.f.small,"‹  "..s.sel.." / "..n.."  ›",230,410,T.c.text,"center",388)
  else
   local start=math.max(1,math.min(s.sel-3,n-7))
   for i=start,math.min(n,start+7)do local y=139+(i-start)*37;local q=s.items[i]
    X.card(230,y,388,34,i==s.sel)
    I.draw(q.builtin and q.icon or "games",237,y+5,nil,.9);X.txt(T.f.bodyb,q.name,268,y+7,249)
    X.txt(T.f.small,(s.mine and Manifest.location_label(q))or q.size_label or "",520,y+9,91,T.c.dim)
   end
  end
 else X.txt(T.f.bodyb,L("Nenhum port encontrado"),236,250,370,T.c.dim)end
 -- bottom bar in the window, no generic fullscreen hints over the dock
 local hint="A "..L("Detalhes").."  •  L2/R2 "..L("Visual").."  •  B "..L("Voltar")
 X.rect(66,444,563,25,T.c.bg2,6)
 X.txt(T.f.small,hint,76,450,544,T.c.dim)
end
function M.catalog_action(s,act)
 local n=#s.items
 if s:view_mode()=="showcase"and n>0 and (act=="left"or act=="right"or act=="up"or act=="down")then
  s.sel=(s.sel-1+((act=="left"or act=="up")and -1 or 1))%n+1;s:clamp();return true
 end
 return false
end
function M.settings(s,Defs)return require("ui.ubuntu_control").draw(s,Defs)end
function M.settings_action(s,act,Defs)return require("ui.ubuntu_control").action(s,act,Defs)end
return M
