#!/bin/sh
# Run only in a dedicated, empty simulator. Never use the personal app's data.
set -eu
id=${1:?Provide the UUID of the dedicated booted simulator}
out=.build/fixture/Sample.app
mkdir -p "$out"
cp Checks/ShareFixture/Info.plist "$out/Info.plist"
xcrun --sdk iphonesimulator swiftc -target "$(uname -m)-apple-ios17.0-simulator" Checks/ShareFixture/main.swift -o "$out/Sample"
codesign -s - --force "$out"
xcrun simctl install "$id" "$out"
