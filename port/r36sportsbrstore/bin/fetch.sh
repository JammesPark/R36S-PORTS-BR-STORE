#!/bin/sh
# R36SPORTSBR STORE - auxiliar de download (curl com fallback para wget)
#
# Uso:
#   fetch.sh get  URL SAIDA ARQ_PID ARQ_RC [MAX_SEGUNDOS]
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

MODE="$1"
URL="${2:-}"
UA="Mozilla/5.0 (R36SPORTSBR-STORE/BETA)"


have() { command -v "$1" >/dev/null 2>&1; }

# Bundled binary is copied into a private executable directory: SD cards may
# be mounted noexec. Verify its packaged digest before running it.
ARIA=""
ARIA_ORIGIN=""
ARIA_CA=""
ARIA_TMP=""
REPORT_DIR=""
clean_aria() {
  if [ -n "$ARIA_TMP" ]; then rm -rf -- "$ARIA_TMP"; ARIA_TMP=""; fi
}
select_aria() {
  ARIA=""; ARIA_ORIGIN=""; ARIA_CA=""
  case "$(uname -m)" in
    aarch64|arm64)
      bd=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
      if [ -f "$bd/aria2c-arm64" ] && [ ! -L "$bd/aria2c-arm64" ] &&
         [ -f "$bd/aria2c-arm64.sha256" ] && [ ! -L "$bd/aria2c-arm64.sha256" ] && have sha256sum; then
        for ca in /etc/ssl/certs/ca-certificates.crt /etc/ssl/cert.pem /etc/pki/tls/certs/ca-bundle.crt; do
          if [ -s "$ca" ]; then ARIA_CA="--ca-certificate=$ca"; break; fi
        done
        if [ -n "$ARIA_CA" ]; then
          for base in /tmp /dev/shm; do
            ARIA_TMP=$(umask 077; mktemp -d "$base/r36s-ports-aria2.XXXXXXXX" 2>/dev/null) || continue
            if cp -- "$bd/aria2c-arm64" "$ARIA_TMP/aria2c-arm64" &&
               (cd "$ARIA_TMP" && sha256sum -c "$bd/aria2c-arm64.sha256" >/dev/null 2>&1) &&
               chmod 700 "$ARIA_TMP/aria2c-arm64" &&
               OPENSSL_CONF=/dev/null OPENSSL_MODULES=/nonexistent "$ARIA_TMP/aria2c-arm64" --version >/dev/null 2>&1; then
              ARIA="$ARIA_TMP/aria2c-arm64"; ARIA_ORIGIN="bundled"; return 0
            fi
            clean_aria
          done
        fi
      fi ;;
  esac
  ARIA_CA=""
  # Native fallback must pass the same local HTTPS/downgrade tests.
  # Stock builds that permit HTTP redirects are intentionally rejected.
  if have aria2c && have python3 && have openssl; then
    candidate=$(command -v aria2c)
    probe="$(dirname "$0")/aria2_https_probe.py"
    if [ -f "$probe" ] && "$candidate" --version >/dev/null 2>&1 &&
       python3 "$probe" "$candidate" >/dev/null 2>&1; then
      ARIA="$candidate"; ARIA_ORIGIN="system"; return 0
    fi
  fi
  return 1
}
trap 'clean_aria; if [ -n "$REPORT_DIR" ]; then rm -rf -- "$REPORT_DIR"; fi' 0
if [ "$MODE" = "aria2-status" ]; then
  if select_aria; then printf '%s\n' "$ARIA_ORIGIN"; exit 0; fi
  printf 'unavailable\n'; exit 1
fi


case "$URL" in https://*) ;; *) exit 2 ;; esac


if [ "$MODE" = "head" ]; then
  if have curl; then
    OUT=$(curl -q --proto '=https' --proto-redir '=https' -sIL --max-time 20 -A "$UA" "$URL" 2>/dev/null)
    echo "$OUT" | tr -d '\r' | grep -i '^content-length:' | tail -n 1 | awk '{print $2}'
  elif have wget; then
    wget --no-config --max-redirect=0 --spider -S -T 20 -U "$UA" "$URL" 2>&1 | tr -d '\r' \
      | grep -i 'content-length:' | tail -n 1 | awk '{print $2}'
  fi
  exit 0
fi

if [ "$MODE" = "part" ]; then
  OUTFILE="$3"
  BYTES="${4:-262144}"
  LAST=$((BYTES - 1))
  rm -f "$OUTFILE"
  if have curl; then
    curl -q --proto '=https' --proto-redir '=https' -L -s --connect-timeout 20 --max-time 40 -r "0-$LAST" -A "$UA" "$URL" 2>/dev/null | head -c "$BYTES" > "$OUTFILE"
  elif have wget; then
    wget --no-config --max-redirect=0 -q -O - -T 30 -U "$UA" "$URL" 2>/dev/null | head -c "$BYTES" > "$OUTFILE"
  fi
  [ -s "$OUTFILE" ] && exit 0
  exit 1
fi

if [ "$MODE" != "get" ]; then
  echo "modo invalido" >&2
  exit 2
fi

OUTFILE="$3"
PIDFILE="$4"
RCFILE="$5"
MAXT="${6:-0}"

rm -f "$RCFILE" "$PIDFILE"
CPID=""
mkdir -p "$(dirname "$OUTFILE")" 2>/dev/null

finish() {
  printf "%s\n" "$1" > "$RCFILE.tmp" && mv -f "$RCFILE.tmp" "$RCFILE"
}
trap 'if [ -n "$CPID" ]; then kill "$CPID" 2>/dev/null; wait "$CPID" 2>/dev/null; fi; rm -f "$PIDFILE"; finish 143; exit 143' TERM INT

engine() {
  case "$RCFILE" in /tmp/r36s-*-download.*/rc) printf '%s\n' "$1" > "$RCFILE.engine";; esac
  printf '[fetch] downloader=%s\n' "$1"
}

run_dl() {
  # Roda em segundo plano e espera, para que o PID
  # gravado seja o do curl/wget (assim o cancelamento interrompe de verdade).
  if have curl; then
    engine curl
    if [ "$MAXT" -gt 0 ] 2>/dev/null; then MT="--max-time $MAXT"; else MT=""; fi
    if [ -s "$OUTFILE" ]; then RESUME="-C -"; else RESUME=""; fi
    # shellcheck disable=SC2086
    curl -q --proto '=https' --proto-redir '=https' -L -f -s -S --connect-timeout 20 --speed-limit 1 --speed-time 60 $MT $RESUME \
      -A "$UA" -o "$OUTFILE" "$URL" 2>/dev/null &
  elif have wget; then
    engine wget
    # shellcheck disable=SC2086
    wget --no-config --max-redirect=0 -q -c -T 30 -U "$UA" -O "$OUTFILE" "$URL" 2>/dev/null &
  else
    finish 127
    exit 127
  fi
  CPID=$!
  if ! printf '%s\n' "$CPID" > "$PIDFILE"; then kill -TERM "$CPID" 2>/dev/null; wait "$CPID" 2>/dev/null; finish 23; exit 23; fi
  wait "$CPID"
  RESULT=$?
  CPID=""
  rm -f "$PIDFILE"
  return "$RESULT"
}

# Experimental: only the ports installer requests segmented downloads.
# Keep random-access data separate from OUTFILE until explicit success.
CONNECTIONS="${7:-1}"
case "$CONNECTIONS" in 2|4) ;; *) CONNECTIONS=1 ;; esac
ARIA=""
if [ "$CONNECTIONS" -gt 1 ] && [ ! -e "$OUTFILE" ]; then
  case "$URL" in
    https://*) select_aria || : ;;
  esac
fi
if [ -n "$ARIA" ]; then
  ADIR="$OUTFILE.accel"
  AMARK="$RCFILE.aria2"
  if mkdir "$ADIR" && printf '1\n' > "$AMARK"; then
    # Bundled build has BitTorrent/Metalink compiled out; those flags are
    # recognized only on full system builds.
    ARIA_EXTRA=""
    # Apply bundled OpenSSL settings only inside the child process.
    if [ "$ARIA_ORIGIN" = bundled ]; then
      ARIA_ENV="OPENSSL_CONF=/dev/null OPENSSL_MODULES=/nonexistent"
    else
      ARIA_ENV=""
      # System builds may omit these protocols at compile time.
      features=$("$ARIA" --version 2>/dev/null)
      case "$features" in *BitTorrent*) ARIA_EXTRA="--follow-torrent=false";; esac
      case "$features" in *Metalink*) ARIA_EXTRA="$ARIA_EXTRA --follow-metalink=false";; esac
    fi
    engine "aria2-$ARIA_ORIGIN"
    # The console output can contain signed URLs. Persist only a numeric
    # completed-byte counter; a segmented file's length is not progress.
    REPORT_DIR=$(umask 077; mktemp -d /tmp/r36s-aria-report.XXXXXXXX) || exit 23
    mkfifo "$REPORT_DIR/output" || exit 23
    LC_ALL=C awk -v RS='[\r\n]' -v dest="$RCFILE.progress" '
      match($0,/[0-9]+B?\/[0-9]+B?\(/) {
        n=substr($0,RSTART,RLENGTH); sub(/[^0-9].*/,"",n);
        print n > dest; close(dest)
      }' < "$REPORT_DIR/output" &
    reporter=$!
    env $ARIA_ENV "$ARIA" $ARIA_CA $ARIA_EXTRA --no-conf=true --enable-rpc=false \
      --check-certificate=true --no-netrc=true --file-allocation=none --enable-mmap=false \
      --auto-file-renaming=false --allow-overwrite=false --continue=false \
      --max-concurrent-downloads=1 --max-connection-per-server="$CONNECTIONS" --split="$CONNECTIONS" \
      --min-split-size=8M --connect-timeout=20 --timeout=30 --lowest-speed-limit=1 \
      --max-tries=2 --retry-wait=3 --human-readable=false --enable-color=false \
      --summary-interval=1 --show-console-readout=true --download-result=hide \
      --user-agent="$UA" --dir="$ADIR" --out=payload -- "$URL" > "$REPORT_DIR/output" 2>&1 &
    CPID=$!
    if ! printf '%s\n' "$CPID" > "$PIDFILE"; then kill -TERM "$CPID" 2>/dev/null; wait "$CPID" 2>/dev/null; finish 23; exit 23; fi
    wait "$CPID"
    RC=$?
    wait "$reporter" || :
    CPID=""
    rm -f "$PIDFILE"
    if [ "$RC" -eq 0 ] && [ -s "$ADIR/payload" ] && [ ! -e "$ADIR/payload.aria2" ]; then
      if mv "$ADIR/payload" "$OUTFILE"; then
        rm -rf "$ADIR"
        rm -f "$AMARK"
        finish 0
        exit 0
      fi
      finish 23
      exit 23
    fi
    case "$RC" in
      3|24) finish 22; exit 22 ;;
      9) finish 23; exit 23 ;;
      130|137|143) finish "$RC"; exit "$RC" ;;
    esac
    # Never resume curl from a sparse segmented file.
    rm -rf "$ADIR" || { finish 23; exit 23; }
    rm -f "$AMARK" || { finish 23; exit 23; }
    echo "[fetch] aria2 unavailable or failed; restarting with conventional downloader" >&2
  else
    finish 23
    exit 23
  fi
fi

ATTEMPT=0
RC=1
while [ $ATTEMPT -lt 4 ]; do
  ATTEMPT=$((ATTEMPT + 1))
  run_dl
  RC=$?
  [ $RC -eq 0 ] && break
  # cancelado (SIGTERM/SIGKILL)
  if [ $RC -eq 143 ] || [ $RC -eq 137 ] || [ $RC -eq 130 ]; then break; fi
  # 33 = servidor nao aceita retomar: recomeca do zero
  if [ $RC -eq 33 ]; then rm -f "$OUTFILE"; continue; fi
  # quedas de conexao/tempo esgotado: tenta retomar
  case "$RC" in 7|18|28|52|55|56|92|4) sleep 2; continue ;; esac
  break
done

finish "$RC"
exit "$RC"
