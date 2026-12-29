#!/bin/zsh
# Runs the tests, then builds "build/Notifications to Browser.app"
set -e
cd "${0:A:h}"
app="build/Notifications to Browser.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc Sources/Core.swift Tests/main.swift -o build/tests && build/tests
swiftc -O -target arm64-apple-macos14.0 Sources/*.swift -o "$app/Contents/MacOS/NotificationsToBrowser"
cp Info.plist "$app/Contents/"
cp Icon/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app" && echo "built $app"
