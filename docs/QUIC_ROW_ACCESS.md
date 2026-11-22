# C6 QUIC row access experiment

The live v3 report attributed 68.7113 seconds to QUIC resolution and 3.3981 seconds
to GLZ resolution over a 103.0428-second capture. Those are overlapping elapsed
stage measurements, not CPU stack attribution. Zero drawing-resolution failures
were reported. MJPEG had 77 successful frames and 77 ImageIO rejections; current
schema layout matches our parser, so the MJPEG root cause remains unresolved.

Fixture-only Release measurements separate decoder setup from run(): for 20,000
RGB32 desktop decodes, setup took 0.02561 seconds versus 9.10811 seconds in run().
This does not favor setup allocation as the first desktop-size target. A three-
second sample of the 50,000-iteration fixture workload showed decodePixel and
Swift dynamic-access checks in the decode loop. Sampling retained developer
stack metadata only in /private/tmp; no live desktop bytes were captured.

## Bounded implementation plan

Existing QUIC golden fixtures cover grayscale/RGB16/RGB24/RGB32/RGBA, shapes,
run prediction and corrupted/truncated streams. Run these alongside display
replay tests before claiming behavior preserved. Add explicit current-protocol
stream-data layout tests; no legacy padding field is introduced.

Snapshot the current/previous row pointers once at the segment boundary and pass
them to pixel/run prediction helpers. Row pointers swap only after complete row
processing. Do not change bit reading, adaptation, allocation/ownership, pixel
format, error checks or Swift exclusivity settings. No new dependency or cache.

Compare the same Release fixture workload before/after; include regressions and
retain only an improvement supported by measurements. Setup/run microbenchmarks
exclude compressed-input conversion and include their clock-observation overhead.
Their timing is descriptive; never add wall-time pass/fail thresholds. Live
CPU/memory and frame behavior require a subsequent same-workload acceptance run.

## Protocol reference

Checked current upstream spice-common/spice.proto on 2026-11-22: StreamDataHeader,
stream_data and stream_data_sized at lines 695–698, 772–776 and 920–927 in the
retrieved file. Both layouts match our parser, including data_size after the sized
message's dimensions and rectangle. The old spice1 layout's pad_size is absent.
[Upstream schema](https://gitlab.freedesktop.org/spice/spice-common/-/blob/master/spice.proto).
This check rules out the suspected field-order mismatch; it does not establish
what caused the live JPEG rejection. No JPEG fallback or retry is added.

## Local result

All 464 package tests pass, including existing QUIC golden and malformed-input
coverage and the new stream-data layout tests. Independent review approved row
pointer lifetime and behavior preservation.

The same 20,000-iteration Release stage benchmark on this Mac reported:

| RGB32 fixture | Before run seconds | After run seconds |
| --- | ---: | ---: |
| 1×1 | 0.00305 | 0.00284 |
| Column | 0.06639 | 0.06295 |
| Desktop | 9.10811 | 7.31661 |
| Noise | 1.85543 | 1.30796 |

Desktop decode time was about 19.7% lower and noise about 29.5% lower in this
single before/after pair. These are fixture run() timings, not end-to-end client
speedups or statistically established deployment-wide gains. Live capture remains
required. Setup time stayed small and was not the optimization target. The JPEG
failure root cause is still open; no JPEG decoder change is included.

## Reproduce the test-only stage benchmark

```sh
swift test --package-path Packages/SpiceKit -c release --filter QUICStageBenchmarkTests
SPICE_QUIC_BENCH_ITERATIONS=20000 swift test --package-path Packages/SpiceKit -c release --filter QUICStageBenchmarkTests
```

The environment override is test-only and clamped to 1–50,000 iterations. Run
comparisons without competing builds or another benchmark. The same fixtures and
iteration count are required; the benchmark excludes input word conversion and
Decoder teardown, and its per-iteration clock observations have overhead. The
three-second CPU sample was taken from the fixture-testing helper, not the live
client. Stack attribution from that fixture supports the local experiment only.
