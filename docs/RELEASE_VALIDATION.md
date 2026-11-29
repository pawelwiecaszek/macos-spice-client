# Local completion and wider-release validation

Updated: 2026-11-29. This checklist separates delivered behavior, remaining local
verification and broader testing. It does not authorize public posting or declare
full SPICE parity or complete Apple HIG compliance. The accepted C6/interface Release candidate was installed on 2026-11-29
after the live smoke check (application source `40fd202`, acceptance checkpoint
`e853927`). C6 and native interface are now published as dependent drafts #13 and #14;
version 0.1/build 1 remain unchanged.

## Delivered and observed

- Ravada portal login, isolated saved profiles, native catalog/Connect, fresh-ticket
  reconnect and confirmed Shutdown/Reboot/KVM Hibernate/saved-state Resume have
  user-reported acceptance on Ravada 2.4.6 KVM with LDAP/FreeIPA. See the
  [capability matrix](CLIENT_CAPABILITIES.md) for action-specific limits.
- Resize/input, audio, clipboard, Mac→guest file sending, ISO and eligible physical
  USB checks passed on the tested deployment. Two virtual heads were checked on
  one LG 34-inch ultrawide; this is not multiple physical-monitor acceptance.
- C6 [QUIC](QUIC_ROW_ACCESS.md) and [GLZ](GLZ_WINDOW_INDEX.md) changes have measured
  fixture improvements and live functional checks. Workload mixes differ, so no
  exact end-to-end performance gain is claimed. The decoded video path still uses
  CPU surfaces and Metal uploads; no zero-copy claim is supported.
- Bounded [MJPEG compatibility](MJPEG_HUFFMAN_STATE.md) eliminated decoder failures
  in the recorded sustained-stream capture. Earlier displaced strips remained a
  presentation concern. Latest normal-audio playback passed the user's functional
  check; the earlier intermittent artifact's root cause remains unknown.
- Native toolbar/navigation, offline Help sidebar, reading text and keyboard focus
  work have automated evidence in the [interface audit](MACOS_INTERFACE_AUDIT.md).
  Its latest completed Help checkpoint records 484 core tests, 226 hosted tests,
  seven targeted UI scenarios, Release build, analysis, signature and source review.
  Those results are checkpoint evidence, not verification of later edits.

## Remaining local completion checks

- [x] Resolve or explicitly document outstanding interface findings in the
  [interface audit](MACOS_INTERFACE_AUDIT.md), including Settings, generated
  accessibility groups and standard window controls. Keep framework findings and
  app-owned defects distinct; do not suppress findings to claim compliance.
- [ ] Complete applicable keyboard/focus, VoiceOver traversal/speech, text sizing,
  appearance/contrast and session-control checks. Record unavailable live Proxmox
  appearance or hardware coverage explicitly instead of claiming it passed.
- [x] Freeze final source, run required core/hosted checks and a warning-clean app
  build, then targeted UI/analysis and independent review for the delivered changes.
  Repeat only checks affected by subsequent changes or unresolved failures.
- [ ] Confirm affected main-window, portal, desktop, Settings, Help and VDI flows;
  preserve active-session ownership, guest input and saved drafts/preferences.
- [ ] At the installation/publication checkpoint, preserve the accepted installed
  bundle, verify the replacement signature/executable identity, and retain unchanged
  version/build numbers. Prepare an incremental dependent PR and update
  [tracking issue #7](https://github.com/pawelwiecaszek/macos-spice-client/issues/7)
  with delivered scope, evidence and explicit remaining limits.

## Focused wider-release testing

C6 video timing remains documented release-test work by explicit user direction.
No further timing capture is required for local completion. A successful repeat
does not prove the intermittent artifact fixed; diagnostics changed measurement,
not scheduling policy. Follow the [timing investigation](VIDEO_CLOCK_TIMING.md):

- Exercise sustained playback with normal client audio on representative guests,
  servers and display configurations. Note strip alignment, pause/resume behavior,
  audio continuity and input responsiveness, including after resize/reconnect.
- If supplying a graphics summary, confirm that stream-frame counters are nonzero
  before interpreting streamed-video timing. Ordinary QUIC/GLZ drawing and streamed
  video are different paths. Preserve signed margins and audio/main-clock offsets;
  zero late/drop counters alone do not prove every committed strip was current.
- Use content-free reports and nonsecret configuration facts. Never include `.vv`
  files, credentials, tickets, cookies or private guest content. Compare controlled
  workloads before claiming an end-to-end performance gain.
- Obtain representative H.264/H.265 traffic before choosing a lower-copy VT path.
  Current live captures do not justify that rewrite.

## Coverage limits and separate scope

Physical smartcard testing was unavailable. Broader USB/guest compatibility,
multiple physical monitors, network/sleep interruption, backend/role combinations,
representative drawing/synchronization captures and instrumented A/V drift remain
coverage gaps. They limit claims; they do not block independent local work.

Native provisioning/restore, notifications/bookings, a persistent download helper,
seamless migration, SASL, WebDAV, guest→Mac file transfer and broader USB transfer
types are separate optional features. They are not unfinished promises for this
release. Ravada portal fallback and existing Proxmox/manual `.vv` entry points remain
part of the client. Common SPICE improvements benefit all of these entry points;
Ravada-specific broker actions do not imply equivalent Proxmox changes.

## Installed checkpoint (2026-11-29)

The verified Release bundle is installed at `/Applications/MacOS Spice Client.app`.
The existing installed process was checked absent before replacement; the running
test-candidate session was left untouched. The previous bundle was archived as
`~/Library/Application Support/MacOS Spice Client/Backups/Installed-app-before-interface-20261129-101855.zip`.
Deep strict signature verification and executable SHA-256 comparison passed after
installation: `55fe6eb875cacd2f7a2ae1b3f458bfd6f164aa92bb9d9cab46eefbe68aef814f`.
The application source is unchanged since `40fd202`; later checkpoints add tests
and documentation. Manual assistive-technology coverage and unresolved automated
audit findings remain explicit limitations. Incremental drafts [#13](https://github.com/pawelwiecaszek/macos-spice-client/pull/13)
and [#14](https://github.com/pawelwiecaszek/macos-spice-client/pull/14) are published;
the umbrella issue was updated in place. Review/rebasing and wider-release
validation remain pending; publication does not mean upstream acceptance.
