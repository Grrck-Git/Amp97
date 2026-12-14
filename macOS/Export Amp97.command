#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Export requires macOS with full Xcode installed." >&2
  exit 1
fi
/usr/bin/xcodebuild -project Amp97.xcodeproj -target Amp97 -configuration Release \
  CONFIGURATION_BUILD_DIR="$PWD/build/Release" build
out=$(mktemp -d "$PWD/build/Export.XXXXXX")
app="$out/Amp97 Native.app"
/usr/bin/ditto "$PWD/build/Release/Amp97.app" "$app"
/usr/bin/codesign --verify --deep --strict "$app"
test -s "$app/Contents/Resources/AppIcon.icns"
test -s "$app/Contents/Resources/LICENSE"
/usr/bin/ditto -c -k --keepParent "$app" "$out/Amp97 Native.zip"
echo "Copy $app to Applications."
/usr/bin/open -R "$app"
