-- Keep the only backup until every restore operation and sync succeeds.
local M={}
function M.rollback(moved,placed,ops)
 local ok=true
 for _,name in ipairs(placed) do if not ops.remove(name) then ok=false end end
 for _,name in ipairs(moved) do if not ops.restore(name) then ok=false end end
 if not ops.sync() then ok=false end
 if ok then return ops.discard() and true or false end
 return false
end

-- At boot, restore a missing file without overwriting a potentially valid
-- current runtime. Conflicting copies stay available for manual recovery.
function M.recover(libs,U)
 if not U.is_dir(libs) or U.exec_ok("test -L "..U.shq(libs)) then return false end
 local command=[=[
set -e
cd -- "$1"
for b in .r36sbr_backup_*; do
 [ -e "$b" ] || [ -L "$b" ] || continue
 [ -d "$b" ] && [ ! -L "$b" ] || exit 1
done
for b in .r36sbr_backup_*; do
 [ -d "$b" ] || continue
 for f in "$b"/*; do
  [ -e "$f" ] || [ -L "$f" ] || continue
  n=${f##*/}
  case "$n" in *.squashfs|*.squashfs.md5) ;; *) continue ;; esac
  [ -f "$f" ] && [ ! -L "$f" ] || continue
  if [ ! -e "$n" ] && [ ! -L "$n" ]; then
   [ ! -e "$n.r36sbr_restore" ] && [ ! -L "$n.r36sbr_restore" ] || exit 1
   cp -p -- "$f" "$n.r36sbr_restore" || exit 1
   mv -f -- "$n.r36sbr_restore" "$n" || exit 1
   sync || exit 1
   rm -f -- "$f" || exit 1
  fi
 done
 # Never recursively remove a backup with conflicting or unrecognized data.
 rmdir -- "$b" 2>/dev/null || :
done
for b in .r36sbr_backup_*; do
 [ ! -e "$b" ] && [ ! -L "$b" ] || exit 1
done
]=]
 return U.exec_ok("sh -c "..U.shq(command).." sh "..U.shq(libs))
end
return M
