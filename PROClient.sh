#!/bin/bash

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source "$controlfolder/control.txt"
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR=/$directory/ports/proclient
CONFDIR="$GAMEDIR/conf/"
mkdir -p "$GAMEDIR/conf"
cd "$GAMEDIR"
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

export XDG_DATA_HOME="$CONFDIR"
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

# This APK host is ARM64 only; it does not use PORT_32BIT or 32-bit audio libraries.
if [ "$DEVICE_ARCH" != aarch64 ]; then
  pm_message "PROClient requires an ARM64 PortMaster system."
  sleep 5
  pm_finish
  exit 1
fi

# Install/update the player's APK and apply the region-change audio workaround.
if ! python3 "$GAMEDIR/setup/setup-game.py" "$GAMEDIR" > "$GAMEDIR/setup.log" 2>&1 ||
   ! python3 "$GAMEDIR/setup/configure-audio.py" "$GAMEDIR" >> "$GAMEDIR/setup.log" 2>&1; then
  cat "$GAMEDIR/setup.log"
  pm_message "PROClient setup stopped. Add your APK to proclient/gamedata; see setup.log."
  sleep 5
  pm_finish
  exit 1
fi

# PRO's touch-driven menus need a D-pad cursor; Y returns input to the gamepad.
export UA_POINTER=touch
export UA_POINTER_MOVE=dpad
export UA_POINTER_BUTTONS=a:left,b:right
export UA_POINTER_SPEED=0.65
export UA_POINTER_TOGGLE=y

$ESUDO chmod +x "$GAMEDIR/ua_host64"
$GPTOKEYB "ua_host64" -c "$GAMEDIR/proclient.gptk" &
pm_platform_helper "$GAMEDIR/ua_host64"
./ua_host64 "$GAMEDIR"

pm_finish
