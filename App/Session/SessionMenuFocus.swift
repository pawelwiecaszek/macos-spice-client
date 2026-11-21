import AppKit
import Observation

/// Makes menu enablement follow key-window changes, including extra guest heads.
@MainActor
@Observable
final class SessionMenuFocus: NSObject {
    static let shared = SessionMenuFocus()
    private(set) var controller: SessionController?
    @ObservationIgnored private weak var focusedWindow: NSWindow?
    @ObservationIgnored private let center: NotificationCenter
    @ObservationIgnored private let resolve: @MainActor (NSWindow) -> SessionController?

    init(center: NotificationCenter = .default,
         resolve: @escaping @MainActor (NSWindow) -> SessionController? = {
             SessionWindowManager.shared.measurementController(for: $0)
         }) {
        self.center = center
        self.resolve = resolve
        super.init()
        refresh(window: NSApp.keyWindow)
        center.addObserver(self, selector: #selector(becameKey), name: NSWindow.didBecomeKeyNotification, object: nil)
        center.addObserver(self, selector: #selector(resignedKey), name: NSWindow.didResignKeyNotification, object: nil)
    }

    deinit { center.removeObserver(self) }

    /// Registry replacement can change ownership without changing the key window.
    func refresh(window: NSWindow?) {
        focusedWindow = window
        controller = window.flatMap(resolve)
    }

    @objc private func becameKey(_ note: Notification) {
        refresh(window: note.object as? NSWindow)
    }

    @objc private func resignedKey(_ note: Notification) {
        if let window = note.object as? NSWindow, window === focusedWindow {
            refresh(window: nil)
        }
    }
}
