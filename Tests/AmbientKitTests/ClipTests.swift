import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// The clip writer (VX-1035, X1): the plan's arithmetic, a movie written and read back (its size, its
// frames, its colours and its hard pixel edges), cancelling, the naming rule, and a real Director
// through the frame closure. Every file goes under the system's temporary directory and is removed.

/// A scratch folder under the temporary directory, removed by `done()`.
private struct Scratch {
    let url: URL
    init() throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("ClipTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    func done() { try? FileManager.default.removeItem(at: url) }
    var contents: [String] { (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? [] }
}

/// A tiny synthetic scene, 40 × 24: four static colour bands 10 pixels wide over rows 0–15; below, a
/// 4 × 4 white square sliding a pixel a frame on black (so the encoder has motion to code).
private final class Bands {
    static let size = PixelSize(width: 40, height: 24)
    static let colours: [UInt32] = [0xFFC8_2828, 0xFF28_B43C, 0xFF28_3CC8, 0xFFE6_E6D2]
    let buffer = UnsafeMutableBufferPointer<UInt32>.allocate(capacity: Bands.size.count)
    deinit { buffer.deallocate() }

    func frame(_ i: Int) -> UnsafeBufferPointer<UInt32> {
        let w = Bands.size.width
        for y in 0..<Bands.size.height {
            for x in 0..<w {
                let square = x >= i % 36 && x < i % 36 + 4 && y >= 18 && y < 22
                buffer[y * w + x] = y < 16 ? Bands.colours[x / 10] : (square ? 0xFFFF_FFFF : 0xFF00_0000)
            }
        }
        return UnsafeBufferPointer(buffer)
    }
}

/// A movie read back: its size, its decoded frame count, its duration and one decoded frame — as the
/// colours a player shows (BGRA) and as the stream's own luma plane (Y′, untouched by any conversion).
private struct Decoded {
    var size: CGSize
    var frames = 0
    var duration: Double
    var nominalFPS: Float
    var width = 0, height = 0
    var pixels: [UInt32] = []   // the kept frame, 0xAARRGGBB words (BGRA in memory)
    var lumaPlane: [UInt8] = [] // the kept frame's Y′ plane, video range (16…235)

    func at(_ x: Int, _ y: Int) -> UInt32 { pixels[y * width + x] }
    func y(_ x: Int, _ y: Int) -> Double { Double(lumaPlane[y * width + x]) }

    static func read(_ url: URL, keeping keep: Int) async throws -> Decoded {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        var d = Decoded(size: try await track.load(.naturalSize),
                        duration: try await asset.load(.duration).seconds,
                        nominalFPS: try await track.load(.nominalFrameRate))
        // Pass 1, BGRA: count the frames and keep one as colours.
        try pass(asset, track, format: kCVPixelFormatType_32BGRA) { index, image in
            d.frames += 1
            guard index == keep else { return }
            d.width = CVPixelBufferGetWidth(image); d.height = CVPixelBufferGetHeight(image)
            let bpr = CVPixelBufferGetBytesPerRow(image)
            guard let base = CVPixelBufferGetBaseAddress(image) else { return }
            d.pixels = (0..<d.height).flatMap { y in
                Array(UnsafeBufferPointer(start: (base + y * bpr).assumingMemoryBound(to: UInt32.self), count: d.width))
            }
        }
        // Pass 2, the stream's own 4:2:0: keep the same frame's luma plane.
        try pass(asset, track, format: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) { index, image in
            guard index == keep, let base = CVPixelBufferGetBaseAddressOfPlane(image, 0) else { return }
            let bpr = CVPixelBufferGetBytesPerRowOfPlane(image, 0)
            d.lumaPlane = (0..<d.height).flatMap { y in
                Array(UnsafeBufferPointer(start: (base + y * bpr).assumingMemoryBound(to: UInt8.self), count: d.width))
            }
        }
        return d
    }

    private static func pass(_ asset: AVAsset, _ track: AVAssetTrack, format: OSType,
                             _ each: (Int, CVPixelBuffer) -> Void) throws {
        let reader = try AVAssetReader(asset: asset)
        let out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: format])
        reader.add(out)
        #expect(reader.startReading())
        var index = 0
        while let sample = out.copyNextSampleBuffer() {
            guard let image = CMSampleBufferGetImageBuffer(sample) else { continue }
            CVPixelBufferLockBaseAddress(image, .readOnly)
            each(index, image)
            CVPixelBufferUnlockBaseAddress(image, .readOnly)
            index += 1
        }
        #expect(reader.status == .completed)
    }
}

/// The largest per-channel difference between two `0x..RRGGBB` colours.
private func distance(_ a: UInt32, _ b: UInt32) -> Int {
    [16, 8, 0].map { abs(Int((a >> $0) & 0xFF) - Int((b >> $0) & 0xFF)) }.max()!
}

/// The Y′ a colour codes to: Rec. 709 luma in video range (16…235). H.264 keeps luma for EVERY pixel;
/// its colour (4:2:0) is kept once per 2 × 2 and a decoder smooths it back, so a hard edge is proved on
/// the luma plane: a blended in-between column, as a smoothing upscale leaves, would sit halfway
/// between the two sides' Y′.
private func luma(_ p: UInt32) -> Double {
    16 + 219 / 255 * (0.2126 * Double((p >> 16) & 0xFF) + 0.7152 * Double((p >> 8) & 0xFF) + 0.0722 * Double(p & 0xFF))
}

/// What H.264's loss may cost a flat colour inside a block, and a pixel's luma at an edge.
private let tolerance = 24
private let lumaTolerance = 6.0

/// One pixel each side of an edge: the luma is each side's own (no in-between column), and two pixels
/// out — past the 2 × 2 colour sample the edge sits on — the whole colour is each side's.
private func expectHardEdge(_ d: Decoded, x: Int, y: Int, left: UInt32, right: UInt32,
                            sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(abs(d.y(x - 1, y) - luma(left)) <= lumaTolerance, "luma left of x=\(x)", sourceLocation: sourceLocation)
    #expect(abs(d.y(x, y) - luma(right)) <= lumaTolerance, "luma right of x=\(x)", sourceLocation: sourceLocation)
    #expect(distance(d.at(x - 3, y), left) <= tolerance, "colour left of x=\(x)", sourceLocation: sourceLocation)
    #expect(distance(d.at(x + 2, y), right) <= tolerance, "colour right of x=\(x)", sourceLocation: sourceLocation)
}

@Suite(.serialized) struct ClipTests {
    // MARK: The plan's arithmetic

    @Test func theProsSceneAtEachTarget() {
        let pro = PixelSize(width: 576, height: 373)
        let hd = ClipPlan(sceneSize: pro)
        #expect(hd.multiple == 2)                       // ×3 would be 1119 tall, over 1080
        #expect(hd.pictureSize == PixelSize(width: 1152, height: 746))
        #expect(hd.movieSize == PixelSize(width: 1152, height: 746))
        #expect(hd.pictureX == 0 && hd.pictureY == 0)
        #expect(hd.fps == 30 && hd.frameCount == 450 && hd.seconds == 15 && hd.speed == 1)
        #expect(hd.bitsPerSecond == 8_000_000)          // the floor
        #expect(hd.adjustments.isEmpty)

        let uhd = ClipPlan(sceneSize: pro, target: .uhd2160, fps: 60)
        #expect(uhd.multiple == 5)
        #expect(uhd.pictureSize == PixelSize(width: 2880, height: 1865))
        #expect(uhd.movieSize == PixelSize(width: 2880, height: 1866))   // padded to even, one black row
        #expect(uhd.pictureY == 0)
        #expect(uhd.bitsPerSecond == 48_500_000)
        #expect(ClipPlan(sceneSize: pro, target: .uhd2160).bitsPerSecond == 32_000_000)

        let times3 = ClipPlan(sceneSize: pro, target: .sourceTimes(3))
        #expect(times3.movieSize == PixelSize(width: 1728, height: 1120))

        let filled = ClipPlan(sceneSize: pro, fillsBox: true)
        #expect(filled.movieSize == PixelSize(width: 1920, height: 1080))
        #expect(filled.pictureX == 384 && filled.pictureY == 166)          // centred, on even pixels
        #expect(filled.bitsPerSecond == 12_500_000)
    }

    @Test func theAirsAndALargerScene() {
        let air = PixelSize(width: 490, height: 319)
        let a = ClipPlan(sceneSize: air)
        #expect(a.multiple == 3 && a.movieSize == PixelSize(width: 1470, height: 958))
        let a4 = ClipPlan(sceneSize: air, target: .uhd2160)
        #expect(a4.multiple == 6 && a4.movieSize == PixelSize(width: 2940, height: 1914))

        let big = PixelSize(width: 864, height: 559)
        let b = ClipPlan(sceneSize: big)
        #expect(b.multiple == 1 && b.movieSize == PixelSize(width: 864, height: 560))
        let b4 = ClipPlan(sceneSize: big, target: .uhd2160)
        #expect(b4.multiple == 3 && b4.movieSize == PixelSize(width: 2592, height: 1678))

        for plan in [a, a4, b, b4] {
            #expect(plan.movieSize.width % 2 == 0 && plan.movieSize.height % 2 == 0)
            #expect(plan.pictureX % 2 == 0 && plan.pictureY % 2 == 0)
            #expect(ClipPlan.fits(width: plan.movieSize.width, height: plan.movieSize.height))
        }
    }

    @Test func framesAndTheSimulatedSecondsAFrame() {
        let s = PixelSize(width: 576, height: 373)
        let p = ClipPlan(sceneSize: s, fps: 60, seconds: 2.5, speed: 8)
        #expect(p.frameCount == 150)
        #expect(p.realSecondsPerFrame == 1.0 / 60)
        #expect(p.simulatedSecondsPerFrame == 8.0 / 60)
        #expect(abs(p.simulatedSeconds - 20) < 1e-9)
        #expect(ClipPlan(sceneSize: s, seconds: 1.01).frameCount == 30)
    }

    @Test func sillyInputIsClampedAndSaid() {
        let s = PixelSize(width: 576, height: 373)
        func check(_ p: ClipPlan, seconds: Double? = nil, speed: Double? = nil, fps: Int? = nil) {
            if let seconds { #expect(p.seconds == seconds) }
            if let speed { #expect(p.speed == speed) }
            if let fps { #expect(p.fps == fps) }
            #expect(!p.adjustments.isEmpty)
        }
        check(ClipPlan(sceneSize: s, seconds: 0), seconds: 1)
        check(ClipPlan(sceneSize: s, seconds: -5), seconds: 1)
        check(ClipPlan(sceneSize: s, seconds: .nan), seconds: 1)
        check(ClipPlan(sceneSize: s, seconds: .infinity), seconds: 3600)
        check(ClipPlan(sceneSize: s, seconds: 7200), seconds: 3600)
        check(ClipPlan(sceneSize: s, speed: 0), speed: 1)
        check(ClipPlan(sceneSize: s, speed: -3), speed: 1)
        check(ClipPlan(sceneSize: s, speed: .nan), speed: 1)
        check(ClipPlan(sceneSize: s, speed: 0.1), speed: 0.25)
        check(ClipPlan(sceneSize: s, speed: 100), speed: 32)
        check(ClipPlan(sceneSize: s, fps: 24), fps: 30)
        check(ClipPlan(sceneSize: s, fps: 0), fps: 30)
        check(ClipPlan(sceneSize: s, fps: 120), fps: 60)
        #expect(ClipPlan(sceneSize: s, seconds: 3600, speed: 32).frameCount == 108_000)

        let huge = ClipPlan(sceneSize: s, target: .sourceTimes(20))
        #expect(huge.multiple == 6 && huge.target == .sourceTimes(6))   // ×7 is over H.264's frame
        #expect(huge.movieSize == PixelSize(width: 3456, height: 2238))
        #expect(!huge.adjustments.isEmpty)
        let zero = ClipPlan(sceneSize: s, target: .sourceTimes(0))
        #expect(zero.multiple == 1 && !zero.adjustments.isEmpty)
        let tiny = ClipPlan(sceneSize: s, target: .box(width: 100, height: 100))
        #expect(tiny.multiple == 1 && !tiny.adjustments.isEmpty)
        let vast = ClipPlan(sceneSize: s, target: .box(width: 8000, height: 8000))
        #expect(vast.target == .uhd2160 && vast.multiple == 5)
        let empty = ClipPlan(sceneSize: s, target: .box(width: 0, height: -1))
        #expect(empty.target == .hd1080 && empty.multiple == 2)
        let notABox = ClipPlan(sceneSize: s, target: .sourceTimes(2), fillsBox: true)
        #expect(!notABox.fillsBox && !notABox.adjustments.isEmpty)
    }

    // MARK: A movie, read back

    /// Renders a one-second clip of `Bands` and reads it back: size, frames, duration, colours, edges.
    private func renderAndRead(_ plan: ClipPlan) async throws -> (Decoded, Scratch) {
        let scratch = try Scratch()
        let url = scratch.url.appendingPathComponent("bands.mp4")
        let source = Bands()
        var heard: [ClipRenderer.Progress] = []
        let written = try ClipRenderer.render(plan: plan, to: url, frames: { source.frame($0) },
                                              progress: { heard.append($0); return .keepGoing })
        #expect(written == url)
        #expect(scratch.contents == ["bands.mp4"])            // no partial file left beside it
        #expect(heard.first == ClipRenderer.Progress(framesDone: 0, framesTotal: plan.frameCount))
        #expect(heard.last == ClipRenderer.Progress(framesDone: plan.frameCount, framesTotal: plan.frameCount))
        #expect(heard.count == plan.frameCount + 1)
        let decoded = try await Decoded.read(url, keeping: plan.frameCount / 2)
        #expect(Int(decoded.size.width) == plan.movieSize.width && Int(decoded.size.height) == plan.movieSize.height)
        #expect(decoded.width == plan.movieSize.width && decoded.height == plan.movieSize.height)
        #expect(decoded.frames == plan.frameCount)
        #expect(abs(decoded.duration - plan.seconds) < 0.5 / Double(plan.fps))
        #expect(abs(Double(decoded.nominalFPS) - Double(plan.fps)) < 0.5)
        return (decoded, scratch)
    }

    @Test func aOneSecondClipIsAPlayableMovieWithCrispBlocks() async throws {
        let plan = ClipPlan(sceneSize: Bands.size, target: .sourceTimes(8), fps: 30, seconds: 1)
        #expect(plan.movieSize == PixelSize(width: 320, height: 192))
        let (d, scratch) = try await renderAndRead(plan)
        defer { scratch.done() }
        let row = 60, c = Bands.colours
        for band in 0..<4 {
            #expect(distance(d.at(band * 80 + 40, row), c[band]) <= tolerance, "band \(band)")
        }
        // The hard edges, at exactly the scaled columns 80, 160, 240.
        for edge in 1..<4 { expectHardEdge(d, x: edge * 80, y: row, left: c[edge - 1], right: c[edge]) }
        // And the horizontal edge under the bands (scene row 15 → 16 is movie row 127 → 128).
        #expect(abs(d.y(40, 127) - luma(c[0])) <= lumaTolerance)
        #expect(abs(d.y(40, 128) - luma(0xFF00_0000)) <= lumaTolerance)
        #expect(distance(d.at(40, 125), c[0]) <= tolerance && distance(d.at(40, 130), 0xFF00_0000) <= tolerance)
    }

    @Test func aFilledBoxCentresThePictureOnBlackAtSixty() async throws {
        let plan = ClipPlan(sceneSize: Bands.size, target: .box(width: 480, height: 240), fillsBox: true, fps: 60, seconds: 1)
        #expect(plan.multiple == 10 && plan.movieSize == PixelSize(width: 480, height: 240))
        #expect(plan.pictureX == 40 && plan.pictureY == 0 && plan.frameCount == 60)
        let (d, scratch) = try await renderAndRead(plan)
        defer { scratch.done() }
        let row = 70, c = Bands.colours
        let black: UInt32 = 0xFF00_0000
        #expect(distance(d.at(20, row), black) <= tolerance && distance(d.at(470, row), black) <= tolerance)
        expectHardEdge(d, x: 40, y: row, left: black, right: c[0])      // the letterbox's edge
        expectHardEdge(d, x: 140, y: row, left: c[0], right: c[1])      // a band's, ×10
        expectHardEdge(d, x: 440, y: row, left: c[3], right: black)
    }

    @Test func theUpscaleIsExactNearestNeighbour() throws {
        // The loop itself, with no encoder: an odd scene at ×3 padded to even.
        let size = PixelSize(width: 5, height: 3)
        let plan = ClipPlan(sceneSize: size, target: .sourceTimes(3))
        #expect(plan.movieSize == PixelSize(width: 16, height: 10))
        let frame = (0..<size.count).map { UInt32(0x0010_2030 + $0) }   // alpha 0: the writer makes it opaque
        let bpr = 16 * 4 + 32                                           // a padded row, as a pool's may be
        let raw = UnsafeMutableRawPointer.allocate(byteCount: bpr * 10, alignment: 16)
        defer { raw.deallocate() }
        raw.initializeMemory(as: UInt8.self, repeating: 0x7F, count: bpr * 10)
        frame.withUnsafeBufferPointer { MovieWriter.upscale($0, plan: plan, into: raw, bytesPerRow: bpr) }
        for y in 0..<10 {
            let row = (raw + y * bpr).assumingMemoryBound(to: UInt32.self)
            for x in 0..<16 {
                let inside = x < 15 && y < 9
                let want: UInt32 = inside ? (frame[(y / 3) * 5 + x / 3] | 0xFF00_0000) : 0xFF00_0000
                #expect(row[x] == want, "(\(x), \(y))")
            }
        }
    }

    // MARK: Cancelling and failing leave nothing

    @Test func aCancelledRenderLeavesNothing() throws {
        let scratch = try Scratch()
        defer { scratch.done() }
        let url = scratch.url.appendingPathComponent("cancelled.mp4")
        let plan = ClipPlan(sceneSize: Bands.size, target: .sourceTimes(8), seconds: 2)
        let source = Bands()
        #expect(throws: ClipError.cancelled) {
            try ClipRenderer.render(plan: plan, to: url, frames: { source.frame($0) },
                                    progress: { $0.framesDone == 10 ? .cancel : .keepGoing })
        }
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(scratch.contents.isEmpty)
        // Cancelled before the first frame, too.
        #expect(throws: ClipError.cancelled) {
            try ClipRenderer.render(plan: plan, to: url, frames: { source.frame($0) }, progress: { _ in .cancel })
        }
        #expect(scratch.contents.isEmpty)
    }

    @Test func aWrongFrameOrAnExistingFileIsRefusedPlainly() throws {
        let scratch = try Scratch()
        defer { scratch.done() }
        let url = scratch.url.appendingPathComponent("movie.mp4")
        let plan = ClipPlan(sceneSize: Bands.size, target: .sourceTimes(4), seconds: 1)
        let small = [UInt32](repeating: 0xFF00_0000, count: 10)
        #expect(throws: ClipError.wrongFrameSize(expected: Bands.size.count, got: 10)) {
            try small.withUnsafeBufferPointer { buf in
                try ClipRenderer.render(plan: plan, to: url, frames: { _ in buf })
            }
        }
        #expect(scratch.contents.isEmpty)

        try Data("keep".utf8).write(to: url)
        #expect(throws: ClipError.destinationExists(path: url.path)) {
            _ = try MovieWriter(plan: plan, destination: url)
        }
        #expect(try Data(contentsOf: url) == Data("keep".utf8))
        let source = Bands()
        try ClipRenderer.render(plan: plan, to: url, overwrite: true, frames: { source.frame($0) })
        #expect(try Data(contentsOf: url).count > 1000)
        #expect(scratch.contents == ["movie.mp4"])
        #expect(ClipError.cancelled.message == "The movie was cancelled; nothing was saved.")

        let missing = scratch.url.appendingPathComponent("no-such-folder/movie.mp4")
        #expect(throws: ClipError.self) { _ = try MovieWriter(plan: plan, destination: missing) }
    }

    // MARK: The name

    @Test func theNameRuleNeverOverwrites() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        var c = DateComponents(year: 2026, month: 11, day: 22, hour: 9, minute: 30, second: 5)
        c.timeZone = utc
        let date = try #require(Calendar(identifier: .gregorian).date(from: c))
        #expect(ClipName.fileName(scene: "koi-color", date: date, timeZone: utc) == "koi-color-2026-11-22-093005.mp4")
        #expect(ClipName.fileName(scene: "koi-color", date: date, timeZone: utc, attempt: 3) == "koi-color-2026-11-22-093005-3.mp4")
        #expect(ClipName.fileName(scene: "a/b c:d", date: date, timeZone: utc) == "a-b-c-d-2026-11-22-093005.mp4")
        #expect(ClipName.fileName(scene: "", date: date, timeZone: utc) == "clip-2026-11-22-093005.mp4")
        #expect(ClipName.defaultFolder.path.hasSuffix("/Movies/Ambient"))

        let scratch = try Scratch()
        defer { scratch.done() }
        let folder = scratch.url.appendingPathComponent("Movies/Ambient", isDirectory: true)   // not there yet
        var seen: [String] = []
        for _ in 0..<3 {
            let url = try ClipName.url(scene: "valley", date: date, in: folder, timeZone: utc)
            seen.append(url.lastPathComponent)
            try Data().write(to: url)
        }
        #expect(seen == ["valley-2026-11-22-093005.mp4", "valley-2026-11-22-093005-2.mp4", "valley-2026-11-22-093005-3.mp4"])
    }

    // MARK: A real show through the closure

    @Test func twoSecondsOfARealSceneThroughADirector() async throws {
        let size = PixelSize(width: 576, height: 373)
        let director = Director(size: size, config: AmbientConfig(), seed: 7, start: Valley.name, stay: true)
        let plan = ClipPlan(sceneSize: size, fps: 30, seconds: 2, speed: 4)
        let scratch = try Scratch()
        defer { scratch.done() }
        let url = scratch.url.appendingPathComponent("valley.mp4")
        var kept: [UInt32] = []
        try ClipRenderer.render(plan: plan, to: url, frames: { i in
            director.step(dt: plan.simulatedSecondsPerFrame)
            if i == 30 { kept = Array(director.frame32) }
            return UnsafeBufferPointer(director.frame32)
        })
        #expect(director.currentName == Valley.name)
        let d = try await Decoded.read(url, keeping: 30)
        #expect(d.frames == 60 && d.width == 1152 && d.height == 746)
        #expect(Set(d.pixels).count > 8)   // a picture, not a blank
        // The colours arrive as drawn: no gamma re-curve on the way (the BT.709 tags match on both
        // sides). Measured at each sampled scene pixel's block: the luma plane against the drawn colour's
        // Y′ (where a re-curve shows and 4:2:0 colour smoothing does not), and the whole colour, looser.
        // Measured 2026-11-22: luma 0.64, colour 5.2 — and 8.3 / 13.2 with the buffers tagged sRGB,
        // which makes the encoder re-curve them (this pin is red on that road).
        var lumaTotal = 0.0, colourTotal = 0, n = 0
        for sy in stride(from: 0, to: size.height, by: 3) {
            for sx in stride(from: 0, to: size.width, by: 3) {
                let drawn = kept[sy * size.width + sx]
                lumaTotal += abs(d.y(sx * 2 + 1, sy * 2 + 1) - luma(drawn))
                colourTotal += distance(d.at(sx * 2 + 1, sy * 2 + 1), drawn)
                n += 1
            }
        }
        let lumaMean = lumaTotal / Double(n), colourMean = Double(colourTotal) / Double(n)
        #expect(lumaMean < 2, "mean luma error \(lumaMean)")
        #expect(colourMean < 8, "mean colour error \(colourMean)")
    }

    @Test func theLargestPlanTheRulesAllowIsWritten() async throws {
        // Source × 20 of the Pro's scene clamps to × 6 (3456 × 2238): the encoder must take it.
        let size = PixelSize(width: 576, height: 373)
        let plan = ClipPlan(sceneSize: size, target: .sourceTimes(20), seconds: 1)
        let frame = [UInt32](repeating: 0xFF33_6699, count: size.count)
        let scratch = try Scratch()
        defer { scratch.done() }
        let url = scratch.url.appendingPathComponent("large.mp4")
        _ = try frame.withUnsafeBufferPointer { buf in
            try ClipRenderer.render(plan: plan, to: url, frames: { _ in buf })
        }
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.naturalSize) == CGSize(width: 3456, height: 2238))
    }

    // MARK: The bench (only with AMBIENT_CLIP_BENCH=<folder>; keeps its movies and a still there)

    @Test(.enabled(if: ProcessInfo.processInfo.environment["AMBIENT_CLIP_BENCH"] != nil))
    func benchASixtySecondClip() async throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["AMBIENT_CLIP_BENCH"]), isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let size = PixelSize(width: 576, height: 373)
        for (fps, target) in [(30, ClipPlan.Target.hd1080), (60, .hd1080), (30, .uhd2160)] {
            let director = Director(size: size, config: AmbientConfig(), seed: 3, start: Valley.name, stay: true)
            let plan = ClipPlan(sceneSize: size, target: target, fps: fps, seconds: 60, speed: 8)
            let url = folder.appendingPathComponent("bench-valley-\(fps)-\(plan.movieSize.height).mp4")
            try? FileManager.default.removeItem(at: url)
            let t0 = Date()
            try ClipRenderer.render(plan: plan, to: url, frames: { _ in
                director.step(dt: plan.simulatedSecondsPerFrame)
                return UnsafeBufferPointer(director.frame32)
            })
            let secs = Date().timeIntervalSince(t0)
            let bytes = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
            print(String(format: "CLIP-BENCH %@ %d fps %dx%d: %.1f s to write, %.1f MB (%.1f Mbit/s asked %.1f)",
                         Valley.name, fps, plan.movieSize.width, plan.movieSize.height, secs, Double(bytes) / 1e6,
                         Double(bytes) * 8 / 60 / 1e6, Double(plan.bitsPerSecond) / 1e6))
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            let (image, _) = try await generator.image(at: CMTime(value: 30, timescale: 1))
            let png = url.deletingPathExtension().appendingPathExtension("png")
            if let dest = CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, image, nil)
                CGImageDestinationFinalize(dest)
            }
        }
    }
}
