local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.aurora_skin")
local L=require("lib.i18n").L
local Icons=require("ui.icons")
local Covers=require("core.covers")
local Favorites=require("core.favorites")
local Manifest=require("core.manifest")
local lg=love.graphics
local M={}
local function art(p,x,y,w,h)
  if p.builtin then G.cover(nil,p,x,y,w,h,false,App.t)
  else
    -- Standalone case stays inside the original cover box; no reflection overlaps text.
    R.case(p,x+w/2,y+h,w,h,0,function(q,px,py,pw,ph)
      R.txt(q and q.name or "",px,py+ph/2-8,pw,14,T.c.dim,true,"center")
    end,false,false)
  end
end
local function placeholder(p,x,y,w,h)
  if p and p.builtin then Icons.draw(p.icon or "tools",x+w/2-12,y+h/2-12,T.c.accent,1)
  else R.txt(p and p.name or "",x,y+h/2-10,w,15,T.c.dim,true,"center") end
end
function M.update_flow(s,dt)
  local n=#s.items
  if n==0 then s.aurora_pos=nil;return end
  local a=s.aurora_pos or s.sel
  local delta=(s.sel-a+n/2)%n-n/2
  if math.abs(delta)>3 or not App.animations() then a=s.sel;delta=0 end
  s.aurora_pos=(a+delta*math.min(1,dt*13)-1)%n+1
end
function M.catalog_action(s,act)
  local n=#s.items;if n==0 then return false end
  local d=({left=-1,right=1,up=-1,down=1})[act]
  if not d then return false end
  s.sel=(s.sel-1+d)%n+1;s:clamp();return true
end
function M.catalog(s)
  local n=#s.items;local p=s.items[s.sel]
  Covers.focus_view(s,tostring(s.filter)..":aurora:"..math.floor((s.sel-1)/7),p)
  G.header(s:title(),string.format(L("%d de %d"),p and s.sel or 0,n).." · "..L("Carrossel 3D"))
  s:draw_tabs()
  if p then
    local pos=s.aurora_pos or s.sel
    local entries,seen={},{}
    local center=math.floor(pos+0.5)
    for offset=-math.min(3,math.floor((n-1)/2)),math.min(3,math.floor(n/2)) do
      local i=center+offset
      local index=(i-1)%n+1
      if not seen[index] then entries[#entries+1]=i;seen[index]=true end
    end
    table.sort(entries,function(a,b)return math.abs(a-pos)>math.abs(b-pos) end)
    G.clip(0,80,640,324)
    for _,i in ipairs(entries) do
      local d=i-pos;local a=math.abs(d)
      local w=math.max(76,218-a*49);local h=math.max(176,310-a*45)
      R.case(s.items[(i-1)%n+1],320+d*112,390-a*8,w,h,d,placeholder)
    end
    G.unclip()
    G.rect(0,406,640,42,T.c.bg1,0,.97)
    G.rect(0,406,640,1,T.c.line)
    R.txt(p.name,16,410,580,18,T.c.text,true)
    local info=(s.mine and Manifest.location_label(p) or p.category or "").."  •  "..(p.size_label or "")
    R.txt(info,16,430,580,11,T.c.dim)
    if not p.builtin and Favorites.is(p) then Icons.draw("set_favorites",601,417,T.c.accent,.8) end
  else R.txt(L("Nenhum port encontrado"),20,240,600,22,T.c.dim,true,"center") end
  local h={{"a",L("Detalhes")},{"l2/r2",L("Visual")}}
  if s.mine or s.filter=="installed" then if p and not p.builtin then h[#h+1]={"x",L("Desinstalar")} end
  else h[#h+1]={"x",L("Pesquisar")};h[#h+1]={"y",L("Atualizar")} end
  if p and not p.builtin then h[#h+1]={"select",Favorites.is(p) and L("Desfavoritar") or L("Favoritar")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.details(s)
  local p=s.port;Covers.focus_view(s,tostring(p.id),p)
  R.header(L("Detalhes do port"))
  art(p,16,55,174,232)
  R.txt(p.name,205,51,419,27,T.c.text,true)
  R.txt((p.category or "").."  •  "..(p.size_label or "").."  •  "..(p.version or ""),205,87,419,14,T.c.dim)
  local st=App.status(p)
  R.txt(st=="installed" and L("Instalado") or st=="update" and L("Atualização disponível") or L("Não instalado"),205,108,419,15,T.c.accent,true)
  R.panel(201,136,425,212,{})
  G.clip(207,144,411,192)
  local y=144
  for i=s.scroll+1,math.min(#s.lines,s.scroll+s.max_lines) do
    local l=s.lines[i];G.text_fit(l.h and T.f.bodyb or T.f.body,l.t,212,y,399,l.h and T.c.accent or T.c.text);y=y+s.lh
  end
  G.unclip()
  if #s.lines>s.max_lines then local h=192*s.max_lines/#s.lines;G.rect(620,144+(192-h)*s.scroll/math.max(1,#s.lines-s.max_lines),3,h,T.c.accent) end
  local rh=s:draw_rating(16,296,174)
  if p.requires_files then R.txt(L("Requer arquivos do\njogo original"),16,296+rh+5,174,12,T.c.yellow,true) end
  local btn=s:neon_buttons();s.nbtn=math.max(1,math.min(#btn,s.nbtn or 1))
  local w=(608-(#btn-1)*6)/#btn
  for i,b in ipairs(btn) do local x=16+(i-1)*(w+6);local on=not s.rating_focus and i==s.nbtn
    R.strip(x,385,w,47,on);R.txt(b.label,x+5,400,w-10,15,b.enabled and T.c.text or T.c.faint,on,"center")
  end
  local h={{"dpad",L("Escolher / rolar")},{"a",s.rating_focus and L("Votar") or L("Confirmar")}}
  if s.compat then h[#h+1]={"y",L("Compatibilidade")} end
  h[#h+1]={"select",Favorites.is(p) and L("Desfavoritar") or L("Favoritar")}
  if p.mine_card then h[#h+1]={"x",L("Desinstalar")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.downloads(s,D,C,states,detail,stages,port_of)
  local list=D.list;local n=#list;local e=list[s.sel]
  R.header(L("Downloads em segundo plano"),string.format(L("  •  %d na fila"),D.waiting_count()))
  R.panel(12,54,249,379,{})
  if n==0 then R.txt(L("NENHUM DOWNLOAD"),24,202,225,17,T.c.dim,true,"center")
  else
    local first=math.max(1,math.min(s.sel-3,n-6))
    for i=first,math.min(n,first+6) do local q=list[i];local y=63+(i-first)*52
      R.strip(20,y,233,46,i==s.sel)
      R.txt(q.name,27,y+4,219,15,T.c.text,i==s.sel)
      local state=states[q.state] or {q.state,T.c.dim}
      R.txt(state[1],27,y+25,219,12,state[2])
    end
  end
  R.panel(272,54,356,379,{})
  if e then
    local state=states[e.state] or {e.state,T.c.dim};local p=port_of(e)
    if p then art(p,285,67,95,126) else Icons.draw("download",307,99,T.c.accent,2) end
    R.txt(e.name,391,70,224,20,T.c.text,true)
    R.txt(state[1],391,105,224,15,state[2],true)
    R.txt(e.op or D.op_label(nil,e.section),391,132,224,13,T.c.dim)
    local pct=D.percent(e)
    if pct then R.txt(tostring(pct).."%",286,210,328,31,T.c.text,true);G.progress(286,251,328,13,pct/100,state[2])
    elseif e.job then G.progress_busy(286,251,328,13,App.t,state[2]) end
    R.paragraph(detail(e),286,281,326,84)
    if e.stages and next(e.stages) then stages(e,286,391,328) end
  else Icons.draw("download",423,176,T.c.faint,2);R.txt(L("Downloads"),285,247,330,20,T.c.dim,true,"center") end
  local h={{"dpad",L("Navegar")}}
  if e and e.job then h[#h+1]={"a",L("Ver progresso")};if e.ext and e.cancel_fn and (not e.can_cancel or e.can_cancel()) then h[#h+1]={"y",L("Cancelar")} end
  elseif e and e.state=="waiting" then h[#h+1]={"a",L("Tirar da fila")}
  elseif e and D.retry_port(e,C) then h[#h+1]={"a",L("Tentar novamente")} end
  if e and not e.ext and e.pid and C.by_id[e.pid] then h[#h+1]={"select",L("Detalhes")} end
  if D.history_count()>0 then h[#h+1]={"x",L("Limpar histórico")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.sections(s,cards,shortcuts,info,count,CI)
  R.header(L("Central de Conteúdo"))
  R.txt(L("ÁREAS DE CONTEÚDO"),12,53,616,11,T.c.accent,true)
  local w=math.floor((616-(#cards-1)*10)/#cards)
  for i,c in ipairs(cards) do
    local x=12+(i-1)*(w+10);local on=s.row==1 and s.sel==i
    local fg=R.tile(x,77,w,195,on)
    -- Preserve the specially approved PortMaster boat/PM mark.
    if c.id=="pm" then CI.draw(c.id,x+w/2-29,103,58,fg)
    else Icons.draw(c.id=="games" and "games" or "set_tools",x+w/2-24,107,fg,2) end
    local label=c.name
    -- The full translated label remains available and fits at 640x480.
    R.txt(label,x+8,181,w-16,16,fg,true,"center")
    R.txt(c.id=="pm" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),x+8,222,w-16,13,fg,true,"center")
  end
  R.txt(L("ACESSO RÁPIDO"),12,288,616,11,T.c.accent,true)
  local sw=math.floor((616-(#shortcuts-1)*8)/#shortcuts)
  local ico={search="search",favs="set_favorites",news="news",esthemes="set_appearance",ranking="generic"}
  for i,c in ipairs(shortcuts) do
    local x=12+(i-1)*(sw+8)
    local fg=R.tile(x,312,sw,118,s.row==2 and s.sc==i)
    if c.id=="ranking" then
      -- Ranking bars in the same monochrome visual language.
      G.rect(x+sw/2-15,337,7,20,fg,1)
      G.rect(x+sw/2-4,329,7,28,fg,1)
      G.rect(x+sw/2+7,341,7,16,fg,1)
    else Icons.draw(ico[c.id] or "generic",x+sw/2-18,328,fg,1.5) end
    R.txt(c.label,x+4,377,sw-8,13,fg,true,"center")
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Entrar")},{"b",L("Voltar")},{"start",L("Downloads")}})
end
function M.settings(s,Defs)
  R.header(L("Configurações"))
  local n=#Defs.LIST;local c=Defs.LIST[s.sel];local first=math.max(1,math.min(s.sel-4,n-8))
  for i=first,math.min(n,first+8) do local q=Defs.LIST[i];local y=55+(i-first)*42
    R.strip(12,y,270,37,i==s.sel);Icons.draw(q.icon,21,y+7,T.c.accent,.85);R.txt(q.name,52,y+8,222,16,T.c.text,i==s.sel)
  end
  R.panel(294,55,334,377,{})
  Icons.draw(c.icon,309,72,T.c.accent,2.4);R.txt(c.name,309,144,303,24,T.c.text,true)
  R.paragraph(c.desc,309,192,303,119)
  local ok,st=pcall(c.status);R.txt(ok and st or "",309,326,303,16,T.c.accent,true)
  R.strip(309,377,303,40,true);R.txt(L("Abrir"),314,388,293,17,T.c.text,true,"center")
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST;local d=({up=-1,down=1,left=-1,right=1,l1=-8,r1=8})[act]
  if d then s.sel=(s.sel-1+d)%n+1
  elseif act=="a" then App.push("settings_cat",{id=Defs.LIST[s.sel].id})
  elseif act=="b" then App.pop() else return false end
  return true
end
function M.settings_cat(s,txt)
  R.header(s.cat.name,L("Configurações"))
  local n=#s.rows;local first=math.max(1,math.min(s.sel-3,n-6))
  for i=first,math.min(n,first+6) do local q=s.rows[i];local y=54+(i-first)*54
    R.strip(12,y,359,48,i==s.sel)
    local disabled=q.enabled and not q.enabled(s)
    R.txt(txt(q.label,s),23,y+5,337,15,disabled and T.c.faint or T.c.text,i==s.sel)
    local val=""
    if q.kind=="toggle" then val=q.get(s) and L("LIGADO") or L("DESLIGADO")
    elseif q.kind=="slider" then val=q.available and not q.available() and L("INDISPONÍVEL") or tostring(q.get(s)).."%"
    elseif q.value then val=txt(q.value,s) or "" end
    R.txt(val,23,y+27,337,12,disabled and T.c.faint or T.c.accent)
  end
  R.panel(383,54,245,378,{})
  Icons.draw(s.cat.icon,398,72,T.c.accent,2)
  local q=s.rows[s.sel]
  if q then R.txt(txt(q.label,s),398,137,215,20,T.c.text,true);R.paragraph(txt(q.desc,s),398,190,215,207) end
  local h={{"dpad",q and (q.kind=="slider" or q.nudge) and L("Ajustar") or L("Navegar")}}
  if q and (q.kind=="toggle" or q.nudge) then h[#h+1]={"a",L("Alternar")}
  elseif q and (q.kind=="value" or q.kind=="action") then h[#h+1]={"a",L("Abrir")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.splash(s)
  G.brand_in_box(170,70,300,170,"splash_hd")
  R.txt(R.metro() and "G R I D L I N E" or "V E R T E X",0,255,640,42,T.c.text,true,"center")
  G.rect(190,308,260,2,T.c.accent)
  R.txt(require("config").VERSION_NUM,0,326,640,14,T.c.dim,false,"center")
  G.progress(130,372,380,12,math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {}))),T.c.accent)
  R.txt(s.msg or "",40,397,560,15,T.c.dim,false,"center")
end
function M.themes(s,Themes,Store)
  R.header(L("Temas"))
  local n=#s.items;local first=math.max(1,math.min(s.sel-3,n-6))
  for i=first,math.min(n,first+6) do local it=s.items[i];local y=55+(i-first)*54
    R.strip(12,y,236,48,i==s.sel)
    R.txt(it.theme and it.theme.name or L("BAIXAR NOVOS TEMAS"),22,y+5,216,15,T.c.text,i==s.sel)
    R.txt(it.theme and (it.theme.id==Themes.current and L("EM USO") or "v"..it.theme.version) or L("Catálogo online e atualização"),22,y+28,216,12,T.c.accent)
  end
  R.panel(259,55,369,377,{})
  local it=s.items[s.sel];local th=it and it.theme
  if th then
    local im=s:get_preview(th)
    if im then lg.setColor(1,1,1,1);lg.draw(im,271,67,0,345/im:getWidth(),258/im:getHeight()) end
    R.txt(th.name,271,333,345,20,T.c.text,true);R.paragraph(th.description,271,368,345,53)
  else Icons.draw("download",419,163,T.c.accent,2);R.txt(L("BAIXAR NOVOS TEMAS"),271,231,345,21,T.c.text,true,"center") end
  local h={{"dpad",L("Escolher")}}
  if it and it.download then h[#h+1]={"a",L("Ver catálogo")}
  elseif th and th.id~=Themes.current then h[#h+1]={"a",L("Aplicar tema")} end
  if th and not th.builtin and Store.can_remove(th.id) then h[#h+1]={"x",L("Excluir")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.language(s,I18N,flag)
  R.header(L("Idioma"))
  R.txt(L("SELECT LANGUAGE"),16,62,608,24,T.c.text,true,"center")
  for i,l in ipairs(I18N.LANGS) do
    local y=109+(i-1)*76
    R.strip(108,y,424,62,i==s.sel)
    flag(l.flag,126,y+17,42,28)
    R.txt(l.short,185,y+17,223,21,T.c.text,i==s.sel)
    if l.id==I18N.lang and not s.first then R.txt(L("EM USO"),414,y+24,104,12,T.c.green,true,"right") end
  end
  local h={{"dpad",L("Escolher")},{"a",L("Confirmar")}}
  if not s.first then h[#h+1]={"b",L("Voltar")} end
  G.hints(h)
end
return M
