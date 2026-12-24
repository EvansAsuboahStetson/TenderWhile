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

## Proposed recovery sequence for later milestones

1. Coordinate the app and share extension. Drain pending shares, pause mutations
   and define a cutoff so later shares stay queued. Resolve unsaved edits.
2. Inventory once, then stage a consistent protected snapshot. Avoid loading the
   whole library at once. Release the write pause as soon as staging is complete.
3. Define a versioned manifest with typed identifiers and lengths. Never put
   absolute paths into it. Use a reviewed authenticated encryption format.
   Verify the exported file before reporting success.
4. Restore to a separate protected location. Bound sizes and counts, reject
   unsupported versions, duplicate identities and path escapes. Authenticate
   before trusting content. Rebuild paths from validated identifiers.
5. Run the inventory against staging, compare with the manifest and show a
   summary before replacement. Keep the live store intact on any failure.
6. Make replacement restartable with rollback. Retain the previous store until
   checks after reopening succeed. Reconcile queued shares without discarding
   deliveries for places absent from the restored archive.

Before shipping, test wrong passwords, interrupted writes and swaps, low space,
old archives, large libraries, concurrent shares, locked devices and recovery
on a second phone. A successful inventory alone does not establish recoverability.
