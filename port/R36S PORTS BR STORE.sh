#!/bin/bash
# =============================================================================
#  R36SPORTSBR STORE (BETA) - launcher
#  Ports para o R36S (dArkOS / ArkOS e derivados).
#  Usa o runtime LOVE 11.5 do PortMaster, do mesmo jeito que o KMP.
# =============================================================================

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
XDG_DATA_HOME_ORIG="$XDG_DATA_HOME"
# ambiente original do sistema (usado ao iniciar um port pelo hub)
BR_LD_SET=${LD_LIBRARY_PATH+1}; BR_LD_ORIG="$LD_LIBRARY_PATH"
# Preserve the native firmware library environment for Wi-Fi subprocesses.
export R36SBR_NATIVE_LD_CAPTURED=1
export R36SBR_NATIVE_LD_SET="$BR_LD_SET"
export R36SBR_NATIVE_LD_PATH="$BR_LD_ORIG"
BR_SDL_SET=${SDL_GAMECONTROLLERCONFIG+1}; BR_SDL_ORIG="$SDL_GAMECONTROLLERCONFIG"

SCRIPT_REAL=$(readlink -f -- "${BASH_SOURCE[0]}" 2>/dev/null || printf '%s' "${BASH_SOURCE[0]}")
SCRIPT_PARENT=$(dirname -- "$SCRIPT_REAL")
# On split layouts the launcher lives next to the conventional data directory.
APPLICATION_PARENT="$SCRIPT_PARENT"
if [ "${SCRIPT_PARENT##*/}" = "ports_scripts" ] &&
   [ -f "${SCRIPT_PARENT%/*}/ports/r36sportsbrstore/game.love" ]; then
  APPLICATION_PARENT="${SCRIPT_PARENT%/*}/ports"
fi
controlfolder=""
for pm_dir in /opt/system/Tools/PortMaster /opt/tools/PortMaster "$XDG_DATA_HOME/PortMaster" "$SCRIPT_PARENT/PortMaster" "$APPLICATION_PARENT/PortMaster" /roms/ports/PortMaster /roms2/ports/PortMaster /storage/roms/ports/PortMaster /storage/roms2/ports/PortMaster /userdata/roms/ports/PortMaster /storage/games-internal/roms/ports/PortMaster /storage/games-external/roms/ports/PortMaster /run/archr/card2/ports/PortMaster /run/archr/roms2/ports/PortMaster /storage/games-external/ports/PortMaster; do
  if [ -f "$pm_dir/control.txt" ]; then controlfolder="$pm_dir"; break; fi
done
controlfolder=${controlfolder:-/roms/ports/PortMaster}

HAS_PM=0
if [ -f "$controlfolder/control.txt" ]; then
  source "$controlfolder/control.txt"
  [ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
  if declare -F get_controls >/dev/null; then get_controls; fi
  HAS_PM=1
fi

# A loja usa o mesmo cartao onde o launcher foi realmente colocado.
# PortMaster pode indicar outro cartao em control.txt; nao confundir essa opcao
# com o local onde a propria loja esta instalada.
directory=${directory:-roms}
SCRIPT_REAL=$(readlink -f -- "${BASH_SOURCE[0]}" 2>/dev/null || true)
SCRIPT_PARENT=$(dirname -- "$SCRIPT_REAL")
if [ -n "$SCRIPT_REAL" ] && [ -d "$SCRIPT_PARENT/r36sportsbrstore" ]; then
  PORTSD="$SCRIPT_PARENT"
elif [ -f "$APPLICATION_PARENT/r36sportsbrstore/game.love" ]; then
  PORTSD="$APPLICATION_PARENT"
else
  PORTSD="/$directory/ports"
fi
GAMEDIR="$PORTSD/r36sportsbrstore"
CONFDIR="$GAMEDIR/conf"

mkdir -p "$CONFDIR" "$GAMEDIR/tmp"
cd "$GAMEDIR" || exit 1

> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
echo "[launcher] R36SPORTSBR STORE BETA - $(date)"
echo "[launcher] GAMEDIR=$GAMEDIR  PortMaster=$HAS_PM ($controlfolder)"
# Prefer PortMaster firmware metadata, then standard os-release; no required .OS.
if [ -z "${CFW_NAME:-}" ] && [ -r /etc/os-release ]; then
  CFW_NAME=$(sed -n 's/^ID=//p' /etc/os-release | head -n 1 | tr -d '"')
fi
DEVICE_ARCH=${DEVICE_ARCH:-$(uname -m)}

# BEGIN R36S runtime compatibility
# Never install system libraries or add an empty/current-directory search path.
r36s_add_libpath() {
  [ -n "$1" ] && [ -d "$1" ] || return 0
  case "$1" in *:*) return 0 ;; esac
  case ":$R36S_LIBPATH:" in *":$1:"*) return 0 ;; esac
  R36S_LIBPATH="$R36S_LIBPATH${R36S_LIBPATH:+:}$1"
}
r36s_add_existing_paths() {
  local rest="$1" item
  while [ -n "$rest" ]; do
    item="${rest%%:*}"
    case "$item" in /*) r36s_add_libpath "$item" ;; esac
    case "$rest" in *:*) rest="${rest#*:}" ;; *) break ;; esac
  done
}
r36s_probe_love() {
  local binary="$1" paths="$2" report rc
  [ -f "$binary" ] && [ -x "$binary" ] || { echo "[runtime] Not executable: $binary"; return 1; }
  if command -v ldd >/dev/null 2>&1; then
    report=$(LD_LIBRARY_PATH="$paths" ldd "$binary" 2>&1)
    printf '[runtime] ldd %s:\n%s\n' "$binary" "$report"
    # Skip an impossible primary probe on the affected firmware only.
    case "${CFW_NAME:-}:${3:-}" in
      AmberELEC:primary|AmberElec:primary|amberelec:primary)
        if printf '%s\n' "$report" | grep -Eq '^[[:space:]]*libtheoradec\.so\.1[[:space:]]*=>[[:space:]]*not found[[:space:]]*$'; then
          echo "[runtime] Skipping failed version probe: codec missing (ldd)"
          return 1
        fi ;;
    esac
  fi
  if command -v timeout >/dev/null 2>&1; then
    report=$(LD_LIBRARY_PATH="$paths" timeout 10 "$binary" --version 2>&1); rc=$?
  else
    report=$(LD_LIBRARY_PATH="$paths" "$binary" --version 2>&1); rc=$?
  fi
  printf '[runtime] Version probe rc=%s: %s\n' "$rc" "$report"
  [ "$rc" -eq 0 ] && printf '%s\n' "$report" | grep -Eq '(^|[^0-9])11\.5([^0-9.]|$)'
}
r36s_check_compat() {
  local dir="$1" expected name actual
  [ -r "$dir/SHA256SUMS.txt" ] && command -v sha256sum >/dev/null 2>&1 || return 1
  for name in libtheoradec.so.1 libogg.so.0; do
    [ -f "$dir/$name" ] && [ ! -L "$dir/$name" ] || return 1
    expected=$(awk -v n="$name" '$2==n { print $1 }' "$dir/SHA256SUMS.txt")
    [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] || return 1
    actual=$(sha256sum "$dir/$name") || return 1
    [ "${actual%% *}" = "$expected" ] || return 1
  done
}
r36s_select_love() {
  local system_love runtime_dir arch pm_paths
  R36S_LOVE_BINARY=""
  R36S_LIBPATH=""
  arch="${DEVICE_ARCH:-$(uname -m)}"
  case "$arch" in arm64) arch=aarch64 ;; esac
  echo "[runtime] Firmware=${CFW_NAME:-unknown} Arch=$arch GLIBC=${CFW_GLIBC:-unknown}"
  if [ "$HAS_PM" = 1 ] && [ -f "$controlfolder/runtimes/love_11.5/love.txt" ]; then
    runtime_dir="$controlfolder/runtimes/love_11.5"
    pm_paths="${LD_LIBRARY_PATH:-}"
    unset LOVE_BINARY LOVE_RUN LOVE_GPTK
    # PortMaster sets the executable and runtime location; its documented
    # LOVE_RUN is env LD_LIBRARY_PATH=runtime:existing executable.
    if source "$runtime_dir/love.txt"; then
    r36s_add_libpath "$runtime_dir/libs.$arch"
    r36s_add_libpath "$GAMEDIR/libs.$arch"
    r36s_add_existing_paths "$pm_paths"
    r36s_add_existing_paths "${LD_LIBRARY_PATH:-}"
    r36s_add_libpath "$controlfolder/libs.$arch"
    r36s_add_libpath "$controlfolder/libs/$arch"
    r36s_add_libpath "$controlfolder/libs"
    if r36s_probe_love "${LOVE_BINARY:-}" "$R36S_LIBPATH" primary; then
      R36S_LOVE_BINARY="$LOVE_BINARY"
      return 0
    fi
    # Private fallback is restricted to the reported firmware/architecture.
    # Do not shadow a functioning PortMaster runtime on other firmware.
    case "$CFW_NAME:$arch" in
      AmberELEC:aarch64|AmberElec:aarch64|amberelec:aarch64)
        if r36s_check_compat "$GAMEDIR/runtime-compat/aarch64"; then
          r36s_add_libpath "$GAMEDIR/runtime-compat/aarch64"
        else
          echo "[runtime] Private codec bundle missing or invalid"
        fi
        if [[ ":$R36S_LIBPATH:" == *":$GAMEDIR/runtime-compat/aarch64:"* ]] && r36s_probe_love "${LOVE_BINARY:-}" "$R36S_LIBPATH"; then
          R36S_LOVE_BINARY="$LOVE_BINARY"
          echo "[runtime] Using private AmberELEC compatibility libraries"
          return 0
        fi ;;
    esac
    else
      echo "[runtime] PortMaster love.txt failed; checking firmware LÖVE"
    fi
    LD_LIBRARY_PATH="$pm_paths"
  fi
  # A firmware-provided LÖVE is a safe fallback only if it is 11.5 and starts.
  system_love=$(command -v love 2>/dev/null) || system_love=""
  R36S_LIBPATH=""
  r36s_add_existing_paths "$BR_LD_ORIG"
  if [ -n "$system_love" ] && r36s_probe_love "$system_love" "$R36S_LIBPATH"; then
    R36S_LOVE_BINARY="$system_love"
    LOVE_GPTK=$(basename "$system_love")
    echo "[runtime] Using firmware LÖVE 11.5"
    return 0
  fi
  echo "[runtime] No working LÖVE 11.5. Update PortMaster or install the validated private package."
  return 1
}
r36s_privileged() {
  if [ "$(id -u)" = 0 ]; then "$@"
  elif command -v sudo >/dev/null 2>&1; then sudo -n "$@"
  else "$@"; fi
}
# END R36S runtime compatibility

# AmberELEC owns gamelist metadata until its frontend exits. Never write it
# from the live store. No privilege escalation is attempted for this repair.
AMBER_COVER_PENDING=0
AMBER_COVER_HELPER="$GAMEDIR/bin/es_cover_amberelec.py"
case "${CFW_NAME:-}" in
  AmberELEC|AmberElec|amberelec)
    export R36SBR_AMBER_COVER_MANAGED=1
    if command -v python3 >/dev/null 2>&1 && [ -f "$AMBER_COVER_HELPER" ] && [ ! -L "$AMBER_COVER_HELPER" ]; then
      python3 "$AMBER_COVER_HELPER" prepare "$PORTSD" "$GAMEDIR"
      [ "$?" = 10 ] && AMBER_COVER_PENDING=1
    fi ;;
esac


# Dados do app (cache do catalogo, capas, registro de instalados)
export XDG_DATA_HOME="$CONFDIR"

# Informacoes que o app usa para saber onde instalar
export R36SBR_XDG_ORIG="$XDG_DATA_HOME_ORIG"
[ -d "$controlfolder" ] && export R36SBR_PM_DIR="$controlfolder"
export R36SBR_DIR="$GAMEDIR"
export R36SBR_PORTS_DIR="$PORTSD"

# Batch stale command cleanup into one process; no change to the OTA journal.
rm -f -- "$CONFDIR/.restart_es" "$CONFDIR/.run_tool" "$CONFDIR/.run_port" "$CONFDIR/.run_game" "$CONFDIR/.power" "$CONFDIR/.es_theme" "$CONFDIR/.restart_app"

# -----------------------------------------------------------------------------
# Atualizacoes da loja (Configuracoes > Downloads e atualizacoes > Atualizacoes)
# O app grava um diario em backups/.journal:
#   state=applying -> a instalacao foi interrompida no meio: restaura o backup
#   state=pending  -> instalada; ao abrir, vira "booting"
#   state=booting  -> se o app fechar sem confirmar que abriu, restaura o backup
# So arquivos da loja ("R36S PORTS BR STORE.sh" e r36sportsbrstore/...) sao tocados.
# -----------------------------------------------------------------------------
UPD_J="$GAMEDIR/backups/.journal"
upd_get() { sed -n "s/^$1=//p" "$UPD_J" 2>/dev/null | head -n 1; }
upd_safe_rel() {
  case "$1" in ""|/*|*..*|*\\*) return 1 ;; esac
  case "$1" in "R36S PORTS BR STORE.sh"|"R36SPORTSBR STORE.sh") return 0 ;;
    r36sportsbrstore/*) ;;
    *) return 1 ;;
  esac
  rel_top=${1#r36sportsbrstore/}
  rel_top=${rel_top%%/*}
  rel_top=$(printf '%s' "$rel_top" | tr '[:upper:]' '[:lower:]')
  case "$rel_top" in conf|tmp|logs|gravacoes|update|backups|bios|bios_url.txt|senhas.txt|catalog.json|catalog_url.txt|update_url.txt|log.txt|stats_url.txt|themes_url.txt|es_themes_url.txt|runtimes_url.txt|libs.*) return 1 ;; esac
  return 0
}
upd_safe_dest() {
  check="$PORTSD/$1"
  while [ "$check" != "$PORTSD" ]; do
    [ ! -L "$check" ] || return 1
    check=$(dirname "$check")
  done
}
upd_restore() {
  id="$1"
  case "$id" in ""|.|..|*[!A-Za-z0-9._-]*) return 1 ;; esac
  B="$GAMEDIR/backups/$id"
  [ -d "$B/files" ] && [ -f "$B/added.txt" ] && [ -s "$B/meta.json" ] || return 1
  list=$(mktemp) || return 1
  if ! ( cd "$B/files" && find . -type f ) > "$list"; then rm -f "$list"; return 1; fi
  # Validate all paths before touching any file.
  while IFS= read -r rel; do
    rel="${rel#./}"
    if ! upd_safe_rel "$rel" || ! upd_safe_dest "$rel"; then rm -f "$list"; return 1; fi
  done < "$list"
  while IFS= read -r rel; do
    if ! upd_safe_rel "$rel" || ! upd_safe_dest "$rel"; then rm -f "$list"; return 1; fi
  done < "$B/added.txt"
  while IFS= read -r f; do
    rel="${f#./}"; dst="$PORTSD/$rel"
    if ! mkdir -p "$(dirname "$dst")" || ! cp -p "$B/files/$rel" "$dst.r36sbr_restore" || ! mv -f "$dst.r36sbr_restore" "$dst"; then
      rm -f "$list" "$dst.r36sbr_restore"; return 1
    fi
    case "$rel" in *.sh|r36sportsbrstore/bin/*) chmod +x "$dst" 2>/dev/null || { rm -f "$list"; return 1; } ;; esac
  done < "$list"
  rm -f "$list"
  while IFS= read -r rel; do
    rm -f -- "$PORTSD/$rel" || return 1
  done < "$B/added.txt"
  sync
}
upd_recover() {
  UPD_ID=$(upd_get backup)
  echo "[launcher] Atualizacao: restaurando a versao anterior (backup $UPD_ID; motivo: $1)"
  if upd_restore "$UPD_ID"; then
    { echo "from=$(upd_get from)"; echo "to=$(upd_get to)"; echo "package=$(upd_get package)"; echo "reason=$1"; } > "$GAMEDIR/backups/.last_recovery"
    rm -f "$UPD_J"
    sync
    return 0
  fi
  echo "[launcher] Atualizacao: recuperacao falhou; diario e backup preservados"
  return 1
}
# R36 Hub OS (menu de recuperacao): volta para o ultimo backup feito antes de
# uma atualizacao do hub e sai, sem abrir o app
if [ "$1" = "--restaurar-ultimo-backup" ]; then
  LAST_B=$(ls -1dt "$GAMEDIR"/backups/*/ 2>/dev/null | head -n 1)
  LAST_ID=$(basename "${LAST_B%/}" 2>/dev/null)
  if [ -n "$LAST_ID" ] && upd_restore "$LAST_ID"; then
    rm -f "$UPD_J"
    echo "Versao anterior restaurada (backup $LAST_ID)."
    exit 0
  fi
  echo "Nenhum backup de atualizacao encontrado."
  exit 1
fi

case "$(upd_get state)" in
  applying) upd_recover "instalacao interrompida" || exit 1 ;;
  booting) upd_recover "a versao nova nao abriu" || exit 1 ;;
esac
UPD_RETRY=0

# Internal OTA relaunch on ArchR must stay within the same runemu session.
# Only a pending journal or an explicit app-restart marker qualifies.
archr_internal_restart() {
  case "${CFW_NAME,,}" in archr|arch-r) ;; *) return 1 ;; esac
  local state="$1"
  [ "$state" != booting ] || return 1
  if [ "$state" != pending ] && [ ! -f "$CONFDIR/.restart_app" ]; then return 1; fi
  # Conflicting power/frontend requests must never survive an OTA restart.
  rm -f -- "$CONFDIR/.restart_app" "$CONFDIR/.power" "$CONFDIR/.restart_es" "$CONFDIR/.es_theme"
  echo "[launcher] ArchR: reinicio interno da loja; sem reiniciar sistema ou frontend"
  return 0
}
# Small, read-only diagnostic of the boot/session. Preserve one previous run.
archr_restart_log() {
  case "${CFW_NAME,,}" in archr|arch-r) ;; *) return 0 ;; esac
  printf '%s event=%s rc=%s boot_id=%s uptime=%s journal=%s\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "${2:--}" \
    "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)" \
    "$(cut -d' ' -f1 /proc/uptime 2>/dev/null)" "$(upd_get state)" \
    >> "$GAMEDIR/logs/archr_restart.txt"
}
case "${CFW_NAME,,}" in
  archr|arch-r)
    mkdir -p "$GAMEDIR/logs"
    if [ -f "$GAMEDIR/logs/archr_restart.txt" ]; then
      mv -f "$GAMEDIR/logs/archr_restart.txt" "$GAMEDIR/logs/archr_restart_previous.txt"
    fi
    archr_restart_log launcher_start ;;
esac

# O app pode pedir para abrir uma ferramenta externa (ex.: R36S Analog Tester).
# Ela roda com o app fechado (tela e controles livres) e, ao sair dela,
# o R36SPORTSBR STORE abre de novo, na tela de onde a ferramenta foi chamada.
while true; do

  # versao recem-instalada: esta abertura precisa ser confirmada pelo app
  if [ "$(upd_get state)" = "pending" ]; then
    sed -i 's/^state=pending$/state=booting/' "$UPD_J" 2>/dev/null
    sync
  fi

  if r36s_select_love; then
    (
      export LD_LIBRARY_PATH="$R36S_LIBPATH"
      if [ -n "${sdl_controllerconfig:-}" ]; then export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"; fi
      # ArchR's default PM helper matches app_id against the binary basename,
      # which is not necessarily the SDL window's actual app_id.
      # Preserve the original helper for dual-screen devices and other firmwares.
      archr_pid_fullscreen=0
      fullscreen_pid=""
      case "${CFW_NAME,,}" in
        archr|arch-r)
          if [ "${DEVICE_HAS_DUAL_SCREEN:-false}" != true ] \
            && { [ -n "${SWAYSOCK:-}" ] || [[ "${UI_SERVICE:-}" == *sway* ]]; } \
            && command -v python3 >/dev/null 2>&1 && command -v swaymsg >/dev/null 2>&1 \
            && [ -f "$GAMEDIR/bin/archr_fullscreen.py" ]; then
            archr_pid_fullscreen=1
          fi ;;
      esac
      if [ "$archr_pid_fullscreen" = 1 ]; then
        # Retain the dialog-close side effect of the ArchR PortMaster helper.
        if [ "$HAS_PM" = 1 ] && [ -n "${PM_PIPE:-}" ] && [ -e "$PM_PIPE" ] \
          && declare -F PortMasterDialogExit >/dev/null; then
          PortMasterDialogExit
        fi
      elif [ "$HAS_PM" = 1 ] && declare -F pm_platform_helper >/dev/null; then
        pm_platform_helper "$R36S_LOVE_BINARY"
      fi
      trap 'if [ -n "$fullscreen_pid" ]; then kill "$fullscreen_pid" 2>/dev/null || :; wait "$fullscreen_pid" 2>/dev/null || :; fi' EXIT
      if [ "$archr_pid_fullscreen" = 1 ]; then
        "$R36S_LOVE_BINARY" "$GAMEDIR/game.love" <&0 &
        love_pid=$!
        # Use the firmware's own Python and swaymsg library environment.
        (
          if [ -n "$BR_LD_SET" ]; then export LD_LIBRARY_PATH="$BR_LD_ORIG"; else unset LD_LIBRARY_PATH; fi
          exec python3 "$GAMEDIR/bin/archr_fullscreen.py" "$love_pid"
        ) &
        fullscreen_pid=$!
        wait "$love_pid"
      else
        "$R36S_LOVE_BINARY" "$GAMEDIR/game.love"
      fi
    )
    LOVE_RC=$?
  else
    LOVE_RC=127
  fi


  # O app fechou com erro (ex.: travou sem conseguir gravar o proprio registro):
  # guarda uma copia do log desta execucao em r36sportsbrstore/logs/
  if [ -n "$LOVE_RC" ] && [ "$LOVE_RC" != "0" ]; then
    mkdir -p "$GAMEDIR/logs"
    LOGF="$GAMEDIR/logs/erro_$(date +%Y%m%d_%H%M%S)_saida.txt"
    { echo "R36SPORTSBR STORE - o aplicativo fechou com o codigo $LOVE_RC"; echo "Data: $(date)"; echo "Sistema: $CFW_NAME  Arquitetura: $DEVICE_ARCH";
      echo "============================================================"; tail -n 200 "$GAMEDIR/log.txt"; } > "$LOGF" 2>/dev/null
    sed -i -E 's/(PASS |[Ss]enha[ =:]+|[Pp]assword[ =:]+|psk[ =:]+)[^ ]+/\1******/g' "$LOGF" 2>/dev/null
    echo "[launcher] Registro do erro salvo em $LOGF"
  fi
  LAST_LOVE_RC="${LOVE_RC:-0}"
  LOVE_RC=""
  archr_restart_log love_exit "$LAST_LOVE_RC"

  # Decide internal relaunch before PortMaster cleanup. A pending journal also
  # covers the old UI crashing after it successfully replaced game.love.
  if archr_internal_restart "$(upd_get state)"; then
    archr_restart_log ota_relaunch "$LAST_LOVE_RC"
    continue
  fi
  if [ "$HAS_PM" = 1 ] && declare -F pm_finish >/dev/null && [ "$LAST_LOVE_RC" != 127 ]; then pm_finish; fi

  # o app nao confirmou que a versao nova abriu: volta para a anterior e abre de novo
  if [ "$(upd_get state)" = "booting" ]; then
    if upd_recover "a versao nova fechou antes de abrir" && [ "$UPD_RETRY" = "0" ]; then
      UPD_RETRY=1
      continue
    fi
  fi

  # o app pediu para reiniciar (ex.: depois de instalar uma atualizacao)
  if [ -f "$CONFDIR/.restart_app" ]; then
    rm -f "$CONFDIR/.restart_app"
    echo "[launcher] Reiniciando o R36SPORTSBR STORE"
    continue
  fi

  # o app pediu para abrir um jogo da Biblioteca (emuladores). Linha 1: sistema
  # (para voltar ao mesmo lugar); linha 2: o comando do es_systems.cfg ja com
  # %ROM%/%EMULATOR%/%CORE% preenchidos pelo app (igual ao EmulationStation).
  if [ -f "$CONFDIR/.run_game" ]; then
    GAME_SYS=$(sed -n 1p "$CONFDIR/.run_game" 2>/dev/null | tr -cd 'A-Za-z0-9_-')
    GAME_CMD=$(sed -n 2p "$CONFDIR/.run_game" 2>/dev/null)
    rm -f "$CONFDIR/.run_game"
    if [ -n "$GAME_CMD" ]; then
      echo "[launcher] Abrindo jogo ($GAME_SYS): $GAME_CMD"
      sync
      (
        cd "${HOME:-/home/ark}" 2>/dev/null || cd /
        unset R36SBR_DIR R36SBR_PORTS_DIR R36SBR_PM_DIR R36SBR_XDG_ORIG R36SBR_RETURN
        export XDG_DATA_HOME="$XDG_DATA_HOME_ORIG"
        if [ -n "$BR_LD_SET" ]; then export LD_LIBRARY_PATH="$BR_LD_ORIG"; else unset LD_LIBRARY_PATH; fi
        if [ -n "$BR_SDL_SET" ]; then export SDL_GAMECONTROLLERCONFIG="$BR_SDL_ORIG"; else unset SDL_GAMECONTROLLERCONFIG; fi
        bash -c "$GAME_CMD"
      )
      echo "[launcher] Jogo encerrado (codigo $?); voltando ao R36SPORTSBR STORE"
      export R36SBR_RETURN="game|$GAME_SYS"
    fi
    continue
  fi

  # o app pediu para iniciar um port (Detalhes do port > INICIAR). So um script
  # .sh que existe na raiz da pasta de ports; roda com o ambiente original do
  # sistema e, ao sair do jogo, o R36SPORTSBR STORE abre de novo na pagina do port.
  if [ -f "$CONFDIR/.run_port" ]; then
    PORT_REQ=$(head -n 1 "$CONFDIR/.run_port" 2>/dev/null)
    rm -f "$CONFDIR/.run_port"
    PORT_SH=${PORT_REQ%%|*}
    PORT_META=${PORT_REQ#*|}
    PORT_ID=$(printf '%s' "${PORT_META%%|*}" | tr -cd 'A-Za-z0-9_-')
    PORTS_ROOT=""
    # terceiro campo: identificador fixo, nunca caminho arbitrario
    case "${PORT_META#*|}" in
      sd1) PORTS_ROOT="/roms/ports" ;;
      sd2) PORTS_ROOT="/roms2/ports" ;;
      storage) PORTS_ROOT="/storage/roms/ports" ;;
      userdata) PORTS_ROOT="/userdata/roms/ports" ;;
      archr_internal) PORTS_ROOT="/storage/games-internal/roms/ports" ;;
      archr_external) PORTS_ROOT="/storage/games-external/roms/ports" ;;
      storage_sd2) PORTS_ROOT="/storage/roms2/ports" ;;
      archr_card2) PORTS_ROOT="/run/archr/card2/ports" ;;
      archr_roms2) PORTS_ROOT="/run/archr/roms2/ports" ;;
      archr_external_root) PORTS_ROOT="/storage/games-external/ports" ;;
    esac
    case "$PORT_SH" in
      ""|*/*|*..*) PORT_SH="" ;;
      *.sh|*.SH) ;;
      *) PORT_SH="" ;;
    esac
    PORTS_REAL=$(readlink -f -- "$PORTS_ROOT" 2>/dev/null || true)
    case "${PORT_META#*|}:$PORTS_REAL" in
      sd1:/roms/ports|sd1:/storage/roms/ports|sd1:/userdata/roms/ports|sd1:/storage/games-internal/roms/ports|storage:/roms/ports|storage:/storage/roms/ports|storage:/userdata/roms/ports|storage:/storage/games-internal/roms/ports|userdata:/roms/ports|userdata:/storage/roms/ports|userdata:/userdata/roms/ports|userdata:/storage/games-internal/roms/ports|archr_internal:/roms/ports|archr_internal:/storage/roms/ports|archr_internal:/userdata/roms/ports|archr_internal:/storage/games-internal/roms/ports) ;;
      sd2:/roms2/ports|sd2:/storage/games-external/roms/ports|sd2:/storage/roms2/ports|sd2:/run/archr/card2/ports|sd2:/run/archr/roms2/ports|sd2:/storage/games-external/ports|archr_external:/roms2/ports|archr_external:/storage/games-external/roms/ports|archr_external:/storage/roms2/ports|archr_external:/run/archr/card2/ports|archr_external:/run/archr/roms2/ports|archr_external:/storage/games-external/ports|storage_sd2:/roms2/ports|storage_sd2:/storage/games-external/roms/ports|storage_sd2:/storage/roms2/ports|storage_sd2:/run/archr/card2/ports|storage_sd2:/run/archr/roms2/ports|storage_sd2:/storage/games-external/ports|archr_card2:/roms2/ports|archr_card2:/storage/games-external/roms/ports|archr_card2:/storage/roms2/ports|archr_card2:/run/archr/card2/ports|archr_card2:/run/archr/roms2/ports|archr_card2:/storage/games-external/ports|archr_roms2:/roms2/ports|archr_roms2:/storage/games-external/roms/ports|archr_roms2:/storage/roms2/ports|archr_roms2:/run/archr/card2/ports|archr_roms2:/run/archr/roms2/ports|archr_roms2:/storage/games-external/ports|archr_external_root:/roms2/ports|archr_external_root:/storage/games-external/roms/ports|archr_external_root:/storage/roms2/ports|archr_external_root:/run/archr/card2/ports|archr_external_root:/run/archr/roms2/ports|archr_external_root:/storage/games-external/ports) ;;
      mapped_sd[12]'|'*)
        # Mapped requests carry the mount identity observed by the UI. Resolve
        # them again after LÖVE exits, with the card still mounted.
        PORTS_ROOT=$(sh "$GAMEDIR/bin/launcher_root.sh" "${PORT_META#*|}" "$CONFDIR/love/r36sportsbrstore/settings.txt") || PORTS_ROOT=""
        PORTS_REAL="$PORTS_ROOT" ;;
      *) PORTS_REAL="" ;;
    esac
    if [ -L "$PORTS_ROOT" ]; then PORTS_REAL=""; fi
    if [ -n "$PORTS_ROOT" ] && [ -n "$PORTS_REAL" ] && [ -n "$PORT_SH" ] && [ -f "$PORTS_REAL/$PORT_SH" ] && [ ! -L "$PORTS_REAL/$PORT_SH" ]; then
      echo "[launcher] Iniciando port: $PORT_SH"
      sync
      (
        cd "$PORTS_REAL" || exit 1
        unset R36SBR_DIR R36SBR_PORTS_DIR R36SBR_PM_DIR R36SBR_XDG_ORIG R36SBR_RETURN
        export XDG_DATA_HOME="$XDG_DATA_HOME_ORIG"
        if [ -n "$BR_LD_SET" ]; then export LD_LIBRARY_PATH="$BR_LD_ORIG"; else unset LD_LIBRARY_PATH; fi
        if [ -n "$BR_SDL_SET" ]; then export SDL_GAMECONTROLLERCONFIG="$BR_SDL_ORIG"; else unset SDL_GAMECONTROLLERCONFIG; fi
        bash "./$PORT_SH"
      )
      echo "[launcher] Port encerrado (codigo $?); voltando ao R36SPORTSBR STORE"
      export R36SBR_RETURN="port|$PORT_ID"
    else
      echo "[launcher] Pedido de port ignorado (script ou cartão indisponível)"
    fi
    continue
  fi

  [ -f "$CONFDIR/.run_tool" ] || break
  TOOL_REQ=$(head -n 1 "$CONFDIR/.run_tool" 2>/dev/null)
  rm -f "$CONFDIR/.run_tool"
  TOOL_ID=${TOOL_REQ%%|*}
  case "$TOOL_ID" in
    analog_tester) TOOL_SH="$GAMEDIR/tools/R36S_Analog_Tester.sh" ;;
    *) TOOL_SH="" ;;
  esac
  [ -n "$TOOL_SH" ] && [ -f "$TOOL_SH" ] || break
  echo "[launcher] Abrindo ferramenta: $TOOL_ID"
  bash "$TOOL_SH"
  echo "[launcher] Ferramenta encerrada; voltando ao R36SPORTSBR STORE"
  export R36SBR_RETURN="$TOOL_REQ"
done

# R36 Hub OS: nao ha EmulationStation para reiniciar (a interface e o proprio hub)
if [ "$R36HUBOS" = "1" ]; then rm -f "$CONFDIR/.restart_es" "$CONFDIR/.es_theme"; fi

# One-time detached repair after a clean store exit; do not conflict with a
# requested shutdown or theme/frontend restart. Only an already-root launcher
# may request the unit, never elevate a script from writable port storage.
if [ "$AMBER_COVER_PENDING" = 1 ] && [ "${LAST_LOVE_RC:-1}" = 0 ] \
    && [ "$R36HUBOS" != 1 ] && [ ! -f "$CONFDIR/.power" ] && [ ! -f "$CONFDIR/.restart_es" ]; then
  if [ "$(id -u)" = 0 ] && command -v systemd-run >/dev/null 2>&1 \
      && systemctl is-active --quiet emustation.service \
      && systemd-run --no-block --collect --unit="r36sportsbr-cover-$$" \
           "$(command -v python3)" "$AMBER_COVER_HELPER" repair "$PORTSD" "$GAMEDIR"; then
    echo "[es-cover] Detached metadata repair scheduled"
  else
    echo "[es-cover] Repair deferred; frontend not stopped"
  fi
fi

# O app pede para reiniciar o EmulationStation (para a lista de Ports atualizar)
if [ -f "$CONFDIR/.restart_es" ] && [ ! -f "$CONFDIR/.power" ]; then
  rm -f "$CONFDIR/.restart_es"
  # Loja de Temas pediu para ativar um tema: o ThemeSet do es_settings.cfg (o mesmo
  # que o menu do EmulationStation grava) so e trocado com o EmulationStation parado,
  # porque ele guarda as configuracoes na memoria. Backup antes; se a troca nao
  # conferir, o arquivo original volta.
  THEME_REQ=""
  if [ -f "$CONFDIR/.es_theme" ]; then
    THEME_REQ=$(head -n 1 "$CONFDIR/.es_theme" | tr -cd 'A-Za-z0-9._-')
    rm -f "$CONFDIR/.es_theme"
    # so um tema que existe numa pasta de temas do EmulationStation
    THEME_OK=""
    for TD in /etc/emulationstation/themes "${HOME:-/home/ark}/.emulationstation/themes" "/$directory/themes"; do
      [ -n "$THEME_REQ" ] && [ -d "$TD/$THEME_REQ" ] && THEME_OK=1
    done
    [ -n "$THEME_OK" ] || THEME_REQ=""
  fi
  echo "[launcher] Reiniciando EmulationStation... ${THEME_REQ:+(tema: $THEME_REQ)}"
  sync
  if [ -n "$THEME_REQ" ]; then
    # A troca precisa do EmulationStation parado, mas este launcher e filho dele:
    # um "systemctl stop" aqui mataria o proprio launcher (e o EmulationStation
    # nao voltaria). Por isso a troca roda numa unidade separada do systemd.
    ESCFG="${HOME:-/home/ark}/.emulationstation/es_settings.cfg"
    [ -f "$ESCFG" ] || ESCFG="/home/ark/.emulationstation/es_settings.cfg"
    APPLY="$GAMEDIR/bin/es_theme_apply.sh"
    if command -v systemd-run >/dev/null 2>&1 && [ -f "$APPLY" ] \
        && r36s_privileged systemd-run --no-block --collect --unit="r36sbr-es-theme-$$" \
             /bin/bash "$APPLY" "$THEME_REQ" "$ESCFG" "$CONFDIR" >/dev/null 2>&1; then
      echo "[launcher] Tema sendo aplicado fora do EmulationStation (systemd-run)"
    else
      # sem systemd-run/sudo: so reinicia, sem trocar o tema (nada fica parado)
      echo "[launcher] systemd-run indisponivel: tema NAO aplicado; reiniciando o EmulationStation"
      ( sleep 1; r36s_privileged systemctl restart emulationstation ) &
    fi
  else
    ( sleep 1; r36s_privileged systemctl restart emulationstation ) &
  fi
fi

# O app pede para desligar ou reiniciar o console (Sair -> Desligar/Reiniciar console).
# So acontece depois que o app fechou; grava o cartao antes.
if [ -f "$CONFDIR/.power" ]; then
  POWER_REQ=$(head -n 1 "$CONFDIR/.power" 2>/dev/null)
  rm -f "$CONFDIR/.power" "$CONFDIR/.restart_es"
  case "$POWER_REQ" in
    poweroff|reboot)
      echo "[launcher] Pedido do app: $POWER_REQ"
      sync
      sleep 1
      r36s_privileged systemctl "$POWER_REQ" 2>/dev/null \
        || r36s_privileged "$POWER_REQ"
      ;;
  esac
fi

# codigo de saida do app (o supervisor do R36 Hub OS usa para detectar falhas)
exit "${LAST_LOVE_RC:-0}"
