#!/usr/bin/env python3
"""Fail unless the IPA is a complete LiveContainer+SideStore with the sign-in fix."""
import plistlib
import sys
import zipfile

APP = "Payload/LiveContainer.app/"
SIDE = APP + "Frameworks/SideStoreApp.framework/"
NEEDED = [
    APP + "LiveContainer",
    APP + "Frameworks/SideStoreSupport.framework/SideStoreSupport",
    APP + "PlugIns/LiveWidgetExtension.appex/LiveWidgetExtension",
    SIDE + "SideStore",
    SIDE + "LCAppInfo.plist",
]
HEADERS = [b"X-Apple-Client-App-Name", b"X-Apple-I-Client-Bundle-Id", b"com.apple.dt.Xcode"]

problems = []
with zipfile.ZipFile(sys.argv[1]) as z:
    names = set(z.namelist())
    problems += ["missing file: " + n for n in NEEDED if n not in names]
    if SIDE + "SideStore" in names:
        binary = z.read(SIDE + "SideStore")
        problems += ["sign-in fix not in SideStore: " + h.decode() for h in HEADERS if h not in binary]
    if APP + "Info.plist" in names:
        info = plistlib.loads(z.read(APP + "Info.plist"))
        print("LiveContainer", info.get("CFBundleShortVersionString"), info.get("CFBundleIdentifier"))
        if "group.com.SideStore.SideStore" not in info.get("ALTAppGroups", []):
            problems.append("SideStore app group missing from Info.plist")

for p in problems:
    print("PROBLEM:", p)
print("FAILED" if problems else "OK: complete, with the sign-in fix")
sys.exit(bool(problems))
