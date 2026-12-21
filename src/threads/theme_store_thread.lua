-- Separate worker for the Experimental theme service. Never follow a redirect or use a proxy.
require("love.filesystem")
require("love.data")
local out,base,id,stage=...
local U=require("lib.util")
local list=require("lib.json").decode(love.filesystem.read("catalog/store_themes.json"))
local th
for _,item in ipairs(list) do if item.id==id then th=item;break end end
assert(th)
local function fail(reason) out:push({error=reason}) end
local total=0
for _,f in ipairs(th.files) do
  local cmd="curl -q --noproxy '*' --proto '=https' -H 'X-Store-Channel: experimental' -fs --connect-timeout 10 --max-time 60 --max-filesize "
      ..f.size.." "..U.shq(base..id.."/"..f.path).." 2>/dev/null"
  local pipe=io.popen(cmd,"r")
  if not pipe then return fail("network") end
  local data=pipe:read(f.size+1)
  local ok=pipe:close()
  if not ok or not data then return fail("network") end
  if #data~=f.size or love.data.encode("string","hex",love.data.hash("sha256",data)):lower()~=f.sha256 then
    return fail("integrity")
  end
  local file=stage.."/"..f.path
  if f.path:find("/",1,true) and not love.filesystem.createDirectory(stage.."/music") then return fail("storage") end
  if not love.filesystem.write(file,data) or love.filesystem.read(file)~=data then return fail("storage") end
  total=total+f.size
  out:push({bytes=total})
end
out:push({done=true})
