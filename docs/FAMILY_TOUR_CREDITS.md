# Family Rooms tour

The walkthrough uses TenderWhile’s own interface and room artwork, captured on an iPhone simulator. The room name and note are fictional. No live invitations, personal photos or production iCloud records were used. The invitation confirmation is shown before any contacts are chosen. Joining is explained using the in-app instructions.

Georgia and Arial Bold come from macOS Supplemental Fonts, under the Apple macOS software licence and the installed fonts’ terms. iOS displays its own system type and symbols. Only rendered lettering appears in the video. No font files, music, voice, or third-party footage are included. The publisher is responsible for confirming artwork and font rights before release.

## Maintaining the guide

The silent 76-second movie has chapter starts at 0, 16 and 52 seconds. Update the family chapter times in RoomTour.swift if the cut changes. The personal tour has a separate chapter list.

Run the family checks on a dedicated iPhone simulator using the family-enabled Debug build. Launch with -chairQA -placesQA followed by a fresh UUID, -previewReduceMotion and -familyGuideQA. Use a fresh launch for each flow. Add -familyReader for familyReader.yaml only. The simulator fixture is in memory, with a single sample visit. It does not simulate iCloud synchronization or Apple’s invitation sheet.

Before shipping, use separate iCloud test accounts to confirm an owner can invite a viewer, an editor can contribute and an access change takes effect while a draft is open. Keep test data separate from personal memories.
