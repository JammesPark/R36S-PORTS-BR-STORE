-- Native Voltage dashboard adapted from R36S ROM STORE.
-- Eight actual PORTS BR STORE destinations, current catalog, no ROM/BIOS menu.
local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local C=require("config")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local V=require("ui.voltage")
local D={}
local function feed(s)
  if s.voltage_feed and not s.dash_dirty then return s.voltage_feed end
  local f=require("core.force_feed").build()
  local list={}
  for _,entry in ipairs(f.novos or {}) do
    if entry.port then list[#list+1]=entry.port end
  end
  s.voltage_feed=list
  s.dash_dirty=false
  s.voltage_i=math.max(1,math.min(#list,s.voltage_i or 1))
  return list
end
function D.geometry(w,h,n)
  local x,y,gap=15,63,15
  local height=h-y-48
  local hero=math.floor((w-30)*.415)
  local rx=x+hero+gap
  local rw=w-15-rx
  local rows=math.max(1,math.ceil(n/2))
  local g=6
  return {x=x,y=y,h=height,hero=hero,rx=rx,rw=rw,gap=g,
    tw=math.floor((rw-g)/2),th=math.floor((height-30-(rows-1)*g)/rows)}
end
local function advance(s,dir)
  local n=#feed(s)
  if n>0 then s.voltage_i=((s.voltage_i or 1)-1+dir)%n+1 end
  s.voltage_t=0
end
function D.update(S,s,dt)
  local list=feed(s)
  s.sel=math.max(1,math.min(#S.items,s.sel or 1))
  s.voltage_t=(s.voltage_t or 0)+dt
  if #list>1 and App.animations() and s.voltage_t>=5.5 then advance(s,1) end
end
function D.draw(S,s)
  local list=S.items
  s.sel=math.max(1,math.min(#list,s.sel or 1))
  local q=D.geometry(T.W,T.H,#list)
  local x,y,w,h=q.x,q.y,q.hero,q.h
  local ink,accent=T.c.bg0,T.c.accent
  G.rect(0,0,T.W,49,ink,0)
  G.rect(0,48,T.W,1,T.c.line)
  V.brand(G,12,1)
  local bw=s:draw_battery(11,T.W-14)
  local wx=T.W-14-bw-27
  local _,wc,off=S.wifi_state()
  S.wifi_icon(wx,11,wc,off)
  local clock=require("core.clock").time()
  local cf=T.base_font(T.f.bodyb)
  local cx=wx-10-cf:getWidth(clock)
  G.text(cf,clock,cx,11,T.c.text)
  s:draw_update_notice(cx-8,200,10)
  G.color(accent)
  love.graphics.polygon("fill",x,y,x+w,y,x+w,y+h-25,x+w-30,y+h,x,y+h)
  G.text_fit(T.f.h1,"SURGE",x+13,y+12,w-26,ink)
  G.text(T.f.bodyb,"E D I T I O N",x+15,y+42,ink)
  local p=feed(s)[s.voltage_i or 1]
  local cy=y+72
  local ch=math.max(72,h-150)
  G.rect(x+13,cy,w-26,ch,ink,0)
  if p then
    G.cover(Covers.get(p),p,x+13,cy,w-26,ch,Covers.is_loading(p),App.t)
    G.rect(x+13,cy,w-26,23,ink,0,.9)
    G.text_fit(T.f.small,L("Recém adicionados"),x+20,cy+4,w-40,accent)
    G.rect(x+13,cy+ch-24,w-26,24,ink,0,.92)
    G.text_fit(T.f.bodyb,p.name,x+20,cy+ch-21,w-40,T.c.text)
  else
    G.text_fit(T.f.bodyb,L("Nenhum port encontrado"),x+20,cy+ch/2-8,w-40,T.c.text)
  end
  if s.voltage_hero then
    love.graphics.setLineWidth(3)
    V.shape("line",x+10,cy-3,w-20,ch+6,ink,1,8)
  end
  local yy=y+h-68
  G.rect(x+14,yy,w-28,2,ink)
  G.text_fit(T.f.h1,tostring(#Catalog.ports),x+15,yy+5,w*.58-18,ink)
  G.text(T.f.small,"Ports",x+16,yy+34,ink)
  local sx=x+math.floor(w*.60)
  G.text_fit(T.f.h1,tostring(#(Catalog.categories or {})),sx,yy+5,w*.40-16,ink)
  G.text_fit(T.f.small,L("Categorias"),sx,yy+34,w*.40-16,ink)
  G.text(T.f.bodyb,L("Início"),q.rx,y+1,T.c.text)
  G.text_fit(T.f.small,string.format("%02d / %02d",s.sel or 1,#list),q.rx+q.rw-70,y+3,70,accent)
  G.rect(q.rx,y+24,q.rw,1,T.c.line)
  for i,it in ipairs(list) do
    local col,row=(i-1)%2,math.floor((i-1)/2)
    local tx=q.rx+col*(q.tw+q.gap)
    local ty=y+30+row*(q.th+q.gap)
    local tw=(i==#list and #list%2==1) and q.rw or q.tw
    local on=not s.voltage_hero and s.sel==i
    local fg=on and ink or T.c.text
    V.shape("fill",tx,ty,tw,q.th,on and accent or T.c.bg2,1,9)
    V.icon(it.id,tx+8,ty+(q.th-24)/2,on and ink or T.c.dim,1)
    local label=it.id=="downloads" and L("Downloads") or it.label
    local font,lines,lh=G.fit_lines(T.base_font(T.f.bodyb),label,tw-49,q.th-12,true)
    local top=ty+math.floor((q.th-#lines*lh)/2)
    for j,line in ipairs(lines) do G.text(font,line,tx+39,top+(j-1)*lh,fg) end
    G.text(T.f.small,string.format("%02d",i),tx+tw-22,ty+3,on and ink or T.c.faint)
  end
  G.text_fit(T.f.small,C.VERSION_NUM,15,T.H-43,125,T.c.dim)
  local hints={{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Sair")},{"l1/r1",L("Novidades")},{"start",L("Downloads")}}
  if require("core.updnotice").pending() then hints[#hints+1]={"select",L("Atualizar")} end
  G.hints(hints)
end
function D.action(S,s,act)
  local n=#S.items
  local i=math.max(1,math.min(n,s.sel or 1));s.sel=i
  if act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="start" then S.open("downloads")
  elseif act=="l1" or act=="r1" then advance(s,act=="r1" and 1 or -1)
  elseif act=="a" then
    if s.voltage_hero then
      local p=feed(s)[s.voltage_i or 1]
      if p then App.push("details",{port=p}) else S.open("store") end
    else S.open(S.items[i].id) end
  elseif s.voltage_hero then
    if act=="right" then s.voltage_hero=false end
  elseif act=="left" then
    if i%2==0 then s.sel=i-1 else s.voltage_hero=true end
  elseif act=="right" then
    if i%2==1 and i<n then s.sel=i+1 end
  elseif act=="up" then
    if i>2 then s.sel=i-2 end
  elseif act=="down" then
    if i+2<=n then s.sel=i+2 end
  end
end
return D
