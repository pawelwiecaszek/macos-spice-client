import Testing
@testable import SpiceCodecs

struct GLZWindowTests {
    private func reference(id: UInt64, distance: UInt8, head: UInt32 = 100) -> [UInt8] {
        Array(GLZWindowBenchmarkTests.literal(id: id, head: head).dropLast(4)) + [0x20, 0, distance]
    }

    @Test func arbitraryIDsAndReplacementPreserveReferencesUntilHeadAdvances() throws {
        var decoder = GLZDecoder()
        for id: UInt64 in [10, 3, 8, 10] {
            _ = try decoder.decode(GLZWindowBenchmarkTests.literal(id: id, head: 100)[...])
        }
        #expect(decoder.storedImageCount == 3)
        #expect(try decoder.decode(reference(id: 11, distance: 8, head: 2)[...])[0, 0] == 0xFF030201)
        #expect(decoder.storedImageCount == 2)
        #expect(throws: CodecError.self) { try decoder.decode(reference(id: 12, distance: 9)[...]) }
        #expect(decoder.storedImageCount == 2)
        decoder.reset()
        #expect(decoder.storedImageCount == 0)
        #expect(throws: CodecError.self) { try decoder.decode(reference(id: 11, distance: 1)[...]) }
    }

    @Test func budgetRemovesNumericallyOldestAndKeepsCurrentImage() throws {
        var decoder = GLZDecoder(maxWindowPixels: 2)
        for id: UInt64 in [10, 3, 8] {
            _ = try decoder.decode(GLZWindowBenchmarkTests.literal(id: id, head: 100)[...])
        }
        #expect(decoder.storedImageCount == 2)
        #expect(throws: CodecError.self) { try decoder.decode(reference(id: 11, distance: 8)[...]) }
        #expect(try decoder.decode(reference(id: 11, distance: 3)[...])[0, 0] == 0xFF030201)
        var currentOldest = GLZDecoder(maxWindowPixels: 1)
        _ = try currentOldest.decode(GLZWindowBenchmarkTests.literal(id: 10, head: 100)[...])
        _ = try currentOldest.decode(GLZWindowBenchmarkTests.literal(id: 3, head: 100)[...])
        // Preserve the existing safety-net behavior when the newest arrival has the smallest ID.
        #expect(currentOldest.storedImageCount == 2)
    }
}
