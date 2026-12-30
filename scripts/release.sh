#!/bin/sh
# Builds build/release/CatPaw-<version>.dmg, which opens on any Apple silicon
# Mac with macOS 14+: signed with a Developer ID certificate and notarized by Apple.
# Next to it goes CatPaw-<version>.zip, which installed copies update themselves from.
#
#   CATPAW_NOTARY_PROFILE=<profile> scripts/release.sh <version>
#
# Make the profile once with: xcrun notarytool store-credentials <profile>
# Without it, the script stops after signing.
set -eu
cd "$(dirname "$0")/.."

version="${1:?usage: scripts/release.sh <version>}"
profile="${CATPAW_NOTARY_PROFILE:-}"
identity="${CATPAW_IDENTITY:-Developer ID Application}"
out=build/release
app="$out/CatPaw.app"
dmg="$out/CatPaw-$version.dmg"
zip="$out/CatPaw-$version.zip"

notarize() {
    # notarytool can exit 0 for a rejected upload, so check the verdict itself.
    result="$(xcrun notarytool submit "$1" --keychain-profile "$profile" --wait --timeout 30m)"
    echo "$result"
    echo "$result" | grep -q "status: Accepted" || { echo "Notarization failed for $1" >&2; exit 1; }
}

swift test
rm -rf "$out"
CATPAW_OUT="$out" CATPAW_VERSION="$version" CATPAW_IDENTITY="$identity" \
    CATPAW_BUILD_FLAGS="--arch arm64" scripts/make-app.sh
codesign --verify --strict --deep "$app"

if [ -z "$profile" ]; then
    echo "Signed $app, not notarized: CATPAW_NOTARY_PROFILE is not set."
    exit 0
fi

# Staple the app as well as the disk image, so it opens offline once copied out.
ditto -c -k --keepParent "$app" "$zip"
notarize "$zip"
rm "$zip"
xcrun stapler staple "$app"
ditto -c -k --keepParent "$app" "$zip"

mkdir "$out/dmg"
ditto "$app" "$out/dmg/CatPaw.app"
ln -s /Applications "$out/dmg/Applications"
hdiutil create -quiet -volname CatPaw -srcfolder "$out/dmg" -format UDZO "$dmg"
rm -r "$out/dmg"
codesign --timestamp --sign "$identity" "$dmg"
notarize "$dmg"
xcrun stapler staple "$dmg"

spctl --assess --type execute --verbose "$app"
spctl --assess --type open --context context:primary-signature --verbose "$dmg"
echo "Built $dmg and $zip"
echo "Upload both, or installed copies won't update themselves:"
echo "  gh release create v$version $dmg $zip"
