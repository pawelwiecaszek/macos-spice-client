#if canImport(ImageIO)
import Foundation
import ImageIO

/// Fixed metadata for an already-rejected frame. No payload, image or raw type is retained.
/// JPEG boundary markers and source status are clues, not a validity verdict.
public struct JPEGFailureDetails: Sendable {
    public enum Status: Sendable {
        case unexpectedEOF, invalidData, unknownType, readingHeader, incomplete, complete, other
    }
    public let header: JPEGHeaderSummary
    public let hasStartMarker: Bool
    public let hasEndMarker: Bool
    public let sourceExists: Bool
    public let hasImage: Bool
    public let sourceIsJPEG: Bool
    public let sourceStatus: Status?
    public let imageStatus: Status?

    /// Reads source metadata only; does not attempt image creation or render a retry.
    public init(inspecting data: ArraySlice<UInt8>) {
        header = JPEGHeaderSummary(inspecting: data)
        hasStartMarker = data.prefix(2).elementsEqual([0xFF, 0xD8])
        hasEndMarker = data.suffix(2).elementsEqual([0xFF, 0xD9])
        guard let source = CGImageSourceCreateWithData(Data(data) as CFData, nil) else {
            sourceExists = false; hasImage = false; sourceIsJPEG = false
            sourceStatus = nil; imageStatus = nil
            return
        }
        sourceExists = true
        hasImage = CGImageSourceGetCount(source) > 0
        sourceIsJPEG = (CGImageSourceGetType(source) as String?) == "public.jpeg"
        sourceStatus = Self.status(CGImageSourceGetStatus(source))
        imageStatus = hasImage ? Self.status(CGImageSourceGetStatusAtIndex(source, 0)) : nil
    }

    private static func status(_ value: CGImageSourceStatus) -> Status {
        switch value {
        case .statusUnexpectedEOF: .unexpectedEOF
        case .statusInvalidData: .invalidData
        case .statusUnknownType: .unknownType
        case .statusReadingHeader: .readingHeader
        case .statusIncomplete: .incomplete
        case .statusComplete: .complete
        default: .other
        }
    }
}
#endif
