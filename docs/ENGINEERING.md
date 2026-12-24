# Phase 4 engineering checks

Run `sh Checks/verify.sh` from the repository root. GitHub Actions runs the same checks and builds the app and share extension for Debug simulator and unsigned Release on pushes and pull requests. The workflow uses read-only repository access and needs no signing secrets. A signed device build is a separate check.

## Storage and sharing

- TW-62 moves weather, environment and lighting controls into WindowOptions and WeatherOptions. Both bind to the existing Visit.
- TW-63 uses one directory listing and one canonical filename sort for envelope inventory. The reader returns complete chunks directly and accumulates short reads. Archive version, validation and restore rules are unchanged.
- TW-64 reads and decodes the selected envelope on a separate actor. A newer request, loss of focus or visit reset cancels presentation. Other synchronous work remains, including preferences, inbox refresh and handoff collection.
- TW-65 indexes existing IDs once per place during synchronous collection. The index ends with the batch. A failed write can retry. The synthetic load test uses two places, 200 items, two maximum-size photo payloads, repeated IDs, equal timestamps, an invalid destination and a reversed replay after moving eight items to the drawer. This exercises the receiving store. The iOS keychain and system share sheet require a separate device test.

Run `swift test --filter burstDelivery` for the archive inventory sample. On December 24, 2026, five paired Debug runs on the same Mac gave medians of 125.3 ms before and 116.7 ms after for five scans of the same fixture shape. The ranges overlapped. This measures indexing only. Large encrypted transfers still need device measurements.

## TW-66 performance baseline

For a Debug build add `-profileFrames` to the launch arguments. Filter Console for the TenderWhile subsystem and Frames category. Each group of 120 valid Metal command buffers reports median and 95th percentile GPU execution time by surface. No content, filenames or place IDs are recorded. The probe is excluded from Release.

Simulator observations on an M5 Pro with synthetic data, December 24, 2026

| Workload | Process footprint | Host process energy over 10 s | GPU median and p95 in ms, one sample group |
| --- | --- | --- | --- |
| Indoor seating and weather controls | 60.6 to 67.6 MiB | 1.55 J | 0.114 and 0.154 |
| Settled dock with candle | 29.8 to 32.6 MiB | 0.18 J | 0.103 and 0.184 |

Footprint and energy use the host process counters from proc_pid_rusage, sampled once per second. GPU samples were collected independently. The workloads differ. These short samples cannot predict phone battery life, sustained frame rate or memory growth.

### Device follow-up

Instruments could not attach to the installed iPhone process by name or process ID. Profile the signed Phase 4 app in the foreground using Instruments Power Profiler, Metal System Trace and Allocations. Keep brightness, volume, thermal state and power mode consistent. Compare five minutes at the entrance, seated with rain, motion paused and outdoors. Repeat after opening and closing a large photo envelope ten times. Record retained memory, GPU activity, energy impact and device temperature. Check that rendering subsides in the background. Keep traces local because they can contain private data.
