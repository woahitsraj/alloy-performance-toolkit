#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(cd build && shasum -a 256 -c Alloy-Performance-Toolkit.zip.sha256)
ditto -x -k build/Alloy-Performance-Toolkit.zip "$tmp"
app="$tmp/Alloy Performance Toolkit.app"
codesign --verify --deep --strict "$app"
if [[ -n "${1:-}" ]]; then
  xcrun stapler validate "$app"
  [[ "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == "$1" ]]
  for item in "$app" "$app/Contents/Helpers/Hook" "$app/Contents/Frameworks/Toolkit.dylib"; do
    codesign --verify -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = "7HF3FFL9S6"' "$item"
  done
fi
lipo "$app/Contents/Frameworks/Toolkit.dylib" -verify_arch x86_64
lipo "$app/Contents/Helpers/Hook" -verify_arch arm64
lipo "$app/Contents/MacOS/Installer" -verify_arch arm64
swiftc -target "$(uname -m)-apple-macos15.0" -swift-version 6 -parse-as-library Sources/{Common,Installation,Hooks}.swift scripts/Smoke.swift -o "$tmp/smoke"
"$tmp/smoke" "$app/Contents"
