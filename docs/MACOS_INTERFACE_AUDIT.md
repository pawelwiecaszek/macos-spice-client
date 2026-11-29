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
| Main navigation | `App/MainWindowView.swift` now uses the hosting window's native toolbar, replacing the in-content button row. | Default-text compact reachability and portal overflow are covered. All destinations and enlarged text remain separate acceptance gaps. |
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

## Minimum-window checkpoint

The hosting controller accepts a 640 × 480 proposal on Connections, Saved Portals
and Help. Use `NSHostingController.sizeThatFits(in:)` for this check, rather than
the native view's preferred/intrinsic fitting size. Root fit alone does not prove
child visibility. Apple's [hosting sizing contract](https://developer.apple.com/documentation/swiftui/nshostingcontroller/sizingoptions)
distinguishes minimum, maximum and ideal-size constraints.

An isolated UI run resized the actual window to 642 × 514 outer points and
verified that Help and Settings were reachable. Opening Help kept Connections,
Manage Portals and Settings reachable in the same window. The initial test
incorrectly searched only for a button; Help's link style requires an accessible
element query that accepts its role. The corrected test passes the original
production layout. No scrolling or sizing change is retained from this experiment.

This establishes default-text navigation reachability on the tested Mac, not
all content visibility, keyboard-only traversal, enlarged text, appearance,
contrast or full screen-reader acceptance. Saved Portals has proposal-size coverage
only in this checkpoint; do not equate that with native control reachability.

Final verification: 226 hosted tests and the compact-window UI test pass, Release
build and signature verification pass, and independent review approved the
tests-only change. Production source is unchanged from the native-title checkpoint;
the core package remains unchanged from its 484-test passing run. Saved-favorite
variants are not included in this compact-window check.

## Help keyboard focus and desktop action names

Two isolated UI baselines reproduced accessibility issues. After opening Help
with Command-Shift-?, typing left Search help empty because focus was elsewhere.
Desktop row actions also exposed identical Connect names for different machines.

Help now explicitly focuses Search help on appearance and on another Help request.
A repeated request retains the existing clear-query/topic behavior and restores
search focus. Existing application-local Help shortcut and remote-display key
routing are unchanged. Native Connect and portal-only row actions now include the
desktop name in their accessible label; their visible titles, identifiers and
server actions are unchanged. My Desktops is marked as an accessibility heading.

The regressions verify typing without a mouse click, a repeated Help shortcut,
and distinct names for two synthetic desktop connection actions. These establish
specific keyboard and accessibility-tree behavior, not full VoiceOver acceptance.

Review also checked the portal-only wording: it says Open Portal to access the
named desktop because the action restores the general portal, not a machine-
specific route. Offline Help explains that Search is ready for typing when the
guide opens. Final verification passes all 226 hosted tests and three targeted UI
scenarios, including the corrected portal wording and refreshed guide. Release
build and signature verification pass; independent review approved the slice with
the wording correction applied. The core package is unchanged from the 484-test
passing checkpoint. Full VoiceOver output, enlarged text and appearance/contrast
checks remain open. No installed application or version/build number changed.

## Native descriptions and Connections contrast

Apple's [accessibility audit guidance](https://developer.apple.com/documentation/accessibility/performing-accessibility-audits-for-your-app)
was checked before running native audits. The first broader probe covered contrast,
descriptions, actions and parent/child relationships across Connections, Help,
Saved Portals and General Settings. It did not pass; the remaining findings below
are separate from this focused correction.

Connections exposed its native hosting group without a name. The controller now
assigns the current page title directly to the hosting view's accessibility label
when presenting it, alongside the native window title. SwiftUI children remain
separate; no extra grouping or input behavior is introduced. The hosted page-title
regression also checks this label on each tested destination.

The welcome paragraph and drop hint failed or nearly failed contrast in explicit
Light appearance. Both now use primary text color; the hint retains footnote size.
No contrast audit findings are suppressed. A launch-default appearance override
was insufficient to establish distinct appearances, so the isolated Debug UI-test
fixture now sets the app's Aqua/Dark Aqua appearance explicitly. It requires the
existing isolated test-suite prefix and is absent from Release. It does not write
system or saved app preferences. Window-only attachments allow visual verification.

The retained regression audits cover **Connections contrast and descriptions** in
the two explicit appearances. They do not claim that the broader probe passed.

Verification: both focused audits pass with no issue-handler filtering, and
window-only screenshots confirm distinct Aqua and Dark Aqua rendering. The 226
hosted tests and compact-window UI check pass; the final color-only adjustment
was followed by both focused audits and a fresh Release build. The bundle
signature verifies. The core package is unchanged from its 484-test checkpoint.
Installed app and version/build numbers remain unchanged.

Remaining probe findings needing targeted reproduction and correction:

- Help's unnamed framework-generated groups. Focused contrast and search naming
  are addressed in the native Help checkpoint below; full descriptions remain open.
- Saved Portals picker/action findings and a Settings content-group description.
- A parent/child mismatch beneath the standard AppKit fullscreen window button.
  Its location is known, but framework ownership is not proof it is harmless;
  keep it open rather than modifying private window-control internals.

macOS's automated audit options do not include the iOS Dynamic Type/clipped-text
checks. Enlarged-text usability, actual VoiceOver speech/traversal, hit-region
coverage and the remaining appearances/screens still need separate verification.

## Native macOS window layout

The user explicitly requested a macOS application layout. Following the refreshed
`DESIGN.md` Native window layout contract, navigation now uses native SwiftUI
toolbar items bridged into the existing AppKit window. The custom content button
strip, divider and explicit glass button styling are removed. The window uses
the native compact unified toolbar style, with contextual page titles, leading
Connections navigation and trailing portal/catalog, saved-profile and Settings
actions. Symbol-only presentation applies only to those toolbar buttons; content
labels retain their existing text. Accessible labels, help and identifiers remain.

The portal retains its browser controls and saved-profile menu in the same native
toolbar. At compact width, macOS supplies its standard overflow menu. A runtime
check verifies visible home/catalog/Settings, Reload and profile switching, then
opens overflow and invokes Check Desktop Access through Diagnostics. Stop remains
available in overflow in the tested idle/error state. This test uses `.invalid`
and an isolated profile store; it performs no machine action or credential entry.

The earlier Light audit initially flagged the drop hint and then the larger native
title arrangement. The final compact style and standard body-sized hint pass the
unfiltered focused appearance audits. The change retains native title text; no
title-specific audit exemption or custom title drawing is introduced.

Welcome, native desktop list, Help split view and Settings forms remain the content
surfaces. One controller/hosting hierarchy and all destination actions remain;
focusing the main window still preserves unsaved drafts. Portal visibility and
download admission rules, VDI windows and stored preferences are unchanged.
Offline Help explains the icon toolbar and hover labels. The broader accessibility
findings above remain open and are not closed by this layout checkpoint.

Final verification passes 484 core tests, 226 hosted tests and seven targeted UI
scenarios: both appearance audits, keyboard Help, draft retention, compact-window
navigation, native desktop search/favorites and compact portal overflow/recovery.
Release builds with Swift warnings treated as errors, its signature verifies, and
independent review approved the final layout. Live Proxmox catalog appearance and
the broader accessibility findings remain unverified. Version/build numbers and
the installed accepted application are unchanged.

## Native Help sidebar, reading text and keyboard recovery

Checkpoint resumed 2026-11-29 with fresh verification after temporary test logs
from the earlier investigation were cleared.

Help now uses native `NavigationSplitView` sidebar/detail composition instead of
`HSplitView`, preserving the existing topic selection, filtering, offline articles
and explicit links. The named Search Help field and Help topics outline expose
their purpose independently of placeholders. The sidebar uses system topic labels
with scalable 14-point bold titles and full-title tooltips; articles use scalable
15-point reading text and 16-point
section headings. Unselected topic text uses semantic primary ink directly on the
Text; selected rows keep native adaptive selection styling. Reading surfaces use
system background styles, without hard-coded Light/Dark colors.

The explicit native sidebar toolbar control binds to column visibility. The
default sidebar item is removed to prevent duplicate controls in hosts that add
one automatically. No new global keyboard shortcut is installed. Reopening Help
restores both columns and Search focus. A collapse/reopen regression reproduced
lost typing focus before the lifecycle task correction. A task keyed to the Help
request clears focus, restores the sidebar and yields before requesting focus;
cancellation prevents a late request after leaving Help.

The retained tests check contrast in Light and Dark appearances, both Getting
Started and a selected Clipboard & Files article, plus explicit Search/outline
names. They contain no issue filtering. These are **contrast and named-control
checks**, not a complete accessibility-description audit. Broader probes still
report two unnamed framework-generated container groups in each appearance.
Those findings remain open. Inner labels do not name an enclosing generated
group; no private-wrapper interception or synthetic accessibility replacement is
retained. Apple documents the distinction between
[contained accessibility elements](https://developer.apple.com/documentation/swiftui/accessibilitychildbehavior/contain)
and the selectable sidebar/detail behavior of
[NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview).

An intermittent contrast failure's automatic element screenshot showed a topic
tooltip covering the Devices row being audited. The tests now move the pointer
into the article area before screenshots and each contrast audit. They also wait
for the initial Connections controls before sending the Help shortcut, avoiding
input before app setup completes. These establish test preconditions; they do not
filter findings, alter production tooltip behavior or replace contrast checks
with snapshot measurements.

The native window/controller, VDI ownership, portal lifetime rules and saved
settings are unchanged. Offline Help describes the sidebar control and restored
Search behavior. Full VoiceOver traversal/speech, all-topic contrast, enlarged-text
acceptance and the outstanding Settings/window-control findings remain separate.

Fresh verification on 2026-11-29 passes 484 core tests, 226 hosted tests and seven
targeted UI scenarios. Light and Dark checks each also passed three consecutive
runs with the pointer precondition. The final preferred sidebar width was increased
to 280 points after preview inspection showed truncated default topic names;
both appearance checks, compact-window reachability and the full seven-scenario
UI selection passed again afterward. Release build, Xcode analysis, bundle signature
and independent source review pass. An initial UI-runner automation startup timeout
occurred before any UI test; a UI-only retry completed successfully without system
setting changes. No installed application, version/build number or remote PR changed.

## C6 boundary

Measured image resolution dominated crop/upload work. QUIC row access and GLZ
dictionary indexing already address demonstrated costs. No measured H.264/H.265
traffic supports a VideoToolbox zero-copy rewrite now; defer it rather than add an
unvalidated parallel presentation path. Sharing a whole mutable CPU canvas could
increase copy-on-write retention and weaken bounded update ownership. C6's latest
playback check passed, while earlier intermittent strip alignment and signed-clock
measurements remain inconclusive. This independent audit does not close those gaps
or authorize replacing the installed accepted Phase 6 bundle by default.

## Settings controls and native window baseline (2026-11-29)

Portal session overrides now use named native segmented controls for the three
states: Use General setting, On and Off. This removes the five missing-action
findings seen with pop-up pickers. General and portal explanatory text uses
larger callout text, primary color and wrapping. These are readability changes;
they do not change preference inheritance, login stores or running sessions.
The saved-portal selector remains a native picker: replacing it with a Menu did
not remove its automated missing-action finding and added no useful behavior.

The broader Settings probe still reports an unnamed generated group, the saved
portal picker's action, and contrast findings on some form labels/instructions,
even after activating the app explicitly. These remain unresolved audit findings;
this checkpoint does not claim Settings passes a full accessibility audit.
Actual VoiceOver speech/traversal and enlarged-text usability still need manual
coverage. No synthetic actions or private hierarchy patches were added.

A DEBUG-only, isolated-test fixture creates a plain AppKit window with standard
window buttons and a compact native toolbar. The parent/child audit reproduces
the fullscreen-button group finding there as well as in the client. The retained
comparison permits only a group contained within the standard fullscreen button;
any content or unrelated chrome finding still fails. This is an explicit native
baseline exception, not an unfiltered audit pass or proof of VoiceOver usability.
The fixture requires the private UI-test defaults-suite prefix and is absent from
Release. Version/build and the installed accepted application remain unchanged.

Verification: 484 standalone core tests, 226 hosted tests and the two new native
UI checks pass. Release build with Swift warnings treated as errors, static
analysis and deep strict signature verification pass. Xcode emits its standard
App Intents metadata-skipped notice because the app has no AppIntents dependency;
there are no Swift compiler warnings. Independent source review approved the
preference binding and isolated fixture after the test assertions were corrected.
Saved-profile persistence and main-window/draft-preserving navigation regressions
also pass after the final control changes.

## Final Settings appearance check

A window-only Light-appearance capture confirms the new primary callout text
wraps within the native grouped form without a visible overlap at the default
window size. This observation does not clear the automated contrast findings.
Retained Light/Dark scenarios capture General and Saved Portals and exercise the
saved-portal picker by opening its menu and selecting New Portal. They use an
isolated empty profile store and do not alter General preferences.

Attempts to assert keyboard activation by sending Space directly to the picker
did not establish focus; a Return-based menu-dismissal assertion also failed.
Neither is counted as keyboard acceptance. Full Keyboard Access and VoiceOver
speech/traversal remain manual coverage gaps. No global accessibility or keyboard
settings were changed to make tests pass. The generated-group, picker-action and
contrast findings remain explicitly unresolved; the standard fullscreen-control
finding alone has a reproduced plain-AppKit baseline.

Both final appearance/picker-action scenarios pass. Window-only Light and Dark
Saved Portals previews show native grouped sections, readable labels and distinct
three-state segments; actions below the viewport remain reachable by scrolling.
Independent review approved the test scope. These test/documentation-only changes
reuse the previously verified Release bundle; application source is unchanged.

## Live smoke acceptance

The user accepted Settings/portal readability, scrolling, Ravada connection, resize
and navigation. Help menu and search worked. The reported Help shortcut failure
was traced to omitting Shift; no application fix was needed. A new UI regression
sends the slash key with Command+Shift and passes, complementing the earlier
question-mark-character tests. This is ordinary smoke acceptance, not VoiceOver
or Full Keyboard Access acceptance. The documented audit limitations remain.
