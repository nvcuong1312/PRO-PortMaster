## Notes

Thanks to PROTeam for creating [Pokemon Revolution Online](https://pokemonrevolution.net/) and to wild1walker for the [portmaster-unity](https://github.com/wild1walker/portmaster-unity) runtime. Port maintained by [nvcuong1312](https://github.com/nvcuong1312/PRO-PortMaster).

This is an experimental community port for ARM64 / aarch64 Linux handhelds with PortMaster and glibc 2.30 or later. Gameplay has been tested on TrimUI Brick with muOS. Other devices and firmware still need gameplay testing.

Supply your own APK from the [official download page](https://pokemonrevolution.net/en/Download). Place exactly one APK (Android Legacy version) in `proclient/gamedata/`, then launch PROClient. Python 3.8 or later, EGL / OpenGL ES 3.x, an internet connection and a PRO account are required. Allow at least 1 GB of free space for installation.

On first launch, setup extracts the APK's own ARM64 libraries and moves the APK to `proclient/base.apk` without modifying its contents. To update, exit the game and place one new APK in `proclient/gamedata/`. Settings in `proclient/data/` are retained. There is no hardcoded game-version or APK-hash restriction; future Android or engine changes may still require a runtime update.

For device verification, select the link in the game, then find the latest `startActivity(https://...)` URL in `proclient/log.txt`. Open that URL on a phone or computer, complete the CAPTCHA, approve the device by email and sign in again.

A region-transition crash was traced to streamed audio. By default, `proclient/audio.json` sets `disable_stream_music` to `true`, forcing `StreamMusic=0` before launch. This workaround has not yet been confirmed to eliminate the crash. Set it to `false` to manage Stream Music in the game's options yourself. The APK is not patched.

Setup errors are recorded in `proclient/setup.log`; game output is in `proclient/log.txt`. Logs and `proclient/data/` may contain personal information. Share the clean kit rather than a folder used to play. The kit contains no APK, extracted game libraries or account data.

## Controls

Button names follow your device's SDL / PortMaster mapping.

| Button | Action |
| --- | --- |
| D-pad | Move the cursor while pointer mode is enabled. |
| A | Tap/select; hold A and use the D-pad to drag. |
| Y | Toggle pointer mode. |
| Select + Start | Exit to the firmware's frontend. |

Enable Controller Support in the game's settings and turn pointer mode off with Y to use the game's controller input.
An on-screen keyboard is available when the game requests text input.

## Compile

The included ARM64 host is a prebuilt [portmaster-unity](https://github.com/wild1walker/portmaster-unity) runtime. Its release origin, checksums and local changes are documented in `SOURCES.txt` in the release ZIP. Dependency notices are included in `licenses/`.

To reproduce the controller Y correction from the included, already-stripped `ua_host64.original`, run this from the `proclient` directory:

```sh
python3 setup/fix-controller-y.py ua_host64
```

Do not strip the corrected host again: GNU strip removes the executable padding used by the correction. APK setup uses the player's own engine and native libraries, with no hardcoded game-version or APK-hash restriction. AI assistance was used in developing this port.
