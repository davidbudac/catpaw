#!/bin/sh
# Builds build/CatPaw.app, signed for this Mac only.
set -eu
cd "$(dirname "$0")/.."

swift build -c release
binary="$(swift build -c release --show-bin-path)/CatPaw"

app=build/CatPaw.app
rm -rf "$app" build/CatPaw.iconset
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/CatPaw.iconset
cp "$binary" "$app/Contents/MacOS/CatPaw"

for size in 16 32 128 256 512; do
    "$binary" icon "build/CatPaw.iconset/icon_${size}x${size}.png" "$size"
    "$binary" icon "build/CatPaw.iconset/icon_${size}x${size}@2x.png" "$((size * 2))"
done
iconutil -c icns build/CatPaw.iconset -o "$app/Contents/Resources/CatPaw.icns"
rm -rf build/CatPaw.iconset

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>cz.davidbudac.catpaw</string>
    <key>CFBundleName</key><string>CatPaw</string>
    <key>CFBundleExecutable</key><string>CatPaw</string>
    <key>CFBundleIconFile</key><string>CatPaw</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>2.0</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$app"
echo "Built $app"
