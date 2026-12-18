#!/usr/bin/env bash
# KeyLink — compilation sans Xcode (les Command Line Tools suffisent : xcode-select --install).
#
#   bash build.sh                      # compile build/KeyLink.app
#   bash build.sh --install            # idem + copie dans /Applications et lance
#   bash build.sh --deploy moi@mon-imac.local
#                                      # compile ici, installe et lance sur un autre Mac par SSH
#   Option : --arch universal|x86_64|arm64
#            universal par défaut sur Apple silicon ; x86_64 sur un Mac Intel
set -euo pipefail
cd "$(dirname "$0")"

VERSION="0.1.0"
MACOS_MIN="12.3"
NAME="KeyLink"
BID="com.lucasaymard.keylink"
APP="build/${NAME}.app"
INSTALL=0
DEPLOY=""
ARCH=""

say() { printf '\033[1m▸ %s\033[0m\n' "$*"; }
usage() { sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --install) INSTALL=1 ;;
    --deploy) shift; DEPLOY="${1:-}"; [ -n "${DEPLOY}" ] || { echo "--deploy attend user@hôte"; exit 1; } ;;
    --arch) shift; ARCH="${1:-}" ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Argument inconnu : $1"; usage; exit 1 ;;
  esac
  shift
done

command -v swiftc >/dev/null || { echo "swiftc introuvable. Lance : xcode-select --install"; exit 1; }
if [ -z "${ARCH}" ]; then
  if [ "$(uname -m)" = "arm64" ]; then ARCH="universal"; else ARCH="x86_64"; fi
fi
case "${ARCH}" in
  universal) ARCHS=(x86_64 arm64) ;;
  x86_64|arm64) ARCHS=("${ARCH}") ;;
  *) echo "Architecture inconnue : ${ARCH}"; exit 1 ;;
esac

rm -rf "${APP}" build/obj
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources/i18n" build/obj
cp Resources/AppIcon.icns Resources/StatusIcon.png Resources/StatusIcon@2x.png "${APP}/Contents/Resources/"
cp Resources/i18n/*.json "${APP}/Contents/Resources/i18n/"

SLICES=()
for a in "${ARCHS[@]}"; do
  say "Compilation de ${NAME} ${VERSION} (${a}, macOS ${MACOS_MIN}+)…"
  clang -O2 -Wall -arch "${a}" -mmacosx-version-min="${MACOS_MIN}" -c HID/KLHID.c -o "build/obj/KLHID-${a}.o"
  # Les Command Line Tools n'ont pas toutes les bibliothèques de compatibilité Swift de l'autre
  # architecture : inutiles à partir de macOS 12.3 (même réglage que le Viewer d'iMacLink).
  swiftc -O -parse-as-library -target "${a}-apple-macos${MACOS_MIN}" -runtime-compatibility-version none \
    -import-objc-header HID/KLHID.h -framework IOKit \
    Core/*.swift App/*.swift "build/obj/KLHID-${a}.o" \
    -o "build/obj/${NAME}-${a}"
  SLICES+=("build/obj/${NAME}-${a}")
done
lipo -create "${SLICES[@]}" -output "${APP}/Contents/MacOS/${NAME}"

cat > "${APP}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>${NAME}</string>
  <key>CFBundleIdentifier</key><string>${BID}</string>
  <key>CFBundleName</key><string>${NAME}</string>
  <key>CFBundleDisplayName</key><string>${NAME}</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>${MACOS_MIN}</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHumanReadableCopyright</key><string>© Lucas Aymard</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
</dict>
</plist>
PLIST
codesign --force --sign - "${APP}" >/dev/null
say "✓ ${APP} ($(lipo -archs "${APP}/Contents/MacOS/${NAME}"))"

if [ "${INSTALL}" = 1 ]; then
  DEST="/Applications/${NAME}.app"
  pkill -x "${NAME}" 2>/dev/null || true
  sleep 0.5
  rm -rf "${DEST}"
  ditto "${APP}" "${DEST}"
  touch "${DEST}"
  open "${DEST}"
  say "✓ Installé dans /Applications et lancé."
fi

if [ -n "${DEPLOY}" ]; then
  ZIP="build/${NAME}.zip"
  rm -f "${ZIP}"
  ditto -c -k --keepParent "${APP}" "${ZIP}"
  say "Copie vers ${DEPLOY}…"
  scp -q "${ZIP}" "${DEPLOY}:/tmp/KeyLink.zip"
  ssh "${DEPLOY}" 'bash -s' <<'REMOTE'
set -e
pkill -x KeyLink 2>/dev/null || true
sleep 1
rm -rf /Applications/KeyLink.app
ditto -x -k /tmp/KeyLink.zip /Applications/
rm -f /tmp/KeyLink.zip
/Applications/KeyLink.app/Contents/MacOS/KeyLink --diagnose || true
open /Applications/KeyLink.app 2>/dev/null || echo "  Installé : ouvre KeyLink depuis l'écran de ce Mac."
REMOTE
  say "✓ KeyLink installé sur ${DEPLOY}."
fi
