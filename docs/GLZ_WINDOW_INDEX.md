# C6 GLZ dictionary index experiment

The v4 live capture resolved 205,157 GLZ sources and 99,185 QUIC sources over
52.9600 seconds, with GLZ resolution totaling 29.8932 seconds and QUIC 7.8957 seconds.
No stream frames arrived, so that capture did not exercise MJPEG diagnostics.
Live elapsed totals are not a CPU stack trace and tile sizes were uncontrolled.

A controlled Release test decodes the same 30,000 literal one-pixel images with
varying sliding history. Before changes: history 32 took 0.01660 seconds; history 512
0.11714 seconds; history 8192 1.32906 seconds. This synthetic input isolates a
scaling candidate, not a live-workload speedup. Source inspection shows remember()
scans all dictionary keys after every image and min-scans again for budget eviction.

## Plan before implementation

Replace full-key scans with an internal min-heap of existing dictionary IDs. Insert
only new IDs; replacements keep one heap entry. Remove the minimum while below
the declared window head, then preserve the exact existing budget-eviction rule,
including keeping the current image when it has the minimum ID. Clear both stores
on reset. Heap storage has one UInt64 per retained dictionary image; do not retain
payload copies or additional pixel buffers. Preserve all image decoding, reference,
alpha and orientation behavior. No dependency or remote-protocol changes.

Before editing, two regressions passed on existing code: arbitrary ID arrival and
replacement with cross-image references and head advancement; minimum-ID budget
eviction, current-image preservation, failed references and reset. Existing real
server replay/golden tests remain the pixel oracle. Compare the same Release
benchmark and run full package/hosted/Release checks plus independent review. A
positive synthetic result does not establish live CPU improvement. The recurring
MJPEG ImageIO rejection stays open until a capture actually includes failed frames.

## Controlled result

The same Release 30,000-tile sequence after indexing took 0.00824 seconds with
history 32, 0.00879 with history 512 and 0.00806 with history 8192. The large-history
case changed from 1.32906 to 0.00806 seconds in this local before/after pair. This
is a synthetic history-maintenance result, not an end-to-end or live CPU speedup.
The intended full-key scan scaling is removed; actual images still require pixel
decoding and storage. The heap adds one UInt64 per retained image ID and grows/
shrinks with that dictionary, with no extra image buffer retention.

All 469 package tests pass, including existing real-server replay/pixel oracles,
new dictionary lifecycle tests and benchmarks. Independent review approved the
heap/key invariants, reset, replacement and lifetime behavior. Live performance
and recurring MJPEG rejection remain unverified; installed Phase 6 is unchanged.
