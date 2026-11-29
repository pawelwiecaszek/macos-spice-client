/// Bounded, content-free JPEG header facts, not a JPEG validator or decoder.
/// ITU-T T.81 Annex B, Tables B.1/B.2: markers, segment lengths and SOF fields.
/// Stops at the first scan; entropy bytes, comments and application data are skipped.
public struct JPEGHeaderSummary: Sendable {
    public enum Process: Sendable, Equatable { case baseline, progressive, other }
    public private(set) var process: Process?
    public private(set) var width: Int?
    public private(set) var height: Int?
    public private(set) var precision: Int?
    public private(set) var components: Int?
    public private(set) var hasQuantizationTable = false
    public private(set) var hasHuffmanTable = false
    public private(set) var hasScan = false
    public private(set) var malformedHeader = false
    public private(set) var budgetReached = false

    public init(inspecting data: ArraySlice<UInt8>) {
        let limit = min(data.count, 65_536)
        func byte(_ offset: Int) -> UInt8 { data[data.startIndex + offset] }
        func word(_ offset: Int) -> Int { Int(byte(offset)) << 8 | Int(byte(offset + 1)) }
        guard data.count >= 2, byte(0) == 0xFF, byte(1) == 0xD8 else {
            malformedHeader = true; return
        }
        var offset = 2
        while offset < limit {
            guard byte(offset) == 0xFF else { malformedHeader = true; return }
            while offset < limit, byte(offset) == 0xFF { offset += 1 }
            guard offset < limit else { break }
            let marker = byte(offset); offset += 1
            if marker == 0xD9 { return }
            if marker == 0x01 { continue } // TEM has no segment length.
            guard marker != 0, marker != 0xD8, !(0xD0...0xD7).contains(marker) else {
                malformedHeader = true; return
            }
            guard offset <= limit - 2 else { break }
            let length = word(offset)
            guard length >= 2, length <= data.count - offset else { malformedHeader = true; return }
            guard length <= limit - offset else {
                budgetReached = data.count > limit; malformedHeader = !budgetReached; return
            }
            if marker == 0xDA { hasScan = true; return }
            if marker == 0xDB { hasQuantizationTable = true }
            if marker == 0xC4 { hasHuffmanTable = true }
            if (0xC0...0xCF).contains(marker), marker != 0xC4, marker != 0xC8, marker != 0xCC {
                guard process == nil, length >= 8 else { malformedHeader = true; return }
                let componentCount = Int(byte(offset + 7))
                guard length == 8 + 3 * componentCount else { malformedHeader = true; return }
                process = marker == 0xC0 ? .baseline : marker == 0xC2 ? .progressive : .other
                precision = Int(byte(offset + 2)); height = word(offset + 3); width = word(offset + 5)
                components = componentCount
            }
            offset += length
        }
        budgetReached = data.count > limit
        malformedHeader = !budgetReached
    }
}
