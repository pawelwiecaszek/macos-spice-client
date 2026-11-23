import AppKit
import Foundation
import SpiceKit
import Testing
import SwiftUI
@testable import SpiceClient

@MainActor
struct MainWindowNavigationTests {
    @Test func mainPagesFitTheDeclaredMinimumWindowSize() async throws {
        let suite = "main-minimum-size-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let navigation = MainWindowController(portals: RavadaPortalStore(defaults: defaults))
        defer { navigation.close() }
        let pages: [@MainActor () -> Void] = [
            { navigation.showHome() },
            { navigation.showPortals() },
            { navigation.showHelp() }
        ]
        for show in pages {
            show()
            let window = try #require(navigation.window)
            window.setContentSize(NSSize(width: 640, height: 480))
            try await Task.sleep(for: .milliseconds(100))
            let view = try #require(window.contentView)
            view.layoutSubtreeIfNeeded()
            let host = try #require(window.contentViewController as? NSHostingController<MainWindowView>)
            let fitted = host.sizeThatFits(in: NSSize(width: 640, height: 480))
            #expect(fitted.width <= 641, "\(navigation.pageTitle) minimum width")
            #expect(fitted.height <= 481, "\(navigation.pageTitle) minimum height")
        }
    }

    @Test func nativeTitleTracksTheDisplayedPage() async throws {
        let suite = "main-title-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let navigation = MainWindowController(portals: RavadaPortalStore(defaults: defaults))
        defer { navigation.close() }
        let pages: [(@MainActor () -> Void, String)] = [
            ({ navigation.showHome() }, "Connections"),
            ({ navigation.showPortals() }, "Saved Portals"),
            ({ navigation.showHelp() }, "Help"),
            ({ navigation.showSettings() }, "Settings")
        ]
        for (show, title) in pages {
            show()
            let window = try #require(navigation.window)
            for _ in 0..<20 where window.title != title {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(window.title == title)
            #expect(window.contentView?.accessibilityLabel() == title)
        }
    }

    @Test func navigationAndFocusKeepOneNativeWindowAndHostingController() throws {
        let suite = "main-navigation-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let navigation = MainWindowController(portals: RavadaPortalStore(defaults: defaults))
        defer { navigation.close() }
        navigation.showHome()
        let window = try #require(navigation.window)
        let host = try #require(window.contentViewController)
        navigation.showPortals()
        #expect(navigation.window === window)
        navigation.showCurrentPage()
        #expect(navigation.page == .portals)
        #expect(window.contentViewController === host)
        navigation.showHelp(topicID: "keyboard")
        #expect(navigation.page == .help)
        #expect(navigation.helpTopicID == "keyboard")
        #expect(navigation.window === window)
        navigation.showSettings(tab: 0)
        #expect(navigation.window === window)
        navigation.showCurrentPage()
        #expect(navigation.page == .settings)
        #expect(window.contentViewController === host)
        navigation.showHome()
        #expect(window.contentViewController === host)
    }

    @Test func closingTheNavigationWindowDoesNotCloseAnIndependentVDI() throws {
        var profile = ConnectionProfile(host: "example.invalid")
        profile.tlsPort = 5901
        profile.title = "Synthetic window lifecycle VDI"
        #expect(SessionWindowManager.shared.openSession(profile))
        let vdi = try #require(NSApp.windows.first { $0.title == "Synthetic window lifecycle VDI" })
        defer { vdi.close() }
        let navigation = MainWindowController()
        navigation.showHome()
        navigation.showHelp()
        #expect(vdi.isVisible)
        navigation.close()
        #expect(navigation.window == nil)
        #expect(SessionWindowManager.shared.hasSessions)
        #expect(vdi.isVisible)
    }
}
