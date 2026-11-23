import Synchronization

/// Ownership of one surface texture, shared by every head that samples it.
/// CPU writers wait asynchronously for GPU readers; a waiting writer blocks new reads.
/// This gate retains no texture, pixels, task, or unbounded queue.
final class SurfaceTextureAccess: Sendable {
    struct Snapshot: Sendable, Equatable {
        let readerCount: Int
        let writerPending: Bool
        let writerHeld: Bool
        let retired: Bool
    }

    final class ReadLease: Sendable {
        private let gate: SurfaceTextureAccess
        private let finished = Mutex(false)

        fileprivate init(gate: SurfaceTextureAccess) { self.gate = gate }

        func finish() {
            let release = finished.withLock { value in
                guard !value else { return false }
                value = true
                return true
            }
            if release { gate.endRead() }
        }

        deinit { finish() }
    }

    final class WriteLease: Sendable {
        private let gate: SurfaceTextureAccess
        private let requestID: ObjectIdentifier
        private let finished = Mutex(false)

        fileprivate init(gate: SurfaceTextureAccess, requestID: ObjectIdentifier) {
            self.gate = gate
            self.requestID = requestID
        }

        func finish() {
            let release = finished.withLock { value in
                guard !value else { return false }
                value = true
                return true
            }
            if release { gate.endWrite(requestID: requestID) }
        }

        deinit { finish() }
    }

    private final class WriteRequest: Sendable {
        private let cancellation = Mutex(false)
        var isCancelled: Bool { cancellation.withLock { $0 } }
        func cancel() { cancellation.withLock { $0 = true } }
    }

    private struct Pending {
        let request: WriteRequest
        let continuation: CheckedContinuation<WriteLease?, Never>
    }

    private struct State {
        var readers = 0
        var activeWriter: WriteRequest?
        var pending: Pending?
        var retired = false
    }

    private enum Admission {
        case waiting
        case ready(WriteLease?)
    }

    private let state = Mutex(State())

    func snapshot() -> Snapshot {
        state.withLock {
            Snapshot(readerCount: $0.readers, writerPending: $0.pending != nil,
                     writerHeld: $0.activeWriter != nil, retired: $0.retired)
        }
    }

    func tryBeginRead() -> ReadLease? {
        state.withLock {
            guard !$0.retired, $0.activeWriter == nil, $0.pending == nil,
                  $0.readers < Int.max else { return nil }
            $0.readers += 1
            return ReadLease(gate: self)
        }
    }

    /// Production has one serial upload consumer per texture. A second writer is
    /// refused rather than adding another pixel-bearing task to a queue.
    func beginWrite() async -> WriteLease? {
        let request = WriteRequest()
        let lease = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                register(request, continuation: continuation)
            }
        } onCancel: {
            self.cancel(request)
        }
        // Cancellation after reservation must release the granted lease, rather
        // than allowing a cancelled consumer to retain the texture indefinitely.
        if Task.isCancelled {
            lease?.finish()
            return nil
        }
        return lease
    }

    /// Source retirement refuses admission and wakes a waiting upload. Existing
    /// GPU reads and an already-granted CPU lease retain their own lifetimes.
    func retireUploads() {
        let pending = state.withLock {
            $0.retired = true
            let pending = $0.pending
            $0.pending = nil
            return pending
        }
        pending?.continuation.resume(returning: nil)
    }

    private func register(_ request: WriteRequest, continuation: CheckedContinuation<WriteLease?, Never>) {
        let admission: Admission = state.withLock {
            guard !$0.retired, !request.isCancelled,
                  $0.activeWriter == nil, $0.pending == nil else { return .ready(nil) }
            if $0.readers > 0 {
                $0.pending = Pending(request: request, continuation: continuation)
                return .waiting
            }
            $0.activeWriter = request
            return .ready(WriteLease(gate: self, requestID: ObjectIdentifier(request)))
        }
        if case .ready(let lease) = admission { continuation.resume(returning: lease) }
    }

    private func cancel(_ request: WriteRequest) {
        // Release this lock before entering the gate: registration checks the
        // flag while holding the gate, so the reverse nested order is forbidden.
        request.cancel()
        let pending = state.withLock { value -> Pending? in
            guard value.pending?.request === request else { return nil }
            let pending = value.pending
            value.pending = nil
            return pending
        }
        pending?.continuation.resume(returning: nil)
        // Do not revoke an active writer here: it may already be copying pixels.
        // beginWrite's cancellation recheck or the caller's lease cleanup releases it.
    }

    private func endRead() {
        let handoff = state.withLock { value -> (Pending, WriteLease?)? in
            guard value.readers > 0 else { return nil }
            value.readers -= 1
            guard value.readers == 0, let pending = value.pending else { return nil }
            value.pending = nil
            guard !value.retired, !pending.request.isCancelled else { return (pending, nil) }
            // Reservation precedes resumption: a draw cannot steal the drained
            // texture while the upload task is being scheduled on its actor.
            value.activeWriter = pending.request
            return (pending, WriteLease(gate: self, requestID: ObjectIdentifier(pending.request)))
        }
        if let (pending, lease) = handoff { pending.continuation.resume(returning: lease) }
    }

    private func endWrite(requestID: ObjectIdentifier) {
        state.withLock {
            guard let request = $0.activeWriter, ObjectIdentifier(request) == requestID else { return }
            $0.activeWriter = nil
        }
    }
}
