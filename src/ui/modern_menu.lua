-- The same eight original entries and original controller actions, two skins.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.modern_skin")
local I=require("lib.i18n")
local L=I.L
local Icons=require("ui.icons")
local Catalog=require("core.catalog")
local Covers=require("core.covers")
local Ranking=require("core.ranking")
local C=require("config")
local Clock=require("core.clock")
local lg=love.graphics
local M={}
local iconids={"set_store","set_myports","set_grid","esthemes","download","settings","set_about","set_exit"}
function M.update(_,s,dt)
  if R.frame() then
    local source=Catalog.by_id
    s.frame_rank_time=(s.frame_rank_time or 60)+dt
    if s.frame_rank_source~=source or s.frame_rank_time>=60 then
      s.frame_rank_source=source;s.frame_rank_time=0;Ranking.poll()
    end
  end
  s.sel=math.max(1,math.min(8,s.sel or 1))
end
local function cover(p,x,y,w,h)
  if p then G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
  else G.rect(x,y,w,h,T.c.bg2,4);R.txt(L("Nenhum port encontrado"),x+4,y+h/2-8,w-8,13,T.c.dim,false,"center") end
end
local function recent(s,x,y,w,h,n)
  local list=s.featured
  for j=1,math.min(n,#list) do
    local p=list[((s.feat_i or 1)+j-2)%#list+1]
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
  require("ui.home_top5").draw(x,y,w,174,{horizontal=true})
end
function M.draw(S,s)
  local list=s.featured;local p=list[s.feat_i or 1]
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
    R.txt(L("Adicionados recentes"),196,53,296,20,R.forest,true)
    R.txt(C.VERSION_NUM,509,62,115,12,T.c.dim,false,"right")
    s:draw_update_notice(500,392,64)
    s:slide(196,92,260,172,function(p,x)
      if p then G.cover(Covers.get(p),p,x,92,260,140,Covers.is_loading(p),App.t)
      else cover(nil,x,92,260,140) end
      G.rect(x,232,260,32,R.ink,0,.94)
      R.txt(p and p.name or "",x+9,239,242,15,R.white,true)
    end)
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
  h[#h+1]={"y",L("Ranking")};G.hints(h)
end
function M.action(S,s,act)
  local n=#S.items;s.sel=s.sel or 1
  if act=="up" then s.sel=(s.sel-2)%n+1
  elseif act=="down" then s.sel=s.sel%n+1
  elseif act=="l1" or act=="r1" then
    s:feat_go(act=="l1" and -1 or 1,true)
  elseif act=="a" then S.open(S.items[s.sel].id)
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="start" then S.open("downloads")
  elseif act=="y" then S.open("ranking")
  elseif act=="b" then
    if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end
  end
end
return M
