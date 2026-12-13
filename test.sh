#!/bin/bash
# Tests ausführen. Mit reinen Command Line Tools muss SwiftPM den Pfad zu „Testing“ genannt bekommen.
set -euo pipefail
cd "$(dirname "$0")"

CLT=/Library/Developer/CommandLineTools
FRAMEWORKS="$CLT/Library/Developer/Frameworks"
if [ "$(xcode-select -p)" != "$CLT" ]; then
    exec swift test "$@"
fi
exec swift test "$@" \
    -Xswiftc -F -Xswiftc "$FRAMEWORKS" \
    -Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing" \
    -Xlinker -F -Xlinker "$FRAMEWORKS" \
    -Xlinker -rpath -Xlinker "$FRAMEWORKS" \
    -Xlinker -rpath -Xlinker "$CLT/Library/Developer/usr/lib"
