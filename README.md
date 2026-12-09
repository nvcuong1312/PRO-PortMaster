# PRO-PortMaster

An experimental community port kit for running **Pokemon Revolution Online** on **ARM64 Linux handhelds with PortMaster**.

[Buy Me A Coffee](https://ko-fi.com/alcavic)

<img width="307" height="409" alt="1796788797217" src="https://github.com/user-attachments/assets/8fd81bb2-ba61-4bd4-90f0-7dada761461f" />
<img width="307" height="409" alt="1796788797329" src="https://github.com/user-attachments/assets/0237b6b8-d534-411c-9b66-cb7530b1aa50" />
<img width="307" height="409" alt="1796788797124" src="https://github.com/user-attachments/assets/04f794d8-5d5b-435d-a60b-6aac933656cc" />


## Requirements

- An **ARM64 / aarch64 Linux** system with PortMaster, a compatible glibc/C++ runtime, SDL2, and an **EGL / OpenGL ES 3.x** graphics driver. The included host does not run on 32-bit ARM or x86 systems.
- **Python 3.8 or later**, available as `python3`, including the standard `zipfile`/zlib modules.
- Hardware tested on **TrimUI Brick / muOS 2606.0**, with a 1024×768 display and 1 GB of RAM. Launch-script tests cover other firmware environments; gameplay on those devices has not yet been verified.
- Wi-Fi for signing in and playing online. The initial APK installation does not need to download another runtime.
- At least **1 GB of free space** is recommended during installation.
- Your own Pokemon Revolution Online APK with **`arm64-v8a`** libraries from the [official download page](https://pokemonrevolution.net/en/Download). Android Legacy is the build tested so far.

## Installation

1. Copy the complete `proclient` folder into **PortMaster's game-data directory**, `/$directory/ports/`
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
    ├── audio.json
    ├── setup/
    ├── licenses/
    └── gamedata/
        └── game.apk           # Add your own APK here; any filename is accepted.
```

For example, on the muOS card, the script belongs at `/mnt/mmc/ROMS/ports/PROClient.sh` while game data belongs at `/mnt/mmc/ports/proclient/`. If migrating an older installation that put everything under `ROMS/ports/`, move the complete `proclient` folder, including `data/`, to the PortMaster data location to keep your settings.

`CONFDIR` and `XDG_DATA_HOME` point to `proclient/conf/`, following the template. The Android host already stores preferences and game data in `proclient/data/`, so it does not need a `bind_directories` mount from the user's home directory.

## Controls

Button names follow your device's SDL / PortMaster mapping.

| Input | Action |
| --- | --- |
| D-pad | Move the cursor while pointer mode is enabled. |
| A | Tap/select at the cursor. Hold A and move the D-pad to drag. |
| Y | Toggle pointer mode. |
| Select + Start | Exit to the firmware's frontend. |

Enable **Controller Support** in the game's settings and turn pointer mode off with **Y**. An on-screen keyboard is available when the game requests text input.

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

To stop forcing this setting, change `proclient/audio.json` to the following, then change **Stream Music** in the game's options yourself:

```json
{
  "disable_stream_music": false
}
```

## Logs and personal data

| Path | Contents |
| --- | --- |
| `proclient/setup.log` | APK installation messages, including missing or invalid APK errors. |
| `proclient/log.txt` | Most recent game session. |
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

## PortMaster integration

The launcher follows the [standard Unity launch template](https://portmaster.games/contribute/porting/script-templates/) for the ARM64 route. PortMaster supplies device information, firmware modules, the controller/exit helper, platform integration, and cleanup. The script calls `pm_finish` after the game exits and uses no private signal traps, system-library scans, firmware-specific audio defaults, or test-only environment switches.

The host and APK libraries are ARM64, so `PORT_32BIT=Y` is not used. This differs from Unity ports that run an ARMv7 Android player.

Both bundled host binaries are stripped of debug/static symbols. Stripping preserves executable sections and dynamic exports; the runtime checksums in `controller-y-fix.json` and `SOURCES.txt` reflect the stripped files. These hashes apply to the host, not to the game APK.

AI assistance was used in developing this port. If submitting it to PortMaster, mention this in the PR and provide real hardware testing results. Passing local script checks is not a guarantee of acceptance or compatibility across all firmware.
