# PRO-PortMaster

An experimental community port kit for running **Pokemon Revolution Online** on **ARM64 Linux handhelds with PortMaster**. Supply your own Android APK; the kit installs the game using the engine and ARM64 libraries included in that APK.

Kit release: **2026-12-09**. This is not an official Pokemon Revolution Online client or port.

## Requirements

- An **ARM64 / aarch64 Linux** system with PortMaster, a compatible glibc/C++ runtime, SDL2, and an **EGL / OpenGL ES 3.x** graphics driver. The included host does not run on 32-bit ARM or x86 systems.
- **Python 3.8 or later**, including the standard `zipfile`/zlib modules. The launcher checks `python3`, then `python`; a custom interpreter can be selected in `proclient/port.env`.
- Hardware tested on **TrimUI Brick / muOS 2606.0**, with a 1024×768 display and 1 GB of RAM. Launch-script tests cover other firmware environments; gameplay on those devices has not yet been verified.
- Wi-Fi for signing in and playing online. The initial APK installation does not need to download another runtime.
- At least **1 GB of free space** is recommended during installation.
- Your own Pokemon Revolution Online APK with **`arm64-v8a`** libraries from the [official download page](https://pokemonrevolution.net/en/Download). Android Legacy is the build tested so far. The installer does not pin the game, Unity, metadata version, or APK checksum.

## PortMaster integration

The launcher follows the [PortMaster launch-script conventions](https://portmaster.games/contribute/porting/packaging/): it sources `control.txt`, the firmware's `mod_${CFW_NAME}.txt`, controller mappings, platform helpers, and the exit helper supplied by PortMaster.

Its bootstrap follows the standard template in order: `/opt/system/Tools/PortMaster`, `/opt/tools/PortMaster`, `$XDG_DATA_HOME/PortMaster`, then `/roms/ports/PortMaster`. The selected `control.txt` supplies the firmware's actual installation and ROM-card location; the launcher does not guess additional firmware-specific paths. Custom layouts can set `PROCLIENT_PORTMASTER_DIR` before starting the launcher.

| Firmware family | Launcher behavior |
| --- | --- |
| muOS | Uses the standard bootstrap's `control.txt` redirection; supplies ALSA/PipeWire defaults only when the firmware has not set them. |
| ArkOS / AmberELEC | Discovers Tools/ROM locations and uses the firmware's controller, audio, and platform settings. |
| ROCKNIX / JELOS | Preserves Wayland, PipeWire, and other settings supplied by PortMaster's firmware module. |
| KNULLI / other PortMaster systems | Uses XDG/ROM discovery and the platform's existing display and audio configuration. |

Outside muOS the launcher does not force ALSA or `/run`. It preserves `XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY`, `DISPLAY`, and SDL backend settings so the bundled host can use the available Wayland, KMSDRM, X11, or fbdev path. Only ARM64 variants with the required libraries and GLES driver are candidates; discovering PortMaster does not guarantee hardware/driver compatibility.

Missing dynamic libraries are reported in `proclient/runtime-check.log` when `ldd` is available. As in the template, optional **Linux ARM64** libraries use `proclient/libs.${DEVICE_ARCH}/` (normally `libs.aarch64/`), followed by `proclient/libs/` if present and the firmware's existing library path. The Android libraries in `proclient/lib/` are loaded by the host separately and must not be used as the Linux library search path.

## Installation

1. Copy the complete `proclient` folder into **PortMaster's game-data directory**, `/$directory/ports/`, using the ROM/card root supplied by `control.txt`.
2. Put `PROClient.sh` in the firmware's **Ports browser directory**. This is often the same directory as the game data, but some firmware separates the two.
3. Place **exactly one PRO APK** in `proclient/gamedata/`. Android Legacy is the tested build; any filename is accepted. Do not unpack the APK.
4. Start **PROClient** from your firmware's Ports browser. On muOS, select **External / Ports** if asked to assign a core.

On the first launch, the installer extracts the APK's own ARM64 libraries and renames the APK to `proclient/base.apk` without modifying its contents. Later launches reuse the installation until an update or repair is needed.

Your card should look like this:

```text
/$directory/ports/
├── PROClient.sh                # When the frontend and game data share a directory.
└── proclient/
    ├── ua_host64
    ├── ua_host64.original
    ├── proclient.gptk
    ├── port.env
    ├── setup/
    ├── licenses/
    └── gamedata/
        └── game.apk           # Add your own APK here; any filename is accepted.
```

The game directory is `/$directory/ports/proclient`, using `$directory` from PortMaster's `control.txt`. This also handles firmware that keeps launcher scripts and game data in separate locations. A custom installation can set `PROCLIENT_GAME_DIR` before launch.

For example, on the tested muOS card, the script belongs at `/mnt/mmc/ROMS/ports/PROClient.sh` while game data belongs at `/mnt/mmc/ports/proclient/`. If migrating an older installation that put everything under `ROMS/ports/`, move the complete `proclient` folder, including `data/`, to the PortMaster data location to keep your settings.

`CONFDIR` and `XDG_DATA_HOME` point to `proclient/conf/`, following the template. The Android host already stores preferences and game data in `proclient/data/`, so it does not need a `bind_directories` mount from the user's home directory.

## Controls

Button names follow your device's SDL / PortMaster mapping.

| Input | Action |
| --- | --- |
| D-pad | Move the cursor while pointer mode is enabled. |
| A | Tap/select at the cursor. Hold A and move the D-pad to drag. |
| B | Mapped to the right mouse button; the game may ignore this in touch mode. |
| X | Passed through as a gamepad button; the kit assigns no separate action. |
| Y | Toggle pointer mode. |
| Select + Start | Exit to the firmware's frontend. |

Enable **Controller Support** in the game's settings and turn pointer mode off with **Y**. An on-screen keyboard is available when the game requests text input.

The bundled runtime corrects reversed vertical controller input. Cursor movement and the on-screen keyboard keep their existing directions. If another device does not need this correction, uncomment the following line in `proclient/port.env`:

```sh
PROCLIENT_HOST=ua_host64.original
```

## Device verification

Players must accept the game's terms and sign in with their own accounts.

If the game asks you to open a verification link:

1. Select the link inside the game.
2. Open `proclient/log.txt` on a computer and find the latest `startActivity(https://...)` entry.
3. Open that URL in a browser on your phone or computer and complete the CAPTCHA.
4. Check your email, approve the device, and sign in to the game again.

## Audio workaround and known issue

A crash during region transitions was traced to `DownloadHandlerAudioClip.get_audioClip()`, while retrieving audio downloaded from the network. Before launching, the kit sets **`StreamMusic=0`** to try to avoid the streamed-music path.

**This workaround has not yet been confirmed to eliminate region-transition crashes.** Other audio settings are retained, and the APK is not patched.

To stop forcing this setting, uncomment the following line in `proclient/port.env`, then change **Stream Music** in the game's options yourself:

```sh
PROCLIENT_DISABLE_STREAM_MUSIC=0
```

## Logs and personal data

| Path | Contents |
| --- | --- |
| `proclient/setup.log` | APK installation messages, including missing or invalid APK errors. |
| `proclient/log.txt` | Most recent game session. |
| `proclient/log.prev.txt` | Previous game session. |
| `proclient/last-crash.log` | Most recently detected native crash. |
| `proclient/runtime-check.log` | Dynamic-library diagnostics, when `ldd` is available. |
| `proclient/data/` | The player's settings and personal game data. |

## Updating the game

1. Exit the game.
2. Place exactly one new APK in `proclient/gamedata/`.
3. Launch PROClient again.

The new APK supplies its own engine and native libraries. Game data in `proclient/data/` is retained. There is no hardcoded game-version or APK-hash restriction, though changes to Android/engine APIs may require a newer host runtime.

## Sharing the kit

The original kit archive contains no APK, Unity/game libraries extracted from an APK, accounts, email addresses, verification tokens, logs, or personal save data.

Share the clean kit archive rather than repacking a folder that has already been used to play. After installation, `base.apk`, `lib/`, `android_package.json`, `data/`, and generated logs may contain game content or private information.

Keep the copyright and license notices in [`proclient/licenses/`](proclient/licenses/). See [`SOURCES.txt`](SOURCES.txt) for runtime provenance and included modifications.

## Launcher regression tests

Run `bash tests/test-launcher.sh` on a system with Bash and standard shell tools. The tests use mock PortMaster, Python, and host programs to exercise discovery, firmware environment handling, interpreter selection, and startup failures. They do not launch the ARM64 game or claim gameplay compatibility on untested hardware.
