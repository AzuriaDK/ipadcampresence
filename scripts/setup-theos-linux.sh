#!/usr/bin/env bash
# Installs Theos + the Linux iOS toolchain + the iOS 15.6 SDK into $THEOS
# (default ~/theos). Works on Ubuntu/Debian x86_64 (also used by GitHub Actions).
set -euo pipefail

THEOS="${THEOS:-$HOME/theos}"
export THEOS

if command -v apt-get >/dev/null 2>&1; then
  SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
  $SUDO apt-get update -q
  $SUDO apt-get install -y -q git curl zip unzip rsync perl fakeroot xz-utils libplist-utils >/dev/null || \
  $SUDO apt-get install -y -q git curl zip unzip rsync perl fakeroot xz-utils >/dev/null
fi

if [ ! -d "$THEOS/makefiles" ]; then
  git clone --quiet --recursive --depth 1 https://github.com/theos/theos.git "$THEOS"
fi

if [ ! -x "$THEOS/toolchain/linux/iphone/bin/clang" ]; then
  mkdir -p "$THEOS/toolchain"
  curl -fsSL -o /tmp/iOSToolchain.tar.xz \
    https://github.com/L1ghtmann/llvm-project/releases/latest/download/iOSToolchain-x86_64.tar.xz
  tar -xJf /tmp/iOSToolchain.tar.xz -C "$THEOS/toolchain"
  rm -f /tmp/iOSToolchain.tar.xz
fi

if [ ! -d "$THEOS/sdks/iPhoneOS15.6.sdk" ]; then
  rm -rf /tmp/theos-sdks
  git clone --quiet --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks.git /tmp/theos-sdks
  (cd /tmp/theos-sdks && git sparse-checkout set iPhoneOS15.6.sdk)
  mkdir -p "$THEOS/sdks"
  mv /tmp/theos-sdks/iPhoneOS15.6.sdk "$THEOS/sdks/"
  rm -rf /tmp/theos-sdks
fi

echo "Theos ready at $THEOS"
