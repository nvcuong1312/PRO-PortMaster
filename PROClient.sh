#!/bin/bash
# PROClient community port kit for ARM64 PortMaster systems. Supply your own APK.
XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

# PortMaster's standard bootstrap. control.txt may redirect controlfolder to
# the firmware's actual installation (including muOS's card-based layout).
if [ -d "/opt/system/Tools/PortMaster/" ]; then
    controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
    controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
    controlfolder="$XDG_DATA_HOME/PortMaster"
else
    controlfolder="/roms/ports/PortMaster"
fi
controlfolder="${PROCLIENT_PORTMASTER_DIR:-$controlfolder}"
if [ ! -r "${controlfolder:-}/control.txt" ]; then
    echo "PortMaster control.txt not found. Install/update PortMaster, or set PROCLIENT_PORTMASTER_DIR." >&2
    exit 1
fi
source "$controlfolder/control.txt" || exit 1
# This host is ARM64; do not select a firmware's 32-bit library overrides.
unset PORT_32BIT
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
if ! type get_controls >/dev/null 2>&1; then
    echo "PortMaster get_controls is missing; update PortMaster." >&2
    exit 1
fi
get_controls

[ -n "${directory:-}${PROCLIENT_GAME_DIR:-}" ] || {
    echo "PortMaster did not provide its ROM directory; update PortMaster." >&2
    exit 1
}
# Use PortMaster's data-card location rather than guessing from the launcher.
GAMEDIR="${PROCLIENT_GAME_DIR:-/${directory#/}/ports/proclient}"
CONFDIR="$GAMEDIR/conf"
if [ ! -r "$GAMEDIR/setup/setup-game.py" ]; then
    echo "Game files missing: copy the complete proclient folder to $GAMEDIR" >&2
    exit 1
fi
mkdir -p "$CONFDIR" || exit 1
cd "$GAMEDIR" || exit 1
GAMEDIR="$(pwd -P)"
CONFDIR="$GAMEDIR/conf"
[ ! -f log.txt ] || mv -f log.txt log.prev.txt
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
echo "PROClient PortKit: $(date -Iseconds), ${CFW_NAME:-unknown}, ${DEVICE_NAME:-unknown}, $(uname -m)"
echo "PortMaster: $controlfolder; game: $GAMEDIR"

finish_error() {
    echo "$1" >&2
    if type pm_message >/dev/null 2>&1; then pm_message "$1"; sleep 6; fi
    type pm_finish >/dev/null 2>&1 && pm_finish
    exit 1
}
[ "$(uname -m)" = aarch64 ] || finish_error "This port ships an ARM64 / aarch64 Linux runtime; 32-bit ARM and x86 are not supported."
case "${DEVICE_ARCH:-aarch64}" in
    aarch64|arm64) ;;
    *) finish_error "This port requires an ARM64 PortMaster userspace and libraries." ;;
esac

# Firmware mod files own Wayland/KMSDRM/fbdev and audio settings. Preserve those
# and let SDL choose a backend, except for the tested muOS ALSA/PipeWire defaults.
case "${CFW_NAME:-}" in
    [mM][uU][oO][sS])
        export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run}"
        export SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-alsa}"
        export AUDIODEV="${AUDIODEV:-default}"
        ;;
    *)
        if [ -z "${XDG_RUNTIME_DIR:-}" ] && [ -d "/run/user/$(id -u)" ]; then
            export XDG_RUNTIME_DIR="/run/user/$(id -u)"
        fi
        ;;
esac
# Standard PortMaster config/library setup. No bind_directories is needed:
# ua_host64 already keeps Android preferences and game data in $GAMEDIR/data/.
export XDG_DATA_HOME="$CONFDIR"
[ ! -d "$GAMEDIR/libs" ] || export LD_LIBRARY_PATH="$GAMEDIR/libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH:-aarch64}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export SDL_GAMECONTROLLERCONFIG="${sdl_controllerconfig:-${SDL_GAMECONTROLLERCONFIG:-}}"
# Never add lib/ above: it contains Android/bionic libraries from the APK.
export UA_POINTER="${UA_POINTER:-touch}"
export UA_POINTER_MOVE="${UA_POINTER_MOVE:-dpad}"
export UA_POINTER_BUTTONS="${UA_POINTER_BUTTONS:-a:left,b:right}"
export UA_POINTER_SPEED="${UA_POINTER_SPEED:-0.65}"
export UA_POINTER_TOGGLE="${UA_POINTER_TOGGLE:-y}"
export UA_FPS="${UA_FPS:-10}"
PROCLIENT_HOST="${PROCLIENT_HOST:-ua_host64}"
PROCLIENT_DISABLE_STREAM_MUSIC="${PROCLIENT_DISABLE_STREAM_MUSIC:-1}"
[ ! -r "$GAMEDIR/port.env" ] || source "$GAMEDIR/port.env"

resolve_python() {
    local candidate
    for candidate in "${PROCLIENT_PYTHON:-}" python3 python; do
        [ -n "$candidate" ] || continue
        if command -v "$candidate" >/dev/null 2>&1 \
            && "$candidate" -c 'import sys, zipfile, zlib, hashlib; sys.exit(sys.version_info < (3, 8))' >/dev/null 2>&1; then
            printf '%s\n' "$candidate"
            return 0
        fi
        # A bad explicit path should be reported instead of silently ignored.
        [ -z "${PROCLIENT_PYTHON:-}" ] || return 1
    done
    return 1
}
PROCLIENT_PYTHON="$(resolve_python)" || finish_error "Python 3.8+ with zipfile/zlib is required. Install it or set PROCLIENT_PYTHON in port.env."
export PYTHONDONTWRITEBYTECODE=1
echo "Python: $PROCLIENT_PYTHON; SDL audio: ${SDL_AUDIODRIVER:-auto}; SDL video: ${SDL_VIDEODRIVER:-auto}"
if ! "$PROCLIENT_PYTHON" "$GAMEDIR/setup/setup-game.py" "$GAMEDIR" > "$GAMEDIR/setup.log" 2>&1; then
    cat "$GAMEDIR/setup.log"
    finish_error "$(tail -n 3 "$GAMEDIR/setup.log")"
fi
if [ "$PROCLIENT_DISABLE_STREAM_MUSIC" = 1 ]; then
    "$PROCLIENT_PYTHON" "$GAMEDIR/setup/configure-audio.py" "$GAMEDIR" || finish_error "Could not save audio settings."
fi
case "$PROCLIENT_HOST" in
    ua_host64|ua_host64.original) ;;
    *) finish_error "Unknown runtime selected in port.env." ;;
esac
[ -f "$GAMEDIR/$PROCLIENT_HOST" ] || finish_error "The ARM64 runtime is missing."
chmod +x "$GAMEDIR/$PROCLIENT_HOST"
[ -x "$GAMEDIR/$PROCLIENT_HOST" ] || finish_error "The ARM64 runtime is missing."
if command -v ldd >/dev/null 2>&1; then
    ldd "$GAMEDIR/$PROCLIENT_HOST" > "$GAMEDIR/runtime-check.log" 2>&1
    if grep -q 'not found' "$GAMEDIR/runtime-check.log"; then
        cat "$GAMEDIR/runtime-check.log"
        finish_error "Missing ARM64 runtime libraries. See proclient/runtime-check.log; install compatible firmware/libraries."
    fi
fi
[ -n "${GPTOKEYB:-}${GPTOKEYB2:-}" ] || finish_error "PortMaster's controller/exit helper is missing; update PortMaster."

game_pid=
hotkey_pid=
cleanup() {
    trap - EXIT INT TERM
    if [ -n "$game_pid" ]; then
        kill -TERM "$game_pid" 2>/dev/null
        for ((i=0; i<25; i++)); do
            kill -0 "$game_pid" 2>/dev/null || break
            sleep 0.2
        done
        kill -0 "$game_pid" 2>/dev/null && kill -KILL "$game_pid" 2>/dev/null
        wait "$game_pid" 2>/dev/null
    fi
    if [ -n "$hotkey_pid" ]; then
        kill -TERM "$hotkey_pid" 2>/dev/null
        wait "$hotkey_pid" 2>/dev/null
    fi
    type pm_finish >/dev/null 2>&1 && pm_finish
    return 0
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# The PortMaster variables may contain sudo/env wrappers and helper arguments.
if [ -n "${GPTOKEYB:-}" ]; then
    $GPTOKEYB "$PROCLIENT_HOST" -c "$GAMEDIR/proclient.gptk" &
else
    $GPTOKEYB2 "$PROCLIENT_HOST" -c "$GAMEDIR/proclient.gptk" &
fi
hotkey_pid=$!
if type pm_platform_helper >/dev/null 2>&1; then
    pm_platform_helper "$GAMEDIR/$PROCLIENT_HOST"
fi
"./$PROCLIENT_HOST" "$GAMEDIR" &
game_pid=$!
wait "$game_pid"
result=$?
game_pid=
if grep -Eq '^E/CRASH.*signal [0-9]+|^\[crash\]' "$GAMEDIR/log.txt"; then
    [ "$result" -ne 0 ] || result=139
    cp -f "$GAMEDIR/log.txt" "$GAMEDIR/last-crash.log"
    echo "PROClient native crash recorded in last-crash.log"
fi
echo "PROClient exited: $result"
exit "$result"
