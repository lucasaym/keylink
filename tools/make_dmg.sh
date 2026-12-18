#!/usr/bin/env bash
# Builds build/KeyLink-<version>.dmg from the app already in build/. macOS only.
# The look comes from docs/dmg: background, icons and settings.py (positions).
# The release workflow (.github/workflows/release.yml) runs this on a GitHub Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' build.sh)"
DMG="build/KeyLink-${VERSION}.dmg"
for app in "build/KeyLink.app"; do
  [ -d "${app}" ] || { echo "Missing ${app}: build it first."; exit 1; }
  codesign --verify --deep "${app}"
done

# The GitHub button is a real link file with its own icon: a background can't be clicked.
rm -rf build/dmg "${DMG}"
mkdir -p build/dmg
cp docs/dmg/GitHub.webloc build/dmg/GitHub.webloc
xcrun swift tools/set_icon.swift docs/dmg/GitHub.icns build/dmg/GitHub.webloc

# dmgbuild writes the window layout directly, without driving the Finder.
[ -x build/venv/bin/dmgbuild ] || {
  python3 -m venv build/venv
  build/venv/bin/pip install --quiet --disable-pip-version-check dmgbuild==1.6.5
}
build/venv/bin/dmgbuild -s docs/dmg/settings.py "KeyLink ${VERSION}" "${DMG}"
hdiutil verify -quiet "${DMG}"
echo "✓ ${DMG}"
