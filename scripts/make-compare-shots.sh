#!/bin/bash
# The site's before/after pictures (components/BeforeAfter.tsx), re-made.
#
#   scripts/make-compare-shots.sh [--compose-only]
#
# 1. Captures the real menu twice through the debug app's screenshot mode
#    (see scripts/make-app-screenshots.sh): once with the boost off, once with
#    it really on. Each blanks the screen for about six seconds, and nothing
#    of this Mac's desktop can be in the picture. The boost is switched on for
#    that one run with a launch argument; the debug build saves it, so the
#    script puts its setting (not the installed app's) back afterwards.
#    Don't run it while another MaxCandela is boosting: the debug app puts
#    the display back to normal when it quits.
# 2. scripts/make-compare-shots.swift draws a desktop around them and writes
#    assets/screenshots/compare-{normal,boosted}.png. No screenshot can record
#    backlight, so the normal one is the same picture darkened; the page says
#    so under the slider.
#
# Then run scripts/optimize-web-images.sh for the .webp files the site uses.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RAW="$ROOT/assets/screenshots/compare-raw"
MARGIN=44
mkdir -p "$RAW"

shoot() {
  local name="$1" enabled="$2"
  local frame; frame="$(mktemp -t maxcandela-shot)"
  rm -f "$frame"
  env APP_SANDBOX_CONTAINER_ID=screenshots MAXCANDELA_MENU_LAYOUT=flat \
      MAXCANDELA_FORCE_WIDGETS=1 MAXCANDELA_FORCE_TRIAL=licensed \
      MAXCANDELA_SHOT=main MAXCANDELA_SHOT_OUT="$frame" \
      "$ROOT/apps/macos/.build/debug/MaxCandela" -com.maxcandela.enabled "$enabled" \
      -com.maxcandela.menuBarHiderOn27 YES >/dev/null 2>&1 &
  local pid=$!
  for _ in $(seq 1 60); do [ -s "$frame" ] && break; sleep 0.1; done
  if [ -s "$frame" ]; then
    read -r x y w h < "$frame" || true
    sleep 0.4
    screencapture -x -R "$((x - MARGIN)),$((y - MARGIN / 2)),$((w + MARGIN * 2)),$((h + MARGIN * 2))" "$RAW/$name.full.png"
    echo "captured $name (${w}x${h} pt)"
  else
    echo "no menu reported for $name" >&2
  fi
  wait "$pid" 2>/dev/null || true
  rm -f "$frame"
  swift "$ROOT/scripts/crop-menu-shot.swift" "$RAW/$name.full.png" "$RAW/$name.png"
  rm -f "$RAW/$name.full.png"
}

if [ "${1:-}" != "--compose-only" ]; then
  (cd "$ROOT/apps/macos" && swift build >/dev/null)
  PREFS="$HOME/Library/Preferences/MaxCandela"   # a bare debug run's own
  WAS="$(defaults read "$PREFS" com.maxcandela.enabled 2>/dev/null || echo 0)"
  trap 'defaults write "$PREFS" com.maxcandela.enabled -int "$WAS"' EXIT
  shoot menu-boost-off NO
  shoot menu-boost-on YES
fi
swift "$ROOT/scripts/make-compare-shots.swift" "$RAW" "$ROOT/assets/screenshots"
