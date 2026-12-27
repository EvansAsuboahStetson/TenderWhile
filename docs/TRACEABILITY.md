# First visit

| ID | Behavior | Evidence |
|---|---|---|
| TW-01 | Open the room offline after the first visit | Checks/visit.yaml, Checks/verify.sh source scan |
| TW-02 | Sit or hold and set down | Tests/VisitTests.swift, Checks/visit.yaml |
| TW-03 | Help preserves place, Leave clears visit | Tests/VisitTests.swift, Checks/visit.yaml |
| TW-04 | Four local lights and a temporary override | Tests/VisitTests.swift, Checks/visit.yaml |
| TW-05 | Reduce Motion and accessible stone activation | App/Stone.swift, device review pending |
| TW-06 | Tap toggles the hold, rolling keeps it held, exiting clears it, Reduce Motion retains warmth | Tests/StonePoseTests.swift, Checks/stone.yaml, Checks/visit.yaml |
| TW-07 | Pendant brightness, directional daylight, floor shadows and visit reset | Tests/LightingTests.swift, Checks/lighting.yaml, visual inspection |
| TW-08 | Just sit, optional stereo footfalls, Skip and quiet arrival | Tests/ApproachTests.swift, Checks/sit.yaml, Checks/still.yaml |
| TW-09 | Pause and resume ambient motion without counting interruptions | Tests/SittingTests.swift, Checks/sit.yaml |
| TW-10 | Turn to face the room before sitting and keep the pendant adjustable | Tests/ApproachTests.swift, Checks/turn.yaml |
| TW-11 | Seated phone orientation, recentering and animated lake and sky | Tests/GazeTests.swift, Checks/look.yaml, Checks/watch.yaml, Checks/still.yaml |
| TW-12 | Optional companion chair, nameplate, framed photo, local storage and removal | Tests/ChairTests.swift, Checks/chair.yaml, simulator inspection |
| TW-13 | Personalized chair menu, explicit local writing, dated archive, migration and deletion | Tests/WordsTests.swift, Checks/words.yaml, Checks/read.yaml |
| TW-14 | Save an unnamed chair and open its quiet menu across visits | Tests/ChairTests.swift, Checks/unnamed.yaml, Checks/unnamedReturn.yaml |
| TW-15 | Touch texture, moving mineral light and interruptible landing | Tests/StonePoseTests.swift, Checks/stone.yaml, Checks/landing.yaml |
| TW-16 | Tray placement, glide, seated return, persistent removal and restoration | Tests/TrayTests.swift, Checks/tray.yaml |
| TW-17 | Explicit keep, rest and discard for writing or voice, legacy reads and draft isolation | Tests/TrayTests.swift, Tests/WordsTests.swift, Checks/tray.yaml, device audio check pending |
| TW-18 | Separate stone archive, permanent confirmed throw, chair isolation and empty replacement | Tests/TrayTests.swift, Checks/tray.yaml |
| TW-19 | Optional slide sound with a quiet turn, softer return and spatial movement | Checks/slide.py, Checks/landing.yaml, physical audio review pending |
| TW-20 | Animated weather, paired light, audio opt-in and pause | Tests/WeatherTests.swift, Checks/weather.py, Checks/weather.yaml |
| TW-21 | Sit with me scenes, opt-in directional weather and return to the previous room | Tests/TogetherTests.swift, simulator -togetherFilm -testSpatial, physical motion and headphone review pending |
| TW-22 | Personal invitation, Beside You arrival from either starting point and framed photo across scenes | Tests/TogetherTests.swift, simulator -chairQA -togetherFilm -arrivalFilm, physical footsteps and motion review pending |
| TW-23 | Folded paper, private drawer, archive and removal independent of stone | Tests/WordsTests.swift, Checks/paper.yaml, Checks/putAway.yaml, physical paper sound and motion review pending |
| TW-24 | Quiet scene choices, paper handoff and walk back to previous room | Tests/TogetherTests.swift, Checks/quiet.yaml, physical motion and audio review pending |
| TW-25 | Local solar lighting, clock fallback and manual overrides | Tests/SolarTests.swift, Checks/sun.yaml, simulator golden and blue hour studies, physical location and battery review pending |
| TW-26 | Ordered collages, face-down cards, individual print inspection and drawer | Tests/MemoryTests.swift, Checks/memory.yaml, device photo picker and motion review pending |
| TW-27 | Room objects, drawer, portrait, blank paper, seat selection and compact menu | Tests/MemoryTests.swift, Checks/objects.yaml, Checks/memory.yaml, physical VoiceOver and head tracking review pending |
| TW-28 | Discoverable brass pull, anchored drawer slide and motion bypass | Tests/LightingTests.swift, Checks/drawer.yaml, Checks/objects.yaml, physical head tracking review pending |
| TW-29 | Drawer closes along a fixed path once the camera settles, from the entrance and seated views | Tests/LightingTests.swift, Checks/drawer.yaml, physical motion review pending |
| TW-30 | Preserve manual light, weather and lamp between visits while keeping automatic time live and scenes temporary | Tests/ChairTests.swift, Tests/VisitTests.swift, Tests/LightingTests.swift, Tests/SittingTests.swift, Checks/remember.yaml, Checks/recall.yaml |
| TW-31 | Private exit, silent reentry, preserve brief interruptions and unfinished editors | Tests/VisitTests.swift, Checks/return.yaml, Checks/remember.yaml, Checks/recall.yaml, physical lock screen and audio review pending |
| TW-32 | Seated chair tap offers a choice, with direct editing on long press and an explicit invitation to sit together | Checks/chair.yaml, Checks/words.yaml, Checks/read.yaml, Checks/unnamed.yaml, Checks/unnamedReturn.yaml |
| TW-33 | Clock, one private date, optional local reminder, cancellation and migration | Tests/DayTests.swift, Checks/day.yaml, Checks/reminder.yaml |
| TW-34 | Select, create and reopen Lake Houses with independent room records, preferences and reminders | Tests/PlacesTests.swift, Checks/places.yaml, on-device motion and notification review pending |
| TW-35 | Change environment in place without resetting keepsakes, light, weather or lamp. Sound is optional. | Tests/PlacesTests.swift, Checks/environments.yaml, Checks/weather.py, physical headphone review pending |
| TW-36 | Choose a quiet outdoor visit or the existing indoor arrival, preserve chair and settings, respect silence and motion | Tests/OutdoorTests.swift, Checks/outdoor.yaml, Checks/weather.py, physical headphone and motion review pending |
| TW-37 | Turn or rise from the current view, walk through the opening, then settle beside the outdoor chair. Allow Skip walk and respect Reduce Motion. | Tests/OutdoorWalkTests.swift, Checks/outdoorWalk.yaml, Checks/outdoorSkip.yaml, Checks/outdoor.yaml |
| TW-38 | Go inside rises at the outdoor seat, turns toward the doorway, walks through and settles in Beside You. Paused motion and Reduce Motion go directly to the seat. | Tests/OutdoorWalkTests.swift, Checks/goInside.yaml, Checks/outdoor.yaml |
| TW-39 | Play a record by choice, keep a sleeve in one place, carry sound outside and stop on Leave | Tests/RecordTests.swift, Checks/records.yaml, Checks/recordWalk.yaml, Checks/recordSave.yaml, Checks/recordReturn.yaml, physical Music library and headphone testing pending |
| TW-40 | Tap the outdoor vinyl beside the companion to play or pause. Keep candle control separate and place local sound at the selected turntable. | Tests/RecordTests.swift, Checks/outdoorPlayer.yaml, four simulator views |
| TW-41 | Share one ordinary moment to a chosen place while the app is closed. Keep it sealed at either seat, put it away, reopen or explicitly delete. | Tests/EnvelopeTests.swift, Checks/ShareFixture/envelopes.yaml, device share review pending |
| TW-42 | Open a named envelope deliberately, finish a shared draft with optional words and voice, preserve older envelopes and keep playback manual | Tests/EnvelopeTests.swift, Checks/ShareFixture/finish.yaml, Checks/ShareFixture/envelopes.yaml |
| TW-43 | Inventory committed memories by place without changing saved data. Reject incomplete or inconsistent records. | Tests/InventoryTests.swift, docs/RECOVERY.md |
| TW-44 | Define the versioned inner backup header, typed entries and ordered payload lengths. Preserve ownership and reject unsupported versions. | Tests/BackupFormatTests.swift, docs/BACKUP-FORMAT.md |
| TW-45 | Export a password-protected archive and verify before publication | Tests/RecoveryTests.swift, docs/BACKUP-FORMAT.md |
| TW-46 | Authenticate each frame, reconstruct and validate a private preview, bind confirmation to the reviewed file | Tests/RecoveryTests.swift |
| TW-47 | Replace the store after confirmation and roll back failed or interrupted swaps | Tests/RecoveryTests.swift, docs/RECOVERY.md |
| TW-48 | Backup & Restore, password confirmation, Files transfer, save date and destructive review | Tests/BackupSettingsTests.swift, Checks/backup.yaml, README.md |
| TW-49 | Discard a stone draft independently and review chair contents before permanent deletion | Tests/DeletionSafetyTests.swift, Checks/discardDraft.yaml, Checks/chairDeletion.yaml, Checks/tray.yaml |
| TW-50 | Opt-in device authentication before access and when changing the lock | App/PrivacyGate.swift, Tests/PrivacyTests.swift |
| TW-51 | Immediate, one-minute or five-minute background lock | ShareCore/PrivacyPolicy.swift, Tests/PrivacyTests.swift |
| TW-52 | Conceal the main window and modal presentations before snapshots | App/PrivacyGate.swift, docs/PRIVACY.md |
| TW-53 | Hide destination names or pause sharing and recheck at delivery | ShareCore/MomentHandoff.swift, Checks/ShareFixture/privacy.yaml |
| TW-54 | Remove an additional place or reset a built-in place and cancel reminders | Tests/RecentlyDeletedTests.swift, Checks/privacyRecovery.yaml |
| TW-55 | Recover deleted material, reject conflicts and confirm permanent deletion | Tests/RecentlyDeletedTests.swift, App/MemoryManagement.swift |
| TW-56 | Optional chair setup on an empty place, no setup required | Room/MemoryRow.swift, Tests/VisitGuideTests.swift, Checks/visitGuide.yaml |
| TW-57 | Sitting, leaving something and remembering from the entrance | App/VisitGuide.swift, Checks/returnGuide.yaml |
| TW-58 | Place-specific dated list and type filters with direct access to saved items | App/Memories.swift, Tests/VisitGuideTests.swift |
| TW-59 | Contextual share instructions that respect sharing and lock choices | App/VisitGuide.swift, Checks/visitGuide.yaml |
| TW-60 | Short expandable help topics | App/VisitGuide.swift, Checks/returnGuide.yaml |
| TW-61 | Adaptive actions, VoiceOver hints, larger text, contrast and reduced motion | App/VisitGuide.swift, App/TenderWhileApp.swift, Checks/visitGuide.yaml |
| TW-68.1 | Eight 3D keepsakes and a 3D turntable | App/Turntable.swift, Checks/records.yaml, App/KeepsakeScene.swift, App/Relight.txt |
| TW-68.2 | Surface snapping and saved rotation for keepsakes and photos | Room/Placement.swift, App/TheirThings.swift, Tests/BelongingTests.swift, Checks/dragBelonging.yaml |
| TW-68.3 | Lighting, print edges, contact shadows and foreground chair arm | App/PrintFinish.swift, Checks/photograph.yaml, App/Relight.txt, App/BelongingArt.swift, App/RoomRenderer.swift |
| TW-70 | One optional choice opens the chair editor, a keepsake, Just me or the room. Existing places bypass the welcome. | App/FirstVisit.swift, Tests/FirstVisitTests.swift, Checks/firstVisit.yaml, Checks/firstVisitPaths.yaml |
| TW-84 | Optional room labels, accessible list and offline captioned tour with five chapters | App/RoomGuide.swift, App/RoomTour.swift, Checks/roomGuide.yaml, Checks/stoneGuide.yaml, Checks/roomTour.yaml, docs/ROOM_TOUR_CREDITS.md |
| TW-85 | Family destinations pair familiar names with content labels | Room/Family.swift, App/FamilyLibrary.swift, Tests/FamilyTests.swift |
| TW-86 | Family help follows the room, current section and access level | App/FamilyHelp.swift, Checks/familyReader.yaml |
| TW-87 | Open the relevant contribution controls and find a saved memory without stale filters | App/FamilyRooms.swift, App/FamilyLibrary.swift, Checks/familyGuide.yaml |
| TW-88 | Captioned family walkthrough available from both help screens | App/RoomTour.swift, App/VisitGuide.swift, docs/FAMILY_TOUR_CREDITS.md |
