import AppKit
import Foundation
import Testing
@testable import AmbientKit

// VX-1035, X2b: the clip helper inside the bundle, and `bin/ambient clip`. The real `bin/ambient`, run
// under a throwaway HOME, with the two hooks only these tests set: AMBIENT_TEST_BIN (the build's products
// as `swift test` left them — no nested `swift build`, which would wait on this run's own build) and
// AMBIENT_TEST_APPLICATIONS (the folder `install` puts Ambient.app in instead of /Applications; then it is
// signed ad hoc and not registered with LaunchServices). AMBIENT_TEST_BUNDLE holds the show-finding
// fallback to the sandbox, as the suite's other tests do, so no real show is ever taken for this one.
// Part of CommandRoadTests (serialized): one test's bundle must not be another's.

extension CommandRoadTests {
    /// The sandbox's Applications folder (AMBIENT_TEST_APPLICATIONS).
    static func applications(_ box: Sandbox) -> URL { box.home.appendingPathComponent("Applications", isDirectory: true) }

    static func testHooks(_ box: Sandbox) -> [String: String] {
        ["AMBIENT_TEST_BUNDLE": testBundle(box).path, "AMBIENT_TEST_BIN": BuiltTool.folder.path,
         "AMBIENT_TEST_APPLICATIONS": applications(box).path]
    }

    /// `bin/ambient ARGS` under the sandbox with the test hooks: stdout (trimmed), stderr, status.
    static func hooked(_ box: Sandbox, _ args: [String]) throws -> (out: String, err: String, status: Int32) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [command.path] + args
        p.environment = ["HOME": box.home.path, "PATH": "/usr/bin:/bin:/usr/sbin",
                         "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8"].merging(testHooks(box)) { _, new in new }
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        try p.run()
        let errors = Data.collect(err.fileHandleForReading)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines),
                String(decoding: errors.wait(), as: UTF8.self), p.terminationStatus)
    }

    static func codesignVerifies(_ args: [String]) throws -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        p.arguments = ["--verify"] + args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    /// The picture the show draws on this Mac's built-in screen at `pixelScale` (the app's own rule).
    @MainActor static func showPicture(pixelScale: Double) -> PixelSize {
        let builtIn = NSScreen.screens.first { s in
            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
        }
        let screen = (builtIn ?? NSScreen.screens.first)?.frame.size ?? CGSize(width: 1728, height: 1117)
        return ShowGeometry.sceneSize(screenWidth: screen.width, screenHeight: screen.height, pixelScale: pixelScale)
    }

    /// `install` (and `build`, through the same `assemble`) puts the clip helper inside the bundle, beside
    /// the app's executable, signed before the bundle is — so the whole verifies `--deep --strict` — and the
    /// helper in the bundle is the working tool: it writes a movie. (Not run against the old script: it
    /// knows neither hook, so it would build and install into the real /Applications. By reading, its
    /// bundle had no helper.)
    @Test func installPutsTheClipHelperInTheBundleAndItAllVerifies() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.home.appendingPathComponent("Desktop"), withIntermediateDirectories: true)
        let r = try Self.hooked(box, ["install"])
        #expect(r.status == 0, "\(r.out) \(r.err)")
        let app = Self.applications(box).appendingPathComponent("Ambient.app")
        #expect(r.out.hasPrefix("AMBIENT INSTALLED — \(app.path), build ") && r.out.contains("ad-hoc signed; shortcut on the Desktop"), "\(r.out)")
        let helper = ClipHelper.url(besideExecutable: app.appendingPathComponent("Contents/MacOS/Ambient"))
        #expect(helper.path == app.path + "/Contents/MacOS/AmbientRender")
        #expect(FileManager.default.isExecutableFile(atPath: helper.path))
        #expect(FileManager.default.isExecutableFile(atPath: app.appendingPathComponent("Contents/MacOS/Ambient").path))
        #expect(try Self.codesignVerifies(["--deep", "--strict", app.path]))
        #expect(try Self.codesignVerifies(["--strict", helper.path]))
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: box.home.appendingPathComponent("Desktop/Ambient").path) == app.path)

        // The bundled helper is the clip tool.
        let scratch = try ScratchFolder("BundledHelper")
        defer { scratch.done() }
        let out = scratch.url.appendingPathComponent("koi.mp4")
        let run = try BuiltTool.run(["--render-movie", out.path] + RenderMovieTests.tiny + ["--seconds", "1"], tool: helper)
        #expect(run.status == 0, "\(run.standardError)")
        #expect(run.lines.last == ClipLine.saved(out.path))
    }

    /// `bin/ambient clip NAME` with no show up: the helper (here the build's, nothing being installed in the
    /// sandbox), into the sandbox's ~/Movies/Ambient under a free name, at a whole multiple of the picture the
    /// show draws on this screen at HER pixel size (her config, read from HOME), the length and frame rate
    /// asked; the FRAME lines on stderr, the saved path the one line on stdout.
    @Test func clipSavesAMovieWithNoShowUp() async throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let config = box.home.appendingPathComponent("Library/Application Support/Ambient/config.json")
        try FileManager.default.createDirectory(at: config.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{ "pixelScale": 6 }"#.utf8).write(to: config)
        let r = try Self.hooked(box, ["clip", "koi", "--seconds", "1", "--size", "small", "--fps", "60"])
        #expect(r.status == 0, "\(r.err)")
        let folder = box.home.appendingPathComponent("Movies/Ambient").path + "/"
        #expect(r.out.hasPrefix(folder + "koi-") && r.out.hasSuffix(".mp4") && !r.out.contains("\n"), "\(r.out)")
        #expect(r.err.split(whereSeparator: \.isNewline) == ["FRAME 0/60", "FRAME 60/60"])
        let picture = await MainActor.run { Self.showPicture(pixelScale: 6) }
        let expected = ClipSize.small.movieSize(sceneSize: picture)
        let movie = try await MovieReadBack.read(URL(fileURLWithPath: r.out))
        #expect(movie.size == CGSize(width: expected.width, height: expected.height), "\(picture)")
        #expect(movie.frames == 60 && abs(movie.fps - 60) < 0.5)
    }

    /// A clip's own words refuse in one line with the usage status, and nothing is written.
    @Test func clipRefusesInOneLineAndWritesNothing() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let cases: [[String]] = [["clip"], ["clip", "--seconds", "5"], ["clip", "koi", "--size", "huge"],
                                 ["clip", "koi", "--fps", "24"], ["clip", "koi", "--loud"], ["clip", "snow pines"],
                                 ["clip", "moon"], ["clip", "koi", "--speed", "0"]]
        for args in cases {
            let r = try Self.hooked(box, args)
            #expect(r.status == 2, "\(args): \(r.out) \(r.err)")
            #expect(!r.out.contains(box.home.path + "/Movies"), "\(args)")
        }
        #expect(!FileManager.default.fileExists(atPath: box.home.appendingPathComponent("Movies").path))
    }
}
