#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
version=$1
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected a version like 0.1.0'; exit 1; }
app="build/Alloy Performance Toolkit.app"
contents="$app/Contents"
zip=build/Alloy-Performance-Toolkit.zip
rm -rf "$app" build/Icon.iconset
mkdir -p "$contents"/{MacOS,Frameworks,Helpers,Resources} build/Icon.iconset
cp LICENSE controls.conf variant.conf "$contents/Resources/"
swift scripts/icon.swift build/Icon.iconset
iconutil -c icns build/Icon.iconset -o "$contents/Resources/Icon.icns"
cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.woahitsraj.alloy-performance-toolkit</string>
<key>CFBundleName</key><string>Alloy Performance Toolkit</string>
<key>CFBundleIconFile</key><string>Icon.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>Installer</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
clang -Wall -Werror -arch x86_64 -mmacosx-version-min=15.0 -dynamiclib -fobjc-arc \
  -framework Foundation -framework Metal -install_name @rpath/Toolkit.dylib \
  Toolkit.m -o "$contents/Frameworks/Toolkit.dylib"
flags=(-swift-version 6 -parse-as-library -target arm64-apple-macos15.0 -O)
swiftc "${flags[@]}" Sources/{Common,Hooks,Hook}.swift -o "$contents/Helpers/Hook"
swiftc "${flags[@]}" Sources/{Common,Installation,Installer}.swift -o "$contents/MacOS/Installer"

sign=(--force --options runtime --sign "${SIGN_ID:--}")
if [[ -n "${SIGN_ID:-}" ]]; then sign+=(--timestamp); fi
for item in "$contents/Frameworks/Toolkit.dylib" "$contents/Helpers/Hook" "$app"; do
  codesign "${sign[@]}" "$item"
done
codesign --verify --deep --strict "$app"
ditto -c -k --norsrc --keepParent "$app" "$zip"
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  ditto -c -k --norsrc --keepParent "$app" "$zip"
fi
(cd build && shasum -a 256 Alloy-Performance-Toolkit.zip > Alloy-Performance-Toolkit.zip.sha256)
