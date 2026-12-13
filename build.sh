#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-app}" in
    test) exec swift test --disable-xctest ;;
    format) exec xcrun swift-format format -i -r Sources Tests Tools Package.swift ;;
    lint) exec xcrun swift-format lint --strict -r Sources Tests Tools Package.swift ;;
    art)
        mkdir -p build/Flick.iconset
        sources=()
        while IFS= read -r -d '' source; do
            sources+=("$source")
        done < <(find Sources -name '*.swift' ! -name FlickApp.swift -print0)
        swiftc -swift-version 6 -target "$(uname -m)-apple-macos14.0" "${sources[@]}" Tools/Artwork.swift -o build/art
        build/art
        iconutil -c icns build/Flick.iconset -o Media/Flick.icns
        exit ;;
    app|dmg) ;;
    *) echo "Usage: ./build.sh [app|dmg|test|format|lint|art]" >&2; exit 2 ;;
esac

app=build/Flick.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
cp Media/Flick.icns "$app/Contents/Resources/"
binaries=()
for arch in arm64 x86_64; do
    args=(-c release --triple "$arch-apple-macosx14.0")
    swift build "${args[@]}" --product Flick
    binaries+=("$(swift build "${args[@]}" --show-bin-path)/Flick")
done
lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/Flick"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
if [[ "${1:-}" == dmg ]]; then
    stage=$(mktemp -d build/stage.XXXXXX)
    ditto "$app" "$stage/Flick.app"
    ln -s /Applications "$stage/Applications"
    hdiutil create -ov -volname Flick -srcfolder "$stage" -format UDZO build/Flick.dmg
    hdiutil verify build/Flick.dmg
fi
