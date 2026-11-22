#if canImport(ImageIO) && canImport(CoreGraphics)
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import SpiceCodecs

struct MJPEGDecoderTests {
    @Test func verifiedSameStreamTablesRecoverAbbreviatedPixelsAndSlices() throws {
        let full = try jpeg(phase: 0)
        let abbreviated = try withoutHuffman(full).frame
        let expected = try JPEGDecoder.decode(full[...])
        let native = try? JPEGDecoder.decode(abbreviated[...])
        print("Native ImageIO rejects DHT-stripped synthetic JPEG: \(native == nil)")
        var decoder = MJPEGDecoder()
        #expect(try decoder.decode(full[...]) == expected)
        #expect(decoder.cachedTableBytes > 0 && decoder.cachedTableBytes <= MJPEGDecoder.maxHuffmanBytes)
        let wrapped = [UInt8(5), 6] + abbreviated + [7, 8]
        #expect(try decoder.decode(wrapped[2..<(2 + abbreviated.count)]) == expected)
        #expect(decoder.lastUsedCachedHuffman)
        #expect(try decoder.decode(abbreviated[...]) == expected)
        #expect(decoder.lastUsedCachedHuffman)
        var other = MJPEGDecoder()
        expectUnprimed(&other, abbreviated, native: native)
        decoder.reset()
        #expect(decoder.cachedTableBytes == 0 && !decoder.lastUsedCachedHuffman)
        expectUnprimed(&decoder, abbreviated, native: native)
    }

    @Test func failuresClearStateAndFullTableFramesPrimeAgain() throws {
        let first = try jpeg(phase: 0), replacement = try jpeg(phase: 1)
        let abbreviated = try withoutHuffman(replacement).frame
        let native = try? JPEGDecoder.decode(abbreviated[...])
        var decoder = MJPEGDecoder()
        _ = try decoder.decode(first[...])
        #expect(throws: CodecError.self) { try decoder.decode([0xFF, 0xD8, 0xFF, 0xD9][...]) }
        #expect(decoder.cachedTableBytes == 0 && !decoder.lastUsedCachedHuffman)
        expectUnprimed(&decoder, abbreviated, native: native)
        let expected = try JPEGDecoder.decode(replacement[...])
        #expect(try decoder.decode(replacement[...]) == expected)
        #expect(!decoder.lastUsedCachedHuffman)
        #expect(try decoder.decode(abbreviated[...]) == expected)
        #expect(decoder.lastUsedCachedHuffman)
        // A complete replacement must also replace, rather than concatenate, cached state.
        let cached = decoder.cachedTableBytes
        _ = try decoder.decode(replacement[...])
        #expect(decoder.cachedTableBytes == cached && !decoder.lastUsedCachedHuffman)
    }

    @Test func successfulUninspectableAndOversizedTableFramesRevokeState() throws {
        let full = try jpeg(phase: 0)
        var decoder = MJPEGDecoder()
        _ = try decoder.decode(full[...])
        // A legal maximum-length COM moves the useful header past the 64KiB probe.
        let comment: [UInt8] = [0xFF, 0xFE, 0xFF, 0xFF] + [UInt8](repeating: 0, count: 65_533)
        let uninspectable = [UInt8(0xFF), 0xD8] + comment + full.dropFirst(2)
        #expect(JPEGHeaderSummary(inspecting: uninspectable[...]).budgetReached)
        _ = try decoder.decode(uninspectable[...])
        #expect(decoder.cachedTableBytes == 0 && !decoder.lastUsedCachedHuffman)
        let tables = try withoutHuffman(full).tables
        let repetitions = MJPEGDecoder.maxHuffmanBytes / tables.count + 1
        var oversized: [UInt8] = [0xFF, 0xD8]
        for _ in 0..<repetitions { oversized += tables }
        oversized += full.dropFirst(2)
        _ = try decoder.decode(full[...])
        _ = try decoder.decode(oversized[...])
        #expect(decoder.cachedTableBytes == 0 && !decoder.lastUsedCachedHuffman)
    }

    @Test func reconstructionBoundsDoNotOverflowOrAllocate() {
        #expect(MJPEGDecoder.reconstructedSize(frameBytes: 2, tableBytes: 1) == 3)
        #expect(MJPEGDecoder.reconstructedSize(frameBytes: MJPEGDecoder.maxReconstructedBytes - 1, tableBytes: 1) == MJPEGDecoder.maxReconstructedBytes)
        for pair in [(Int.max, 1), (Int.min, 1), (1, 1), (2, 0), (2, -1),
                     (2, MJPEGDecoder.maxHuffmanBytes + 1), (MJPEGDecoder.maxReconstructedBytes, 1)] {
            #expect(MJPEGDecoder.reconstructedSize(frameBytes: pair.0, tableBytes: pair.1) == nil)
        }
    }

    private func expectUnprimed(_ decoder: inout MJPEGDecoder, _ abbreviated: [UInt8], native: PixelBuffer?) {
        if let native { #expect((try? decoder.decode(abbreviated[...])) == native) }
        else { #expect(throws: CodecError.self) { try decoder.decode(abbreviated[...]) } }
        #expect(decoder.cachedTableBytes == 0 && !decoder.lastUsedCachedHuffman)
    }

    private func jpeg(phase: Int) throws -> [UInt8] {
        let width = 32, height = 19
        var bytes: [UInt8] = []
        for y in 0..<height {
            for x in 0..<width {
                bytes += [UInt8((x * 7 + phase * 51) % 256), UInt8((y * 11 + phase * 37) % 256), UInt8((x * y + phase * 91) % 256), 255]
            }
        }
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        let image = try #require(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: .init(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        let output = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8,
            kCGImagePropertyJFIFDictionary: [kCGImagePropertyJFIFIsProgressive: false]] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        let result = Array(output as Data)
        #expect(JPEGHeaderSummary(inspecting: result[...]).process == .baseline)
        return result
    }

    private func withoutHuffman(_ full: [UInt8]) throws -> (frame: [UInt8], tables: [UInt8]) {
        var output = Array(full.prefix(2)), tables: [UInt8] = []
        var offset = 2
        while offset + 3 < full.count {
            #expect(full[offset] == 0xFF)
            let marker = full[offset + 1]
            if marker == 0xDA {
                output += full[offset...]
                #expect(!tables.isEmpty)
                return (output, tables)
            }
            let length = Int(full[offset + 2]) << 8 | Int(full[offset + 3])
            guard length >= 2, length <= full.count - offset - 2 else { throw CodecError.truncated }
            let segment = full[offset..<(offset + 2 + length)]
            if marker == 0xC4 { tables += segment } else { output += segment }
            offset += 2 + length
        }
        throw CodecError.truncated
    }
}
#endif
