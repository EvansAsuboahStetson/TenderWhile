# Tenderwhile

You’re free to miss them here.

A first offline iPhone prototype. Tap Tenderwhile at the top to choose a room light or follow local time. Morning begins at 06:00, Amber at noon, Dusk at 17:00 and Midnight at 21:00. Leave returns to a neutral screen and resets the visit. Nothing is saved.

Tap the pendant to toggle it or slide vertically on the shade to dim it. The light resets on Leave or a new preset. VoiceOver users can adjust the lamp in 10% steps.

Choose Hold the stone and drag across its surface. Touch lifts it, changes its light and rolls it toward your finger. Release lets it settle. Reduce Motion keeps the response to a change of light and haptics. VoiceOver activation toggles the hold.

## Run

Open TenderWhile.xcodeproj in Xcode and run TenderWhile on an iPhone simulator. Requires iOS 17+. Tested with Xcode 27.2, Swift 6.4.2 and iOS 27.2 on an iPhone 18 Pro simulator. No third-party app dependencies. With that simulator booted, run from the repository root:

```sh
Checks/verify.sh
xcodebuild -project TenderWhile.xcodeproj -scheme TenderWhile -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath .build/ios build
id=$(xcrun simctl list devices booted | awk -F '[()]' '/iPhone 18 Pro \(/ {print $2;exit}')
xcrun simctl install "$id" .build/ios/Build/Products/Debug-iphonesimulator/TenderWhile.app
xcrun simctl launch "$id" com.evansasuboah.tenderwhile.dev
```

With Maestro CLI and Java 21 available, run the simulator flow:

```sh
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/visit.yaml
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/lighting.yaml
```

## Evidence and design

Debug build and launch, eight Swift tests, swift-format strict lint, project and asset checks, offline source scan and the Maestro visit flow passed on December 21, 2026. Screenshots were reviewed for all four lights and stone visibility. A Metal shader blends four room photographs over 1.35 seconds and recalculates light falloff, pendant spill and projected shadows on input or time changes. The local clock sets the daylight angle each minute. A static image with global brightness adjustment remains available while Metal loads or if unavailable. SceneKit renders the stone as a textured ellipsoid under fixed lights. The ground shadow and inner glow are approximations. Physical-device feel and rendering performance still need review. See [code arrangement](CONTEXT.md), [decision](docs/ADR-001.md), [coverage](docs/TRACEABILITY.md) and [release blockers](docs/BLOCKERS.md).
