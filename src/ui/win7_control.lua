-- Windows 7 Control Panel: real category controllers embedded, no fake controls.
local M={}
local function base()return require("ui.screens.settings_cat")end
function M.select(s,Defs,index)
 local n=#Defs.LIST
 if n==0 then return nil end
 s.sel=math.max(1,math.min(n,index or s.sel or 1))
 local cat=Defs.LIST[s.sel]
 s.win7_children=s.win7_children or {}
 local child=s.win7_children[cat.id]
 if not child then
  child=setmetatable({name="settings_cat"},{__index=base()})
  child:enter({id=cat.id})
  s.win7_children[cat.id]=child
 elseif child~=s.win7_child then child:resume() end
 s.win7_child=child
 return child
end
function M.enter(s,Defs)
 s.win7_pane="categories";s.win7_children={};s.win7_child=nil
 M.select(s,Defs,s.sel)
end
function M.resume(s,Defs)
 if s.win7_child then s.win7_child:resume();s.win7_child:rebuild() else M.select(s,Defs,s.sel) end
end
function M.on_language(s)
 for _,child in pairs(s.win7_children or {})do child:on_language()end
end
function M.update(s,dt)
 if s.win7_child then s.win7_child:update(dt)end
end
function M.leave(s)
 s.win7_children=nil;s.win7_child=nil;s.win7_pane=nil
end
function M.action(s,act,Defs)
 local n=#Defs.LIST
 if n==0 then if act=="b" then App.pop()end;return true end
 local child=M.select(s,Defs,s.sel)
 if s.win7_pane~="options" then
  local d=({up=-1,down=1,l1=-8,r1=8})[act]
  if d then M.select(s,Defs,(s.sel-1+d)%n+1)
  elseif act=="a" or act=="right" then if #child.rows>0 then s.win7_pane="options"end
  elseif act=="b" then App.pop()end
 else
  if act=="b" then s.win7_pane="categories"
  elseif act=="l1" or act=="r1" then
   local d=act=="l1" and -1 or 1;M.select(s,Defs,(s.sel-1+d)%n+1)
  elseif #child.rows>0 then
   local row=child.rows[child.sel]
   -- Left returns to the sidebar on ordinary rows; on adjustables it adjusts.
   local adjustable=row and (row.kind=="toggle" or row.kind=="slider" or (row.kind=="value" and row.nudge))
   if act=="left" and not adjustable then s.win7_pane="categories"
   else child:action(act)end
  end
 end
 return true
end
local function value(v,s)
 if type(v)=="function" then return v(s)end
 return v
end
function M.draw(s,Defs,explorer)
 local T=require("ui.theme")
 local G=require("ui.gfx")
 local X=require("ui.win7_skin")
 local I=require("ui.win7_icons")
 local L=require("lib.i18n").L
 local h=X.hex
 local child=M.select(s,Defs,s.sel)
 local cat=Defs.LIST[s.sel]
 explorer(L("Configurações"),cat and cat.name or L("Configurações"))
 -- A wider navigation pane keeps localized labels readable.
 X.grad(11,92,185,324,h("#F0F7FC"),h("#E6F0F9"));X.rect(196,92,1,324,h("#C0D4E3"))
 local first=math.max(1,math.min(s.sel-4,#Defs.LIST-8))
 local left=s.win7_pane~="options"
 for i=first,math.min(#Defs.LIST,first+8)do
  local q=Defs.LIST[i];local y=99+(i-first)*34
  if i==s.sel then X.button(15,y,176,32,left);if not left then X.edge(15,y,176,32,h("#90BEDF"),3)end end
  I.draw(q.icon,20,y+5,nil,.85)
  local f,lines,lh=G.fit_lines(T.f.small,q.name,140,29,true)
  for j,line in ipairs(lines)do G.text(f,line,47,y+math.max(1,(32-#lines*lh)/2)+(j-1)*lh,X.ink)end
 end
 if #Defs.LIST>9 then
  local height=306*9/#Defs.LIST
  X.rect(192,99+(306-height)*(first-1)/(#Defs.LIST-9),3,height,h("#8BAAC4"),1)
 end
 if not child then G.hints({{"b",L("Voltar")}});return end
 I.draw(cat.icon,205,100,nil,1.1)
 X.txt(T.f.bodyb,cat.name,237,104,380,X.ink)
 local n=#child.rows
 child.sel=math.max(1,math.min(n,child.sel or 1))
 local top=math.max(1,math.min(child.sel-2,n-5))
 local rx,rw=203,420
 for i=top,math.min(n,top+5)do
  local row=child.rows[i];local y=132+(i-top)*35
  local on=i==child.sel;local enabled=not row.enabled or row.enabled(child)
  if on then X.button(rx,y,rw,32,not left)else X.rect(rx,y,rw,32,i%2==0 and h("#F5FAFD") or X.white,2)end
  local lx=rx+6
  if row.icon then I.draw(row.icon,lx,y+6,nil,.75);lx=lx+23 end
  local col=enabled and X.ink or T.c.faint
  local right=rx+rw-8
  if row.kind=="toggle" then
   local checked=row.get(child)
   X.button(right-16,y+8,16,16,false)
   if checked then local lg=love.graphics;lg.setColor(h("#248B31"));lg.setLineWidth(2);lg.line(right-13,y+16,right-9,y+20,right-3,y+11);lg.setLineWidth(1)end
   G.text(T.f.small,checked and L("LIGADO") or L("DESLIGADO"),right-108,y+9,col,"right",86)
   right=right-112
  elseif row.kind=="slider" then
   if row.available and not row.available() then X.txt(T.f.small,L("INDISPONÍVEL"),right-119,y+9,118,T.c.red)
   else
    local v=row.get(child);local min=row.min or 0
    X.progress(right-116,y+12,72,8,math.max(0,math.min(1,(v-min)/math.max(1,100-min))))
    X.txt(T.f.small,tostring(v).."%",right-40,y+9,39,col)
   end
   right=right-123
  else
   local v=value(row.value,child)
   local action=row.kind=="action" or row.kind=="value"
   if action then
    G.text(T.f.bodyb,row.nudge and "‹ ›" or "›",right-23,y+6,X.blue,"center",23)
    right=right-27
   end
   if v~=nil and tostring(v)~="" then
    local f=T.f.small;local w=math.min(158,f:getWidth(require("lib.i18n").tr(tostring(v)))+5)
    G.text_fit(f,tostring(v),right-w,y+9,w,col)
    right=right-w-6
   end
  end
  X.txt(T.f.bodyb,value(row.label,child),lx,y+7,math.max(12,right-lx-4),col)
 end
 if n>6 then local hh=210*6/n;X.rect(625,132+(210-hh)*(top-1)/(n-6),3,hh,h("#8BAAC4"),1)end
 local row=child.rows[child.sel]
 X.grad(203,347,420,65,h("#F5FAFD"),h("#E6F0F9"));X.edge(203,347,420,65,h("#B5CCDE"),2)
 if row then
  X.txt(T.f.small,value(row.label,child),211,351,404,X.blue)
  local f,lines,lh=G.fit_lines(T.f.small,value(row.desc,child) or "",404,40,true)
  for j,line in ipairs(lines)do G.text(f,line,211,368+(j-1)*lh,T.c.dim)end
 end
 G.text_fit(T.f.small,string.format("%d/%d",child.sel,n),17,421,60,T.c.dim)
 G.text_fit(T.f.small,cat.name,80,421,538,X.ink)
 local hints={{"dpad",L("Navegar")}}
 if left then hints[#hints+1]={"a",L("Abrir")}
 else
  if row and (row.kind=="slider" or row.nudge or row.kind=="toggle")then hints[1]={"dpad",L("Ajustar")}end
  if row and (row.kind=="toggle" or row.nudge)then hints[#hints+1]={"a",L("Alternar")}
  elseif row and (row.kind=="action" or row.kind=="value")then hints[#hints+1]={"a",L("Abrir")}end
  hints[#hints+1]={"l1/r1",L("Categorias")}
 end
 hints[#hints+1]={"b",L("Voltar")};G.hints(hints)
end
return M
