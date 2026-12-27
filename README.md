# Opemraceport

An iOS app (iOS 16.4+) of [OpenRacer](https://github.com/WeArtStudioNL/openracer-agent-port) 2.5.0 (commit 244e1e4). OpenRacer is a fork of [digi-chris/OpenRacer](https://github.com/digi-chris/OpenRacer), released under GPLv3; so is this wrapper. Model credits: [CREDITS.md](CREDITS.md).

## Install
Download `OpenRacer.ipa` from **Releases**, then sign and install it with SideStore, AltStore or Sideloadly. Not yet tested on a real device.

## Build (Linux)
    python3 build.py <game repo> <iPhoneOS16.5.sdk from github.com/theos/sdks>

The output is `build/OpenRacer.ipa`. Changes to the game files: `tracks/index.json` drops `netherlands1` (missing from the game repo); `.zip` and `.htaccess` files are left out.
