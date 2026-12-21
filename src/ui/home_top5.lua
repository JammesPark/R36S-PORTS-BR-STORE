-- Theme-neutral ranking data/geometry. Rendering takes the active theme palette.
-- Only the read-only ranking client from exp.98 is used; never sends events.
local M={}
function M.geometry(x,y,w,h,horizontal)
  local out={}
  local top=y+30
  local bottom=y+h-22
  local gap=4
  if horizontal then
    local cw=math.floor((w-20-gap*4)/5)
    local ch=bottom-top
    if cw<20 or ch<30 then return out end
    for i=1,5 do out[i]={x=x+10+(i-1)*(cw+gap),y=top,w=cw,h=ch} end
  else
    local rh=math.floor((bottom-top-gap*4)/5)
    if w<90 or rh<18 then return out end
    for i=1,5 do out[i]={x=x+10,y=top+(i-1)*(rh+gap),w=w-20,h=rh} end
  end
  return out
end
function M.draw(x,y,w,h,opts)
  opts=opts or {}
  local G=require("ui.gfx")
  local T=require("ui.theme")
  local L=require("lib.i18n").L
  local Covers=require("core.covers")
  local Ranking=require("core.ranking")
  local list=Ranking.get()
  local cells=M.geometry(x,y,w,h,opts.horizontal)
  if #cells~=5 then return false end
  local function draw()
    if opts.panel~=false then G.panel(x,y,w,h,{bg=T.c.bg1}) end
    G.text_fit(T.f.bodyb,L("TOP 5 DOWNLOADS"),x+10,y+6,w-20,T.c.accent)
    if #list==0 then
      G.text_fit(T.f.small,L(Ranking.valid and "SEM DOWNLOADS REGISTRADOS" or Ranking.status_key()),x+10,y+math.floor(h/2)-7,w-20,T.c.dim)
    else
      for i=1,math.min(5,#list) do
        local r,p,c=list[i],list[i].port,cells[i]
        G.rect(c.x,c.y,c.w,c.h,T.c.bg2,5)
        if opts.horizontal then
          local ch=c.h-17
          local cw=math.min(c.w-6,math.floor(ch*.75))
          G.cover_fit(Covers.get(p),p,c.x+math.floor((c.w-cw)/2),c.y+2,cw,ch,Covers.is_loading(p),App.t)
          G.rect(c.x+2,c.y+2,18,14,T.c.bg0,3)
          G.text_fit(T.f.small,tostring(i),c.x+5,c.y+2,13,T.c.yellow)
          G.text_fit(T.text_font("small",10),tostring(r.downloads),c.x+3,c.y+c.h-15,c.w-6,T.c.text)
        else
          local ch=c.h-4
          local cw=math.min(29,math.floor(ch*.72))
          G.text_fit(T.f.bodyb,tostring(i),c.x+5,c.y+math.max(0,(c.h-15)/2),16,i==1 and T.c.yellow or T.c.accent)
          G.cover_fit(Covers.get(p),p,c.x+23,c.y+2,cw,ch,Covers.is_loading(p),App.t)
          local tx=c.x+cw+30
          if c.h>=35 then
            G.text_fit(T.f.bodyb,p.name,tx,c.y+2,c.x+c.w-tx-5,T.c.text)
            G.text_fit(T.f.small,tostring(r.downloads).." "..L("downloads"),tx,c.y+19,c.x+c.w-tx-5,T.c.dim)
          else
            local count=tostring(r.downloads).."↓"
            local countw=T.f.small:getWidth(count)+6
            G.text_fit(T.f.small,p.name,tx,c.y+2,c.x+c.w-tx-countw,T.c.text)
            G.text_fit(T.f.small,count,c.x+c.w-countw,c.y+2,countw-3,T.c.dim)
          end
        end
      end
    end
    G.text_fit(T.f.small,L(Ranking.status_key()),x+10,y+h-18,w-20,T.c.dim)
  end
  T.with_base_fonts(draw)
  return true
end
return M
