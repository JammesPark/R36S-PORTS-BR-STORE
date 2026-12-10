local L=require("lib.i18n").L
local T=require("ui.theme")
local G=require("ui.gfx")
local R=require("core.resolution")
local S={fixed_text=true}
function S:enter()
  self.items=R.items();self.sel=1;self.top=1
  for i,it in ipairs(self.items) do if it.key==R.saved() then self.sel=i end end
  self.top=math.max(1,self.sel-7)
end
function S:leave() R.revert() end
function S:on_start()
  if not R.pending then App.open_downloads(true) end
end
function S:action(act)
  if R.pending then
    if act=="a" then R.keep()
    elseif act=="b" then R.revert() end
    return
  end
  if act=="b" then App.pop();return end
  if act=="up" then self.sel=math.max(1,self.sel-1)
  elseif act=="down" then self.sel=math.min(#self.items,self.sel+1)
  elseif act=="a" then
    if not R.begin(self.items[self.sel].key) then App.toast(L("Resolução incompatível ou indisponível."),"warn") end
  end
  if self.sel<self.top then self.top=self.sel end
  if self.sel>self.top+7 then self.top=self.sel-7 end
end
function S:draw()
  G.header(L("Resolução da tela"),require("core.display").label())
  G.text_fit(T.f.small,L("Tela em uso: ")..R.current_label().." • "..L("Interface: 640x480"),16,48,T.W-32,T.c.text)
  local label=R.kind=="render" and (L("Renderização: ")..R.active_key) or L("Modo de tela automático ou nativo")
  G.text_fit(T.f.small,label,16,64,T.W-32,T.c.dim)
  for i=self.top,math.min(#self.items,self.top+7) do
    local it=self.items[i]
    local y=80+(i-self.top)*42
    local selected=i==self.sel
    G.panel(14,y,T.W-28,38,{bg=selected and T.c.bg3 or T.c.bg1,border=selected and T.c.accent or T.c.line})
    G.text(T.f.bodyb,it.key=="auto" and (L("Automática").." ("..R.auto_label()..")") or it.key,26,y+9,T.c.text)
    if it.key~="auto" and not it.native then G.text(T.f.small,L("Renderização"),T.W-290,y+10,T.c.dim) end
    if it.key==R.saved() then G.text(T.f.small,L("Selecionada"),T.W-160,y+10,T.c.green) end
  end
  if R.pending then
    G.panel(52,151,T.W-104,155,{bg=T.c.bg1,border=T.c.accent,lw=2})
    G.text(T.f.h2,L("Manter esta resolução?"),52,168,T.c.text,"center",T.W-104)
    G.text_fit(T.f.body,L("A confirma. B ou o tempo limite restaura a anterior."),62,204,T.W-124,T.c.dim)
    G.text_fit(T.f.small,R.kind=="render" and (L("Renderização: ")..R.active_key) or (L("Tela em uso: ")..R.current_label()),62,235,T.W-124,T.c.text)
    G.text(T.f.bodyb,string.format(L("Voltando em %d s"),R.seconds()),52,263,T.c.accent,"center",T.W-104)
    G.hints({{"a",L("Manter")},{"b",L("Voltar à anterior")}})
  else
    G.hints({{"dpad",L("Escolher")},{"a",L("Testar")},{"b",L("Voltar")}})
  end
end
return S
