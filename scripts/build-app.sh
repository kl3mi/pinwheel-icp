#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ./app.conf
# These go into file names and Info.plist, so reject anything that needs escaping.
[[ "$APP_NAME" =~ ^[A-Za-z0-9][A-Za-z0-9\ -]*$ ]] || { echo "app.conf: invalid APP_NAME" >&2; exit 1; }
[[ "$BUNDLE_ID" =~ ^[A-Za-z0-9.-]+$ ]] || { echo "app.conf: invalid BUNDLE_ID" >&2; exit 1; }
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ && "$BUILD" =~ ^[0-9]+$ ]] || { echo "app.conf: invalid VERSION or BUILD" >&2; exit 1; }
executable="${APP_NAME// /}"
app="$PWD/dist/$APP_NAME.app"
module_cache="$PWD/.build/module-cache"
mkdir -p "$app/Contents/MacOS" "$module_cache" "$PWD/.build"

# macOS 14 (Sonoma) is the minimum supported release. Intel (x86_64) builds are
# first-class; set BUILD_UNIVERSAL=1 to produce one app for Intel and Apple silicon.
MIN_MACOS="${MACOSX_DEPLOYMENT_TARGET:-14.0}"
if [[ "${BUILD_UNIVERSAL:-0}" == "1" || "${ARCHS:-}" == "universal" ]]; then
  archs=(x86_64 arm64)
else
  read -r -a archs <<< "${ARCHS:-$(uname -m)}"
fi

binaries=()
for arch in "${archs[@]}"; do
  binary="$PWD/.build/$executable-$arch"
  find NativeApp/Sources -name '*.swift' -print0 | xargs -0 xcrun swiftc \
    -swift-version 5 -O -parse-as-library \
    -target "$arch-apple-macosx$MIN_MACOS" \
    -module-cache-path "$module_cache" \
    -o "$binary"
  binaries+=("$binary")
done

if (( ${#binaries[@]} > 1 )); then
  xcrun lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/$executable"
else
  cp "${binaries[0]}" "$app/Contents/MacOS/$executable"
fi
chmod +x "$app/Contents/MacOS/$executable"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$executable</string>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleName</key><string>$APP_NAME</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$BUILD</string>
<key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
mkdir -p "$app/Contents/Resources"
xcrun swiftc -module-cache-path "$module_cache" NativeApp/Sources/UI/BrandArtwork.swift scripts/make-icon.swift -o .build/make-icon
.build/make-icon "$PWD/.build/AppIcon.iconset"
python3 scripts/package-icon.py .build/AppIcon.iconset "$app/Contents/Resources/AppIcon.icns"
python3 scripts/package-pdf-editor.py "$app/Contents/Resources/PDFEditor"
cp NOTICE "$app/Contents/Resources/NOTICE.txt"
cp LICENSE "$app/Contents/Resources/GPL-3.0.txt"
cp NativeApp/LICENSE "$app/Contents/Resources/Satsuma-MIT.txt"
cp THIRD_PARTY_NOTICES.md "$app/Contents/Resources/THIRD_PARTY_NOTICES.md"
# Ad-hoc signing is enough on the Mac that built the app.
if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID_APPLICATION" "$app"
else
  codesign --force --sign - "$app"
fi
codesign --verify --deep --strict --verbose=2 "$app"
test -x "$app/Contents/MacOS/$executable"
plutil -lint "$app/Contents/Info.plist"
printf 'Built %s (%s, macOS %s+)\n' "$app" "$(xcrun lipo -archs "$app/Contents/MacOS/$executable")" "$MIN_MACOS"
