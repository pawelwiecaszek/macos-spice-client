import AppKit
import Testing
import SpiceKit
@testable import SpiceClient

@MainActor
struct SessionPerformanceTests {
    @MainActor private final class Owner {
        var value: SessionController?
        init(_ value: SessionController) { self.value = value }
    }
    @Test func menuFocusFollowsSessionsHeadsAndNonSessionWindows() {
        let first = SessionController(profile: ConnectionProfile(host: "first.example.invalid"))
        let second = SessionController(profile: ConnectionProfile(host: "second.example.invalid"))
        let one = NSWindow(), two = NSWindow(), head = NSWindow(), main = NSWindow()
        let center = NotificationCenter()
        let focus = SessionMenuFocus(center: center) { window in
            if window === one || window === head { return first }
            return window === two ? second : nil
        }
        center.post(name: NSWindow.didBecomeKeyNotification, object: one)
        #expect(focus.controller === first)
        center.post(name: NSWindow.didResignKeyNotification, object: one)
        #expect(focus.controller == nil)
        center.post(name: NSWindow.didBecomeKeyNotification, object: two)
        #expect(focus.controller === second)
        center.post(name: NSWindow.didBecomeKeyNotification, object: head)
        #expect(focus.controller === first)
        center.post(name: NSWindow.didBecomeKeyNotification, object: main)
        #expect(focus.controller == nil)
    }

    @Test func sameKeyWindowReplacementAndRemovalRefreshMenuOwnership() {
        let first = SessionController(profile: ConnectionProfile(host: "first.example.invalid"))
        let second = SessionController(profile: ConnectionProfile(host: "second.example.invalid"))
        let window = NSWindow()
        let center = NotificationCenter()
        let owner = Owner(first)
        let focus = SessionMenuFocus(center: center) { _ in owner.value }
        center.post(name: NSWindow.didBecomeKeyNotification, object: window)
        #expect(focus.controller === first)
        owner.value = second
        focus.refresh(window: window)
        #expect(focus.controller === second)
        owner.value = nil
        center.post(name: NSWindow.didResignKeyNotification, object: window)
        #expect(focus.controller == nil)
    }

    @Test func explicitCaptureCopyAndStopLifecycle() {
        let controller = SessionPerformanceController()
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.setString("existing clipboard", forType: .string)
        controller.copySummary(to: pasteboard)
        #expect(pasteboard.string(forType: .string) == "existing clipboard")
        #expect(!controller.isRecording && !controller.hasCapture)
        controller.start()
        #expect(controller.isRecording && controller.hasCapture)
        let mark = controller.measurements.begin()
        controller.measurements.increment(.submissions, using: mark)
        controller.stop()
        #expect(!controller.isRecording && controller.hasCapture)
        controller.measurements.increment(.submissions, using: mark)
        controller.copySummary(to: pasteboard)
        #expect(pasteboard.string(forType: .string)?.contains("submissions: 1") == true)
        controller.start()
        #expect(controller.measurements.snapshot().counters.isEmpty)
        controller.stop()
    }
}
