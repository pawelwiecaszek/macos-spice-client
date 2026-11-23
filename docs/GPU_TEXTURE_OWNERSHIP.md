# C6 shared-texture CPU/GPU ownership

The user reports temporary block misalignment only in the VDI; pausing YouTube
allows the image to align. Direct-Mac playback did not show the blocks. This
narrows the playback path, but does not alone identify the cause.

Apple documents that MTLTexture.replace performs an immediate CPU copy without
synchronizing with GPU operations. The renderer currently replaces a shared
surface while submitted GPU command buffers can still sample it. MainActor
serialization and drawable buffering do not order these different processors.
This is a demonstrated resource-access gap, not yet attribution of the live issue.

## Implementation plan before editing

Use one ownership gate per surface texture, shared by every borrowing head.
Existing GPU readers must finish before a CPU writer acquires the resource. A
waiting/held writer blocks new readers; reserve ownership before resuming the
writer continuation and hold it through texture.replace. Release reader leases
from command-buffer completion, including errors and with capture disabled.
Do not wait synchronously on the main thread or create a Task per update/frame.

Await upload ownership in the existing sequential display-event consumers, keeping
credit return in the existing defer. Thus the existing three-update channel limit
continues to bound pending pixel storage; no new pixel queue or surface copy is
introduced. After suspension, recheck task cancellation and exact surface/source
identity. Retire owned upload admission on replacement, destruction and stop;
closing an adopting head must not retire the owner's gate. Old completions release
only their captured old resource. Keep dirty state when reader admission fails.

Tests must cover two-head readers, writer priority, cancellation before/during/
after grant, retirement with pending uploads, replacement and borrower lifetime,
and shared-texture behavior. Run full package/hosted/Release checks and independent
review. Then repeat visual acceptance; do not claim the live artifact fixed from
resource tests alone. This serialization can affect throughput/head latency and
requires fresh performance observations after correctness is established.

## References

[CPU texture replacement](https://developer.apple.com/documentation/metal/mtltexture/replace(region:mipmaplevel:withbytes:bytesperrow:)),
[shared-resource synchronization](https://developer.apple.com/documentation/metal/mtlstoragemode/shared),
[command completion](https://developer.apple.com/documentation/metal/mtlcommandbuffer/addcompletedhandler(_:)).

## Diagnostic boundaries

A synthetic one-pixel Metal command buffer was held behind a GPU event. CPU
replacement after submission changed the subsequently read pixel to the later
value. This demonstrates that submission does not snapshot shared texture
contents; it does not recreate the user's video. Artifacts contain synthetic
pixels only and live outside the repository.

A separate changing-frame codec check generated 24 distinct 32×638 JPEGs with the
same standard tables. After priming frame 0, all 23 abbreviated frames matched their
own full-table controls pixel-for-pixel. This reduces suspicion of ordinary
same-table assembly corruption; unknown live table evolution remains untested.

Report v7 adds textureOwnershipWait elapsed time and textureReadDeferrals. A read
deferral retains dirty state for a later draw; it is not a confirmed dropped video
frame. Handoff now includes waiting for safe upload ownership and is elapsed time,
not CPU usage. Original GPU command/presentation metrics keep their meanings.

## Automated checkpoint

All 478 package and 224 hosted app tests pass. Release builds with Swift warnings
as errors and the bundle signature verifies. Independent review approved gate
handoff/cancellation, unconditional completion cleanup, source retirement and
borrowing-head lifetime. Eight gate tests include 100 cancellation-registration
races; renderer tests cover shared admission, borrower destruction, pending-upload
retirement and replacement/old-completion isolation. Existing monitor tests now
await upload delivery without weakening assertions.

No main-thread GPU wait, per-frame Task, additional surface copy or pixel queue
was introduced. New async suspension is contained by the existing display credit
limit. Live visual correctness, throughput and broader multi-head behavior remain
pending. Installed Phase 6 stays unchanged, and no C6 publication is made here.

## Live visual check remains unsuccessful

The user supplied cropped video screenshots after 528a398 showing narrow vertical
regions out of step with surrounding motion. Thus the synchronization correction
did not resolve the observed artifact. Do not mark this build visually accepted
or install it. The fixed resource-access hazard and passing automated checks remain
valid independently; the live cause needs further isolation.

Ordinary drawing is immediate while video frames follow multimedia deadlines in
both this client and the reference client, so that asymmetry alone is insufficient
to justify removing timed playback. The local 100 ms late tolerance differs from
reference MJPEG entry handling; signed delay measurements would be needed before
changing it. Next compare a genuinely new connection with portal Play guest audio
Off, then restore its prior preference. Muting the browser does not disable the
client audio clock. Reconnect preserves the old session snapshot, so use a new
My Desktops Connect after closing the viewer, keeping guest power unchanged.
