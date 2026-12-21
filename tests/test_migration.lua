local dir,save=arg[1],arg[2]
package.path=dir.."/?.lua;"..package.path
package.loaded["config"]={PROTECTED_NAMES={},STATS_URL="https://example.invalid"}
love={timer={getTime=function()return 100 end},filesystem={
 getSaveDirectory=function()return save end,
 read=function(n,max)local f=io.open(save.."/"..n,"rb");if not f then return nil end;local b=f:read(max or "*a");f:close();return b end,
 write=function(n,b)local f=assert(io.open(save.."/"..n,"wb"));f:write(b);f:close();return true end,
 getInfo=function(n)local f=io.open(save.."/"..n,"rb");if not f then return nil end;f:close();return {type="file"} end}}
local J=require("lib.json")
local R=require("core.installed_targets")
local M=require("core.official_migration")
local ref={schema=1,uuid="abcd-1234",data="ports",scripts="ports"}
local function scan(sh,dir)return {by_script={[sh]={dir=dir,dir_source="GAMEDIR",script=sh}},entries={[dir]="dir"},ports={}}end
local inv={volumes={{target={ref=ref,data="/roms/ports",scripts="/roms/ports",writable=true},scan=scan("Test.sh","test")}}}
local old={game={ports_dir="/roms/ports",entries={"Test.sh","test"},name="Test"}}
local persisted,ledger
local r=R.new({},function(rows,migrated) persisted=J.decode(J.encode(rows));ledger=J.decode(J.encode(migrated));return true end)
local p=M.plan(old,inv,r,function()return true end)
assert(#p.rows==1 and p.pending==0)
assert(#r.list()==0,"no auto import")
assert(r.import_legacy(p.rows))
assert(#r.list()==1 and #persisted==1 and ledger[p.rows[1].source])
assert(r.remove("game",ref))
local reopened=R.new(persisted,function()return true end,ledger)
assert(#M.plan(old,inv,reopened,function()return true end).rows==0,"deleted port must not reappear")
local blank=R.new({},function()return true end)
assert(#M.plan(old,inv,blank,function()return false end).rows==0,"unsafe file")
assert(#M.plan(old,{volumes={}},blank,function()return true end).rows==0,"unmounted card")
assert(#M.plan(old,inv,blank,function()return true end).rows==1)
old.other=old.game
assert(#M.plan(old,inv,blank,function()return true end).rows==0,"competing owners")
old.other=nil
local fail=R.new({},function()return false end)
assert(not fail.import_legacy(p.rows) and #fail.list()==0 and not fail.migrated(p.rows[1].source))
local id=string.rep("a",32)
local oldraw=J.encode({{event_id=id,port_id="limbo",catalog="r36sbr"},{event_id=string.rep("b",32),port_id="limbo",catalog="lira"}})
love.filesystem.write("download_stats_pending.json",oldraw)
local S=require("core.statistics")
assert(S.init())
assert(#S.state.pending==1 and S.state.pending[1].id==id and S.state.legacy_r36sbr_imported)
assert(love.filesystem.read("download_stats_pending.json")==oldraw)
package.loaded["core.statistics"]=nil
local s2=require("core.statistics");assert(s2.init() and #s2.state.pending==1)
print("migration confirmation, conflict detection, once-only ledger, atomic rollback and pending statistics: OK")
