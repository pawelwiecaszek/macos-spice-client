# C6 audio-enabled video-strip timing investigation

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
argument-free launch restored audio. Installed Phase 6 remains unchanged. The next
capture must use audio enabled and exercise streamed video to provide evidence.
