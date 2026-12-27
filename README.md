# Opemraceport

An iOS app (iOS 16.4+) of [OpenRacer](https://github.com/WeArtStudioNL/openracer-agent-port) 2.5.0 (commit 244e1e4). OpenRacer is a fork of [digi-chris/OpenRacer](https://github.com/digi-chris/OpenRacer), released under GPLv3; so is this wrapper. Model credits: [CREDITS.md](CREDITS.md).

## Install
The .ipa is split in the `ipa` folder because of GitHub's file size limit.

1. **Code > Download ZIP**, then unzip it in the Files app.
2. Run `ipa/join_openracer.py` in Pythonista 3. If it asks, pick each part.
3. Sign and install `OpenRacer.ipa` with SideStore, AltStore or Sideloadly.

iOS 16.4+. Not yet tested on a real device.

## Build (Linux)
    python3 build.py <game repo> <iPhoneOS16.5.sdk from github.com/theos/sdks>

The output is `build/OpenRacer.ipa`. Changes to the game files: `tracks/index.json` drops `netherlands1` (missing from the game repo); `.zip` and `.htaccess` files are left out.
