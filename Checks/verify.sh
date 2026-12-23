#!/bin/sh
set -eu
xcrun swift-format lint --strict -r Room App Share ShareCore Tests Package.swift
swift test
plutil -lint TenderWhile.xcodeproj/project.pbxproj
test -s App/Relight.txt
test -s App/Art/Steps.wav
test -s App/Art/Paper.wav
test -s App/Art/Tick.wav
test -s App/Art/AfterRain.wav
test -s App/Art/Needle.wav
test -s App/Art/Turntable.png
test -s App/Art/Mantel.png
test -s App/Outdoors.txt
for place in Dock Beach Porch Balcony; do test -s "App/Art/$place.png"; done
test -s App/Art/Contact.wav
python3 Checks/slide.py
python3 Checks/weather.py
for file in App/Art/Beside.png App/Art/Weather.png App/Art/Companion.png App/Art/Rooms.png App/Art/Olive.png App/Art/Side.png App/Art/Outlook.png App/Art/Stone.png App/Art/Walnut.png; do
  test -s "$file"
  sips -g pixelWidth -g pixelHeight "$file"
done
# Only the injected file adapter may access the filesystem.
if grep -Enr --include='*.swift' --exclude='ChairFile.swift' 'FileManager|applicationSupportDirectory|Data\(contentsOf:' App Room Share ShareCore; then
  echo 'Review storage outside the chair adapter.' >&2
  exit 1
fi
# A guardrail for the first offline milestone, not a network capture.
if grep -Enr --include='*.swift' 'URLSession|import Network|https?://|UserDefaults|NSLog|print\(' App Room Share ShareCore; then
  echo 'Review network, persistence or logging before enabling it.' >&2
  exit 1
fi
