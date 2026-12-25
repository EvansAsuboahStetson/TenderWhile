# TenderWhile private beta

## TestFlight beta description

TenderWhile is a quiet place to remember someone. Sit by the window, leave a letter, photograph or voice note, and come back when you want. You can also invite family to a separate iCloud room to share memories and watch a film together.

## What to test

Use made-up notes and sample media. Keep a separate backup of anything important before installing over an existing copy. Please tell us your iPhone model, iOS version, what you tapped and what you expected. Leave private names and photos out of reports.

1. Try Just sit, Leave something and Remember. Save a short note and a recording, close the app and reopen it. Check that they appear in the right place.
2. Try Quiet mode, sound, haptics, larger text, VoiceOver and Reduce Motion. Tell us if any controls are hard to find or use.
3. Share sample text or a picture from another app. Try numbered destinations and disabled sharing. Enable app lock and check that switching apps hides your memories and pauses incoming shares.
4. Export an encrypted backup and check its preview without restoring it. Keep your password private.
5. Optional with another tester using a different iCloud account. Create a disposable family room and invite only that tester. Check that your personal notes stay private. Save a short sample film, restart, open it immediately and try Watch Together. Check pause, seek and leaving. Test the separate FaceTime option only by agreement.

## Beta App Review notes

The personal room needs no TenderWhile account. Enter through Just sit and use Leave something to save sample content. The Telephone preview contacts nobody. Family rooms use iCloud. To test sharing, create a room, invite a second iCloud account through the system sheet and accept on another iPhone. Invitations include all current and future entries in that room. Watch Together in Cinema works without a call. SharePlay uses FaceTime. The share extension accepts one image or text. App lock is optional and uses device authentication.

## CloudKit preflight for build 2

On December 25, 2026 the production container listed only Users. The development FamilyMemory type contained kind, media, picture, suffix and words. Before deploying, add signature as String and thumb as Bytes in development. Use a signed sample note and a sample photo to verify both fields. Review [the full field list](FAMILY.md), indexes and permissions, then deploy the schema with owner approval. Confirm the three family types in production and test the processed beta with two accounts before expanding access.

## Owner checks before distribution

- Confirm the iOS app record in App Store Connect matches com.evansasuboah.tenderwhile.dev. Check that the marketing version and build number are available. Increment CURRENT_PROJECT_VERSION before reusing an uploaded build number. Both targets share this setting.
- Check the app and extension signing permissions. Keep the existing identifiers and shared keychain group. Release enables family connections. In CloudKit Console compare development and production for iCloud.com.evansasuboah.tenderwhile.dev. Review FamilyRoom, FamilyMemory and FamilyWatch including fields, indexes and permissions in [Family](FAMILY.md). Deploy the reviewed schema before testing live sharing. TestFlight uses production. Use disposable data.
- Confirm the feedback email, review contact name, phone and email, privacy policy and rights to bundled artwork and audio. Review the privacy declarations against actual data flows, including invited iCloud sharing and embedded media metadata. The manifests declare no tracking or developer data collection. Reassess before enabling any relay or analytics.
- Answer Apple's encryption questions for the system cryptography used by password-protected backups and network connections. No exemption is asserted in the build.
- Complete [hardware checks](BLOCKERS.md). After approval to upload, use Xcode Organizer to validate and distribute to App Store Connect. Wait for processing and resolve compliance prompts. Start with internal testing. For the private external group, complete Beta App Review before inviting testers.

## Local build

From the repository root with Xcode signed in, choose a new output directory for each archive. The export settings keep the package local. Automatic provisioning may create signing assets.

```sh
sh Checks/verify.sh
out=$(mktemp -d "$PWD/.build/beta.XXXXXX")
xcodebuild -project TenderWhile.xcodeproj -scheme TenderWhile -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$out/TenderWhile.xcarchive" archive
xcodebuild -exportArchive -allowProvisioningUpdates -archivePath "$out/TenderWhile.xcarchive" \
  -exportOptionsPlist Checks/TestFlight.plist -exportPath "$out/export"
```

Check the exported app and extension signatures, matching versions, shared keychain group and disabled debugging. Confirm production CloudKit and Group Activities on the main app only. Retain the archive and both symbol files for crash reports.
