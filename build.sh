#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
case "${1:-app}" in
test)
    swiftc Sources/{Review,Inspection,DeepScan,Storage}.swift Tests/Checks.swift -o build/check
    build/check
    exit ;;
art)
    mkdir -p build/Flick.iconset
    swiftc Sources/{Review,Inspection,DeepScan,Storage,Board}.swift Tests/Artwork.swift -o build/art
    build/art
    iconutil -c icns build/Flick.iconset -o Media/Flick.icns
    exit ;;
esac
app=build/Flick.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
cp Media/Flick.icns "$app/Contents/Resources/"
for arch in arm64 x86_64; do
    swiftc -O -whole-module-optimization -target "$arch-apple-macos14.0" Sources/*.swift -o "build/Flick-$arch"
done
lipo -create build/Flick-{arm64,x86_64} -output "$app/Contents/MacOS/Flick"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
if [[ "${1:-}" == dmg ]]; then
    stage=$(mktemp -d build/stage.XXXXXX)
    ditto "$app" "$stage/Flick.app"
    ln -s /Applications "$stage/Applications"
    hdiutil create -ov -volname Flick -srcfolder "$stage" -format UDZO build/Flick.dmg
    hdiutil verify build/Flick.dmg
fi
