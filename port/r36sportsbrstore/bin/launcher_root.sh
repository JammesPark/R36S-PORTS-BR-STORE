#!/bin/sh
# Resolve only a persisted manual mapping or a conventional ports pair on
# the same mounted data partition. The request alone grants no authority.
set -eu
IFS='|' read -r card games scripts mount identity extra <<END
$1
END
case "$card" in mapped_sd1|mapped_sd2) ;; *) exit 1;; esac
[ -z "$extra" ] && [ -n "$identity" ] || exit 1
for dir in "$games" "$scripts"; do
  case "$dir/" in "$mount/"?*/) ;; *) exit 1;; esac
  case "$dir/" in */.*|*//*|*/PortMaster/*|*/r36sportsbrstore_experimental/*|*/r36sportsbrstore/*) exit 1;; esac
  [ -d "$dir" ] && [ "$(readlink -f -- "$dir")" = "$dir" ] || exit 1
done
case "$mount/" in /|//|/bin/*|/boot/*|/dev/*|/etc/*|/home/*|/lib/*|/opt/*|/proc/*|/root/*|/sbin/*|/sys/*|/tmp/*|/usr/*|/var/*) exit 1;; esac
# df resolves the active mount for both directories, including nested mounts.
for path in "$games" "$scripts"; do
  actual=$(LC_ALL=C df -P "$path" | awk 'END {for (i=1;i<=5;i++) sub(/^[^[:space:]]+[[:space:]]+/,""); print}')
  [ "$actual" = "$mount" ] || exit 1
done
awk -v id="$identity" -v mp="$mount" '
  $5=="/" {root=$3}
  {pt=$5; gsub(/\\040/," ",pt); if(pt==mp && $3==id) {
    for(i=7;i<NF;i++) if($i=="-" && $(i+2) ~ /^\/dev\//) found=1
  }}
  END {exit !(found && root!=id)}' /proc/self/mountinfo || exit 1
if [ -r "$2" ] && grep -F -x -q -- "ports_layout_${card#mapped_}=$games|$scripts" "$2"; then
  printf '%s\n' "$scripts"
  exit 0
fi
case "$games" in */ports) ;; *) exit 1;; esac
[ "$scripts" = "$games" ] || [ "$scripts" = "${games%/*}/ports_scripts" ] || exit 1
printf '%s\n' "$scripts"
