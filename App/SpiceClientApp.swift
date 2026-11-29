import AppKit
import SwiftUI

@main
struct SpiceClientApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(settings: AppSettings.shared)
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { MainWindowController.shared.showSettings() }
                    .keyboardShortcut(",")
            }
            CommandGroup(replacing: .newItem) {
                Button("Show Main Window") { MainWindowController.shared.showCurrentPage() }
                Button("Open Connection File…") { SessionWindowManager.shared.presentOpenPanel() }
                    .keyboardShortcut("o")
                Button("Virtual Machines…") { MainWindowController.shared.showProxmox() }
                    .keyboardShortcut("0")
                Button("My Ravada Desktops…") { MainWindowController.shared.showDesktops() }
                Button("Open Ravada Portal…") { MainWindowController.shared.showPortal() }
                Menu("Saved Ravada Portals") { RavadaPortalMenuContent() }
            }
            CommandGroup(replacing: .help) {
                Button("MacOS Spice Client Help") { MainWindowController.shared.showHelp() }
                    .keyboardShortcut("?", modifiers: [.command, .shift])
                Button("Keyboard & Mouse Help") { MainWindowController.shared.showHelp(topicID: "keyboard") }
                Button("Troubleshooting") { MainWindowController.shared.showHelp(topicID: "troubleshooting") }
            }
            CommandMenu("Session") {
                Button("Send Ctrl+Alt+Del") { SessionWindowManager.shared.keyController?.sendCtrlAltDelete() }
                    .keyboardShortcut(.delete, modifiers: [.control, .option, .command])
                Button("Release Cursor") { SessionWindowManager.shared.keyController?.releaseCursor() }
                Divider()
                Menu("Performance") {
                    let controller = SessionMenuFocus.shared.controller
                    Button("Start Measurement Capture") { SessionWindowManager.shared.keyMeasurementController?.performance.start() }
                        .disabled(controller == nil || controller?.performance.isRecording == true || !isConnected(controller))
                    Button("Stop Measurement Capture") { SessionWindowManager.shared.keyMeasurementController?.performance.stop() }
                        .disabled(controller?.performance.isRecording != true)
                    Button("Copy Measurement Summary") { SessionWindowManager.shared.keyMeasurementController?.performance.copySummary() }
                        .disabled(controller?.performance.hasCapture != true)
                }
                Divider()
                Button("Toggle Full Screen") { SessionWindowManager.shared.keyController?.toggleFullscreen() }
                    .keyboardShortcut("f", modifiers: [.control, .command])
            }
        }
    }
    private func isConnected(_ controller: SessionController?) -> Bool {
        guard let controller else { return false }
        if case .connected = controller.phase { return true }
        return false
    }
}

/// Handles document opening (Finder double-click, browser "Open") and app lifecycle.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var openedFileAtLaunch = false
    private var helpShortcut: ClientHelpShortcut?
    #if DEBUG
    private var nativeReferenceWindow: NSWindow?
    #endif

    func application(_ application: NSApplication, open urls: [URL]) {
        openedFileAtLaunch = true
        for url in urls { SessionWindowManager.shared.open(url) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["SPICE_RAVADA_TEST_SUITE"]?.hasPrefix("com.pawelwiecaszek.spiceclient.uitests.") == true {
            switch environment["SPICE_UI_TEST_APPEARANCE"] {
            case "Light": NSApp.appearance = NSAppearance(named: .aqua)
            case "Dark": NSApp.appearance = NSAppearance(named: .darkAqua)
            default: break
            }
            if environment["SPICE_UI_TEST_NATIVE_REFERENCE"] == "1" {
                let contentView = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
                contentView.setAccessibilityElement(true)
                contentView.setAccessibilityRole(.group)
                contentView.setAccessibilityLabel("Native Reference")
                let window = NSWindow(
                    contentRect: contentView.frame,
                    styleMask: [.titled, .closable, .miniaturizable, .resizable],
                    backing: .buffered,
                    defer: false
                )
                window.identifier = NSUserInterfaceItemIdentifier("nativeReferenceWindow")
                window.title = "Native Reference"
                window.toolbar = NSToolbar(identifier: "nativeReferenceToolbar")
                window.toolbarStyle = .unifiedCompact
                window.contentView = contentView
                window.isReleasedWhenClosed = false
                nativeReferenceWindow = window
                window.center()
                window.makeKeyAndOrderFront(nil)
                NSApp.activate()
                return
            }
        }
        #endif
        helpShortcut = ClientHelpShortcut()
        // Files opened at launch arrive before this point; otherwise show the welcome window.
        if !openedFileAtLaunch && !SessionWindowManager.shared.hasSessions {
            MainWindowController.shared.showHome()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainWindowController.shared.showCurrentPage()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        helpShortcut?.stop()
        DownloadWatcher.shared.stop()
        MainWindowController.shared.close()
        SessionWindowManager.shared.closeAll()
    }
}
