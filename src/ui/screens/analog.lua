-- LagdoLira / R36S Analog Tester. Integração LÖVE da PORTS STORE.
local M=require("core.analog")
local clicks=require("core.stick_clicks")
local C=require("config")
local I=require("lib.i18n")
local L=I.L
local now=love.timer.getTime
local S={no_shot=true}
local aliases={up="U",down="D",left="L",right="R",shot="FN",l3="L3",r3="R3"}
local function bind(self,j)
  self.pad=j
  self.mapping={}
  for i,id in ipairs(M.axes) do
    if j:getGamepadMapping(id)=="axis" then self.mapping[i]=id end
  end
  print("[teste] SDL "..j:getID().." eixos="..table.concat({
    self.mapping[1] or "-",self.mapping[2] or "-",self.mapping[3] or "-",self.mapping[4] or "-"},","))
end
function S:enter()
  self.page,self.choice,self.start="splash",1,now()
  self.m,self.down,self.images,self.sources=M.new(),{},{},{}
  self.font=love.graphics.newFont(15)
  self.cyr=love.graphics.newFont("assets/fonts/Inter-Regular-Cyrillic.otf",15)
  self.font:setFallbacks(self.cyr)
  clicks.reset()
  local pads=love.joystick.getJoysticks()
  if #pads==1 and pads[1]:isGamepad() then bind(self,pads[1]) end
end
function S:interrupt(j)
  if j and self.pad~=j then return end
  self.down,self.pending,self.pad,self.m,self.sources={},nil,nil,M.new(),{}
  self.saved,self.linux=false,nil
  self.page,self.message="menu","Teste interrompido • repita as medições"
end
function S:leave()
  self.font:release()
  self.cyr:release()
  for _,img in pairs(self.images) do img:release() end
  clicks.reset()
  App.current().native=self.saved and "Relatório salvo" or self.message or "Sem novo relatório"
end
function S:save(t)
  local m=self.m
  self.saved=false
  if not self.measured then self.message="Sem novas medições";return end
  local path=C.APP_DIR.."/conf/relatorio_controles.txt"
  local tmp=path..".native.tmp"
  local src={}
  for _,id in ipairs({"SDL","raw","tecla","evdev"}) do if self.sources[id] then src[#src+1]=id end end
  local report=m:report(t,(self.pad and "controle "..self.pad:getID().." " or "")..table.concat(src,"+"))
  local f=io.open(tmp,"wb")
  if f then
    local ok=f:write(report)
    if f:close() and ok and os.rename(tmp,path) then self.saved=true end
    if not self.saved then os.remove(tmp) end
  end
  self.message=self.saved and "Relatório salvo" or "Falha ao salvar relatório"
end
function S:nav(k)
  if self.page=="splash" then self.page="menu";return end
  if self.page~="menu" then return end
  if k=="U" or k=="D" then self.choice=(self.choice+(k=="U" and 1 or 0))%3+1
  elseif k=="A" then
    if self.choice==3 then App.pop();return end
    self.page=self.choice==1 and "analog" or "buttons"
    self.measured,self.message=false,nil
  end
end
function S:event(j,kind,value,on,act)
  local t=now()
  if j and j~=self.pad then
    if self.pad or not on or not j:isGamepad() then return end
    bind(self,j)
  end
  if kind=="raw" then
    act=clicks.resolve(j,value)
    if not act or act=="reserved" or act=="blocked" then return end
    local kindMapped,idx=j:getGamepadMapping(({l3="leftstick",r3="rightstick",shot="guide"})[act])
    if kindMapped=="button" and idx==value then return end
  elseif kind=="SDL" then
    act=clicks.sdl_action(j,value) or act
  elseif kind=="tecla" then act=clicks.key_action(value) or act end
  if not act or act=="blocked" or act=="reserved" then return end
  local k=aliases[act] or act:upper()
  local d=self.down
  if not self.m.buttons[k] or (d[k]~=nil)==on then return end
  if on then d[k]=t;self.last=k else d[k]=nil end
  if self.page=="analog" or self.page=="buttons" then
    if j or not self.pad then
      if self.m:edge(k,on,t) then self.measured=true;self.sources[kind]=true end
    end
    if on and self.page=="analog" then
      if k=="A" and not self.m.rest then self.m:start(t) end
      if k=="B" then self.m:reset(t) end
    end
    return
  end
  if not on then
    if k=="START" and self.pending and not d.SELECT then self.pending=nil;self:nav("A") end
    return
  end
  if d.SELECT or (d.L1 and d.R1) then self.pending=nil;return end
  if k=="START" and self.page=="menu" then self.pending=true
  elseif not d.START or self.page=="splash" then self:nav(k) end
end
function S:update()
  local t,d,m=now(),self.down,self.m
  if self.page=="splash" and t-self.start>=20 then self.page="menu" end
  local function held(a,b,seconds) return d[a] and d[b] and t-math.max(d[a],d[b])>=seconds end
  local exit=held("B","B",3) and not (d.SELECT or d.START or d.L1 or d.R1)
  if held("START","SELECT",.3) or held("L1","R1",1) or exit then
    if self.page=="analog" or self.page=="buttons" then
      self:save(t)
      for _,b in pairs(m.buttons) do b.down,b.up=nil,nil end
      m.rest=nil
    end
    if exit then App.pop();return end
    self.page,self.pending="menu",nil
    return
  end
  local j=self.pad
  if not j or not j:isConnected() then return end
  if self.page=="menu" and self.mapping[2] then
    local y=j:getGamepadAxis("lefty")
    if math.abs(y)<.3 then self.latch=false
    elseif math.abs(y)>.6 and not self.latch and not d.SELECT then
      self.latch=true;self:nav(y<0 and "U" or "D")
    end
  elseif self.page=="analog" or self.page=="buttons" then
    for i,id in pairs(self.mapping) do
      m:sample(i,j:getGamepadAxis(id),t)
      self.measured,self.sources.SDL=true,true
    end
    for id,act in pairs({triggerleft="l2",triggerright="r2"}) do
      if j:getGamepadMapping(id) then self:event(j,"SDL",id,j:getGamepadAxis(id)>.5,act) end
    end
    local dev=require("core.rockpad").partner(j)
    local heldLinux={}
    local reader=require("core.rockpad")
    if clicks.elec then
      for _,node in pairs(reader.devices) do
        if not node.ambiguous and not node.gone and node.held[0x1d0] then heldLinux.shot=true end
      end
    end
    if dev then
      for code,on in pairs(dev.held) do
        local act=clicks.resolve(dev,code)
        local id=({l3="leftstick",r3="rightstick",shot="guide",leftshoulder="leftshoulder",rightshoulder="rightshoulder"})[act]
        if on and id and not j:getGamepadMapping(id) then
          heldLinux[({leftshoulder="l1",rightshoulder="r1"})[act] or act]=true
        end
      end
    end
    for act in pairs(self.linux or {}) do
      if not heldLinux[act] then self:event(j,"evdev",act,false,act) end
    end
    for act in pairs(heldLinux) do self:event(j,"evdev",act,true,act) end
    self.linux=heldLinux
    m:tick(t)
  end
end

local white,green,orange,red={.94,.95,1},{.24,.84,.42},{1,.62,.2},{1,.35,.35}
local function pct(n) return n and ("%.0f%%"):format(n*100) or "--" end
function S:draw()
  local g,m,t=love.graphics,self.m,now()
  g.push("all")
  g.setFont(self.font)
  local function image(id,x,y,center)
    local img=self.images[id]
    if not img then img=g.newImage("tester/"..id..".png");self.images[id]=img end
    g.setColor(1,1,1)
    g.draw(img,x-(center and img:getWidth()/2 or 0),y-(center and img:getHeight()/2 or 0))
  end
  local function label(s,x,y,col,w)
    s=I.tr(s)
    g.setColor(col or white)
    local width=self.font:getWidth(s)
    local scale=math.min(1,(w or 600)/math.max(1,width))
    g.print(s,math.floor(x-width*scale/2),y-9,0,scale,1)
  end
  local translated=I.lang~="pt-BR"
  if translated and self.page=="splash" then
    -- Same controls and credit, but text is drawn with a Cyrillic-capable font.
    g.setColor(.07,.09,.13);g.rectangle("fill",0,0,640,480)
    label("R36S Analog Tester",320,30,green)
    g.setColor(green);g.line(20,46,620,46)
    local function paragraph(key,y)
      g.setColor(white);g.printf(L(key),36,y,568,"left")
    end
    paragraph("Ferramenta para testar e diagnosticar os analógicos e botões do R36S.",84)
    paragraph("Verifique deriva, falhas de leitura, alcance, zonas mortas e diferenças entre os analógicos.",170)
    label("Desenvolvido por LagdoLira",320,370,orange)
    label("Pressione qualquer botão para continuar",320,462,green)
    g.pop();return
  end
  local background=self.page=="menu" and "menu"..self.choice or self.page
  image(background..(translated and "_localized" or ""),0,0)
  if translated and self.page=="menu" then
    label("R36S Analog Tester",320,48,green)
    label("Menu principal",320,84)
    for i,key in ipairs({"Testar analógicos","Testar botões","Sair (Exit)"}) do
      label(key,320,155+(i-1)*70,white,412)
    end
    label("Direcional ou analógico: navegar • A ou START: confirmar",320,372,white,608)
    label("Selecione Sair para voltar à loja",320,402)
    label("Desenvolvido por LagdoLira",320,462,orange)
  elseif translated and self.page=="analog" then
    label("Teste dos analógicos",320,22)
    label("Analógico esquerdo",110,58,white,198)
    label("Analógico direito",530,58,white,198)
    label("Teste de repouso",320,62,white,226)
    label("Pressione A para iniciar",320,88,white,226)
    label("Solte os analógicos durante 5 s",320,120,white,226)
    label("Alcance médio",320,164)
    for i,key in ipairs({"Eixo","Atual","Mín","Máx","Zona morta","Estado"}) do
      label(key,({66,158,242,326,418,546})[i],279,white,({94,78,78,78,94,146})[i])
    end
    label("A: teste de repouso • B: zerar medições",320,452,white,608)
    label("START + SELECT (ou L1 + R1 por 1 s): menu",320,469,white,608)
  elseif translated and self.page=="buttons" then
    label("Teste dos botões",132,22,white,240)
    g.setColor(.07,.09,.13);g.rectangle("fill",0,438,640,42)
    for i,item in ipairs({{"Pendente",orange},{"Testado OK",green},{"Chatter",{1,.84,.27}},{"Preso",red}}) do
      local x=80+(i-1)*160
      g.setColor(item[2]);g.circle("fill",x-66,448,4)
      label(item[1],x,448,white,126)
    end
    label("START + SELECT (ou L1 + R1 por 1 s): menu",320,468,white,608)
  end
  if self.page=="menu" then
    label(self.message or string.format(L("Controles detectados: %d • Último botão: %s"),#love.joystick.getJoysticks(),self.last or "-"),320,438)
  elseif self.page=="buttons" or self.page=="analog" then
    local analog=self.page=="analog"
    if analog then
      local rest,bad=0,false
      for i,key in ipairs(M.labels) do
        local a=m.data[i]
        if a and a.mean then rest=rest+1;bad=bad or math.abs(a.mean)>.1 or a.jitter>.06 end
        local st=M.status(a)
        local y=313+(i-1)*33
        label(key,66,y)
        for n,id in ipairs({"v","lo","hi","dead"}) do label(pct(a and a[id]),({158,242,326,418})[n],y) end
        label(st,546,y,st=="OK" and green or orange,146)
      end
      if m.rest or rest>0 then
        g.setColor(.11,.13,.18);g.rectangle("fill",207,74,226,62)
        if m.rest then
          label("Solte os analógicos!",320,86,orange)
          g.rectangle("fill",216,102,208*(t-m.rest)/5,8,4)
          label(string.format(L("Medindo... %d s"),math.ceil(5-t+m.rest)),320,125)
        else
          label(rest<4 and "Dados incompletos" or bad and "Há problema!" or "Repouso OK",320,88,(rest<4 or bad) and orange or green)
          label("A para repetir",320,118)
        end
      end
      local _,_,l=M.cover(m.circle[1])
      local _,_,r=M.cover(m.circle[2])
      label(string.format(L("Esq %s    Dir %s"),pct(l),pct(r)),320,188)
      if l and r then label(string.format(L("Diferença %s"),pct(math.abs(l-r))),320,214,math.abs(l-r)>.1 and orange or green) end
    else
      local failed,left,held=0,0,{}
      local coords=require("tester.coords")
      for _,k in ipairs(M.keys) do
        local b=m.buttons[k]
        local st=M.button(b,t)
        if st=="NÃO TESTADO" then left=left+1 elseif st~="OK" then failed=failed+1 end
        if b.down then held[#held+1]=k end
        local style=st=="PRESO" and "stuck" or b.down and "press" or b.chat>0 and "chat" or b.press>0 and "ok" or "pend"
        image(k..style,coords[k][1],coords[k][2])
      end
      label(string.format(L("Falhas: %d"),failed),422,22,failed>0 and red or green,132)
      label(string.format(L("Pendentes: %d"),left),558,22,left>0 and orange or green,132)
      label(#held>0 and table.concat(held," + ") or "Aperte os botões do console",320,428)
    end
    for i=1,2 do
      local a,b=m.data[2*i-1],m.data[2*i]
      local cx=110+(i-1)*420
      if a and b then
        local x,y=a.v,b.v
        local r=math.max(1,math.sqrt(x*x+y*y))
        if analog then
          for n,v in pairs(m.circle[i]) do
            local ang=-math.pi+(n+.5)*math.pi/8
            if v>.55 then g.setColor(green);g.circle("fill",cx+77*math.cos(ang),152+77*math.sin(ang),3) end
          end
          image("cap"..(i-1),cx+33*x/r,152+33*y/r,true)
          label("X "..pct(x).."     Y "..pct(y),cx,247)
        else
          g.setColor(math.abs(x)+math.abs(y)>.1 and green or white)
          g.circle("fill",207+(i-1)*288+17*x/r,338+17*y/r,5)
        end
      elseif analog then label("Sem dados",cx,152,orange) end
    end
  end
  g.pop()
end
return S
