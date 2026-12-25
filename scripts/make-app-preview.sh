#!/bin/bash
# Films the REAL app for the App Store preview: 35 seconds, screen and mouse are
# taken over, so don't touch either.
#
#   scripts/make-app-preview.sh <desktop.png> <out.mov>
#
# The debug app covers the whole screen with <desktop.png> (this display's size
# in pixels) and visits itself on a fixed timeline (PreviewFilm.swift and
# `runPreviewFilm` in MenuBarController.swift); `screencapture` records it, the
# real pointer included. Apple takes only captures of the app in a preview,
# 15 to 30 seconds, 1920x1080 for a Mac, so captions and cuts are added after.
#
# It runs from a copy with a name of its own: settings, the rating prompt's
# count and the exchange rates are the copy's, and are deleted afterwards.
# Needs Screen Recording and Accessibility for the terminal running it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DESKTOP="$1" OUT="$2" NAME=MaxCandelaFilm
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
[ "$(idle)" -ge "${MIN_IDLE:-20}" ] || { echo "The Mac is in use; nothing was filmed." >&2; exit 3; }

(cd "$ROOT/apps/macos" && swift build >/dev/null)
BIN="$ROOT/apps/macos/.build/debug/$NAME"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK" "$BIN"; defaults delete $NAME >/dev/null 2>&1 || true
      rm -f "$HOME/Library/Preferences/$NAME.plist"' EXIT
cp "$ROOT/apps/macos/.build/debug/MaxCandela" "$BIN"

# The same menu as the screenshots: see make-app-screenshots.sh.
env TZ=America/New_York APP_SANDBOX_CONTAINER_ID=screenshots MAXCANDELA_MENU_LAYOUT=flat \
    MAXCANDELA_FORCE_WIDGETS=1 MAXCANDELA_FORCE_TRIAL=licensed MAXCANDELA_WIDGET_DIR="$WORK" \
    MAXCANDELA_SHOT=film MAXCANDELA_SHOT_OUT="$WORK/go" MAXCANDELA_FILM_DESKTOP="$DESKTOP" \
    "$BIN" -com.maxcandela.menuBarHiderOn27 YES -com.maxcandela.hasSeenWelcome YES \
    -com.maxcandela.currency.to '("EUR","JPY","GBP")' -AppleLocale en_US -AppleLanguages '("en")' \
    >"$WORK/log" 2>&1 &
APP=$!
sleep 4   # the exchange rates arrive meanwhile
rm -f "$OUT"
screencapture -x -v -C -D 1 -V 28 "$OUT" >/dev/null 2>&1 &
CAMERA=$!
sleep 2
touch "$WORK/go"
# The camera stops by itself, about 26 seconds into the film; the app, which is
# what hides the desktop, stays for 29. (screencapture ignores an interrupt.)
wait "$CAMERA" 2>/dev/null || true
kill -0 "$APP" 2>/dev/null || { rm -f "$OUT"; echo "The app quit before the camera stopped; film deleted." >&2; exit 1; }
wait "$APP" || true
grep "film:" "$WORK/log" || true
[ -s "$OUT" ] && echo "filmed $OUT"
