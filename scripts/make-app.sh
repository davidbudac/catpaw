#!/bin/sh
# Builds build/CatPaw.app, signed for this Mac only.
# scripts/release.sh sets these variables to build one for other people.
set -eu
cd "$(dirname "$0")/.."

out="${CATPAW_OUT:-build}"
version="${CATPAW_VERSION:-2.0}"
identity="${CATPAW_IDENTITY:--}"
flags="-c release ${CATPAW_BUILD_FLAGS:-}"

# shellcheck disable=SC2086  # flags are meant to split
swift build $flags
# shellcheck disable=SC2086
binary="$(swift build $flags --show-bin-path)/CatPaw"

app="$out/CatPaw.app"
iconset="$out/CatPaw.iconset"
rm -rf "$app" "$iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$iconset"
cp "$binary" "$app/Contents/MacOS/CatPaw"
cp Sources/CatPaw/Fonts/*-LICENSE.txt "$app/Contents/Resources/"    # the fonts are in the program itself

for size in 16 32 128 256 512; do
    "$binary" icon "$iconset/icon_${size}x${size}.png" "$size"
    "$binary" icon "$iconset/icon_${size}x${size}@2x.png" "$((size * 2))"
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/CatPaw.icns"
rm -rf "$iconset"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>cz.davidbudac.catpaw</string>
    <key>CFBundleName</key><string>CatPaw</string>
    <key>CFBundleExecutable</key><string>CatPaw</string>
    <key>CFBundleIconFile</key><string>CatPaw</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

if [ "$identity" = - ]; then
    codesign --force --sign - "$app"
else
    # Notarization requires the hardened runtime and a trusted timestamp.
    codesign --force --options runtime --timestamp --sign "$identity" "$app"
fi
echo "Built $app"
