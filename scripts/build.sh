#!/bin/bash
# Builds build/MemoryBar.app.
#   --install  also copies it to /Applications and opens it
#   --release  builds for Apple silicon and Intel, and packs build/MemoryBar.zip
set -euo pipefail
cd "$(dirname "$0")/.."

options=(-c release)
if [[ "${1:-}" == "--release" ]]; then
    options+=(--arch arm64 --arch x86_64)
fi
swift build "${options[@]}"
app="build/MemoryBar.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cp "$(swift build "${options[@]}" --show-bin-path)/MemoryBar" "$app/Contents/MacOS/"
strip -S -x "$app/Contents/MacOS/MemoryBar"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x MemoryBar || true
    rm -rf /Applications/MemoryBar.app
    cp -R "$app" /Applications/
    open /Applications/MemoryBar.app
    echo "Installed in /Applications"
fi

if [[ "${1:-}" == "--release" ]]; then
    rm -f build/MemoryBar.zip
    ditto -c -k --norsrc --keepParent "$app" build/MemoryBar.zip
    echo "Packed build/MemoryBar.zip"
fi
