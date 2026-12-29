#!/bin/zsh
# Runs the tests, then builds build/NotiJump.app
set -e
cd "${0:A:h}"
mkdir -p build/NotiJump.app/Contents/MacOS build/NotiJump.app/Contents/Resources
swiftc Sources/Core.swift Tests/main.swift -o build/tests && build/tests
swiftc -O -target arm64-apple-macos14.0 Sources/*.swift -o build/NotiJump.app/Contents/MacOS/NotiJump
cp Info.plist build/NotiJump.app/Contents/
cp Icon/NotiJump.icns build/NotiJump.app/Contents/Resources/
codesign --force --sign - build/NotiJump.app
codesign --verify --strict build/NotiJump.app && echo "built build/NotiJump.app"
