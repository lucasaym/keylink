#!/usr/bin/env bash
# Builds build/KeyLink-<version>.dmg from the app already in build/ (run `bash build.sh` first).
# macOS only: uses hdiutil. The release workflow runs this on a GitHub Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' build.sh)"
APP="build/KeyLink.app"
[ -d "${APP}" ] || { echo "Missing ${APP}: run bash build.sh first."; exit 1; }
codesign --verify --deep "${APP}"

STAGE="build/dmg"
DMG="build/KeyLink-${VERSION}.dmg"
rm -rf "${STAGE}" "${DMG}"
mkdir -p "${STAGE}"
ditto "${APP}" "${STAGE}/KeyLink.app"
ln -s /Applications "${STAGE}/Applications"
cp "docs/dmg/Read Me.txt" "${STAGE}/Read Me.txt"

# hdiutil sometimes reports "Resource busy" on CI machines: a few tries.
for attempt in 1 2 3; do
  if hdiutil create -volname "KeyLink ${VERSION}" -srcfolder "${STAGE}" -fs HFS+ -format UDZO -ov "${DMG}"; then
    break
  fi
  [ "${attempt}" -lt 3 ] || exit 1
  sleep 5
done
hdiutil verify "${DMG}"
echo "✓ ${DMG}"
