#!/bin/sh
set -eu
plutil -lint TenderWhile.xcodeproj/project.pbxproj
test -s App/Relight.txt
test -s App/Art/Steps.wav
test -s App/Art/RoomTour.mp4
test -s App/Art/FamilyTour.mp4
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
# Check private storage and the reviewed family-room adapters.
python3 Checks/family-boundaries.py
