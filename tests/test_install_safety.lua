package.path="src/?.lua;"..package.path
local S=require("core.install_safety")
for _,p in ipairs({"game/conf/options.ini","game/SAVES/slot1.dat","game/a.SAV","game/state.state2","game/savedata/a"}) do assert(S.is_save(p),p) end
for _,p in ipairs({"game/assets/save.png","game/saver/file.dat","game/game.exe"}) do assert(not S.is_save(p),p) end
local records={a={entries={"game"},files={"extra/a"}},b={entries={"other"},files={"shared/f"}},c={entries={"second"}}}
local M={data=records,record_at=function(id,dir) if dir=="sd1" and id~="c" then return records[id] end end}
local roots=S.shared_roots(M,"a","sd1")
assert(roots.other and roots.shared and not roots.game and not roots.extra and not roots.second)
assert(not next(S.shared_roots(M,"a","sd2")))
local mounts="dev /roms/ports/game/data ext4 rw 0 0\n/dev/x /roms/ports/space\\040game/data ext4 rw 0 0\n"
assert(S.mounted_under("/roms/ports/game",mounts))
assert(S.mounted_under("/roms/ports/space game",mounts))
assert(not S.mounted_under("/roms/ports/gam",mounts))
print("Install save patterns, shared ownership and nested mounts: OK")
