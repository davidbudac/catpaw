#!/bin/sh
# Builds the cat for the web page: ../public/cat.wasm. Needs Swift 6.4.4 from swift.org, or
# Docker, and Node to make it smaller.
set -eu
cd "$(dirname "$0")"
SWIFT=6.4.4
SDK=https://download.swift.org/swift-$SWIFT-release/wasm-sdk/swift-$SWIFT-RELEASE/swift-$SWIFT-RELEASE_wasm.artifactbundle.tar.gz
SDK_SUM=01e9c7af493f398d545050d5279901fff0fd9f3d0bd2fb345fd5ea862063a734
CLIPPER=https://github.com/AngusJohnson/Clipper2/archive/refs/tags/Clipper2_2.0.1.tar.gz
app=../../Sources/CatPaw work=.work
mkdir -p $work

# The app's own code, with the imports a browser doesn't have swapped for ours.
rm -rf Sources/Engine/App && mkdir -p Sources/Engine/App
cp $app/Motion/*.swift $app/Stage/Perch.swift Sources/Engine/App
for file in "$app"/Art/*.swift; do
    case $file in */PawRenderer.swift | */PreviewRenderer.swift | */Costume.swift) ;; *) cp "$file" Sources/Engine/App ;; esac
done
sed -i.bak -E 's/^import (AppKit|CoreGraphics|Foundation|simd)$/import Shim/' Sources/Engine/App/*.swift
sed -i.bak '/For the diary/,/^    }$/d' Sources/Engine/App/GiftArtist.swift    # makes an NSImage
rm Sources/Engine/App/*.bak
# Which day it is, is up to the page.
printf 'enum Costume: String, CaseIterable { case santa, witch, party }\n' > Sources/Engine/App/Costume.swift

if [ ! -d Sources/Polygons/clipper2 ]; then
    curl -sfL "$CLIPPER" | tar xz -C $work
    mkdir -p Sources/Polygons/clipper2
    cp $work/Clipper2*/CPP/Clipper2Lib/src/clipper.engine.cpp $work/Clipper2*/CPP/Clipper2Lib/src/clipper.offset.cpp Sources/Polygons/
    cp $work/Clipper2*/CPP/Clipper2Lib/include/clipper2/*.h Sources/Polygons/clipper2/
fi
if [ ! -f $work/sdk.tar.gz ]; then curl -sfL -o $work/sdk.tar.gz "$SDK"; fi
echo "$SDK_SUM  $work/sdk.tar.gz" | shasum -a 256 -c -

build='
    swift sdk list | grep -q "$VERSION.*wasm" || swift sdk install "$PWD/.work/sdk.tar.gz"
    sdk=$(swift sdk list | grep "$VERSION.*wasm" | grep -v embedded | head -1)
    swift build -c release --swift-sdk "$sdk" --scratch-path .work/build --static-swift-stdlib
    cp "$(swift build -c release --swift-sdk "$sdk" --scratch-path .work/build --show-bin-path)/Engine.wasm" .work/Engine.wasm
'
export VERSION=$SWIFT
# The compiler and the SDK have to be the same version. Xcode's own compiler can't link for the web.
if swift --version 2>/dev/null | grep -qF "(swift-$SWIFT-RELEASE)"; then
    sh -euc "$build"
else
    docker run --rm -v "$PWD":/src -w /src -e VERSION -e HOME=/src/$work -u "$(id -u):$(id -g)" swift:$SWIFT sh -euc "$build"
fi
mkdir -p ../public
# From 6 MB to under 4, or 1.4 as it travels. Takes a minute.
npx --yes -p binaryen@134.0.0 wasm-opt -Oz --strip-debug --strip-producers --enable-bulk-memory --enable-sign-ext \
    --enable-nontrapping-float-to-int --enable-mutable-globals --enable-multivalue --enable-reference-types \
    $work/Engine.wasm -o $work/small.wasm
cp $work/small.wasm ../public/cat.wasm
ls -l ../public/cat.wasm
