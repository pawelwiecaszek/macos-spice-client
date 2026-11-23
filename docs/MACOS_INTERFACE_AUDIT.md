# macOS interface audit

Initial source review: 2026-11-23, following the user's request to advance without
another C6 timing capture. This is an open audit, not a compliance claim.

## Scope and evidence

Review native Connections, portal navigation, My Desktops, settings, session
controls, dialogs, Help and remote-input boundaries. Portal HTML and guest desktop
content are server-owned; the client must still expose usable native navigation
and recovery controls around them. Source review cannot establish actual VoiceOver
output, contrast, focus traversal or narrow-window behavior.

Apple guidance checked:

- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility):
  keyboard access, meaningful accessible descriptions, adaptable text and contrast.
- [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars):
  understandable actions, useful window titles and width-dependent overflow.

## Initial findings

| Area | Source evidence | Assessment / next verification |
| --- | --- | --- |
| Main navigation | `App/MainWindowView.swift` uses a fixed horizontal button row at a 640-point minimum window width. | Check all destinations at minimum width and enlarged text. Unlike a native toolbar, this row has no automatic overflow; do not claim an observed clipping failure from source alone. |
| Window orientation | The hosted native-window regression reproduced the app name on initial Connections presentation despite SwiftUI's page-specific navigation title. | Corrected: the controller supplies one page-title value to both AppKit presentation and SwiftUI. Page navigation regression passes. |
| Connections menu | `App/SpiceClientApp.swift` labels an action Connections but calls `showCurrentPage()`. | Potential mismatch with the home-directed Connections buttons. Preserve drafts/session state when evaluating a clearer action label or destination. |
| Help structure | `App/Help/ClientHelpView.swift` provides search, selectable topics and header traits for topic/section headings. | Official References heading lacks the same header trait. Check keyboard selection and VoiceOver traversal; identifiers alone are not accessible labels. |
| Session controls | `App/Session/SessionView.swift` uses native labeled buttons and tooltips. | Check overflow, disabled-state explanations and microphone state announcements in the running accessibility tree. |
| Remote display | `App/Display/RemoteDisplayView.swift` exposes an image role with a remote-desktop label and input help. | This describes the display surface, not guest controls. Do not claim guest screen-reader access from this label; verify native controls remain reachable after releasing guest capture. |

## First corrections

The File command is now **Show Main Window** and the VDI toolbar button is
**Main Window**. Both retain `showCurrentPage()` behavior; neither switches pages
or recreates the hosting controller. Connections within the main window still
opens home. The toolbar's existing accessibility identifier stays stable.
Offline Help now describes these destinations accurately. Official References
also has the same accessibility header trait as the other Help headings.

Hosted navigation checks assert that focusing the existing window preserves both
the portal editor page and Settings. The existing UI draft-preservation test uses
the updated menu label. Independent review approved the final code and wording.
These small corrections do not settle the remaining runtime audit findings.

Verification: all 484 core tests and 224 hosted tests pass. The targeted native
UI test passes with the unsaved draft intact and one main window throughout.
Release builds with Swift warnings treated as errors and its bundle signature
verifies. Xcode reports its metadata-extraction skip for the absent AppIntents
dependency; no Swift compilation warnings occurred. The installed application,
version and build numbers are unchanged. Full VoiceOver, appearance, text sizing
and minimum-width acceptance remain open.

## Work order

1. Verify navigation labels, actual window titles and minimum-width behavior.
2. Correct demonstrated native labeling, keyboard/focus and layout issues in small
   patches; retain active VDI sessions and unsaved settings/profile drafts.
3. Check Help, errors/confirmation, appearance, enlarged text and accessibility
   settings. Use runtime inspection for behavior source review cannot establish.
4. Run affected functional checks and record remaining hardware/runtime gaps.

## Native title correction

A new hosted regression failed before the fix: initial Connections presentation
retained the app name in `NSWindow.title`, even after allowing SwiftUI title
bridging to settle. Subsequent pages already bridged, so this is not evidence that
all previous titles were broken. The controller now explicitly applies the current
page title whenever it presents the existing window. `MainWindowView` reads the
same computed title, removing duplicate title mappings without rebuilding content.
The test covers Connections, Saved Portals, Help and Settings.

Runtime also reported that `globe.badge.gearshape` was unavailable. Manage Portals
now uses the standard globe symbol while retaining its text and identifier.
All 225 hosted tests pass. The core package is unchanged since its 484-test passing
run in the prior checkpoint. Release builds with Swift warnings treated as errors
and the bundle signature verifies. Minimum-size, enlarged-text and full assistive
technology checks remain open; this checkpoint does not claim their acceptance.

## C6 boundary

Measured image resolution dominated crop/upload work. QUIC row access and GLZ
dictionary indexing already address demonstrated costs. No measured H.264/H.265
traffic supports a VideoToolbox zero-copy rewrite now; defer it rather than add an
unvalidated parallel presentation path. Sharing a whole mutable CPU canvas could
increase copy-on-write retention and weaken bounded update ownership. C6's latest
playback check passed, while earlier intermittent strip alignment and signed-clock
measurements remain inconclusive. This independent audit does not close those gaps
or authorize replacing the installed accepted Phase 6 bundle by default.
