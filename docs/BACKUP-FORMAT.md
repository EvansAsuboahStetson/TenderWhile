# TW-44 · TenderWhile backup format 1

This is the inner representation for a future encrypted export. Do not write
it to a public destination. Even the index contains sensitive metadata.
No UI, encryption, export, authentication or restore is enabled by TW-44.

## Layout

1. Four unsigned big-endian bytes give the length of the following JSON index.
   Accept 1 through 16,777,216 bytes. The limit covers metadata only.
2. Read exactly that many bytes of UTF-8 JSON. The writer sorts object keys.
   Object order has no meaning. Array order matters.
3. Each entry describes the next contiguous payload in entry order. Use its
   exact byte length. No padding, compression, separators or trailing bytes.
   Payloads are the original committed file bytes, including legacy saves.

Read the prefix with BackupManifest.indexLength before allocating the index.
Pass just the prefix and index to readHeader with the full inner byte count,
excluding any future encryption overhead. Check lengths using 64-bit integers.
The inspector validates totals without loading media. These checks cannot
detect equal-length substitutions or validate the contents of a payload.

## JSON contract

| Field | Meaning |
| --- | --- |
| format | Exact string TenderWhile |
| version | Integer 1, independent of the app and room schema versions |
| created | Finite seconds since 1970-01-01 UTC |
| appVersion | Informational app version, 1 to 64 UTF-8 bytes |
| places | Unique UUIDs in PlaceBook order, Lake House first and Just me last |
| entries | Ordered file descriptions, possibly empty |

Each entry carries kind and a positive byte count named bytes. Every entry
except places has a place UUID in the list. Missing optional values are omitted.

| Kind | Other fields and constraints |
| --- | --- |
| places | Global index, required for additional places |
| room, preferences | At most one of each per place |
| visited | Only for Just me |
| sleeve | Song id. Only imported files specify format, an allowed track extension. |
| audio | Song id matching an imported sleeve in this place. One track per import, up to 64 MiB. |
| envelope | Moment id, state (sealed, kept or drawer) and date in seconds since 2001-01-01 UTC, matching existing storage precision |

The key is kind, place and item id. A shared song identifier in different places
is valid. Room contents, names, private paths and media stay out of the index.
The in-memory BackupPlan pairs entries by position with local inventory files.
Create it on the root with writes paused. It does not freeze the referenced files.

## Compatibility

Read the format and version before decoding entries. Reject unsupported versions
without modifying storage. Version 1 readers ignore extra JSON object fields but
reject unknown kinds and states. Any required new meaning needs a version bump
and a dedicated reader. Keep the fixed v1 fixture in Tests/BackupFormatTests.swift.

TW-45 must coordinate snapshot creation and protect the whole inner stream.
TW-46 must authenticate, enforce resource limits, validate each payload and
compare the decoded place book, sleeves and moments against this index.
TW-47 must use locally derived destinations and reversible staging. See RECOVERY.md.
