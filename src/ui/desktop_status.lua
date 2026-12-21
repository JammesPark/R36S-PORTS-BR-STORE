-- Fixed center line for desktop trays, including unavailable and 100% readings.
local G,T=require("ui.gfx"),require("ui.theme")
local Clock=require("core.clock")
local M={}
local white={1,1,1,1}
function M.draw(S,cy,date)
  local _,_,offline=S.wifi_state()
  local b=require("core.battery").get()
  local f=T.text_font("small",12)
  local g=love.graphics
  g.push("all")
  S.wifi_icon(480,cy-8,white,offline)
  g.setColor(white)
  g.setLineWidth(1)
  g.rectangle("line",506.5,cy-5.5,20,11,2)
  g.rectangle("fill",528,cy-2,2,5)
  if b.ok then
    if b.charging then g.setColor(.58,1,.6,1) end
    g.rectangle("fill",509,cy-3,15*math.min(1,math.max(0,b.pct/100)),6)
  end
  local y=cy-math.floor(f:getHeight()/2)
  G.text(f,b.ok and b.pct.."%" or "--",533,y,white,"center",36)
  G.text(f,Clock.time(),570,date and y-7 or y,white,"center",58)
  if date then G.text(T.text_font("small",10),Clock.date(nil,true),568,cy+1,white,"center",62) end
  g.pop()
end
return M
