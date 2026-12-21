-- Sidebar: three gadgets per page, persisted per gadget in settings.txt.
local T=require("ui.theme")
local G=require("ui.gfx")
local X=require("ui.vista_skin")
local Prefs=require("core.prefs")
local Metrics=require("core.vista_metrics")
local I=require("lib.i18n")
local L=I.L
local lg=love.graphics
local M={}
M.IDS={"clock","calendar","battery","cpu","ram","temp","storage","network","downloads"}
M.LABELS={clock="Relógio",calendar="Calendário",battery="Bateria",cpu="CPU",ram="RAM",temp="Temperatura",storage="Armazenamento",network="Rede",downloads="Downloads"}
local h=X.hex
local white=h("#E6F5ED")
function M.enabled(id)return Prefs.get("vista_gadget_"..id)~="0"end
function M.set(id,v)Prefs.set("vista_gadget_"..id,v and "1" or "0")end
function M.active()
 local out={}
 if Prefs.get("vista_sidebar")=="0" then return out end
 for _,id in ipairs(M.IDS)do if M.enabled(id)then out[#out+1]=id end end
 return out
end
function M.pages()return math.max(1,math.ceil(#M.active()/3))end
function M.shift(s,d)s.vista_page=((s.vista_page or 1)-1+d)%M.pages()+1 end
local function label(s,x,y,w,c,f)
 local font,lines,lh=G.fit_lines(f or T.f.small,tostring(s or ""),w-4,15,true)
 G.text(font,lines[1] or "",x+2,y,c or white,"center",w-4)
end
local function card(x,y,w,hh,title)
 X.rect(x+2,y+3,w,hh,{0,0,0,.35},8)
 X.grad(x,y,w,hh,h("#29434A"),h("#10272C"));X.edge(x,y,w,hh,h("#789C96"),8)
 label(L(title),x+3,y+7,w-6,white,T.f.bodyb)
end
local function gauge(x,y,w,hh,value,col)
 local cx,cy=x+w/2,y+51
 lg.setLineWidth(5);lg.setColor(h("#4A625F"));lg.circle("line",cx,cy,24,40)
 if value then lg.setColor(col or h("#95D948"));lg.arc("line","open",cx,cy,24,-math.pi/2,-math.pi/2+math.max(.001,math.min(100,value))/100*2*math.pi,40)end
 lg.setLineWidth(1);label(value and string.format("%.0f%%",value) or "--",x,cy-8,w,white,T.f.bodyb)
end
local months={
 ["pt-BR"]={"JANEIRO","FEVEREIRO","MARÇO","ABRIL","MAIO","JUNHO","JULHO","AGOSTO","SETEMBRO","OUTUBRO","NOVEMBRO","DEZEMBRO"},
 en={"JANUARY","FEBRUARY","MARCH","APRIL","MAY","JUNE","JULY","AUGUST","SEPTEMBER","OCTOBER","NOVEMBER","DECEMBER"},
 es={"ENERO","FEBRERO","MARZO","ABRIL","MAYO","JUNIO","JULIO","AGOSTO","SEPTIEMBRE","OCTUBRE","NOVIEMBRE","DICIEMBRE"},
 ru={"ЯНВАРЬ","ФЕВРАЛЬ","МАРТ","АПРЕЛЬ","МАЙ","ИЮНЬ","ИЮЛЬ","АВГУСТ","СЕНТЯБРЬ","ОКТЯБРЬ","НОЯБРЬ","ДЕКАБРЬ"}}
local weekdays={
 ["pt-BR"]={"domingo","segunda-feira","terça-feira","quarta-feira","quinta-feira","sexta-feira","sábado"},
 en={"Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"},
 es={"domingo","lunes","martes","miércoles","jueves","viernes","sábado"},
 ru={"воскресенье","понедельник","вторник","среда","четверг","пятница","суббота"}}
local function clock(x,y,w,hh)
 local p=require("core.clock").parts();local cx,cy=x+w/2,y+hh/2;local r=46
 lg.setColor(0,0,0,.4);lg.circle("fill",cx+2,cy+3,r+1,48)
 lg.setColor(h("#CDD6D3"));lg.circle("fill",cx,cy,r,48)
 lg.setColor(h("#222B2D"));lg.circle("fill",cx,cy,r-2,48)
 for k=0,9 do lg.setColor(.74+k*.025,.78+k*.021,.77+k*.022);lg.circle("fill",cx,cy,r-7-k*3,48)end
 for i=0,59 do if i%5==0 then local a=i*math.pi/30;lg.setLineWidth(i%15==0 and 2.5 or 1);lg.setColor(h("#384C4C"));lg.line(cx+math.sin(a)*(r-10),cy-math.cos(a)*(r-10),cx+math.sin(a)*(r-16),cy-math.cos(a)*(r-16))end end
 local function hand(a,len,sw,col)lg.setLineWidth(sw);lg.setColor(col);lg.line(cx,cy,cx+len*math.sin(a),cy-len*math.cos(a))end
 hand((p.hour+p.min/60)*math.pi/6,24,4,h("#202525"));hand((p.min+p.sec/60)*math.pi/30,34,3,h("#202525"));hand(p.sec*math.pi/30,39,1,h("#C42425"))
 lg.setColor(h("#353E3C"));lg.circle("fill",cx,cy,3,16);lg.setLineWidth(1)
end
local function calendar(x,y,w,hh)
 local p=require("core.clock").parts();local lang=I.lang or "pt-BR"
 X.grad(x,y,w,hh,h("#F5F9F5"),h("#CDDCD8"));X.edge(x,y,w,hh,h("#B8CFC6"),6)
 X.grad(x+1,y+1,w-2,21,h("#B76354"),h("#833229"))
 label((months[lang] or months["pt-BR"])[p.month],x+2,y+4,w-4,white,T.f.bodyb)
 label(p.day,x,y+27,w,h("#24383A"),T.f.pix32 or T.f.h1)
 label((weekdays[lang] or weekdays["pt-BR"])[p.wday],x+2,y+hh-20,w-4,h("#24383A"))
end
local function draw_one(id,x,y,w,hh)
 if id=="clock" then return clock(x,y,w,hh)elseif id=="calendar" then return calendar(x,y,w,hh)end
 card(x,y,w,hh,M.LABELS[id])
 local v=Metrics.get(id)
 local missing=L("INDISPONÍVEL")
 if id=="battery"then
  gauge(x,y,w,hh,v and v.ok and v.pct or nil)
  label(v and v.ok and (v.charging and L("Carregando") or L("Bateria")) or missing,x+2,y+hh-17,w-4)
 elseif id=="cpu"or id=="ram"then
  gauge(x,y,w,hh,id=="ram" and v and v.pct or (id=="cpu" and v or nil),h("#91D95C"))
  local sub=v and (id=="ram" and require("lib.util").format_bytes(v.used) or L("CPU"))or missing
  label(sub,x+2,y+hh-17,w-4)
 elseif id=="temp"then label(v and string.format("%.1f °C",v) or "--",x,y+36,w,white,T.f.pix16);label(v and L("CPU")or missing,x+2,y+hh-17,w-4)
 elseif id=="storage"then
  for i,k in ipairs({"sd1","sd2"})do label(k:upper(),x,y+25+(i-1)*32,w);label(v and v[k] and require("lib.util").format_bytes(v[k]) or "--",x,y+39+(i-1)*32,w,white,T.f.small)end
 elseif id=="network"then
  label(v and v.iface or "--",x,y+29,w)
  label(v and v.dbm and string.format("%.0f dBm",v.dbm)or "--",x,y+48,w,white,T.f.bodyb)
  label(v and v.known and (v.connected and L("Conectado") or L("Desconectado"))or missing,x+2,y+hh-17,w-4)
 elseif id=="downloads"then
  if v and v.active then
   gauge(x,y,w,hh,v.pct)
   local speed=v.speed and (require("lib.util").format_bytes(v.speed).."/s") or "—"
   label(speed,x+2,y+hh-17,w-4)
  else label(v and L("Na fila") or missing,x,y+35,w);label(v and tostring(v.waiting) or "--",x,y+57,w,white,T.f.pix16)end
 end
end
function M.draw(s)
 local ids=M.active();if #ids==0 then return end
 local pages=math.ceil(#ids/3);s.vista_page=math.max(1,math.min(pages,s.vista_page or 1))
 local first=(s.vista_page-1)*3+1
 for i=first,math.min(first+2,#ids)do draw_one(ids[i],527,10+(i-first)*107,105,101)end
 if pages>1 then label("L3 / R3   "..s.vista_page.."/"..pages,525,335,110,white)end
end
function M.rows()
 local rows={{kind="toggle",label=L("Barra lateral do Aurora"),desc=L("Exibir ou ocultar os gadgets do Aurora Edition."),get=function()return Prefs.get("vista_sidebar")~="0"end,set=function(v)Prefs.set("vista_sidebar",v and "1"or"0")end}}
 for _,id in ipairs(M.IDS)do local key=id
  rows[#rows+1]={kind="toggle",label=L(M.LABELS[key]),desc=L("Exibir ou ocultar este gadget."),get=function()return M.enabled(key)end,set=function(v)M.set(key,v)end}
 end
 return rows
end
return M
