import SpiceCodecs

#if canImport(ImageIO)
extension DisplayChannel {
    /// Called only after rejection and only during explicit measurement capture.
    func recordJPEGFailureDetails(_ detail: JPEGFailureDetails, sized: Bool,
                                  measurements: GraphicsMeasurements, mark: GraphicsMeasurements.Mark) {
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
