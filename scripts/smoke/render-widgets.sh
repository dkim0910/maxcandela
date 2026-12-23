#!/bin/bash
# Draws every widget, in every size and state, from the extension's real view
# code and sample data, into two pictures (dark and light) without placing a
# widget or opening a window. For checking layouts after a change.
#
#   scripts/smoke/render-widgets.sh [out dir]     default: apps/macos/build/widget-shots
#
# What it can't show: anything WidgetKit itself does — the system's widget
# background and margins, a countdown's digits moving, a reload. A widget's
# size reaches its view through the environment, which only WidgetKit can
# set, so the views are compiled from a copy in which the size is an
# ordinary parameter (the sed below).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SRC="$ROOT/apps/macos"
OUT="${1:-$SRC/build/widget-shots}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"
for f in "$SRC"/WidgetExtension/*.swift; do
  case "$(basename "$f")" in MaxCandelaWidgets.swift) continue ;; esac
  sed 's/@Environment(\\.widgetFamily) private var family/var family: WidgetFamily = .systemMedium/' "$f" > "$WORK/$(basename "$f")"
done
# Top-level code is only allowed in a file called main.swift.
cp "$ROOT/scripts/smoke/render-widgets.swift" "$WORK/main.swift"
# With the Fans widget, which store builds don't have (sheet fans-*.png only).
swiftc -O -D MAXCANDELA_FANS -o "$WORK/render" "$WORK"/*.swift \
  "$SRC"/Sources/MaxCandela/WidgetShared/*.swift "$SRC/Sources/MaxCandela/Tools/SystemStats.swift"
"$WORK/render" "$OUT"
