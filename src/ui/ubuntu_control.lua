-- GNOME Settings: real category controllers embedded, no fake controls.
local M={}
local function base()return require("ui.screens.settings_cat")end
function M.select(s,Defs,index)
 local n=#Defs.LIST
 if n==0 then return nil end
 s.sel=math.max(1,math.min(n,index or s.sel or 1))
 local cat=Defs.LIST[s.sel]
 s.ubuntu_children=s.ubuntu_children or {}
 local child=s.ubuntu_children[cat.id]
 if not child then
  child=setmetatable({name="settings_cat"},{__index=base()})
  child:enter({id=cat.id})
  s.ubuntu_children[cat.id]=child
 elseif child~=s.ubuntu_child then child:resume() end
 s.ubuntu_child=child
 return child
end
function M.enter(s,Defs)
 s.ubuntu_pane="categories";s.ubuntu_children={};s.ubuntu_child=nil
 M.select(s,Defs,s.sel)
end
function M.resume(s,Defs)
 if s.ubuntu_child then s.ubuntu_child:resume();s.ubuntu_child:rebuild() else M.enter(s,Defs) end
end
function M.on_language(s)
 for _,child in pairs(s.ubuntu_children or {})do child:on_language()end
end
function M.update(s,dt)
 if s.ubuntu_child then s.ubuntu_child:update(dt)end
end
function M.leave(s)
 s.ubuntu_children=nil;s.ubuntu_child=nil;s.ubuntu_pane=nil
end
function M.action(s,act,Defs)
 local n=#Defs.LIST
 if n==0 then if act=="b" then App.pop()end;return true end
 local child=M.select(s,Defs,s.sel)
 if s.ubuntu_pane~="options" then
  local d=({up=-1,down=1,l1=-8,r1=8})[act]
  if d then M.select(s,Defs,(s.sel-1+d)%n+1)
  elseif act=="a" or act=="right" then if #child.rows>0 then s.ubuntu_pane="options"end
  elseif act=="b" then App.pop()end
 else
  if act=="b" then s.ubuntu_pane="categories"
  elseif act=="l1" or act=="r1" then
   local d=act=="l1" and -1 or 1;M.select(s,Defs,(s.sel-1+d)%n+1)
  elseif #child.rows>0 then
   local row=child.rows[child.sel]
   -- Left returns to the sidebar on ordinary rows; on adjustables it adjusts.
   local adjustable=row and (row.kind=="toggle" or row.kind=="slider" or (row.kind=="value" and row.nudge))
   if act=="left" and not adjustable then s.ubuntu_pane="categories"
   else child:action(act)end
  end
 end
 return true
end
local function value(v,s)
 if type(v)=="function" then return v(s)end
 return v
end
function M.draw(s,Defs)
 local T=require("ui.theme")
 local G=require("ui.gfx")
 local X=require("ui.ubuntu_skin")
 local I=require("ui.ubuntu_icons")
 local L=require("lib.i18n").L
 local white=X.hex("#FFFFFF")
 local child=M.select(s,Defs,s.sel)
 local cat=Defs.LIST[s.sel]
 X.window(L("Configurações").."  ›  "..(cat and cat.name or ""),L("Configurações"),5)
 X.txt(T.f.bodyb,L("Sistema"),79,93,131,T.c.dim)
 local first=math.max(1,math.min(s.sel-4,#Defs.LIST-9))
 local left=s.ubuntu_pane~="options"
 for i=first,math.min(#Defs.LIST,first+9)do
  local q=Defs.LIST[i];local y=114+(i-first)*31;local on=i==s.sel
  if on then X.button(73,y,137,29,left);if not left then X.edge(73,y,137,29,T.c.accent,7)end end
  I.draw(q.icon,79,y+6,nil,.72)
  local f,lines,lh=G.fit_lines(T.f.small,q.name,104,26,true)
  for j,line in ipairs(lines)do G.text(f,line,102,y+math.max(1,(29-#lines*lh)/2)+(j-1)*lh,on and left and white or T.c.text)end
 end
 if not child then return end
 X.txt(T.f.h2,cat.name,230,94,389)
 X.txt(T.f.small,cat.desc,230,121,389,T.c.dim)
 local n=#child.rows;child.sel=math.max(1,math.min(n,child.sel or 1))
 local top=math.max(1,math.min(child.sel-2,n-5))
 for i=top,math.min(n,top+5)do
  local row=child.rows[i];local y=146+(i-top)*38
  X.card(230,y,388,36,i==child.sel and not left)
  local lx,right=240,608
  if row.icon then I.draw(row.icon,lx,y+8,nil,.7);lx=lx+23 end
  local col=(not row.enabled or row.enabled(child))and T.c.text or T.c.faint
  if row.kind=="toggle"then X.switch(right-36,y+9,row.get(child));right=right-44
  elseif row.kind=="slider"then
   if row.available and not row.available()then X.txt(T.f.small,L("INDISPONÍVEL"),right-112,y+11,111,T.c.red)
   else local v=row.get(child);local min=row.min or 0;X.progress(right-108,y+15,65,7,(v-min)/math.max(1,100-min));X.txt(T.f.small,tostring(v).."%",right-37,y+10,36,col)end
   right=right-116
  else
   local v=value(row.value,child)
   if row.kind=="action"or row.kind=="value"then G.text(T.f.bodyb,"›",right-14,y+8,T.c.accent,"center",14);right=right-18 end
   if v~=nil and tostring(v)~=""then local w=math.min(142,T.f.small:getWidth(tostring(v))+5);X.txt(T.f.small,tostring(v),right-w,y+10,w,T.c.dim);right=right-w-6 end
  end
  X.txt(T.f.bodyb,value(row.label,child),lx,y+8,math.max(12,right-lx-4),col)
 end
 local row=child.rows[child.sel]
 if row then
  X.panel(230,378,388,61,{bg=T.c.bg2})
  X.txt(T.f.small,value(row.label,child),239,382,370,T.c.accent)
  local f,lines,lh=G.fit_lines(T.f.small,value(row.desc,child)or "",370,36,true)
  for i,line in ipairs(lines)do G.text(f,line,239,399+(i-1)*lh,T.c.dim)end
 end
 X.rect(66,444,563,25,T.c.bg2,6)
 X.txt(T.f.small,"A "..L(left and "Abrir"or "Ajustar").."   •   B "..L("Voltar").."   •   L1/R1 "..L("Categorias"),76,450,544,T.c.dim)
end
return M
