import SpiceKit
import Testing
@testable import SpiceClient

struct GraphicsPresentationTimingTests {
    @Test func unknownAndReorderedCallbacksDoNotInventIntervals() {
        let capture = GraphicsMeasurements()
        let timing = GraphicsPresentationTiming()
        capture.start()
        let mark = capture.begin()!
        timing.presented(at: 0, submittedAt: 1, measurements: capture, mark: mark)
        timing.presented(at: .nan, submittedAt: 1, measurements: capture, mark: mark)
        timing.presented(at: 10, submittedAt: 9, measurements: capture, mark: mark)
        timing.presented(at: 9, submittedAt: 8, measurements: capture, mark: mark)
        timing.presented(at: 11, submittedAt: 10, measurements: capture, mark: mark)
        let snapshot = capture.snapshot()
        #expect(snapshot.counters[.presentationCallbacks] == 5)
        #expect(snapshot.counters[.positivePresentations] == 3)
        #expect(snapshot.counters[.presentationTimestampUnavailable] == 2)
        #expect(snapshot.counters[.presentationOutOfOrder] == 1)
        #expect(snapshot.timings[.presentationInterval]?.count == 1)
        #expect(snapshot.timings[.presentationInterval]?.totalNanoseconds == 1_000_000_000)
    }

    @Test func stoppedAndOldCallbacksCannotPoisonNewCapture() {
        let capture = GraphicsMeasurements()
        let timing = GraphicsPresentationTiming()
        capture.start()
        let old = capture.begin()!
        timing.presented(at: 10, submittedAt: 9, measurements: capture, mark: old)
        capture.stop()
        timing.presented(at: 20, submittedAt: 19, measurements: capture, mark: old)
        #expect(capture.snapshot().counters[.presentationCallbacks] == 1)
        capture.start()
        let fresh = capture.begin()!
        timing.presented(at: 30, submittedAt: 29, measurements: capture, mark: fresh)
        timing.presented(at: 100, submittedAt: 99, measurements: capture, mark: old)
        timing.presented(at: 31, submittedAt: 30, measurements: capture, mark: fresh)
        #expect(capture.snapshot().counters[.presentationCallbacks] == 2)
        #expect(capture.snapshot().timings[.presentationInterval]?.totalNanoseconds == 1_000_000_000)
    }

    @Test func headsKeepIndependentPresentationSequences() {
        let capture = GraphicsMeasurements()
        let first = GraphicsPresentationTiming(), second = GraphicsPresentationTiming()
        capture.start()
        let mark = capture.begin()!
        first.presented(at: 10, submittedAt: 9, measurements: capture, mark: mark)
        second.presented(at: 11, submittedAt: 10, measurements: capture, mark: mark)
        first.presented(at: 12, submittedAt: 11, measurements: capture, mark: mark)
        second.presented(at: 13, submittedAt: 12, measurements: capture, mark: mark)
        #expect(capture.snapshot().timings[.presentationInterval]?.count == 2)
        #expect(capture.snapshot().timings[.presentationInterval]?.totalNanoseconds == 4_000_000_000)
    }
}
