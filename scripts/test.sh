#!/bin/bash
# Runs the unit tests with Command Line Tools only (no Xcode).
#
# Swift Testing ships with CLT outside the default search paths, and SwiftPM
# only runs the tests when its own generated runner can import it too, so the
# flags are passed globally instead of per target. The Foundation overlay of
# Testing has no module in CLT, hence the disabled cross-import.
set -euo pipefail
cd "$(dirname "$0")/.."

FRAMEWORKS="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"

exec swift test \
    -Xswiftc -F -Xswiftc "${FRAMEWORKS}" \
    -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
    -Xlinker -F -Xlinker "${FRAMEWORKS}" \
    -Xlinker -rpath -Xlinker "${FRAMEWORKS}" \
    "$@"
