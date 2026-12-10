package.path="src/?.lua;"..package.path
local T=require("core.install_transaction")
local function simulate(fail_at,commit_ok,unsafe_after)
  local files={["dst/a"]="old",["new/a"]="new",["new/b"]="fresh"}
  local calls,safe=0,true
  local ops={
    safe=function()return safe end,
    check=function()return true end,
    paths=function(it)return "dst/"..it.name,"new/"..it.name,"old/"..it.name end,
    rename=function(a,b)
      calls=calls+1
      if calls==fail_at then if unsafe_after then safe=false end;return false end
      if files[a]==nil or files[b]~=nil then return false end
      files[b]=files[a];files[a]=nil;return true
    end,
    sync=function()return true end,
    commit=function()return commit_ok end,
  }
  local ok,_,recovered=T.apply({{name="a",exists=true},{name="b",exists=false}},ops)
  return ok,recovered,files
end
local ok,recovered,f=simulate(nil,true)
assert(ok and f["dst/a"]=="new" and f["dst/b"]=="fresh" and f["old/a"]=="old")
for i=1,3 do
 ok,recovered,f=simulate(i,true)
 assert(not ok and recovered and f["dst/a"]=="old" and not f["dst/b"])
end
ok,recovered,f=simulate(nil,false)
assert(not ok and recovered and f["dst/a"]=="old" and not f["dst/b"])
ok,recovered,f=simulate(2,true,true)
assert(not ok and not recovered and f["old/a"]=="old")
assert(not T.valid_name("../bad") and not T.valid_name("a/b") and T.valid_name("Game.sh"))
print("Port transaction: success, move failures, journal failure and unsafe storage preserve originals")

local called=false
local bad,reason,recovered=T.apply({{name="Game.sh"},{name="game.SH"}},{safe=function()called=true;return true end})
assert(not bad and recovered and not called and reason=="game.SH")
print("PASS: duplicate transaction names rejected before mutation")
