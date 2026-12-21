#!/bin/bash
# R36S Analog Tester - por LagdoLira. Private progress channel, no console takeover.
DIR="$(cd "$(dirname "$0")" && pwd)" || exit 2
APP="$DIR/r36s_analog_tester/r36s_analog_tester.py"
export REPORT_DIR="$DIR/../conf"
command -v python3 >/dev/null 2>&1 || exit 127
[ -r "$APP" ] || exit 2
[ -w "$REPORT_DIR" ] || exit 74
umask 077
log="$REPORT_DIR/analog_tester.log"
[ ! -L "$log" ] && : >"$log" || exit 74
note() { echo "[analog] $1"; echo "$1" >>"$log"; }
chan=$(mktemp -d /tmp/analog.XXXXXXXX) || exit 74
trap 'rm -f "$chan/status"; rmdir "$chan"' EXIT
mkfifo "$chan/status" && exec 8<>"$chan/status" || exit 74
# Only a direct, unreaped Python child. Check parent and creation time again
# before each signal. The pipe is never used to carry user input.
identity() {
  local stat
  IFS= read -r stat <"/proc/$pid/stat" 2>/dev/null || return 1
  set -- ${stat##*) }
  [[ $2 = "$$" && $1 != Z ]] || return 1
  echo "${20}"
}
stop_child() {
  if [[ -n $birth && $(identity) = "$birth" ]]; then
    kill -TERM "$pid" 2>/dev/null
    sleep .3
    if [[ $(identity) = "$birth" ]]; then kill -KILL "$pid" 2>/dev/null; fi
  fi
}
trap 'stop_child; exit 125' INT TERM HUP
python3 -B "$APP" 3>&8 8>&- >/dev/null 2>&1 &
pid=$!
birth=$(identity)
note processo
last=$SECONDS
ready=0
while true; do
  if IFS= read -r -t .25 -u 8 stage; then
    case "$stage" in
      python|input|wayland|x11|kmsdrm|pygame_ausente|pygame_dependencia|pygame|janela|frame|relatorio|saida|erro|sem_video|sem_input) note "$stage" ;;
      pronto) ready=1; last=$SECONDS; note pronto ;;
      pulso) if ((ready)); then last=$SECONDS; fi ;;
    esac
  fi
  if ! kill -0 "$pid" 2>/dev/null && ! read -t 0 -u 8; then break; fi
  if (( SECONDS-last >= 15 )); then
    note "sem progresso pronto=$ready"
    stop_child
    exit 124
  fi
done
wait "$pid"; rc=$?
if ((rc==0 && !ready)); then rc=70; fi
note "retorno=$rc pronto=$ready"
exit "$rc"
