#if canImport(ImageIO) && canImport(CoreGraphics)
/// MJPEG stream state for JPEG frames that omit previously transmitted Huffman tables.
/// Only tables from a successfully decoded baseline frame in this instance are reused.
/// JPEG/JPEG_ALPHA still use the stateless `JPEGDecoder` path.
public struct MJPEGDecoder: Sendable {
    public static let maxHuffmanBytes = 16 * 1024
    public static let maxReconstructedBytes = 128 * 1024 * 1024
    private var huffman: [UInt8] = []
    public var cachedTableBytes: Int { huffman.count }
    public private(set) var lastUsedCachedHuffman = false

    public init() {}

    public mutating func reset() {
        huffman.removeAll()
        lastUsedCachedHuffman = false
    }

    public mutating func decode(_ data: ArraySlice<UInt8>) throws(CodecError) -> PixelBuffer {
        lastUsedCachedHuffman = false
        let header = JPEGHeaderSummary(inspecting: data)
        let eligible = header.process == .baseline && header.precision == 8
            && header.hasQuantizationTable && header.hasScan
            && !header.malformedHeader && !header.budgetReached
        do throws(CodecError) {
            if eligible, !header.hasHuffmanTable, !huffman.isEmpty {
                guard let size = Self.reconstructedSize(frameBytes: data.count, tableBytes: huffman.count) else {
                    throw CodecError.corrupt("mjpeg reconstructed frame budget")
                }
                var frame: [UInt8] = []
                frame.reserveCapacity(size)
                frame.append(contentsOf: data.prefix(2))
                frame.append(contentsOf: huffman)
                frame.append(contentsOf: data.dropFirst(2))
                let pixels = try JPEGDecoder.decode(frame[...])
                lastUsedCachedHuffman = true
                return pixels
            }
            let pixels = try JPEGDecoder.decode(data)
            // Commit state only after ImageIO has decoded the complete frame.
            // Ineligible/full-table-uninspectable frames revoke old assumptions.
            huffman = eligible && header.hasHuffmanTable ? Self.huffmanSegments(in: data) ?? [] : []
            return pixels
        } catch {
            reset()
            throw error
        }
    }

    /// Checked before allocating a reconstructed frame; exposed internally for bound tests.
    static func reconstructedSize(frameBytes: Int, tableBytes: Int) -> Int? {
        guard frameBytes >= 2, tableBytes > 0, tableBytes <= maxHuffmanBytes,
              frameBytes <= maxReconstructedBytes - tableBytes else { return nil }
        return frameBytes + tableBytes
    }

    /// ITU-T T.81 Annex B: length-delimited DHT segments before the first SOS.
    /// The probe above established the prefix shape; repeat bounds checks here so
    /// this extraction remains independently safe. Do not retain APP/COM/entropy data.
    private static func huffmanSegments(in data: ArraySlice<UInt8>) -> [UInt8]? {
        let limit = min(data.count, 65_536)
        func byte(_ offset: Int) -> UInt8 { data[data.startIndex + offset] }
        guard limit >= 2, byte(0) == 0xFF, byte(1) == 0xD8 else { return nil }
        var offset = 2
        var tables: [UInt8] = []
        while offset < limit {
            guard byte(offset) == 0xFF else { return nil }
            while offset < limit, byte(offset) == 0xFF { offset += 1 }
            guard offset < limit else { return nil }
            let marker = byte(offset); offset += 1
            if marker == 0x01 { continue }
            guard marker != 0, marker != 0xD8, marker != 0xD9,
                  !(0xD0...0xD7).contains(marker), offset <= limit - 2 else { return nil }
            let length = Int(byte(offset)) << 8 | Int(byte(offset + 1))
            guard length >= 2, length <= limit - offset else { return nil }
            if marker == 0xDA { return tables.isEmpty ? nil : tables }
            if marker == 0xC4 {
                guard length + 2 <= maxHuffmanBytes - tables.count else { return nil }
                tables += [0xFF, 0xC4]
                tables.append(contentsOf: data[(data.startIndex + offset)..<(data.startIndex + offset + length)])
            }
            offset += length
        }
        return nil
    }
}
#endif
