-- Approved V2 homes. Both share the same native screens and existing navigation.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.aurora_skin")
local L=require("lib.i18n").L
local C=require("config")
local Icons=require("ui.icons")
local Covers=require("core.covers")
local Catalog=require("core.catalog")
local Ranking=require("core.ranking")
local M={}
local white={1,1,1,1}
local TOP_COUNT=3
local icons={"set_store","set_myports","set_grid","esthemes","download","set_prefs","set_about","set_exit"}
local function placeholder(p,x,y,w,h)
  R.txt(p and p.name or L("Nenhum port encontrado"),x,y+h/2-8,w,12,T.c.dim,true,"center")
end
function M.top_entries(rows,source,by_id)
  local out={}
  for i=1,math.min(TOP_COUNT,#(rows or {})) do
    local row=rows[i]
    if row.catalog==source then out[#out+1]={rank=i,port=by_id[row.port_id],id=row.port_id,downloads=row.downloads} end
  end
  return out
end
function M.recent_ports()
  local out={}
  for _,entry in ipairs(require("core.force_feed").build().novos) do out[#out+1]=entry.port end
  return out
end
local function rank_placeholder(_,x,y,w,h)
  R.txt("?",x,y+h/2-8,w,12,T.c.dim,true,"center")
end
function M.top_geometry(x,y,w,i)
  -- Keep the case portrait ratio, distribute remaining width into equal gutters.
  local ch=139
  local cw=math.min((w-24)/TOP_COUNT, ch*256/352)
  local gap=(w-TOP_COUNT*cw)/(TOP_COUNT+1)
  return x+gap+(i-1)*(cw+gap),y+164,cw,ch
end
function M.draw_top(s,x,y,w)
  R.txt(L("TOP 3 DOWNLOADS"),x,y,w-4,15,T.c.accent,true)
  G.rect(x,y+22,w,1,T.c.line)
  local entries=Ranking.get()
  if #entries==0 then
    R.txt(L(Ranking.status_key()),x,y+60,w,13,T.c.dim,true,"center")
    return
  end
  for i=1,math.min(TOP_COUNT,#entries) do
    local e=entries[i];local bx,bottom,cw,ch=M.top_geometry(x,y,w,i)
    if e.port then G.cover_fit(Covers.get(e.port),e.port,bx,bottom-ch,cw,ch-18,Covers.is_loading(e.port),App.t) else rank_placeholder(nil,bx,bottom-ch,cw,ch-18) end
    G.rect(bx,y+25,18,17,T.c.accent,1)
    R.txt(tostring(i),bx,y+27,18,11,white,true,"center")
    R.txt(tostring(e.downloads),bx,bottom-17,cw,11,T.c.dim,true,"center")
  end
end
function M.update(S,s,dt)
  s.sel=math.max(1,math.min(#S.items,s.sel or 1))
  local source=Catalog.by_id
  s.green_rank_time=(s.green_rank_time or 60)+dt
  if s.green_rank_source~=source or s.green_rank_time>=60 then
    s.green_rank_source=source;s.green_rank_time=0;Ranking.poll()
  end
end
local function status(S,s)
  R.header(L("Início"),nil,true)
  local bw=s:draw_battery(11,626);local wx=626-bw-26
  local _,c,off=S.wifi_state();S.wifi_icon(wx,11,c,off)
  R.txt(require("core.clock").time(),wx-60,12,52,12,T.c.dim,true,"right")
  s:draw_update_notice(wx-64,264,11)
end
local function featured(s,x,y,w,h,metro)
  local n=#(s.featured or {})
  s:slide(x,y,w,h,function(p,x,i)
  local index=n>0 and i or 0
  if p then G.cover(Covers.get(p),p,x,y,w,h-(metro and 35 or 89),Covers.is_loading(p),App.t)
  else G.rect(x,y,w,h,T.c.bg2,4) end
  if metro then
    G.rect(x+8,y+8,w-16,20,T.c.accent,1)
    R.txt(L("Adicionados recentes").." · "..index.."/"..n,x+13,y+11,w-26,11,white,true)
    G.rect(x,y+h-35,w,35,{.025,.04,.02,1},0,.88)
    R.txt(p and p.name or L("SEM NOVOS"),x+10,y+h-29,w-20,18,white,true)
  else
    G.rect(x,y+h-89,w,89,T.c.bg1,3)
    R.txt(L("Adicionados recentes").."  "..index.."/"..n,x+10,y+h-77,w-20,10,T.c.accent,true)
    R.txt(p and p.name or L("SEM NOVOS"),x+10,y+h-60,w-20,22,T.c.text,true)
    R.txt(p and ((p.category or "").." · "..(p.size_label or "")) or "",x+10,y+h-31,w-20,12,T.c.dim)
    G.rect(x+10,y+h-10,w-20,2,T.c.line)
    G.rect(x+10,y+h-10,(w-20)*index/math.max(1,n),2,T.c.accent)
  end
  end)
end
function M.draw(S,s)
  status(S,s)
  local metro=R.metro()
  if metro then
    featured(s,16,54,300,210,true)
    M.draw_top(s,9,278,315)
    for i,it in ipairs(S.items) do
      local j=i-1;local x=330+(j%2)*150;local y=54+math.floor(j/2)*97;local on=s.sel==i
      local fg=R.tile(x,y,143,90,on)
      Icons.draw(icons[i],x+55,y+18,fg,1.4)
      R.txt(it.id=="downloads" and L("Downloads") or it.label,x+5,y+55,133,13,fg,true,"center")
    end
  else
    for i,it in ipairs(S.items) do
      local y=62+(i-1)*46;local on=s.sel==i
      R.gradient(15,y,253,40,on and {.60,.82,.33,1} or T.c.bg1,on and {.43,.67,.20,1} or T.c.bg2)
      G.frame(15,y,253,40,on and T.c.accent or T.c.line,4,1)
      local fg=on and white or T.c.text
      Icons.draw(icons[i],26,y+9,fg,.95)
      R.txt(it.id=="downloads" and L("Downloads") or it.label,57,y+11,191,14,fg,true)
      if on then R.txt("›",249,y+10,14,14,fg,true) end
    end
    featured(s,280,54,345,216,false)
    M.draw_top(s,276,284,354)
  end
  local h={{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",C.OS_MODE and L("Energia") or L("Sair")},{"l1/r1",L("Recentes")},{"start",L("Downloads")},{"y",L("Ranking")}}
  if require("core.updnotice").pending() then h[#h+1]={"select",L("Atualizar")} end
  G.hints(h)
end
function M.action(S,s,act)
  local n=#S.items
  local step=R.metro and R.metro() and 2 or 1
  if act=="left" then s.sel=(s.sel-2)%n+1
  elseif act=="right" then s.sel=s.sel%n+1
  elseif act=="up" then s.sel=(s.sel-1-step)%n+1
  elseif act=="down" then s.sel=(s.sel-1+step)%n+1
  elseif act=="l1" or act=="r1" then s:feat_go(act=="l1" and -1 or 1,true)
  elseif act=="a" then S.open(S.items[s.sel].id)
  elseif act=="start" then S.open("downloads")
  elseif act=="y" then S.open("ranking")
  elseif act=="select" and require("core.updnotice").pending() then S.open("update")
  elseif act=="b" then if require("core.prefs").get("exit_mode")=="quit" and not C.OS_MODE then App.quit() else S.exit_dialog() end end
end
return M
