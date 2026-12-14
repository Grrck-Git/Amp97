#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -f "$tmp/check"' EXIT
xcrun swiftc -import-objc-header SkinZip.h -lz SkinArchive.swift Meters.swift Usage.swift Player.swift Dock.swift Tests/main.swift -o "$tmp/check"
"$tmp/check" "$@"
xcodebuild -project Amp97.xcodeproj -target Amp97 -configuration Debug build
