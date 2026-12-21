#!/bin/sh
# R36S PORTS STORE - auxiliar de download (curl com fallback para wget)
#
# Uso:
#   fetch.sh get  URL SAIDA ARQ_PID ARQ_RC [MAX_SEGUNDOS] [TENTATIVAS]
#       Baixa URL para SAIDA. Grava o PID do processo de download em ARQ_PID
#       (para permitir cancelar) e o codigo de saida final em ARQ_RC.
#       Tenta retomar (-C -) em quedas de conexao, ate 3 tentativas.
#   fetch.sh head URL
#       Imprime o tamanho (Content-Length) final do arquivo, se o servidor informar.
#   fetch.sh part URL SAIDA BYTES
#       Baixa so o comeco do arquivo (os primeiros BYTES), para ler o manifesto
#       de um pacote .zip sem baixar tudo. Codigo de saida 0 se gravou algo.
#
# Codigos em ARQ_RC: 0 = ok; 143/137 = cancelado; outros = erro do curl/wget.
# FETCH_IPV4=1 no ambiente: so IPv4 (redes com IPv6 anunciado mas sem rota
# fazem a conexao travar ate o tempo limite).

# roda com as bibliotecas originais do sistema (o hub roda dentro do LOVE do
# PortMaster, que poe bibliotecas proprias no LD_LIBRARY_PATH)
case "${PORTSSTORE_OFFICIAL_LD_SET:-}" in
  1) export LD_LIBRARY_PATH="$PORTSSTORE_OFFICIAL_LD_ORIG" ;;
  0) unset LD_LIBRARY_PATH ;;
esac
unset LD_PRELOAD

MODE="$1"
URL="$2"
# rastro para o suporte: com FETCH_TRACE=arquivo, cada etapa vai para ele
ftrace() { [ -n "${FETCH_TRACE:-}" ] && echo "$(date '+%H:%M:%S') [$$] $*" >> "$FETCH_TRACE" 2>/dev/null; return 0; }
ftrace "inicio: $MODE (sh=$(readlink /bin/sh 2>/dev/null))"
UA="Mozilla/5.0 (R36S-PORTS-STORE/BETA)"

have() { command -v "$1" >/dev/null 2>&1; }
V4C=""; V4W=""
if [ "${FETCH_IPV4:-0}" = "1" ]; then V4C="-4"; V4W="-4"; fi

# Erros de TLS/certificado: consoles com relogio/certificados antigos falham aqui.
is_tls_error() {
  case "$1" in 35|51|53|54|58|59|60|77|83|90|91) return 0 ;; esac
  return 1
}

if [ "$MODE" = "head" ]; then
  head_limit=${FETCH_HEAD_TIMEOUT:-20}
  if have curl; then
    OUT=$(curl -sIL --max-time "$head_limit" -A "$UA" "$URL" 2>/dev/null)
    RC=$?
    if is_tls_error "$RC"; then OUT=$(curl -sIL -k --max-time "$head_limit" -A "$UA" "$URL" 2>/dev/null); fi
    echo "$OUT" | tr -d '\r' | awk '/^HTTP\// {n=""} tolower($1)=="content-length:" {n=$2} END {print n}'
  elif have wget; then
    wget --spider -S --no-check-certificate -T "$head_limit" -U "$UA" "$URL" 2>&1 | tr -d '\r' \
      | awk '{if ($1 ~ /^HTTP/) n=""; if (tolower($1)=="content-length:") n=$2} END {print n}'
  fi
  exit 0
fi

if [ "$MODE" = "part" ]; then
  OUTFILE="$3"
  BYTES="${4:-262144}"
  LAST=$((BYTES - 1))
  rm -f "$OUTFILE"
  if have curl; then
    curl -L -s --connect-timeout 20 --max-time 40 -r "0-$LAST" -A "$UA" "$URL" 2>/dev/null | head -c "$BYTES" > "$OUTFILE"
    if [ ! -s "$OUTFILE" ]; then
      curl -L -s -k --connect-timeout 20 --max-time 40 -r "0-$LAST" -A "$UA" "$URL" 2>/dev/null | head -c "$BYTES" > "$OUTFILE"
    fi
  elif have wget; then
    wget -q -O - --no-check-certificate -T 30 -U "$UA" "$URL" 2>/dev/null | head -c "$BYTES" > "$OUTFILE"
  fi
  [ -s "$OUTFILE" ] && exit 0
  exit 1
fi

# Linux process identity; parse after the final ')' in comm.
proc_info() {
  IFS= read -r info 2>/dev/null <"/proc/$1/stat" || return 1
  set -- ${info##*) }
  [ "$#" -ge 20 ] || return 1
  ps_state=$1; ps_parent=$2; ps_group=$3; ps_session=$4; ps_birth=${20}
}
session_alive() {
  target=$1
  for statfile in /proc/[0-9]*/stat; do
    p=${statfile#/proc/}; p=${p%/stat}
    if proc_info "$p" && [ "$ps_session" = "$target" ] && [ "$ps_state" != Z ]; then return 0; fi
  done
  return 1
}
lock_idle() {
  dir="$1.busy"
  [ ! -L "$dir" ] || return 1
  [ -d "$dir" ] || return 0
  [ -r /proc/self/stat ] || return 1
  owner=$(cat "$dir/pid" 2>/dev/null)
  case "$owner" in ''|*[!0-9]*) return 1;; esac
  [ ! -d "/proc/$owner" ] || return 1
  for kind in child session; do
    [ ! -e "$dir/$kind" ] && continue
    n=$(cat "$dir/$kind" 2>/dev/null)
    case "$n" in ''|*[!0-9]*) return 1;; esac
    [ ! -d "/proc/$n" ] || return 1
    if [ "$kind" = session ] && session_alive "$n"; then return 1; fi
  done
  return 0
}
if [ "$MODE" = idle ]; then
  lock_idle "$URL"
  exit $?
fi

if [ "$MODE" != "get" ]; then
  echo "modo invalido" >&2
  exit 2
fi

OUTFILE="$3"
PIDFILE="$4"
RCFILE="$5"
MAXT="${6:-0}"
TRIES="${7:-4}"
STRICT_TLS="${FETCH_STRICT_TLS:-0}"

LOCK=""
LOCK_KEEP=0
PERSIST="${8:-}"
GUARDED="${9:-}"
if [ "$PERSIST" = persistent ] || [ "$GUARDED" = guarded ]; then
  [ ! -L "$OUTFILE" ] || exit 75
  LOCK="$OUTFILE.busy"
  if ! mkdir "$LOCK" 2>/dev/null; then
    lock_idle "$OUTFILE" || exit 75
    rm -f "$LOCK/pid" "$LOCK/child" "$LOCK/session"
    rmdir "$LOCK" && mkdir "$LOCK" || exit 75
  fi
  echo $$ > "$LOCK/pid" || exit 75
  trap '[ "$LOCK_KEEP" = 1 ] || { rm -f "$LOCK/pid" "$LOCK/child" "$LOCK/session"; rmdir "$LOCK" 2>/dev/null; }' EXIT
fi
rm -f "$RCFILE"
# Catalog metadata supplies download URLs and their expected hashes. A
# certificate bypass there defeats the integrity boundary. Use verified
# HTTPS only; when curl lacks support, preserve the offline catalog.
if [ "$STRICT_TLS" = 1 ]; then
  case "$URL" in https://*) ;; *) echo 60 > "$RCFILE"; exit 60;; esac
  if ! have curl; then echo 127 > "$RCFILE"; exit 127; fi
fi
mkdir -p "$(dirname "$OUTFILE")" 2>/dev/null

if [ "$GUARDED" = guarded ]; then
  trap ': > "$PIDFILE.stop"' TERM INT
else
  trap 'echo 143 > "$RCFILE"; exit 143' TERM INT
fi

# The installer uses a private session with a gate before starting the writer.
# The parent verifies PID, birth, parent and session before signaling anything.
# A stop request survives retries; no cmdline/path comparison is required.
run_guarded() {
  [ -r /proc/self/stat ] || { echo "[fetch] sessão protegida: /proc indisponível" >&2; return 78; }
  # Keep native setsid when present. The bundled static helper only creates
  # a session and execs /bin/sh; all parent-side gate/identity checks remain.
  if have setsid; then
    session_cmd=$(command -v setsid)
  else
    session_dir=$(CDPATH='' cd "$(dirname "$0")" && pwd -P) || return 78
    session_cmd="$session_dir/session-arm64"
    if [ ! -f "$session_cmd" ] || [ -L "$session_cmd" ] || [ ! -x "$session_cmd" ]; then
      echo "[fetch] sessão protegida: setsid e auxiliar privado indisponíveis" >&2
      return 78
    fi
    ftrace "sessão protegida: auxiliar ARM64 privado"
  fi
  [ ! -e "$PIDFILE.stop" ] || return 143
  rm -f "$PIDFILE.go"
  "$session_cmd" /bin/sh -c '
    gate=$1; stop=$2; shift 2
    # Keep the session leader alive until the foreground downloader exits.
    trap ":" TERM INT
    n=0
    while [ ! -e "$gate" ]; do
      [ ! -e "$stop" ] || exit 143
      n=$((n+1)); [ "$n" -lt 40 ] || exit 78
      sleep .05
    done
    [ ! -e "$stop" ] || exit 143
    "$@"
    exit $?
  ' fetch-session "$PIDFILE.go" "$PIDFILE.stop" "$@" &
  dlpid=$!
  n=0; birth=
  while [ "$n" -lt 30 ]; do
    if proc_info "$dlpid" && [ "$ps_state" != Z ] && [ "$ps_parent" = "$$" ] && [ "$ps_group" = "$dlpid" ] && [ "$ps_session" = "$dlpid" ]; then
      birth=$ps_birth; break
    fi
    n=$((n+1)); sleep .05
  done
  if [ -z "$birth" ]; then
    # No gate: even a delayed/forked setsid cannot start a transfer.
    echo "[fetch] sessão protegida: identidade da sessão não confirmada" >&2
    return 78
  fi
  printf '%s\n' "$dlpid" > "$PIDFILE" && printf '%s\n' "$dlpid" > "$LOCK/child" && printf '%s\n' "$dlpid" > "$LOCK/session" || return 78
  LOCK_KEEP=1
  : > "$PIDFILE.go" || return 76
  stopped=0
  while proc_info "$dlpid" && [ "$ps_state" != Z ] && [ "$ps_birth" = "$birth" ] && [ "$ps_parent" = "$$" ] && [ "$ps_group" = "$dlpid" ] && [ "$ps_session" = "$dlpid" ]; do
    if [ -e "$PIDFILE.stop" ]; then
      stopped=$((stopped+1))
      case "$stopped" in
        1) ftrace "stop TERM"; kill -TERM "-$dlpid" 2>/dev/null || :;;
        20) ftrace "stop KILL"; kill -KILL "-$dlpid" 2>/dev/null || :;;
        80) return 76;;
      esac
    fi
    sleep .1
  done
  # Wait only after the verified child is no longer running. Do not release
  # the lock if a wrapper left another live process in the private session.
  if session_alive "$dlpid"; then return 76; fi
  wait "$dlpid"; result=$?
  LOCK_KEEP=0
  rm -f "$PIDFILE.go" "$LOCK/child" "$LOCK/session"
  [ ! -e "$PIDFILE.stop" ] || return 143
  return "$result"
}

# Roda um comando em primeiro plano gravando o PID dele em ARQ_PID (para o
# app poder cancelar). Antes o download ia para segundo plano (&) e o script
# esperava com "wait": em alguns sistemas (ex.: ArkOS4Clone, ArkOS AeUX), o
# processo aberto de dentro do hub herda um estado em que esse "wait" nunca
# volta, e o download ficava "carregando" para sempre.
run_fg() {
  ftrace "rodando: $1"
  [ ! -e "$PIDFILE.stop" ] || return 143
  if [ "$GUARDED" = guarded ]; then run_guarded "$@"; return $?; fi
  sh -c 'echo $$ > "$1"; if [ -n "$2" ]; then echo $$ > "$2/child"; fi; shift 2; exec "$@"' fetchdl "$PIDFILE" "${LOCK:-}" "$@"
  R=$?
  ftrace "terminou: $1 codigo $R"
  return $R
}

run_dl() {
  # $1 = extra flags (ex.: -k)
  if have curl; then
    if [ "$MAXT" -gt 0 ] 2>/dev/null; then MT="--max-time $MAXT"; else MT=""; fi
    if [ -s "$OUTFILE" ]; then RESUME="-C -"; else RESUME=""; fi
    TLS_ARGS=""
    if [ "$STRICT_TLS" = 1 ]; then TLS_ARGS="--proto =https --proto-redir =https"; fi
    # shellcheck disable=SC2086
    run_fg curl -q $TLS_ARGS $V4C -L -f -s -S --connect-timeout 20 --speed-limit 1 --speed-time 60 $MT $RESUME $1 \
      -A "$UA" -o "$OUTFILE" "$URL"
    return $?
  elif have wget; then
    # wget implementations may truncate a partial on HTTP 200.
    if [ "$PERSIST" = persistent ] && [ -s "$OUTFILE" ]; then return 33; fi
    W=""
    [ -n "$1" ] && W="--no-check-certificate"
    # shellcheck disable=SC2086
    run_fg wget $V4W -q -c -T 30 $W -U "$UA" -O "$OUTFILE" "$URL"
    return $?
  else
    echo 127 > "$RCFILE"
    exit 127
  fi
}

# A parallel transfer is not a contiguous prefix. Keep native aria2 data
# separate from the sequential partial until the complete checksum passes.
MULTI="$OUTFILE.multi"
multi_pending() {
  [ -e "$MULTI" ] || [ -e "$MULTI.aria2" ] || [ -e "$MULTI.aria2__temp" ]
}
multi_safe() {
  for p in "$MULTI" "$MULTI.aria2" "$MULTI.aria2__temp" "$MULTI.progress" "$MULTI.progress.tmp"; do
    [ ! -L "$p" ] || return 1
    [ ! -e "$p" ] || [ -f "$p" ] || return 1
  done
}
valid_hash() {
  case "${FETCH_ARIA_SHA256:-}" in *[!0-9a-fA-F]*|'') return 1;; esac
  [ "${#FETCH_ARIA_SHA256}" = 64 ]
}
auto_profile() {
  [ "$GUARDED" = guarded ] && have curl && valid_hash || return 1
  case "${FETCH_ARIA_SIZE:-}" in *[!0-9]*|'') return 1;; esac
  [ "$FETCH_ARIA_SIZE" -ge 16777216 ] 2>/dev/null || return 1
  mem=$(awk '/^MemAvailable:/ {print $2;exit}' /proc/meminfo 2>/dev/null)
  case "$mem" in *[!0-9]*|'') return 1;; esac
  [ "$mem" -ge 98304 ] || return 1
  # Test a real range, with verified TLS and a bounded probe.
  probe=$(curl $V4C -fsSL --proto '=https' --proto-redir '=https' --max-redirs 5 \
    --connect-timeout 3 --max-time 5 --max-filesize 262144 -A "$UA" \
    -H 'Accept-Encoding: identity' -r 0-262143 -D - -o /dev/null \
    -w '\nPROBE %{http_code} %{size_download} %{speed_download}\n' "$URL" 2>/dev/null) || return 1
  [ ! -e "$PIDFILE.stop" ] || return 1
  rate=$(printf '%s\n' "$probe" | tr -d '\r' | awk -v size="$FETCH_ARIA_SIZE" '
    /^HTTP\// {valid=0}
    tolower($1)=="content-range:" && tolower($2)=="bytes" {
      split($3,a,"/"); if(a[1]=="0-262143" && a[2] ~ /^[0-9]+$/ && a[2]+0==size+0) valid=1
    }
    $1=="PROBE" && $2==206 && $3==262144 && valid && $4 ~ /^[0-9]+([.][0-9]+)?$/ {print int($4)}
  ')
  case "$rate" in *[!0-9]*|'') return 1;; esac
  [ "$rate" -ge 65536 ] || return 1
  profile=2
  if [ "$FETCH_ARIA_SIZE" -ge 67108864 ] && [ "$mem" -ge 262144 ] && [ "$rate" -ge 524288 ]; then profile=4; fi
  if [ "$FETCH_ARIA_SIZE" -ge 134217728 ] && [ "$mem" -ge 393216 ] && [ "$rate" -ge 2097152 ]; then profile=8; fi
  ftrace "aria2 automático: perfil=$profile tamanho=$FETCH_ARIA_SIZE taxa=$rate memória_kib=$mem"
  echo "$profile"
}
commit_multi() {
  [ ! -e "$PIDFILE.stop" ] || return 143
  [ ! -e "$OUTFILE" ] && [ ! -L "$OUTFILE" ] || return 33
  [ -f "$MULTI" ] && [ ! -L "$MULTI" ] || return 33
  mv "$MULTI" "$OUTFILE" || return 23
  rm -f "$MULTI.aria2__temp" "$MULTI.progress" "$MULTI.progress.tmp"
  return 0
}
run_multi() {
  profile=$1
  valid_hash && multi_safe || return 33
  [ "$GUARDED" = guarded ] && [ "$PERSIST" = persistent ] || return 33
  [ ! -e "$OUTFILE" ] || return 33
  # Recover a completed staging file only by checking the full digest.
  # Never use aria2's contiguous --continue without native control data.
  if [ -s "$MULTI" ] && [ ! -s "$MULTI.aria2" ]; then
    run_fg sh -c 'sum=$(sha256sum "$1") || exit 33; [ "${sum%% *}" = "$2" ]' aria-recover "$MULTI" "$(printf '%s' "$FETCH_ARIA_SHA256" | tr A-F a-f)"
    rc=$?
    [ "$rc" = 0 ] && { commit_multi; return $?; }
    case "$rc" in 76|78|143) return "$rc";; esac
    return 33
  fi
  if [ ! -s "$MULTI" ] && [ -e "$MULTI.aria2" ]; then return 33; fi
  while :; do
    [ ! -e "$PIDFILE.stop" ] || return 143
    ftrace "backend privado aria2 paralelo conexões=$profile"
    run_fg "$bin" --no-conf --disable-ipv6="$ipv6_off" --check-certificate=true --ca-certificate="$ca" \
      --allow-overwrite=true --auto-file-renaming=false --file-allocation=none \
      --continue=true --always-resume=true --split="$profile" --max-connection-per-server="$profile" \
      --min-split-size=4M --piece-length=1M --allow-piece-length-change=false --disk-cache=8M \
      --auto-save-interval=2 --stream-piece-selector=inorder --max-tries=1 --timeout=30 \
      --check-integrity=true --checksum="sha-256=$FETCH_ARIA_SHA256" \
      --summary-interval=1 --show-console-readout=true --human-readable=false --enable-color=false \
      --truncate-console-readout=false --user-agent="$UA" --dir="$(dirname "$MULTI")" --out="$(basename "$MULTI")" "$URL"
    rc=$?
    if [ "$rc" = 0 ]; then
      [ ! -e "$MULTI.aria2" ] || return 33
      commit_multi; return $?
    fi
    case "$rc" in 76|78|143|137|130) return "$rc";; esac
    if [ -s "$MULTI" ] && [ -s "$MULTI.aria2" ]; then
      case "$profile" in 8) profile=4;; 4) profile=2;; 2) profile=1;; *) return 33;; esac
      ftrace "aria2 redução após falha rc=$rc para $profile"
    elif [ ! -s "$MULTI" ] && [ ! -e "$MULTI.aria2" ] && [ ! -e "$MULTI.aria2__temp" ]; then
      rm -f "$MULTI" "$MULTI.progress" "$MULTI.progress.tmp"
      return 1
    else
      return 33
    fi
  done
}
# Only the private build kit is eligible. Never execute a PATH namesake.
try_aria() {
  [ "$STRICT_TLS" != 1 ] && [ "$PERSIST" = persistent ] && [ ! -s "$OUTFILE" ] || return 1
  # A previous Aria2 session must not be restored into a new empty file.
  [ ! -e "$OUTFILE.aria2" ] && [ ! -L "$OUTFILE.aria2" ] || return 1
  case "$URL" in https://*) ;; *) return 1;; esac
  case "$(uname -m)" in aarch64|arm64) ;; *) return 1;; esac
  bd=$(CDPATH='' cd "$(dirname "$0")" && pwd -P) || return 1
  bin="$bd/aria2c-arm64"
  [ -f "$bin" ] && [ ! -L "$bin" ] && [ -x "$bin" ] || return 1
  [ -s "$bd/../licenses/ARIA2-COPYING.txt" ] && [ -s "$bd/../licenses/ARIA2-BUILD.txt" ] || return 1
  expected=$(awk '$2=="aria2c-arm64"{print $1}' "$bin.sha256" 2>/dev/null)
  [ "${#expected}" = 64 ] && [ "$(sha256sum "$bin" | awk '{print $1}')" = "$expected" ] || return 1
  ca=
  for cert in /etc/ssl/certs/ca-certificates.crt /etc/ssl/cert.pem /etc/pki/tls/certs/ca-bundle.crt; do
    if [ -s "$cert" ]; then ca="$cert"; break; fi
  done
  [ -n "$ca" ] || return 1
  "$bin" --no-conf --version 2>/dev/null | grep -q HTTPS || return 1
  if multi_pending; then
    run_multi 2; return $?
  fi
  profile=$(auto_profile) || profile=1
  if [ "$profile" != 1 ]; then
    run_multi "$profile"; return $?
  fi
  ftrace "backend privado aria2"
  run_fg "$bin" --no-conf --disable-ipv6="${ipv6_off}" --check-certificate=true --ca-certificate="$ca" \
    --allow-overwrite=true --auto-file-renaming=false --file-allocation=none --split=1 \
    --max-connection-per-server=1 --stream-piece-selector=inorder --max-tries=1 --timeout=30 \
    --summary-interval=0 --user-agent="$UA" --dir="$(dirname "$OUTFILE")" --out="$(basename "$OUTFILE")" "$URL"
  rc=$?
  [ "$rc" = 0 ] && return 0
  case "$rc" in 76|78|143) return "$rc";; esac
  return 1
}
ipv6_off=false
if [ "${FETCH_IPV4:-0}" = 1 ]; then ipv6_off=true; fi
if ! multi_safe; then echo 33 > "$RCFILE"; exit 33; fi
try_aria
aria_rc=$?
case "$aria_rc" in
  0|23|33|76|78|130|137|143) echo "$aria_rc" > "$RCFILE"; exit "$aria_rc";;
esac
# An unavailable native backend must not expose a sparse partial to curl.
if multi_pending; then echo 33 > "$RCFILE"; exit 33; fi

ATTEMPT=0
FLAGS=""
RC=1
while [ $ATTEMPT -lt "$TRIES" ]; do
  ATTEMPT=$((ATTEMPT + 1))
  if [ -e "$PIDFILE.stop" ]; then RC=143; break; fi
  run_dl "$FLAGS"
  RC=$?
  [ $RC -eq 0 ] && break
  # cancelado (SIGTERM/SIGKILL)
  if [ $RC -eq 143 ] || [ $RC -eq 137 ] || [ $RC -eq 130 ] || [ $RC -eq 76 ] || [ $RC -eq 78 ]; then break; fi
  if [ "$STRICT_TLS" != 1 ] && is_tls_error "$RC" && [ -z "$FLAGS" ]; then
    echo "[fetch] erro TLS ($RC); tentando novamente sem verificar certificado" >&2
    FLAGS="-k"
    continue
  fi
  # 33 = servidor nao aceita retomar: recomeca do zero
  if [ "$PERSIST" = persistent ] && [ "$RC" -eq 33 ]; then break; fi
  if [ $RC -eq 33 ]; then rm -f "$OUTFILE"; continue; fi
  # quedas de conexao/tempo esgotado: tenta retomar
  case "$RC" in 7|18|28|52|55|56|92|4) sleep 2; continue ;; esac
  break
done

# curl falhou de um jeito que nao e de rede (versao antiga, opcao nao
# suportada...): uma ultima tentativa com o wget, se existir
if [ "$STRICT_TLS" != 1 ] && [ $RC -ne 0 ] && [ $RC -ne 143 ] && [ $RC -ne 137 ] && [ $RC -ne 130 ] && [ $RC -ne 76 ] && [ $RC -ne 78 ] && have curl && have wget && { [ "$PERSIST" != persistent ] || [ ! -s "$OUTFILE" ]; }; then
  echo "[fetch] curl falhou ($RC); tentando com o wget" >&2
  rm -f "$OUTFILE"
  run_fg wget $V4W -q -T 30 --no-check-certificate -U "$UA" -O "$OUTFILE" "$URL"
  RC=$?
fi

# Curl may finish a partial originally written by Aria2. Its control file
# is obsolete only after success and after the guarded writer has exited.
# Pause/failure leave the partial untouched; deliberate discard uses Partial.drop.
if [ "$RC" -eq 0 ] && [ "$PERSIST" = persistent ] && [ "$GUARDED" = guarded ] && [ "$LOCK_KEEP" = 0 ]; then
  if [ -f "$OUTFILE.aria2" ] && [ ! -L "$OUTFILE.aria2" ]; then
    if rm -f "$OUTFILE.aria2"; then ftrace "controle aria2 removido"; else ftrace "controle aria2 nao removido"; fi
  fi
fi
ftrace "fim: codigo $RC"
echo "$RC" > "$RCFILE"
exit "$RC"
