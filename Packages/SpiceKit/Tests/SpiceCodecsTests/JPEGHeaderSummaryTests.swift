import Testing
@testable import SpiceCodecs

struct JPEGHeaderSummaryTests {
    private func frame(marker: UInt8 = 0xC0, width: UInt16 = 32, height: UInt16 = 638) -> [UInt8] {
        [0xFF,0xD8, 0xFF,0xDB,0,3,0, 0xFF,0xC4,0,3,0,
         0xFF,marker,0,17,8, UInt8(height >> 8),UInt8(truncatingIfNeeded:height),
         UInt8(width >> 8),UInt8(truncatingIfNeeded:width),3,
         1,0x11,0,2,0x11,0,3,0x11,0,
         0xFF,0xDA,0,12,3,1,0,2,0,3,0,0,63,0, 42,0xFF,0,0xFF,0xD9]
    }

    @Test func readsOnlyHeaderFactsAndRespectsSliceOffsets() {
        let bytes = [UInt8(42)] + frame() + [43]
        let summary = JPEGHeaderSummary(inspecting: bytes[1..<(bytes.count - 1)])
        #expect(summary.process == .baseline)
        #expect(summary.width == 32 && summary.height == 638)
        #expect(summary.precision == 8 && summary.components == 3)
        #expect(summary.hasQuantizationTable && summary.hasHuffmanTable && summary.hasScan)
        #expect(!summary.malformedHeader && !summary.budgetReached)
        #expect(JPEGHeaderSummary(inspecting: frame(marker: 0xC2)[...]).process == .progressive)
        #expect(JPEGHeaderSummary(inspecting: frame(marker: 0xC9)[...]).process == .other)
        #expect(JPEGHeaderSummary(inspecting: frame(height: 0)[...]).height == 0)
    }

    @Test func distinguishesTablesOnlyAndBoundsBadLengthsAndFillBytes() {
        let tablesOnly: [UInt8] = [0xFF,0xD8,0xFF,0xDB,0,3,0,0xFF,0xD9]
        let summary = JPEGHeaderSummary(inspecting: tablesOnly[...])
        #expect(summary.process == nil && !summary.hasScan && summary.hasQuantizationTable)
        #expect(!summary.malformedHeader)
        for bad: [UInt8] in [[], [0xFF], [0xFF,0xD8], [0xFF,0xD8,0xFF,0xDB,0,1],
                            [0xFF,0xD8,0xFF,0xDB,0,20,0], [0xFF,0xD8,0xFF,0]] {
            #expect(JPEGHeaderSummary(inspecting: bad[...]).malformedHeader)
        }
        let fill = [UInt8(0xFF),0xD8] + [UInt8](repeating: 0xFF, count: 70_000)
        let bounded = JPEGHeaderSummary(inspecting: fill[...])
        #expect(bounded.budgetReached && !bounded.malformedHeader)
        let oversizedAPP: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0, 0xFF, 0xFF]
            + [UInt8](repeating: 0, count: 65_533) + [0xFF, 0xD9]
        let skipped = JPEGHeaderSummary(inspecting: oversizedAPP[...])
        #expect(skipped.budgetReached && !skipped.malformedHeader && skipped.process == nil)
        let bytes = frame()
        for count in 0..<33 {
            _ = JPEGHeaderSummary(inspecting: bytes.prefix(count))
        }
    }
}
