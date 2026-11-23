# C6 MJPEG Huffman-state compatibility plan

Live captures show paired JPEG success/rejection with SOI/EOI, recognized JPEG and
complete ImageIO status; standalone ImageIO rejects synthetic frames with DHT
removed in the same way. Baseline/RGB/progressive/arithmetic synthetic full-table
JPEGs at reported narrow/odd dimensions decode successfully. These observations
narrow the candidate but do not prove the deployed encoder's exact table behavior.

SPICE 0.15.2 (commit 0c2c1413a8b387ea597a95b6c867470a7c56c8ab) calls jpeg_set_defaults and jpeg_start_compress(first_frame).
libjpeg-turbo 2.1.5's existing-table path preserves Huffman sent_table, whereas
newer 3.1.2 compressor behavior differs. Consequently later frames can omit DHT on
older encoder combinations. Deployed libjpeg version remains unknown.

## Implementation boundary (before editing)

Add a pure per-stream MJPEG decoder that stores at most 16 KiB of DHT segments from
a successfully decoded baseline 8-bit frame. For a structurally observed baseline
frame with quantization tables and scan present but no DHT, prepend only those
verified same-stream DHT segments. Never invent standard tables. Bound assembled
input to 128 MiB. Do not change standalone JPEG/JPEG_ALPHA behavior or general image
resolution. No external codec dependency.

Reset state on stream replacement/close; clear ambiguous state on decode failure
or successful unsupported/header-uninspectable frame. New/other streams cannot
inherit it. A full-table valid frame can prime it again. Failed table candidates
must not overwrite verified state; failure clears that state before proceeding.
Keep payload/metadata out of diagnostics. Only bounded codec tables, needed for
future decoding, survive as stream state; no entropy data or image cache is added.

Regressions: complete then DHT-stripped synthetic frame reproduces ImageIO failure
and recovers exact pixels through the stream decoder; unprimed/new/reset streams
reject it; invalid frames do not poison future state; full-table replacement
updates state; oversized assembly refuses before allocation. Existing pixel,
malformed-input and display replay tests remain required. Live acceptance must
show recovery counters and no playback/input regression before claiming the
recurring rejection fixed.

References:
[SPICE 0.15.2 encoder](https://gitlab.freedesktop.org/spice/spice/-/blob/0c2c1413a8b387ea597a95b6c867470a7c56c8ab/server/mjpeg-encoder.c),
[libjpeg-turbo 2.1.5 Huffman setup](https://github.com/libjpeg-turbo/libjpeg-turbo/blob/3b19db4e6e7493a748369974819b4c5fa84c7614/jstdhuff.c),
[ITU-T T.81 Annex B](https://www.w3.org/Graphics/JPEG/itu-t81.pdf).

The recovery counter records successful use of cached tables; the helper does not
first attempt and fail native decoding of every abbreviated frame. That avoids
an unnecessary failed decode. Synthetic controls separately establish the raw
ImageIO rejection on the test machine. No raw live frame is retained or retried
for diagnostic comparison.

## Synthetic evidence

Four focused tests pass: local ImageIO rejects the generated DHT-stripped JPEG,
while the stream helper recovers pixels identical to the full-table control.
Repeated abbreviated frames, nonzero-offset slices, new/reset streams, invalid
frame cleanup, full-table replacement/repriming, header-probe budget and table/
assembly size bounds are covered. A channel integration regression additionally
checks that reusing a stream ID does not reuse tables across stream generations.
The version-specific mechanism is supported by pinned source references and the
synthetic control, but the deployed library version remains unknown. Live capture
must still confirm successful table reuse and disappearance of the observed
rejection before marking that deployment accepted.

## Automated checkpoint

All 476 package and 214 hosted tests pass. The Release application builds with
Swift warnings as errors and its signature verifies. Independent review approved
bounds, cache lifetime, failure cleanup and the narrow eligibility rule. Header
probe tests cover slices, malformed lengths and both fill/segment budget paths;
the channel test covers successful reuse and stream-ID replacement isolation.
Live recovery remains pending. Installed Phase 6 is unchanged, and this slice has
not been published.

## Live decoding evidence (2026-11-22)

On build `e66e380`, the user's v5 capture covered 89.4505 seconds: all 4,737 MJPEG
arrivals decoded and committed, with zero decode failures. Of these, 4,621 used
verified same-stream Huffman tables. This counter reports successful cached-table
use, not an extra native decode attempt; no raw live frame was retained for a
control. The previous recurring ImageIO rejection did not occur in this capture.
The deployed encoder/library version is still unverified.

No drawing dispatch, image-resolution, drawable/setup or GPU failures were counted;
all 10,184 submitted command buffers completed. Four unavailable presentation
timestamps remain unknown outcomes, not demonstrated drops. Maximum pending
video pixels were 3,062,400, within the existing 64M-pixel pending budget. The
4,737 frames occupied approximately 53 stream frames/second in aggregate; that
is not one video's measured FPS or a promise of physical display cadence.

The workload also resolved 625,025 ordinary images. Codec mix/tile sizes vary,
so this capture is not an end-to-end CPU improvement measurement. Automated
checks remain 476 package and 214 hosted tests plus reviewed signed Release build.
User confirmation of visible playback/audio/input is pending. Installed Phase 6
remains unchanged, and no C6 PR has been published by this checkpoint.

## Live visual regression — acceptance not granted

The user subsequently reported YouTube sections appearing out of alignment in
blocks on build e66e380, absent in earlier tests. This supersedes the pending
functional-acceptance status above: zero decoder failures did not establish
correct presentation. Do not install or publish this build as accepted. The
compatibility change activates sustained video paths previously cut short by
rejections. Investigate stream geometry/source cropping and ordering with ordinary
draws before requesting acceptance again. Existing JPEG vertical orientation was
checked independently with asymmetric synthetic pixels and matched expectations;
that experiment does not identify the live cause.
