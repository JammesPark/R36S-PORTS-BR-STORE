#!/bin/bash
# A unidade transitória sobrevive à parada do frontend que iniciou a loja.
set -eu
valid_theme() {
  [[ $1 =~ ^[[:alnum:]_.-][[:alnum:]_.\ -]*$ && $1 != .* && ${#1} -le 200 ]]
}
schedule() {
  local theme=$1 backup=$2 firmware=$3 td cfg="" found="" service="" unit file
  valid_theme "$theme" || return 1
  local -a ark=(/home/ark/.emulationstation /home/ark/.config/emulationstation)
  local -a elec=(/storage/.config/emulationstation /storage/.emulationstation)
  local -a bat=(/userdata/system/configs/emulationstation)
  local -a bases units roots
  case "$firmware" in
    rocknix|jelos|unofficialos|amberelec|emuelec)
      bases=("${elec[@]}" "${bat[@]}")
      units=(emustation essway emulationstation)
      roots=(/storage/.config/emulationstation/themes /storage/.emulationstation/themes /etc/emulationstation/themes) ;;
    *)
      bases=("${ark[@]}" "${elec[@]}" "${bat[@]}" /root/.emulationstation)
      units=(emulationstation emustation essway)
      roots=(/roms/themes /roms2/themes /userdata/themes /etc/emulationstation/themes) ;;
  esac
  for td in "${bases[@]}"; do
    file="$td/es_settings.cfg"
    if [[ -z $cfg && -s $file ]]; then cfg=$file; fi
    roots+=("$td/themes")
  done
  for td in "${roots[@]}"; do
    if [[ -d "$td/$theme" && ! -L "$td/$theme" ]]; then found=$td; break; fi
  done
  for unit in "${units[@]}"; do
    if systemctl is-active --quiet "$unit.service" 2>/dev/null; then service="$unit.service"; break; fi
  done
  echo "[es_theme_apply] firmware=$firmware tema=$theme raiz=$found cfg=$cfg servico=$service"
  [[ -n $found && -n $cfg && -n $service ]] || return 1
  local -a cmd=(systemd-run --no-block --unit="portsstore-es-theme-$$" /bin/bash "$0" --apply "$theme" "$cfg" "$backup" "$service")
  if (( EUID == 0 )); then "${cmd[@]}"; else sudo -n "${cmd[@]}"; fi
}

apply_theme() {
  local theme=$1 cfg=$2 backup=$3 service=$4
  valid_theme "$theme" || return 1
  case "$service" in emustation.service|essway.service|emulationstation.service) ;; *) return 1 ;; esac
  [[ -s $cfg && ! -L $cfg && ${cfg##*/} == es_settings.cfg && -d $backup && ! -L $backup ]] || return 1
  # Save only after ES has flushed its own settings. Always bring the same unit back.
  systemctl stop "$service"
  restart_unit=$service
  tmp=""
  trap 'if [[ -n $tmp ]]; then rm -f -- "$tmp"; fi; systemctl start "$restart_unit"' EXIT
  [[ -s $cfg && ! -L $cfg && ! -L "$backup/es_settings.cfg.bak" ]] || return 1
  local bak="$backup/es_settings.cfg.bak"
  cp -f "$cfg" "$bak"
  cmp -s "$cfg" "$bak"
  tmp=$(mktemp "${cfg}.XXXXXX")
  cp -p "$cfg" "$tmp"
  # EmulationStation stores ThemeSet inside <config> on ROCKNIX. ArkOS
  # also supports a flat list. Reject ambiguous and incomplete documents.
  awk -v value="$theme" '
    BEGIN { tag="<string name=\"ThemeSet\" value=\"" value "\" />" }
    { xml=xml $0 "\n" }
    END {
      data=xml
      while (match(data, /<string[[:space:]][^>]*>/)) {
        before=before substr(data,1,RSTART-1)
        line=substr(data,RSTART,RLENGTH)
        data=substr(data,RSTART+RLENGTH)
        if (line ~ /[[:space:]]name[[:space:]]*=[[:space:]]*"ThemeSet"/) {
          if (++hits>1 || line !~ /[[:space:]]value[[:space:]]*=[[:space:]]*"[^"]*"/) exit 2
          sub(/[[:space:]]value[[:space:]]*=[[:space:]]*"[^"]*"/, " value=\"" value "\"",line)
        }
        before=before line
      }
      xml=before data
      if (xml ~ /<config([[:space:]]|>)/ && xml !~ /<\/config>/) exit 3
      if (!hits) {
        if (xml ~ /ThemeSet/) exit 4
        if (!sub(/<\/config>/, "  " tag "\n</config>",xml)) {
          if (xml !~ /<(string|bool|int|float)[[:space:]]/) exit 5
          xml=xml tag "\n"
        }
      }
      printf "%s",xml
    }' "$bak" > "$tmp"
  [[ -s $tmp ]] && grep -Fq "value=\"$theme\"" "$tmp" || return 1
  if command -v xmllint >/dev/null && grep -q '<config>' "$tmp"; then xmllint --noout "$tmp"; fi
  cmp -s "$cfg" "$bak" || return 1
  mv -f "$tmp" "$cfg"
  tmp=""
  if ! grep -Fq "value=\"$theme\"" "$cfg"; then cp "$bak" "$cfg"; return 1; fi
  sync
  echo "[es_theme_apply] ThemeSet=$theme salvo"
}
case ${1:-} in
  --request) schedule "$2" "$3" "$4" ;;
  --apply) apply_theme "$2" "$3" "$4" "$5" ;;
  *) exit 2 ;;
esac
