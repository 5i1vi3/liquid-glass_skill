#!/bin/sh
# Copies CrystalKit into an app:  add.sh <app source folder>
set -eu
kit="$(cd "$(dirname "$0")/../CrystalKit" && pwd)"
[ -d "${1:-}" ] || { echo "Usage: add.sh <app source folder>"; exit 1; }
if [ -e "$1/CrystalKit" ]; then echo "$1/CrystalKit already exists. Left as it is."; else cp -R "$kit" "$1/CrystalKit"; sed -i '' '/TODO(human)/d' "$1/CrystalKit/Crystal.swift"; echo "Added $1/CrystalKit"; fi
if xcrun metal --version >/dev/null 2>&1; then echo "Metal Toolchain: ready"; else
  echo "Metal Toolchain: MISSING. Shaders won't build until it is installed (about 840 MB):"
  echo "  xcodebuild -downloadComponent MetalToolchain"
fi
