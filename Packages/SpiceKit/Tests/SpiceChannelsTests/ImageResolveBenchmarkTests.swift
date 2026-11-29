import Testing
import SpiceWire
@testable import SpiceChannels

/// Release-only comparisons are descriptive, never wall-time pass/fail thresholds.
/// Fixtures are parsed outside timing. Full-sequence cost includes fresh resolver
/// construction/destruction, image resolution and checksum accumulation.
@Suite("Image resolution benchmark", .serialized)
struct ImageResolveBenchmarkTests {
    @Test(arguments: ["glz.bin", "auto-glz.bin"])
    func realImageSequence(_ name: String) throws {
        var reader = ByteReader(try DisplayReplayTests.fixture(name))
        var images: [Image] = []
        while reader.remaining > 0 {
            let type = try reader.readU16(), size = try reader.readU32()
            let payload = Array(try reader.readBytes(Int(size)))
            if type == DisplayServerMessage.drawCopy.rawValue,
               let image = try DrawCopy(decoding: payload).source { images.append(image) }
        }
        #expect(!images.isEmpty)
        let iterations = 10
        var checksum: UInt64 = 0
        let elapsed = try ContinuousClock().measure {
            for _ in 0..<iterations {
                var resolver = ImageResolver(pixmapCacheBudget: DisplayChannel.pixmapCacheBudget)
                for image in images {
                    let pixels = try resolver.resolve(image, surface: { _ in nil })
                    checksum &+= UInt64(pixels.pixels.first ?? 0)
                }
            }
        }
        #expect(checksum > 0)
        print("Image resolve full-sequence baseline \(name): images=\(images.count * iterations) elapsed=\(elapsed) checksum=\(checksum)")
    }
}
