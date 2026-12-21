-- Sanitize diagnostic output, not network requests or saved credentials.
local M={}
local MARK="[redacted]"
local keys={password=true,passwd=true,passphrase=true,pass=true,senha=true,psk=true,ssid=true,bssid=true,accesskey=true,credential=true,credentials=true,sessionid=true,username=true,user=true,
 authorization=true,proxyauthorization=true,cookie=true,setcookie=true,token=true,accesstoken=true,refreshtoken=true,
 apikey=true,xapikey=true,clientsecret=true,secret=true,privatekey=true,serial=true,serialnumber=true,deviceid=true,
 installation=true,installationid=true,uuid=true,mac=true,macaddress=true,email=true,ip=true,ipaddress=true}
local function literal(s,v)
 if type(v)~="string" or #v<3 then return s end
 local out,pos={},1
 while true do
  local a,b=s:find(v,pos,true)
  if not a then out[#out+1]=s:sub(pos);break end
  out[#out+1]=s:sub(pos,a-1);out[#out+1]=MARK;pos=b+1
 end
 return table.concat(out)
end
function M.host(url)
 local authority=tostring(url or ""):match("^%a[%w+.-]*://([^/%?#%s]+)") or ""
 authority=authority:match("([^@]+)$") or ""
 if authority:find("[^%w%.:%-]") or authority:match("^%d+%.%d+%.%d+%.%d+") or authority:find(":",1,true) and not authority:match("^[%w.%-]+:%d+$") then return "" end
 return authority
end
local function line(s)
 -- URL authority only: never retain paths, userinfo, signed query or fragment.
 s=s:gsub("[%a][%w+.-]*://[^%s<>\"']+",function(u)local h=M.host(u);return h~="" and "[host:"..h.."]" or "[URL]" end)
 local low=s:lower()
 -- Keep context before the first sensitive field; discard the remainder, including spaces and quotes.
 local first
 for start,k,finish in low:gmatch('()([%w_%-]+)["\']?%s*[:=]%s*()') do
  local norm=k:gsub("[_%-]","")
  if keys[norm] or norm:match("token$") or norm:match("password$") or norm:match("secret$") then first=start;break end
 end
 local p
 for _,word in ipairs({"bearer","basic","pass","psk","senha","password","passwd","passphrase","token"}) do
  local at=low:find("%f[%a]"..word.."%s+")
  if at and (not p or at<p) then p=at end
 end
 if p and (not first or p<first) then first=p end
 if first then s=s:sub(1,first-1)..MARK end
 s=s:gsub("[%w._+%-]+@[%w.%-]+%.[%a]+",MARK)
 s=s:gsub("%f[%d]%d+%.%d+%.%d+%.%d+%f[^%d]",MARK)
 s=s:gsub("[%x:]*::[%x:]+",MARK)
 s=s:gsub("%x%x:%x%x:%x%x:%x%x:%x%x:%x%x",MARK)
 s=s:gsub("[%x:]+:[%x:]+:[%x:]+",function(x) local _,n=x:gsub(":","");return (n>=3 or x:find("::",1,true)) and MARK or x end)
 s=s:gsub("%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x",MARK)
 s=s:gsub("(/home/)[^/%s]+","%1"..MARK):gsub("(/Users/)[^/%s]+","%1"..MARK)
 s=s:gsub("gh[pousr]_[%w_]+",MARK):gsub("github_pat_[%w_]+",MARK):gsub("xox[%w]%-[%w%-]+",MARK)
 return s
end
function M.scrub(value)
 local s=tostring(value or ""):gsub("\27%[[%d;?]*[%a]",""):gsub("\r\n","\n"):gsub("\r","\n")
 local ftp=package.loaded["core.ftp"]
 if type(ftp)=="table" and type(ftp.cfg)=="table" then s=literal(s,ftp.cfg.pass);s=literal(s,ftp.cfg.user) end
 local out,private={},false
 for l in (s.."\n"):gmatch("(.-)\n") do
  if l:find("-----BEGIN ",1,true) and l:find("PRIVATE KEY-----",1,true) then private=true end
  out[#out+1]=private and MARK or line(l)
  if l:find("-----END ",1,true) and l:find("PRIVATE KEY-----",1,true) then private=false end
 end
 return table.concat(out,"\n")
end
-- Missing filter must never fall back to writing the native unsanitized stream.
function M.native_filter(fetch_sh)
 local dir=type(fetch_sh)=="string" and fetch_sh:match("^(.*)/[^/]+$")
 local p=dir and dir.."/log_privacy.awk"
 if not p then return "cat >/dev/null" end
 local q="'"..p:gsub("'","'\\''").."'"
 return "{ if test -r "..q.." && command -v awk >/dev/null 2>&1; then awk -f "..q.." 2>/dev/null || cat >/dev/null; else cat >/dev/null; fi; }"
end
return M
