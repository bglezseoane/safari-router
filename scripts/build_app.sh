#!/bin/bash
# Builds build/Safari Router.app as a universal binary, with Command Line
# Tools only (no Xcode).
#
#   scripts/build_app.sh            build the bundle
#   scripts/build_app.sh --install  build and copy it to /Applications
#   scripts/build_app.sh --zip      build and zip it for a release
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Safari Router.app"
INSTALLED="/Applications/Safari Router.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"

# SwiftPM cannot build two architectures at once without Xcode, so each one
# is built on its own and the binaries are merged.
BINARIES=()
for ARCH in arm64 x86_64; do
    TRIPLE="${ARCH}-apple-macosx14.0"
    swift build -c release --triple "${TRIPLE}"
    BINARIES+=("$(swift build -c release --triple "${TRIPLE}" --show-bin-path)/SafariRouter")
done

rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "${APP}/Contents/MacOS/SafariRouter"
cp Resources/Info.plist "${APP}/Contents/"
cp Resources/AppIcon.icns "${APP}/Contents/Resources/"

# Ad-hoc signature: enough to run, but it changes on every build, so macOS
# forgets the Accessibility grant each time.
codesign --force --sign - --entitlements Resources/SafariRouter.entitlements "${APP}"
echo "Built ${APP} (${VERSION})"

case "${1:-}" in
--install)
    # Quit a running copy so the new binary is the one that handles links.
    pkill -x SafariRouter || true
    rm -rf "${INSTALLED}"
    cp -R "${APP}" "${INSTALLED}"
    echo "Installed ${INSTALLED}"
    echo "Grant Accessibility access again: System Settings > Privacy & Security >"
    echo "Accessibility (remove the old Safari Router entry and add the new one)."
    ;;
--zip)
    ZIP="build/SafariRouter-${VERSION}.zip"
    rm -f "${ZIP}"
    ditto -c -k --keepParent "${APP}" "${ZIP}"
    echo "Zipped ${ZIP}"
    ;;
esac
