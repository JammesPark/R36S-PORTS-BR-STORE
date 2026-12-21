-- R36S Analog Tester, LagdoLira. Adaptação Lua/LÖVE da equipe PORTS STORE.
-- Inputs are signed normalized SDL values. Time is monotonic seconds.
local M={keys={"U","D","L","R","A","B","X","Y","L1","R1","L2","R2","L3","R3","FN","SELECT","START"},
  axes={"leftx","lefty","rightx","righty"},labels={"LX","LY","RX","RY"}}
M.__index=M
local abs,min,max=math.abs,math.min,math.max
local pending="NÃO TESTADO"
function M.new()
  local s=setmetatable({buttons={}},M)
  for _,k in ipairs(M.keys) do s.buttons[k]={press=0,release=0,chat=0,duration=0} end
  s:reset()
  return s
end
function M:edge(k,on,t)
  local b=self.buttons[k]
  if not b or (b.down~=nil)==on then return false end
  if on then
    if b.up and t-b.up<.025 then b.chat=b.chat+1 end
    b.down,b.press=t,b.press+1
  else
    b.duration=t-b.down
    if b.duration<.012 then b.chat=b.chat+1 end
    b.up,b.down,b.release=t,nil,b.release+1
  end
  return true
end
function M.button(b,t)
  if b.down and t-b.down>4 then return "PRESO" end
  return b.chat>0 and "CHATTER" or b.press==0 and pending or "OK"
end
function M:reset(t)
  self.rest,self.circle=nil,{{},{}}
  local old=self.data or {}
  self.data={}
  for i,a in pairs(old) do
    self.data[i]={start=a.start,v=a.v,lo=a.v,hi=a.v,stable=t,spikes=0}
  end
end
function M:sample(i,v,t)
  v=min(1,max(-1,v))
  local a=self.data[i]
  if not a then
    self.data[i]={start=v,v=v,lo=v,hi=v,stable=t,spikes=0,drift=abs(v)>.1 and v or nil}
    return
  end
  if a.v==v then return end
  local d=abs(v-a.v)
  if d>.02 then a.stable=t end
  if a.cand and t-a.at<.05 and abs(v-a.cand)<.15 and abs(a.v-a.cand)>.35 then
    a.spikes,a.cand=a.spikes+1,nil
  elseif d>.35 then a.cand,a.at=a.v,t
  else a.cand=nil end
  if abs(v)>.002 then a.dead=min(a.dead or 1,abs(v)) end
  a.v,a.lo,a.hi=v,min(a.lo,v),max(a.hi,v)
end
function M:start(t)
  self.rest=t
  for _,a in pairs(self.data) do a.sum,a.mean= nil,nil end
end
function M:tick(t)
  for _,a in pairs(self.data) do
    local v=a.v
    if t-a.stable>1.5 and abs(v)>.1 and abs(v)<.5 then a.drift=v end
    if self.rest and t-self.rest>.8 then
      if not a.sum then a.sum,a.n,a.low,a.high=0,0,v,v end
      a.sum,a.n,a.low,a.high=a.sum+v,a.n+1,min(a.low,v),max(a.high,v)
      if t-self.rest>=5 then a.mean,a.jitter=a.sum/a.n,a.high-a.low end
    end
  end
  if self.rest and t-self.rest>=5 then self.rest=nil end
  for i,c in ipairs(self.circle) do
    local x,y=self.data[2*i-1],self.data[2*i]
    if x and y then
      local r=math.sqrt(x.v*x.v+y.v*y.v)
      if r>.3 then
        local n=math.floor(((math.atan2 or math.atan)(y.v,x.v)+math.pi)*8/math.pi)%16
        c[n]=max(c[n] or 0,r)
      end
    end
  end
end
function M.status(a)
  if not a then return "INDISPONÍVEL" end
  if a.mean then
    if abs(a.mean)>.1 then return "DERIVA" end
    if a.jitter>.06 then return "MEXENDO SOZINHO" end
  end
  if a.spikes>=2 then return "LEITURA INSTÁVEL" end
  if a.drift then return "DERIVA" end
  if a.hi-a.lo<.2 then return pending end
  if a.lo>-.7 or a.hi<.7 then return "SEM ALCANCE" end
  return "OK"
end
function M.cover(c)
  local n,sum,cov=0,0,0
  for _,v in pairs(c) do
    n,sum=n+1,sum+min(v,1)
    if v>.55 then cov=cov+1 end
  end
  return cov>=13 and "OK" or cov==0 and pending or "COBERTURA PARCIAL",cov,n>=8 and sum/n or nil
end
local function pad(s,n) return s..string.rep(" ",n-#s:gsub("[\128-\191]","")) end
function M:report(t,device)
  local rows={"R36S ANALOG TESTER - RELATÓRIO",os.date("%d/%m/%Y %H:%M:%S"),"Dispositivos: "..device,
    "SDL normalizado [-1,1]. Filtros e polling limitam picos e chatter.","ANALÓGICOS:"}
  local bad=0
  local function row(k,status,msg)
    if status~="OK" then bad=bad+1 end
    rows[#rows+1]="  "..pad(k,18).." "..pad(status,20).." "..msg
  end
  for i,k in ipairs(self.labels) do
    local a=self.data[i]
    local msg=a and ("min=%.3f max=%.3f centro_inicial=%.3f picos=%d"):format(a.lo,a.hi,a.start,a.spikes) or ""
    if a and a.dead then msg=msg..(" zona_morta~%.1f%%"):format(100*a.dead) end
    if a and a.drift then msg=msg..(" desvio=%+.1f%%"):format(a.drift*100) end
    if a and a.mean then msg=msg..(" repouso=%+.1f%% oscilação=%.1f%%"):format(100*a.mean,100*a.jitter) end
    row("EIXO "..k,M.status(a),msg)
  end
  local reach={}
  for i,c in ipairs(self.circle) do
    local status,n,r=M.cover(c)
    reach[i]=r
    row("STICK "..i.." CÍRCULO",status,"setores="..n.."/16 alcance="..(r and ("%.1f%%"):format(100*r) or "--"))
  end
  if reach[1] and reach[2] then rows[#rows+1]=("Diferença %.1f%%"):format(abs(reach[1]-reach[2])*100) end
  rows[#rows+1]="BOTÕES:"
  for _,k in ipairs(self.keys) do
    local b=self.buttons[k]
    row(k,M.button(b,t),("apertos=%d solturas=%d duração=%.3fs chatter=%d"):format(b.press,b.release,b.down and t-b.down or b.duration,b.chat))
  end
  if self.rest then bad=bad+1;rows[#rows+1]="Repouso incompleto" end
  table.insert(rows,4,bad>0 and "PROBLEMAS / PENDÊNCIAS: "..bad or "Nenhuma falha detectada.")
  return table.concat(rows,"\n").."\n"
end
return M
