import SwiftUI

struct MainWindowView: View {
    @Bindable var navigation: MainWindowController

    var body: some View {
        Group {
            switch navigation.page {
            case .home:
                WelcomeView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .portal:
                RavadaPortalView(model: navigation.model, profileID: navigation.displayedProfile?.id)
            case .desktops:
                if let store = navigation.desktopStore {
                    RavadaDesktopListView(store: store, openPortal: { navigation.showPortal(profileID: navigation.displayedProfile?.id) })
                }
            case .portals:
                RavadaSettingsView()
                    .frame(maxWidth: 800)
                    .frame(maxWidth: .infinity)
            case .proxmox:
                VMListView(store: .shared)
            case .help:
                ClientHelpView(initialTopicID: navigation.helpTopicID, requestID: navigation.helpRequestID)
            case .settings:
                SettingsView(settings: .shared)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(minWidth: 640, minHeight: 480, maxHeight: .infinity)
        .navigationTitle(navigation.pageTitle)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                if navigation.page != .home {
                    Button("Connections", systemImage: "house") { navigation.showHome() }
                        .labelStyle(.iconOnly)
                        .help("Show connection choices")
                        .accessibilityIdentifier("showConnectionsHome")
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                if navigation.page != .portal {
                    Button("Ravada Portal", systemImage: "globe") {
                        navigation.showPortal(profileID: navigation.displayedProfile?.id)
                    }
                    .labelStyle(.iconOnly)
                    .help("Open the Ravada portal")
                    .accessibilityIdentifier("returnToPortal")
                } else {
                    Button("My Desktops", systemImage: "desktopcomputer") { navigation.showDesktops() }
                        .labelStyle(.iconOnly)
                        .help("Show your Ravada desktops")
                        .accessibilityIdentifier("showRavadaDesktops")
                }
                if navigation.page != .portals {
                    Button("Manage Portals", systemImage: "list.bullet.rectangle") { navigation.showPortals() }
                        .labelStyle(.iconOnly)
                        .help("Manage saved Ravada portals")
                        .accessibilityIdentifier("showPortalProfiles")
                }
                Button("Settings", systemImage: "gearshape") { navigation.showSettings() }
                    .labelStyle(.iconOnly)
                    .help("Show Settings")
                    .accessibilityIdentifier("showMainSettings")
            }
        }
    }
}
