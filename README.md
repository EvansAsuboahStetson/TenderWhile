# Tenderwhile

You’re free to miss them here.

## A Familiar Voice

Open Telephone in the Tenderwhile menu to try a private preview. In the connected build, choose Family rooms directly from the Tenderwhile menu to open your iCloud rooms. In Room settings, turn on Show telephone in room to put the phone above the clock. [Family rooms and SharePlay](docs/FAMILY.md) describes the optional connected build and its privacy boundaries.

## A first visit

Start right in the room. An empty place offers Add a name or photo. Skip it simply by choosing any activity. Just me keeps its own entrance. The prompt depends on the current place and returns if it becomes empty again.

- **Just sit** takes you to the chair. A saved name personalizes the invitation. The sun beside it takes you outside. Choose Quiet mode from the indoor chair for a closer view.
- **Leave something** opens the drawer for a letter, one to four photos or a voice note. An existing stone draft takes precedence. Share from another app explains how to bring in a photo or text with the current privacy settings.
- **Remember** lists saved entries from this place by month, newest first. The pencil opens Leave something. The book returns to Remember before selecting photos. Filter by writing, photographs, recordings or envelopes. The list shows types and dates without revealing text. Open a row to read, play or view it. Drafts remain with the stone. Music stays in Our Songs.

Open the Tenderwhile menu and choose **Their Things**. Use a camera or library photo, or choose one of eight keepsakes and a colour. A photo with one clear subject works best. If background removal is unavailable, the preview lets you decide whether to keep the whole picture. Choose a starting spot. Drag in the unzoomed After preview. Nearby surfaces catch the object and the label shows where it rests. On the chair and rug, snapping looks for a nearby gap beside other belongings. When there is no close fit the item stays where you dragged it. Turn off Snap to surfaces or use the position sliders for precise free placement. Use the angle slider to rotate keepsakes or turn photos up to 55 degrees in either direction. Reset restores the starting spot and original angle. Adjust the size and compare Before and After. Add an optional name and story, then tap Place.

The eight built-in keepsakes are rendered in 3D in the live indoor view. Their scale, viewing angle and shadows follow the surface and room lighting. The chair arm can hide part of an object. Whole photos sit in wood frames with a mat and glass. Cutouts keep their silhouette with a shaded edge. The app preserves the original picture and never invents the back of the subject. Surfaces follow the room artwork, so free placement can still leave objects floating.

Our Songs and the outdoor table share a 3D record player. The label turns with playback and the needle follows the track. Reduced motion holds the record still. Prints, envelopes and stationery share paper edges and shadows. The player, fixed portrait and room controls stay in their original positions.

Each place has six starting spots. A moved object keeps its starting spot reserved for reset. From the regular indoor chair, tap an object to read its story or move it. You can also find it in Their Things. Removing it sends it and its story to Recently Deleted. If its original spot is occupied, move the current item before restoring. Saved belongings are included in encrypted backups. Keep a backup made before upgrading if you need to return to a build that only reads room version 7.

Tap the question mark for short help topics. At accessibility text sizes use the three-dot menu for Tenderwhile and scroll for additional actions. Choose Hold the stone in the menu or tap the tray at standard sizes.

Open Tenderwhile and choose Privacy for device authentication, automatic locking and share sheet controls. Choose Recently Deleted & Places to recover saved items or remove a place. See the [privacy and recovery guide](docs/PRIVACY.md) for limits, backup behavior and device checks.

An offline iPhone prototype. Tap Tenderwhile → Room settings to choose a room light or follow local time. Leave returns to a neutral screen. Reopening starts at the entrance with the saved light, weather, lamp and keepsakes.

Choose Tenderwhile → Switch places to open another place, visit Just me or create a place. A name is optional. Pick an environment, light and weather in the live preview. Their Places shows the windows and the opening preference below them. By default the last place opens at the entrance. You can ask to choose each time or always open Just me. Selecting another place ends the current visit. Skip or Reduce Motion bypasses the window transition.

The original room keeps its existing files. Each additional place has separate chair details, pictures, letters, stone notes and recordings, date, reminder, weather, lamp and light. Anyone using the unlocked app can see the names and visit each place. Removing chair details does not delete the place. Sound stays opt-in.

Run the isolated simulator flow after installing the Debug build, with `id` set to the booted simulator UUID and Maestro on PATH.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$(uuidgen)"
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/placesStudy Checks/places.yaml
```

Tap the pendant to toggle it or slide vertically on the shade to dim it. A manual lamp level, including off, stays across lighting and weather changes. Choose Automatic lamp in Room settings or at the window to return to the natural brightness curve. VoiceOver users can adjust the lamp in 10% steps.

Choose Hold the stone, then tap the stone once. It stays lifted and warm when you lift your finger. Drag to roll it. Slow rubbing produces subtle haptic taps that vary with the mineral pattern. The light moves while held. A still finger produces no ongoing vibration. Tap again to let it settle in the close-up, or choose Set it down to return to the room. VoiceOver activation uses the same toggle. Reduce Motion keeps the light change and haptics without lifting or rolling. Leaving the close-up clears the hold. Open Room settings in the close-up to toggle Slide sound (off by default) and Set-down sound (off by default). Both respect silent mode. A flick or Slide across plays a short friction sound that follows the stone out and back, with volume scaled by the flick and stereo position tied to travel. Reduce Motion skips the glide and its sound. Regenerate the slide with `python3 Tools/stone_slide.py`. Regenerate it with `python3 Tools/stone_contact.py`. Reduce Motion keeps the lighting steady and skips the landing animation.

## A day that matters

Tap the brass clock in the room or choose A day that matters in the chair editor. Choose the upcoming date you want to mark. The close view shows its engraving and the clock catches a warmer light on that day. Ticking is optional and stops on interruption. Just remember the date saves locally without requesting notification access.

The evening before and On the day use 7 PM local time. Choose a time sets a different time on the date itself. Check the preview and tap Remind me once to request permission. The reminder is a passive local notification with no sound or badge. Its message reads “Your room is here whenever you’re ready.” Delivery and visibility depend on iPhone settings. Opening it follows the usual visit rules. Reminders never renew automatically.

Reopen the clock to change the date, cancel just the reminder, or remove both. Resetting chair details keeps the day. Deleting everything from the chair clears it and cancels the reminder. Anyone with access to the unlocked app can see the day.

Run on an isolated Debug simulator with notification permission available. The second flow approves a sample reminder and cancels it.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -dayQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/day.yaml
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/reminder.yaml
```

## Ending and resuming a visit

Leave ends the visit and immediately covers the room in black. Enter Tenderwhile is available if you stay in the app. Switching away after Leave and reopening goes straight to the room. A fresh launch always starts at the entrance. The weather, footsteps and stone sounds default to off. Weather audio stops on interruption and requires a fresh opt-in.

A background interruption shorter than five minutes keeps the current seat or interaction under the privacy cover. Longer absences return to the entrance unless an editor or photo selection is in progress. This protects in-memory work while the process remains alive. It does not save unsent drafts if iOS terminates the app. The app uses a continuous clock and stores no visit timestamps.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/return Checks/return.yaml
```

## Room memory

Light, weather and lamp settings are stored in a separate versioned atmosphere.json in the same protected, backup-excluded directory as the chair. Manual light selection clears weather. Clear restores the underlying light. Selecting Follow local time removes both overrides and calculates light for the current date. No time, coordinates, movement, sound, open memories or temporary Sit with me scene settings are saved. The stone stays in its hollow or the tray remains empty. Live gestures are never resumed.

Lamp writes wait for a 180 ms pause in movement and flush on Leave or backgrounding. Returning the light and lamp to automatic with clear weather removes the settings file. Unreadable settings are preserved and the app reports the problem. Chair and tray storage do not require a migration.

Test the two stages in order in the Debug simulator. The dedicated settings test directory is isolated from other walkthroughs and the real room.

```sh
for flow in remember recall; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -settingsQA -previewReduceMotion
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir ".build/$flow" "Checks/$flow.yaml"
done
```

## Follow local time

Tap Tenderwhile → Room settings → Follow local time to request optional approximate location. After permission, the app requests a single foreground fix when entering automatic lighting. It rounds the coordinates to tenths of a degree, uses them in memory only and clears them when leaving automatic lighting or the foreground. There is no background tracking or web lookup. Without a usable location the clock blends across the old 06:00, 12:00, 17:00 and 21:00 boundaries. Re-select Follow local time to retry. The checkmark identifies the active mode.

Room/Solar.swift estimates solar elevation from the date and approximate position using [NOAA solar equations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF). This is an estimate for an unobstructed horizon. Actual visible sunlight varies with terrain and conditions. The sky crosses between amber and dusk at −0.833° and fades toward night below −4°. The renderer samples the solar mix every 15 seconds, eases the light across frames, cools shadows and adjusts the pendant. A manual dimmer setting still wins. Explicit lighting, weather and Sit with me scenes keep their own palettes. The non-Metal fallback uses the dominant tile.

For a deterministic simulator check, set the simulator UUID in id and run these commands after installing the Debug build. The study uses minutes after midnight UTC in New York on 21 December 2026, with [published rise and set times](https://www.timeanddate.com/sun/usa/new-york?month=12&year=2026) for comparison. Use 1265 for golden hour or 1316 for blue hour and append `-sunSeat` for the view across the lake.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA -sunStudy 1316
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/sun Checks/sun.yaml
```

## Within reach

Open Hold the stone or tap the tray on the right while seated. A quick flick or Slide across sends the onyx up the walnut slope. It settles within reach. Throw away requires confirmation and leaves the tray empty across launches. Tap the empty tray to bring another stone. The confirmation lists saved notes, recordings and any draft. Cancel keeps them all. Confirm moves those items to Recently Deleted. Sliding, setting down and leaving preserve them. A new stone starts empty.

Write or Speak is optional. Record requests microphone access and captures up to two minutes. Playback is manual. Save memory saves the note with this stone. Tap With this stone to read, play or individually delete saved entries. Save draft saves one local draft, available through Open draft until kept or discarded. Discard draft asks before removing only the current draft. Back lets you discard edits and keep a previously saved draft. Only Throw away removes the stone and all its entries after confirmation. Before deleting chair contents, check the counts in the warning. Deleting the chair archive leaves the stone intact. If the combined file cannot be opened, retry is available and destructive changes are blocked.

Audio is recorded into a protected, backup-excluded working file. Stopping loads the recording into memory and removes the working file. Launch attempts to clean up interrupted recordings. Notes stay local and are accessible to anyone using the unlocked app. The archive is rewritten as a unit, so a large collection of voice notes can increase save time and memory use.

## Just sit

Tap Just sit to walk toward the chair in four steps, turn right and settle into the seat facing the lake. You can turn on Footsteps in Room settings before starting. The app respects silent mode. Skip goes straight to the chair. Reduce Motion bypasses the walk, its audio and continuous ambience. Use Pause beside Back to still the moving shadows and dust. There is no countdown or saved duration.

Once seated, turn your phone left or right or tilt up and down. Your initial angle faces the lake. Tap the target to recenter. Turn off Look around in Room settings to keep the window moving with a fixed camera. Pause freezes the view and the outdoor scene. Reduce Motion opens a steady view. The camera has limited travel, with an alcove on the left and an olive tree on the right. Motion samples stay in memory and are discarded when tracking stops.

The path is a fixed perspective projection of the room photographs with separate floor and upright depths. The camera turns 180 degrees past an alcove and lowers to seated eye level. The two side views and lake view use generated artwork in four lighting presets. Their joins and depth are approximate. The static fallback has no camera animation. Regenerate the bundled sound with `python3 Tools/footsteps.py` using Python 3. The onset times are shared with Room/Approach.swift.

## The second chair

While seated, tap the empty chair across the rug. Choose **Leave it unnamed** to save an empty chair, or save a name (up to 40 characters), a photograph, or both. Your next tap opens the chair panel, even after relaunch. Choose the invitation to sit together, Leave some words, Bring a memory, Words I’ve left when available, or About this chair. A long press opens the editor directly. The invitation at the entrance still starts the walk directly. Cancel leaves a new chair unset. About this chair lets you add details later or reset the unnamed choice. Reset keeps existing words accessible until the last entry is removed. The small brass plate fits the armrest, so long names are easier to read in the editor. The frame fits the entire photograph. Remove either item and save, or confirm Remove saved details to clear both. Cancel discards the draft.

The system photo picker supplies only the selected image. A cloud-only original may need downloading by Photos. The app re-encodes a thumbnail up to 640 pixels and saves it with the name in a single protected Application Support file excluded from backup. Removing the thumbnail leaves the original intact. There is no sync or recovery after deleting the app.

## Bring a memory

Tap the brass drawer pull on either table or the framed photograph while seated. Reduce Motion and paused motion skip the lean and drawer slide. Choose Write a letter for a folded letter or Photos to select one to four still prints in order. A single picture becomes a loose print. Two to four make a collage. The picker may need to download an original from iCloud. Tenderwhile keeps only re-encoded copies up to 640 pixels on the long edge in the protected room file, with no upload or automatic playback.

Save face up on table places the sheet near the portrait. Anyone with access to the unlocked room can see those pictures. A card and a photo sheet share one place on the table. Replacing one keeps the earlier item in the drawer. The portrait and stone are independent. Tap a print to bring it forward and tap again to return it. Reduce Motion skips the movement.

Save in drawer leaves the table unchanged. Reopen Bring a memory to find prints and collages by date, put one away, return it to the table or delete it after confirmation. Words I’ve left opens the letters. Removing chair details keeps the collection. Deleting everything from the chair includes its prints and their writing. Only app copies are deleted.

### The Living Photograph

Tap an individual print on the table or in a saved drawer preview. Turn over shows its back. Write on the back saves up to 500 characters in a handwriting-style font. Edit writing lets you revise or remove the text. Closing returns to the front next time. Writing stays in the same protected room file, keyed by the immutable position within that sheet. Anyone with access to the unlocked app can turn a print over. Deleting the sheet also deletes its writing. Unsaved edits live in memory only.

Put away returns the whole sheet to the drawer. Close drawer finishes the movement. Reduced or paused motion skips the movement, sounds and impacts. Photograph sound starts off. Enable it in Room settings or on a lifted print for this visit. The effect reuses the synthesized Paper.wav at different rates. Backgrounding silences it.

For the Debug simulator with Maestro and the simulator UUID in id, the isolated memory study uses bundled landscapes instead of the photo library.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -memoryQA -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/memory Checks/memory.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -memoryQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/photoStudy Checks/photograph.yaml
```

## Unsent words

Tap the blank sheet beside the stone to write. If a letter or collage occupies that spot, choose Write a letter in the drawer. From the chair panel choose Leave some words. Write freely or choose Opening lines on the paper. Save on table folds a sheet onto the table. Only one folded paper appears, with no text on its surface. Tap it to read it and use Put away to clear the table without deleting the letter. A new sheet replaces it on the table and keeps the previous one in Words I’ve left.

In the writing menu, Save in drawer slips the sheet into a drawer and saves to Words I’ve left without changing the tabletop. This drawer has the same access as the rest of the room. Let go discards only the unsaved draft after confirmation. Paper sound is off by default for each letter. Reduce Motion skips the folding animation and its sound. Regenerate the synthesized rustle with `python3 Tools/paper.py`.
Cancel lets you discard an edited draft. Drafts are held in memory and are lost if the app closes. Words I’ve left shows dates and times, newest first. Open an entry to read or delete it. About this chair edits the same chair, so changing or removing its name or photo keeps its entries. Delete everything from this chair removes only the chair details and its entries after confirmation.

The app sends no words or replies. Saved entries share the protected local chair file. Versions 1 through 7 load without rewriting. The next save upgrades the record to version 8. Older builds cannot open a version 8 room. Previously kept entries stay on the chair because the old archive did not track which stone they came from. If an older build left a draft in an empty tray, the app offers to recover that previous stone explicitly. Anyone with access to the unlocked app can read saved entries. The system keyboard, dictation and screenshots are outside the app’s storage controls.

With a clean PaperQA simulator folder, an installed Debug build and Maestro, check both destinations using sample text. This flag is simulator-only.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/paper Checks/paper.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/paper Checks/putAway.yaml
```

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
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/sit.yaml
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/turn.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/still.yaml
```

For the simulator, the Debug build can substitute a scripted sweep for phone movement. With the same simulator and Maestro setup, run the following commands.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewLook
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/watch.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewLook
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/look.yaml
```

## Evidence and design

Debug build and launch, 31 Swift tests, swift-format strict lint, project and asset checks, offline source scan and the Maestro visit flow passed on December 21, 2026. Screenshots were reviewed for all four lights and stone visibility. A Metal shader blends four room photographs over 1.35 seconds and recalculates light falloff, pendant spill and projected shadows on input or time changes. The local clock sets the daylight angle each minute. A static image with global brightness adjustment remains available while Metal loads or if unavailable. SceneKit renders the stone as a textured ellipsoid under fixed lights. The ground shadow and inner glow are approximations. Physical-device feel and rendering performance still need review. See [code arrangement](CONTEXT.md), [decision](docs/ADR-001.md), [coverage](docs/TRACEABILITY.md) and [release blockers](docs/BLOCKERS.md).

The Just sit, seated lighting and debug reduced-motion Maestro flows passed on the iPhone 18 Pro simulator. The latter uses a launch argument to exercise the visit policy. Hardware playback, system accessibility settings and audio latency need physical-device review.

The Debug simulator sweep and Look around controls passed on the iPhone 18 Pro simulator. An unsigned Release build compiled for iOS. Physical sensor response, drift and thermal behavior are unverified.

On an iPhone simulator only, run the chair flow against an empty test folder in the Debug build. The launch flags select a separate record and skip the approach. Use only synthetic data and simulator stock images for QA.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewReduceMotion -chairQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/chair.yaml
```

Companion verification included a simulator stock flower photo selected through Photos, a sample name, relaunch, morning and dusk rendering, and independent removal. The unsigned Release build compiled. Physical-device privacy and performance checks remain open.

To exercise synthetic writing across relaunch, start with the same empty simulator QA folder. Both flows use only sample text.

```sh
for flow in words read; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewReduceMotion -chairQA
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens "Checks/$flow.yaml"
done
```

To test the unnamed choice and its reset across relaunch in the isolated simulator folder, run the following with an empty QA record.

```sh
for flow in unnamed unnamedReturn; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -previewReduceMotion -chairQA
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens "Checks/$flow.yaml"
done
```

The stone flow checks pickup, rolling, release and return to a resting stone. Run against the installed Debug simulator build.

```sh
for mode in "" "-previewReduceMotion"; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA ${mode:+"$mode"}
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/stone.yaml
done
```

Both stone flows passed in the iPhone 18 Pro simulator, including the Debug Reduce Motion flag. Verify VoiceOver and haptics on a physical device.

For a simulator pass with sound enabled, run the following from the installed Debug build. The landing sound is a generated half-second sample. Simulator UI checks confirm the control and navigation. Actual audio and haptic timing require a physical phone.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/screens Checks/landing.yaml
```

### Tray checks

With the Debug simulator app installed and the QA tray initially occupied without a draft or existing stone entries, run the sample note workflow. The QA store is separate from the standard store.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -previewStone
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/trayQA Checks/tray.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -previewTrayFilm
xcodebuild -quiet -project TenderWhile.xcodeproj -scheme TenderWhile -configuration Release -destination 'generic/platform=iOS' -derivedDataPath .build/unsignedTray CODE_SIGNING_ALLOWED=NO build
```

Xcode 27.2 built Debug for the iPhone 18 Pro simulator and unsigned Release for iOS. Checks/verify.sh passed with 37 tests. The simulator exercised holding, writing, resting, keeping, throwing, restoring, opening the voice sheet and finding the saved entry. Actual voice capture, microphone permissions, playback routing and physical haptic feel remain unverified.

## Weather at the window

Choose Tenderwhile → Room settings → Weather before sitting, or tap the weather icon beside Pause while seated. Clear restores your previous light. Choosing a light directly clears weather. Leave remembers the weather and turns its sound off.

- Rain at Dusk combines refracting drops and lake rings with stereo patter.
- Distant Thunder lights the ridge, lake and room with a soft pulse. A low rumble follows about 2.6 seconds later.
- Morning Mist drifts over the water with golden light and distant birds.
- Midnight Snow layers falling flakes over moonlit pines with soft wind.

Turn on Weather sound to listen while seated. Sound starts off, respects silent mode and stops on Pause, Help, editing, opening the tray or leaving the seat. Reduce Motion keeps a still view. The static fallback without Metal uses the matching light with the original landscape.

Weather.png supplies four generated still landscapes. Metal animates the weather and lighting at runtime. Regenerate the synthesized 36-second stereo WAVs with `python3 Tools/weather.py` from the root using Python 3.12 and NumPy 2.3.5. The app has no Python dependency.

The Debug iPhone 18 Pro simulator walkthrough exercised the weather menu, sound switch, Pause, Resume, Clear and Back. The unsigned Release build and 39 tests passed. Run the walkthrough and silent visual sweep with the installed Debug simulator build.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/trayQA Checks/weather.yaml
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -weatherFilm
```

## One indoor seat

Just sit becomes “Sit with Mum” when the chair is named Mum. Quiet mode starts Beside You in evening rain without a second walk. Change scene offers all four atmospheres. Exit quiet mode restores the same seat with the saved light, weather and lamp. Room settings and the second chair also offer scene selection.

A saved photograph stays on the table in all four scenes. One More Morning adds two steaming cups, The Quiet Between Us brings snow and Until the Storm Passes draws a blanket into the foreground.

The scene title fades after four seconds. Tap anywhere during the title or while resting to reveal the choices. The first tap reveals controls even over an interactive object. Tap the speaker to switch weather sound on or off for this quiet visit. Exiting restores the earlier weather sound setting. An interruption silences both. Stay a little longer hides the controls until another tap. Leave some words opens the same writing sheet. I’m ready to go retraces the room walk and restores the previous weather and lamp. Skip completes the walk immediately. VoiceOver, accessibility text sizes, paused motion and Reduce Motion show the choices without an automatic fade. Paused motion and Reduce Motion return directly.

Tap the window for weather and time. Help and Leave sit beside the Tenderwhile menu. Open the menu for Room settings and Privacy. Choose the chair invitation in Room settings to switch scenes. Selecting a regular weather or lighting preset exits the arrangement.

Run the quiet-choice flow on a Debug simulator with an unnamed or unset test chair, motion enabled and VoiceOver off.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/quiet Checks/quiet.yaml
```

Beside.png is a generated transparent furniture sheet made for this project from the approved studies. ChairArt composites its cutouts with local chair and tray details. Metal adds light, steam and small depth offsets from the phone’s orientation. The room uses layers with limited perspective. Weather sound is off by default. AVAudioEnvironmentNode places the two channels of each local loop at opposite edges of the window and follows the same orientation as the camera. Headphones are recommended. Check spatial direction, motion comfort and performance on a physical iPhone.

For a simulator-only visual sweep with a sample chair and a muted audio clock check, launch the installed Debug build with the simulator UUID in id.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -togetherFilm -testSpatial
```

Add `-arrivalFilm` to the sweep to include the 5.4-second arrival.

The iPhone 18 Pro simulator rendered all four scenes with a synthetic chair and muted playback clock checks. The unsigned iOS Release build and 44 tests passed with Xcode 27.2. Physical motion and listening checks remain open.

## Room interaction checks

The room object update passed 56 Swift tests, the asset and offline checks, and an unsigned iOS Release build. The simulator walkthrough covers the brass pull before and after sitting, writing from blank paper, window settings and Privacy. The memory walkthrough uses a sample portrait. Test VoiceOver, head movement and the real photo picker separately on an iPhone.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/objects Checks/objects.yaml
```

### Opening the drawer

The entrance pull has an Open drawer hint until the first opening in this app session. Tap the handle or hint. The drawer slides out before the view leans in. Tap Back or the brass pull to close. The archive fades, the view settles and the drawer returns beneath the table. Looking around resumes after the drawer shuts. Paused motion and Reduce Motion skip the transition. For the simulator walkthrough, start with an empty PaperQA test table and the stone present.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -paperQA
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/drawer Checks/drawer.yaml
```

The iPhone 18 Pro simulator restored Midnight Snow with the lamp off after relaunching from Sit with me. Clear restored Amber and Automatic lamp returned to 88%. All 60 Swift tests, the repository checks and the unsigned Release build passed. Physical device review remains pending.

The iPhone 18 Pro simulator preserved a seat and sample draft across Home and warm launch, then returned directly to the entrance after Leave and Home. The 63 Swift tests, repository checks and unsigned Release build passed. The five-minute boundary was tested with injected elapsed time. Physical device audio and lock-screen review remain pending.

The chair panel update passed 63 Swift tests, the repository checks and the unsigned iOS Release build. Simulator walkthroughs covered an unset chair, the unnamed choice, naming, long-press editing, opening the drawer, explicit seating, and saving, reopening and deleting a sample letter. Physical touch and VoiceOver review remain pending.

### Environments

Choose Environment while creating a place or change it later in Tenderwhile → Room settings → Environment. While seated, tap the window to choose Lake House, Ocean House, Forest Cabin or City Apartment. Place sound is available there separately from Weather sound. Both start off. Leaving a visit or switching places silences them. Each place keeps its own scenery. The entrance and side walls share the same furniture layout, with light from the chosen environment. The views use photographic plates and procedural Metal effects.

Rebuild the four synthesised loops with `python3.11 Tools/environments.py` (NumPy). Check the stereo assets with `python3 Checks/weather.py`. After installing a simulator Debug build, use a fresh test directory and run the following with Maestro on PATH.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$(uuidgen)"
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/worldStudy Checks/environments.yaml
```

### Sitting outside

Tap the sun beside the seat button to sit outside. Just sit keeps the original walk. Each place opens onto its dock, beach, porch or balcony. These are distinct lighting studies for each environment. Indoor weather, clock and lamp settings are left untouched. The portrait appears only when saved. Tap the glass candle to light it or put it out. Each new outdoor visit starts unlit and silent.

Tap the view to restore faded controls. Choose the speaker for outdoor sound, pause to still the scene, or choose the ellipsis to write, stay or return. Go inside returns to the indoor chair with your saved weather. Leave covers the screen. Phone motion gives a modest turn within the portrait view. Reduce Motion uses a still view. Headphones and physical motion need device review.

Generate the separate 36-second stereo loops with `python3.11 Tools/outdoors.py` (NumPy). Run the isolated UI flow after installing a simulator Debug build with Maestro on PATH.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$(uuidgen)" -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/outdoorStudy Checks/outdoor.yaml
```

For animated visual inspection replace `-previewReduceMotion` with `-outdoorStudy Dock`, using Dock, Beach, Porch or Balcony. This simulator fixture starts with a lit candle.

Outdoor verification covered 74 passing Swift tests, a Debug simulator build, visual inspection of all four scenes, and the outdoor Maestro flow on iPhone 18 Pro (iOS 27.2 simulator) with Reduce Motion. The unsigned iOS Release build included all four images and audio loops. Physical device motion, performance and headphone listening remain unverified.

### Walking outside

Sit outside turns from the entrance or rises from the current seat, passes through the opening and settles beside the outdoor chair. The trip takes about seven seconds from the entrance and under six from the chair. Footsteps follows the existing sound switch. Skip walk goes straight to the chair. Reduce Motion and paused motion bypass the walk. The indoor and outdoor views use the same Metal landscape function during the crossing. This is a guided camera path through projected artwork with a fixed outdoor lighting study for each place.

For an isolated simulator walk, use the Debug launch above without `-previewReduceMotion`, then run `MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/outdoorStudy Checks/outdoorWalk.yaml`. Relaunch the isolated test room and run the same command with `Checks/outdoorSkip.yaml` to verify skipping. For automatic visual inspection add `-outdoorStudy Dock -walkStudy` to the simulator launch. Add `-fromChair` to begin seated, or substitute Beach, Porch or Balcony for Dock.

Walk verification covered 77 passing Swift tests, the three outdoor simulator flows on iOS 27.2, visual checks of all four routes and an unsigned iOS Release build. Physical iPhone motion, frame pacing and footstep timing still need a listening and movement check.

### Walking back inside

Go inside from the outdoor chair begins a guided return of about ten seconds. The view stays outdoors while the room prepares its first frame. The visitor rises, turns toward the doorway, walks through it, then turns to face the window and sits beside the companion chair. The return reuses the four recorded footfalls when Footsteps is enabled. Skip walk, Help and Leave remain available. Reduced or paused motion goes straight to the indoor chair.

To test the round trip in the simulator, launch the isolated Debug room as above without `-previewReduceMotion`, then run `MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/outdoorStudy Checks/goInside.yaml`. For an automatic return preview, add `-outdoorStudy Dock -insideStudy` to the isolated launch. Substitute Beach, Porch or Balcony for Dock as needed.

Return verification covered 79 passing Swift tests, the complete round trip and Reduce Motion simulator flows, visual review of all four environments, Metal compilation and an unsigned iPhone Release build. Head movement and sound timing still need a physical iPhone check.

### Our Songs

Tap the music note while seated inside or Our Songs outside to open the collection. Returning to the main room pauses playback. Tap the vinyl or Play to start. Tap Done to keep listening while seated. The music note becomes a waveform during playback. Pause lifts the arm and preserves the position for this visit. Stop returns the record to the start. Backgrounding, Help and interruptions pause playback. Leave and switching places stop it. Nothing resumes automatically.

After the Rain is a 68-second original piano piece. Add accepts mono or stereo audio and voice recordings from Files up to 64 MiB each, or a downloaded item selected from the device Music library. Music access is optional. Local recordings and the instrumental sound close where you press Play and soften when you walk through the doorway. Resuming places the music at your current seat. The Music app controls availability, library rights and volume for its tracks. The app does not copy protected Music audio. The built-in track and Files playback need no library permission. There is no background playback or automatic next record.

Open a sleeve to edit a title, keep a photograph and write up to 4,000 characters. Notes and photos appear only when the sleeve opens. The collection and sleeves are available to anyone using the unlocked app. Removing a record deletes the local copy or library reference and its sleeve in this place. Clearing the instrumental sleeve keeps the bundled piece. The originals in Files, Photos and Music remain intact.

To regenerate the audio use Python 3.11 with NumPy 2.4.6 and run `python3.11 Tools/record.py`. The walnut base is a generated image. SwiftUI draws the moving vinyl and arm. With the simulator Debug build installed, run each isolated flow with the booted simulator UUID in `id`.

```sh
for flow in records recordWalk; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$(uuidgen)"
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/recordStudy "Checks/$flow.yaml"
done
```

For the sleeve relaunch check, keep the same test place for both runs.

```sh
room="$(uuidgen)"
for flow in recordSave recordReturn; do
  xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$room"
  MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/recordStudy "Checks/$flow.yaml"
done
```

Our Songs verification covered 82 passing Swift tests, formatting and repository checks, the four simulator flows above and an unsigned iOS Release build. The outdoor playback counter advanced to 32 seconds in the simulator. Apple Music authorization and playback, Files and photo pickers, haptics, headset interruptions and audible filter transitions still need device review.

### Playing a record together outside

Tap the sun to sit outside. Tap the vinyl on the table to play or pause the current selection. It stays tappable after the controls fade. Tap the landscape to reveal Our Songs and choose or import another record. The same place collection is available at either seat. The candle has its own control.

Run `Checks/outdoorPlayer.yaml` using the isolated records command above with `flow=outdoorPlayer`. For an isolated visual check with a sample frame, add `-outdoorStudy Dock -outdoorPortrait` to the Debug simulator launch.

Verified with 83 Swift tests, an unsigned iPhone Release build and visual checks of all four places. The outdoor simulator flow played and paused the vinyl while keeping the candle independent. Physical device sound and haptics remain unchecked.

### You Would Have Loved This

Open the updated app once to prepare sharing. From Photos, the screenshot editor or selected text, use Share → TenderWhile. One available place has a single Leave button. With several, tapping a place saves there. Just me appears once used or selected as the opening space. Cancel saves nothing. Each share accepts one picture (a reduced JPEG copy with a maximum long edge of 1,800 pixels and a 512 KiB cap) or up to 1,000 characters of text. No account, recipient, suggested words, reminders or automatic replies.

Sit to see the sealed envelope beside the music control indoors or beside the outdoor turntable. Tap to open. Keep close leaves it available at the seat, Put away moves it into the drawer and Close leaves it as it was. New arrivals take priority. All envelopes are accessible in that place’s drawer, sorted newest first. Delete requires confirmation. The original in the source app is unchanged.

The TenderShare extension and app share a dedicated Keychain group for privacy settings, labels and pending items. The extension cannot browse saved room files. The handoff uses non-synchronizing, unlocked, device-only entries. Opening or resuming TenderWhile imports pending items into that place’s protected, backup-excluded Envelopes directory before acknowledging delivery. The drawer reads filenames for dates and state. Opening one envelope reads just that item. By default, labels appear in the share sheet and anyone with the unlocked app can open envelopes. Keychain data can outlive uninstall. A fresh installation resets the handoff on first launch. Open the app before sharing after reinstall. No user data is sent over the network by this flow.

Verified with Xcode 27.2, Swift 6.4.2 and Maestro 2.14.0. Run `sh Checks/verify.sh` for formatting, Swift tests (86 passed), project, asset and source checks. Signed Release build and deep signature verification passed. The owner checked the pre-change visit and return on iPhone. Simulator checks with a synthetic host exercised text, an inline picture, closed-app delivery, keeping, archiving, reopening and the Lake House / Just me picker. The combined flow below assembles those checks. Use a fresh, dedicated simulator with no private content. Confirm TenderWhile occupies the second share activity slot before running the coordinate taps, adjusting the fixture for other layouts.

```sh
id=$(xcrun simctl create "TenderWhile Share QA" "iPhone 17 Pro")
xcrun simctl boot "$id"
xcrun simctl bootstatus "$id" -b
xcodebuild -project TenderWhile.xcodeproj -scheme TenderWhile -configuration Debug -destination "platform=iOS Simulator,id=$id" -derivedDataPath .build/envelope-sim -quiet build
xcrun simctl install "$id" .build/envelope-sim/Build/Products/Debug-iphonesimulator/TenderWhile.app
sh Checks/ShareFixture/install.sh "$id"
xcrun simctl launch "$id" com.evansasuboah.tenderwhile.dev
# Wait for the room to appear before terminating it.
xcrun simctl terminate "$id" com.evansasuboah.tenderwhile.dev
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/ShareFixture/envelopes.yaml
```

For a device build, set `team` to the existing development team. Both targets require matching development profiles with the shared keychain entitlement.

```sh
xcodebuild -project TenderWhile.xcodeproj -scheme TenderWhile -configuration Release -destination 'generic/platform=iOS' -derivedDataPath .build/envelope-release DEVELOPMENT_TEAM="$team" -quiet build
codesign --verify --deep --strict .build/envelope-release/Build/Products/Release-iphoneos/TenderWhile.app
```

### Things I Still Want to Tell You

Sharing normally leaves a closed envelope. Select Finish in TenderWhile before choosing a place to open the editor on your next tap there. Recording happens in the room. Tap Record my voice, stop within two minutes, review or remove the take and tap Seal envelope. The original shared moment stays intact. The optional additional text (up to 1,000 characters) and one voice note live in the same protected file. Edits remain unsaved until sealing. Delete removes the whole envelope after confirmation.

Tap a sealed envelope and choose Break seal. The address uses the current chair name when available outside Just me. The envelope can go back into the drawer unopened. Paper sound shares the photograph sound switch and defaults off. Reduce Motion skips the lean, breeze, seal animation and paper feedback. Play voice note is always explicit. Add words or voice also works with earlier envelopes. Keep close and the drawer work as before.

The app and extension built and passed signature verification with Xcode 27.2. All 87 tests passed via `sh Checks/verify.sh`. On the dedicated simulator the optional finish flow, editing, sealing and reopening passed. Run `MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test Checks/ShareFixture/finish.yaml` after establishing the Just me destination in the fixture above. A separate silent audio fixture verified manual play, stop, removal and resealing. Actual voice fidelity, permission denial, haptic timing and headphone routing require device checks.

### Backup & Restore

Open Tenderwhile, then Backup & Restore. This ends the current visit. Create
backup saves all committed places together. Use a unique passphrase of at least
15 characters and keep it somewhere safe. TenderWhile cannot reset it.
Choose a location in Files outside the phone to protect against device loss.
The last-save date is local to this installation. Backups are manual.

Restore from Files opens a .tenderwhile file. Enter its password and tap Check
backup to review the date and contents. Cancel leaves existing memories alone.
Replace all places replaces the entire library, including Just me. Make a
separate backup first. Set reminders again after restoring. Music library
references can require reconnecting. See docs/RECOVERY.md for limits.

For simulator checks use only a dedicated disposable simulator and a new
fixture. Run Checks/backup.yaml after the following launch. The flow stops
at the system save picker. Save in On My iPhone and select Restore from Files.
Choose that exact test file. Try a wrong password first, then enter the sample
password. Verify the review, cancel the alert, then confirm only on the isolated
fixture. Tap Done and check the room. Never use a personal backup for this test.

```sh
xcrun simctl launch --terminate-running-process "$id" com.evansasuboah.tenderwhile.dev -chairQA -placesQA "$(uuidgen)" -previewReduceMotion
MAESTRO_CLI_NO_ANALYTICS=1 maestro --device "$id" test --test-output-dir .build/settings Checks/backup.yaml
```
