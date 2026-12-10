-- Rebel-only layouts for catalogue navigation, library, ranking and search.
local R=require("ui.rebel_gfx")
local T=require("ui.theme")
local G=require("ui.gfx")
local L=require("lib.i18n").L
local I=require("ui.icons")
local lg=love.graphics
local M={}
local function art(p,x,y,w,h)
  if p then local C=require("core.covers");G.cover(C.get(p),p,x,y,w,h,C.is_loading(p),App.t) end
end
local function ribbon(text,x,y,w)
  R.slash(x,y,w,27,R.red,nil,9);R.text(text,x+14,y+5,w-28,15,R.white,nil,true)
end
local function empty(text,x,y,w,h,icon)
  R.slash(x,y,w,h,R.dark,R.gray,12)
  I.draw(icon,x+w/2-24,y+h/2-64,R.white,2)
  R.paragraph(text,x+25,y+h/2+5,w-50,math.max(30,h/2-20))
end
function M.categories(s,Tools)
  R.header(L("Categorias"),tostring(#s.tiles))
  G.clip(0,48,640,392)
  local oy=48-s.scroll
  for _,h in ipairs(s.heads) do ribbon(h.section.name,14,oy+h.y,612) end
  for i,t in ipairs(s.tiles) do
    local x=15+t.col*204;local y=oy+t.y
    if y+50>=48 and y<=440 then
      local fg=R.tile(x,y,196,49,i==s.sel)
      I.draw(t.cat.icon,x+14,y+10,fg,1.15)
      R.text(t.cat.name,x+49,y+5,132,15,fg,nil,true)
      local n=t.cat.count;local tools=#Tools.for_filter(t.section,"cat:"..t.cat.id)
      R.text(string.format(L("%d PORTS"),n)..(tools>0 and (" + "..tools..L(" FERRAM.")) or ""),x+49,y+29,132,11,fg)
    end
  end
  G.unclip()
  if s.content_h>392 then G.rect(634,48+(392-32)*s.scroll/math.max(1,s.content_h-392),3,32,R.red) end
  G.hints({{"dpad",L("Navegar")},{"a",L("Abrir")},{"b",L("Voltar")}})
end
function M.library(s,Lib,njogos)
  R.header(L("Biblioteca de jogos"),Lib.scanned and njogos(Lib.total_games()) or nil)
  if Lib.state=="error" or not Lib.scanned then
    empty(Lib.state=="error" and (Lib.error or L("Não foi possível ler os sistemas.")) or L("Procurando jogos nas pastas de ROMs..."),14,54,612,378,"library")
    G.hints({{"b",L("Voltar")}});return
  end
  local row=math.floor((s.sel-1)/3)
  if row<s.top then s.top=row elseif row>=s.top+4 then s.top=row-3 end
  for i,it in ipairs(s.items) do
    local r=math.floor((i-1)/3)-s.top
    if r>=0 and r<4 then
      local x=16+((i-1)%3)*206;local y=52+r*97
      local fg=R.tile(x,y,196,86,i==s.sel)
      local sys=it.sys
      I.draw(it.special=="recent" and "clock" or it.special=="favs" and "favorites" or "games",x+13,y+12,fg,1.3)
      R.text(sys and sys.fullname or it.label,x+53,y+12,131,15,fg,nil,true)
      R.text(sys and (sys.manufacturer or "") or "",x+53,y+35,131,11,fg)
      R.slash(x+14,y+55,168,23,i==s.sel and R.black or R.red,nil,7)
      R.text(njogos(sys and #sys.games or it.count),x+24,y+59,148,12,R.white,"center",true)
    end
  end
  if Lib.total_games()==0 then R.paragraph(L("Nenhum jogo encontrado nas pastas de ROMs (/roms/<sistema>). Copie as ROMs pelo FTP e aperte Y para procurar de novo."),28,168,584,180) end
  local h={{"dpad",L("Navegar")},{"a",L("Abrir")}}
  local it=s.items[s.sel];if it and it.sys and #it.sys.emulators>0 then h[#h+1]={"x",L("Emulador padrão")} end
  h[#h+1]={"y",L("Procurar de novo")};h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.library_games(s,Lib)
  local n=#s.list
  R.header(L("Biblioteca de jogos"),s.title)
  if n==0 then empty(L("Nenhum jogo neste sistema."),13,54,614,378,"games");G.hints({{"b",L("Voltar")}});return end
  if s.sel>s.top+12 then s.top=s.sel-12 elseif s.sel<=s.top then s.top=s.sel-1 end
  local it=s.list[s.sel];local g,sys=it.g,it.sys
  R.slash(12,50,287,384,R.white,nil,8)
  if s.img then
    local iw,ih=s.img:getDimensions();local z=math.min(263/iw,199/ih)
    lg.setColor(1,1,1,1);lg.draw(s.img,24+(263-iw*z)/2,62+(199-ih*z)/2,0,z,z)
  else I.draw("games",130,134,R.black,2);R.text(g.image and L("Carregando capa...") or L("Sem capa no gamelist.xml"),22,213,267,13,R.black,"center") end
  R.slash(22,270,267,44,R.red,nil,9);R.text(g.name,34,280,243,20,R.white,nil,true)
  R.text(sys.fullname,29,324,251,15,R.black,nil,true)
  local emu,core=Lib.choice(sys,g)
  R.text(emu and (emu..(core and (" / "..core) or "")) or L("comando do sistema"),29,348,251,13,R.black)
  R.text(g.rel or g.file,29,397,251,11,R.black)
  for i=s.top+1,math.min(n,s.top+12) do
    local q=s.list[i];local y=51+(i-s.top-1)*32
    local fg=R.tile(308,y,319,28,i==s.sel)
    if Lib.is_fav(q.g) then I.draw("favorites",318,y+5,fg,.7) end
    R.text(q.g.name,341,y+5,270,13,fg,nil,i==s.sel)
  end
  local h={{"a",L("Jogar")}}
  if #sys.emulators>0 then h[#h+1]={"x",L("Emulador")} end
  h[#h+1]={"select",Lib.is_fav(g) and L("Desfavoritar") or L("Favoritar")};h[#h+1]={"y",L("Info")};h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.news(s,KIND,fmt)
  R.header(L("Novidades e Atualizações"),tostring(#s.items))
  local selected=s.items[s.sel]
  if not selected then empty(L("SEM NOVIDADES"),13,54,614,378,"news");G.hints({{"b",L("Voltar")}});return end
  local p=selected.port
  R.slash(13,52,236,380,R.dark,R.gray,9)
  art(p,44,64,173,230)
  ribbon(KIND[selected.kind][1],24,304,214)
  R.text(p.name,26,342,208,19,R.white,nil,true)
  R.text(fmt(selected.date),26,374,208,13,R.gray)
  R.text(p.version or "",26,399,208,12,R.gray)
  local first=math.max(1,math.min(s.sel-2,#s.items-4))
  for i=first,math.min(#s.items,first+4) do
    local q=s.items[i];local y=54+(i-first)*76;local fg=R.tile(262,y,365,69,i==s.sel)
    R.text(KIND[q.kind][1].."  "..fmt(q.date),276,y+7,335,11,fg,nil,true)
    R.text(q.port.name,276,y+26,335,17,fg,nil,true)
    R.text((q.text or ""):gsub("\n"," "),276,y+48,335,11,fg)
  end
  G.hints({{"a",L("Ver detalhes")},{"b",L("Voltar")}})
end
function M.ranking(s,list,source,Catalog,Page)
  R.header(L("Top Downloads"),L("Ranking"))
  if #list==0 then empty(L("SEM DOWNLOADS REGISTRADOS"),13,54,614,378,"ranking");G.hints({{"b",L("Voltar")}});return end
  local item=list[s.sel]
  local p=item and item.catalog==source and Catalog.by_id[item.port_id]
  R.slash(13,53,220,379,R.dark,R.gray,9)
  if p then art(p,34,69,174,231) end
  ribbon(string.format("#%02d",s.sel),24,308,198)
  R.text(p and p.name or item.port_id,25,345,195,18,R.white,nil,true)
  R.text(tostring(item.downloads or 0).." "..L("downloads"),25,390,195,16,R.white)
  local first=Page.first(s.sel,#list)
  for i=first,math.min(#list,first+Page.VISIBLE-1) do
    local q=list[i]
    if q.catalog==source then
      local y=54+(i-first)*76;local fg=R.tile(248,y,379,69,i==s.sel)
      R.text(string.format("%02d",i),260,y+17,45,27,fg,nil,true)
      local port=Catalog.by_id[q.port_id]
      R.text(port and port.name or q.port_id,315,y+9,294,16,fg,nil,true)
      R.text(tostring(q.downloads or 0).." "..L("downloads"),315,y+38,294,14,fg)
    end
  end
  G.hints({{"dpad",L("Navegar")},{"l1/r1",L("Página")},{"a",L("Detalhes")},{"b",L("Voltar")}})
end
function M.search(s,keys)
  R.header(s.scope_choices and L("Escopo da pesquisa") or L("Pesquisar"))
  if s.scope_choices then
    local first=math.max(1,s.scope_sel-6)
    for i=first,math.min(#s.scope_choices,first+9) do R.label(s.scope_choices[i].label,14,53+(i-first)*38,610,33,i==s.scope_sel,15) end
    G.hints({{"a",L("Selecionar")},{"b",L("Voltar")}});return
  end
  R.slash(13,54,614,49,R.white,nil,12)
  I.draw("search",27,66,R.black,1)
  R.text(s.query~="" and s.query or L("Digite o nome do jogo ou utilitário..."),63,66,544,21,R.black,nil,true)
  ribbon(L("Resultados"),13,115,280)
  ribbon(L("Teclado"),306,115,321)
  local Fav=require("core.favorites")
  for i=s.scroll+1,math.min(#s.results,s.scroll+4) do
    local p=s.results[i];local y=153+(i-s.scroll-1)*67;local fg=R.tile(13,y,280,61,s.focus=="results" and i==s.sel)
    art(p,24,y+5,37,50)
    R.text(p.name,69,y+7,208,15,fg,nil,true)
    R.text(p.category,69,y+33,208,11,fg)
  end
  if #s.results==0 then R.paragraph(s.query=="" and L("Os resultados aparecem aqui enquanto você digita.") or L("NENHUM RESULTADO"),28,218,248,110) end
  for r,row in ipairs(keys) do
    for c,k in ipairs(row) do
      -- 10 logical keys per row, same key navigation. Special labels on dedicated bottom legend.
      local x=306+(c-1)*32;local y=153+(r-1)*62
      local on=s.focus=="keys" and r==s.kr and c==s.kc
      local fg=R.tile(x,y,30,53,on)
      local short=({["ESPAÇO"]="␣",["APAGAR"]="‹",["LIMPAR"]="X",["VER"]="→"})[k] or k
      R.text(short,x+3,y+15,24,17,fg,"center",true)
    end
  end
  local k=keys[s.kr] and keys[s.kr][s.kc]
  if k then R.text(L(k),306,409,321,14,R.white,"center",true) end
  if s.focus=="keys" then G.hints({{"a",L("Digitar")},{"b",L("Apagar")},{"x",L("Limpar")},{"r1",L("Resultados")},{"l2",L("Escopo")}})
  else local cur=s.results[s.sel];G.hints({{"a",L("Detalhes")},{"select",cur and Fav.is(cur) and L("Desfavoritar") or L("Favoritar")},{"l1",L("Teclado")},{"b",L("Teclado")}}) end
end
return M
