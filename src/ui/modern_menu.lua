-- The same eight original entries and original controller actions, two skins.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.modern_skin")
local I=require("lib.i18n")
local L=I.L
local Icons=require("ui.icons")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local Stats=require("core.download_stats")
local C=require("config")
local Clock=require("core.clock")
local lg=love.graphics
local M={}
local iconids={"set_store","set_myports","set_grid","set_appearance","download","settings","set_about","set_exit"}
local function feed(s)
  if s.modern_feed and not s.dash_dirty then return s.modern_feed end
  local f=require("core.force_feed").build()
  s.modern_feed={}
  for _,entry in ipairs(f.novos or {}) do if entry.port then s.modern_feed[#s.modern_feed+1]=entry.port end end
  s.dash_dirty=false
  return s.modern_feed
end
function M.update(_,s,dt)
  if R.frame() then
    local source=Catalog.catalog_source()
    s.frame_rank_time=(s.frame_rank_time or 60)+dt
    if s.frame_rank_source~=source or s.frame_rank_time>=60 then
      s.frame_rank_source=source;s.frame_rank_time=0;Stats.refresh_top(source)
    end
  end
  local list=feed(s)
  s.sel=math.max(1,math.min(8,s.sel or 1))
  s.modern_i=math.max(1,math.min(#list,s.modern_i or 1))
  s.modern_t=(s.modern_t or 0)+dt
  if #list>1 and App.animations() and s.modern_t>5.5 then
    s.modern_t=0;s.modern_i=s.modern_i%#list+1
  end
end
local function cover(p,x,y,w,h)
  if p then G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
  else G.rect(x,y,w,h,T.c.bg2,4);R.txt(L("Nenhum port encontrado"),x+4,y+h/2-8,w-8,13,T.c.dim,false,"center") end
end
local function recent(s,x,y,w,h,n)
  local list=feed(s)
  for j=1,math.min(n,#list) do
    local p=list[((s.modern_i or 1)+j-2)%#list+1]
    local cw=math.floor((w-8*(n-1))/n);local xx=x+(j-1)*(cw+8)
    cover(p,xx,y,cw,h-21)
    R.txt(p.name,xx,y+h-17,cw,12,T.c.text,true)
  end
end
-- Five large overlapping 3D cases; all rank labels remain visible.
function M.top_geometry(x,y,w,i)
  local ch=146
  local cw=106
  local step=(w-cw-8)/4
  return x+4+(i-1)*step,y+25,cw,ch
end
function M.top_entries(rows,source,by_id)
  local out={}
  for i=1,math.min(5,#(rows or {}))do
    local row=rows[i]
    if row.catalog==source then out[#out+1]={rank=i,port=by_id[row.port_id]}end
  end
  return out
end
function M.draw_top(x,y,w)
  R.txt(L("TOP 5 DOWNLOADS"),x,y,w,18,R.forest,true)
  G.rect(x,y+22,w,1,T.c.line)
  local source=Catalog.catalog_source()
  local entries=M.top_entries(Stats.get_top(source),source,Catalog.by_id)
  if #entries==0 then
    R.txt(L("SEM DOWNLOADS REGISTRADOS"),x,y+80,w,13,T.c.dim,true,"center")
    return
  end
  local Case=require("ui.aurora_case")
  for i=1,#entries do
    local e=entries[i];local bx,by,cw,ch=M.top_geometry(x,y,w,i)
    Case.draw(e.port,bx+cw/2,by+ch,cw,ch,-0.45,function(_,xx,yy,ww,hh)R.txt("?",xx,yy+hh/2-8,ww,16,T.c.dim,true,"center")end,false,false)
  end
  -- Rank numbers painted last so neighboring cases cannot obscure them.
  for i,e in ipairs(entries)do
    local bx,by=M.top_geometry(x,y,w,i)
    G.rect(bx+5,by+5,22,21,R.ink,2)
    R.txt(tostring(e.rank),bx+5,by+7,22,14,R.lime,true,"center")
  end
end
function M.draw(S,s)
  local list=feed(s);local p=list[s.modern_i or 1]
  local it=S.items[s.sel or 1]
  if R.frame() then
    R.header(it.id=="downloads" and L("Downloads") or it.label,C.VERSION_NUM)
    G.rect(0,41,184,403,R.ink)
    for i,m in ipairs(S.items) do
      local y=86+(i-1)*43;local on=i==s.sel
      if on then G.rect(8,y,168,39,R.lime,4) end
      Icons.draw(iconids[i],16,y+9,on and R.ink or R.white,.9)
      R.txt(m.id=="downloads" and L("Downloads") or m.label,44,y+10,130,15,on and R.ink or R.white,on)
    end
    R.txt(L("Novidades"),196,53,296,25,R.forest,true)
    R.txt(C.VERSION_NUM,509,62,115,12,T.c.dim,false,"right")
    s:draw_update_notice(500,392,64)
    if p then G.cover(Covers.get(p),p,196,92,260,140,Covers.is_loading(p),App.t)
    else cover(nil,196,92,260,140) end
    G.rect(196,232,260,32,R.ink,0,.94)
    R.txt(p and p.name or "",205,239,242,15,R.white,true)
    G.rect(466,92,158,172,R.forest,3)
    R.txt(L("Catálogo de ports"),471,105,140,14,R.lime,true)
    R.txt(tostring(#Catalog.ports),471,138,141,45,R.white,true)
    R.txt(L("Categorias"),471,197,141,15,R.white,true)
    R.txt(tostring(#Catalog.categories),471,224,141,29,R.lime,true)
    M.draw_top(190,269,434)
  else
    G.logo(16,3,"menu",1)
    R.txt(C.VERSION_NUM,22,79,203,12,T.c.dim,true)
    local bw=s:draw_battery(11,626)
    local wx=626-bw-27
    local _,wifi,off=S.wifi_state();S.wifi_icon(wx,11,wifi,off)
    R.txt(Clock.time(),wx-75,11,67,14,T.c.text,true,"right")
    s:draw_update_notice(wx-83,258,10)
    for i,m in ipairs(S.items) do
      local y=101+(i-1)*41;local on=i==s.sel
      if on then R.panel(14,y,233,37,{bg=T.c.bg3,border=T.c.accent,lw=2})
      else G.rect(20,y+37,223,1,T.c.line,0,.8) end
      R.panel(22,y+4,30,29,{border=on and T.c.accent or T.c.accent2,r=6})
      Icons.draw(iconids[i],26,y+8,on and T.c.text or T.c.accent2,.85)
      R.txt(m.label,61,y+3,179,15,T.c.text,true)
      R.txt(m.sub,61,y+21,179,10,T.c.dim)
    end
    R.panel(258,43,367,222,{border=T.c.accent2,r=12})
    R.panel(268,52,150,25,{border=T.c.accent,lw=1,r=7})
    R.txt(L("Novidades"),274,57,138,14,T.c.text,true)
    R.txt(p and p.name or L("Nenhum port encontrado"),270,87,158,19,T.c.text,true)
    R.txt(p and p.category or "",270,121,156,13,T.c.dim)
    R.txt(p and p.size_label or "",270,144,156,13,T.c.dim)
    cover(p,438,82,176,139)
    G.frame(438,82,176,139,R.purple,4,1)
    R.panel(270,230,344,26,{border=T.c.accent,r=11})
    R.txt(L("Recém adicionados"),302,236,280,13,T.c.text,true,"center")
    G.button_icon("l1",276,235);G.button_icon("r1",589,235)
    R.panel(258,274,367,94,{border=T.c.accent2})
    recent(s,267,282,349,78,4)
    R.panel(258,377,367,53,{border=T.c.accent2})
    R.txt(L("Catálogo de ports"),269,383,340,17,T.c.text,true)
    R.txt(string.format(L("%d ports"),#Catalog.ports).."  •  "..L("Categorias")..": "..#Catalog.categories,269,408,342,12,T.c.dim)
  end
  local h={{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Sair")},{"l1/r1",L("Novidades")},{"start",L("Downloads")}}
  if R.frame() then G.hints(h,nil,s:wifi_left()-8);s:draw_wifi() else G.hints(h) end
end
function M.action(S,s,act)
  local n=#S.items;s.sel=s.sel or 1
  if act=="up" then s.sel=(s.sel-2)%n+1
  elseif act=="down" then s.sel=s.sel%n+1
  elseif act=="l1" or act=="r1" then
    local list=feed(s)
    if #list>0 then s.modern_i=((s.modern_i or 1)-1+(act=="l1" and -1 or 1))%#list+1;s.modern_t=0 end
  elseif act=="a" then S.open(S.items[s.sel].id)
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="start" then S.open("downloads")
  elseif act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  end
end
return M
