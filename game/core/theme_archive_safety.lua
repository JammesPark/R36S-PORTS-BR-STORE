-- Verificacao conservadora de entradas ZIP de temas EmulationStation.
-- Nao toca no filesystem: pode ser exercitada em testes sem LOVE.
local M={}
function M.check_names(text)
  if type(text)~="string" or text=="" then return nil,"empty" end
  local tops,seen,n={}, {},0
  for name in text:gmatch("[^\r\n]+") do
    n=n+1
    if n>20000 then return nil,"too_many" end
    if #name>1024 or name=="" or name:sub(1,1)=="/"
        or name:find("\\",1,true) or name:find("%c")
        or name:match("^[A-Za-z]:") then return nil,"unsafe" end
    local clean=name:gsub("/$","")
    if clean=="" or clean=="." or clean==".." or clean:find("//",1,true)
        or clean:match("^%./") or clean:find("/./",1,true)
        or clean:match("/%.$") or clean:match("^%.%./")
        or clean:find("/../",1,true) or clean:match("/%.%.$") then return nil,"unsafe" end
    if seen[name] then return nil,"duplicate" end
    seen[name]=true
    tops[clean:match("^([^/]+)")] = true
  end
  if n==0 then return nil,"empty" end
  return tops,nil,n
end
return M
