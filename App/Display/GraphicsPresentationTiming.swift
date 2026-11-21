import SpiceKit
import Synchronization

/// One renderer's presentation sequence. Metal callbacks may arrive on any thread.
/// Stores only the previous timestamp and capture identity; never a drawable.
final class GraphicsPresentationTiming: Sendable {
    private struct Previous {
        let mark: GraphicsMeasurements.Mark
        let time: Double
    }
    private let previous = Mutex<Previous?>(nil)

    func presented(at time: Double, submittedAt: Double,
                   measurements: GraphicsMeasurements, mark: GraphicsMeasurements.Mark) {
        previous.withLock { last in
            // Recheck under this lock so a late callback cannot overwrite a newer
            // capture's presentation sequence.
            guard measurements.isCurrent(mark) else { return }
            measurements.increment(.presentationCallbacks, using: mark)
            guard time.isFinite, time > 0 else {
                measurements.increment(.presentationTimestampUnavailable, using: mark)
                return
            }
            measurements.increment(.positivePresentations, using: mark)
            // Both APIs document host seconds. Their shared Mach-time domain is
            // inferred from Metal presentation scheduling and CACurrentMediaTime.
            if submittedAt.isFinite, submittedAt > 0, time >= submittedAt {
                measurements.record(.presentationLatency, seconds: time - submittedAt, using: mark)
            }
            if let last, last.mark.sameCapture(as: mark) {
                guard time > last.time else {
                    measurements.increment(.presentationOutOfOrder, using: mark)
                    return
                }
                measurements.record(.presentationInterval, seconds: time - last.time, using: mark)
            }
            last = Previous(mark: mark, time: time)
        }
    }
}
