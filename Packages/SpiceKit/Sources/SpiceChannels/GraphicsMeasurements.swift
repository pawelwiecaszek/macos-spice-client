import Synchronization

/// Opt-in, bounded graphics aggregates. Never retains guest content or identifiers.
public final class GraphicsMeasurements: Sendable {
    public enum Stage: String, CaseIterable, Sendable {
        case displayDispatch, imageResolve, quicResolve, glzResolve, otherImageResolve, canvasMutation
        case videoDecode, canvasCopy, dirtyCrop, handoff, textureOwnershipWait, textureUpload, drawableWait
        case encodeSubmit, gpuExecution, presentationLatency, presentationInterval, submissionInterval
    }

    /// Signed millisecond differences, never absolute server or host timestamps.
    public enum Margin: String, CaseIterable, Sendable {
        case videoArrival = "videoArrivalMarginMS"
        case videoCommit = "videoCommitMarginMS"
        case audioMinusMain = "audioMinusMainMS"
    }

    public enum Counter: String, CaseIterable, Sendable {
        case displayMessages, displayPayloadBytes, displayDispatchFailures, canvasMutations
        case imageResolveAttempts, imageResolveFailures, imageBitmap, imageQUIC, imageLZ
        case imageGLZ, imageZlibGLZ, imageJPEG, imageJPEGAlpha, imageLZ4, imageCache, imageSurface
        case drawFillMessages, drawCopyMessages, drawOtherMessages
        case mjpegRecoveredFrames
        case mjpegHeaderMalformed, mjpegHeaderBudgetReached, mjpegHeaderNoFrame, mjpegHeaderNoScan
        case mjpegHeaderNoQuantization, mjpegHeaderNoHuffman, mjpegHeaderBaseline, mjpegHeaderProgressive
        case mjpegHeaderOtherProcess, mjpegHeaderPrecision8, mjpegHeaderOtherPrecision
        case mjpegHeaderComponents1, mjpegHeaderComponents3, mjpegHeaderOtherComponents
        case mjpegHeaderZeroDimension, mjpegHeaderExceedsLimits, mjpegHeaderDimensionsWithinLimits
        case mjpegFailureSized, mjpegFailurePlain, mjpegFailureMissingStart, mjpegFailureMissingEnd
        case mjpegFailureSourceUnavailable, mjpegFailureNoImages, mjpegFailureSourceJPEG, mjpegFailureSourceOther
        case mjpegSourceUnexpectedEOF, mjpegSourceInvalidData, mjpegSourceUnknownType, mjpegSourceReadingHeader
        case mjpegSourceIncomplete, mjpegSourceComplete, mjpegSourceOther
        case mjpegImageUnexpectedEOF, mjpegImageInvalidData, mjpegImageUnknownType, mjpegImageReadingHeader
        case mjpegImageIncomplete, mjpegImageComplete, mjpegImageOther
        case mjpegEmptyFailures, mjpegImageFailures, mjpegRenderFailures, mjpegSizeFailures, mjpegOtherFailures
        case videoClockAudioSamples, videoClockMainSamples, videoClockUnknownSamples
        case streamFrames, videoSizedFrames, compressedBytes, codecMJPEGFrames, codecH264Frames, codecH265Frames
        case codecOtherFrames, decodedFrames, keyframeWaits, decodeFailures, videoCanvasCommits
        case late, superseded, farFuture, pressure, backwards, updates, updateBytes, creditMisses
        case uploadCount, uploadBytes, textureReadDeferrals, drawAttempts, noDrawable, drawSetupFailures, submissions
        case gpuCompleted, gpuFailed, gpuTimingUnavailable, presentationCallbacks
        case positivePresentations, presentationTimestampUnavailable, presentationOutOfOrder
    }

    fileprivate final class Capture: Sendable {}

    public struct Mark: Sendable {
        fileprivate let capture: Capture
        fileprivate let instant: ContinuousClock.Instant
        public func sameCapture(as other: Mark) -> Bool { capture === other.capture }
    }

    public struct TimingSummary: Sendable {
        public private(set) var count: UInt64 = 0
        public private(set) var totalNanoseconds: UInt64 = 0
        public private(set) var maxNanoseconds: UInt64 = 0
        public private(set) var histogram = [UInt64](repeating: 0, count: 14)
        public var p95UpperBoundNanoseconds: UInt64? {
            guard count > 0 else { return nil }
            let rank = count - count / 20
            var cumulative: UInt64 = 0
            for index in histogram.indices {
                cumulative = GraphicsMeasurements.add(cumulative, histogram[index])
                if cumulative >= rank {
                    return index < GraphicsMeasurements.bounds.count ? GraphicsMeasurements.bounds[index] : nil
                }
            }
            return nil
        }

        fileprivate mutating func record(_ nanoseconds: UInt64) {
            count = GraphicsMeasurements.add(count, 1)
            totalNanoseconds = GraphicsMeasurements.add(totalNanoseconds, nanoseconds)
            maxNanoseconds = max(maxNanoseconds, nanoseconds)
            let index = GraphicsMeasurements.bounds.firstIndex { nanoseconds <= $0 }
                ?? GraphicsMeasurements.bounds.count
            histogram[index] = GraphicsMeasurements.add(histogram[index], 1)
        }
    }

    public struct MarginSummary: Sendable {
        public private(set) var count: UInt64 = 0
        public private(set) var totalMilliseconds: Int64 = 0
        public private(set) var minMilliseconds: Int32?
        public private(set) var maxMilliseconds: Int32?
        public private(set) var negativeCount: UInt64 = 0

        fileprivate mutating func record(_ milliseconds: Int32) {
            count = GraphicsMeasurements.add(count, 1)
            totalMilliseconds = GraphicsMeasurements.addSigned(totalMilliseconds, Int64(milliseconds))
            minMilliseconds = min(minMilliseconds ?? milliseconds, milliseconds)
            maxMilliseconds = max(maxMilliseconds ?? milliseconds, milliseconds)
            if milliseconds < 0 { negativeCount = GraphicsMeasurements.add(negativeCount, 1) }
        }
    }

    public struct Snapshot: Sendable {
        public let active: Bool
        public let elapsedSeconds: Double
        public let counters: [Counter: UInt64]
        public let timings: [Stage: TimingSummary]
        public let margins: [Margin: MarginSummary]
        public let maxVideoWidth: Int
        public let maxVideoHeight: Int
        public let maxPendingPixels: Int

        public func report() -> String {
            var lines = ["Graphics measurements v8 (content-free)",
                         "active: \(active)", "elapsedSeconds: \(elapsedSeconds)"]
            for counter in Counter.allCases { lines.append("\(counter.rawValue): \(counters[counter, default: 0])") }
            for stage in Stage.allCases {
                guard let timing = timings[stage] else { continue }
                let p95 = timing.p95UpperBoundNanoseconds.map(String.init) ?? "overflow-or-unavailable"
                lines.append("\(stage.rawValue): count=\(timing.count) totalNs=\(timing.totalNanoseconds) maxNs=\(timing.maxNanoseconds) p95UpperNs=\(p95)")
            }
            for margin in Margin.allCases {
                guard let summary = margins[margin] else { continue }
                let minimum = summary.minMilliseconds.map(String.init) ?? "unavailable"
                let maximum = summary.maxMilliseconds.map(String.init) ?? "unavailable"
                let mean = summary.count > 0 ? String(Double(summary.totalMilliseconds) / Double(summary.count)) : "unavailable"
                lines.append("\(margin.rawValue): count=\(summary.count) totalMS=\(summary.totalMilliseconds) meanMS=\(mean) minMS=\(minimum) maxMS=\(maximum) negative=\(summary.negativeCount)")
            }
            lines.append("maxVideoWidth: \(maxVideoWidth) maxVideoHeight: \(maxVideoHeight) maxPendingPixels: \(maxPendingPixels)")
            lines.append("Stage durations overlap: displayDispatch includes parsing, image resolution and canvas work; canvasMutation includes video commits. Image resolution includes cache/surface lookup, not just decoding. Decode includes decoder wait and CPU conversion. GPU duration is not GPU utilization. Unknown presentation timestamps are not confirmed drops.")
            lines.append("Signed frame margins are frame time minus current clock: positive is future, negative is past. Negative audioMinusMainMS means audio is behind the main clock. Aggregate sums and counts saturate at their integer bounds.")
            return lines.joined(separator: "\n")
        }
    }

    private struct State {
        var capture: Capture?
        var started: ContinuousClock.Instant?
        var stopped: ContinuousClock.Instant?
        var counters: [Counter: UInt64] = [:]
        var timings: [Stage: TimingSummary] = [:]
        var margins: [Margin: MarginSummary] = [:]
        var width = 0
        var height = 0
        var pendingPixels = 0
    }

    private static let bounds: [UInt64] = [100_000, 250_000, 500_000, 1_000_000,
        2_000_000, 4_000_000, 8_000_000, 16_000_000, 33_000_000, 67_000_000,
        125_000_000, 250_000_000, 1_000_000_000]
    private let state = Mutex(State())
    private let now: @Sendable () -> ContinuousClock.Instant

    public init(now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now }) {
        self.now = now
    }

    public func start() {
        state.withLock { $0 = State(capture: Capture(), started: now()) }
    }

    public func stop() {
        state.withLock {
            guard $0.capture != nil else { return }
            $0.stopped = now()
            $0.capture = nil
        }
    }

    public func begin() -> Mark? {
        state.withLock { value in
            value.capture.map { Mark(capture: $0, instant: now()) }
        }
    }

    public func isCurrent(_ mark: Mark) -> Bool {
        state.withLock { $0.capture === mark.capture }
    }

    public func record(_ stage: Stage, since mark: Mark?) {
        guard let mark else { return }
        record(stage, seconds: Self.seconds(mark.instant.duration(to: now())), using: mark)
    }

    /// Capture elapsed time once so overlapping aggregate/category samples match.
    public func record(_ stage: Stage, and category: Stage, since mark: Mark?) {
        guard let mark else { return }
        let elapsed = Self.seconds(mark.instant.duration(to: now()))
        record(stage, seconds: elapsed, using: mark)
        if category != stage { record(category, seconds: elapsed, using: mark) }
    }

    public func record(_ stage: Stage, seconds: Double, using mark: Mark?) {
        guard let mark, seconds.isFinite, seconds >= 0 else { return }
        let scaled = seconds * 1_000_000_000
        let ns = scaled >= Double(UInt64.max) ? UInt64.max : UInt64(scaled)
        state.withLock {
            guard $0.capture === mark.capture else { return }
            $0.timings[stage, default: TimingSummary()].record(ns)
        }
    }

    public func recordMargin(_ margin: Margin, milliseconds: Int32, using mark: Mark?) {
        guard let mark else { return }
        state.withLock {
            guard $0.capture === mark.capture else { return }
            $0.margins[margin, default: MarginSummary()].record(milliseconds)
        }
    }

    public func increment(_ counter: Counter, by amount: UInt64 = 1, using mark: Mark?) {
        guard let mark else { return }
        state.withLock {
            guard $0.capture === mark.capture else { return }
            $0.counters[counter] = Self.add($0.counters[counter, default: 0], amount)
        }
    }

    public func observeVideo(width: Int, height: Int, pendingPixels: Int, using mark: Mark?) {
        guard let mark else { return }
        state.withLock {
            guard $0.capture === mark.capture else { return }
            $0.width = max($0.width, max(0, width))
            $0.height = max($0.height, max(0, height))
            $0.pendingPixels = max($0.pendingPixels, max(0, pendingPixels))
        }
    }

    public func snapshot() -> Snapshot {
        state.withLock { value in
            let elapsed = value.started.map { start in
                max(0, Self.seconds(start.duration(to: value.stopped ?? now())))
            } ?? 0
            return Snapshot(active: value.capture != nil, elapsedSeconds: elapsed,
                            counters: value.counters, timings: value.timings, margins: value.margins,
                            maxVideoWidth: value.width, maxVideoHeight: value.height,
                            maxPendingPixels: value.pendingPixels)
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    /// Signed saturation is kept separate from wrapping protocol-time arithmetic.
    static func addSigned(_ lhs: Int64, _ rhs: Int64) -> Int64 {
        let result = lhs.addingReportingOverflow(rhs)
        guard result.overflow else { return result.partialValue }
        return rhs < 0 ? .min : .max
    }

    private static func add(_ lhs: UInt64, _ rhs: UInt64) -> UInt64 {
        let result = lhs.addingReportingOverflow(rhs)
        return result.overflow ? .max : result.partialValue
    }
}
