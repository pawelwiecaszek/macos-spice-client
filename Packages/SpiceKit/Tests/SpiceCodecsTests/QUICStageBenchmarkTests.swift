import Foundation
import Testing
@testable import SpiceCodecs

/// Developer benchmark only: clocks remain outside production codecs.
@Suite("QUIC stage benchmark", .serialized)
struct QUICStageBenchmarkTests {
    @Test(arguments: ["quic-rgb32-1x1", "quic-rgb32-column", "quic-rgb32-desktop", "quic-rgb32-noise"])
    func setupAndDecode(_ name: String) throws {
        let fixture = try #require(CodecFixture.all.first { $0.name == name })
        let payload = try fixture.payload()
        var words: [UInt32] = []
        for index in stride(from: 0, to: payload.count - 3, by: 4) {
            words.append(UInt32(payload[index]) | UInt32(payload[index + 1]) << 8
                         | UInt32(payload[index + 2]) << 16 | UInt32(payload[index + 3]) << 24)
        }
        let requested = Int(ProcessInfo.processInfo.environment["SPICE_QUIC_BENCH_ITERATIONS"] ?? "100") ?? 100
        let iterations = min(50_000, max(1, requested))
        var setup = Duration.zero, decode = Duration.zero
        var checksum: UInt64 = 0
        try words.withUnsafeBufferPointer { buffer in
            var reader = QUICDecoder.BitReader(words: buffer)
            for _ in 0..<5 { try reader.eat32() }
            for _ in 0..<iterations {
                let started = ContinuousClock.now
                let decoder = QUICDecoder.Decoder(kind: .rgb32, width: fixture.width, bits: reader)
                let ready = ContinuousClock.now
                let pixels = try decoder.run(height: fixture.height)
                let finished = ContinuousClock.now
                setup += started.duration(to: ready)
                decode += ready.duration(to: finished)
                checksum &+= UInt64(pixels.pixels.first ?? 0)
            }
        }
        #expect(checksum > 0)
        print("QUIC stages \(name) x\(iterations): setup=\(setup) decode=\(decode)")
    }
}
