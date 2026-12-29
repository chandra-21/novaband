#!/bin/bash
# Membuat versi Mac lalu membukanya. Pakai --no-open untuk hanya membuat.
source "$(dirname "$0")/common.sh"
APP="$B/Novaband.app/Contents"; mkdir -p "$APP/MacOS" "$APP/Resources/id.lproj"
swiftc "${FLAGS[@]}" -parse-as-library Novaband/*/*.swift Novaband/Bridge/BlueBand/*.swift -o "$APP/MacOS/Novaband"
cp Config/Info.plist "$APP/Info.plist"
for kv in CFBundleIdentifier=id.bandnav.mac CFBundleExecutable=Novaband CFBundleName=Novaband CFBundlePackageType=APPL CFBundleDevelopmentRegion=id CFBundleShortVersionString=0.1 CFBundleVersion=1 LSMinimumSystemVersion=14.0; do
  plutil -replace "${kv%%=*}" -string "${kv#*=}" "$APP/Info.plist"
done
codesign --force --sign - "$B/Novaband.app"
[ "${1:-}" = "--no-open" ] || open "$B/Novaband.app"
