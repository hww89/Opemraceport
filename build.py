#!/usr/bin/env python3
# usage: build.py <openracer repo> <iPhoneOS sdk>
import os, plistlib, shutil, subprocess, sys
from PIL import Image, ImageDraw
repo, sdk = map(os.path.abspath, sys.argv[1:3])
here = os.path.dirname(os.path.abspath(__file__))
app = os.path.join(here, "build", "Payload", "OpenRacer.app")
shutil.rmtree(os.path.join(here, "build"), ignore_errors=True)
shutil.copytree(os.path.join(repo, "web"), os.path.join(app, "web"), ignore=shutil.ignore_patterns(".htaccess", "*.zip", ".DS_Store"))
import json
ti = os.path.join(app, "web", "tracks", "index.json")
ids = [i for i in json.load(open(ti)) if os.path.isfile(os.path.join(app, "web", "tracks", i, "track.json"))]
json.dump(ids, open(ti, "w"), indent=1)
for f in ("CREDITS.md",):
    shutil.copy(os.path.join(repo, f), app)
subprocess.check_call(["clang", "-target", "arm64-apple-ios16.4", "-isysroot", sdk, "-O2", "-fobjc-arc", "-Wall",
    "-fuse-ld=/usr/lib/llvm-18/bin/ld64.lld", "-mlinker-version=705", "-framework", "Foundation", "-framework", "UIKit", "-framework", "WebKit",
    "-framework", "AVFoundation", "-framework", "CoreGraphics", "-lobjc", os.path.join(here, "main.m"), os.path.join(here, "server.c"), "-o", os.path.join(app, "OpenRacer")])
icons = {"Icon60@2x.png": 120, "Icon60@3x.png": 180, "Icon76@2x~ipad.png": 152, "Icon83.5@2x~ipad.png": 167}
im = Image.new("RGB", (1024, 1024), (22, 27, 34)); d = ImageDraw.Draw(im)
for r in range(4):
    for c in range(5):
        if (r + c) % 2 == 0:
            x, y = 137 + c * 150, 212 + r * 150
            d.rectangle([x, y, x + 149, y + 149], fill=(255, 90, 31))
for name, s in icons.items():
    im.resize((s, s), Image.LANCZOS).save(os.path.join(app, name))
version = "2.5.0"
land = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
info = dict(CFBundleIdentifier="eu.openracer.iosport", CFBundleName="OpenRacer", CFBundleDisplayName="OpenRacer",
    CFBundleExecutable="OpenRacer", CFBundlePackageType="APPL", CFBundleShortVersionString=version, CFBundleVersion="1",
    CFBundleInfoDictionaryVersion="6.0", CFBundleSupportedPlatforms=["iPhoneOS"], DTPlatformName="iphoneos",
    MinimumOSVersion="16.4", LSRequiresIPhoneOS=True, UIDeviceFamily=[1, 2], UIRequiredDeviceCapabilities=["arm64"],
    UILaunchScreen={}, UIRequiresFullScreen=True, UIStatusBarHidden=True, UISupportedInterfaceOrientations=land,
    NSAppTransportSecurity={"NSAllowsLocalNetworking": True},
    NSMotionUsageDescription="Motion can be used to steer by tilting the device.",
    CFBundleIcons={"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["Icon60"]}})
info["CFBundleIcons~ipad"] = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["Icon60", "Icon76", "Icon83.5"]}}
with open(os.path.join(app, "Info.plist"), "wb") as f:
    plistlib.dump(info, f, fmt=plistlib.FMT_BINARY)
os.chmod(os.path.join(app, "OpenRacer"), 0o755)
subprocess.check_call(["zip", "-qr9", "OpenRacer.ipa", "Payload"], cwd=os.path.join(here, "build"))
