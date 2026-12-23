#!/bin/bash
# Builds Goldie.app next to this script, for Apple silicon and Intel Macs.
# Needs Apple's command line tools (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"
binaries=()
for arch in arm64 x86_64; do
  # Separate folders, because a rebuild fails when both processors share one.
  options=(-c release --triple "$arch-apple-macosx11.0" --scratch-path ".build/$arch")
  swift build "${options[@]}"
  binaries+=("$(swift build "${options[@]}" --show-bin-path)/Goldie")
done
app="Goldie.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/Goldie"
# Debug symbols contain the folder paths of the Mac it was built on.
strip -S -x "$app/Contents/MacOS/Goldie"
if strings - "$app/Contents/MacOS/Goldie" | grep -qF "$HOME"; then
  echo "The app still contains paths from this Mac" >&2
  exit 1
fi
cp Info.plist "$app/Contents/Info.plist"
cp -R Resources/dog "$app/Contents/Resources/dog"
cp -R Resources/look "$app/Contents/Resources/look"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
xattr -cr "$app"
# The sandbox gives Goldie no access to files, the network or other apps.
codesign --force --options runtime --entitlements Goldie.entitlements --sign - "$app"
"$app/Contents/MacOS/Goldie" --self-test
# The download, without user ids, extra attributes or Finder files.
version="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)"
mkdir -p dist
rm -f "dist/Goldie-$version.zip"
zip -qrXy "dist/Goldie-$version.zip" "$app" -x "*.DS_Store"
echo "Built $app and dist/Goldie-$version.zip"
