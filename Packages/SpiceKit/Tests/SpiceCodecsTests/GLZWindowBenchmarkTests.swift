import Testing
@testable import SpiceCodecs

/// Fixed tiny tiles isolate history-management cost; not a live-workload proxy.
@Suite("GLZ window benchmark", .serialized)
struct GLZWindowBenchmarkTests {
    static func literal(id: UInt64, head: UInt32) -> [UInt8] {
        var bytes: [UInt8] = []
        func be(_ value: UInt64, count: Int) {
            for shift in stride(from: (count - 1) * 8, through: 0, by: -8) {
                bytes.append(UInt8(truncatingIfNeeded: value >> shift))
            }
        }
        be(0x20205A4C, count: 4); be(0x10001, count: 4)
        bytes.append(0x18) // top-down RGB32
        be(1, count: 4); be(1, count: 4); be(4, count: 4)
        be(id, count: 8); be(UInt64(head), count: 4)
        bytes += [0, 1, 2, 3] // one BGR literal
        return bytes
    }

    @Test(arguments: [32, 512, 8192])
    func fixedTilesSlidingHistory(_ retained: Int) throws {
        let count = 30_000
        let frames = (0..<count).map { id in
            Self.literal(id: UInt64(id), head: UInt32(min(id, retained - 1)))
        }
        var decoder = GLZDecoder(maxWindowPixels: 32_768)
        var checksum: UInt64 = 0
        let elapsed = try ContinuousClock().measure {
            for frame in frames { checksum &+= UInt64(try decoder.decode(frame[...])[0, 0]) }
        }
        #expect(decoder.storedImageCount == retained)
        #expect(checksum == UInt64(count) * 0xFF030201)
        print("GLZ tiny tiles x\(count), history=\(retained): \(elapsed)")
    }
}
