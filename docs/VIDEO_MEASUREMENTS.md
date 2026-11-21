# C6: measured video-efficiency baseline

Status: pipeline integration verified; live baseline remains pending. The accepted Phase 6 application stays installed. No performance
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
