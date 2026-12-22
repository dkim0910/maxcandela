#!/usr/bin/env bash
# Builds MaxCandela.app from the SwiftPM project and (optionally) a signed
# .pkg for Mac App Store upload.
#
# Usage:
#   scripts/bundle-macos.sh                  # ad-hoc signed .app (local testing)
#   SIGN_IDENTITY="Apple Distribution: …" \
#   INSTALLER_IDENTITY="3rd Party Mac Developer Installer: …" \
#   PROVISIONING_PROFILE=path/to/MaxCandela_MAS.provisionprofile \
#   scripts/bundle-macos.sh --pkg            # App Store-ready .pkg
#
# App Store submission checklist (after this script):
#   1. App Store Connect: create the app (bundle ID com.maxcandela.MaxCandela)
#   2. Create IAPs: com.maxcandela.pro.lifetime ($14.99 non-consumable),
#      com.maxcandela.pro.monthly ($1.99 auto-renewable)
#   3. Upload dist/MaxCandela.pkg with Transporter.app

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MACOS_DIR="$REPO_ROOT/apps/macos"
DIST="$REPO_ROOT/dist"
APP="$DIST/MaxCandela.app"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"   # "-" = ad-hoc

# Load secrets (GA_API_SECRET, signing identities, …) from a gitignored .env at
# the repo root if present, so they never live in the repo or the shell history.
if [[ -f "$REPO_ROOT/.env" ]]; then
    set -a; source "$REPO_ROOT/.env"; set +a
    echo "==> Loaded $REPO_ROOT/.env"
fi

echo "==> Building release binary (universal)…"
cd "$MACOS_DIR"
swift build -c release --arch arm64 --arch x86_64
BIN="$MACOS_DIR/.build/apple/Products/Release/MaxCandela"

echo "==> Generating icon…"
ICONSET="$DIST/AppIcon.iconset"
rm -rf "$ICONSET"
swift "$REPO_ROOT/scripts/make-icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$DIST/AppIcon.icns"

echo "==> Assembling ${APP}…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MaxCandela"
cp "$MACOS_DIR/Resources/Info.plist" "$APP/Contents/Info.plist"

# Inject GA4 credentials from the environment (never stored in the repo). Unset
# => keys stay empty => analytics disabled. Set GA_MEASUREMENT_ID / GA_API_SECRET
# (e.g. from a gitignored .env you `source`) for a real analytics release.
if [[ -n "${GA_MEASUREMENT_ID:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :GAMeasurementID $GA_MEASUREMENT_ID" "$APP/Contents/Info.plist"
    echo "==> Injected GA measurement ID"
fi
if [[ -n "${GA_API_SECRET:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :GAApiSecret $GA_API_SECRET" "$APP/Contents/Info.plist"
    echo "==> Injected GA API secret"
fi
# RevenueCat *public* SDK key (appl_…) — same mechanism, same "unset => off"
# rule (ConversionTracker). Public by design, so pasting it straight into
# Resources/Info.plist is also fine; .env just keeps one place for all keys.
if [[ -n "${RC_PUBLIC_API_KEY:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :RCPublicAPIKey $RC_PUBLIC_API_KEY" "$APP/Contents/Info.plist"
    echo "==> Injected RevenueCat public API key"
fi
cp "$DIST/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# Mac App Store builds must embed their provisioning profile.
if [[ -n "${PROVISIONING_PROFILE:-}" ]]; then
    echo "==> Embedding provisioning profile…"
    cp "$PROVISIONING_PROFILE" "$APP/Contents/embedded.provisionprofile"
elif [[ "${1:-}" == "--pkg" ]]; then
    echo "warning: no PROVISIONING_PROFILE set — App Store uploads will be rejected without one" >&2
fi

echo "==> Codesigning (identity: $SIGN_IDENTITY)…"
codesign --force --options runtime \
    --entitlements "$MACOS_DIR/Resources/MaxCandela.entitlements" \
    --sign "$SIGN_IDENTITY" \
    "$APP"
codesign --verify --verbose=2 "$APP"

if [[ "${1:-}" == "--pkg" ]]; then
    : "${INSTALLER_IDENTITY:?Set INSTALLER_IDENTITY for --pkg (3rd Party Mac Developer Installer: …)}"
    echo "==> Building App Store package…"
    productbuild --component "$APP" /Applications \
        --sign "$INSTALLER_IDENTITY" \
        "$DIST/MaxCandela.pkg"
    echo "Done: $DIST/MaxCandela.pkg"
else
    echo "Done: $APP"
    echo "(Run with --pkg and signing identities for an App Store upload.)"
fi
