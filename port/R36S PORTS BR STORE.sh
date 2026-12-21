#!/bin/bash
# =============================================================================
#  R36S PORTS STORE - launcher
#  Ports para o R36S (dArkOS / ArkOS e derivados).
#  Usa o runtime LOVE 11.5 do PortMaster, do mesmo jeito que o KMP.
# =============================================================================

# Preserve the environment received from the frontend before PortMaster.
# Keep values inside Bash. Never serialize them to disk or command arguments.
declare -a frontend_exports=()
while IFS= read -r var; do
  case "$var" in PWD|OLDPWD|SHLVL|_|BASH*|SHELLOPTS|PORTSSTORE_OFFICIAL_*) continue ;; esac
  frontend_exports+=("$var=${!var}")
done < <(compgen -e)
restore_frontend() {
  local var entry
  while IFS= read -r var; do
    case "$var" in PWD|OLDPWD|SHLVL|_|BASH*|SHELLOPTS) continue ;; esac
    export -n "$var"
  done < <(compgen -e)
  for entry in "${frontend_exports[@]}"; do export "$entry"; done
  hash -r
}

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
XDG_DATA_HOME_ORIG="$XDG_DATA_HOME"
# ambiente original do sistema (usado ao iniciar um port pelo hub)
PH_LD_SET=${LD_LIBRARY_PATH+1}; PH_LD_ORIG="$LD_LIBRARY_PATH"
PH_SDL_SET=${SDL_GAMECONTROLLERCONFIG+1}; PH_SDL_ORIG="$SDL_GAMECONTROLLERCONFIG"

# pasta onde este launcher esta: e a pasta de ports do sistema (vale para
# ArkOS, dArkOS, ArkOS4Clone, ROCKNIX, Knulli, muOS...)
SELF_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
GAMEDIR="$SELF_DIR/r36sportsbrstore"
if [ ! -d "$GAMEDIR" ] || [ -L "$GAMEDIR" ]; then
  echo "Instalação Experimental ausente ou indireta. Extraia o ZIP numa pasta limpa de ports." >&2
  exit 1
fi
bash "$GAMEDIR/bin/preflight.sh" "$GAMEDIR" || exit 1
if [ "${1:-}" = "--check-installation" ]; then exit 0; fi


# A directory without control.txt is not an active PortMaster installation.
# Keep firmware precedence; export the exact selected canonical root to Lua.
pm_mount_evidence() {
  # mountinfo field 5 is the mountpoint; use the most specific enclosing mount.
  # Unrecognized/escaped card paths fail closed rather than selecting a stale root.
  awk -v path="$1" -v anchor="$2" -v alias="$3" '
    function beneath(p,a){return p==a || index(p,a "/")==1}
    $5=="/" || beneath(path,$5) {if(length($5)>length(best))best=$5}
    END{exit !(best!="" && best!="/" && beneath(path,anchor) && (alias=="1" || beneath(best,anchor)))}
  ' "$4"
}
pm_card_mount_ok() {
  local original="$1" resolved="$2" anchor real alias
  for anchor in /roms /roms2 /run/archr/sd1-roms /storage/games-external /mnt/mmc /mnt/sdcard; do
    case "$original/" in "$anchor/"*) ;;
      *) case "$resolved/" in "$anchor/"*) ;; *) continue;; esac;;
    esac
    real=$(cd -P -- "$anchor" 2>/dev/null && pwd -P) || return 1
    alias=0; [ "$anchor" = "$real" ] || alias=1
    pm_mount_evidence "$resolved" "$real" "$alias" /proc/self/mountinfo || return 1
  done
  return 0
}
controlfolder=""
for candidate in "/opt/system/Tools/PortMaster" "/opt/tools/PortMaster" \
  "$XDG_DATA_HOME/PortMaster" "/mnt/mmc/MUOS/PortMaster" "/mnt/sdcard/MUOS/PortMaster" \
  "/roms/ports/PortMaster" "$SELF_DIR/PortMaster" "/storage/roms/ports/PortMaster" \
  "/run/archr/sd1-roms/ports/PortMaster" "/storage/games-external/ports/PortMaster"; do
  if [ -f "$candidate/control.txt" ]; then
    controlfolder=$(cd -P -- "$candidate" 2>/dev/null && pwd -P) || controlfolder=""
    if [ -n "$controlfolder" ] && pm_card_mount_ok "$candidate" "$controlfolder"; then break; fi
    controlfolder=""
  fi
done

HAS_PM=0
if [ -n "$controlfolder" ] && [ -f "$controlfolder/control.txt" ]; then
  source "$controlfolder/control.txt"
  [ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
  get_controls
  HAS_PM=1
fi

# Match the official 0.7.2 SDL-only path on ROCKNIX. Keep other firmware
# mappers, but suspend the ArchR mapper while the installer owns the UI.
firmware_id() {
  # Exact normalized identifiers from the same registry used by Lua.
  awk -F '\t' -v a="$1" -v b="$2" -v c="$3" '
    function norm(s){s=tolower(s);gsub(/[^a-z0-9]/,"",s);return s}
    function refines(x,y){
      return (x=="arkos" && (y=="arkosaeux" || y=="arkos4clone" || y=="darkos" || y=="darkosre" || y=="darkosen")) ||
             (x=="darkos" && (y=="darkosre" || y=="darkosen"))
    }
    {n=split($4,v,",");for(i=1;i<=n;i++) alias[v[i]]=$1}
    END{x=alias[norm(a)];y=alias[norm(b)];z=alias[norm(c)];
      if(refines(x,y)) print y;
      else if(x!="") print x;else if(y!="") print y;else if(z!="") print z}
  ' "$4" 2>/dev/null
}
os_id=""; os_name=""
if [ -r /etc/os-release ]; then
  os_id=$(sed -n 's/^ID=//p' /etc/os-release | head -n 1 | tr -d '"')
  os_name=$(sed -n 's/^NAME=//p' /etc/os-release | head -n 1 | tr -d '"')
fi
firmware=$(firmware_id "$os_id" "$os_name" "${CFW_NAME:-}" "$GAMEDIR/bin/firmware_ids.tsv")
# Preserve previously approved special cases if a registry is missing.
if [ -z "$firmware" ]; then
  case "${os_id,,}" in rocknix|archr|arch-r) firmware="${os_id,,}";; *) firmware="${CFW_NAME,,}";; esac
fi
export PORTSSTORE_OFFICIAL_FIRMWARE="$firmware"

# "directory" vem do control.txt (roms ou roms2). Sem PortMaster, assume roms.
directory=${directory:-roms}

# O hub fica junto deste launcher; sem a pasta dele ali, usa /<directory>/ports
PORTS_AUTO="$SELF_DIR"
GAMEDIR="$PORTS_AUTO/r36sportsbrstore"
# Pasta dos ports escolhida no hub (Configuracoes > Downloads > Pasta dos ports),
# para sistemas em que a deteccao automatica erra
read_ports_dir() {
  PORTS_DIR="$PORTS_AUTO"
  if [ -f "$GAMEDIR/conf/ports_dir.txt" ]; then
    PD_MAN=$(head -n 1 "$GAMEDIR/conf/ports_dir.txt" | tr -d '\r')
    [ -n "$PD_MAN" ] && [ -d "$PD_MAN" ] && PORTS_DIR="$PD_MAN"
  fi
  export PORTSSTORE_OFFICIAL_PORTS_DIR="$PORTS_DIR"
}
read_ports_dir
CONFDIR="$GAMEDIR/conf"

mkdir -p "$CONFDIR" "$GAMEDIR/tmp"
cd "$GAMEDIR" || exit 1

PRIVACY_FILTER="$GAMEDIR/bin/log_privacy.awk"
if [ -r "$PRIVACY_FILTER" ] && command -v awk >/dev/null 2>&1 && [ ! -L "$GAMEDIR/log.txt" ] && (umask 077; : > "$GAMEDIR/log.txt"); then
  exec > >(awk -f "$PRIVACY_FILTER" 2>/dev/null | tee "$GAMEDIR/log.txt") 2>&1
else
  exec >/dev/null 2>&1
fi
echo "[launcher] R36S PORTS STORE - $(date)"
echo "[launcher] GAMEDIR=$GAMEDIR  PORTS=$PORTS_DIR  PortMaster=$HAS_PM ($controlfolder)"
echo "[launcher] firmware=${firmware:-desconhecido}"

# Dados do app (cache do catalogo, capas, registro de instalados)
export XDG_DATA_HOME="$CONFDIR"

# Informacoes que o app usa para saber onde instalar
export PORTSSTORE_OFFICIAL_XDG_ORIG="$XDG_DATA_HOME_ORIG"
export PORTSSTORE_OFFICIAL_PM_DIR="$controlfolder"
export PORTSSTORE_OFFICIAL_DIR="$GAMEDIR"
# ambiente original do sistema: os downloads (bin/fetch.sh) rodam com ele, sem
# as bibliotecas do LOVE/PortMaster que o hub carrega
export PORTSSTORE_OFFICIAL_LD_ORIG="$PH_LD_ORIG"
if [ -n "$PH_LD_SET" ]; then export PORTSSTORE_OFFICIAL_LD_SET=1; else export PORTSSTORE_OFFICIAL_LD_SET=0; fi
export PORTSSTORE_OFFICIAL_PORTS_DIR="$PORTS_DIR"
export PORTSSTORE_OFFICIAL_PORTS_AUTO="$PORTS_AUTO"

rm -f "$CONFDIR/.restart_es"
rm -f "$CONFDIR/.run_tool"
rm -f "$CONFDIR/.run_port" "$CONFDIR/.run_port_target"
rm -f "$CONFDIR/.run_game"
rm -f "$CONFDIR/.power"
rm -f "$CONFDIR/.es_theme"
rm -f "$CONFDIR/.restart_app"

# Fase 1: atualizações e recuperação automática de versões desativadas.

# O app pode pedir para abrir uma ferramenta externa (ex.: R36S Analog Tester).
# Ela roda com o app fechado (tela e controles livres) e, ao sair dela,
# o R36S PORTS STORE abre de novo, na tela de onde a ferramenta foi chamada.
# Espera o jogo soltar a tela antes de abrir o hub de novo. Em alguns consoles
# (ex.: R36S Soy Sauce, com menos RAM) o emulador ainda esta fechando quando o
# comando volta; se o hub abrir nessa hora, fica com a tela preta (so a musica).
# Only classify real ELF files. Unknown SONAMEs and loader tokens stay intact.
elf_abi() {
  [ -f "$1" ] && [ -r "$1" ] || return 1
  local -a bytes
  read -ra bytes <<<"$(od -An -v -tu1 -N20 "$1" 2>/dev/null | tr '\n' ' ')"
  [[ ${#bytes[@]} = 20 && ${bytes[*]:0:4} = "127 69 76 70" ]] || return 1
  [[ ${bytes[4]} =~ ^[12]$ && ${bytes[5]} =~ ^[12]$ && ${bytes[6]} = 1 ]] || return 1
  printf '%s' "${bytes[4]}-${bytes[5]}-${bytes[18]}-${bytes[19]}"
}
love_preload() {
  local abi item actual filtered="" skipped=0
  local -a libs
  [ -n "${LD_PRELOAD:-}" ] && command -v od >/dev/null || return 0
  abi=$(elf_abi "$1") || return 0
  IFS=' :' read -ra libs <<<"$LD_PRELOAD"
  for item in "${libs[@]}"; do
    [ -n "$item" ] || continue
    if [[ $item = /* ]] && actual=$(elf_abi "$item") && [[ "$actual" != "$abi" ]]; then
      skipped=$((skipped+1))
      continue
    fi
    filtered="${filtered:+$filtered:}$item"
  done
  if ((skipped)); then
    echo "[launcher] Preloads incompatíveis ignorados apenas no LÖVE: $skipped"
    export LD_PRELOAD="$filtered"
  fi
}
port_diagnostic() {
  # Only fixed counters. Never store a raw line, path or environment value.
  LC_ALL=C head -c 65536 | LC_ALL=C awk '
    /[Ss][Dd][Ll]/ {s++}
    /[Gg][Pp][Tt][Oo][Kk][Ee][Yy][Bb]/ {g++}
    /[Pp]ermission denied/ {p++}
    /ELFCLASS|shared libraries/ {e++}
    END {printf "mensagens SDL=%d mapper=%d permissao=%d bibliotecas=%d\n",s,g,p,e}'
  cat >/dev/null
}

# Use the configured card only. Preserve script names with spaces and UTF-8.
run_selected_port() {
  local root="$1" script="$2"
  local scoped_uuid="${3:-}" scoped_mount="${4:-}" scoped_data="${5:-}" scoped_scripts="${6:-}"
  case "${script,,}" in
    ""|*/*|*..*|*'|'*|*[[:cntrl:]]*|portmaster.sh|r36s*store*.sh) return 64 ;;
    *.sh) ;;
    *) return 64 ;;
  esac
  [[ -n "$scoped_uuid" || ( "$root" = /* && "$root" != / && "$root/" != */../* ) ]] || return 64
  (
    restore_frontend
    if [ -n "$scoped_uuid" ]; then
      source "$GAMEDIR/bin/target_handoff.sh" || exit 66
      root=$(target_handoff_root "$scoped_uuid" "$scoped_mount" "$scoped_data" "$scoped_scripts" "$script") || exit $?
    fi
    cd -P -- "$root" || exit 72
    [ "$PWD" != / ] && [ -f "$script" ] && [ ! -L "$script" ] && [ -r "$script" ] || exit 66
    echo "[launcher] Script local validado, ambiente restaurado, iniciando Bash"
    echo "[launcher] destino=$(if [ -n \"$scoped_uuid\" ]; then echo identificado; else echo configurado; fi); cwd=$PWD; script=$script"
    echo "[launcher] PortMaster da loja (referência): ${controlfolder:-ausente}"
    # Keep the game's own logging separate from the Store log.
    local diag="$CONFDIR/port-handoff.log" key rc
    if [ -f "$CONFDIR/diagnostico_port.on" ] && [ ! -L "$diag" ] && (umask 077; : >"$diag"); then
      {
        echo 'handoff=validado ambiente=frontend mapper_store=inativo'
        for key in SDL_GAMECONTROLLERCONFIG SDL_GAMECONTROLLERCONFIG_FILE SDL_VIDEODRIVER SDL_AUDIODRIVER LD_LIBRARY_PATH LD_PRELOAD XDG_DATA_HOME XDG_RUNTIME_DIR WAYLAND_DISPLAY DISPLAY SWAYSOCK; do
          if [[ -v $key ]]; then echo "$key=definido"; else echo "$key=ausente"; fi
        done
      } >>"$diag"
      bash -- "$PWD/$script" 2>&1 | port_diagnostic >>"$diag"
      rc=${PIPESTATUS[0]}
      echo "retorno=$rc" >>"$diag"
      exit "$rc"
    fi
    # Count diagnostic signatures without storing arbitrary game output.
    # Always preserve the actual exit code, including on the legacy route.
    bash -- "$PWD/$script" 2>&1 | port_diagnostic
    exit "${PIPESTATUS[0]}"
  )
}

# The native 640x480 R36S/H already uses the full panel. The ArchR
# platform helper attempts to find a Sway window before LOVE starts.
# Do not skip unknown or larger variants; their helper may be necessary.
native_r36_panel() {
  local model normalized
  if [ "$#" -gt 0 ]; then model="$1"; else
    model=$(tr '\000' ' ' </proc/device-tree/model 2>/dev/null) || model=""
  fi
  normalized=$(printf '%s' "$model" | tr '[:upper:]' '[:lower:]' | tr -d ' _-')
  case "$normalized" in
    *r36hpromax*|*r36max*|*r36ultra*|*r36splus*|*r36spro*|*rg52mini*) return 1 ;;
    *r36s*|*r36h*) return 0 ;;
    *) return 1 ;;
  esac
}

wait_display_free() {
  i=0
  while [ $i -lt 16 ] && pgrep -x 'retroarch|retroarch32|ppsspp|PPSSPPSDL|drastic|mupen64plus|flycast|duckstation|scummvm|dosbox|dosbox-pure|openbor|amiberry|hypseus|yabasanshiro|gzdoom|lzdoom|solarus-run|fake08|pico8_64|easyrpg-player|mednafen|melonDS|desmume|love' >/dev/null 2>&1; do
    sleep 0.5; i=$((i + 1))
  done
  [ $i -gt 0 ] && echo "[launcher] Esperou o jogo liberar a tela ($((i / 2)) s)"
  sleep 1
}

# All process signals are restricted to a fresh session whose leader remains
# our direct child. No mapper is started if isolation cannot be established.
exp71_helper() {
  local dir="$1" owner="$2" child="" birth="" i token="" last="-" sudo_cmd="" stat=""
  local -a cmd
  read -ra cmd <<< "$GPTOKEYB"
  exec 9<>"$dir/tick" || return 1
  local guard_pid=$BASHPID
  guard_info() {
    local line
    IFS= read -r line 2>/dev/null <"/proc/$child/stat" || return 1
    # comm may itself contain spaces and closing parentheses.
    set -- ${line##*) }
    [[ $1 != Z && $2 = "$guard_pid" && $3 = "$child" && $4 = "$child" && -n ${20:-} ]] || return 1
    stat=${20}
    [[ -z "$birth" || "$birth" = "$stat" ]]
  }
  guard_signal() {
    local sig=$1
    guard_info || return 1
    if [ -n "$sudo_cmd" ]; then
      timeout 1 "$sudo_cmd" -n kill "-$sig" -- "-$child" </dev/null 2>/dev/null && return 0
      guard_info || return 1
    fi
    kill "-$sig" -- "-$child" 2>/dev/null
  }
  session_clear() {
    local file line
    for file in /proc/[0-9]*/stat; do
      IFS= read -r line 2>/dev/null <"$file" || continue
      set -- ${line##*) }
      if [[ $4 = "$child" && $1 != Z && "$file" != "/proc/$child/stat" ]]; then return 1; fi
    done
    return 0
  }
  retire() {
    [ -n "$child" ] || return 0
    guard_signal TERM || return 1
    for ((i=0;i<40;i++)); do
      session_clear && break
      read -r -t .02 -u 9 _ || :
    done
    if (( i==40 )); then
      guard_signal KILL || return 1
    else
      : >"$dir/retire"
    fi
    for ((i=0;i<40;i++)); do
      if ! guard_info && session_clear; then
        wait "$child" 2>/dev/null || :
        child=""; birth=""
        return 0
      fi
      read -r -t .02 -u 9 _ || :
    done
    return 1
  }
  start_mapper() {
    rm -f "$dir"/{retire,go,anchor,paused,started}
    setsid bash -c '
      dir=$1; watcher=$2; shift 2
      trap ":" TERM
      : >"$dir/anchor"
      for ((n=0;n<100;n++)); do
        [ ! -e "$dir/go" ] || break
        read -r -t .02 -u 9 _ || :
      done
      [ -e "$dir/go" ] || exit 1
      if [ ! -e "$dir/testing" ] && [ ! -e "$dir/end" ] && [ ! -e "$dir/retire" ]; then
        "$@" 9>&- &
        mapper=$!
        : >"$dir/started"
        wait "$mapper"
        rc=$?
        if ((rc!=0 && rc<128)); then echo "[teste] falha do auxiliar rc=$rc"; fi
      else
        : >"$dir/started"
      fi
      while [ ! -e "$dir/retire" ] && [ -d "/proc/$watcher" ]; do
        read -r -t .02 -u 9 _ || :
      done
    ' helper "$dir" "$guard_pid" "${cmd[@]}" "$LOVE_GPTK" &
    child=$!
    for ((i=0;i<60;i++)); do
      if [ -e "$dir/anchor" ] && guard_info; then
        birth="$stat"
        : >"$dir/go"
        for ((i=0;i<50;i++)); do
          [ ! -e "$dir/started" ] || break
          read -r -t .01 -u 9 _ || :
        done
        echo "[teste] GPTOKEYB ativo pid=$child"
        return 0
      fi
      read -r -t .01 -u 9 _ || :
    done
    # No go token, so even a late/forked setsid cannot start the mapper.
    child=""
    return 1
  }
  local available=1
  if [[ ${cmd[0]:-} = */sudo || ${cmd[0]:-} = sudo ]]; then
    if (( EUID==0 )); then
      cmd=("${cmd[@]:1}")
      while [[ ${cmd[0]:-} = -* ]]; do cmd=("${cmd[@]:1}"); done
    elif command -v timeout >/dev/null && command -v "${cmd[0]}" >/dev/null; then
      sudo_cmd=${cmd[0]}
      cmd=("$sudo_cmd" -n "${cmd[@]:1}")
    else available=0; fi
  fi
  command -v setsid >/dev/null && command -v "${cmd[0]:-}" >/dev/null && [ -r /proc/self/stat ] || available=0
  if [ "$PORTSSTORE_OFFICIAL_FIRMWARE" = rocknix ]; then
    available=0
    echo "[controles] ROCKNIX • SDL nativo, sem mapper local (referência 0.7.2)"
  fi
  while [ -d "/proc/$owner" ] && [ ! -e "$dir/end" ]; do
    if [ -e "$dir/testing" ]; then
      token=""
      IFS= read -r token 2>/dev/null <"$dir/testing" || :
      if ! retire; then : >"$dir/error";break;fi
      if [ "$token" != "$last" ]; then
        echo "[teste] GPTOKEYB suspenso"
        printf '%s' "$token" >"$dir/paused"
        last=$token
      fi
    elif [ -z "$child" ] && ((available)); then
      last="-"
      if ! start_mapper; then available=0; fi
    elif [ -n "$child" ] && ! guard_info; then
      : >"$dir/error";break
    fi
    if (( !available )) && [ ! -e "$dir/disabled" ]; then
      echo "[teste] Sem sessão privada ou comando disponível • auxiliar não iniciado"
      : >"$dir/disabled"
    fi
    read -r -t .04 -u 9 _ || :
  done
  if ! retire || [ -e "$dir/error" ]; then
    echo "[teste] Isolamento do auxiliar não confirmado"
    : >"$dir/error"
    return 1
  fi
  : >"$dir/done"
}

while true; do
  read_ports_dir   # a pasta pode ter sido trocada no hub (reinicio do app)

  if [ "$HAS_PM" = "1" ] && [ -f "$controlfolder/runtimes/love_11.5/love.txt" ]; then
    export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
    if [ -n "${sdl_controllerconfig:-}" ]; then
      export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
    elif [ -n "$PH_SDL_SET" ]; then
      export SDL_GAMECONTROLLERCONFIG="$PH_SDL_ORIG"
    else
      unset SDL_GAMECONTROLLERCONFIG
    fi
    source "$controlfolder/runtimes/love_11.5/love.txt"

    echo "[teste] uid=$UID euid=$EUID setsid=$(command -v setsid >/dev/null && echo sim || echo não)"
    guard=$(mktemp -d /tmp/ports-exp.XXXXXXXX 2>/dev/null)
    unset PORTSSTORE_OFFICIAL_GUARD
    if [ -n "$guard" ] && mkfifo "$guard/tick"; then
      export PORTSSTORE_OFFICIAL_GUARD="$guard"
      case "${PORTSSTORE_OFFICIAL_RETURN:-}" in analog_tester\|*) : > "$guard/testing" ;; esac
      exp71_helper "$guard" "$$" &
      guard_pid=$!
    else
      echo "[teste] Sem canal local de proteção GPTOKEYB"
      [ -z "$guard" ] || rmdir "$guard"
      echo "[teste] Auxiliar não iniciado"
    fi
    if [[ "$firmware" = archr || "$firmware" = arch-r ]] && native_r36_panel; then
      echo "[launcher] ArchR R36S/H: tela nativa; helper externo de fullscreen omitido"
    elif type pm_platform_helper >/dev/null 2>&1; then
      pm_platform_helper "$LOVE_BINARY"
    else
      echo "[launcher] pm_platform_helper ausente • runtime direto"
    fi
    ( love_preload "$LOVE_BINARY"; export PORTSSTORE_OFFICIAL_PM_DIR="$controlfolder" PORTSSTORE_OFFICIAL_FIRMWARE="$firmware"; $LOVE_RUN "$GAMEDIR/game.love" )
    LOVE_RC=$?
    if [ -n "${PORTSSTORE_OFFICIAL_GUARD:-}" ]; then
      : > "$guard/end"
      for ((g=0;g<130;g++)); do
        [ ! -e "$guard/done" ] && kill -0 "$guard_pid" 2>/dev/null || break
        sleep .05
      done
      if [ ! -e "$guard/done" ]; then
        echo "[teste] Falha de limpeza • transferência externa bloqueada"
        rm -f "$CONFDIR/.run_tool" "$CONFDIR/.run_port" "$CONFDIR/.run_port_target"
        exit 75
      fi
      wait "$guard_pid" || :
      rm -f "$guard"/{tick,end,testing,testing.tmp,paused,error,retire,go,anchor,started,disabled,done}
      rmdir "$guard"
      unset PORTSSTORE_OFFICIAL_GUARD
      echo "[teste] Auxiliar local encerrado antes da transferência"
    fi
    # The Store owns no PortMaster message process. pm_platform_helper handles
    # the startup dialog. pm_finish can pkill unrelated mappers and restart
    # services, so use the verified local retirement above.
  elif command -v love >/dev/null 2>&1; then
    echo "[launcher] Runtime love_11.5 do PortMaster nao encontrado; usando 'love' do sistema."
    ( love_preload "$(command -v love)"; love "$GAMEDIR/game.love" )
    LOVE_RC=$?
  else
    echo "[launcher] ERRO: runtime LOVE 11.5 nao encontrado."
    echo "[launcher] Abra o PortMaster e instale qualquer port que use LOVE (ex.: o KMP) para baixar o runtime love_11.5."
    if [ -w /dev/tty1 ]; then
      printf "\033c\n\n  R36S PORTS STORE\n\n  Runtime LOVE 11.5 nao encontrado.\n  Instale-o pelo PortMaster e tente novamente.\n" > /dev/tty1
      sleep 6
    fi
    exit 1
  fi


  # O app fechou com erro (ex.: travou sem conseguir gravar o proprio registro):
  # guarda uma copia do log desta execucao em r36sportsbrstore/logs/
  if [ -n "$LOVE_RC" ] && [ "$LOVE_RC" != "0" ]; then
    mkdir -p "$GAMEDIR/logs"
    LOGF="$GAMEDIR/logs/erro_$(date +%Y%m%d_%H%M%S)_saida.txt"
    { echo "R36S PORTS STORE - o aplicativo fechou com o codigo $LOVE_RC"; echo "Data: $(date)"; echo "Sistema: $CFW_NAME  Arquitetura: $DEVICE_ARCH";
      echo "============================================================"; tail -n 200 "$GAMEDIR/log.txt"; } > "$LOGF" 2>/dev/null
    sed -i -E 's/(PASS |[Ss]enha[ =:]+|[Pp]assword[ =:]+|psk[ =:]+)[^ ]+/\1******/g' "$LOGF" 2>/dev/null
    echo "[launcher] Registro do erro salvo em $LOGF"
  fi
  LAST_LOVE_RC="${LOVE_RC:-0}"
  LOVE_RC=""

  # o app pediu para reiniciar (ex.: depois de instalar uma atualizacao)
  if [ -f "$CONFDIR/.restart_app" ]; then
    rm -f "$CONFDIR/.restart_app"
    echo "[launcher] Reiniciando o R36S PORTS STORE"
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
      PLAY_T0=$(date +%s)   # tempo de jogo: o app soma na volta
      (
        cd "${HOME:-/home/ark}" 2>/dev/null || cd /
        unset PORTSSTORE_OFFICIAL_DIR PORTSSTORE_OFFICIAL_PORTS_DIR PORTSSTORE_OFFICIAL_PORTS_AUTO PORTSSTORE_OFFICIAL_PM_DIR PORTSSTORE_OFFICIAL_XDG_ORIG PORTSSTORE_OFFICIAL_RETURN
        export XDG_DATA_HOME="$XDG_DATA_HOME_ORIG"
        if [ -n "$PH_LD_SET" ]; then export LD_LIBRARY_PATH="$PH_LD_ORIG"; else unset LD_LIBRARY_PATH; fi
        if [ -n "$PH_SDL_SET" ]; then export SDL_GAMECONTROLLERCONFIG="$PH_SDL_ORIG"; else unset SDL_GAMECONTROLLERCONFIG; fi
        bash -c "$GAME_CMD"
      )
      GAME_RC=$?
      echo "$PLAY_T0 $(date +%s)" > "$CONFDIR/.play_time" 2>/dev/null
      sync
      echo "[launcher] Jogo encerrado (codigo $GAME_RC); voltando ao R36S PORTS STORE"
      wait_display_free
      export PORTSSTORE_OFFICIAL_RETURN="game|$GAME_SYS"
    fi
    continue
  fi

  # o app pediu para iniciar um port (Detalhes do port > INICIAR). So um script
  # .sh que existe na raiz da pasta de ports; roda com o ambiente original do
  # sistema e, ao sair do jogo, o R36S PORTS STORE abre de novo na pagina do port.
  if [ -e "$CONFDIR/.run_port_target" ] || [ -L "$CONFDIR/.run_port_target" ]; then
    PORT_REQ=""
    if [ -f "$CONFDIR/.run_port_target" ] && [ ! -L "$CONFDIR/.run_port_target" ]; then
      PORT_REQ=$(head -n 1 "$CONFDIR/.run_port_target" 2>/dev/null)
    fi
    rm -f "$CONFDIR/.run_port_target" "$CONFDIR/.run_port"
    IFS='|' read -r PORT_UUID PORT_MOUNT PORT_DATA PORT_SCRIPTS PORT_SH PORT_ID PORT_EXTRA <<<"$PORT_REQ"
    PORT_RC=64
    if [[ "$PORT_ID" =~ ^instance:[0-9a-f]+$ && -z "$PORT_EXTRA" && -n "$PORT_UUID" &&
          "$PORT_REQ" == "$PORT_UUID|$PORT_MOUNT|$PORT_DATA|$PORT_SCRIPTS|$PORT_SH|$PORT_ID" ]]; then
      sync
      PLAY_T0=$(date +%s)
      run_selected_port "" "$PORT_SH" "$PORT_UUID" "$PORT_MOUNT" "$PORT_DATA" "$PORT_SCRIPTS"
      PORT_RC=$?
      if [ "$PORT_RC" = 0 ]; then
        echo "$PLAY_T0 $(date +%s)" > "$CONFDIR/.play_time" 2>/dev/null
      fi
    fi
    sync
    echo "[launcher] Port no destino identificado encerrado (codigo $PORT_RC); voltando à Store"
    wait_display_free
    export PORTSSTORE_OFFICIAL_PORT_RC="$PORT_RC"
    export PORTSSTORE_OFFICIAL_RETURN="target_port|$PORT_ID"
    continue
  fi
  if [ -f "$CONFDIR/.run_port" ]; then
    PORT_REQ=$(head -n 1 "$CONFDIR/.run_port" 2>/dev/null)
    rm -f "$CONFDIR/.run_port"
    PORT_SH=${PORT_REQ%%|*}
    PORT_ID=${PORT_REQ#*|}
    if [[ "$PORT_REQ" != *"|"* || "$PORT_ID" == *"|"* ]]; then
      echo "[launcher] Pedido inválido"
      continue
    fi
    sync
    PLAY_T0=$(date +%s)
    run_selected_port "$PORTS_DIR" "$PORT_SH"
    PORT_RC=$?
    if [ "$PORT_RC" = 0 ]; then
      echo "$PLAY_T0 $(date +%s)" > "$CONFDIR/.play_time" 2>/dev/null
    fi
    sync
    echo "[launcher] Port encerrado (codigo $PORT_RC); voltando à Store"
    wait_display_free
    export PORTSSTORE_OFFICIAL_PORT_RC="$PORT_RC"
    export PORTSSTORE_OFFICIAL_RETURN="port|$PORT_ID"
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
  [ -n "$TOOL_SH" ] || break
  echo "[launcher] Abrindo ferramenta: $TOOL_ID"
  if [ -f "$TOOL_SH" ]; then
    ( restore_frontend; bash "$TOOL_SH" )
    TOOL_RC=$?
  else
    TOOL_RC=2
  fi
  export PORTSSTORE_OFFICIAL_TOOL_RC="$TOOL_RC"
  wait_display_free
  echo "[launcher] Ferramenta encerrada ($TOOL_RC); voltando ao R36S PORTS STORE"
  export PORTSSTORE_OFFICIAL_RETURN="$TOOL_REQ"
done

# R36 Hub OS: nao ha EmulationStation para reiniciar (a interface e o proprio hub)


# O app pede para reiniciar o EmulationStation (para a lista de Ports atualizar)
if [ -f "$CONFDIR/.restart_es" ] && [ ! -f "$CONFDIR/.power" ]; then
  rm -f "$CONFDIR/.restart_es"
  # Loja de Temas pediu para ativar um tema: o ThemeSet do es_settings.cfg (o mesmo
  # que o menu do EmulationStation grava) so e trocado com o EmulationStation parado,
  # porque ele guarda as configuracoes na memoria. Backup antes; se a troca nao
  # conferir, o arquivo original volta.
  sync
  if [ -f "$CONFDIR/.es_theme" ]; then
    THEME_REQ=$(head -n 1 "$CONFDIR/.es_theme")
    rm -f "$CONFDIR/.es_theme"
    if ! /bin/bash "$GAMEDIR/bin/es_theme_apply.sh" --request "$THEME_REQ" "$CONFDIR" "${firmware:-}"; then
      echo "[launcher] Falha ao agendar a ativação do tema. Configuração preservada."
    fi
  else
    echo "[launcher] Reiniciando EmulationStation..."
    ( sleep 1; if (( EUID == 0 )); then systemctl restart emulationstation; else sudo -n systemctl restart emulationstation 2>/dev/null || systemctl restart emulationstation; fi ) &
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
      if (( EUID == 0 )); then
        systemctl "$POWER_REQ" 2>/dev/null || "$POWER_REQ"
      else
        sudo -n systemctl "$POWER_REQ" 2>/dev/null \
          || sudo -n "$POWER_REQ" 2>/dev/null \
          || systemctl "$POWER_REQ" 2>/dev/null \
          || "$POWER_REQ"
      fi
      ;;
  esac
fi

# codigo de saida do app (o supervisor do R36 Hub OS usa para detectar falhas)
exit "${LAST_LOVE_RC:-0}"
