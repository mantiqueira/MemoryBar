#!/bin/bash
# Builds build/MemoryBar.app. Pass --install to copy it to /Applications and open it.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
app="build/MemoryBar.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/"
cp "$(swift build -c release --show-bin-path)/MemoryBar" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x MemoryBar || true
    rm -rf /Applications/MemoryBar.app
    cp -R "$app" /Applications/
    open /Applications/MemoryBar.app
    echo "Installed in /Applications"
fi
