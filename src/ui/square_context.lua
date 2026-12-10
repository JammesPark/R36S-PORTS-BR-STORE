-- Native extra area on near-square panels; no new network or disk reads.
-- All theme renderers, control hitboxes and 4:3 capture buffers stay intact.
local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local U=require("lib.util")
local Catalog=require("core.catalog")
local Downloads=require("core.downloads")
local M={}
local function selected(screen)
  if not screen then return nil end
  if screen.name=="details" then return screen.port end
  if screen.name=="store" and type(screen.items)=="table" then return screen.items[screen.sel] end
end
function M.draw(app,height)
  local y=T.H
  local h=height-y
  if h<96 then return end
  G.rect(0,y,T.W,h,T.c.bg0)
  G.rect(0,y,T.W,2,T.c.accent)
  local pad=12
  local left,right=12,332
  local width=296
  local inner=width-24
  G.panel(left,y+pad,width+12,h-pad*2,{bg=T.c.bg1})
  G.panel(right,y+pad,width,h-pad*2,{bg=T.c.bg1})
  local p=selected(app.current())
  G.text_fit(T.f.small,(p and L("Detalhes") or L("Catálogo")),left+12,y+22,inner,T.c.dim)
  local primary=p and p.name or L("Conteúdo")
  G.text_fit(T.f.h2,tostring(primary or ""),left+12,y+43,inner,T.c.text)
  local info=p and (p.short or p.category or p.version or "") or string.format(L("%d ports"),#(Catalog.ports or {}))
  local font,lines,lh=G.fit_lines(T.f.body,tostring(info),inner,h-83,true)
  for i,line in ipairs(lines) do G.text(font,line,left+12,y+78+(i-1)*lh,T.c.dim) end
  local active=Downloads.active()
  G.text_fit(T.f.small,L("Central de Downloads"),right+12,y+22,inner,T.c.dim)
  if active then
    G.text_fit(T.f.bodyb,tostring(active.name or ""),right+12,y+43,inner,T.c.text)
    local percent=Downloads.percent(active)
    local status=Downloads.LABEL[active.state] or ""
    G.text_fit(T.f.small,status..(percent and (" • "..percent.."%") or ""),right+12,y+65,inner,T.c.dim)
    if percent then G.progress(right+12,y+84,inner,6,percent/100,T.c.accent) end
  else
    G.text_fit(T.f.h2,L("Na fila")..": "..Downloads.waiting_count(),right+12,y+43,inner,T.c.text)
    G.text_fit(T.f.body,L("Espaço livre")..": "..(app.free and U.format_bytes(app.free) or "—"),right+12,y+75,inner,T.c.dim)
  end
end
return M
