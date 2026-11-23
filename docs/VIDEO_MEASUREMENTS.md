# C6: measured video-efficiency baseline

Status: initial graphics capture accepted; drawing-path baseline extension in progress. The accepted Phase 6 application stays installed. No performance
improvement is claimed by this work.

The first slice adds opt-in, content-free measurements before choosing an
optimization. Capture starts disabled, stores fixed-size aggregates in memory,
and exports a summary only on explicit request. It must never retain pixels,
clipboard data, addresses, titles, tickets or raw server errors. Stopping freezes
the summary; callbacks from stopped or previous captures are ignored.

## Measurement boundaries

- Actual incoming codec, compressed bytes, decode duration and decoded outcomes.
  Decode includes decoder wait and CPU conversion; it is not hardware-only time.
- Scheduler outcomes remain distinct: late, superseded, far-future, pressure and
  backwards. Existing protocol stream reports keep their existing semantics.
- Canvas copy, dirty crop, enqueue-to-consumer handoff and texture-upload time.
  Update credit misses are backpressure observations, not dropped video frames.
- Drawable acquisition, CPU encoding/submission, GPU command execution and
  positive presentation timestamps are separate stages. Durations may overlap
  and must not be added into an end-to-end latency estimate.
- One texture upload per display channel; each head has separate presentation
  intervals. Cursor and resize submissions are not video-frame counts.

GPU command completion does not prove presentation. A zero presented timestamp
means unknown/not-yet-presented or dropped, and cannot establish a drop. GPU
command duration is not global GPU utilization. Metal allocation size is not
process memory and cannot establish per-session total graphics memory.

## Implementation and acceptance order

1. Verify bounded collector lifecycle, timing summaries and overflow handling.
2. Integrate optional channel/renderer hooks without changing scheduling, codec
   selection, draw behavior or protocol reports. Keep timing out of pure codecs.
3. Expose explicit Start/Stop/Copy Summary through the Session menu. Freeze on
   disconnect; avoid per-frame UI publication or logging.
4. Add deterministic integration tests, run package/hosted tests, build with Swift
   warnings as errors, and review the instrumentation before live testing.
5. Record a fixed steady workload on the user's existing single LG ultrawide,
   holding guest/video quality, window pixels, Retina mode and head count fixed.
   Collect actual codec, timing and presentation counts alongside bounded process
   CPU/RSS samples. Process-only samples exclude auxiliary WebKit/decoder services.
6. Select an optimization only after the measurements identify a useful target.
   Compare the same workload and verify rendering/input/audio regressions.

Physical array copies visible in source establish candidate work, not a measured
bottleneck. A live workload may use MJPEG, H.264/H.265, or drawing messages without
a video stream. Do not assume VideoToolbox is the active path from capabilities.

## Apple API references

- [Command completion handlers](https://developer.apple.com/documentation/metal/mtlcommandbuffer/addcompletedhandler(_:))
- [GPU start time](https://developer.apple.com/documentation/metal/mtlcommandbuffer/gpustarttime)
- [Drawable presentation time](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime)
- [Presentation handlers](https://developer.apple.com/documentation/metal/mtldrawable/addpresentedhandler(_:))
- [Metal resource allocation size](https://developer.apple.com/documentation/metal/mtldevice/currentallocatedsize)

Handlers are sendable and must not access MainActor renderer state. Register
completion handlers before commit. Host-time presentation-latency comparisons
need a documented clock-domain assumption; presentation intervals use successive
positive drawable timestamps directly. Pending callbacks at Stop remain unknown.

## Foundation verification

The package regression run passed 451 tests, including the first three collector
regressions. The additional concurrent-callback test passed in the final targeted
run (four collector tests total). A Release application build with Swift warnings
as errors succeeded. This verifies an unused optional collector, not integrated
measurement behavior. Hosted UI tests and live acceptance belong to the integrated
slice. No installed application or release version was changed.

## Integrated capture workflow

Activate a connected desktop window and choose **Session → Performance → Start
Measurement Capture**. Play a fixed workload, then choose **Stop Measurement
Capture** followed by **Copy Measurement Summary**. Copy explicitly replaces the
Mac clipboard; starting again replaces the previous in-memory capture. Disconnect
freezes the report. Reconnecting creates a fresh session and capture starts off.
The menu follows primary and additional desktop windows and refreshes when a
reconnect replaces a controller inside the same window.

Reports combine counters across a session's display channels and heads. Each
head's presentation intervals are measured independently before aggregation.
Surface uploads count once per channel, including when multiple heads share its
texture. Empty codec counters can mean the workload uses drawing updates rather
than a video stream. Histogram percentiles are bucket upper bounds, not exact
percentiles. Copy, crop and upload byte totals are logical payload sizes, not
measurements of memory bandwidth or physical allocations.

For acceptance, first verify Start/Stop/Copy enablement while switching between a
VDI and the main window, and after reconnect. During the measured interval keep
the video quality, guest dimensions, Retina mode, window size and head count
fixed. Check video/audio and input still function. Capture at least 60 seconds
of steady playback and retain the content-free summary. Process CPU/RSS samples
must identify their own interval and scope; do not infer them from timing totals.
No reduced-copy optimization or performance gain is included in this slice.

## Integrated verification checkpoint

All 454 package tests and 214 hosted app tests pass. The Release app builds with
Swift warnings treated as errors and its signature verifies. Independent review
approved the final capture focus/lifecycle handling. Regressions cover stale
queued video frames, disjoint scheduler outcomes, fixed-size collector overflow,
concurrent callbacks, per-head presentation ordering, shared-texture single-upload
accounting, explicit copy and same-window reconnect focus replacement. These checks
do not substitute for a live measured workload. Installed Phase 6 is unchanged.

## First live capture (build 5fc5ef3)

The user captured 77.8365 seconds and confirmed normal video, audio, mouse and
keyboard behavior. The report had zero stream frames and zero video codec counts,
172,958 display updates / 814,574,848 logical update bytes, and 10,898 submissions.
All 10,898 command buffers completed successfully; there were no missing drawable
or setup failures. There were 10,895 positive presentation callbacks at Stop;
the remaining callbacks are unknown, not demonstrated drops.

Crop and upload calls totaled approximately 0.30 seconds; handoff intervals are
elapsed queue delays, not CPU consumption. About 140 submissions/second is an
aggregate presentation rate, not decoded video FPS. Uploads exceeded emitted
updates by three at the capture boundary because already-queued updates can be
consumed after Start. These independently observed stage counts need not balance
inside one capture interval.

This run did not exercise the VideoToolbox stream path. It supports measuring
ordinary display drawing before choosing a lower-copy video optimization. It does
not establish total CPU consumption, process memory, decoder bottlenecks, physical
memory bandwidth or a performance improvement.

## Drawing-path extension

Report v2 adds display-message counts/bytes and dispatch duration, image-resolution
attempts/failures and fixed image-type counters, plus canvas-mutation duration.
Dispatch includes parsing, resolution (including masks) and canvas work; the
nested stage durations must not be added together. Image-resolution timing wraps
ordinary image sources/patterns, including cache and surface lookups; bitmap-mask
resolution remains inside dispatch time only. Canvas mutation includes successful
and throwing drawing operations on existing surfaces and video commits; counts
are attempts, not changed pixel counts. No protocol behavior or codec policy is
changed. All capture instrumentation adds overhead while enabled.

The developer-only process sampler in `Tools/Measurements/sample_client_process.py` records
bounded CPU-time deltas and sampled RSS for one explicitly selected client PID.
100% CPU equals one core. It rejects process identity changes and excludes child
and auxiliary processes; sampled RSS is not total graphics memory. Capture and
process-sampling intervals must be reported separately, within the same steady
workload. The sampler does not read the desktop, clipboard, network or credentials.

## Drawing extension verification

The package regression run passed 456 tests; the additional unresolved-source
failure regression then passed in the final 10-test ROP3 suite. All 214 hosted
tests pass. The signed Release build passes with Swift warnings treated as errors.
The developer sampler has eight passing stdlib unit tests. Independent review
found no instrumentation behavior/privacy blocker. The next live run must supply
the drawing-stage report and a separately timed process sample before selecting
an optimization. The installed application remains the accepted Phase 6 version.

## Drawing live baseline (build 5621dd7)

The user's report v2 covered 94.6214 seconds: 433,627 DrawCopy messages and image
resolution attempts, with zero display-dispatch/image-resolution failures. There
were 123,632 QUIC sources, 309,994 GLZ sources and one LZ source. Image resolution
totaled 56.1438 seconds within 57.1951 seconds of dispatch; canvas mutation,
cropping and texture upload each totaled under 0.67 seconds. These elapsed totals
include scheduling/measurement overhead and are not a CPU stack profile.

Two MJPEG frames arrived: one decoded and one failed. The original undifferentiated
failure counter cannot identify that failure's cause. The successful frame's
32×587 dimensions do not describe the failed frame. No H.264/H.265 frames arrived.
All 10,959 submitted command buffers completed; outstanding presentation callbacks
at Stop are unknown outcomes. Stage counts may differ at capture boundaries.

A separately timed steady subset sampled the client process for 60.0130 seconds
(61 RSS observations): 50.59 cumulative CPU seconds, 84.2984% of one core, mean
RSS 299,255.34 KiB and sampled maximum 301,104 KiB. These are process-only values,
excluding auxiliary services; their shorter interval differs from graphics capture.
The evidence favors examining image resolution before lower-copy VT delivery,
but cannot attribute that cost to GLZ versus QUIC merely from their counts.

## Per-codec resolution and MJPEG followup

Report v3 splits the same elapsed image-resolution observation into `quicResolve`,
`glzResolve` or `otherImageResolve`. The aggregate and category use one elapsed
sample, so category recording overhead does not inflate the category relative to
the aggregate. Plain GLZ is separate; ZLIB-GLZ is currently in other resolution.
These still include resolver/history/cache work, not only pixel decoding.

MJPEG failures now have fixed local categories: empty payload, ImageIO source/image
rejection, size-limit rejection, render-context failure and other codec failure.
No payload, error description or failed image is retained. ImageIO rejection does
not prove a server bug or uniquely identify malformed input. Tests reject empty
and invalid JPEGs, then render a valid JPEG on the same stream. Existing error
handling and server-report behavior are preserved. A fresh live report is needed
to classify a recurring failure; the original failed frame cannot be reconstructed.

`ImageResolveBenchmarkTests` replays the existing sanitized `glz.bin` and
`auto-glz.bin` image sequences in Release with fresh resolver history each round.
Parsing is outside timing; timing includes resolver setup/teardown and checksum
accumulation as well as resolution. It is a full-sequence comparison, not a decode-
only or live-workload measurement. Existing golden/replay tests remain the image-
correctness oracle. No decoder optimization is included in this checkpoint.

## Per-codec automated checkpoint

All 461 package and 214 hosted tests pass. The per-codec pair regression uses an
advancing injected clock to ensure aggregate/category durations share a single
observation. Real-image replay covers timing-count agreement and existing pixel
oracles; malformed MJPEGs are followed by a successfully rendered valid frame.
The first Release fixture benchmark (before any decoder changes) resolved 7,810
images from glz.bin in 0.09524 seconds and 7,610 from auto-glz.bin in 0.08992
seconds. Those are full-sequence costs from one local run, not portable performance
thresholds or live-run estimates. Existing QUIC desktop throughput printed about
49 Mpixel/s in the same benchmark invocation. Build/review and live-report status
are recorded in the local build receipt; installed Phase 6 remains unchanged.

The v3 live capture and subsequent fixture profiling now support a bounded
[QUIC row-access optimization experiment](QUIC_ROW_ACCESS.md). Its fixture result
is positive; live improvement and the recurring MJPEG rejection remain unverified.

## Failure-only MJPEG details

Report v4 retains v3 measurements and adds fixed JPEG diagnostic counters for
already-rejected frames during explicit capture. This is a diagnostic extension,
not a JPEG fallback or a repair of the recurring live rejection. Capture-off
failures keep the original path without the extra metadata inspection.

Only after failure, source metadata is inspected without attempting image creation
again: ordinary/sized route; JPEG SOI/EOI boundary marker presence; source-present,
image-present, JPEG-versus-other/unknown source type; and fixed source/image status
categories. No compressed bytes, CGImageSource, metadata dictionaries, raw type
strings or images survive inspection. Source status and index status are separate;
index status is read only if image count is positive. The probe adds failure-path
work, so v4 videoDecode timing includes that inspection while capture is enabled.

Marker presence does not prove JPEG validity; missing EOI at the exact buffer end
can also reflect trailing data. Source/image 'complete' is not proof of successful
image creation. 'Unexpected EOF' does not identify whether framing, sender output
or decoder compatibility caused it. ImageIO's nil image contract itself does not
supply a complete cause taxonomy. No wire-layout, decoder, retry, fallback, protocol
report or accepted-frame behavior is changed.

Official Apple API contracts checked 2026-11-22:
[image creation](https://developer.apple.com/documentation/imageio/cgimagesourcecreateimageatindex(_:_:_:)),
[source status](https://developer.apple.com/documentation/imageio/cgimagesourcegetstatus(_:)),
[image status](https://developer.apple.com/documentation/imageio/cgimagesourcegetstatusatindex(_:_:)),
[image count](https://developer.apple.com/documentation/imageio/cgimagesourcegetcount(_:)),
[source type](https://developer.apple.com/documentation/imageio/cgimagesourcegettype(_:)).

For the next failure investigation, capture 30 seconds of the same video, stop,
and copy the report. A second CPU sample is unnecessary for this diagnostic step.
Read the failure route/markers/statuses together; neither source existence nor a
'complete' status independently proves a valid frame. ImageIO can create an
unknown source even from empty input. The empty/invalid/sized-then-valid regressions
verify that rejected frames do not prevent subsequent valid frames from rendering.

The failure-details checkpoint passes all 466 package and 214 hosted tests,
Swift-warnings-as-errors Release build and signature verification. Independent
review approved the bounded diagnostics and capture/lifecycle gates. Live failure
classification is still pending. QUIC's accepted row-access optimization remains
included; no JPEG decode policy or installed application changed.

The v4 capture exercised no MJPEG stream frames, so it did not narrow that
rejection. Its GLZ-heavy drawing workload motivated a controlled
[GLZ dictionary-index experiment](GLZ_WINDOW_INDEX.md), with a positive synthetic
result and live validation still pending. Start capture before playback startup
to include any initial stream offers in the next diagnostic run.

## Header followup and per-stream table compatibility

Report v5 adds a bounded 64 KiB pre-scan header probe for rejected MJPEG frames.
DHT/DQT/SOS flags mean marker presence before the first scan, not validated tables
or whole-file absence. The probe does not inspect entropy data or retain payloads.
A zero SOF height can defer dimensions via DNL; missing tables can be legitimate
in abbreviated formats. These flags alone are not validity/rejection decisions.
Header parsing follows ITU-T T.81 Annex B tables B.1/B.2; all offsets/lengths are
checked and malformed/budget-limited probes suppress absence conclusions.

Developer-only synthetic tests using the already-installed libjpeg encoder accept
baseline/RGB/progressive/arithmetic JPEGs at 32×637/638/770, 1×1 and 2×2 through
ImageIO. Removing DHT or DQT reproduces complete-status/image-creation rejection.
This is a candidate explanation, not identification of the original live bytes.

The bounded [same-stream Huffman compatibility plan](MJPEG_HUFFMAN_STATE.md)
addresses a version-specific encoder behavior rather than installing a new codec
or guessing tables. A fresh stream must establish verified tables itself. No
standalone JPEG, JPEG_ALPHA or image-resolution behavior changes. Report
mjpegRecoveredFrames counts only successful frames decoded using verified
same-stream Huffman tables; live acceptance remains required.

The video-block regression persists after the packet-local destination correction.
User comparison places the issue only in the VDI, and pausing aligns the image.
A separate [shared-texture ownership fix](GPU_TEXTURE_OWNERSHIP.md) now orders CPU
uploads against every head's GPU readers, with async backpressure and lifecycle
coverage. Report v7 adds ownership-wait timing and read deferrals. Live acceptance
remains pending; zero decode failures still cannot establish correct presentation.

The audio-off comparison worked normally for the user. Audio was disabled through
a volatile launch argument only; saved preferences stayed unchanged and a normal
relaunch restored audio. [Signed clock margins](VIDEO_CLOCK_TIMING.md), report v8,
now distinguish handler-side arrival/commit margins, clock authority and fresh
audio-minus-main offset. This diagnostic slice preserves playback policy and does
not yet resolve the audio-enabled visual regression.
