#!/bin/bash
# Builds build/Safari Router.app with Command Line Tools only (no Xcode).
#
#   scripts/build_app.sh            build the bundle
#   scripts/build_app.sh --install  build and copy it to /Applications
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Safari Router.app"
INSTALLED="/Applications/Safari Router.app"

# SWIFT_BUILD_FLAGS passes extra flags to SwiftPM, e.g. --disable-sandbox when
# building inside another sandbox such as Homebrew's.
# shellcheck disable=SC2086
swift build -c release ${SWIFT_BUILD_FLAGS:-}

rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
# shellcheck disable=SC2086
cp "$(swift build -c release ${SWIFT_BUILD_FLAGS:-} --show-bin-path)/SafariRouter" "${APP}/Contents/MacOS/"
cp Resources/Info.plist "${APP}/Contents/"
cp Resources/AppIcon.icns "${APP}/Contents/Resources/"

# Ad-hoc signature: enough to run locally, but it changes on every build, so
# macOS forgets the Accessibility grant each time.
codesign --force --sign - --entitlements Resources/SafariRouter.entitlements "${APP}"
echo "Built ${APP}"

if [[ "${1:-}" == "--install" ]]; then
    # Quit a running copy so the new binary is the one that handles links.
    pkill -x SafariRouter || true
    rm -rf "${INSTALLED}"
    cp -R "${APP}" "${INSTALLED}"
    echo "Installed ${INSTALLED}"
    echo "Grant Accessibility access again: System Settings > Privacy & Security >"
    echo "Accessibility (remove the old Safari Router entry and add the new one)."
fi
