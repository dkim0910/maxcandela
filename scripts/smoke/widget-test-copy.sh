#!/bin/bash
# A test copy of the app with its widgets, to try them on this Mac without
# touching the installed MaxCandela: its own bundle IDs (so its own sandbox
# container) and its own app group (WidgetShare.group(forBundleID:), DEBUG).
#
#   scripts/smoke/widget-test-copy.sh            build, copy, sign
#   scripts/smoke/widget-test-copy.sh --launch   … and start it with sample AI figures
#   scripts/smoke/widget-test-copy.sh --remove   stop it and take everything away again
#
# Then: right-click the desktop ▸ Edit Widgets ▸ "MaxCandela Test".
#
# Signed with this Mac's Apple Development identity: a team-prefixed app
# group is only opened for a process signed by that team, and an ad hoc
# signature has no team. Nothing is registered with Apple (no provisioning).
set -euo pipefail
SRC="$(cd "$(dirname "$0")/../../apps/macos" && pwd)"
OUT="$SRC/build/WidgetTest"
DD="$SRC/build/widget-dd"
ID=com.maxcandela.MaxCandela.widgettest
GROUP=YU66583SCF.$ID
APP="$OUT/MaxCandela Test.app"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# By the end of its path, any case: the same folder can be reached as
# ~/Codes or ~/codes, and the process keeps whichever it was started with.
running() { pgrep -i -f "build/WidgetTest/MaxCandela Test.app/Contents/MacOS/MaxCandela" || true; }
# The copy's widget extension, which the system starts and keeps: left
# running, it goes on drawing the widgets with the build it was started
# from (seen 2026-12-20: three rebuilds later, still the first one's pictures).
extension() { pgrep -f "build/WidgetTest/MaxCandela Test.app/Contents/PlugIns/MaxCandelaWidgets.appex/Contents/MacOS/MaxCandelaWidgets" || true; }

if [ "${1:-}" = "--remove" ]; then
  for pid in $(running) $(extension); do kill "$pid"; done
  pluginkit -r "$APP/Contents/PlugIns/MaxCandelaWidgets.appex" 2>/dev/null || true
  "$LSREGISTER" -u "$APP" 2>/dev/null || true
  rm -rf "$OUT" "$DD"
  rm -rf "$HOME/Library/Group Containers/$GROUP" 2>/dev/null \
    || echo "Could not delete ~/Library/Group Containers/$GROUP: remove it in Finder."
  echo "Removed. Its sandbox containers stay in ~/Library/Containers ($ID, $ID.Widgets):"
  echo "macOS protects those; delete them in Finder if you want them gone."
  exit 0
fi

cd "$SRC"
xcodegen generate > /dev/null
mkdir -p "$OUT" "$DD"
xcodebuild -project MaxCandela.xcodeproj -scheme MaxCandela -configuration Debug -derivedDataPath "$DD" build \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= > "$OUT/build.log" 2>&1 \
  || { grep -E "error:" "$OUT/build.log" | head -20; exit 1; }

for pid in $(running) $(extension); do kill "$pid"; done
rm -rf "$APP"
BUILT="$DD/Build/Products/Debug/MaxCandela.app"
cp -R "$BUILT" "$APP"
# Xcode registers what it builds with Launch Services: left alone, the
# unmodified build would be offered in the widget gallery as "MaxCandela",
# under the store app's own bundle ID. Take it off the books and away.
pluginkit -r "$BUILT/Contents/PlugIns/MaxCandelaWidgets.appex" 2>/dev/null || true
"$LSREGISTER" -u "$BUILT" 2>/dev/null || true
rm -rf "$BUILT"

PB=/usr/libexec/PlistBuddy
APPEX="$APP/Contents/PlugIns/MaxCandelaWidgets.appex"
$PB -c "Set :CFBundleIdentifier $ID" "$APP/Contents/Info.plist"
$PB -c "Set :CFBundleDisplayName MaxCandela Test" "$APP/Contents/Info.plist"
$PB -c "Set :CFBundleName MaxCandela Test" "$APP/Contents/Info.plist"
$PB -c "Set :CFBundleIdentifier $ID.Widgets" "$APPEX/Contents/Info.plist"
# No claim on maxcandela: links, which stay with the installed app.
$PB -c "Delete :CFBundleURLTypes" "$APP/Contents/Info.plist" 2>/dev/null || true
sed "s/YU66583SCF\.com\.maxcandela\.MaxCandela/$GROUP/" Resources/MaxCandela.entitlements > "$OUT/app.entitlements"
sed "s/YU66583SCF\.com\.maxcandela\.MaxCandela/$GROUP/" Resources/MaxCandelaWidgets.entitlements > "$OUT/widgets.entitlements"
plutil -lint "$OUT/app.entitlements" "$OUT/widgets.entitlements" > /dev/null

SIGN=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
[ -n "$SIGN" ] || { echo "No Apple Development signing identity on this Mac."; exit 1; }
# Inside out, never --deep: the extension keeps its own entitlements.
for lib in "$APPEX"/Contents/MacOS/*.dylib "$APP"/Contents/MacOS/*.dylib; do
  [ -e "$lib" ] && codesign --force --sign "$SIGN" "$lib" 2>/dev/null
done
codesign --force --sign "$SIGN" --entitlements "$OUT/widgets.entitlements" "$APPEX" 2>/dev/null
codesign --force --sign "$SIGN" --entitlements "$OUT/app.entitlements" "$APP" 2>/dev/null
codesign --verify --deep --strict "$APP"
SIGNED="$(codesign -dv "$APP" 2>&1)"
case "$SIGNED" in
  *TeamIdentifier=YU66583SCF*) ;;
  *) echo "Signed, but not by team YU66583SCF: the group will stay shut."; exit 1 ;;
esac
echo "Built: $APP"

if [ "${1:-}" = "--launch" ]; then
  open -n -g "$APP" --env MAXCANDELA_WIDGET_SAMPLE=1
  sleep 3
  echo "Running as pid $(running). Widgets: right-click the desktop ▸ Edit Widgets ▸ MaxCandela Test."
fi
