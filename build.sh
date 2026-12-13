#!/bin/bash
# ShahanDensity — builds two IPAs on macOS. Needs Xcode (CLT is not enough, swiftc
# for iphoneos required) and ldid (brew install ldid; falls back to codesign ad-hoc).
# usage:  chmod +x build.sh && ./build.sh
# out:    build/ShahanDensity-full.ipa  (TrollStore no-sandbox entitlements — direct write works)
#         build/ShahanDensity-mdc.ipa   (no private entitlements — MDC path only, safest launch)
set -euo pipefail
cd "$(dirname "$0")"

APP=ShahanDensity
SRC=ShahanDensity
EXP=Exploit
OUT=build
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
TARGET=arm64-apple-ios15.0

rm -rf "$OUT"
mkdir -p "$OUT/obj"

echo "[1/4] C / ObjC exploit..."
xcrun clang -arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0 -I"$EXP" \
    -c "$EXP/vm_unaligned_copy_switch_race.c" -o "$OUT/obj/race.o"
xcrun clang -arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0 -I"$EXP" -fobjc-arc \
    -c "$EXP/helpers.m" -o "$OUT/obj/helpers.o"
xcrun clang -arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0 -I"$EXP" \
    -c "$EXP/respring.c" -o "$OUT/obj/respring.o"

echo "[2/4] swift..."
xcrun swiftc -sdk "$SDK" -target "$TARGET" -O -parse-as-library \
    -I"$EXP" \
    -import-objc-header "$SRC/$APP-Bridging-Header.h" \
    "$SRC"/*.swift \
    "$OUT/obj/race.o" "$OUT/obj/helpers.o" "$OUT/obj/respring.o" \
    -framework SwiftUI -framework UIKit -framework Foundation \
    -o "$OUT/$APP"

echo "[3/4] bundle..."
make_ipa() {
    local variant="$1" ents="$2"
    local stage="$OUT/stage-$variant"
    local app="$stage/Payload/$APP.app"
    mkdir -p "$app"
    cp "$OUT/$APP" "$app/$APP"
    cp "$SRC/Info.plist" "$app/Info.plist"
    if command -v ldid >/dev/null 2>&1; then
        ldid -S"$ents" "$app/$APP"
    else
        echo "  ldid not found — using codesign ad-hoc"
        codesign --force --sign - --entitlements "$ents" "$app/$APP"
    fi
    rm -f "$OUT/$APP-$variant.ipa"
    (cd "$stage" && zip -qry "../$APP-$variant.ipa" Payload)
}

echo "[4/4] sign + zip..."
make_ipa full entitlements-full.plist
make_ipa mdc entitlements-mdc.plist
echo "done:"
echo "  $OUT/$APP-full.ipa   <- install this one first (direct write on 15.8.8)"
echo "  $OUT/$APP-mdc.ipa    <- fallback if the full build crashes at launch"
