import Testing
@testable import SpiceWire

/// spice-common/spice.proto StreamDataHeader, stream_data and stream_data_sized.
/// Current protocol has no legacy spice1 pad_size word.
struct StreamDataLayoutTests {
    @Test func ordinaryPayloadBeginsImmediatelyAfterItsLength() throws {
        let bytes: [UInt8] = [7,0,0,0, 99,0,0,0, 4,0,0,0, 0xFF,0xD8,0xFF,0xD9]
        let parsed = try StreamData(decoding: bytes, sized: false)
        #expect(parsed.streamID == 7 && parsed.multimediaTime == 99)
        #expect(parsed.resize == nil)
        #expect(Array(parsed.data) == [0xFF,0xD8,0xFF,0xD9])
        #expect(throws: WireError.self) { try StreamData(decoding: Array(bytes.dropLast()), sized: false) }
    }

    @Test func sizedLengthFollowsDimensionsAndDestination() throws {
        let bytes: [UInt8] = [7,0,0,0, 99,0,0,0, 32,0,0,0, 2,0,0,0,
                             1,0,0,0, 2,0,0,0, 3,0,0,0, 34,0,0,0,
                             4,0,0,0, 0xFF,0xD8,0xFF,0xD9]
        let parsed = try StreamData(decoding: bytes, sized: true)
        #expect(parsed.resize?.width == 32 && parsed.resize?.height == 2)
        #expect(parsed.resize?.destination == Rect(x: 2, y: 1, width: 32, height: 2))
        #expect(Array(parsed.data) == [0xFF,0xD8,0xFF,0xD9])
        #expect(throws: WireError.self) { try StreamData(decoding: Array(bytes.dropLast()), sized: true) }
    }
}
