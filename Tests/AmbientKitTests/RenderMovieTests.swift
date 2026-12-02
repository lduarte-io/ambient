import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Testing
@testable import AmbientKit

// `AmbientRender --render-movie` (VX-1035, X2b): the BUILT tool, run on a tiny picture into a temporary
// folder and its movie read back — its lines, its size, frames and length, its pixels against the
// show's own Director at the same speed, its refusals, and a cancel that leaves nothing. Never the
// default folder: Foundation finds ~/Movies from the account, not from HOME, so every run here names a
// file or a folder under the temporary directory.

/// A class in this test bundle: the bundle sits in the build's products folder, beside the tools.
private final class InThisBundle {}

enum BuiltTool {
    /// The build's products folder (`.build/<triple>/<configuration>`), where `swift test` puts the tools.
    static let folder = Bundle(for: InThisBundle.self).bundleURL.deletingLastPathComponent()
    static let render = folder.appendingPathComponent("AmbientRender")

    struct Run {
        var lines: [String]
        var standardError: String
        var status: Int32
    }

    /// Runs `tool` with `args` to its end.
    static func run(_ args: [String], tool: URL = render, environment: [String: String]? = nil) throws -> Run {
        let p = Process()
        p.executableURL = tool
        p.arguments = args
        if let environment { p.environment = environment }
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice
        try p.run()
        let errData = Data.collect(err.fileHandleForReading)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return Run(lines: String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init),
                   standardError: String(decoding: errData.wait(), as: UTF8.self), status: p.terminationStatus)
    }
}

extension Data {
    /// Reads a handle to its end on a queue of its own (so a full stderr pipe never stalls a tool whose
    /// stdout is being read); `wait()` gives what came.
    final class Collected: @unchecked Sendable {
        private let done = DispatchSemaphore(value: 0)
        private var data = Data()
        init(_ handle: FileHandle) {
            DispatchQueue.global().async { [self] in
                data = handle.readDataToEndOfFile()
                done.signal()
            }
        }
        func wait() -> Data { done.wait(); return data }
    }
    static func collect(_ handle: FileHandle) -> Collected { Collected(handle) }
}

/// A movie read back: its size, frames, length, and one frame's luma plane (Y′, video range).
struct MovieReadBack {
    var size = CGSize.zero
    var frames = 0
    var duration = 0.0
    var fps: Float = 0
    var width = 0
    var luma: [UInt8] = []

    func y(_ x: Int, _ y: Int) -> Double { Double(luma[y * width + x]) }

    static func read(_ url: URL, keeping keep: Int = 0) async throws -> MovieReadBack {
        let asset = AVURLAsset(url: url)
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        var m = MovieReadBack(size: try await track.load(.naturalSize), duration: try await asset.load(.duration).seconds,
                              fps: try await track.load(.nominalFrameRate))
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        reader.add(output)
        #expect(reader.startReading())
        while let sample = output.copyNextSampleBuffer() {
            guard let image = CMSampleBufferGetImageBuffer(sample) else { continue }
            if m.frames == keep {
                CVPixelBufferLockBaseAddress(image, .readOnly)
                m.width = CVPixelBufferGetWidth(image)
                let h = CVPixelBufferGetHeight(image), bpr = CVPixelBufferGetBytesPerRowOfPlane(image, 0)
                if let base = CVPixelBufferGetBaseAddressOfPlane(image, 0) {
                    m.luma = (0..<h).flatMap { y in
                        Array(UnsafeBufferPointer(start: (base + y * bpr).assumingMemoryBound(to: UInt8.self), count: m.width))
                    }
                }
                CVPixelBufferUnlockBaseAddress(image, .readOnly)
            }
            m.frames += 1
        }
        #expect(reader.status == .completed)
        return m
    }
}

/// A scratch folder under the temporary directory, removed by `done()`.
struct ScratchFolder {
    let url: URL
    init(_ name: String = "RenderMovieTests") throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    func done() { try? FileManager.default.removeItem(at: url) }
    func contents(_ sub: String = "") -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent(sub).path)) ?? []).sorted()
    }
}

@Suite(.serialized) struct RenderMovieTests {
    static let tiny = ["--scene", "koi", "--size", "144x94", "--target", "x2"]

    @Test func theToolIsWhereTheTestLooks() {
        #expect(FileManager.default.isExecutableFile(atPath: BuiltTool.render.path), "\(BuiltTool.render.path)")
    }

    /// The tool's lines are the pinned grammar — one FRAME a second of film, the last, then SAVED — and the
    /// movie is exactly the size, length and frame count asked: 144 × 94 at ×2, two seconds at 30.
    @Test func aClipIsTheSizeLengthAndFramesAsked() async throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let out = scratch.url.appendingPathComponent("koi.mp4")
        let run = try BuiltTool.run(["--render-movie", out.path] + Self.tiny + ["--seconds", "2", "--movie-fps", "30", "--seed", "3"])
        #expect(run.status == 0, "\(run.standardError)")
        #expect(run.lines == ["FRAME 0/60", "FRAME 30/60", "FRAME 60/60", "SAVED \(out.path)"])
        #expect(run.standardError.isEmpty)
        #expect(scratch.contents() == ["koi.mp4"])           // no partial left beside it
        let movie = try await MovieReadBack.read(out)
        #expect(movie.size == CGSize(width: 288, height: 188))
        #expect(movie.frames == 60 && abs(movie.duration - 2) < 1.0 / 60 && abs(movie.fps - 30) < 0.5)
    }

    /// A clip at 8× is the show's own simulation at 8×, only more of it a frame: its frames are the frames
    /// of the show's Director at that speed (ClipHelper.config, a step of 1/fps real seconds a frame) —
    /// and not those of the same scene at 1×.
    @Test func aSpedUpClipIsTheShowsOwnSimulation() async throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let out = scratch.url.appendingPathComponent("fast.mp4")
        let run = try BuiltTool.run(["--render-movie", out.path] + Self.tiny + ["--seconds", "1", "--speed", "8", "--seed", "5"])
        #expect(run.status == 0, "\(run.standardError)")
        let keep = 20
        let movie = try await MovieReadBack.read(out, keeping: keep)
        try #require(movie.width == 288 && movie.frames == 30)

        func drawn(speed: Double) -> [UInt32] {
            let plan = ClipPlan(sceneSize: PixelSize(width: 144, height: 94), target: .sourceTimes(2), seconds: 1, speed: speed)
            let director = Director(size: plan.sceneSize, config: ClipHelper.config(AmbientConfig(), for: plan), seed: 5,
                                    start: KoiPond.name, stay: true)
            for _ in 0...keep { director.step(dt: plan.realSecondsPerFrame) }
            return Array(director.frame32)
        }
        func meanError(_ frame: [UInt32]) -> Double {
            var total = 0.0, n = 0
            for sy in 0..<94 {
                for sx in 0..<144 {
                    let white = frame[sy * 144 + sx] & 0xFF == 0xFF
                    total += abs(movie.y(sx * 2 + 1, sy * 2 + 1) - (white ? 235 : 16))
                    n += 1
                }
            }
            return total / Double(n)
        }
        let atSpeed = meanError(drawn(speed: 8)), atOne = meanError(drawn(speed: 1))
        #expect(atSpeed < 3, "mean luma error against the 8× Director: \(atSpeed)")
        #expect(atOne > atSpeed * 4, "the 1× Director matched as well (\(atOne) against \(atSpeed))")
    }

    /// A folder (a path ending in "/", or one that exists) gets a free name for the scene, never over a file.
    @Test func aFolderGetsAFreeName() throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let folder = scratch.url.appendingPathComponent("Movies/Ambient", isDirectory: true)
        var saved: [String] = []
        for _ in 0..<2 {
            let run = try BuiltTool.run(["--render-movie", folder.path + "/"] + Self.tiny + ["--seconds", "1"])
            #expect(run.status == 0, "\(run.standardError)")
            if case let .saved(path)? = run.lines.last.flatMap(ClipLine.parse) { saved.append(path) }
        }
        #expect(saved.count == 2 && Set(saved).count == 2)
        for path in saved {
            #expect(path.hasPrefix(folder.path + "/koi-") && path.hasSuffix(".mp4"), "\(path)")
            #expect(FileManager.default.fileExists(atPath: path))
        }
        #expect(scratch.contents("Movies/Ambient").count == 2)
    }

    /// A refusal is one plain line on stderr and a non-zero exit, and nothing is written.
    @Test func aRefusalIsOnePlainLineAndNothingIsWritten() throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let out = scratch.url.appendingPathComponent("no.mp4").path
        let cases: [([String], Int32, String)] = [
            (["--scene", "moon", "--size", "144x94"], 2, "there is no scene named moon (see --list)"),
            (["--size", "144x94"], 2, "--render-movie needs --scene NAME (see --list)"),
            (Self.tiny + ["--movie-fps", "24"], 2, "--movie-fps wants 30 or 60"),
            (["--scene", "koi", "--size", "144x94", "--target", "720"], 2, "--target wants 1080, 2160, x1 to x6 (a whole multiple of the scene), or small, medium, large or 4k"),
            (Self.tiny + ["--parent", "nobody"], 2, "--parent wants a process id"),
        ]
        for (args, status, words) in cases {
            let run = try BuiltTool.run(["--render-movie", out] + args)
            #expect(run.status == status, "\(args)")
            #expect(run.standardError == "AmbientRender: \(words)\n", "\(args)")
            #expect(run.lines.isEmpty)
        }
        let missing = scratch.url.appendingPathComponent("no-such-folder/no.mp4").path
        let run = try BuiltTool.run(["--render-movie", missing] + Self.tiny + ["--seconds", "1"])
        #expect(run.status == 1)
        #expect(run.standardError.split(whereSeparator: \.isNewline).count == 1)
        #expect(ClipLine.reason(standardError: run.standardError)?.hasPrefix("Can't save a movie in ") == true)
        #expect(scratch.contents().isEmpty)
    }

    /// TERM (the panel's Cancel, the show's end), INT (Ctrl-C) or HUP part way: the partial file and the
    /// writer's scratch beside it are gone, one line says so, and the status is ClipLine.cancelledStatus.
    /// (Red on the first build of the tool: its signal handler was the main actor's, so TERM trapped and
    /// left the partial file behind.)
    @Test(arguments: [SIGTERM, SIGINT, SIGHUP])
    func aClipStoppedPartWayLeavesNothing(signal: Int32) throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let p = Process()
        p.executableURL = BuiltTool.render
        p.arguments = ["--render-movie", scratch.url.appendingPathComponent("long.mp4").path] + Self.tiny + ["--seconds", "600"]
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        try p.run()
        let errors = Data.collect(err.fileHandleForReading)
        var seen = ""
        let deadline = Date().addingTimeInterval(30)
        while !seen.contains("FRAME 60/"), Date() < deadline {
            let chunk = out.fileHandleForReading.availableData
            if chunk.isEmpty { break }
            seen += String(decoding: chunk, as: UTF8.self)
        }
        #expect(seen.contains("FRAME 60/18000"))
        #expect(scratch.contents().contains { $0.hasPrefix(".long.partial-") })   // it was writing
        kill(p.processIdentifier, signal)
        _ = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        #expect(p.terminationReason == .exit && p.terminationStatus == ClipLine.cancelledStatus)
        #expect(String(decoding: errors.wait(), as: UTF8.self) == "AmbientRender: The movie was cancelled; nothing was saved.\n")
        #expect(scratch.contents().isEmpty)
    }

    /// A clip whose show is gone stops at once and leaves nothing (`--parent` names a process that is not
    /// its parent: as when the show ended without a word and the helper was handed to launchd).
    @Test func aClipWhoseShowIsGoneStopsAndLeavesNothing() throws {
        let scratch = try ScratchFolder()
        defer { scratch.done() }
        let run = try BuiltTool.run(["--render-movie", scratch.url.appendingPathComponent("orphan.mp4").path] + Self.tiny
                                    + ["--seconds", "60", "--parent", "1"])
        #expect(run.status == ClipLine.cancelledStatus)
        #expect(run.lines == ["FRAME 0/1800"])
        #expect(scratch.contents().isEmpty)
        // Its own parent named: it runs to the end.
        let mine = String(ProcessInfo.processInfo.processIdentifier)
        let kept = try BuiltTool.run(["--render-movie", scratch.url.appendingPathComponent("kept.mp4").path] + Self.tiny
                                     + ["--seconds", "1", "--parent", mine])
        #expect(kept.status == 0 && scratch.contents() == ["kept.mp4"])
    }
}
