import XCTest

/// UI smoke tests. Session tests need a SPICE server and are not run here.
final class SpiceClientUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SPICE_RAVADA_TEST_SUITE"] =
            "com.pawelwiecaszek.spiceclient.uitests.\(UUID().uuidString)"
        return app
    }

    @MainActor
    func testSettingsAndPortalPickerInLightAppearance() throws {
        try checkSettingsAndPortalPicker(appearance: "Light")
    }

    @MainActor
    func testSettingsAndPortalPickerInDarkAppearance() throws {
        try checkSettingsAndPortalPicker(appearance: "Dark")
    }

    @MainActor
    private func checkSettingsAndPortalPicker(appearance: String) throws {
        let app = makeApp()
        app.launchEnvironment["SPICE_UI_TEST_APPEARANCE"] = appearance
        app.launch()
        XCTAssertTrue(app.buttons["showMainSettings"].waitForExistence(timeout: 10))
        app.buttons["showMainSettings"].click()
        app.activate()
        let window = app.windows["connectionsWindow"]
        window.hover()
        let general = XCTAttachment(screenshot: window.screenshot())
        general.name = "Settings \(appearance) window only"
        general.lifetime = .keepAlways
        add(general)
        app.buttons["showPortalProfiles"].click()
        let picker = app.popUpButtons["ravadaSavedPortalPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        // Exercise the native menu action directly. Full Keyboard Access
        // and VoiceOver traversal require separate manual coverage.
        picker.click()
        XCTAssertTrue(app.menuItems["New Portal"].waitForExistence(timeout: 5))
        app.menuItems["New Portal"].click()
        XCTAssertTrue(app.textFields["ravadaPortalNameField"].isHittable)
        window.hover()
        let portals = XCTAttachment(screenshot: window.screenshot())
        portals.name = "Saved Portals \(appearance) window only"
        portals.lifetime = .keepAlways
        add(portals)
        XCTAssertEqual(app.windows.count, 1)
    }

    @MainActor
    func testPortalPreferenceSegmentsKeepThreeExplicitChoices() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["showPortalProfiles"].waitForExistence(timeout: 10))
        app.buttons["showPortalProfiles"].click()
        XCTAssertTrue(app.textFields["ravadaPortalNameField"].waitForExistence(timeout: 10))
        let resize = app.radioGroups["Resize guest to window"]
        XCTAssertTrue(resize.exists)
        XCTAssertEqual(resize.radioButtons.count, 3)
        for choice in ["On", "Off", "Use General setting"] {
            let button = resize.radioButtons[choice]
            XCTAssertTrue(button.isHittable)
            button.click()
            XCTAssertEqual((button.value as? NSNumber)?.intValue, 1)
        }
        XCTAssertEqual(app.windows.count, 1)
    }

    @MainActor
    func testStandardWindowAccessibilityBaseline() throws {
        var baselineFindings = 0
        for reference in [true, false] {
            let app = makeApp()
            if reference { app.launchEnvironment["SPICE_UI_TEST_NATIVE_REFERENCE"] = "1" }
            app.launch()
            let window = app.windows[reference ? "nativeReferenceWindow" : "connectionsWindow"]
            XCTAssertTrue(window.waitForExistence(timeout: 10))
            app.activate()
            window.hover()
            // Diagnose platform-owned chrome separately from app content. Every
            // finding is checked against the public standard-window button frame.
            var nativeFindings = 0
            try app.performAccessibilityAudit(for: [.parentChild]) { issue in
                guard let element = issue.element else { return false }
                let fullscreen = window.buttons.matching(identifier: "_XCUI:FullScreenWindow").firstMatch
                guard fullscreen.exists, element.elementType == .group else { return false }
                guard fullscreen.frame.insetBy(dx: -1, dy: -1).contains(element.frame) else { return false }
                nativeFindings += 1
                return true
            }
            if reference { baselineFindings = nativeFindings }
            else { XCTAssertLessThanOrEqual(nativeFindings, baselineFindings) }
            app.terminate()
        }
    }

    @MainActor
    func testHelpContrastAndSearchNameInLightAppearance() throws {
        try auditHelp(appearance: "Light")
    }

    @MainActor
    func testHelpContrastAndSearchNameInDarkAppearance() throws {
        try auditHelp(appearance: "Dark")
    }

    @MainActor
    private func auditHelp(appearance: String) throws {
        let app = makeApp()
        app.launchEnvironment["SPICE_UI_TEST_APPEARANCE"] = appearance
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        app.typeKey("?", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.textFields["clientHelpSearch"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["clientHelpSearch"].label, "Search Help")
        XCTAssertTrue(app.outlines["Help topics"].exists)
        let window = app.windows["connectionsWindow"]
        app.activate()
        window.hover()
        let screenshot = XCTAttachment(screenshot: window.screenshot())
        screenshot.name = "Help \(appearance) appearance"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.activate()
        // Hovering a topic can cover the following row with a native tooltip.
        window.hover()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        try app.performAccessibilityAudit(for: .contrast)
        app.descendants(matching: .any)["clientHelpTopic-sharing"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["Clipboard"].waitForExistence(timeout: 10))
        app.activate()
        window.hover()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        try app.performAccessibilityAudit(for: .contrast)
    }

    @MainActor
    func testConnectionsDescriptionsAndContrastInLightAppearance() throws {
        try auditConnections(appearance: "Light")
    }

    @MainActor
    func testConnectionsDescriptionsAndContrastInDarkAppearance() throws {
        try auditConnections(appearance: "Dark")
    }

    @MainActor
    private func auditConnections(appearance: String) throws {
        let app = makeApp()
        app.launchEnvironment["SPICE_UI_TEST_APPEARANCE"] = appearance
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Connections \(appearance) appearance"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        try app.performAccessibilityAudit(for: [.contrast, .sufficientElementDescription])
    }

    @MainActor
    func testMinimumWindowKeepsNavigationAndHelpReachable() throws {
        let app = makeApp()
        app.launch()
        let window = app.windows["connectionsWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        resizeToMinimum(window)
        let screenshot = XCTAttachment(screenshot: window.screenshot())
        screenshot.name = "Minimum-size Connections"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let help = app.descendants(matching: .any)["openClientHelp"].firstMatch
        XCTAssertTrue(help.isHittable)
        XCTAssertTrue(app.buttons["showMainSettings"].isHittable)
        help.click()
        XCTAssertTrue(app.textFields["clientHelpSearch"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["showConnectionsHome"].isHittable)
        XCTAssertTrue(app.buttons["showPortalProfiles"].isHittable)
        XCTAssertTrue(app.buttons["showMainSettings"].isHittable)
    }

    @MainActor
    private func resizeToMinimum(_ window: XCUIElement) {
        let origin = window.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: 640, dy: 512)))
        XCTAssertLessThanOrEqual(window.frame.width, 650)
        XCTAssertLessThanOrEqual(window.frame.height, 540)
    }

    @MainActor
    func testLaunchShowsWelcomeWindow() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Proxmox Virtual Machines…"].exists)
        XCTAssertTrue(app.buttons["Open Ravada Portal…"].exists)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Launcher with Proxmox and Ravada"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testRavadaSetupOpensItsSettingsPane() throws {
        let app = makeApp()
        // Do not navigate to a real saved portal or modify its stored address.
        app.launchArguments = ["-ravadaPortalURL", ""]
        app.launch()
        let portal = app.buttons["Open Ravada Portal…"]
        XCTAssertTrue(portal.waitForExistence(timeout: 10))
        portal.click()
        let setup = app.buttons["manageRavadaPortals"]
        XCTAssertTrue(setup.waitForExistence(timeout: 10))
        setup.click()
        XCTAssertTrue(app.textFields["ravadaPortalURLField"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Ravada portal settings"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testPortalFailureOffersRecoveryAndDiagnostics() throws {
        let app = makeApp()
        // Reserved .invalid domain: exercise network recovery without contacting a
        // saved portal, submitting credentials, or issuing machine actions.
        app.launchArguments = ["-ravadaPortalURL", "https://portal.example.invalid/"]
        app.launch()
        let portal = app.buttons["Open Ravada Portal…"]
        XCTAssertTrue(portal.waitForExistence(timeout: 10))
        portal.click()
        // SwiftUI presents this as a native macOS sheet; identify its controls
        // rather than depending on XCTest's alert/sheet element classification.
        let dismiss = app.buttons["Dismiss"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["Portal Action Failed"].exists)
        dismiss.click()
        let window = app.windows["connectionsWindow"]
        resizeToMinimum(window)
        XCTAssertTrue(app.buttons["showConnectionsHome"].isHittable)
        XCTAssertTrue(app.buttons["showRavadaDesktops"].isHittable)
        XCTAssertTrue(app.buttons["showMainSettings"].isHittable)
        XCTAssertTrue(app.buttons["Reload Portal"].isHittable)
        XCTAssertTrue(app.descendants(matching: .any)["ravadaPortalSwitcher"].firstMatch.isHittable)
        let overflow = window.toolbars.popUpButtons["more toolbar items"]
        XCTAssertTrue(overflow.isHittable)
        overflow.click()
        XCTAssertTrue(app.menuItems["Stop"].exists)
        let diagnostics = app.menuItems["Diagnostics"]
        XCTAssertTrue(diagnostics.exists)
        diagnostics.hover()
        let checkAccess = app.menuItems["Check Desktop Access"]
        XCTAssertTrue(checkAccess.waitForExistence(timeout: 5))
        checkAccess.click()
        XCTAssertTrue(app.staticTexts["ravadaCatalogCheckSummary"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Portal recovery controls"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testSavedFavoritePortalSurvivesRelaunch() throws {
        let app = makeApp()
        app.launch()
        let portal = app.buttons["Open Ravada Portal…"]
        XCTAssertTrue(portal.waitForExistence(timeout: 10))
        portal.click()
        let setup = app.buttons["manageRavadaPortals"]
        XCTAssertTrue(setup.waitForExistence(timeout: 10))
        setup.click()
        let name = app.textFields["ravadaPortalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.click()
        name.typeText("Test Portal")
        let address = app.textFields["ravadaPortalURLField"]
        address.click()
        address.typeText("https://portal.example.invalid/")
        let favorite = app.descendants(matching: .any)["ravadaPortalFavorite"].firstMatch
        XCTAssertTrue(favorite.exists)
        favorite.click()
        let save = app.buttons["saveRavadaPortal"]
        for _ in 0..<6 {
            if save.isHittable { break }
            app.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: -350)
        }
        XCTAssertTrue(save.isHittable)
        save.click()
        XCTAssertTrue(app.buttons["removeRavadaPortal"].exists)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Saved Ravada portal preferences"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()
        // Reuse this test's private suite; no production profiles are read or modified.
        app.launch()
        let favorites = app.descendants(matching: .any)["ravadaFavoritePortals"].firstMatch
        XCTAssertTrue(favorites.waitForExistence(timeout: 10))
        favorites.click()
        XCTAssertTrue(app.menuItems["Test Portal"].waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
    }
    @MainActor
    func testMainNavigationAndSettingsReuseOneWindowWithoutLosingDraftOnFocus() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
        XCTAssertTrue(app.buttons["returnToPortal"].exists)
        app.buttons["showPortalProfiles"].click()
        let name = app.textFields["ravadaPortalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.click()
        name.typeText("Unsaved draft")
        app.menuBarItems["File"].click()
        app.menuItems["Show Main Window"].click()
        XCTAssertEqual(name.value as? String, "Unsaved draft")
        XCTAssertEqual(app.windows.count, 1)
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.descendants(matching: .any)["General"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["returnToPortal"].isHittable)
        XCTAssertEqual(app.windows.count, 1)
        app.buttons["showConnectionsHome"].click()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "One main connections window"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testNativeDesktopsSearchFavoritesAndPortalFallbackShareOneWindow() throws {
        let app = makeApp()
        app.launchEnvironment["SPICE_RAVADA_DESKTOP_FIXTURE"] = "1"
        app.launchArguments = ["-ravadaPortalURL", "https://portal.example.invalid/"]
        app.launch()
        app.buttons["openRavadaDesktops"].click()
        XCTAssertTrue(app.staticTexts["Example Running"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Example Stopped"].exists)
        XCTAssertTrue(app.staticTexts["Template Requiring Portal"].exists)
        XCTAssertEqual(app.buttons["connectRavadaDesktop-42"].label, "Connect to Example Running")
        XCTAssertEqual(app.buttons["connectRavadaDesktop-43"].label, "Connect to Example Stopped")
        XCTAssertTrue(app.buttons["Open Portal to access Template Requiring Portal"].exists)
        XCTAssertFalse(app.buttons["connectRavadaDesktop-20"].exists)
        XCTAssertEqual(app.windows.count, 1)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Native My Desktops"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let search = app.textFields["ravadaDesktopSearch"]
        search.click(); search.typeText("Running")
        XCTAssertTrue(app.staticTexts["Example Running"].exists)
        XCTAssertFalse(app.staticTexts["Example Stopped"].exists)
        app.buttons["ravadaDesktopFavorite-42"].click()
        search.click(); search.typeKey("a", modifierFlags: .command); search.typeKey(.delete, modifierFlags: [])
        app.descendants(matching: .any)["ravadaDesktopFavoritesOnly"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["Example Running"].exists)
        XCTAssertFalse(app.staticTexts["Example Stopped"].exists)
        app.buttons["showConnectionsHome"].click()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
    }

    @MainActor
    func testExpiredDesktopLoginShowsAccessGuidanceInsteadOfEmptyAccount() throws {
        let app = makeApp()
        app.launchEnvironment["SPICE_RAVADA_DESKTOP_FIXTURE"] = "expired"
        app.launchArguments = ["-ravadaPortalURL", "https://portal.example.invalid/"]
        app.launch()
        app.buttons["openRavadaDesktops"].click()
        XCTAssertTrue(app.staticTexts["Example Running"].waitForExistence(timeout: 10))
        app.buttons["refreshRavadaDesktops"].click()
        XCTAssertTrue(app.staticTexts["Desktop Access Unavailable"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["No Desktops Available"].exists)
        XCTAssertFalse(app.staticTexts["Ravada has not listed any desktops for this account."].exists)
        XCTAssertFalse(app.staticTexts["Example Running"].exists)
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Desktop access guidance after sign out"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testHelpShortcutUsingSlashKeyWithCommandAndShift() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        app.typeKey("/", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.textFields["clientHelpSearch"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testHelpShortcutReopensCollapsedSidebar() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        app.typeKey("?", modifierFlags: [.command, .shift])
        let search = app.textFields["clientHelpSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        let toggle = app.buttons["toggleHelpTopics"]
        XCTAssertTrue(toggle.exists)
        toggle.click()
        XCTAssertFalse(search.isHittable)
        app.typeKey("?", modifierFlags: [.command, .shift])
        app.typeText("clipboard")
        XCTAssertEqual(search.value as? String, "clipboard")
        XCTAssertEqual(app.windows.count, 1)
    }

    @MainActor
    func testHelpShortcutAcceptsTypingAndRefocusesSearch() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        app.typeKey("?", modifierFlags: [.command, .shift])
        let search = app.textFields["clientHelpSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        app.typeText("isochronous")
        XCTAssertEqual(search.value as? String, "isochronous")
        app.typeKey("?", modifierFlags: [.command, .shift])
        app.typeText("clipboard")
        XCTAssertEqual(search.value as? String, "clipboard")
        XCTAssertEqual(app.windows.count, 1)
    }

    @MainActor
    func testHelpMenuSearchAndShortcutReuseConnectionsWindow() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Open Connection File…"].waitForExistence(timeout: 10))
        app.menuBarItems["Help"].click()
        app.menuItems["MacOS Spice Client Help"].click()
        let search = app.textFields["clientHelpSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
        search.click(); search.typeText("isochronous")
        app.descendants(matching: .any)["clientHelpTopic-devices"].firstMatch.click()
        XCTAssertTrue(app.staticTexts["Device limits"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.windows["connectionsWindow"].screenshot())
        screenshot.name = "Offline Help with device prerequisites"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.menuBarItems["Help"].click()
        app.menuItems["Keyboard & Mouse Help"].click()
        XCTAssertTrue(app.staticTexts["Release input"].waitForExistence(timeout: 5))
        search.click(); search.typeText("isochronous")
        app.menuBarItems["Help"].click()
        app.menuItems["Keyboard & Mouse Help"].click()
        XCTAssertTrue(app.staticTexts["Release input"].waitForExistence(timeout: 5))
        app.buttons["showConnectionsHome"].click()
        app.activate()
        app.typeKey("?", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.textFields["clientHelpSearch"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.windows.count, 1)
    }

}
