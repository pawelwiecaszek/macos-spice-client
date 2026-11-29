import Testing
@testable import SpiceClient

@Suite(.timeLimit(.minutes(1)))
struct SurfaceTextureAccessTests {
    @Test @MainActor func sharedHeadReadersDrainBeforeWriterAndReservationBlocksNewReads() async throws {
        let gate = SurfaceTextureAccess()
        let first = try #require(gate.tryBeginRead())
        let second = try #require(gate.tryBeginRead())
        let task = Task { await gate.beginWrite() }
        await waitForPendingWriter(gate)
        #expect(gate.snapshot().readerCount == 2)
        #expect(gate.tryBeginRead() == nil)
        #expect(await gate.beginWrite() == nil)
        first.finish()
        #expect(gate.snapshot().readerCount == 1 && gate.snapshot().writerPending)
        second.finish()
        // The task has not resumed on this actor yet: the reservation already exists.
        #expect(gate.snapshot().writerHeld && !gate.snapshot().writerPending)
        #expect(gate.tryBeginRead() == nil)
        let writer = try #require(await task.value)
        writer.finish(); writer.finish()
        first.finish(); second.finish()
        #expect(gate.snapshot().readerCount == 0 && !gate.snapshot().writerHeld)
        let next = try #require(gate.tryBeginRead())
        next.finish()
    }

    @Test @MainActor func cancellationBeforeRegistrationDoesNotStrandAdmission() async throws {
        let gate = SurfaceTextureAccess()
        let task = Task { await gate.beginWrite() }
        task.cancel()
        #expect(await task.value == nil)
        #expect(!gate.snapshot().writerHeld && !gate.snapshot().writerPending)
        let read = try #require(gate.tryBeginRead())
        read.finish()
    }

    @Test @MainActor func cancellationDuringWaitRemovesOnlyThatWriter() async throws {
        let gate = SurfaceTextureAccess()
        let read = try #require(gate.tryBeginRead())
        let task = Task { await gate.beginWrite() }
        await waitForPendingWriter(gate)
        task.cancel(); task.cancel()
        #expect(await task.value == nil)
        #expect(gate.snapshot().readerCount == 1 && !gate.snapshot().writerPending)
        let another = try #require(gate.tryBeginRead())
        read.finish(); another.finish()
        let writer = try #require(await gate.beginWrite())
        writer.finish()
        #expect(!gate.snapshot().writerHeld)
    }

    @Test @MainActor func cancellationAtGrantCannotLeakOrRevokeAnOwnedLease() async throws {
        let gate = SurfaceTextureAccess()
        let read = try #require(gate.tryBeginRead())
        let task = Task { await gate.beginWrite() }
        await waitForPendingWriter(gate)
        read.finish()
        #expect(gate.snapshot().writerHeld)
        task.cancel()
        // Cancellation may race with beginWrite's return. If the lease has already
        // returned, its consumer still owns it and must release it explicitly.
        if let writer = await task.value {
            #expect(gate.snapshot().writerHeld)
            #expect(gate.tryBeginRead() == nil)
            writer.finish()
        }
        #expect(!gate.snapshot().writerHeld && !gate.snapshot().writerPending)
        let next = try #require(gate.tryBeginRead())
        next.finish()
    }

    @Test @MainActor func retirementWakesPendingWriterAndKeepsOldReaderLifetime() async throws {
        let old = SurfaceTextureAccess()
        let read = try #require(old.tryBeginRead())
        let pending = Task { await old.beginWrite() }
        await waitForPendingWriter(old)
        old.retireUploads(); old.retireUploads()
        #expect(await pending.value == nil)
        #expect(old.snapshot().retired && old.snapshot().readerCount == 1)
        #expect(old.tryBeginRead() == nil)
        #expect(await old.beginWrite() == nil)
        let replacement = SurfaceTextureAccess()
        let writer = try #require(await replacement.beginWrite())
        read.finish(); read.finish()
        #expect(old.snapshot().readerCount == 0)
        #expect(replacement.snapshot().writerHeld && replacement.snapshot().readerCount == 0)
        writer.finish()
    }

    @Test func retirementDoesNotRevokeAlreadyGrantedWriter() async throws {
        let gate = SurfaceTextureAccess()
        let writer = try #require(await gate.beginWrite())
        gate.retireUploads()
        #expect(gate.snapshot().writerHeld)
        #expect(gate.tryBeginRead() == nil)
        #expect(await gate.beginWrite() == nil)
        writer.finish(); writer.finish()
        #expect(!gate.snapshot().writerHeld && gate.snapshot().retired)
    }

    @Test func leaseDestructionReleasesOwnershipWithoutExplicitFinish() async throws {
        let gate = SurfaceTextureAccess()
        var read = gate.tryBeginRead()
        try #require(read != nil)
        withExtendedLifetime(read) { #expect(gate.snapshot().readerCount == 1) }
        read = nil
        #expect(gate.snapshot().readerCount == 0)
        var writer = await gate.beginWrite()
        try #require(writer != nil)
        withExtendedLifetime(writer) { #expect(gate.snapshot().writerHeld) }
        writer = nil
        #expect(!gate.snapshot().writerHeld)
    }

    @Test func cancellationRegistrationRaceHasNoAccumulatedWriterState() async {
        let gate = SurfaceTextureAccess()
        for _ in 0..<100 {
            let task = Task.detached { await gate.beginWrite() }
            task.cancel()
            let lease = await task.value
            lease?.finish()
            #expect(!gate.snapshot().writerHeld && !gate.snapshot().writerPending)
        }
    }

    @MainActor private func waitForPendingWriter(_ gate: SurfaceTextureAccess) async {
        for _ in 0..<10_000 {
            if gate.snapshot().writerPending { return }
            await Task.yield()
        }
        Issue.record("Writer did not register while the texture had an active reader")
    }
}
