import AVFoundation
import CoreMedia
import CoreVideo
import Foundation

// The movie writer (VX-1035, X1; R-1035-6): frames in at the scene's size, an H.264 .mp4 out at the
// plan's size, crisp — each scene pixel a whole-multiple square of movie pixels, never smoothed. ClipPlan
// (pure, pinned) decides every number; MovieWriter follows it, writing a hidden partial file beside the
// destination that is renamed into place only on a clean finish; ClipRenderer drives it from a frame
// closure with progress and cancel; ClipName picks ~/Movies/Ambient/<scene>-<yyyy-MM-dd-HHmmss>.mp4,
// never over a file. Pinned in ClipTests.
//
// THE ROAD a clip takes: never the show's own process — the scenes read one process-wide clock
// (`AmbientEnvironment.shared`), so a render beside the live show would race it or drag its day along.
// A clip is written by the helper, `AmbientRender --render-movie`, in a process of its own (`MovieRun`,
// Sources/AmbientRender/MovieRun.swift): its own Director at the clip's speed with the frame rate at the
// movie's (`ClipHelper.config`), so each movie frame is one ordinary step of the show's rule, through
// `ClipRenderer` into this writer. The panel's Clips tab and `bin/ambient clip` start that helper with
// the arguments `ClipHelper.arguments` makes and read its lines (`ClipLine`, `ClipHelperRun`); TERM
// cancels it and it leaves nothing.

/// Writes one movie: frames in at the scene's size, an H.264 .mp4 out at the plan's size.
///
/// Codec settings (`videoSettings(for:)`): H.264 High profile (auto level), CABAC, the plan's average bit
/// rate, a keyframe every two seconds, B-frames allowed, the moov atom up front (`shouldOptimizeFor-
/// NetworkUse`, so an upload can start playing before it has all arrived). Colour: tagged BT.709 —
/// primaries (the same as sRGB's), transfer function and Y′CbCr matrix — on the movie AND on the BGRA
/// buffers fed to it, so the encoder converts only RGB → Y′CbCr and never re-curves the values: the
/// colours arrive as the scene drew them, and players that show BT.709 as sRGB (browsers, the social
/// apps) show what the screen showed.
public final class MovieWriter {
    public let plan: ClipPlan
    /// Where the movie lands on `finish()`.
    public let destination: URL
    /// The hidden partial file beside it, while writing.
    public let partialURL: URL
    public private(set) var framesWritten = 0

    private enum State { case writing, finished, cancelled }
    private var state = State.writing
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let overwrite: Bool
    /// Signalled whenever the input's readiness changes (KVO), so a wait for room sleeps, not spins.
    private let readiness: DispatchSemaphore
    private var readinessWatch: NSKeyValueObservation?

    /// Opens the partial file and starts the encoder. `overwrite`: replace a file already at
    /// `destination` on finish (the command line's explicit path); false (the default) refuses at once.
    public init(plan: ClipPlan, destination: URL, overwrite: Bool = false) throws {
        self.plan = plan
        self.destination = destination
        self.overwrite = overwrite
        let fm = FileManager.default
        let folder = destination.deletingLastPathComponent()
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else {
            throw ClipError.cannotWriteFolder(path: folder.path, reason: "there is no such folder.")
        }
        guard fm.isWritableFile(atPath: folder.path) else {
            throw ClipError.cannotWriteFolder(path: folder.path, reason: "it is not writable.")
        }
        if !overwrite, fm.fileExists(atPath: destination.path) {
            throw ClipError.destinationExists(path: destination.path)
        }
        let stem = destination.deletingPathExtension().lastPathComponent
        let tag = UUID().uuidString.prefix(8).lowercased()
        partialURL = folder.appendingPathComponent(".\(stem).partial-\(tag).mp4")

        do {
            writer = try AVAssetWriter(outputURL: partialURL, fileType: .mp4)
        } catch {
            throw ClipError.cannotStart(reason: error.localizedDescription)
        }
        writer.shouldOptimizeForNetworkUse = true
        let settings = MovieWriter.videoSettings(for: plan)
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
            throw ClipError.cannotStart(reason: "the encoder does not take \(plan.movieSize.width) × \(plan.movieSize.height) H.264.")
        }
        input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
                                                       sourcePixelBufferAttributes: MovieWriter.bufferAttributes(for: plan))
        guard writer.canAdd(input) else { throw ClipError.cannotStart(reason: "the movie would not take a video track.") }
        writer.add(input)
        let ready = DispatchSemaphore(value: 0)
        readiness = ready
        guard writer.startWriting() else {
            let reason = writer.error?.localizedDescription ?? "the encoder refused to start."
            try? fm.removeItem(at: partialURL)
            throw ClipError.cannotStart(reason: reason)
        }
        writer.startSession(atSourceTime: .zero)
        readinessWatch = input.observe(\.isReadyForMoreMediaData, options: [.new]) { _, _ in ready.signal() }
    }

    deinit {
        if state == .writing { cancel() }
    }

    /// Appends one frame: `frame32` is the Director's frame at the plan's scene size (`0xFFRRGGBB`,
    /// row-major), drawn at the plan's multiple into the movie, the frame after the last.
    public func append(frame32: UnsafeBufferPointer<UInt32>) throws {
        guard state == .writing else { throw ClipError.notWriting }
        guard frame32.count == plan.sceneSize.count, frame32.baseAddress != nil else {
            throw ClipError.wrongFrameSize(expected: plan.sceneSize.count, got: frame32.count)
        }
        try waitForRoom()
        guard let pool = adaptor.pixelBufferPool else { throw fail("the encoder gave no picture buffers.") }
        var made: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &made) == kCVReturnSuccess,
              let buffer = made else { throw fail("no picture buffer was free.") }
        MovieWriter.tagColour(buffer)
        CVPixelBufferLockBaseAddress(buffer, [])
        if let base = CVPixelBufferGetBaseAddress(buffer) {
            MovieWriter.upscale(frame32, plan: plan, into: base, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        let time = CMTime(value: CMTimeValue(framesWritten), timescale: CMTimeScale(plan.fps))
        guard adaptor.append(buffer, withPresentationTime: time) else {
            throw fail(writer.error?.localizedDescription ?? "the encoder refused a frame.")
        }
        framesWritten += 1
    }

    /// Ends the movie and moves it into place; returns `destination`. Throws (and leaves nothing behind)
    /// if no frame was written or the encoder failed.
    @discardableResult
    public func finish() throws -> URL {
        guard state == .writing else { throw ClipError.notWriting }
        guard framesWritten > 0 else { throw fail("no frames were written.") }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(framesWritten), timescale: CMTimeScale(plan.fps)))
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        readinessWatch?.invalidate()
        guard writer.status == .completed else {
            throw fail(writer.error?.localizedDescription ?? "the encoder did not finish.")
        }
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: destination.path) {
                guard overwrite else { throw ClipError.destinationExists(path: destination.path) }
                _ = try fm.replaceItemAt(destination, withItemAt: partialURL)
            } else {
                try fm.moveItem(at: partialURL, to: destination)
            }
        } catch {
            removePartials()
            state = .cancelled
            if let clip = error as? ClipError { throw clip }
            throw ClipError.writeFailed(reason: error.localizedDescription)
        }
        removePartials()
        state = .finished
        return destination
    }

    /// Stops and removes the partial file. Nothing is left at `destination` (a file that was there
    /// before is untouched). Safe to call more than once, and after a failure.
    public func cancel() {
        guard state == .writing else { return }
        state = .cancelled
        readinessWatch?.invalidate()
        if writer.status == .writing { writer.cancelWriting() }
        removePartials()
    }

    /// The partial file and the writer's own scratch files beside it: AVAssetWriter writes through a
    /// sibling named `<partial>.sb-…` and does not always remove it (seen on a cancel, and after the
    /// network-use rewrite), so everything whose name starts with the partial's goes.
    private func removePartials() {
        let fm = FileManager.default
        let folder = partialURL.deletingLastPathComponent()
        let stem = partialURL.lastPathComponent
        for name in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix(stem) {
            try? fm.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    /// Cancels and makes the error to throw.
    private func fail(_ reason: String) -> ClipError {
        cancel()
        return ClipError.writeFailed(reason: reason)
    }

    /// Back-pressure: waits until the encoder takes another frame, sleeping on the readiness signal
    /// (with a short timeout as a belt, so a missed change costs at most 20 ms, never a spin).
    private func waitForRoom() throws {
        while !input.isReadyForMoreMediaData {
            guard writer.status == .writing else {
                throw fail(writer.error?.localizedDescription ?? "the encoder stopped.")
            }
            _ = readiness.wait(timeout: .now() + .milliseconds(20))
        }
    }

    // MARK: The settings and the pixels

    /// The encoder's settings for a plan (the class comment says why each).
    public static func videoSettings(for plan: ClipPlan) -> [String: Any] {
        [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: plan.movieSize.width,
            AVVideoHeightKey: plan.movieSize.height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: plan.bitsPerSecond,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoH264EntropyModeKey: AVVideoH264EntropyModeCABAC,
                AVVideoExpectedSourceFrameRateKey: plan.fps,
                AVVideoMaxKeyFrameIntervalKey: plan.fps * 2,
                AVVideoAllowFrameReorderingKey: true,
            ] as [String: Any],
        ]
    }

    static func bufferAttributes(for plan: ClipPlan) -> [String: Any] {
        [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: plan.movieSize.width,
            kCVPixelBufferHeightKey as String: plan.movieSize.height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        ]
    }

    private static func tagColour(_ buffer: CVPixelBuffer) {
        CVBufferSetAttachment(buffer, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(buffer, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
    }

    /// The nearest-neighbour upscale, straight into a BGRA buffer: each scene row is widened once (each
    /// pixel repeated `multiple` times, opaque), then copied down `multiple − 1` rows; the padding round
    /// the picture is black. The Director's `0xFFRRGGBB` words are B, G, R, A in memory — the buffer's
    /// layout exactly — so a pixel is one 32-bit store. Internal for the tests.
    static func upscale(_ frame: UnsafeBufferPointer<UInt32>, plan: ClipPlan, into base: UnsafeMutableRawPointer, bytesPerRow: Int) {
        let black: UInt32 = 0xFF00_0000
        let m = plan.multiple
        let sw = plan.sceneSize.width, sh = plan.sceneSize.height
        let mw = plan.movieSize.width, mh = plan.movieSize.height
        let ox = plan.pictureX, oy = plan.pictureY
        let pictureW = sw * m
        guard let src = frame.baseAddress else { return }
        func row(_ y: Int) -> UnsafeMutablePointer<UInt32> {
            (base + y * bytesPerRow).assumingMemoryBound(to: UInt32.self)
        }
        for y in 0..<oy { row(y).update(repeating: black, count: mw) }
        for sy in 0..<sh {
            let first = row(oy + sy * m)
            if ox > 0 { first.update(repeating: black, count: ox) }
            var d = first + ox
            let s = src + sy * sw
            for sx in 0..<sw {
                d.update(repeating: s[sx] | black, count: m)
                d += m
            }
            let right = mw - ox - pictureW
            if right > 0 { (first + ox + pictureW).update(repeating: black, count: right) }
            for k in 1..<max(1, m) {
                row(oy + sy * m + k).update(from: first, count: mw)
            }
        }
        for y in (oy + sh * m)..<mh { row(y).update(repeating: black, count: mw) }
    }
}
