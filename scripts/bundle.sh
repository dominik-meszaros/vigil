#!/usr/bin/env bash
# Builds build/Vigil.app (universal, ad-hoc signed). Usage: scripts/bundle.sh
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-1.0}"
swift build ${SWIFT_BUILD_FLAGS:-} -c release --arch arm64 --arch x86_64 --product Vigil
BIN="$(swift build ${SWIFT_BUILD_FLAGS:-} -c release --arch arm64 --arch x86_64 --show-bin-path)"
OUT="build/Vigil.app"
rm -rf "$OUT"; mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN/Vigil" "$OUT/Contents/MacOS/Vigil"
ICONSET="$(mktemp -d)/AppIcon.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/vigil.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/vigil.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$OUT/Contents/Resources/AppIcon.icns"
cp Resources/vigil.png "$OUT/Contents/Resources/AppIcon.png"
cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Vigil</string>
  <key>CFBundleIdentifier</key><string>app.desktopgoods.vigil.oss</string>
  <key>CFBundleExecutable</key><string>Vigil</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>DGSlug</key><string>vigil</string>
</dict></plist>
PLIST
codesign --force --deep --sign - "$OUT"
echo "Built $OUT"
