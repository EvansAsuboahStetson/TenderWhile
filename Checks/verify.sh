#!/bin/sh
set -eu
xcrun swift-format lint --strict -r Room App Tests Package.swift
swift test
plutil -lint TenderWhile.xcodeproj/project.pbxproj
test -s App/Relight.txt
test -s App/Art/Steps.wav
for file in App/Art/Rooms.png App/Art/Olive.png App/Art/Side.png App/Art/Outlook.png App/Art/Stone.png; do
  test -s "$file"
  sips -g pixelWidth -g pixelHeight "$file"
done
# A guardrail for the first offline milestone, not a network capture.
if grep -Enr --include='*.swift' 'URLSession|import Network|https?://|UserDefaults|FileManager|NSLog|print\(' App Room; then
  echo 'Review network, persistence or logging before enabling it.' >&2
  exit 1
fi
