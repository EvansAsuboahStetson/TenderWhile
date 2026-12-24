# TW-43 · Memory storage and recovery

## Current boundary

Call ChairFile.memoryInventory() on the live root only while writes are paused.
It returns file locations, byte counts, kinds and place IDs in a repeatable order.
The result contains private paths. Keep it in memory and out of logs.
This function never creates the store, changes a record, imports a pending share
or creates a backup. No user interface calls it yet.

The index and original Lake House share the root. Additional places and Just me
use UUID subdirectories. A new or default place may have no files at all.
Use the existing PlaceBook defaults when the index is absent. Preserve its order,
opening selection and last visit when present. Never infer ownership from a name.

| Stored data | Recovery treatment |
| --- | --- |
| places.json | Preserve the validated place index once. |
| chair.json | Keep original bytes, including old readable versions. Includes chair details, letters, pictures, inscriptions, meaningful dates, tray entries, recordings and persisted drafts. |
| atmosphere.json | Preserve per-place preferences. Absence means defaults. |
| visited | Preserve the Just me marker without activating an unused place. |
| Envelopes | Keep each committed moment with its place, ID, date and filename state. Preserve unfinished notes, images, words and voice. |
| Records | Include the sleeve plus the track for imported files. Save only sleeve metadata for bundled and library selections. Library references may require relinking on another phone. |
| capture.m4a and hidden UUID staging directories under Records | Exclude unfinished work. Do not remove it during inventory. |
| share-ready and Keychain | Installation-specific. Exclude credentials, destination cache and the delivery queue. Collect pending shares before a future snapshot and rebuild destinations after recovery. |
| System notifications and permissions | Reconcile with device settings after restore. Ask before rescheduling. |
| In-memory edits and playback | Finish or cancel editing before backup. Never replay a recording on restore. |

Unknown files, orphan place folders, invalid records, symbolic links in included
paths, duplicate envelope IDs within a place, incorrect envelope ownership and
missing or oversized local tracks stop the audit. No automatic repair or deletion.
The checks verify structure and file sizes. They cannot detect every missing
optional file or prove that media will play.

## TW-45 through TW-47 · Encrypted recovery

TW-48 exposes the storage API through Backup & Restore. The screen replaces
the visit until Done, then Places reloads its current store. Use a stable root with edits, playback,
recording and write callbacks paused. The lock serializes backup operations
and startup recovery only. Run expensive work off the UI thread.

1. Call exportBackup with a new app-owned local file outside the store. The
   iOS adapter collects available shares before inventory. Later shares queue
   in the Keychain. Keep writes paused through export. The adapter encrypts
   each inventory file in order, reads the result into protected staging,
   compares the inventory and ciphertext fingerprint, then moves the verified
   file to its destination. Publishing to a Files provider is a separate step.
2. Call validateBackup for an authenticated preview. This rebuilds and checks
   an isolated store, then discards staging. It never promotes that store.
3. Explain that restore replaces all places. After confirmation pass the
   returned preview to restoreBackup. The archive must validate again and
   match the exact reviewed bytes. Rebuild the active views after success.
4. The old directory moves to previous before incoming becomes live.
   Reopen the new library and compare its inventory. Only a successful check
   allows previous to become retired. Failure or startup with previous still
   present rolls back. A cleanup failure can leave protected scratch data
   until the next successful cleanup. This is not a permanent undo feature.

The restore carries forward the local share-ready marker. No credentials
or queued shares are imported from the archive. Refresh destinations after
restore. Shares for unavailable destinations remain queued for resolution.
Reconcile notification permissions and reminders before scheduling anything.

## Release checks

The create screen checks at least 15 characters after trimming outer whitespace,
a maximum of 1,024 normalized UTF-8 bytes and a repeated match. The password
is never persisted by TenderWhile. Backgrounding clears the input. After
confirmation, a running replacement must finish or roll back before returning.
The date under Backup & Restore records the last successful Files export from
this installation. It cannot confirm the destination still exists or has synced.
Allow space for a full staging copy and export. Rehearse low storage,
interruption on real hardware, lock and unlock, queued shares, large libraries
and a second-device restore. Validation checks stored structure and bytes,
not audio playback, image rendering or external music availability.
