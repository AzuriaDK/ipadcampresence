#!/usr/bin/env bash
# Builds everything into ./dist:
#   CamPresence.tipa                                  - the app, for TrollStore
#   dk.azuria.campresence.watchdog_*_iphoneos-arm64.deb - watchdog, rootless jailbreak (palera1n rootless, Dopamine)
#   dk.azuria.campresence.watchdog_*_iphoneos-arm.deb   - watchdog, rootful jailbreak (palera1n rootful)
#
# Requires THEOS to be set (see scripts/setup-theos-linux.sh).
# Optional: BUILD_NUMBER=<n> sets CFBundleVersion.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
: "${THEOS:?THEOS must point to a Theos installation}"

rm -rf "$DIST"
mkdir -p "$DIST"

echo "==> Building app"
cd "$ROOT/app"
make clean >/dev/null 2>&1 || true
rm -rf .theos/_
make stage FINALPACKAGE=1
APP="$ROOT/app/.theos/_/Applications/CamPresence.app"
test -x "$APP/CamPresence"
if [ -n "${BUILD_NUMBER:-}" ]; then
  # Patch the staged copy only (Info.plist is not covered by the ldid signature).
  python3 - "$APP/Info.plist" "$BUILD_NUMBER" <<'EOF2'
import plistlib, sys
d = plistlib.load(open(sys.argv[1], "rb"))
d["CFBundleVersion"] = sys.argv[2]
plistlib.dump(d, open(sys.argv[1], "wb"))
EOF2
fi

TMP="$(mktemp -d)"
mkdir -p "$TMP/Payload"
cp -R "$APP" "$TMP/Payload/"
(cd "$TMP" && zip -qry "$DIST/CamPresence.tipa" Payload)
rm -rf "$TMP"

echo "==> Building watchdog (rootful + rootless)"
cd "$ROOT/watchdog"
rm -rf packages
make clean >/dev/null 2>&1 || true
make package FINALPACKAGE=1
make clean >/dev/null 2>&1 || true
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
cp packages/*.deb "$DIST/"

echo "==> Done"
ls -la "$DIST"
