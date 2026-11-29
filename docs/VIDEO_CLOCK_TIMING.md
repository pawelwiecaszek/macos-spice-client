# C6 audio-enabled video-strip timing investigation

Status updated 2026-11-29: latest normal-audio playback passed the user's functional
check. The earlier intermittent artifact's cause remains unknown. At the user's
direction, timing remains documented for focused testing with a wider release
audience; no additional timing capture is a local completion gate.

The user reports that the same playback worked with client guest audio disabled
on 528a398. This comparison used only a volatile -playGuestAudio NO launch override;
saved General/portal preferences were not edited. A normal relaunch restored audio.
The result narrows the audio-enabled path but does not establish the exact cause.

Ordinary drawing is immediate, while streamed frames follow multimedia deadlines.
The reference client also has this asymmetry, so do not remove timed video based
on it alone. The local scheduler accepts frames up to 100 ms late; its zero late
counter cannot rule out accepted stale strips. The reference MJPEG queue rejects
negative arrival margins. Changing that policy without measuring authority/delay
could hide frames rather than repair synchronization.

## Bounded measurement plan

Expose one atomic multimedia-clock snapshot: selected authority, wrapping server
time and fresh audio-minus-main offset. Preserve the existing clock selection and
freshness policy; snapshot data is transient, never exported as absolute timestamps.
At video arrival, record fixed authority counts and signed frame-minus-clock and
audio-minus-main millisecond aggregates. At successful commit, record signed
frame-minus-clock margin. Positive frame margins mean future deadlines; negative
mean past. Negative audio-minus-main means audio trails the main clock.

Use bounded count/sum/min/max/negative-count summaries tied to the existing capture
epoch. Stop freezes and rejects stale callbacks; no raw frame timestamps, content,
identifiers or origins enter reports. Do not change decoding, scheduling/drop
thresholds, audio calibration or rendering in this slice. Verify fake-clock wrap,
freshness/authority and signed aggregate behavior before another audio-on capture.

Arrival is observed inside the display handler after ready-frame draining, not at
the socket or sender. These margins do not measure network latency. A focused
fake-clock regression explicitly commits a frame 5 ms behind the selected audio
clock while the late-drop counter remains zero, and reports audio 100 ms behind
main. This preserves current policy while demonstrating why the previous zero
late counters were insufficient.

Apple's HAL-render/output-latency contracts do not justify removing the existing
latency subtraction. The source callback is not documented as an already-audible
playhead; downstream latency must not be counted twice. Keep the current estimate
unchanged pending observations. References:
[render timestamp](https://developer.apple.com/documentation/avfaudio/avaudiosourcenoderenderblock),
[downstream presentation latency](https://developer.apple.com/documentation/avfaudio/avaudionode/outputpresentationlatency).

## Automated checkpoint

All 484 package and 224 hosted tests pass; Release builds with Swift warnings as
errors and the signature verifies. Independent review approved bounded diagnostics,
clock selection/wrap preservation and privacy limits. The requested committed-
negative-margin regression is included. This is an instrument-only change; no
late threshold, playback latency estimate or rendering policy changed. A normal
argument-free launch restored audio. Installed Phase 6 remains unchanged at this
checkpoint. Any future timing capture intended to investigate this artifact should
use audio enabled and exercise streamed video.

## Latest live feedback

The user reports that everything appears to work properly with the normal-audio
instrumented test build. Record this as a successful observed playback check,
not proof that the earlier intermittent strip artifact is resolved: this slice
changed diagnostics only. The v8 capture has not yet been supplied, so clock
margins and exercised stream counts remain unverified. This does not require a new
capture before independent UI work or the separate installation/publication checkpoint.

## Focused wider-release validation

- Invite normal-audio sustained-playback checks across representative servers,
  guests and display configurations. If a participant supplies a v8-or-later report,
  confirm that streamed frames were exercised before interpreting zero failures or
  timing margins. A workload using only ordinary drawing cannot validate this path.
- Record whether displaced strips recur, whether pausing realigns them, and whether
  audio/input remain usable. Keep successful runs alongside earlier failures. Share
  content-free summaries and configuration facts; do not request connection files,
  tickets, cookies or private desktop content.
- Compare arrival/commit margins and audio-minus-main offsets before choosing any
  scheduling change. A successful repeat alone does not identify an intermittent
  regression's cause; retain the successful observation alongside earlier failures.
- After any behavior change, repeat sustained playback, resize and input, then
  reconnect and shared-head lifecycle checks. The user has one physical monitor;
  virtual-head checks do not establish multiple physical-monitor coverage.

These checks guide the focused release investigation; they do not require another
local capture or establish a timing fix. Before any scheduling/calibration behavior
change, obtain evidence that distinguishes clock authority, delay and frame ordering,
then add a failing regression and repeat affected functional checks.

## Separate installation and publication checkpoint

Refresh required automated checks for the final source and collect acceptance for
the delivered changes. Preserve the installed accepted bundle, keep version/build
numbers unchanged, and describe this unresolved timing limitation in the dependent
C6 PR and umbrella issue update. See [release validation](RELEASE_VALIDATION.md).

Lower-copy video presentation remains a separately measured optimization; current
decoder and texture correctness work does not establish a zero-copy path. The
final Apple HIG audit is in progress separately.

## User-directed continuation

The user explicitly declined the additional timing report, requested that work
continue, and designated timing for wider-release testing. No further capture is
required for local completion. Latest
playback was reported working normally; the earlier intermittent artifact's cause
and signed timing margins remain inconclusive. Do not describe instrumentation as
a playback fix. Preserve this limitation in any C6 release notes.
