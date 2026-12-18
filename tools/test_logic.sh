#!/usr/bin/env bash
# Runs Tests/ against Core/ (no keyboard, no interface). Needs a Swift toolchain with Swift Testing (Xcode 16+).
set -euo pipefail
cd "$(dirname "$0")/.."
PKG="build/logic"
rm -rf "${PKG}"
mkdir -p "${PKG}/Sources/KeyLinkCore" "${PKG}/Tests/KeyLinkCoreTests"
cp Core/*.swift "${PKG}/Sources/KeyLinkCore/"
cp Tests/*.swift "${PKG}/Tests/KeyLinkCoreTests/"
cat > "${PKG}/Package.swift" <<'PACKAGE'
// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "KeyLinkCore", platforms: [.macOS(.v13)], targets: [
    .target(name: "KeyLinkCore"),
    .testTarget(name: "KeyLinkCoreTests", dependencies: ["KeyLinkCore"]),
])
PACKAGE
swift test --package-path "${PKG}"
