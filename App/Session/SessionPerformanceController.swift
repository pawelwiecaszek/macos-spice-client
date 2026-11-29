import AppKit
import Observation
import SpiceKit

/// Explicit user capture only; frame callbacks update the nonobservable collector.
@MainActor
@Observable
final class SessionPerformanceController {
    @ObservationIgnored let measurements = GraphicsMeasurements()
    private(set) var isRecording = false
    private(set) var hasCapture = false

    func start() {
        measurements.start()
        hasCapture = true
        isRecording = true
    }

    func stop() {
        measurements.stop()
        isRecording = false
    }

    func copySummary(to pasteboard: NSPasteboard = .general) {
        guard hasCapture else { return }
        let report = measurements.snapshot().report()
        pasteboard.clearContents()
        pasteboard.setString(report, forType: .string)
    }
}
