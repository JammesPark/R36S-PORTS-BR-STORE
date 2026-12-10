-- Native view layer. All mutations remain in original screens/controllers.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.rebel_gfx")
local L=require("lib.i18n").L
local lg=love.graphics
local M={}
function M.catalog(s)
  local Covers=require("core.covers")
  local Favorites=require("core.favorites")
  local Manifest=require("core.manifest")
  local Icons=require("ui.icons")
  local n=#s.items
  local first=math.max(1,math.min(s.sel-2,n-4))
  Covers.focus_view(s,tostring(s.filter)..":rebel:"..first,s.items[s.sel])
  G.header(s:title(),string.format(L("%d de %d"),n>0 and s.sel or 0,n))
  G.rect(12,51,163,389,R.black,0,.96)
  R.text(L("Categorias"),23,56,145,17,R.white,nil,true)
  local start=math.max(1,math.min(s.tab-4,#s.tabs-7))
  for i=start,math.min(start+7,#s.tabs) do
    local y=84+(i-start)*43
    local on=i==s.tab
    R.slash(16,y,153,37,on and R.red or R.dark,(on and s.rebel_cat) and R.white or R.dim,9,on and 2 or 1)
    R.text(s.tabs[i].label,29,y+8,128,17,R.white,nil,on)
  end
  if s.rebel_cat then G.frame(12,79,163,355,R.white,0,1) end
  for j=1,math.min(5,n) do
    local idx=first+j-1;local p=s.items[idx];local y=52+(j-1)*76
    local on=idx==s.sel and not s.rebel_cat
    R.slash(186,y,443,69,on and R.red or R.dark,on and R.white or R.dim,13,on and 2 or 1)
    if p.builtin then G.cover(nil,p,202,y+6,93,57,false,App.t)
    else
      G.cover(Covers.get(p),p,202,y+6,93,57,Covers.is_loading(p),App.t)
      if Favorites.is(p) then Icons.draw("set_favorites",593,y+23,T.c.yellow,.9) end
    end
    R.text(p.name,309,y+9,277,19,R.white,nil,on)
    local sub=s.mine and (Manifest.location_label(p) or "") or (p.category or "")
    R.text(sub,309,y+38,277,13,R.white)
    if on then R.poly(R.white,177,y+22,190,y+34,177,y+46) end
  end
  if n==0 then R.text(L("Nenhum port encontrado"),195,216,425,18,R.gray,"center") end
  local hints={{"a",s.rebel_cat and L("Selecionar") or L("Detalhes")},{"l1/r1",L("Categorias")}}
  local p=s.items[s.sel]
  if s.mine or s.filter=="installed" then
    if p and not p.builtin then hints[#hints+1]={"x",L("Desinstalar")} end
  else hints[#hints+1]={"x",L("Pesquisar")};hints[#hints+1]={"y",L("Atualizar")} end
  if p and not p.builtin then hints[#hints+1]={"select",L("Favoritar")} end
  hints[#hints+1]={"l2/r2",L("Visual")};hints[#hints+1]={"b",L("Voltar")};G.hints(hints)
end
function M.catalog_action(s,act)
  if act=="left" then s.rebel_cat=true;return true end
  if act=="right" then s.rebel_cat=false;return true end
  if act=="l1" or act=="r1" then s:switch_tab(act=="l1" and -1 or 1);return true end
  if s.rebel_cat then
    if act=="up" or act=="down" then s:switch_tab(act=="up" and -1 or 1);return true end
    if act=="a" then s.rebel_cat=false;return true end
    if act=="b" then s.rebel_cat=false;return true end
  end
  return false
end
function M.settings(s,Defs)
  local Icons=require("ui.icons")
  G.header(L("Configurações"))
  local n=#Defs.LIST
  local start=math.max(1,math.min(s.sel-4,n-8))
  for i=start,math.min(start+8,n) do
    local cat=Defs.LIST[i];local y=54+(i-start)*42
    R.slash(12,y,222,37,i==s.sel and R.red or R.dark,i==s.sel and R.white or R.dim,9)
    Icons.draw(cat.icon,27,y+8,R.white,.85)
    R.text(cat.name,52,y+9,168,16,R.white,nil,i==s.sel)
  end
  local c=Defs.LIST[s.sel]
  G.panel(246,53,380,379,{bg=R.dark,border=R.gray})
  R.slash(256,65,358,47,R.white,nil,13)
  R.text(c.name,273,76,326,23,R.black,nil,true)
  Icons.draw(c.icon,272,131,R.white,1.8)
  local df,dl,lh=G.fit_lines(T.f.body,c.desc,314,125,true)
  for k,line in ipairs(dl) do G.text(df,line,270,200+(k-1)*lh,R.white) end
  local ok,state=pcall(c.status)
  R.slash(267,318,338,46,R.black,R.dim,9)
  R.text(ok and state or "",279,331,310,17,R.white,"center",true)
  R.slash(266,376,340,40,R.red,R.white,12)
  R.text(L("Abrir"),282,383,310,21,R.white,"center",true)
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.settings_action(s,act,Defs)
  local n=#Defs.LIST
  if act=="up" or act=="down" then s.sel=(s.sel-1+(act=="up" and -1 or 1))%n+1;return true
  elseif act=="l1" or act=="r1" then s.sel=math.max(1,math.min(n,s.sel+(act=="l1" and -8 or 8)));return true
  elseif act=="a" or act=="right" then App.push("settings_cat",{id=Defs.LIST[s.sel].id});return true
  elseif act=="b" then App.pop();return true end
  return false
end
function M.splash(s)
  R.slash(55,96,495,84,R.white,nil,29)
  R.text("R36S",88,103,420,65,R.black,"center",true)
  R.slash(25,186,585,62,R.red,nil,22)
  R.text("PORTS BR STORE",48,196,535,42,R.white,"center",true)
  R.slash(144,263,352,46,R.white,nil,16)
  R.text("REBEL EDITION",164,270,310,29,R.black,"center",true)
  R.text("Your Port. Your Console. Your Adventure.",30,324,580,15,R.white,"center",true)
  R.text(require("config").VERSION,20,346,600,13,R.gray,"center")
  R.crown(536,88,1.8,R.red)
  local frac=math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {})))
  G.progress(100,377,430,14,frac,R.red)
  R.text(s.msg or "",35,403,570,15,R.white,"center")
end
function M.themes(s,Themes,Store)
  local it=s.items[s.sel]
  G.header(L("Temas"),string.format("%d/%d",s.sel,#s.items))
  local first=math.floor((s.sel-1)/4)*4+1
  for i=first,math.min(first+3,#s.items) do
    local e=s.items[i];local x=13+(i-first)*154;local on=i==s.sel
    R.slash(x,55,150,112,on and R.red or R.dark,on and R.white or R.dim,11,on and 2 or 1)
    if e.theme then
      local t=e.theme
      for j,key in ipairs({"bg0","bg1","accent","accent2"}) do G.rect(x+15+(j-1)*30,68,28,51,t.colors[key]) end
      R.text(t.name,x+10,128,130,15,R.white,"center",true)
      if t.id==Themes.current then R.text(L("EM USO"),x+10,146,130,11,R.white,"center") end
    else
      R.crown(x+55,78,1.1,R.white);R.text(L("BAIXAR NOVOS TEMAS"),x+10,129,130,14,R.white,"center",true)
    end
  end
  G.panel(13,181,614,252,{bg=R.dark,border=R.gray})
  if it and it.theme then
    local t=it.theme;local img=s:get_preview(t)
    if img then lg.setColor(1,1,1,1);lg.draw(img,24,194,0,292/img:getWidth(),219/img:getHeight()) end
    R.text(t.name,331,199,278,26,R.white,nil,true)
    R.text("v"..t.version,332,234,276,15,R.gray)
    local df,dl,lh=G.fit_lines(T.f.body,L(t.description),270,89,true)
    for k,line in ipairs(dl) do G.text(df,line,332,259+(k-1)*lh,R.white) end
    R.slash(330,370,282,43,R.red,R.white,12)
    R.text(t.id==Themes.current and L("TEMA EM USO") or L("Aplicar tema"),343,379,255,21,R.white,"center",true)
  else
    R.text(L("NOVOS TEMAS"),25,238,590,29,R.white,"center",true)
    R.text(L("Catálogo online e atualização"),25,291,590,19,R.gray,"center")
  end
  local h={{"dpad",L("Escolher")},{"a",it and it.download and L("Ver catálogo") or L("Aplicar tema")}}
  if it and it.theme and not it.theme.builtin and Store.can_remove(it.theme.id) then h[#h+1]={"x",L("Excluir")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
-- Editorial sheets: cover, large diagonal headlines and high-contrast action bars.
local function art(p,x,y,w,h)
  local Covers=require("core.covers")
  if p and p.builtin then require("ui.icons").draw(p.icon or "tools",x+w/2-24,y+h/2-24,R.white,2)
  elseif p then
    G.cover(Covers.get(p),p,x,y,w,h,Covers.is_loading(p),App.t)
    R.poly(R.red,x,y,x+28,y,x,y+28)
    R.poly(R.red,x+w,y+h,x+w-23,y+h,x+w,y+h-23)
  end
end
local function headline(t,x,y,w)
  R.slash(x,y,w,29,R.white,nil,9)
  R.text(t,x+12,y+5,w-24,16,R.black,nil,true)
end
local function actionbar(buttons,selected,y)
  local w=math.floor((614-(#buttons-1)*7)/math.max(1,#buttons))
  for i,b in ipairs(buttons) do
    local x=13+(i-1)*(w+7)
    local fg=R.tile(x,y,w,36,i==selected)
    R.text(b.label,x+10,y+8,w-20,15,b.enabled==false and R.dim or fg,"center",true)
  end
end
function M.sections(s,cards,shortcuts,info,count,CI)
  R.header(L("Central de Conteúdo"))
  headline(L("ÁREAS DE CONTEÚDO"),13,49,614)
  local w=math.floor((614-(#cards-1)*9)/#cards)
  local I=require("ui.icons")
  for i,c in ipairs(cards) do
    local x=13+(i-1)*(w+9);local y=87;local on=s.row==1 and s.sel==i
    local fg=R.tile(x,y,w,196,on)
    if c.id=="pm" then CI.draw("pm",x+w/2-28,y+18,56,fg)
    else I.draw(c.id,x+w/2-27,y+20,fg,2.25) end
    R.text(c.name,x+15,y+83,w-30,18,fg,"center",true)
    R.paragraph(info[c.id].desc,x+20,y+108,w-40,48,fg)
    R.slash(x+11,y+160,w-22,27,on and R.black or R.red,nil,7)
    R.text(c.id=="pm" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),x+20,y+165,w-40,13,R.white,"center",true)
  end
  headline(L("ACESSO RÁPIDO"),13,296,614)
  local sw=math.floor((614-(#shortcuts-1)*7)/#shortcuts)
  for i,c in ipairs(shortcuts) do
    local x=13+(i-1)*(sw+7);local on=s.row==2 and s.sc==i
    local fg=R.tile(x,334,sw,96,on)
    I.draw(c.id,x+sw/2-17,346,fg,1.4)
    R.text(c.label,x+8,389,sw-16,13,fg,"center",true)
    R.text(s:shortcut_info(c.id),x+10,408,sw-20,10,fg,"center")
  end
  G.hints({{"dpad",L("Navegar")},{"a",L("Entrar")},{"b",L("Voltar")},{"start",L("Downloads")}})
end
function M.details(s)
  local p=s.port
  require("core.covers").focus_view(s,tostring(p.id),p)
  local Fav=require("core.favorites")
  local Manifest=require("core.manifest")
  local I=require("ui.icons")
  R.header(L("Detalhes do port"))
  R.slash(11,48,190,294,R.white,nil,8)
  art(p,21,58,166,222)
  R.slash(20,286,170,42,R.black,nil,8)
  R.text(p.category,27,289,156,13,R.white,"center",true)
  R.text(p.size_label or "",27,309,156,12,R.gray,"center")
  if Fav.is(p) then I.draw("favorites",155,61,T.c.yellow,1) end
  R.slash(210,49,417,51,R.red,R.white,14)
  R.text(p.name,227,57,383,28,R.white,nil,true)
  local st=App.status(p)
  R.text(st=="installed" and L("Instalado") or st=="update" and L("Atualização disponível") or L("Não instalado"),221,109,396,15,R.white,nil,true)
  R.text((p.platform or "").." · "..(p.version or "").." · "..(Manifest.location_label(p) or ""),221,132,396,12,R.gray)
  R.slash(207,154,421,210,R.dark,R.gray,8)
  G.clip(222,163,391,193)
  for i=s.scroll+1,math.min(#s.lines,s.scroll+s.max_lines) do
    local line=s.lines[i];local y=163+(i-s.scroll-1)*s.lh
    if line.h then R.slash(222,y,390,math.max(12,s.lh-1),R.red,nil,5);G.text_fit(T.f.bodyb,line.t,230,y,374,R.white)
    else G.text_fit(T.f.body,line.t,230,y,374,R.white) end
  end
  G.unclip()
  if #s.lines>s.max_lines then G.rect(615,164+157*s.scroll/math.max(1,#s.lines-s.max_lines),3,34,R.red) end
  local rh=s:draw_rating(19,338,175) or 0
  if p.requires_files then R.text(L("Requer arquivos do\njogo original"):gsub("\n"," "),20,math.min(386,338+rh+4),174,11,T.c.yellow,nil,true) end
  actionbar(s:neon_buttons(),not s.rating_focus and s.nbtn or 0,400)
  local h={{"dpad",L("Rolar / escolher")},{"a",s.rating_focus and L("Votar") or L("Confirmar")},{"select",Fav.is(p) and L("Desfavoritar") or L("Favoritar")}}
  if s.compat then h[#h+1]={"y",L("Compatibilidade")} end
  if p.mine_card then h[#h+1]={"x",L("Desinstalar")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.downloads(s,D,C,states,detail,stages,port_of)
  local list=D.list;local e=list[s.sel]
  R.header(L("Downloads em segundo plano"),string.format(L("  •  %d na fila"),D.waiting_count()))
  headline(L("Downloads"),13,50,267)
  local first=math.max(1,math.min(s.sel-3,#list-6))
  for i=first,math.min(#list,first+6) do
    local q=list[i];local y=88+(i-first)*48;local on=i==s.sel
    local fg=R.tile(13,y,267,42,on)
    local state=states[q.state] or {q.state,R.gray}
    R.text(string.format("%02d",i),27,y+9,27,14,fg,nil,true)
    R.text(q.name,58,y+4,206,14,fg,nil,true)
    R.text(state[1],58,y+23,206,11,fg)
  end
  R.slash(292,50,335,384,R.dark,R.gray,9)
  if e then
    local state=states[e.state] or {e.state,R.gray}
    local p=port_of(e)
    if p then art(p,306,64,91,119) else require("ui.icons").draw("downloads",329,88,R.white,2) end
    R.text(e.name,411,70,202,21,R.white,nil,true)
    R.text(e.op or D.op_label(nil,e.section),411,103,202,12,R.gray)
    R.slash(306,190,305,34,R.red,nil,8)
    R.text(state[1],320,198,275,17,R.white,nil,true)
    local pct=D.percent(e)
    if pct then
      R.text(tostring(pct).."%",310,235,296,39,R.white,nil,true)
      G.progress(310,280,298,13,pct/100,state[2])
    elseif e.job then G.progress_busy(310,280,298,13,App.t,state[2]) end
    R.paragraph(detail(e),310,306,298,79)
    if e.stages and next(e.stages) then stages(e,306,400,305) end
  else
    require("ui.icons").draw("downloads",438,151,R.white,2.4)
    R.text(L("NENHUM DOWNLOAD"),303,230,312,18,R.white,"center",true)
  end
  local h={{"dpad",L("Navegar")}}
  if e and e.job then h[#h+1]={"a",L("Ver progresso")};if e.ext and e.cancel_fn and (not e.can_cancel or e.can_cancel()) then h[#h+1]={"y",L("Cancelar")} end
  elseif e and e.state=="waiting" then h[#h+1]={"a",L("Tirar da fila")}
  elseif e and D.retry_port(e,C) then h[#h+1]={"a",L("Tentar novamente")} end
  if e and not e.ext and e.pid and C.by_id[e.pid] then h[#h+1]={"select",L("Detalhes")} end
  if D.history_count()>0 then h[#h+1]={"x",L("Limpar histórico")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.settings_cat(s,txt)
  R.header(s.cat.name,L("Configurações"))
  local I=require("ui.icons")
  local first=math.max(1,math.min(s.sel-3,#s.rows-6))
  for i=first,math.min(#s.rows,first+6) do
    local q=s.rows[i];local y=54+(i-first)*54
    local fg=R.tile(13,y,358,47,i==s.sel)
    if q.icon then I.draw(q.icon,26,y+10,fg,.9) end
    local disabled=q.enabled and not q.enabled(s)
    R.text(txt(q.label,s),55,y+5,300,15,disabled and R.dim or fg,nil,true)
    local val=""
    if q.kind=="toggle" then val=q.get(s) and L("LIGADO") or L("DESLIGADO")
    elseif q.kind=="slider" then val=q.available and not q.available() and L("INDISPONÍVEL") or tostring(q.get(s)).."%"
    elseif q.value then val=txt(q.value,s) or "" end
    R.text(val,55,y+27,300,12,disabled and R.dim or fg)
  end
  R.slash(382,54,245,378,R.dark,R.gray,10)
  I.draw(s.cat.icon,465,78,R.white,3)
  local q=s.rows[s.sel]
  if q then
    R.slash(390,164,228,53,R.red,nil,10)
    R.text(txt(q.label,s),402,175,204,19,R.white,"center",true)
    R.paragraph(txt(q.desc,s),401,232,208,185)
  end
  local h={{"dpad",q and (q.kind=="slider" or q.nudge) and L("Ajustar") or L("Navegar")}}
  if q and (q.kind=="toggle" or q.nudge) then h[#h+1]={"a",L("Alternar")}
  elseif q and (q.kind=="value" or q.kind=="action") then h[#h+1]={"a",L("Abrir")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.theme_store(s,Store,phase,label)
  local items=Store.items;local n=#items
  s.sel=math.max(1,math.min(s.sel,math.max(1,n)))
  s.scroll=math.max(0,math.min(s.scroll,math.max(0,n-5)))
  if s.sel<=s.scroll then s.scroll=s.sel-1 elseif s.sel>s.scroll+5 then s.scroll=s.sel-5 end
  R.header(L("Baixar Temas"),Store.source=="online" and L("CATÁLOGO ONLINE") or Store.source=="local" and L("CATÁLOGO LOCAL") or L("CATÁLOGO EM CACHE"))
  local it=items[s.sel]
  R.slash(13,51,350,335,R.dark,R.gray,9)
  if it then
    local im=s:preview_image(it)
    if im then lg.setColor(1,1,1,1);lg.draw(im,25,62,0,325/im:getWidth(),244/im:getHeight())
    else R.text("640 × 480",25,162,325,26,R.white,"center",true) end
    R.slash(19,310,338,35,R.white,nil,8);R.text(it.name,30,317,315,19,R.black,nil,true)
    R.paragraph(it.description,29,351,309,30,R.white)
  else R.text(Store.state=="loading" and L("Carregando catálogo...") or L("Nenhum tema disponível"),24,200,325,17,R.white,"center",true) end
  for i=s.scroll+1,math.min(n,s.scroll+5) do
    local q=items[i];local y=54+(i-s.scroll-1)*66;local fg=R.tile(376,y,251,59,i==s.sel)
    R.text(q.name,389,y+6,222,16,fg,nil,true)
    R.text("v"..q.version.." · "..label(Store.status(q)),389,y+27,222,12,fg)
    R.text(q.local_package and L("Instalação offline") or q.author,389,y+43,222,10,fg)
  end
  local j=Store.job
  if j and not j.finished then
    R.text(L("Tema: ")..j.name.." · "..phase(j.phase),20,393,600,13,R.white,true)
    if j.phase=="download" and j.total and j.total>0 then G.progress(20,418,600,9,math.min(1,j.done/j.total),R.red)
    else G.progress_busy(20,418,600,9,App.t,R.red) end
  elseif j and j.finished and j.status=="error" then R.text(L("Erro: ")..Store.error_text(j),20,409,600,13,T.c.red)
  elseif s.msg then R.text(s.msg,20,409,600,13,T.c.yellow) end
  local st=it and Store.status(it)
  local h={{"dpad",L("Escolher")},{"a",st=="available" and L("Instalar") or st=="update" and L("Atualizar") or it and L("Aplicar") or L("Selecionar")},{"y",L("Recarregar")},{"b",L("Voltar")}}
  if j and not j.finished then h[#h+1]={"select",L("Cancelar")}
  elseif it and (st=="installed" or st=="update") and Store.can_remove(it.id) then h[#h+1]={"x",L("Excluir")} end
  G.hints(h)
end
function M.language(s,I18N,flag)
  R.header(L("Idioma"))
  R.slash(45,57,550,53,R.white,nil,17)
  R.text(s.first and "SELECT LANGUAGE" or L("SELECT LANGUAGE"),65,66,510,30,R.black,"center",true)
  for i,l in ipairs(I18N.LANGS) do
    local y=126+(i-1)*73;local x=99+(i%2)*20;local fg=R.tile(x,y,420,60,i==s.sel)
    flag(l.flag,x+22,y+16,42,28)
    local f=G.fit(T.f.h2,l.short,245);lg.setFont(f);G.color(fg);lg.print(l.short,x+82,y+16)
    if l.id==I18N.lang and not s.first then R.text(L("EM USO"),x+320,y+24,85,11,fg,"right",true) end
  end
  local cur=I18N.lang
  if s.first then I18N.set(I18N.LANGS[s.sel].id) end
  local h={{"dpad",L("Escolher")},{"a",L("Confirmar")}};if not s.first then h[#h+1]={"b",L("Voltar")} end
  G.hints(h);if s.first then I18N.set(cur) end
end
function M.disclaimer(s)
  -- The controller's original six translated paragraphs, scroll model and acceptance remain intact.
  R.slash(15,19,610,66,R.red,R.white,18,2)
  require("ui.icons").draw("about",36,39,R.white,1.3)
  R.text(L("AVISO IMPORTANTE"),80,34,525,29,R.white,nil,true)
  R.slash(19,87,602,290,R.dark,R.gray,7)
  local maxs=s:max_scroll();s.scroll=math.max(0,math.min(s.scroll or 0,maxs))
  G.clip(39,88,562,287)
  local y=88-s.scroll
  for _,b in ipairs(s.blocks) do
    for _,line in ipairs(b.lines) do
      if y+b.lh>=88 and y<=375 then G.text(b.font,line,46,y,b.first and T.c.yellow or b.last and R.white or T.c.text) end
      y=y+b.lh
    end
    y=y+7
  end
  G.unclip()
  if maxs>0 then G.rect(608,93+250*s.scroll/maxs,3,24,R.red) end
  R.label(s.view_only and L("VOLTAR") or L("PARA CONTINUAR"),120,400,400,43,true,18)
  G.button_icon("a",141,413)
end
return M
