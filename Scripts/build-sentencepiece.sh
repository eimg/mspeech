#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=0.2.1
cache=${SPM_BUILD_DIR:-"${TMPDIR:-/tmp}/mspeech-sentencepiece-$version"}
mkdir -p "$cache" Vendor
if ! command -v cmake >/dev/null && [ -d "$HOME/Library/Android/sdk/cmake/3.31.6/bin" ]; then
    export PATH="$HOME/Library/Android/sdk/cmake/3.31.6/bin:$PATH"
fi
archive="$cache/spm.tar.gz"
if [ ! -f "$archive" ]; then
    curl -fLsS --retry 2 "https://codeload.github.com/google/sentencepiece/tar.gz/refs/tags/v$version" -o "$archive.part"
    mv "$archive.part" "$archive"
fi
printf '%s  %s\n' c1a59e9259c9653ad0ade653dadff074cd31f0a6ff2a11316f67bee4189a8f1b "$archive" | shasum -a 256 -c
tar -xzf "$archive" -C "$cache"
src="$cache/sentencepiece-$version"
# Upstream assumes an Xcode toolchain macro for CLI targets. Only build the static library.
sed -i '' '/set_xcode_property(spm_/d' "$src/src/CMakeLists.txt"
mkdir -p "$cache/include"
cp "$src/src/sentencepiece_processor.h" "$cache/include/"
args=()
for sdk in iphoneos iphonesimulator; do
    build="$cache/spm-$sdk"
    cmake -S "$src" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
        -DSPM_ENABLE_SHARED=OFF -DSPM_ENABLE_TCMALLOC=OFF -DSPM_DISABLE_EMBEDDED_DATA=ON
    cmake --build "$build" --target sentencepiece-static -j 4
    args+=(-library "$build/src/libsentencepiece.a" -headers "$cache/include")
done
output="$cache/SentencePiece-$$.xcframework"
xcodebuild -create-xcframework "${args[@]}" -output "$output"
if [ -d Vendor/SentencePiece.xcframework ]; then
    mv Vendor/SentencePiece.xcframework "$cache/previous-$$.xcframework"
fi
mv "$output" Vendor/SentencePiece.xcframework
