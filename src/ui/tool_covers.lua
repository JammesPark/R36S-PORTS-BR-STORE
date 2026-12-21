-- Local, original per-tool illustrations; cached by language/name.
local M={}
local cache,order={},{}
local function touch(key)
 for i,k in ipairs(order) do if k==key then table.remove(order,i);break end end
 order[#order+1]=key
 while #order>12 do local old=table.remove(order,1);local c=cache[old];if c and c.release then c:release() end;cache[old]=nil end
end
function M.clear()
 for _,c in pairs(cache) do if c.release then c:release() end end
 cache,order={},{}
end
M.reset_display=M.clear
local palettes={
 hub_tool_sd={{.09,.24,.30},{.13,.73,.77},"sd"},
 hub_tool_sdcheck={{.17,.25,.13},{.64,.87,.23},"check"},
 hub_tool_integrity={{.17,.17,.32},{.57,.59,.98},"integrity"},
 hub_tool_net={{.06,.20,.39},{.32,.77,1},"network"},
 hub_tool_analog={{.28,.12,.21},{1,.49,.64},"controller"},
 _pendports={{.22,.18,.08},{.96,.77,.27},"box"},
}
local function rgb(lg,c,a)lg.setColor(c[1],c[2],c[3],a or 1)end
function M.get(p)
 if not p or not p.builtin or not love.graphics.newCanvas then return nil end
 local lg=love.graphics;local name=require("lib.i18n").tr(p.name or "");local key=tostring(p.id)..":"..name
 if cache[key] then touch(key);return cache[key]end
 local q=palettes[p.id] or {{.12,.22,.19},{.65,.88,.40},"box"};local bg,fg,k=q[1],q[2],q[3]
 local canvas=lg.newCanvas(180,248);local old=lg.getCanvas()
 lg.push("all");lg.setCanvas(canvas);lg.origin();lg.setScissor();lg.clear(bg[1],bg[2],bg[3],1)
 for y=0,248,12 do rgb(lg,fg,.06);lg.line(0,y,180,y)end
 for i=0,5 do rgb(lg,fg,.05+i*.008);lg.circle("line",90,104,64-i*8)end
 rgb(lg,fg);lg.rectangle("fill",0,0,180,6);lg.rectangle("fill",0,242,180,6)
 lg.setLineWidth(5)
 if k=="sd" or k=="check" then
  lg.polygon("line",53,49,109,49,129,69,129,151,53,151)
  for x=65,112,15 do lg.rectangle("fill",x,60,7,21)end
  if k=="check" then lg.line(70,115,84,129,110,100)
  else for i,h in ipairs({18,34,48})do lg.rectangle("fill",65+(i-1)*16,137-h,9,h)end end
 elseif k=="integrity" then
  lg.polygon("line",90,46,131,64,127,120,90,154,53,120,49,64);lg.line(68,99,84,115,112,79)
 elseif k=="network" then
  for i=1,3 do lg.arc("line","open",90,122,20*i,3.6,5.82)end
  lg.circle("fill",90,122,7)
  for _,x in ipairs({49,90,131})do lg.rectangle("line",x-10,148,20,14)end
  lg.line(49,148,49,139,131,139,131,148);lg.line(90,129,90,148)
 elseif k=="controller" then
  lg.rectangle("line",38,67,104,63,20,20);lg.line(49,99,74,99);lg.line(61,86,61,112)
  for _,a in ipairs({{115,85},{126,99},{115,113},{104,99}})do lg.circle("fill",a[1],a[2],4)end
  lg.circle("line",78,120,8);lg.circle("line",101,120,8)
 else lg.rectangle("line",48,65,84,80);lg.line(48,88,132,88);lg.line(90,65,90,145)end
 rgb(lg,fg);lg.setLineWidth(1);lg.rectangle("line",11,12,158,224)
 local T=require("ui.theme");local font=T.text_font("bodyb",16)
 lg.setFont(font);lg.setColor(1,1,1,1);lg.printf(name,12,174,156,"center")
 lg.setFont(T.text_font("bodyb",10));rgb(lg,fg);lg.printf("R36S PORTS STORE",12,222,156,"center")
 if old then lg.setCanvas(old)else lg.setCanvas()end;lg.pop()
 cache[key]=canvas;touch(key);return canvas
end
return M
