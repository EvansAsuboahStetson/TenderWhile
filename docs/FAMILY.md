# Telephone and family rooms

Open Telephone in the Tenderwhile menu. Show telephone in room adds a rotary phone above the clock while seated. Preview sitting together is local. It does not contact anyone.

## Development setup

The standard build keeps the local preview available without a cloud account. For live development, enable Group Activities and iCloud with CloudKit on the main app identifier. Associate iCloud.com.evansasuboah.tenderwhile.dev with the main app and refresh its development profile. Build the TenderWhile scheme with FAMILY_CONNECTIONS=YES. The share extension keeps its original keychain access and has no cloud capability.

CloudKit uses a dedicated custom zone per room in the owner’s private database. The title is a String on FamilyRoom. FamilyMemory stores words as String and an optional signature as String, with an optional re-encoded JPEG in picture as Bytes. Review and deploy these record types before distribution. Never put personal data in the public database.

## Privacy and behavior

- Open Family rooms to fetch iCloud data. A new room is private until you invite people. The system sharing sheet controls individual access. An invitation covers the whole room, including future entries.
- Write a new note or choose a photo and explicitly save. There is no upload of the local place, photo library, recordings or backup archive. Photos are resized to at most 640 pixels on the long edge. Family rooms require connectivity. Refresh or reopen to see changes. They are outside local backups and Recently Deleted.
- SharePlay uses the system invitation sheet. Choosing Join Sit Together shares a landscape choice and candle state. FaceTime controls the call. Leaving the shared activity does not hang up FaceTime. The app does not automatically join, ring or send private media.

## Two-device checks before release

1. Use two different Apple accounts on development devices. Confirm a new private room on the owner’s other device and verify the invited account cannot see it before acceptance.
2. Invite a test account with read-only access. Check warm and cold invitation launch, app lock, accept and dismiss. Verify access changes and revocation after refresh.
3. With write access, add a test photo and note. Verify both accounts see them, and check deletion and an interrupted connection. Check that a previously private draft requires review after sharing changes.
4. Start a system SharePlay invitation. Confirm explicit join, changing views and candle state in both directions, late join, leaving, reconnecting and Quiet mode. Confirm local photos and notes are absent throughout.


## Family album

Open a room and choose Open family album, or View in album on a particular memory. Swipe or use the arrows. Long notes scroll vertically. Refreshing the room preserves the current memory when possible.

A display name applies to new entries and resets when leaving the room. The signature is a self-chosen label, not an identity check. CloudKit creator metadata determines ownership. Your own posts say “Added by you”. For unsigned entries the viewer uses the matching share participant’s given name if available, otherwise “a family member”. No contact lookup is required.

On two iCloud accounts, verify a signed photo and unsigned note from both sides, including an older memory. Confirm a read-only participant can open the album. Refresh after a new post and after removal of access. Verify the optional signature field in the development schema before promoting it.
