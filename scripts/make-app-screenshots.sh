#!/bin/bash
# App Store screenshots from the REAL menus.
#
#   scripts/make-app-screenshots.sh [shot…]
#
# With names ("main WorldClockTool") only those menus are captured again, and
# the rest come from the last run.
#
# 1. Builds the debug app and, once per shot, runs it in screenshot mode
#    (MAXCANDELA_SHOT — see the bottom of MenuBarController.swift): the app
#    covers the whole screen with an opaque backdrop, opens one real menu on
#    top of it and reports where it is. `screencapture -R` then grabs exactly
#    that rectangle, so none of your desktop can be in the picture.
#    Each shot blanks the screen for about six seconds.
# 2. scripts/make-app-screenshots.swift composes the captures into 2880x1800
#    App Store screenshots with a caption each.
#
# Needs Screen Recording permission for the terminal running it. Quit any
# running MaxCandela first — this script stops dev builds, not the store copy.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RAW="$ROOT/assets/screenshots/store/raw"
OUT="$ROOT/assets/screenshots/store"
MARGIN=44   # room for the menu's shadow

mkdir -p "$RAW"
cd "$ROOT/apps/macos"
swift build >/dev/null
BIN="$ROOT/apps/macos/.build/debug/MaxCandela"
pkill -f 'debug/MaxCandela' 2>/dev/null || true
sleep 1

# One capture. Extra VAR=value arguments are set for that run only.
#  - APP_SANDBOX_CONTAINER_ID makes the debug build take the App Store
#    build's tool list (Window Snapping is hidden when sandboxed).
#  - MAXCANDELA_MENU_LAYOUT=flat: the default layout, every tool listed.
#  - MAXCANDELA_FORCE_WIDGETS=1: a bare debug run has no widget extension,
#    and without one the menu leaves out "Add Desktop Widgets…", which the
#    App Store build shows (WidgetHelp).
#  - menuBarHiderOn27: on macOS 27 the sandboxed build hides Hide Menu Bar
#    Icons; the pictures show the full list, 30 tools, as on macOS 26. The
#    listing says that tool is for macOS 26 and earlier.
#  - TZ: the World Clock then doesn't tell where the picture was made.
# If the main menu shows "0.11× left" beside the boost, something on screen was
# in HDR at that moment (a video, say): take `main` again.
WANTED=" $* "
shoot() {
  local shot="$1"; shift
  if [ "$WANTED" != "  " ] && [[ "$WANTED" != *" $shot "* ]]; then return; fi
  local frame; frame="$(mktemp -t maxcandela-shot)"
  rm -f "$frame"
  env TZ=America/New_York APP_SANDBOX_CONTAINER_ID=screenshots MAXCANDELA_MENU_LAYOUT=flat \
      MAXCANDELA_FORCE_WIDGETS=1 MAXCANDELA_FORCE_TRIAL=licensed "$@" \
      MAXCANDELA_SHOT="$shot" MAXCANDELA_SHOT_OUT="$frame" \
      "$BIN" -com.maxcandela.menuBarHiderOn27 YES >/dev/null 2>&1 &
  local pid=$!
  # Whatever goes wrong in there, the backdrop must not stay on the screen.
  ( sleep 15; kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 &
  local guard=$!
  for _ in $(seq 1 60); do [ -s "$frame" ] && break; sleep 0.1; done
  if [ -s "$frame" ]; then
    # `|| true`: the file has no trailing newline, so read reports EOF.
    read -r x y w h < "$frame" || true
    sleep 0.4   # let the menu finish fading in
    screencapture -x -R "$((x - MARGIN)),$((y - MARGIN / 2)),$((w + MARGIN * 2)),$((h + MARGIN * 2))" "$RAW/$shot.png"
    echo "captured $shot (${w}x${h} pt)"
  else
    echo "no menu reported for $shot" >&2
  fi
  wait "$pid" 2>/dev/null || true
  pkill -P "$guard" 2>/dev/null || true
  kill "$guard" 2>/dev/null || true
  rm -f "$frame"
}

rm -f "$RAW/WindowSnapTool.png"   # removed from the App Store build
for shot in main ClipboardTool GeneratorTool WorldClockTool KeepAwakeTool \
            FocusTool BreaksTool DesktopTool WindowDimmerTool ExtraDockTool \
            SystemTool SystemPins; do   # these two with sample figures
  shoot "$shot"
done
# A free user's calendar: the grid, and the events row marked Pro. (A Pro
# capture would show this Mac's real events — never in a store screenshot.)
shoot MonthCalendarTool MAXCANDELA_FORCE_TRIAL=expired

# The widgets are not menus, so there is nothing to capture: they are drawn
# off screen from the extension's own view code and its sample figures
# (scripts/smoke/render-widgets.sh), with nothing behind them. A fixed moment
# and zone, so the World Clock doesn't tell where the picture was made. The
# moment must be in the future: once it has passed, the countdowns read 0:00.
WIDGETS="$(mktemp -d)"
TZ=America/Los_Angeles WIDGET_SHOT_TIME="$(date -u -v+1d +%Y-%m-%dT18:09:00Z)" \
  "$ROOT/scripts/smoke/render-widgets.sh" "$WIDGETS" >/dev/null
cp "$WIDGETS/showcase.png" "$RAW/Widgets.png"
cp "$WIDGETS/system-showcase.png" "$RAW/SystemWidgets.png"
rm -rf "$WIDGETS"

for f in "$RAW"/*.png; do
  case "$f" in *Widgets.png) ;; *) echo "$f" ;; esac
done | tr '\n' '\0' | xargs -0 swift "$ROOT/scripts/trim-menu-shot.swift"

swift "$ROOT/scripts/make-app-screenshots.swift" "$RAW" "$OUT"
