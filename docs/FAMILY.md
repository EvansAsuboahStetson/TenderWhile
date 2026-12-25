# Telephone and family rooms

Open Telephone in the Tenderwhile menu. Show telephone in room adds a rotary phone above the clock while seated. Preview sitting together is local. It does not contact anyone.

## Development setup

The standard build keeps the local preview available without a cloud account. For live development, enable Group Activities and iCloud with CloudKit on the main app identifier. Associate iCloud.com.evansasuboah.tenderwhile.dev with the main app and refresh its development profile. Build the TenderWhile scheme with FAMILY_CONNECTIONS=YES. The share extension keeps its original keychain access and has no cloud capability.

CloudKit uses a dedicated custom zone per room in the owner’s private database. The title is a String on FamilyRoom. FamilyMemory stores words as String and an optional signature as String, with an optional re-encoded JPEG in picture as Bytes. Review and deploy these record types before distribution. Never put personal data in the public database.

## Privacy and behavior

- Open Family rooms to fetch iCloud data. A new room is private until you invite people. The system sharing sheet controls individual access. An invitation covers the whole room, including future entries.
- Write a note or choose one photo, recording or film and explicitly save. The app does not automatically upload your local places, media or backups. Photos are resized to at most 640 pixels on the long edge. Family rooms require connectivity. Refresh or reopen to see changes. They are outside local backups and Recently Deleted.
- SharePlay uses the system invitation sheet. Choosing Join Sit Together shares a landscape choice and candle state. FaceTime controls the call. Leaving the shared activity does not hang up FaceTime. The app does not automatically join, ring or send private media.

## Two-device checks before release

1. Use two different Apple accounts on development devices. Confirm a new private room on the owner’s other device and verify the invited account cannot see it before acceptance.
2. Invite a test account with read-only access. Check warm and cold invitation launch, app lock, accept and dismiss. Verify access changes and revocation after refresh.
3. With write access, add a test photo and note. Verify both accounts see them, and check deletion and an interrupted connection. Check that a previously private draft requires review after sharing changes.
4. Start a system SharePlay invitation. Confirm explicit join, changing views and candle state in both directions, late join, leaving, reconnecting and Quiet mode. Confirm local photos and notes are absent throughout.


## Family album

Open a room and tap a memory or the envelope on the chair. The album follows the current selection and volume. Swipe or use the arrows. Long notes scroll vertically. Refreshing the room preserves the current memory when possible.

A display name applies to new entries and resets when leaving the room. The signature is a self-chosen label, not an identity check. CloudKit creator metadata determines ownership. Your own posts say “Added by you”. For unsigned entries the viewer uses the matching share participant’s given name if available, otherwise “a family member”. No contact lookup is required.

On two iCloud accounts, verify a signed photo and unsigned note from both sides, including an older memory. Confirm a read-only participant can open the album. Refresh after a new post and after removal of access. Verify the optional signature field in the development schema before promoting it.

## Room library

Recent shows five entries. The bookshelf groups the current selection into volumes of 20, filled oldest first, with the newest volume shown first. The album holds photos and the desk holds written notes. Choose a person or year from Filter. On this day uses the calendar date the memory was added, in previous years. Favourites and opened envelopes store only record keys locally, scoped to the account and room. Swipe a row or hold it to delete with confirmation if allowed.

The first visit reads all lightweight entries in batches of up to 100. Refresh uses the current room’s change token until leaving. Visible photos use a bounded thumbnail cache. Older untyped memories require reading the picture field in groups of eight to distinguish photos from notes on the first type search per visit. The shared candle updates on refresh. Sit Together still has its own live candle.

New optional CloudKit fields are FamilyRoom.candle (Int64), FamilyMemory.kind and suffix (String), thumb (Bytes), and media (Asset). Verify in development before promoting to production. Update both devices before testing because older clients can request entire records including media.

Choose a film from Photos or a recording or film from Files. The full selected file, including embedded metadata, goes to the room after explicit save. The limit is 50 MB. The radio and cinema open these files on demand. For a screening, start FaceTime and open the same family film on both devices. Choose Watch together on FaceTime, then Join screening on each device. The activity contains only the room zone name and memory key. Both participants need independent access. Confirm synchronized play, pause and seek, leave, loss of access and deletion. Check that switching pages stops audio and that a read-only participant can browse but cannot edit the candle.
