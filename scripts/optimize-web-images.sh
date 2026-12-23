#!/usr/bin/env bash
# Re-encode the home page's before/after comparison shots into the responsive
# WebP variants that apps/web/components/BeforeAfter.tsx references.
#
# Why this exists: the sources are 3456×2234 PNG screenshots weighing ~5 MB
# each. Both were served raw and rel=preload'ed on /, so a first visit pulled
# 10.45 MB of images for a box CSS caps at 1240px. Next's <Image> optimizer is
# unavailable under `output: 'export'`, so the resizing happens here instead.
#
# The sources live in assets/screenshots/, NOT in apps/web/public/. Everything
# under public/ is published verbatim, so a 5 MB master kept there is a live
# crawlable URL on maxcandela.com that no page links to — 10.45 MB of the
# deploy serving no one. Same reason the brand master sits in assets/brand/.
# They were also named .jpg while being PNGs; renamed to match reality.
#
# Sizes: 1240 = the .ba container's max-width (globals.css), 2480 = the same at
# 2× DPR. The <img srcset> lets the browser pick; phones take the 1240w.
#
# Usage:  ./scripts/optimize-web-images.sh          (needs cwebp: brew install webp)
# Re-run after replacing either source screenshot, then commit the .webp files.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="$REPO_ROOT/assets/screenshots"
PUBLIC_DIR="$REPO_ROOT/apps/web/public"
QUALITY=80
WIDTHS=(2480 1240)
SOURCES=(compare-normal compare-boosted)

command -v cwebp >/dev/null 2>&1 || {
  echo "error: cwebp not found — install it with: brew install webp" >&2
  exit 1
}

for name in "${SOURCES[@]}"; do
  src="$SRC_DIR/$name.png"
  [ -f "$src" ] || { echo "error: missing source $src" >&2; exit 1; }

  for width in "${WIDTHS[@]}"; do
    out="$PUBLIC_DIR/$name-$width.webp"
    # -resize W 0 keeps the aspect ratio; -m 6 is the slowest/smallest setting.
    cwebp -q "$QUALITY" -resize "$width" 0 -m 6 -mt "$src" -o "$out" >/dev/null 2>&1
    printf '%-30s %6s KB\n' "$(basename "$out")" "$(( $(wc -c <"$out") / 1024 ))"
  done
done

# The hero's menu: the REAL main menu, captured by make-app-screenshots.sh
# (assets/screenshots/store/raw/main.png), cropped to the menu with
# transparent rounded corners. It replaced an HTML drawing of the menu that
# had drifted from the app (no icons, missing rows). Re-run this after
# make-app-screenshots.sh whenever the menu changes. Lossless: flat UI and
# text compress better that way than at q80, and stay sharp.
MENU_RAW="$REPO_ROOT/assets/screenshots/store/raw/main.png"
MENU_TMP="$(mktemp -t maxcandela-menu).png"
swift "$REPO_ROOT/scripts/crop-menu-shot.swift" "$MENU_RAW" "$MENU_TMP"
cwebp -lossless -m 6 -mt "$MENU_TMP" -o "$PUBLIC_DIR/menu-main-2x.webp" >/dev/null 2>&1
menu_w=$(sips -g pixelWidth "$MENU_TMP" | awk '/pixelWidth/ {print $2}')
cwebp -lossless -m 6 -mt -resize $((menu_w / 2)) 0 "$MENU_TMP" -o "$PUBLIC_DIR/menu-main-1x.webp" >/dev/null 2>&1
rm -f "$MENU_TMP"
for f in menu-main-2x menu-main-1x; do
  printf '%-30s %6s KB\n' "$f.webp" "$(( $(wc -c <"$PUBLIC_DIR/$f.webp") / 1024 ))"
done
echo "If the menu's size changed, update width/height in components/MenuMock.tsx."

# The widgets on the home page (#widgets): the drawing the App Store
# screenshot uses too, assets/screenshots/store/raw/Widgets.png, which
# make-app-screenshots.sh draws from the widget extension's own view code.
# Nothing is behind the widgets, so it goes on the page as it is. Lossless,
# for the same reason as the menu.
WIDGETS_RAW="$REPO_ROOT/assets/screenshots/store/raw/Widgets.png"
cwebp -lossless -m 6 -mt "$WIDGETS_RAW" -o "$PUBLIC_DIR/widgets-2x.webp" >/dev/null 2>&1
widgets_w=$(sips -g pixelWidth "$WIDGETS_RAW" | awk '/pixelWidth/ {print $2}')
cwebp -lossless -m 6 -mt -resize $((widgets_w / 2)) 0 "$WIDGETS_RAW" -o "$PUBLIC_DIR/widgets-1x.webp" >/dev/null 2>&1
for f in widgets-2x widgets-1x; do
  printf '%-30s %6s KB\n' "$f.webp" "$(( $(wc -c <"$PUBLIC_DIR/$f.webp") / 1024 ))"
done
echo "If the widgets picture's size changed, update WIDGETS_WIDTH/HEIGHT in app/page.tsx."

# The System section (#system): the menu, and the large widget cut out of the
# App Store shot's drawing (raw/SystemWidgets.png, large above medium).
SYSTEM_TMP="$(mktemp -t maxcandela-system).png"
swift "$REPO_ROOT/scripts/crop-menu-shot.swift" "$REPO_ROOT/assets/screenshots/store/raw/SystemTool.png" "$SYSTEM_TMP"
system_w=$(sips -g pixelWidth "$SYSTEM_TMP" | awk '/pixelWidth/ {print $2}')
cwebp -lossless -m 6 -mt "$SYSTEM_TMP" -o "$PUBLIC_DIR/system-menu-2x.webp" >/dev/null 2>&1
cwebp -lossless -m 6 -mt -resize $((system_w / 2)) 0 "$SYSTEM_TMP" -o "$PUBLIC_DIR/system-menu-1x.webp" >/dev/null 2>&1
SYSTEM_WIDGETS="$REPO_ROOT/assets/screenshots/store/raw/SystemWidgets.png"
cwebp -lossless -m 6 -mt -crop 0 0 688 688 "$SYSTEM_WIDGETS" -o "$PUBLIC_DIR/system-widget-2x.webp" >/dev/null 2>&1
cwebp -lossless -m 6 -mt -crop 0 0 688 688 -resize 344 0 "$SYSTEM_WIDGETS" -o "$PUBLIC_DIR/system-widget-1x.webp" >/dev/null 2>&1
rm -f "$SYSTEM_TMP"
for f in system-menu-2x system-menu-1x system-widget-2x system-widget-1x; do
  printf '%-30s %6s KB\n' "$f.webp" "$(( $(wc -c <"$PUBLIC_DIR/$f.webp") / 1024 ))"
done
echo "If the System menu's size changed, update its width/height in app/page.tsx."

echo
echo "Sources stay in assets/screenshots/ — they are the masters these .webp"
echo "files are re-encoded from, and they are outside public/ so they are not"
echo "published. Commit the regenerated .webp files."

