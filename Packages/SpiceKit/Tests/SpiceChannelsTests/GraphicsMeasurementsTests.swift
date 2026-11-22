import Testing
import Synchronization
@testable import SpiceChannels

struct GraphicsMeasurementsTests {
    @Test func captureRejectsForeignStoppedAndPreviousMarks() {
        let first = GraphicsMeasurements()
        let second = GraphicsMeasurements()
        #expect(first.begin() == nil)
        first.start()
        let old = first.begin()!
        second.start()
        first.increment(.submissions, using: second.begin())
        first.increment(.submissions, using: old)
        #expect(first.snapshot().counters[.submissions] == 1)
        first.stop()
        first.increment(.submissions, using: old)
        #expect(first.snapshot().counters[.submissions] == 1)
        first.start()
        #expect(!old.sameCapture(as: first.begin()!))
        first.increment(.submissions, using: old)
        #expect(first.snapshot().counters.isEmpty)
    }

    @Test func pairedTimingSamplesShareOneElapsedObservation() {
        let clock = Mutex(ContinuousClock.now)
        let capture = GraphicsMeasurements(now: {
            clock.withLock { value in
                defer { value = value.advanced(by: .milliseconds(1)) }
                return value
            }
        })
        capture.start()
        let mark = capture.begin()
        capture.record(.imageResolve, and: .glzResolve, since: mark)
        let result = capture.snapshot()
        #expect(result.timings[.imageResolve]?.totalNanoseconds == result.timings[.glzResolve]?.totalNanoseconds)
        #expect(result.timings[.imageResolve]?.count == 1)
        capture.record(.imageResolve, and: .imageResolve, since: mark)
        #expect(capture.snapshot().timings[.imageResolve]?.count == 2)
    }

    @Test func timingBoundsAndSaturation() {
        let capture = GraphicsMeasurements()
        capture.start()
        let mark = capture.begin()
        capture.record(.videoDecode, seconds: .nan, using: mark)
        capture.record(.videoDecode, seconds: -.infinity, using: mark)
        capture.record(.videoDecode, seconds: -1, using: mark)
        #expect(capture.snapshot().timings.isEmpty)
        capture.record(.videoDecode, seconds: 0.001, using: mark)
        let timing = capture.snapshot().timings[.videoDecode]!
        #expect(timing.count == 1)
        #expect(timing.totalNanoseconds == 1_000_000)
        #expect(timing.p95UpperBoundNanoseconds == 1_000_000)
        capture.record(.videoDecode, seconds: .greatestFiniteMagnitude, using: mark)
        #expect(capture.snapshot().timings[.videoDecode]?.totalNanoseconds == .max)
        capture.increment(.compressedBytes, by: .max, using: mark)
        capture.increment(.compressedBytes, using: mark)
        #expect(capture.snapshot().counters[.compressedBytes] == .max)
    }

    @Test func concurrentCallbacksKeepExactCounts() async {
        let capture = GraphicsMeasurements()
        capture.start()
        let mark = capture.begin()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    for _ in 0..<1_000 {
                        capture.increment(.gpuCompleted, using: mark)
                        capture.record(.gpuExecution, seconds: 0.001, using: mark)
                    }
                }
            }
        }
        #expect(capture.snapshot().counters[.gpuCompleted] == 8_000)
        #expect(capture.snapshot().timings[.gpuExecution]?.count == 8_000)
    }

    @Test func stoppedElapsedAndReportRemainFrozen() {
        let start = ContinuousClock.now
        let clock = Mutex(start)
        let capture = GraphicsMeasurements(now: { clock.withLock { $0 } })
        capture.start()
        let mark = capture.begin()
        clock.withLock { $0 = start.advanced(by: .seconds(2)) }
        capture.record(.canvasCopy, since: mark)
        capture.observeVideo(width: 1920, height: 1080, pendingPixels: 100, using: mark)
        capture.stop()
        let report = capture.snapshot().report()
        clock.withLock { $0 = start.advanced(by: .seconds(20)) }
        capture.observeVideo(width: 9000, height: 9000, pendingPixels: 999, using: mark)
        #expect(capture.snapshot().elapsedSeconds == 2)
        #expect(capture.snapshot().maxVideoWidth == 1920)
        #expect(capture.snapshot().report() == report)
        #expect(report.contains("not confirmed drops"))
    }
}
