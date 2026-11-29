import AppKit
import Metal
import Testing
import SpiceKit
@testable import SpiceClient

@MainActor
struct MonitorRendererTests {
    @Test func fullSurfaceAndCropUseTheirOwnAspectRatio() throws {
        let renderer = try MetalRenderer()
        renderer.createSurface(width: 2000, height: 1000)
        #expect(renderer.presentationSize == CGSize(width: 2000, height: 1000))
        #expect(renderer.surfaceFrame(in: CGSize(width: 1000, height: 1000)) ==
                CGRect(x: 0, y: 250, width: 1000, height: 500))
        renderer.sourceRect = CGRect(x: 1000, y: 0, width: 1000, height: 1000)
        #expect(renderer.presentationSize == CGSize(width: 1000, height: 1000))
        #expect(renderer.surfaceFrame(in: CGSize(width: 1000, height: 1000)) ==
                CGRect(x: 0, y: 0, width: 1000, height: 1000))
        #expect(renderer.surfaceSize.width == 2000 && renderer.surfaceSize.height == 1000)
    }

    @Test func partialCropIsClampedAndInvalidCropsPresentBlank() throws {
        let renderer = try MetalRenderer()
        renderer.createSurface(width: 200, height: 100)
        renderer.sourceRect = CGRect(x: -50, y: 25, width: 100, height: 200)
        #expect(renderer.resolvedSourceRect == CGRect(x: 0, y: 25, width: 50, height: 75))
        for rect in [CGRect.zero, CGRect(x: 200, y: 0, width: 10, height: 10),
                     CGRect(x: 0, y: 0, width: -1, height: 10),
                     CGRect(x: CGFloat.nan, y: 0, width: 10, height: 10),
                     CGRect(x: 0, y: 0, width: CGFloat.infinity, height: 10)] {
            renderer.sourceRect = rect
            #expect(renderer.resolvedSourceRect == nil)
            #expect(renderer.presentationSize == .zero)
            #expect(renderer.surfaceFrame(in: CGSize(width: 500, height: 500)) == .zero)
        }
        renderer.sourceRect = nil
        #expect(renderer.resolvedSourceRect == CGRect(x: 0, y: 0, width: 200, height: 100))
        #expect(renderer.surfaceFrame(in: CGSize(width: CGFloat.nan, height: 500)) == .zero)
    }

    @Test func headsAdoptOneUploadTextureAndPreserveTheirCrop() throws {
        let owner = try MetalRenderer(), head = try MetalRenderer()
        owner.createSurface(width: 200, height: 100)
        head.sourceRect = CGRect(x: 100, y: 0, width: 100, height: 100)
        head.adoptSurface(from: owner)
        #expect(head.surfaceTexture === owner.surfaceTexture)
        #expect(head.surfaceSize.width == 200 && head.presentationSize.width == 100)
        let previous = try #require(head.surfaceTexture)
        owner.createSurface(width: 400, height: 100)
        head.adoptSurface(from: owner)
        #expect(head.surfaceTexture === owner.surfaceTexture)
        #expect(head.surfaceTexture !== previous)
        #expect(head.sourceRect == CGRect(x: 100, y: 0, width: 100, height: 100))
        owner.destroySurface()
        head.adoptSurface(from: owner)
        #expect(head.surfaceTexture == nil && head.presentationSize == .zero)
    }

    @Test func sharedHeadsCountOnlyTheOwnersAcceptedUpload() async throws {
        let measurements = GraphicsMeasurements()
        let owner = try MetalRenderer(measurements: measurements), head = try MetalRenderer()
        owner.createSurface(width: 2, height: 2)
        measurements.start()
        let mark = measurements.begin()
        await owner.apply(SurfaceUpdate(surfaceID: 0, rect: Rect(x: 0, y: 0, width: 2, height: 2),
                                  pixels: [UInt32](repeating: 0xFF123456, count: 4), measurement: mark))
        head.adoptSurface(from: owner)
        #expect(head.measurements === measurements)
        #expect(head.surfaceTexture === owner.surfaceTexture)
        #expect(measurements.snapshot().counters[.uploadCount] == 1)
        #expect(measurements.snapshot().counters[.uploadBytes] == 16)
        #expect(measurements.snapshot().timings[.handoff]?.count == 1)
        await owner.apply(SurfaceUpdate(surfaceID: 0, rect: Rect(x: 0, y: 0, width: 2, height: 3),
                                  pixels: [UInt32](repeating: 0, count: 6), measurement: mark))
        #expect(measurements.snapshot().counters[.uploadCount] == 1)
        measurements.stop()
        await owner.apply(SurfaceUpdate(surfaceID: 0, rect: Rect(x: 0, y: 0, width: 2, height: 2),
                                  pixels: [UInt32](repeating: 0, count: 4), measurement: mark))
        #expect(measurements.snapshot().counters[.uploadCount] == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func borrowedHeadSharesOwnershipWithoutRetiringTheOwnersTexture() async throws {
        let owner = try MetalRenderer(), head = try MetalRenderer()
        owner.createSurface(width: 2, height: 2)
        head.adoptSurface(from: owner)
        let access = try #require(owner.surfaceAccess)
        #expect(head.surfaceAccess === access)
        let read = try #require(head.surfaceAccess?.tryBeginRead())
        defer { read.finish(); owner.destroySurface() }
        head.destroySurface()
        #expect(!access.snapshot().retired && access.snapshot().readerCount == 1)
        read.finish()
        await owner.apply(update(0xFF123456))
        let texture = try #require(owner.surfaceTexture)
        #expect(pixel(in: texture) == 0xFF123456)
        #expect(access.snapshot().readerCount == 0 && !access.snapshot().writerHeld)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func sourceRetirementWakesPendingUploadsWithoutWritingStalePixels(recreate: Bool) async throws {
        let measurements = GraphicsMeasurements()
        let owner = try MetalRenderer(measurements: measurements)
        owner.createSurface(width: 2, height: 2)
        measurements.start()
        await owner.apply(update(0xFFFF0000))
        let oldTexture = try #require(owner.surfaceTexture)
        let oldAccess = try #require(owner.surfaceAccess)
        let read = try #require(oldAccess.tryBeginRead())
        let pending = Task { await owner.apply(update(0xFF00FF00)) }
        defer { pending.cancel(); oldAccess.retireUploads(); read.finish(); owner.destroySurface() }
        try #require(await waitsForUpload(oldAccess))
        #expect(pixel(in: oldTexture) == 0xFFFF0000)
        if recreate { owner.createSurface(width: 2, height: 2) }
        else { owner.destroySurface() }
        await pending.value
        #expect(oldAccess.snapshot().retired && oldAccess.snapshot().readerCount == 1)
        #expect(!oldAccess.snapshot().writerPending && !oldAccess.snapshot().writerHeld)
        #expect(pixel(in: oldTexture) == 0xFFFF0000)
        #expect(measurements.snapshot().counters[.uploadCount] == 1)
        if recreate {
            let newAccess = try #require(owner.surfaceAccess)
            #expect(newAccess !== oldAccess && !newAccess.snapshot().retired)
            await owner.apply(update(0xFF0000FF))
            let newTexture = try #require(owner.surfaceTexture)
            #expect(newTexture !== oldTexture && pixel(in: newTexture) == 0xFF0000FF)
            #expect(measurements.snapshot().counters[.uploadCount] == 2)
            read.finish()
            #expect(newAccess.snapshot().readerCount == 0 && !newAccess.snapshot().retired)
        } else {
            #expect(owner.surfaceAccess == nil && owner.surfaceTexture == nil)
        }
    }

    private func waitsForUpload(_ access: SurfaceTextureAccess) async -> Bool {
        for _ in 0..<10_000 {
            if access.snapshot().writerPending { return true }
            await Task.yield()
        }
        return false
    }

    private func update(_ color: UInt32) -> SurfaceUpdate {
        SurfaceUpdate(surfaceID: 0, rect: Rect(x: 0, y: 0, width: 2, height: 2),
                      pixels: [UInt32](repeating: color, count: 4))
    }

    private func pixel(in texture: any MTLTexture) -> UInt32 {
        var result: UInt32 = 0
        withUnsafeMutableBytes(of: &result) { bytes in
            if let base = bytes.baseAddress {
                texture.getBytes(base, bytesPerRow: 4, from: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0)
            }
        }
        return result
    }

}
