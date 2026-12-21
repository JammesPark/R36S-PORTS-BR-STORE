#!/bin/bash
# Read-only launch handoff validation. No sourcing of a request or eval.
# Request fields: filesystem UUID, mountpoint, data relative root,
# script relative root, script basename, instance ID (pipe-separated).
target_decode_mount() {
  local s="$1"
  s=${s//\\040/ }
  s=${s//\\011/$'\t'}
  s=${s//\\012/$'\n'}
  s=${s//\\134/\\}
  printf '%s' "$s"
}
target_rel_ok() {
  [[ "$1" = . ]] || [[ -n "$1" && "$1" != /* && "$1" != */ && "$1" != *//* &&
    "/$1/" != */../* && "/$1/" != */./* && "$1" != *'|'* && "$1" != *[[:cntrl:]]* ]]
}
target_uuid() {
  local source="$1" dev="$2" hex a b x y id real p n=0
  [ -b "$source" ] || return 1
  hex=$(stat -L -c '%t:%T' -- "$source" 2>/dev/null) || return 1
  [[ "$hex" =~ ^([[:xdigit:]]+):([[:xdigit:]]+)$ ]] || return 1
  x=${BASH_REMATCH[1]}; y=${BASH_REMATCH[2]}
  [[ "$dev" =~ ^([0-9]+):([0-9]+)$ ]] || return 1
  a=${BASH_REMATCH[1]}; b=${BASH_REMATCH[2]}
  (( 16#$x == 10#$a && 16#$y == 10#$b )) || return 1
  id=$(blkid -c /dev/null -s UUID -o value "$source" 2>/dev/null) || id=""
  if [[ "$id" =~ ^[[:alnum:]-]{4,128}$ ]]; then printf '%s' "${id,,}"; return 0; fi
  real=$(readlink -f -- "$source" 2>/dev/null) || return 1
  id=""
  for p in /dev/disk/by-uuid/*; do
    [[ -L "$p" && "$(readlink -f -- "$p" 2>/dev/null)" == "$real" ]] || continue
    id=${p##*/}; n=$((n+1))
  done
  [[ $n = 1 && "$id" =~ ^[[:alnum:]-]{4,128}$ ]] || return 1
  printf '%s' "${id,,}"
}
# Separate parser for synthetic mount-table tests. Production always uses
# /proc/self/mountinfo. Reject stacked mounts or a mount inside either root.
target_mount_source() {
  local table="$1" mount="$2" data="$3" scripts="$4"
  local line prefix suffix dev root mp opts fs source count=0
  local found_source="" found_dev=""
  while IFS= read -r line; do
    [[ "$line" == *" - "* ]] || continue
    prefix=${line%% - *}; suffix=${line#* - }
    read -r _ _ dev root mp opts _ <<<"$prefix"
    read -r fs source _ <<<"$suffix"
    mp=$(target_decode_mount "$mp"); root=$(target_decode_mount "$root")
    source=$(target_decode_mount "$source")
    if [[ "$mp" == "$mount" ]]; then
      count=$((count+1))
      [[ "$root" == / && "$source" == /dev/* && "$source" != *[[:cntrl:]]* ]] || return 1
      found_source=$source; found_dev=$dev
    elif [[ "$mp" == "$data" || "$data/" == "$mp/"* ||
              "$mp" == "$scripts" || "$scripts/" == "$mp/"* ]]; then
      # Only intervening mounts below the selected mount are disallowed.
      [[ "$mp/" != "$mount/"* ]] || return 1
    fi
  done <<<"$table"
  [[ "$count" == 1 ]] || return 1
  target_uuid "$found_source" "$found_dev"
}
target_handoff_root() {
  local uuid="$1" mount="$2" data_rel="$3" scripts_rel="$4" script="$5"
  local data scripts table actual
  [[ "$uuid" =~ ^[a-z0-9-]{4,128}$ && "$mount" == /* && "$mount" != / &&
     "$mount" != */ && "$mount" != *'|'* && "$mount" != *[[:cntrl:]]* ]] || return 64
  target_rel_ok "$data_rel" && target_rel_ok "$scripts_rel" || return 64
  case "${script,,}" in ""|*/*|*..*|*'|'*|*[[:cntrl:]]*|portmaster.sh|r36s*store*.sh) return 64;; *.sh) ;; *) return 64;; esac
  data="$mount/$data_rel"; scripts="$mount/$scripts_rel"
  [[ "$data_rel" != . ]] || data="$mount"
  [[ "$scripts_rel" != . ]] || scripts="$mount"
  [[ "$mount" == "$(readlink -f -- "$mount" 2>/dev/null)" &&
      "$data" == "$(readlink -f -- "$data" 2>/dev/null)" &&
      "$scripts" == "$(readlink -f -- "$scripts" 2>/dev/null)" &&
      -d "$data" && -d "$scripts" ]] || return 66
  table=$(cat /proc/self/mountinfo) || return 66
  actual=$(target_mount_source "$table" "$mount" "$data" "$scripts") || return 66
  [[ "$actual" == "$uuid" ]] || return 66
  [[ -f "$scripts/$script" && ! -L "$scripts/$script" && -r "$scripts/$script" ]] || return 66
  # A file may itself be a bind mount.
  actual=$(target_mount_source "$table" "$mount" "$data" "$scripts/$script") || return 66
  [[ "$actual" == "$uuid" ]] || return 66
  printf '%s' "$scripts"
}
