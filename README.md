# PRO-PortMaster

An experimental community port kit for running **Pokemon Revolution Online** on **muOS / ARM64** with PortMaster. Supply your own Android APK; the kit installs the game using the engine and ARM64 libraries included in that APK.

Kit release: **2026-12-09**. This is not an official Pokemon Revolution Online client or port.

## Requirements

- An ARM64 device running muOS, with PortMaster and Python 3.8 or later installed.
- Tested on **TrimUI Brick / muOS 2606.0**, with a 1024×768 display and 1 GB of RAM. Other devices and firmware have not been verified.
- Wi-Fi for signing in and playing online. The initial APK installation does not need to download another runtime.
- At least **1 GB of free space** is recommended during installation.
- Your own Pokemon Revolution Online APK from the [official download page](https://pokemonrevolution.net/en/Download). The APK must contain **ARM64 (`arm64-v8a`)** libraries. Android Legacy is the build tested so far.

The installer does **not** pin a game version, Unity version, metadata version, or APK SHA-256 checksum. Each APK uses its own engine, game code, and ARM64 libraries.

## Installation

1. Copy `PROClient.sh` and the entire `proclient` folder into your card's Ports directory, normally `/mnt/mmc/roms/ports/`.
2. Place **exactly one APK** in `proclient/gamedata/`. The filename can be anything; do not unpack it.
3. Open **PROClient** in the muOS game browser. If asked to assign a core, select **External / Ports**, as for other `.sh` ports.

Your card should look like this:

```text
/mnt/mmc/roms/ports/
├── PROClient.sh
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

On the first launch, the installer checks the APK and extracts its ARM64 libraries. The APK is renamed to `proclient/base.apk` without changing its contents. Later launches skip extraction unless the APK or installed libraries have changed.

Windows `.exe` and DLL files are not used by this kit.

## Controls

Button names follow your device's SDL / PortMaster mapping.

| Input | Action |
| --- | --- |
| D-pad | Move the cursor while pointer mode is enabled. |
| A | Tap/select at the cursor. Hold A and move the D-pad to drag. |
| B | Mapped to the right mouse button; the game may ignore this in touch mode. |
| X | Passed through as a gamepad button; the kit assigns no separate action. |
| Y | Toggle pointer mode. |
| Select + Start | Exit to muOS. |

There is no **Menu + L2** shortcut. To move with the controller, enable **Controller Support** in the game's settings and turn pointer mode off with **Y**. An on-screen keyboard is available when the game requests text input.

The bundled runtime corrects reversed vertical controller input. Cursor movement and the on-screen keyboard keep their existing directions. If another device does not need this correction, uncomment the following line in `proclient/port.env`:

```sh
PROCLIENT_HOST=ua_host64.original
```

## Device verification

Players must accept the game's terms and sign in with their own accounts.

muOS does not provide an Android browser. If the game asks you to open a verification link:

1. Select the link inside the game.
2. Open `proclient/log.txt` on a computer and find the latest `startActivity(https://...)` entry.
3. Open that URL in a browser on your phone or computer and complete the CAPTCHA.
4. Check your email, approve the device, and sign in to the game again.

If the URL expires, select the link in the game again to generate a new one.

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
| `proclient/data/` | The player's settings and personal game data. |

## Updating the game

1. Exit the game.
2. Place exactly one new APK in `proclient/gamedata/`.
3. Launch PROClient again.

The installer reads the new APK's version information, replaces the installed APK and its ARM64 libraries, and preserves `proclient/data/` and the player's settings. You do not need to delete your data to reinstall or update.

If you overwrite `proclient/base.apk` directly, changes in its ZIP directory are also detected so the libraries can be extracted again. Detection does not rely only on the APK's filename or size.

The kit does not modify APK contents or download game updates automatically. It imposes no game-version limit, but an update that changes Android or engine APIs may still require a compatible runtime update. Future game releases cannot be guaranteed to run in advance.

The SHA-256 values in `proclient/controller-y-fix.json` identify the original and corrected **host runtime executables**, not the game APK. They do not restrict game updates.

## Sharing the kit

The original kit archive contains no APK, Unity/game libraries extracted from an APK, accounts, email addresses, verification tokens, logs, or personal save data.

Share the clean kit archive rather than repacking a folder that has already been used to play. After installation, `base.apk`, `lib/`, `android_package.json`, `data/`, and generated logs may contain game content or private information.

Keep the copyright and license notices in [`proclient/licenses/`](proclient/licenses/). See [`SOURCES.txt`](SOURCES.txt) for runtime provenance and included modifications. The Vietnamese instructions remain available in [`HUONG_DAN.txt`](HUONG_DAN.txt).
