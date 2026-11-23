# MJPEG visual regression: sized-frame destination lifetime

The user reported YouTube sections displaced in blocks after sustained MJPEG
recovery became active in e66e380. Zero decode failures did not establish correct
composition. This build was not installed or published as accepted.

The client stored a STREAM_DATA_SIZED destination back into the stream, so later
ordinary STREAM_DATA packets inherited it. The reference client's stream_get_dest
uses the sized packet's rectangle only for that packet; an ordinary packet uses
the original STREAM_CREATE rectangle. Two deterministic tests failed before the
fix: sized 1×1 followed by ordinary 2×2, and the same pair queued for later deadlines.
The ordinary frame updated only the small region instead of its original region.

## Bounded fix plan

Resolve destination independently for every incoming packet, then snapshot it in
the queued frame: sized destination when present, otherwise STREAM_CREATE's
original destination. Remove the mutable sticky destination. Keep clipping,
source-image sampling, orientation, decoder state and scheduling unchanged. Add a
fixed sized-frame counter so live evidence identifies whether that path ran.
Run existing image/queue/clip regressions, full package and hosted tests, Release
warnings/signature checks and independent review before another live check.

A source-padding crop was considered because source dimensions are parsed but
unused. It is not part of this fix: current reference MJPEG uses the decoded
image extent and flips the whole decoded image for bottom-up. An asymmetric
synthetic orientation check also matched expected JPEG row order. The speculative
padding test was removed rather than changing unverified composition semantics.
The mixed-frame test confirms a real destination bug; live confirmation is still
required to identify whether it explains the user's observed artifact.

## Verified reference behavior

Pinned spice-gtk `dab81d05562d9379096c2b8cc72590ed64fbab4a`
[selects destination per frame](https://gitlab.freedesktop.org/spice/spice-gtk/-/blob/dab81d05562d9379096c2b8cc72590ed64fbab4a/src/channel-display.c#L1445-1454)
and [stores it with the queued frame](https://gitlab.freedesktop.org/spice/spice-gtk/-/blob/dab81d05562d9379096c2b8cc72590ed64fbab4a/src/channel-display.c#L1743-1759).
SPICE 0.15.2 `0c2c1413a8b387ea597a95b6c867470a7c56c8ab`
[compares each drawable against original stream geometry](https://gitlab.freedesktop.org/spice/spice/-/blob/0c2c1413a8b387ea597a95b6c867470a7c56c8ab/server/dcc-send.cpp#L1658-1660)
when choosing a sized message. These references support packet-local destination
selection without changing JPEG sampling or orientation. References were read for
behavior only; no upstream implementation was copied.

## Automated checkpoint

All 478 package and 214 hosted tests pass. The Release application builds with
Swift warnings as errors and its signature verifies; independent review approved
the minimal fix. Both previously failing mixed-frame pixel regressions now pass.
Live visual acceptance remains pending. Installed Phase 6 stays unchanged.
