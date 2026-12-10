-- Rebel-specific auxiliary layouts. Never changes the underlying screen actions.
local R=require("ui.rebel_gfx")
local T=require("ui.theme")
local G=require("ui.gfx")
local L=require("lib.i18n").L
local I=require("ui.icons")
local M={}
function M.dialog(d,colors)
  G.rect(0,0,640,480,R.black,0,.78)
  local buttons=d.buttons or {};local n=#buttons
  local rh=d.list and math.max(32,math.min(46,math.floor(260/math.max(1,n))-5)) or 40
  local bh=d.list and n*(rh+5) or rh
  local w=550
  local font,lines,lh=G.fit_lines(T.f.body,d.body or "",w-55,math.max(20,430-bh-84),true)
  local h=math.min(444,72+#lines*lh+bh+12)
  local x,y=(640-w)/2,(480-h)/2
  local kc=colors[d.kind or "info"] or R.white
  R.slash(x+6,y+5,w,h,R.black,nil,14)
  R.slash(x,y,w,h,R.dark,kc,14,2)
  R.slash(x+4,y+4,w-8,42,R.red,nil,11)
  R.text(d.title or "",x+24,y+13,w-48,22,R.white,nil,true)
  G.clip(x+18,y+52,w-36,h-bh-64)
  for i,l in ipairs(lines) do G.text(font,l,x+25,y+53+(i-1)*lh,R.white) end
  G.unclip()
  local by=y+h-bh-9
  for i,b in ipairs(buttons) do
    local bw=d.list and w-44 or (w-44-(n-1)*7)/math.max(1,n)
    local bx=d.list and x+22 or x+22+(i-1)*(bw+7)
    local yy=d.list and by+(i-1)*(rh+5) or by
    local fg=R.tile(bx,yy,bw,rh,i==d.sel)
    R.text(b.label,bx+12,yy+(b.sub and 3 or math.floor((rh-16)/2)),bw-24,15,fg,d.list and nil or "center",true)
    if b.sub then R.text(b.sub,bx+12,yy+rh-16,bw-24,11,fg) end
  end
end
function M.infolist(s,rh)
  R.header(s.p.title or "",s.p.sub and (type(s.p.sub)=="function" and s.p.sub(s) or s.p.sub) or nil)
  if s.loading or #s.items==0 then
    R.slash(13,54,614,380,R.dark,R.gray,10)
    R.text(s.loading or s.p.empty or L("Nada para mostrar."),30,216,580,18,R.white,"center",true)
    if s.loading then G.progress_busy(135,254,370,9,App.t,R.red) end
  else
    local vis=s:visible()
    for i=s.scroll+1,math.min(#s.items,s.scroll+vis) do
      local it=s.items[i];local y=50+(i-s.scroll-1)*rh
      local fg=R.tile(13,y,614,rh-4,i==s.sel)
      R.text(string.format("%02d",i),26,y+8,40,16,fg,nil,true)
      local label=(it.tag and (it.tag.." · ") or "")..(it.text or "")
      R.text(label,74,y+5,536,16,fg,nil,true)
      if it.sub then R.text(it.sub,74,y+rh-23,536,12,fg) end
    end
  end
  local h={{"dpad",L("Navegar")}}
  local cur=s.items[s.sel]
  if cur and cur.detail and not s.loading then h[#h+1]={"a",L("Detalhes")} end
  for _,k in ipairs(s.p.keys or {}) do if not s.loading and (not k.enabled or k.enabled(s)) then h[#h+1]={k.key,k.label} end end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.textview(s)
  local sub=s.p.files and (s.idx.."/"..#s.p.files.." · "..tostring(s.fname or "")) or s.p.sub
  R.header(s.p.title or L("Leitor"),sub)
  R.slash(14,50,612,392,R.white,nil,7)
  if not s.raw then R.text(s.p.empty or L("Não foi possível abrir o arquivo."),30,213,580,17,R.black,"center");G.hints({{"b",L("Voltar")}});return end
  G.clip(24,56,587,380)
  for i=s.top+1,math.min(#s.lines,s.top+s.vis) do
    G.text(s.font,s.lines[i],26,58+(i-s.top-1)*s.lh,R.black)
  end
  G.unclip()
  if #s.lines>s.vis then G.rect(615,56+342*s.top/math.max(1,#s.lines-s.vis),4,35,R.red) end
  local h={{"dpad",L("Rolar")},{"l1",L("Página")}}
  if s.p.files and #s.p.files>1 then h[#h+1]={"dpad",L("Esquerda/direita: outro arquivo")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
function M.updmgr(s,items,desc,value,Manager,Backup,Clock,C)
  R.header(L("Atualizações"),C.VERSION)
  for i,it in ipairs(items) do
    local y=54+(i-1)*72;local fg=R.tile(13,y,245,65,i==s.sel)
    I.draw("update",28,y+18,fg,1.2)
    R.text(it.label,65,y+10,177,16,fg,nil,true)
    R.text(value(s,it.id) or "",65,y+35,177,13,fg)
  end
  local it=items[s.sel]
  R.slash(271,54,356,379,R.dark,R.gray,10)
  R.slash(282,66,334,45,R.red,nil,11);R.text(it.label,296,75,306,22,R.white,nil,true)
  R.paragraph(desc[it.id],288,122,321,101)
  local rows={{L("Instalada"),select(2,Manager.disk_version())},{L("Pasta update"),"r36sportsbrstore/update"},
    {L("Formatos"),s.fmt_ok and (s.fmt_ok~="" and s.fmt_ok or L("nenhum")) or L("Verificando...")},{L("Backups"),#s.backups.." / "..Backup.KEEP}}
  if s.fmt_no and s.fmt_no~="" then rows[#rows+1]={L("Indisponíveis"),s.fmt_no} end
  if s.hist[1] then rows[#rows+1]={L("Última"),(s.hist[1].to or "?").." · "..Clock.datetime(s.hist[1].time,true)} end
  for i,row in ipairs(rows) do
    local y=229+(i-1)*24
    R.text(row[1],288,y,98,12,R.gray,true);R.text(row[2],391,y,218,12,R.white)
  end
  if not Manager.layout_ok() then R.paragraph(L("Atualizações bloqueadas: a pasta do hub não está em ports/r36sportsbrstore."),288,388,321,39,T.c.red)
  elseif Manager.restart_needed then R.text(L("Reiniciar o app"),288,401,321,14,T.c.yellow,nil,true) end
  local h={{"dpad",L("Navegar")},{"a",L("Abrir")}}
  if Manager.restart_needed then h[#h+1]={"x",L("Reiniciar o app")} end
  h[#h+1]={"b",L("Voltar")};G.hints(h)
end
return M
