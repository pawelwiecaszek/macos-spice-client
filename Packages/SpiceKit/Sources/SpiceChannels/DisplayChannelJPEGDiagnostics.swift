import SpiceCodecs

#if canImport(ImageIO)
extension DisplayChannel {
    /// Called only after rejection and only during explicit measurement capture.
    func recordJPEGFailureDetails(_ detail: JPEGFailureDetails, sized: Bool,
                                  measurements: GraphicsMeasurements, mark: GraphicsMeasurements.Mark) {
        recordJPEGHeader(detail.header, measurements: measurements, mark: mark)
        measurements.increment(sized ? .mjpegFailureSized : .mjpegFailurePlain, using: mark)
        if !detail.hasStartMarker { measurements.increment(.mjpegFailureMissingStart, using: mark) }
        if !detail.hasEndMarker { measurements.increment(.mjpegFailureMissingEnd, using: mark) }
        guard detail.sourceExists else {
            measurements.increment(.mjpegFailureSourceUnavailable, using: mark)
            return
        }
        measurements.increment(detail.sourceIsJPEG ? .mjpegFailureSourceJPEG : .mjpegFailureSourceOther, using: mark)
        if !detail.hasImage { measurements.increment(.mjpegFailureNoImages, using: mark) }
        if let status = detail.sourceStatus { measurements.increment(Self.jpegStatusCounter(status, image: false), using: mark) }
        if let status = detail.imageStatus { measurements.increment(Self.jpegStatusCounter(status, image: true), using: mark) }
    }

    private func recordJPEGHeader(_ header: JPEGHeaderSummary, measurements: GraphicsMeasurements,
                                  mark: GraphicsMeasurements.Mark) {
        if header.malformedHeader { measurements.increment(.mjpegHeaderMalformed, using: mark) }
        if header.budgetReached { measurements.increment(.mjpegHeaderBudgetReached, using: mark) }
        // Absence categories are meaningful only after a complete header-prefix probe.
        if !header.malformedHeader, !header.budgetReached {
            if header.process == nil { measurements.increment(.mjpegHeaderNoFrame, using: mark) }
            if !header.hasScan { measurements.increment(.mjpegHeaderNoScan, using: mark) }
            if !header.hasQuantizationTable { measurements.increment(.mjpegHeaderNoQuantization, using: mark) }
            if !header.hasHuffmanTable { measurements.increment(.mjpegHeaderNoHuffman, using: mark) }
        }
        if let process = header.process {
            let kind: GraphicsMeasurements.Counter = switch process {
            case .baseline: .mjpegHeaderBaseline
            case .progressive: .mjpegHeaderProgressive
            case .other: .mjpegHeaderOtherProcess
            }
            measurements.increment(kind, using: mark)
        }
        if let precision = header.precision {
            measurements.increment(precision == 8 ? .mjpegHeaderPrecision8 : .mjpegHeaderOtherPrecision, using: mark)
        }
        if let components = header.components {
            measurements.increment(components == 1 ? .mjpegHeaderComponents1 : components == 3 ? .mjpegHeaderComponents3 : .mjpegHeaderOtherComponents, using: mark)
        }
        if let width = header.width, let height = header.height {
            let kind: GraphicsMeasurements.Counter
            if width == 0 || height == 0 { kind = .mjpegHeaderZeroDimension }
            else if width > CodecLimits.maxDimension || height > CodecLimits.maxDimension || width * height > CodecLimits.maxPixels {
                kind = .mjpegHeaderExceedsLimits
            } else { kind = .mjpegHeaderDimensionsWithinLimits }
            measurements.increment(kind, using: mark)
        }
    }

    private static func jpegStatusCounter(_ status: JPEGFailureDetails.Status, image: Bool) -> GraphicsMeasurements.Counter {
        switch (image, status) {
        case (false, .unexpectedEOF): .mjpegSourceUnexpectedEOF
        case (false, .invalidData): .mjpegSourceInvalidData
        case (false, .unknownType): .mjpegSourceUnknownType
        case (false, .readingHeader): .mjpegSourceReadingHeader
        case (false, .incomplete): .mjpegSourceIncomplete
        case (false, .complete): .mjpegSourceComplete
        case (false, .other): .mjpegSourceOther
        case (true, .unexpectedEOF): .mjpegImageUnexpectedEOF
        case (true, .invalidData): .mjpegImageInvalidData
        case (true, .unknownType): .mjpegImageUnknownType
        case (true, .readingHeader): .mjpegImageReadingHeader
        case (true, .incomplete): .mjpegImageIncomplete
        case (true, .complete): .mjpegImageComplete
        case (true, .other): .mjpegImageOther
        }
    }
}
#endif
