#!/bin/bash
# MaxCandela for this Mac, with everything in it: the CPU temperature, the
# fans and the widgets, the Fans widget among them. No other build has both.
# The fan code is only in what Swift Package Manager builds, the widgets can
# only be built by Xcode; this puts the two together.
#
#   scripts/local-app.sh            build, sign, start
#   scripts/local-app.sh --build    … without starting it
#   scripts/local-app.sh --remove   stop it and take it away again
#
# Then: right-click the desktop ▸ Edit Widgets ▸ "MaxCandela Local".
#
# Never for the App Store: the app is not sandboxed and sets the fans as
# root (docs/notes/brightness.md, "Fan control in repo builds"). It is a
# DEBUG build, so Pro is unlocked, and it has a bundle ID, settings and an
# app group of its own: the installed MaxCandela is not touched. It runs on
# this Mac only (it finds its resource bundles in apps/macos/.build).
set -euo pipefail
SRC="$(cd "$(dirname "$0")/../apps/macos" && pwd)"
OUT="$SRC/build/Local"
DD="$SRC/build/local-dd"
ID=com.maxcandela.MaxCandela.local
GROUP=YU66583SCF.$ID
APP="$OUT/MaxCandela Local.app"
APPEX="$APP/Contents/PlugIns/MaxCandelaWidgets.appex"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
PB=/usr/libexec/PlistBuddy
# The app, not its root helper (same program, "--fan-helper"): that one
# hands the fans back and exits by itself when the app goes. And the widget
# extension, which the system would otherwise keep running with old code.
running() { pgrep -i -f "build/Local/MaxCandela Local.app/Contents/MacOS/MaxCandela$" || true; }
extension() { pgrep -i -f "build/Local/MaxCandela Local.app/Contents/PlugIns/MaxCandelaWidgets.appex/Contents/MacOS/MaxCandelaWidgets" || true; }
stop() {
  # SIGTERM would skip the app's own quit; asked to quit, it tidies up.
  if [ -n "$(running)" ]; then
    # Not "tell application … to quit", which may ask for Automation access.
    osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationsWithBundleIdentifier('$ID').js.forEach(a => a.terminate)" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -z "$(running)" ] && break; sleep 0.3; done
  fi
  for pid in $(running) $(extension); do kill "$pid" 2>/dev/null || true; done
}

if [ "${1:-}" = "--remove" ]; then
  stop
  pluginkit -r "$APPEX" 2>/dev/null || true
  "$LSREGISTER" -u "$APP" 2>/dev/null || true
  rm -rf "$OUT" "$DD"
  echo "Removed. Left: its settings ($ID in ~/Library/Preferences), its widgets' files"
  echo "(~/Library/Group Containers/$GROUP) and any widget you placed."
  exit 0
fi

mkdir -p "$OUT"
cd "$SRC"
xcodegen generate > /dev/null
echo "Building the app and its widgets…"
# By target, not by scheme: the scheme builds the app as well, and Xcode's
# app has no fan code (with this flag set it does not even compile).
xcodebuild -project MaxCandela.xcodeproj -target MaxCandelaWidgets -configuration Debug build \
  SYMROOT="$DD" OBJROOT="$DD/obj" \
  'OTHER_SWIFT_FLAGS=$(inherited) -D MAXCANDELA_FANS' ONLY_ACTIVE_ARCH=YES \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= \
  > "$OUT/widgets.log" 2>&1 &
WIDGETS=$!
swift build > "$OUT/app.log" 2>&1 || { grep -E "error:" "$OUT/app.log" | head -20; wait $WIDGETS || true; exit 1; }
wait $WIDGETS || { grep -E "error:" "$OUT/widgets.log" | head -20; exit 1; }
BUILT="$DD/Debug/MaxCandelaWidgets.appex"
[ -d "$BUILT" ] || { echo "Xcode left no widget extension at $BUILT"; exit 1; }

stop
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/PlugIns"
cp "$(swift build --show-bin-path)/MaxCandela" "$APP/Contents/MacOS/MaxCandela"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R "$BUILT" "$APPEX"
# Or the system offers this one's widgets too, under the store app's name.
pluginkit -r "$BUILT" 2>/dev/null || true
rm -rf "$BUILT"

$PB -c "Set :CFBundleIdentifier $ID" "$APP/Contents/Info.plist"
for key in CFBundleName CFBundleDisplayName; do
  $PB -c "Set :$key MaxCandela Local" "$APP/Contents/Info.plist" 2>/dev/null \
    || $PB -c "Add :$key string MaxCandela Local" "$APP/Contents/Info.plist"
done
$PB -c "Set :CFBundleIdentifier $ID.Widgets" "$APPEX/Contents/Info.plist"
# maxcandela: links stay with the installed app.
$PB -c "Delete :CFBundleURLTypes" "$APP/Contents/Info.plist" 2>/dev/null || true

# The app: the group and nothing else, so no sandbox. The widgets: as ever.
printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
  '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
  '<plist version="1.0"><dict><key>com.apple.security.application-groups</key>' \
  "<array><string>$GROUP</string></array></dict></plist>" > "$OUT/app.entitlements"
sed "s/YU66583SCF\.com\.maxcandela\.MaxCandela/$GROUP/" Resources/MaxCandelaWidgets.entitlements > "$OUT/widgets.entitlements"
plutil -lint "$OUT/app.entitlements" "$OUT/widgets.entitlements" "$APP/Contents/Info.plist" > /dev/null

SIGN=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
[ -n "$SIGN" ] || { echo "No Apple Development signing identity on this Mac."; exit 1; }
# Inside out, never --deep: the two have different entitlements.
for lib in "$APPEX"/Contents/MacOS/*.dylib; do
  [ -e "$lib" ] && codesign --force --sign "$SIGN" "$lib" 2>/dev/null
done
codesign --force --sign "$SIGN" --entitlements "$OUT/widgets.entitlements" "$APPEX" 2>/dev/null
codesign --force --sign "$SIGN" --entitlements "$OUT/app.entitlements" "$APP" 2>/dev/null
codesign --verify --deep --strict "$APP"
echo "Built: $APP"

[ "${1:-}" = "--build" ] && exit 0
open -n -g "$APP"
sleep 2
echo "Running as pid $(running). Widgets: right-click the desktop ▸ Edit Widgets ▸ MaxCandela Local."
