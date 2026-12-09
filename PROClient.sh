#!/bin/bash
# PROClient community port kit for muOS / ARM64. Supply your own APK.
PORTS_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
GAMEDIR="$PORTS_DIR/proclient"
controlfolder=/mnt/mmc/MUOS/PortMaster
if [ ! -r "$controlfolder/control.txt" ]; then
    echo "This port needs muOS with PortMaster installed." >&2
    exit 1
fi
source "$controlfolder/control.txt"
[ ! -f "$controlfolder/mod_${CFW_NAME}.txt" ] || source "$controlfolder/mod_${CFW_NAME}.txt"
get_controls
cd "$GAMEDIR" || exit 1
[ ! -f log.txt ] || mv -f log.txt log.prev.txt
exec >> "$GAMEDIR/log.txt" 2>&1
echo "PROClient PortKit: $(date -Iseconds), $DEVICE_NAME, $(uname -m)"

finish_error() {
    echo "$1" >&2
    if type pm_message >/dev/null 2>&1; then pm_message "$1"; sleep 6; fi
    type pm_finish >/dev/null 2>&1 && pm_finish
    exit 1
}
[ "$(uname -m)" = aarch64 ] || finish_error "PROClient needs ARM64 / aarch64 muOS."
command -v python3 >/dev/null || finish_error "Python 3 is required."
if ! python3 "$GAMEDIR/setup/setup-game.py" "$GAMEDIR" > "$GAMEDIR/setup.log" 2>&1; then
    cat "$GAMEDIR/setup.log"
    finish_error "$(tail -n 3 "$GAMEDIR/setup.log")"
fi

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run}"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
export SDL_AUDIODRIVER=alsa
export AUDIODEV=default
export UA_POINTER=touch
export UA_POINTER_MOVE=dpad
export UA_POINTER_BUTTONS=a:left,b:right
export UA_POINTER_SPEED=0.65
export UA_POINTER_TOGGLE=y
export UA_FPS=10
PROCLIENT_HOST=ua_host64
PROCLIENT_DISABLE_STREAM_MUSIC=1
[ ! -r "$GAMEDIR/port.env" ] || source "$GAMEDIR/port.env"
if [ "$PROCLIENT_DISABLE_STREAM_MUSIC" = 1 ]; then
    python3 "$GAMEDIR/setup/configure-audio.py" "$GAMEDIR" || finish_error "Could not save audio settings."
fi
case "$PROCLIENT_HOST" in
    ua_host64|ua_host64.original) ;;
    *) finish_error "Unknown runtime selected in port.env." ;;
esac
chmod +x "$GAMEDIR/$PROCLIENT_HOST"
[ -x "$GAMEDIR/$PROCLIENT_HOST" ] || finish_error "The ARM64 runtime is missing."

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

$GPTOKEYB "$PROCLIENT_HOST" -c "$GAMEDIR/proclient.gptk" &
hotkey_pid=$!
pm_platform_helper "$GAMEDIR/$PROCLIENT_HOST"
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
