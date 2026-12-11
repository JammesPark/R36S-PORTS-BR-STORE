local M={}
local function sensitive(key)
  key=key:lower()
  return key:find("token",1,true) or key:find("secret",1,true) or key:find("password",1,true)
    or key=="senha" or key=="psk" or key=="api_key" or key=="apikey" or key=="api-key"
end
local headers={}
for _,name in ipairs({"authorization","cookie"}) do
  local pattern=name:gsub("%a",function(c)return "["..c:lower()..c:upper().."]" end)
  headers[#headers+1]=pattern.."%s*:%s*[^\r\n]*"
end
function M.text(value)
  local s=tostring(value or "")
  s=s:gsub("[Hh][Tt][Tt][Pp][Ss]?://%S+","[URL]")
  for _,pattern in ipairs(headers) do s=s:gsub(pattern,"[redacted]") end
  s=s:gsub("([Bb][Ee][Aa][Rr][Ee][Rr]%s+)%S+","%1[redacted]")
  s=s:gsub('("[^"]+"%s*:%s*")([^"]*)(")',function(k,v,quote)
    return k..(sensitive(k:match('^"([^"]+)"')) and "[redacted]" or v)..quote
  end)
  return (s:gsub("([%w_%-]+)(%s*[=:]%s*)([^%s,;]+)",function(k,sep,v)
    return k..sep..(sensitive(k) and "[redacted]" or v)
  end))
end
function M.host(url)
  local host=tostring(url or ""):match("^%a+://([^/%?#]+)") or ""
  return (host:gsub("^.*@",""))
end
return M
