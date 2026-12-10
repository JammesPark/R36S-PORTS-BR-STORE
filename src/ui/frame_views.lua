-- FRAME editorial screens: native controllers are preserved; independent design.
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("ui.frame_skin")
local Modern=require("ui.modern_skin")
local Icons=require("ui.icons")
R.txt=function(s,x,y,w,n,c,bold,align)return R.text(s,x,y,w,n,c,align,bold)end
R.panel=Modern.panel
R.frame=function()return true end
local L=require("lib.i18n").L
local lg=love.graphics
local M={}
function M.catalog(s)
  local Covers=require("core.covers")
  local Manifest=require("core.manifest")
  local Favorites=require("core.favorites")
  local n=#s.items
  local first=math.max(1,math.min(s.sel-2,n-5))
  Covers.focus_view(s,tostring(s.filter)..":"..T.style.layout..":"..first,s.items[s.sel])
  G.header(s:title(),string.format(L("%d de %d"),n>0 and s.sel or 0,n))
  s:draw_tabs()
  local frame=true
  local top=87;local x=12
  R.panel(x,top,344,346,{border=T.c.line,r=8})
  for i=first,math.min(first+5,n) do
    local p=s.items[i];local y=top+8+(i-first)*55;local on=i==s.sel
    local bg=frame and (on and R.lime or T.c.bg1) or (on and T.c.bg3 or T.c.bg1)
    R.panel(x+5,y,334,49,{bg=bg,border=on and T.c.accent or T.c.line,lw=on and 2 or 1,r=5})
    if p.builtin then G.cover(nil,p,x+11,y+5,61,39,false,App.t)
    else G.cover(Covers.get(p),p,x+11,y+5,61,39,Covers.is_loading(p),App.t) end
    local color=frame and R.ink or T.c.text
    R.txt(p.name,x+82,y+5,232,15,color,on)
    local info=s.mine and (Manifest.location_label(p) or "") or (p.category or "")
    R.txt(info.."  •  "..(p.size_label or ""),x+82,y+28,232,11,frame and T.c.dim or T.c.dim)
    if not p.builtin and Favorites.is(p) then Icons.draw("set_favorites",x+315,y+17,T.c.yellow,.7) end
  end
  R.panel(367,top,261,346,{border=T.c.accent2,r=8})
  local p=s.items[s.sel]
  if p then
    if p.builtin then G.cover_fit(require("ui.tool_covers").get(p),p,376,98,243,197,false,App.t)
    else G.cover(Covers.get(p),p,376,98,243,197,Covers.is_loading(p),App.t) end
    R.txt(p.name,378,307,237,20,T.c.text,true)
    R.txt(p.category or "",378,336,237,13,T.c.dim)
    R.txt(p.size_label or "",378,358,237,13,T.c.dim)
    R.panel(378,386,239,34,{bg=frame and R.lime or T.c.bg3,border=T.c.accent,lw=2})
    R.txt(L("Detalhes"),388,395,219,15,T.c.text,true,"center")
  else R.txt(L("Nenhum port encontrado"),375,245,245,16,T.c.dim,false,"center") end
  local h={{"a",L("Detalhes")},{"l1/r1",L("Categorias")}}
  if s.mine or s.filter=="installed" then
    if p and not p.builtin then h[#h+1]={"x",L("Desinstalar")} end
  else h[#h+1]={"x",L("Pesquisar")};h[#h+1]={"y",L("Atualizar")} end
  if p and not p.builtin then h[#h+1]={"select",L("Favoritar")} end
  h[#h+1]={"l2/r2",L("Visual")};h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.settings(s,Defs)
  G.header(L("Configurações"))
  G.rect(0,41,230,403,R.ink)
  local n=#Defs.LIST
  local first=math.max(1,math.min(s.sel-4,n-8))
  for i=first,math.min(first+8,n) do
    local cat=Defs.LIST[i];local y=55+(i-first)*42;local on=i==s.sel
    if on then G.rect(9,y,212,37,R.lime,4) end
    Icons.draw(cat.icon,17,y+8,on and R.ink or R.white,.85)
    R.txt(cat.name,45,y+8,170,16,on and R.ink or R.white,on)
  end
  local c=Defs.LIST[s.sel]
  R.panel(243,54,383,378,{bg=T.c.bg1})
  R.mark(263,72,1.4,R.forest)
  R.txt(c.name,263,123,343,26,R.ink,true)
  local f,lines,lh=G.fit_lines(T.f.body,c.desc,337,110,true)
  for i,l in ipairs(lines) do G.text(f,l,263,171+(i-1)*lh,T.c.dim) end
  local ok,st=pcall(c.status)
  G.rect(262,295,344,49,T.c.bg2,3)
  R.txt(ok and st or "",273,310,322,17,R.forest,true)
  G.rect(262,371,344,42,R.lime,4)
  R.txt(L("Abrir"),273,382,322,18,R.ink,true,"center")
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
  G.brand_in_box(155,65,330,155,"splash_hd")
  R.txt("FRAME",0,215,640,26,R.ink,true,"center")
  R.txt("R36S PORTS BR STORE",0,250,640,20,R.forest,true,"center")
  G.rect(180,284,280,4,R.lime)
  R.txt(require("config").VERSION_NUM,0,316,640,15,T.c.dim,true,"center")
  G.progress(135,370,370,14,math.min(1,math.max(0,s.i or 0)/math.max(1,#(s.steps or {}))),T.c.accent)
  R.txt(s.msg or "",35,397,570,14,T.c.dim,false,"center")
end
function M.themes(s,Themes,Store)
 local it=s.items[s.sel];R.header(L("Temas"),string.format("%d/%d",s.sel,#s.items))
 G.rect(0,41,201,403,R.ink)
 local first=math.max(1,math.min(s.sel-3,#s.items-7))
 for i=first,math.min(#s.items,first+7)do
  local e=s.items[i];local y=54+(i-first)*47
  local fg=R.tile(9,y,183,41,i==s.sel)
  if e.theme then
   G.rect(15,y+7,12,13,e.theme.colors.accent);G.rect(28,y+7,12,13,e.theme.colors.bg0)
   R.text(e.theme.name,46,y+5,139,14,fg,nil,true)
   R.text(e.theme.id==Themes.current and L("EM USO") or ("v"..e.theme.version),46,y+23,139,11,fg)
  else Icons.draw("download",15,y+7,fg,.85);R.text(L("BAIXAR NOVOS TEMAS"),46,y+11,139,14,fg,nil,true)end
 end
 R.panel(212,52,415,380,{bg=T.c.bg1})
 if it and it.theme then
  local t=it.theme;local im=s:get_preview(t)
  if im then lg.setColor(1,1,1,1);lg.draw(im,249,62,0,336/im:getWidth(),252/im:getHeight())end
  R.text(t.name,224,323,390,21,R.forest,nil,true)
  R.text("v"..t.version,224,350,390,12,T.c.dim)
  R.label(t.id==Themes.current and L("TEMA EM USO") or L("Aplicar tema"),224,383,390,36,true,17)
 else
  R.mark(402,117,1.5,R.forest);R.text(L("NOVOS TEMAS"),222,185,392,26,R.forest,"center",true)
  R.text(L("Catálogo online e atualização"),222,225,392,15,T.c.dim,"center")
 end
 local h={{"dpad",L("Escolher")},{"a",it and it.download and L("Ver catálogo") or L("Aplicar tema")}}
 if it and it.theme and not it.theme.builtin and Store.can_remove(it.theme.id)then h[#h+1]={"x",L("Excluir")}end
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
 R.text(L("ÁREAS DE CONTEÚDO"),15,54,610,19,R.forest,nil,true)
 for i,c in ipairs(cards)do
  local y=83+(i-1)*79;local on=s.row==1 and s.sel==i
  local fg=R.tile(15,y,610,72,on)
  G.rect(22,y+7,64,58,R.forest,2)
  if c.id=="pm" then CI.draw("pm",31,y+13,46,R.white)else Icons.draw(c.id,40,y+18,R.white,1.45)end
  R.text(c.name,98,y+9,367,20,fg,nil,true)
  R.text(info[c.id].desc,98,y+40,367,13,fg)
  R.text(c.id=="pm" and L("GERENCIAR") or string.format(L("%d PORTS"),count(c.id)),470,y+25,144,13,R.forest,"right",true)
 end
 R.text(L("ACESSO RÁPIDO"),15,325,610,17,R.forest,nil,true)
 local w=math.floor((610-(#shortcuts-1)*6)/#shortcuts)
 for i,c in ipairs(shortcuts)do
  local x=15+(i-1)*(w+6);local fg=R.tile(x,350,w,79,s.row==2 and s.sc==i)
  Icons.draw(c.id,x+w/2-12,359,fg,1)
  R.text(c.label,x+5,389,w-10,13,fg,"center",true)
  R.text(s:shortcut_info(c.id),x+4,409,w-8,10,fg,"center")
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
  R.text(st=="installed" and L("Instalado") or st=="update" and L("Atualização disponível") or L("Não instalado"),221,109,396,15,R.forest,nil,true)
  R.text((p.platform or "").." · "..(p.version or "").." · "..(Manifest.location_label(p) or ""),221,132,396,12,T.c.dim)
  R.slash(207,154,421,210,R.white,T.c.line,8)
  G.clip(222,163,391,193)
  for i=s.scroll+1,math.min(#s.lines,s.scroll+s.max_lines) do
    local line=s.lines[i];local y=163+(i-s.scroll-1)*s.lh
    if line.h then R.slash(222,y,390,math.max(12,s.lh-1),R.red,nil,5);G.text_fit(T.f.bodyb,line.t,230,y,374,R.white)
    else G.text_fit(T.f.body,line.t,230,y,374,R.ink) end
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
      if y+b.lh>=88 and y<=375 then G.text(b.font,line,46,y,b.first and T.c.yellow or b.last and R.white or R.white) end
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
