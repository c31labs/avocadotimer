#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT_ROOT="${1:-$REPO_ROOT/dist}"
TEMP_BASE="${TMPDIR:-/private/tmp}"
BUILD_ROOT="$(mktemp -d "$TEMP_BASE/avocado-focus-build.XXXXXX")"
MODULE_CACHE="$TEMP_BASE/avocado-focus-module-cache"
APP_BUNDLE="$BUILD_ROOT/Avocado Focus.app"
ICONSET="$BUILD_ROOT/AppIcon.iconset"
ARCHITECTURE="$(uname -m)"

cleanup() {
    if [[ -n "${BUILD_ROOT:-}" && "$BUILD_ROOT" == "$TEMP_BASE"/avocado-focus-build.* ]]; then
        rm -rf "$BUILD_ROOT"
    fi
}
trap cleanup EXIT

case "$ARCHITECTURE" in
    arm64|x86_64) ;;
    *)
        echo "Unsupported Mac architecture: $ARCHITECTURE" >&2
        exit 1
        ;;
esac

mkdir -p "$OUTPUT_ROOT" "$MODULE_CACHE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources" "$ICONSET"

export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFT_MODULECACHE_PATH="$MODULE_CACHE"

swiftc -swift-version 5 \
    "$REPO_ROOT/Scripts/make_icon.swift" \
    -o "$BUILD_ROOT/make_icon" \
    -framework AppKit

"$BUILD_ROOT/make_icon" "$BUILD_ROOT/AppIcon1024.png"

resize_icon() {
    local size="$1"
    local filename="$2"
    sips -z "$size" "$size" "$BUILD_ROOT/AppIcon1024.png" --out "$ICONSET/$filename" >/dev/null
}

resize_icon 16 icon_16x16.png
resize_icon 32 icon_16x16@2x.png
resize_icon 32 icon_32x32.png
resize_icon 64 icon_32x32@2x.png
resize_icon 128 icon_128x128.png
resize_icon 256 icon_128x128@2x.png
resize_icon 256 icon_256x256.png
resize_icon 512 icon_256x256@2x.png
resize_icon 512 icon_512x512.png
cp "$BUILD_ROOT/AppIcon1024.png" "$ICONSET/icon_512x512@2x.png"

swiftc -swift-version 5 \
    "$REPO_ROOT/Scripts/make_icns.swift" \
    -o "$BUILD_ROOT/make_icns"

"$BUILD_ROOT/make_icns" "$ICONSET" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

swiftc -swift-version 5 \
    "$REPO_ROOT/Scripts/make_sounds.swift" \
    -o "$BUILD_ROOT/make_sounds"

"$BUILD_ROOT/make_sounds" "$BUILD_ROOT/Sounds"
cp "$BUILD_ROOT/Sounds"/*.wav "$APP_BUNDLE/Contents/Resources/"

swiftc -swift-version 5 \
    -parse-as-library \
    -target "$ARCHITECTURE-apple-macosx13.0" \
    "$REPO_ROOT/Sources/AvocadoPomodoro.swift" \
    -o "$APP_BUNDLE/Contents/MacOS/AvocadoFocus" \
    -framework SwiftUI \
    -framework AppKit \
    -framework UserNotifications

cp "$REPO_ROOT/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$REPO_ROOT/Resources/PkgInfo" "$APP_BUNDLE/Contents/PkgInfo"
chmod +x "$APP_BUNDLE/Contents/MacOS/AvocadoFocus"

xattr -cr "$APP_BUNDLE"
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

ditto -c -k --norsrc --keepParent "$APP_BUNDLE" "$OUTPUT_ROOT/Avocado Focus.zip"
unzip -t "$OUTPUT_ROOT/Avocado Focus.zip" >/dev/null

echo "Built $OUTPUT_ROOT/Avocado Focus.zip"
