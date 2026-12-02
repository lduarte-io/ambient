import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// MARK: Test scenes (in the test target only — never in the registry)

/// A tiny colour scene: four vertical bands of a fixed palette that slide one pixel a second, the
/// pointer as a white pixel, the last click as a red one.
final class TestColorScene: AmbientScene {
    static let name = "test-color"
    static let summary = "Sliding colour bands (tests only)"
    static let isColor = true
    static let palette = [RGB(hex: 0x1B4F72), RGB(hex: 0xE67E22), RGB(hex: 0x2ECC71), RGB(hex: 0x8E44AD)]
    static let pointerColor = RGB.white
    static let clickColor = RGB(hex: 0xFF0000)

    let size: PixelSize
    var time = 0.0
    var pointer: (x: Int, y: Int)?
    var click: (x: Int, y: Int)?
    var moves = 0, clicks = 0, lefts = 0

    init(size: PixelSize, seed: UInt64) { self.size = size }
    func update(dt: Double) { time += dt }

    static func band(x: Int, time: Double, width: Int) -> RGB {
        palette[((x + Int(time)) * palette.count / max(1, width)) % palette.count]
    }

    func draw(into canvas: ColorCanvas) {
        for x in 0..<size.width {
            canvas.fillRect(x: x, y: 0, w: 1, h: size.height, Self.band(x: x, time: time, width: size.width))
        }
        if let click { canvas.plot(click.x, click.y, Self.clickColor) }
        if let pointer { canvas.plot(pointer.x, pointer.y, Self.pointerColor) }
    }

    func pointerMoved(x: Double, y: Double) { pointer = (Int(x), Int(y)); moves += 1 }
    func pointerLeft() { pointer = nil; lefts += 1 }
    func pointerClicked(x: Double, y: Double) { click = (Int(x), Int(y)); clicks += 1 }
}

/// A 1-bit scene that implements nothing optional: a flat mid-grey, so every default is exercised.
final class TestGreyScene: AmbientScene {
    static let name = "test-grey"
    static let summary = "Flat half-grey (tests only)"
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
    func draw(into canvas: Canvas) { canvas.clear(0.5) }
}

var testCatalog: SceneCatalog { SceneCatalog(types: [KoiPond.self, TestColorScene.self, TestGreyScene.self]) }

func fnv1a(_ bytes: UnsafeMutableBufferPointer<UInt8>) -> UInt64 {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    for v in bytes { h = (h ^ UInt64(v)) &* 0x100_0000_01b3 }
    return h
}

@Suite struct ColorCanvasTests {
    @Test func rgbPacksMixesAndWeighsBrightness() {
        #expect(RGB(hex: 0x12AB_EF) == RGB(0x12, 0xAB, 0xEF))
        #expect(RGB(hex: 0xFF12_ABEF) == RGB(0x12, 0xAB, 0xEF))
        #expect(RGB(10, 20, 30).packed == 0xFF0A_141E)
        #expect(RGB(packed: 0xFF0A_141E) == RGB(10, 20, 30))
        let a = RGB(0, 100, 200), b = RGB(100, 0, 0)
        #expect(a.mixed(b, 0) == a)
        #expect(a.mixed(b, 1) == b)
        #expect(a.mixed(b, 0.5) == RGB(50, 50, 100))
        #expect(a.mixed(b, 7) == b)
        #expect(a.mixed(b, -3) == a)
        #expect(a.mixed(b, .nan) == a)
        #expect(RGB.black.luminance == 0)
        #expect(abs(RGB.white.luminance - 1) < 1e-6)
        #expect(RGB(0, 255, 0).luminance > RGB(255, 0, 0).luminance)
        #expect(RGB(255, 0, 0).luminance > RGB(0, 0, 255).luminance)
        #expect(RGB(hex: 0x808080).luminance > 0.5 && RGB(hex: 0x7F7F7F).luminance < 0.5)
    }

    @Test func plotIsClippedAndOffCanvasReadsBlack() {
        let c = ColorCanvas(size: PixelSize(width: 4, height: 3))
        #expect(c.width == 4 && c.height == 3)
        let red = RGB(255, 0, 0)
        c.clear(RGB(1, 2, 3))
        #expect(c.color(3, 2) == RGB(1, 2, 3))
        c.plot(-1, 0, red); c.plot(4, 0, red); c.plot(0, -1, red); c.plot(0, 3, red)
        c.blend(9, 9, red, 1); c.add(-9, 0, red, 1)
        c.fillRect(x: -10, y: -10, w: 5, h: 5, red)
        c.fillRect(x: 0, y: 0, w: 0, h: 9, red)
        c.fillRect(x: 2, y: 1, w: -3, h: 2, red)
        c.fillDisc(center: Vec2(100, 100), radius: 3, red)
        c.fillDisc(center: Vec2(.nan, 1), radius: 3, red)
        c.line(from: Vec2(-20, -5), to: Vec2(-2, -1), red)
        c.line(from: Vec2(.infinity, 0), to: Vec2(1, 1), red)
        for y in 0..<3 { for x in 0..<4 { #expect(c.color(x, y) == RGB(1, 2, 3)) } }
        #expect(c.color(-1, 0) == .black && c.color(0, 3) == .black && c.color(4, 2) == .black)
        c.plot(3, 2, red)
        #expect(c.color(3, 2) == red)
    }

    @Test func blendIsOverAndAddIsClampedLight() {
        let c = ColorCanvas(size: PixelSize(width: 2, height: 2))
        c.clear(RGB(100, 100, 100))
        c.blend(0, 0, RGB(200, 0, 100), 0.5)
        #expect(c.color(0, 0) == RGB(150, 50, 100))
        c.blend(1, 0, RGB(200, 0, 100), 0)
        #expect(c.color(1, 0) == RGB(100, 100, 100))
        c.blend(1, 0, RGB(200, 0, 100), 3)
        #expect(c.color(1, 0) == RGB(200, 0, 100))
        c.add(0, 1, RGB(100, 200, 0), 0.5)
        #expect(c.color(0, 1) == RGB(150, 200, 100))
        c.add(0, 1, RGB(255, 255, 255), 1)
        #expect(c.color(0, 1) == .white)
        c.add(1, 1, RGB(255, 255, 255), -1)
        c.add(1, 1, RGB(255, 255, 255), .nan)
        #expect(c.color(1, 1) == RGB(100, 100, 100))
    }

    @Test func rectDiscAndLineCoverWhatTheySay() {
        let c = ColorCanvas(size: PixelSize(width: 12, height: 10))
        let ink = RGB(9, 9, 9)
        c.fillRect(x: 2, y: 3, w: 4, h: 2, ink)
        var n = 0
        for y in 0..<10 { for x in 0..<12 where c.color(x, y) == ink {
            n += 1
            #expect((2..<6).contains(x) && (3..<5).contains(y))
        } }
        #expect(n == 8)
        c.fillRect(x: 8, y: 8, w: 100, h: 100, ink)
        #expect(c.color(11, 9) == ink && c.color(7, 9) == .black)
        c.fillRect(x: 0, y: 0, w: .max, h: .max, .black)

        // The disc lights exactly the pixels Canvas.fillDisc lights.
        let g = Canvas(size: c.size)
        for (center, r) in [(Vec2(5.5, 4.5), 3.2), (Vec2(0.2, 9.9), 2.0), (Vec2(11, 0), 4.5)] {
            c.clear(.black); g.clear()
            c.fillDisc(center: center, radius: r, ink)
            g.fillDisc(center: center, radius: r, 1)
            for y in 0..<10 { for x in 0..<12 { #expect((c.color(x, y) == ink) == (g.value(x, y) == 1)) } }
        }
        // And the line the pixels Canvas.line lights.
        for (a, b) in [(Vec2(0, 0), Vec2(11.9, 9.9)), (Vec2(10, 2), Vec2(-4, 7)), (Vec2(3, 3), Vec2(3, 3))] {
            c.clear(.black); g.clear()
            c.line(from: a, to: b, ink)
            g.line(from: a, to: b, 1)
            for y in 0..<10 { for x in 0..<12 { #expect((c.color(x, y) == ink) == (g.value(x, y) == 1)) } }
        }
    }
}

@Suite struct EnvironmentTests {
    @Test func theClockFollowsTheWallUntilPinned() {
        let env = AmbientEnvironment()
        #expect(abs(env.now.timeIntervalSinceNow) < 5)
        #expect(env.temperatureText == nil)
        let pinned = Date(timeIntervalSince1970: 1_700_000_000)
        env.now = pinned
        env.temperatureText = "54°F"
        #expect(env.now == pinned)
        #expect(env.temperatureText == "54°F")
        env.followWallClock()
        #expect(abs(env.now.timeIntervalSinceNow) < 5)
        #expect(AmbientEnvironment.shared === AmbientEnvironment.shared)
    }
}

@Suite struct CanvasTests {
    @Test func ditherIsExactAtTheEnds() {
        let c = Canvas(size: PixelSize(width: 16, height: 16))
        let f = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: 256)
        defer { f.deallocate() }
        c.clear(0)
        c.dither(into: f)
        #expect(f.allSatisfy { $0 == 0 })
        c.clear(1)
        c.dither(into: f)
        #expect(f.allSatisfy { $0 == 255 })
        c.clear(0.5)
        c.dither(into: f)
        #expect(f.filter { $0 == 255 }.count == 128)
    }

    @Test func plottingOffTheCanvasOrAtNonsenseIsHarmless() {
        let c = Canvas(size: PixelSize(width: 4, height: 4))
        c.plot(-1, 0, 1)
        c.plot(0, 99, 1)
        c.plot(Vec2(.nan, .infinity), 1)
        c.fillDisc(center: Vec2(1000, 1000), radius: 3, 1)
        c.fillDisc(center: Vec2(-50, 2), radius: 2, 1)
        #expect(c.pixels.allSatisfy { $0 == 0 })
    }

    /// Ladder round 1, F5: a line or ring at a non-finite point or radius draws nothing (it used to trap
    /// in `Int(_:)`), and one absurdly long or wide is sampled at most a million times (it used to spin),
    /// exactly as `ColorCanvas.line` already did.
    @Test(.timeLimit(.minutes(1))) func linesAndRingsAtNonsenseNeitherTrapNorSpin() {
        let c = Canvas(size: PixelSize(width: 8, height: 8))
        for (a, b) in [(Vec2(.nan, 1), Vec2(2, 2)), (Vec2(1, 1), Vec2(.infinity, 2)), (Vec2(-.infinity, 0), Vec2(3, .nan))] {
            c.line(from: a, to: b, 1)
        }
        for (center, r) in [(Vec2(4, 4), Double.infinity), (Vec2(.nan, 4), 3.0), (Vec2(4, .infinity), 2.0), (Vec2(4, 4), .nan)] {
            c.ring(center: center, radius: r, 1)
        }
        #expect(c.pixels.allSatisfy { $0 == 0 })
        // These would take longer than the age of the universe at one sample a pixel (the time limit).
        c.line(from: Vec2(-1e300, 3), to: Vec2(1e300, 3), 1)
        c.ring(center: Vec2(4, 4), radius: 1e300, 1)
        c.line(from: Vec2(0, 0), to: Vec2(1e15, 1e15), 1)
        // And a sensible one still draws.
        c.clear()
        c.line(from: Vec2(0, 0), to: Vec2(7, 7), 1)
        c.ring(center: Vec2(4, 4), radius: 3, 1)
        #expect(c.value(0, 0) == 1 && c.value(7, 7) == 1 && c.value(7, 4) == 1)
    }

    @Test func lightenNeverAccumulates() {
        let c = Canvas(size: PixelSize(width: 2, height: 2))
        for _ in 0..<10 { c.plot(0, 0, 0.3, .lighten) }
        #expect(c.value(0, 0) == 0.3)
    }
}

@Suite struct ConfigTests {
    static let committed = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("ambient.json")

    @Test func theCommittedConfigLoadsAndNamesOnlyRealScenes() {
        let (config, problem) = AmbientConfig.load(Self.committed)
        #expect(problem == nil)
        #expect(!config.scenes.isEmpty)
        for s in config.scenes { #expect(SceneRegistry.type(named: s.name) != nil, "unregistered scene \(s.name)") }
        #expect(config.fps <= 15)
    }

    @Test func missingKeysKeepDefaultsAndUnknownScenesAreSkipped() throws {
        let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"scenes":[{"name":"nope","weight":3}]}"#.utf8))
        #expect(c.fps == AmbientConfig().fps)
        #expect(c.rotateMinutes == 10 && c.dissolveSeconds == 3 && c.pixelScale == 3)
        let koiOnly = SceneCatalog(types: [KoiPond.self])
        #expect(c.playable(in: koiOnly) == [SceneWeight(name: "koi", weight: 1)])
        #expect(!c.playable.contains { $0.name == "nope" })
        #expect(!c.roster.contains { $0.name == "nope" })
    }

    /// The ant farm left the registry (VX-1035): a config that still names it — her file, an older
    /// default — loads, plays everything else, and never builds it, even asked for by name.
    @Test func aConfigThatStillNamesTheRemovedAntsIsHarmless() throws {
        #expect(SceneRegistry.type(named: "ants") == nil)
        let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"""
        {"scenes": [{"name": "ants", "weight": 5, "minutes": 2}, {"name": "koi", "weight": 2}]}
        """#.utf8))
        #expect(!c.roster.contains { $0.name == "ants" })
        #expect(!c.playable.contains { $0.name == "ants" })
        #expect(c.playable.map(\.name) == SceneRegistry.all.map { $0.name })
        let d = Director(size: PixelSize(width: 144, height: 94), config: c, seed: 3, start: "ants", catalog: testCatalog)
        #expect(d.currentName != "ants")
        d.step(dt: 0.1)
    }

    @Test func aRegisteredSceneTheConfigDoesNotNamePlaysAtWeightOne() throws {
        #expect(AmbientConfig().playable(in: testCatalog) == [
            SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 1), SceneWeight(name: "test-grey", weight: 1),
        ])
        let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"scenes":[{"name":"test-color","weight":4,"minutes":2.5}]}"#.utf8))
        #expect(c.roster(in: testCatalog) == [
            SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 4, minutes: 2.5), SceneWeight(name: "test-grey", weight: 1),
        ])
        #expect(c.playable(in: testCatalog) == c.roster(in: testCatalog))
        // The real registry: every registered scene is on the roster exactly once, playable by default.
        #expect(AmbientConfig().roster.map(\.name) == SceneRegistry.all.map { $0.name })
        #expect(AmbientConfig().playable.map(\.name) == SceneRegistry.all.map { $0.name })
        #expect(AmbientConfig().roster.allSatisfy { $0.weight == 1 && $0.minutes == nil })
    }

    @Test func weightZeroTurnsASceneOffAndKoiIsTheFloor() throws {
        var c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"scenes":[{"name":"koi","weight":0},{"name":"test-grey","weight":-2}]}"#.utf8))
        #expect(c.playable(in: testCatalog) == [SceneWeight(name: "test-color", weight: 1)])
        #expect(c.roster(in: testCatalog).map(\.weight) == [0, 1, 0])
        c.set(SceneWeight(name: "test-color", weight: 0))
        c.set(SceneWeight(name: "koi", weight: 0, minutes: 7))
        #expect(c.playable(in: testCatalog) == [SceneWeight(name: "koi", weight: 1, minutes: 7)])
    }

    @Test func minutesOverrideRotateMinutesPerScene() throws {
        let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"""
        {"rotateMinutes": 12, "scenes": [{"name":"koi","minutes":3}, {"name":"test-color","weight":2}, {"name":"test-grey","minutes":0}, {"name":"x","minutes":-4}]}
        """#.utf8))
        #expect(c.scenes[0] == SceneWeight(name: "koi", weight: 1, minutes: 3)) // no weight said = weight 1
        #expect(c.minutes(for: "koi") == 3)
        #expect(c.minutes(for: "test-color") == 12)
        #expect(c.minutes(for: "test-grey") == 0)
        #expect(c.minutes(for: "x") == 0)
        #expect(c.minutes(for: "never-named") == 12)
        #expect(SceneWeight(name: "a", weight: .nan, minutes: .infinity) == SceneWeight(name: "a", weight: 0, minutes: nil))
    }

    @Test func setReplacesAddsAndLeavesOneEntryPerScene() {
        var c = AmbientConfig()
        c.scenes = [SceneWeight(name: "a", weight: 1), SceneWeight(name: "b", weight: 2), SceneWeight(name: "a", weight: 3)]
        c.set(SceneWeight(name: "a", weight: 5, minutes: 1))
        #expect(c.scenes == [SceneWeight(name: "a", weight: 5, minutes: 1), SceneWeight(name: "b", weight: 2)])
        c.set(SceneWeight(name: "c", weight: 0))
        #expect(c.scenes.map(\.name) == ["a", "b", "c"])
        c.set(SceneWeight(name: "b", weight: 2))
        #expect(c.scenes.count == 3)
    }

    static func scratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-config-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func theUsersConfigLayersOverTheDefault() throws {
        let dir = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: dir) }
        let base = dir.appendingPathComponent("ambient.json"), user = dir.appendingPathComponent("user/config.json")
        try Data(#"""
        {"fps": 10, "rotateMinutes": 8, "dissolveSeconds": 2,
         "scenes": [{"name":"koi","weight":2,"minutes":20}, {"name":"test-grey","weight":0}]}
        """#.utf8).write(to: base)

        // No user file yet: the default alone, and no complaint.
        var (c, problems) = AmbientConfig.load(default: base, user: user)
        #expect(problems.isEmpty)
        #expect(c.fps == 10 && c.rotateMinutes == 8 && c.dissolveSeconds == 2 && c.pixelScale == 3)
        #expect(c.scenes == [SceneWeight(name: "koi", weight: 2, minutes: 20), SceneWeight(name: "test-grey", weight: 0)])

        // The user's keys win; its scene entries change only the fields they have (R-997-9: her file is
        // sparse), and every scene it does not name stays as the default says.
        try FileManager.default.createDirectory(at: user.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"rotateMinutes": 3, "fps": 99, "scenes": [{"name":"koi","weight":5}, {"name":"test-color","weight":1,"minutes":1.5}]}"#.utf8).write(to: user)
        (c, problems) = AmbientConfig.load(default: base, user: user)
        #expect(problems.isEmpty)
        #expect(c.rotateMinutes == 3 && c.fps == 30 && c.dissolveSeconds == 2)
        #expect(c.scenes == [SceneWeight(name: "koi", weight: 5, minutes: 20), SceneWeight(name: "test-grey", weight: 0),
                             SceneWeight(name: "test-color", weight: 1, minutes: 1.5)])
        #expect(c.minutes(for: "koi") == 20)
        #expect(c.playable(in: testCatalog).map(\.name) == ["koi", "test-color"])

        // `"minutes": null` hands a scene back to the usual minutes; an entry with no weight keeps the
        // weight below it (here the default's 0).
        try Data(#"{"scenes": [{"name":"koi","minutes":null}, {"name":"test-grey","minutes":4}]}"#.utf8).write(to: user)
        (c, problems) = AmbientConfig.load(default: base, user: user)
        #expect(problems.isEmpty)
        #expect(c.scenes == [SceneWeight(name: "koi", weight: 2), SceneWeight(name: "test-grey", weight: 0, minutes: 4)])
        #expect(c.minutes(for: "koi") == 8)

        // A user file that cannot be read is skipped and named; the default still stands.
        try Data("{ not json".utf8).write(to: user)
        (c, problems) = AmbientConfig.load(default: base, user: user)
        #expect(problems.count == 1 && problems[0].contains(user.path))
        #expect(c.rotateMinutes == 8 && c.scenes.count == 2)

        // A default that is missing is a problem; no files at all is the built-in defaults.
        (c, problems) = AmbientConfig.load(default: dir.appendingPathComponent("gone.json"), user: nil)
        #expect(problems.count == 1 && c == AmbientConfig())
        (c, problems) = AmbientConfig.load(default: nil, user: nil)
        #expect(problems.isEmpty && c == AmbientConfig())
    }

    @Test func saveWritesAFileTheLoadReadsBack() throws {
        let dir = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: dir) }
        let user = dir.appendingPathComponent("Application Support/Ambient/config.json") // the folder is made
        // A config is saved over the defaults it was read over: c starts as the app's does, from the repo's
        // file (which carries the default order since VX-1035 — a config built from nothing has none, and
        // read back over that file it would play the file's order, not its own).
        var c = AmbientConfig.load(default: Self.committed, user: nil).config
        c.fps = 8
        c.rotateMinutes = 6
        c.dissolveSeconds = 1.5
        c.set(SceneWeight(name: "koi", weight: 3, minutes: 15))
        c.set(SceneWeight(name: "test-color", weight: 0))
        // Over the built-in defaults (no `over:` given), it reads back as saved, alone…
        try c.save(to: user)
        #expect(AmbientConfig.load(user) == (c, nil) as (AmbientConfig, String?))
        // …and over the repo's default file, saved over that file, it reads back as saved there too.
        let committed = AmbientConfig.load(default: Self.committed, user: nil).config
        try c.save(to: user, over: committed)
        let layered = AmbientConfig.load(default: Self.committed, user: user)
        #expect(layered.problems.isEmpty && layered.config == c)
        // What is on disk is the documented shape, holding only what differs from the defaults: no
        // `pixelScale` (still the default's 3), and an unchanged field inside a scene is simply absent.
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: user)) as? [String: Any])
        #expect(Set(json.keys) == ["fps", "rotateMinutes", "dissolveSeconds", "scenes"])
        let scenes = try #require(json["scenes"] as? [[String: Any]])
        #expect(scenes.count == 2)
        #expect(scenes[0]["name"] as? String == "koi" && scenes[0]["minutes"] as? Double == 15 && scenes[0]["weight"] as? Double == 3)
        #expect(scenes[1]["name"] as? String == "test-color" && scenes[1]["weight"] as? Double == 0)
        #expect(scenes[1].keys.contains("minutes") == false)
        // Saving again replaces the file.
        c.rotateMinutes = 1
        try c.save(to: user, over: committed)
        #expect(AmbientConfig.load(user).0.rotateMinutes == 1)
    }

    @Test func theUsersConfigLivesInApplicationSupport() {
        let path = AmbientConfig.userConfigURL.path
        #expect(path.hasSuffix("/Library/Application Support/Ambient/config.json"))
        #expect(path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.path))
    }

    @Test func absurdValuesAreClamped() throws {
        let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"fps":500,"pixelScale":0}"#.utf8))
        #expect(c.fps == 30)
        #expect(c.pixelScale == 1)
    }
}

/// Her file is sparse (R-997-9, "saving settings shouldn't lock those in"): a save writes only what
/// differs from the default layer, so whatever she left alone keeps following the default file.
@Suite struct SparseConfigTests {
    static let base = #"""
    {"fps": 12, "pixelScale": 3, "rotateMinutes": 10, "dissolveSeconds": 3,
     "scenes": [{"name":"koi","weight":1}, {"name":"test-color","weight":2,"minutes":20}]}
    """#

    /// A scratch folder with the default file (`ambient.json`) and where her file goes.
    struct Files {
        let dir: URL
        var base: URL { dir.appendingPathComponent("ambient.json") }
        var user: URL { dir.appendingPathComponent("Ambient/config.json") }
        init(_ defaultFile: String = SparseConfigTests.base) throws {
            dir = try ConfigTests.scratch()
            try writeDefaults(defaultFile)
        }
        func writeDefaults(_ text: String) throws { try Data(text.utf8).write(to: base) }
        var defaults: AmbientConfig { AmbientConfig.load(default: base, user: nil).config }
        /// What the app runs on: the default file with hers over it.
        func load() -> AmbientConfig {
            let (c, problems) = AmbientConfig.load(default: base, user: user)
            #expect(problems.isEmpty)
            return c
        }
        func json() throws -> [String: Any] {
            try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: user)) as? [String: Any])
        }
        func scenes() throws -> [[String: Any]] { try json()["scenes"] as? [[String: Any]] ?? [] }
        func remove() { try? FileManager.default.removeItem(at: dir) }
    }

    @Test func aSaveWritesOnlyWhatDiffersAndReadsBackWhole() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        c.dissolveSeconds = 5
        c.setOn("test-grey", false, onWeight: 1, in: testCatalog)
        c.setMinutes("koi", 4, in: testCatalog)
        try c.save(to: f.user, over: f.defaults)

        #expect(Set(try f.json().keys) == ["dissolveSeconds", "scenes"]) // fps, pixelScale, rotateMinutes untouched
        let scenes = try f.scenes()
        #expect(scenes.map { $0["name"] as? String } == ["koi", "test-grey"]) // test-color untouched
        #expect(Set(scenes[0].keys) == ["name", "minutes"] && scenes[0]["minutes"] as? Double == 4) // koi's weight untouched
        #expect(Set(scenes[1].keys) == ["name", "weight"] && scenes[1]["weight"] as? Double == 0)
        #expect(f.load() == c)
    }

    @Test func savingNothingChangedWritesAnEmptyFile() throws {
        let f = try Files()
        defer { f.remove() }
        try f.defaults.save(to: f.user, over: f.defaults)
        #expect(try String(contentsOf: f.user, encoding: .utf8) == "{}\n")
        #expect(f.load() == f.defaults)
    }

    @Test func whatSheLeftAloneFollowsTheDefaultsWhenTheyChange() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        c.dissolveSeconds = 5
        c.setMinutes("koi", 4, in: testCatalog)
        try c.save(to: f.user, over: f.defaults)

        try f.writeDefaults(#"""
        {"fps": 20, "pixelScale": 4, "rotateMinutes": 7, "dissolveSeconds": 1,
         "scenes": [{"name":"koi","weight":3,"minutes":9}, {"name":"test-color","weight":0}]}
        """#)
        let later = f.load()
        #expect(later.fps == 20 && later.pixelScale == 4 && later.rotateMinutes == 7) // the new defaults
        #expect(later.dissolveSeconds == 5)                                            // hers
        #expect(later.minutes(for: "koi") == 4)                                        // hers
        #expect(later.standing("koi").weight == 3)                                     // the new default
        #expect(!later.isOn("test-color", in: testCatalog))                            // the new default
        #expect(later.minutes(for: "test-color") == 7)
    }

    @Test func aValueSetBackToItsDefaultIsTheDefaultAgain() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        c.fps = 20
        c.pixelScale = 5
        try c.save(to: f.user, over: f.defaults)
        #expect(Set(try f.json().keys) == ["fps", "pixelScale"])
        c.fps = 12
        c.pixelScale = 3
        try c.save(to: f.user, over: f.defaults)
        #expect(try String(contentsOf: f.user, encoding: .utf8) == "{}\n")
        try f.writeDefaults(#"{"fps": 15, "pixelScale": 4}"#)
        #expect(f.load().fps == 15 && f.load().pixelScale == 4)
    }

    @Test func aSceneSheTurnedOffStaysOffWhateverTheDefaultsSayLater() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        c.setOn("test-color", false, onWeight: 2, in: testCatalog)
        try c.save(to: f.user, over: f.defaults)

        try f.writeDefaults(#"{"scenes": [{"name":"test-color","weight":5,"minutes":30}]}"#)
        let later = f.load()
        #expect(!later.isOn("test-color", in: testCatalog))
        #expect(later.minutes(for: "test-color") == 30) // its minutes she never touched: the default's

        // Turned back on, it comes back at the default's weight — and is no longer named in her file.
        var back = later
        back.setOn("test-color", true, onWeight: f.defaults.standing("test-color").weight, in: testCatalog)
        try back.save(to: f.user, over: f.defaults)
        #expect(try String(contentsOf: f.user, encoding: .utf8) == "{}\n")
        #expect(f.load().standing("test-color").weight == 5)
    }

    @Test func clearingAScenesMinutesOverTheDefaultsWritesNull() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        #expect(c.minutes(for: "test-color") == 20)
        c.setMinutes("test-color", nil, in: testCatalog) // "the usual time"
        try c.save(to: f.user, over: f.defaults)
        let entry = try #require(try f.scenes().first)
        #expect(entry["name"] as? String == "test-color" && entry["minutes"] is NSNull && entry["weight"] == nil)
        #expect(f.load() == c)
        #expect(f.load().minutes(for: "test-color") == 10)
    }

    @Test func aSceneTheDefaultsNameButHerConfigLacksIsWrittenAsTheUnnamedScene() throws {
        // Her config is normally read over the defaults, so it names whatever they name; built by hand
        // without an entry, the scene is what an unnamed scene is (weight 1, the usual minutes).
        let defaults = try JSONDecoder().decode(AmbientConfig.self, from: Data(Self.base.utf8))
        var c = defaults
        c.scenes.removeAll { $0.name == "test-color" }
        let layer = c.layer(over: defaults)
        #expect(layer.scenes == [AmbientConfig.ScenePatch(name: "test-color", weight: 1, minutes: .some(nil))])
        var back = defaults
        back.apply(layer)
        #expect(back.standing("test-color") == SceneWeight(name: "test-color", weight: 1))
    }

    @Test func anEntryForASceneThisBuildDoesNotKnowIsKept() throws {
        let f = try Files()
        defer { f.remove() }
        var c = f.defaults
        c.set(SceneWeight(name: "from-another-branch", weight: 0))
        try c.save(to: f.user, over: f.defaults)
        #expect(f.load().standing("from-another-branch").weight == 0)
        #expect(!f.load().roster(in: testCatalog).contains { $0.name == "from-another-branch" })
    }

    /// The file the last build wrote: the whole config, every key and every scene entry it held.
    @Test func aWholeFileFromTheLastBuildLoadsAsItDidAndStopsPinningAtTheNextSave() throws {
        let f = try Files()
        defer { f.remove() }
        var old = f.defaults
        old.dissolveSeconds = 5
        old.setOn("test-grey", false, onWeight: 1, in: testCatalog)
        // The first build knew five keys (VX-1035 added `order`, `shuffle` and `speed`, and X2a `advance`):
        // its whole file is today's whole encoding without those four.
        var whole = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        for key in ["order", "shuffle", "speed", "advance"] { #expect(whole.removeValue(forKey: key) != nil) }
        try FileManager.default.createDirectory(at: f.user.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: whole, options: [.prettyPrinted, .sortedKeys]).write(to: f.user)
        #expect(Set(try f.json().keys) == ["fps", "pixelScale", "rotateMinutes", "dissolveSeconds", "scenes"])

        // It loads exactly as it did.
        var c = f.load()
        #expect(c == old)

        // Her next change saves sparse: the values that equal the defaults are no longer written…
        c.rotateMinutes = 6
        try c.save(to: f.user, over: f.defaults)
        #expect(Set(try f.json().keys) == ["dissolveSeconds", "rotateMinutes", "scenes"])
        #expect(try f.scenes().map { $0["name"] as? String } == ["test-grey"])

        // …so they follow the defaults from then on.
        try f.writeDefaults(#"{"fps": 20, "pixelScale": 4, "scenes": [{"name":"koi","weight":1,"minutes":2}]}"#)
        let later = f.load()
        #expect(later.fps == 20 && later.pixelScale == 4 && later.minutes(for: "koi") == 2)
        #expect(later.dissolveSeconds == 5 && later.rotateMinutes == 6 && !later.isOn("test-grey", in: testCatalog))
    }
}

@Suite struct PickerTests {
    @Test func oneSceneIsAlwaysPicked() {
        var rng = SplitMix64(seed: 1)
        let one = [SceneWeight(name: "koi", weight: 1)]
        #expect(ScenePicker.pick(from: one, excluding: "koi", using: &rng) == "koi")
    }

    @Test func rotationNeverRepeatsWhenThereIsAChoice() {
        var rng = SplitMix64(seed: 2)
        let two = [SceneWeight(name: "a", weight: 1), SceneWeight(name: "b", weight: 5)]
        for _ in 0..<200 { #expect(ScenePicker.pick(from: two, excluding: "b", using: &rng) == "a") }
    }

    @Test func weightsShapeThePicks() {
        var rng = SplitMix64(seed: 3)
        let s = [SceneWeight(name: "a", weight: 1), SceneWeight(name: "b", weight: 3), SceneWeight(name: "z", weight: 0)]
        var counts: [String: Int] = [:]
        for _ in 0..<8000 { counts[ScenePicker.pick(from: s, excluding: nil, using: &rng), default: 0] += 1 }
        #expect(counts["z"] == nil)
        let share = Double(counts["b", default: 0]) / 8000
        #expect(abs(share - 0.75) < 0.03)
    }
}

@Suite struct DirectorTests {
    let size = PixelSize(width: 144, height: 94)
    /// These pins were written when koi was the only scene; they name it so the registry can grow.
    let koiOnly = SceneCatalog(types: [KoiPond.self])

    @Test func theSameSeedRendersTheSameFrames() {
        let a = Director(size: size, config: AmbientConfig(), seed: 42, catalog: koiOnly)
        let b = Director(size: size, config: AmbientConfig(), seed: 42, catalog: koiOnly)
        for _ in 0..<30 { a.step(dt: 1.0 / 12); b.step(dt: 1.0 / 12) }
        #expect(Array(a.frame) == Array(b.frame))
    }

    @Test func framesAreOneBit() {
        let d = Director(size: size, config: AmbientConfig(), seed: 7, catalog: koiOnly)
        for _ in 0..<12 { d.step(dt: 1.0 / 12) }
        #expect(d.frame.allSatisfy { $0 == 0 || $0 == 255 })
        #expect(d.frame.contains(255))
    }

    @Test func nextDissolvesAndSettles() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        let d = Director(size: size, config: cfg, seed: 9, catalog: koiOnly)
        d.step(dt: 0.1)
        d.next()
        #expect(d.isDissolving)
        for _ in 0..<15 { d.step(dt: 0.1) }
        #expect(!d.isDissolving)
        #expect(d.currentName == KoiPond.name)
    }

    @Test func rotationFiresOnTheClockButNotWhenStaying() {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0.05 // 3 s
        cfg.dissolveSeconds = 0.5
        let rotating = Director(size: size, config: cfg, seed: 1, catalog: koiOnly)
        let staying = Director(size: size, config: cfg, seed: 1, stay: true, catalog: koiOnly)
        var sawRotation = false
        for _ in 0..<40 {
            rotating.step(dt: 0.1)
            staying.step(dt: 0.1)
            sawRotation = sawRotation || rotating.isDissolving
            #expect(!staying.isDissolving)
        }
        #expect(sawRotation)
    }

    /// The existing koi is byte-identical: these are the 1-bit frames of the seed commit (454d224),
    /// hashed there before the contract landed.
    @Test(arguments: [(UInt64(42), 144, 94, 30, UInt64(0xf077_0e9b_5308_25a6)),
                      (7, 576, 373, 120, 0xf7cc_dd2e_c7de_43dd),
                      (1, 490, 319, 600, 0xa76b_8cb6_7443_c3ce)])
    func koiRendersAsItDidAtTheSeedCommit(seed: UInt64, w: Int, h: Int, steps: Int, hash: UInt64) {
        let d = Director(size: PixelSize(width: w, height: h), config: AmbientConfig(), seed: seed, start: "koi", stay: true)
        for _ in 0..<steps { d.step(dt: 1.0 / 12) }
        #expect(fnv1a(d.frame) == hash)
        for i in 0..<d.size.count { #expect(d.frame32[i] == (d.frame[i] == 255 ? 0xFFFF_FFFF : 0xFF00_0000)) }
    }

    @Test func aKoiToKoiDissolveIsAsItWasAtTheSeedCommit() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        // Koi alone, whatever the registry holds: the pin is a koi-to-koi dissolve.
        let d = Director(size: size, config: cfg, seed: 9, catalog: SceneCatalog(types: [KoiPond.self]))
        d.step(dt: 0.1)
        d.next()
        for _ in 0..<5 { d.step(dt: 0.1) }
        #expect(d.isDissolving)
        #expect(fnv1a(d.frame) == 0x36f2_333c_1ed8_6484)
    }

    /// A 1-bit scene's frame32 is today's dither, bit for bit: the scene run by hand beside the Director
    /// (same seed, same stepping), dithered the old way.
    @Test func aOneBitFrame32IsTheOldDitherBitForBit() {
        let d = Director(size: size, config: AmbientConfig(), seed: 42, start: "koi", stay: true)
        var rng = SplitMix64(seed: 42)
        let pond = KoiPond(size: size, seed: rng.next())
        let canvas = Canvas(size: size)
        let old = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { old.deallocate() }
        for step in 0..<48 {
            d.step(dt: 1.0 / 12)
            Director.advance(pond, 1.0 / 12)
            // Drawn every step, as the Director draws it (the pond refreshes its caches while drawing).
            canvas.clear()
            pond.draw(into: canvas)
            guard step % 6 == 5 else { continue }
            canvas.dither(into: old)
            #expect(old.contains(255) && old.contains(0))
            var differing = 0
            for i in 0..<size.count {
                if d.frame32[i] != (old[i] == 255 ? 0xFFFF_FFFF : 0xFF00_0000) { differing += 1 }
                if d.frame[i] != old[i] { differing += 1 }
            }
            #expect(differing == 0)
        }
    }

    @Test func aColorSceneReachesTheFrameAsPainted() {
        let d = Director(size: size, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        #expect(d.currentName == "test-color")
        var time = 0.0
        for _ in 0..<30 {
            d.step(dt: 0.1)
            time += 0.1
        }
        var seen = Set<UInt32>()
        for y in [0, size.height / 2, size.height - 1] {
            for x in 0..<size.width {
                let want = TestColorScene.band(x: x, time: time, width: size.width)
                #expect(d.frame32[y * size.width + x] == want.packed)
                seen.insert(d.frame32[y * size.width + x])
            }
        }
        #expect(seen == Set(TestColorScene.palette.map(\.packed)))
        // The 1-bit view of a colour frame is still strictly black and white.
        #expect(d.frame.allSatisfy { $0 == 0 || $0 == 255 })
        #expect(d.frame.contains(255) && d.frame.contains(0))
    }

    @Test func aSceneWithOnlyTheRequiredMethodsRuns() {
        let d = Director(size: size, config: AmbientConfig(), seed: 4, start: "test-grey", stay: true, catalog: testCatalog)
        d.pointerMoved(x: 3, y: 3)
        d.pointerClicked(x: 3, y: 3)
        d.pointerLeft()
        d.step(dt: 0.1)
        #expect(!TestGreyScene.isColor)
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
        #expect(d.frame32.filter { $0 == 0xFFFF_FFFF }.count == size.count / 2)
    }

    @Test func thePointerReachesTheCurrentScene() {
        let d = Director(size: size, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        func at(_ x: Int, _ y: Int) -> UInt32 { d.frame32[y * size.width + x] }
        d.pointerMoved(x: 10.7, y: 20.2)
        d.pointerClicked(x: 30, y: 40)
        d.pointerMoved(x: .nan, y: 1)
        d.pointerClicked(x: 1, y: .infinity)
        d.step(dt: 0.1)
        #expect(at(10, 20) == TestColorScene.pointerColor.packed)
        #expect(at(30, 40) == TestColorScene.clickColor.packed)
        d.pointerLeft()
        d.step(dt: 0.1)
        #expect(at(10, 20) != TestColorScene.pointerColor.packed)
        #expect(at(30, 40) == TestColorScene.clickColor.packed)
    }

    @Test func theDissolveCrossesFromOneBitToColour() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        cfg.scenes = [SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 1), SceneWeight(name: "test-grey", weight: 0)]
        let d = Director(size: size, config: cfg, seed: 9, start: "koi", catalog: testCatalog)
        let palette = Set(TestColorScene.palette.map(\.packed))
        d.step(dt: 0.1)
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
        d.next()
        for _ in 0..<5 { d.step(dt: 0.1) }
        #expect(d.isDissolving && d.currentName == "koi")
        let coloured = d.frame32.filter { palette.contains($0) }.count
        #expect(coloured > size.count / 4 && coloured < size.count * 3 / 4)
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF || palette.contains($0) })
        for _ in 0..<8 { d.step(dt: 0.1) }
        #expect(!d.isDissolving && d.currentName == "test-color")
        #expect(d.frame32.allSatisfy { palette.contains($0) })
        // And back again.
        d.next()
        for _ in 0..<12 { d.step(dt: 0.1) }
        #expect(d.currentName == "koi")
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
    }

    /// The colour path end to end: scene → Director → image → PNG file → decoded pixels.
    @Test func aColourFrameSurvivesThePNG() throws {
        let small = PixelSize(width: 24, height: 10)
        let d = Director(size: small, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        d.step(dt: 0.1)
        let scale = 2
        let img = try #require(FrameImage.rgb(d.frame32, size: small, scale: scale))
        #expect(img.width == 48 && img.height == 20)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-test-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, img, nil)
        #expect(CGImageDestinationFinalize(dest))
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let back = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var px = [UInt32](repeating: 0, count: 48 * 20)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try px.withUnsafeMutableBytes { raw in
            let ctx = try #require(CGContext(data: raw.baseAddress, width: 48, height: 20, bitsPerComponent: 8, bytesPerRow: 48 * 4, space: space,
                                             bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
            ctx.interpolationQuality = .none
            ctx.draw(back, in: CGRect(x: 0, y: 0, width: 48, height: 20))
        }
        for y in 0..<20 {
            for x in 0..<48 {
                #expect(px[y * 48 + x] | 0xFF00_0000 == d.frame32[(y / scale) * small.width + x / scale])
            }
        }
    }

    /// Steps the Director in tenths of a second until it starts dissolving; the seconds that took.
    static func secondsUntilItRotates(_ d: Director, limit: Double = 30) -> Double? {
        var t = 0.0
        while t < limit {
            d.step(dt: 0.1)
            t += 0.1
            if d.isDissolving { return t }
        }
        return nil
    }

    static func settle(_ d: Director) {
        for _ in 0..<100 where d.isDissolving { d.step(dt: 0.1) }
    }

    @Test func eachScenePlaysForItsOwnMinutes() throws {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0.1 // 6 s
        cfg.dissolveSeconds = 0.3
        cfg.scenes = [SceneWeight(name: "test-color", weight: 1, minutes: 0.03), // 1.8 s
                      SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-grey", weight: 0)]
        let d = Director(size: size, config: cfg, seed: 3, start: "test-color", catalog: testCatalog)
        let first = try #require(Self.secondsUntilItRotates(d))
        #expect(abs(first - 1.8) < 0.15, "test-color left after \(first) s")
        Self.settle(d)
        #expect(d.currentName == "koi")
        let second = try #require(Self.secondsUntilItRotates(d))
        #expect(abs(second - 6) < 0.15, "koi left after \(second) s")
        Self.settle(d)
        #expect(d.currentName == "test-color")
        let third = try #require(Self.secondsUntilItRotates(d))
        #expect(abs(third - 1.8) < 0.15)
    }

    @Test func aSceneWithZeroMinutesStaysUntilAsked() {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0.02
        cfg.dissolveSeconds = 0.2
        cfg.scenes = [SceneWeight(name: "test-color", weight: 1, minutes: 0), SceneWeight(name: "test-grey", weight: 1)]
        let d = Director(size: size, config: cfg, seed: 3, start: "test-color", catalog: testCatalog)
        #expect(Self.secondsUntilItRotates(d, limit: 20) == nil)
        d.next()
        #expect(d.isDissolving)
        Self.settle(d)
        #expect(d.currentName != "test-color")
        // …and the scene it went to is on the config's clock again.
        #expect(Self.secondsUntilItRotates(d, limit: 20) != nil)
    }

    @Test func aNewConfigTakesEffectWhileRunning() throws {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0
        cfg.dissolveSeconds = 0.2
        let d = Director(size: size, config: cfg, seed: 3, start: "test-color", catalog: testCatalog)
        #expect(Self.secondsUntilItRotates(d, limit: 5) == nil)
        cfg.set(SceneWeight(name: "test-color", weight: 1, minutes: 0.1)) // 6 s, 5 already played
        cfg.set(SceneWeight(name: "koi", weight: 0))
        d.config = cfg
        let t = try #require(Self.secondsUntilItRotates(d))
        #expect(abs(t - 1) < 0.15)
        Self.settle(d)
        #expect(d.currentName == "test-grey") // koi was switched off in the new config
    }

    /// Ladder round 1, F4: a scene she turns off never lands. Turned off while it is dissolving in, the
    /// Director picks another to dissolve to; turned off while it is on screen, it moves on at once.
    @Test func aSceneTurnedOffWhileDissolvingInNeverLands() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        cfg.rotateMinutes = 0
        cfg.scenes = [SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 1), SceneWeight(name: "test-grey", weight: 0)]
        let d = Director(size: size, config: cfg, seed: 9, start: "koi", catalog: testCatalog)
        d.step(dt: 0.1)
        d.next()
        #expect(d.incomingName == "test-color") // the only other scene on
        for _ in 0..<4 { d.step(dt: 0.1) }
        cfg.scenes = [SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 0), SceneWeight(name: "test-grey", weight: 1)]
        d.config = cfg
        #expect(d.isDissolving && d.incomingName == "test-grey")
        Self.settle(d)
        #expect(d.currentName == "test-grey")
        // With nothing else on, the scene on screen dissolves into a fresh copy of itself instead.
        d.next()
        #expect(d.incomingName == "koi")
        cfg.scenes = [SceneWeight(name: "koi", weight: 0), SceneWeight(name: "test-color", weight: 0), SceneWeight(name: "test-grey", weight: 1)]
        d.config = cfg
        #expect(d.incomingName == "test-grey")
        Self.settle(d)
        #expect(d.currentName == "test-grey")
    }

    @Test func aSceneTurnedOffOnScreenMovesOnAtOnce() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 0.3
        cfg.rotateMinutes = 0
        let d = Director(size: size, config: cfg, seed: 4, start: "test-color", catalog: testCatalog)
        d.step(dt: 0.1)
        #expect(!d.isDissolving)
        // Turning off another scene changes nothing on screen.
        cfg.set(SceneWeight(name: "koi", weight: 0))
        d.config = cfg
        #expect(!d.isDissolving && d.currentName == "test-color")
        cfg.set(SceneWeight(name: "test-color", weight: 0))
        d.config = cfg
        #expect(d.isDissolving && d.incomingName == "test-grey")
        Self.settle(d)
        #expect(d.currentName == "test-grey")
    }

    /// Ladder round 2, R2-1: a new pixel size builds a new Director (the host's `rebuildPicture`), and
    /// the scene on screen carries over by name only while the config still plays it. She turns off the
    /// scene on screen and, while it dissolves away, steps the pixel size: the new Director must not start
    /// on the scene she just turned off (it used to, and played it for its full minutes).
    @Test func aNewPixelSizeMidDissolveAwayFromATurnedOffSceneNeverLandsIt() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        cfg.rotateMinutes = 0 // nothing rotates by itself: what the rebuild starts on is what stays
        let d = Director(size: size, config: cfg, seed: 9, start: "test-color", catalog: testCatalog)
        d.step(dt: 0.1)
        cfg.set(SceneWeight(name: "test-color", weight: 0))
        d.config = cfg
        #expect(d.isDissolving && d.currentName == "test-color") // dissolving away from it
        for _ in 0..<4 { d.step(dt: 0.1) }
        cfg.pixelScale = 4
        let bigger = PixelSize(width: 192, height: 125)
        for seed: UInt64 in SoakLength.some(Array(1...6)) {
            let fresh = d.rebuilt(size: bigger, config: cfg, seed: seed)
            #expect(fresh.size == bigger)
            #expect(fresh.currentName != "test-color", "seed \(seed)")
            #expect(["koi", "test-grey"].contains(fresh.currentName))
            for _ in 0..<SoakLength.count(600) { fresh.step(dt: 0.5) } // five minutes: it never comes back
            #expect(fresh.currentName != "test-color", "seed \(seed)")
        }
    }

    /// The neighbour: the scene turned off is the one dissolving IN, the one on screen is still on. The
    /// rebuild keeps the scene on screen and the off one never lands — whether the old Director heard of
    /// it first (her switch, then the pixel size) or only the new one does (both in one change).
    @Test func aNewPixelSizeWhileTheIncomingSceneIsTurnedOffKeepsTheSceneOnScreen() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        cfg.rotateMinutes = 0
        cfg.scenes = [SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 1), SceneWeight(name: "test-grey", weight: 0)]
        var off = cfg
        off.scenes = [SceneWeight(name: "koi", weight: 1), SceneWeight(name: "test-color", weight: 0), SceneWeight(name: "test-grey", weight: 1)]
        off.pixelScale = 4
        let bigger = PixelSize(width: 192, height: 125)
        for heardFirst in [false, true] {
            let d = Director(size: size, config: cfg, seed: 9, start: "koi", catalog: testCatalog)
            d.step(dt: 0.1)
            d.next()
            #expect(d.incomingName == "test-color")
            for _ in 0..<4 { d.step(dt: 0.1) }
            if heardFirst {
                var switched = off
                switched.pixelScale = cfg.pixelScale
                d.config = switched
                #expect(d.incomingName == "test-grey")
            }
            for seed: UInt64 in SoakLength.some(Array(1...3)) {
                let fresh = d.rebuilt(size: bigger, config: off, seed: seed)
                #expect(fresh.currentName == "koi" && !fresh.isDissolving, "heard first: \(heardFirst)")
                for _ in 0..<SoakLength.count(600) { fresh.step(dt: 0.5) }
                #expect(fresh.currentName == "koi")
            }
        }
    }

    /// And with nothing turned off, a rebuild keeps the scene on screen by name, as it always has —
    /// mid-dissolve (the dissolve itself does not carry over) or not, and `--stay` carries over.
    @Test func aNewPixelSizeWithNothingOffKeepsTheSceneByName() {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 1
        let bigger = PixelSize(width: 192, height: 125)
        for stay in [false, true] {
            let d = Director(size: size, config: cfg, seed: 9, start: "test-color", stay: stay, catalog: testCatalog)
            d.step(dt: 0.1)
            cfg.pixelScale = 4
            for dissolving in [false, true] {
                if dissolving {
                    d.next()
                    d.step(dt: 0.1)
                    #expect(d.isDissolving && d.currentName == "test-color")
                }
                for seed: UInt64 in 1...6 {
                    let fresh = d.rebuilt(size: bigger, config: cfg, seed: seed)
                    #expect(fresh.currentName == "test-color" && !fresh.isDissolving)
                    #expect(fresh.stay == stay)
                    #expect(fresh.size == bigger)
                }
            }
        }
    }

    @Test func aStillPointerHasLeftAfterFourSeconds() throws {
        let d = Director(size: size, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        let scene = try #require(d.currentScene as? TestColorScene)
        d.pointerLeft() // nothing to leave yet
        #expect(scene.lefts == 0)
        d.pointerMoved(x: 5, y: 5)
        for _ in 0..<38 { d.step(dt: 0.1) }
        #expect(scene.lefts == 0 && scene.pointer != nil)
        d.pointerMoved(x: 6, y: 5) // a move restarts the wait
        for _ in 0..<38 { d.step(dt: 0.1) }
        #expect(scene.lefts == 0)
        for _ in 0..<4 { d.step(dt: 0.1) }
        #expect(scene.lefts == 1 && scene.pointer == nil)
        for _ in 0..<60 { d.step(dt: 0.1) }
        d.pointerLeft() // said again by the host: heard once
        #expect(scene.lefts == 1)
        d.pointerClicked(x: 2, y: 2) // a click is not a move
        for _ in 0..<60 { d.step(dt: 0.1) }
        #expect(scene.lefts == 1 && scene.clicks == 1)
        d.pointerMoved(x: 7, y: 5)
        d.pointerLeft() // it left the scene at once
        #expect(scene.lefts == 2 && scene.moves == 3)
        #expect(Director.pointerRestSeconds == 4)
    }

    @Test func aNewSceneHasNotMetThePointer() throws {
        var cfg = AmbientConfig()
        cfg.dissolveSeconds = 0.3
        cfg.scenes = [SceneWeight(name: "koi", weight: 0), SceneWeight(name: "test-grey", weight: 0)]
        let d = Director(size: size, config: cfg, seed: 4, start: "test-color", catalog: testCatalog)
        let old = try #require(d.currentScene as? TestColorScene)
        d.pointerMoved(x: 5, y: 5)
        d.next()
        Self.settle(d)
        let new = try #require(d.currentScene as? TestColorScene)
        #expect(new !== old)
        d.pointerLeft()
        for _ in 0..<60 { d.step(dt: 0.1) }
        #expect(new.lefts == 0 && new.moves == 0)
        d.pointerMoved(x: 9, y: 9)
        #expect(new.moves == 1)
    }

    /// And through a GIF, as `AmbientRender --render-gif` writes one: a small palette comes back exact.
    @Test func colourFramesSurviveTheGIF() throws {
        let small = PixelSize(width: 24, height: 10)
        let d = Director(size: small, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-test-\(UUID().uuidString).gif")
        defer { try? FileManager.default.removeItem(at: url) }
        let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, 3, nil))
        var shown: [[UInt32]] = []
        for _ in 0..<3 {
            for _ in 0..<70 { d.step(dt: 0.1) } // the bands slide between frames
            shown.append(Array(d.frame32))
            CGImageDestinationAddImage(dest, try #require(FrameImage.rgb(d.frame32, size: small)), nil)
        }
        #expect(shown[0] != shown[1])
        #expect(CGImageDestinationFinalize(dest))
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        #expect(CGImageSourceGetCount(source) == 3)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        for f in 0..<3 {
            let back = try #require(CGImageSourceCreateImageAtIndex(source, f, nil))
            var px = [UInt32](repeating: 0, count: small.count)
            try px.withUnsafeMutableBytes { raw in
                let ctx = try #require(CGContext(data: raw.baseAddress, width: small.width, height: small.height, bitsPerComponent: 8,
                                                 bytesPerRow: small.width * 4, space: space,
                                                 bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
                ctx.interpolationQuality = .none
                ctx.draw(back, in: CGRect(x: 0, y: 0, width: small.width, height: small.height))
            }
            #expect(px.map { $0 | 0xFF00_0000 } == shown[f])
        }
    }

    @Test func aHugeGapIsCapped() {
        let d = Director(size: size, config: AmbientConfig(), seed: 5, catalog: koiOnly)
        d.step(dt: 3600) // a wake after an hour of display sleep must not explode the simulation
        d.step(dt: .nan)
        #expect(d.frame.contains(255))
    }
}

@Suite struct KoiPondTests {
    let size = PixelSize(width: 576, height: 373)

    @Test func koiAndPadsStayInTheirPondForAnHour() {
        let pond = KoiPond(size: size, seed: 11)
        #expect((5...9).contains(pond.koi.count))
        #expect((4...7).contains(pond.pads.count))
        let w = Double(size.width), h = Double(size.height)
        for _ in 0..<SoakLength.count(12 * 3600) {
            pond.update(dt: 1.0 / 12)
        }
        for k in pond.koi {
            #expect(k.head.isFinite)
            let slack = 0.25 * k.length + 1e-6
            #expect(k.head.x >= -slack && k.head.x <= w + slack && k.head.y >= -slack && k.head.y <= h + slack)
            for i in 1..<Koi.joints {
                #expect(abs(k.spine[i].distance(to: k.spine[i - 1]) - k.segLen) < 1e-6)
            }
            #expect(k.depth >= -0.01 && k.depth <= 1.01)
        }
        for p in pond.pads {
            #expect(p.position.x > -p.radius && p.position.x < w + p.radius)
            #expect(p.position.y > -p.radius && p.position.y < h + p.radius)
        }
    }

    @Test func koiSpendMostOfTheirTimeInView() {
        let pond = KoiPond(size: size, seed: 23)
        var inView = 0, total = 0
        for step in 0..<SoakLength.count(12 * 600) {
            pond.update(dt: 1.0 / 12)
            guard step % 12 == 0 else { continue }
            for k in pond.koi {
                total += 1
                if k.middle.x > 0, k.middle.x < Double(size.width), k.middle.y > 0, k.middle.y < Double(size.height) { inView += 1 }
            }
        }
        if SoakLength.provesBars { #expect(Double(inView) / Double(total) > 0.97) }
    }

    @Test func somethingSurfacesFallsAndRipplesInTenMinutes() {
        let pond = KoiPond(size: size, seed: 5)
        var maxRipples = 0, sawLeaf = false, sawSurface = false
        for _ in 0..<SoakLength.count(12 * 600) {
            pond.update(dt: 1.0 / 12)
            maxRipples = max(maxRipples, pond.ripples.count)
            sawLeaf = sawLeaf || !pond.leaves.isEmpty
            sawSurface = sawSurface || pond.koi.contains { $0.depth < 0.07 }
        }
        guard SoakLength.provesBars else { return } // what ten minutes bring: release's
        #expect(maxRipples > 0)
        #expect(sawLeaf)
        #expect(sawSurface)
    }

    /// Rail 8 on the scene itself (before the host's orbit): sampled every 5 s for 20 minutes, no pixel is
    /// lit in nearly every sample.
    @Test func nothingBrightStaysStill() {
        let size = PixelSize(width: 288, height: 187)
        let pond = KoiPond(size: size, seed: 3)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<60 { pond.update(dt: 1.0 / 12) }
            canvas.clear()
            pond.draw(into: canvas)
            canvas.dither(into: frame)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("nothingBrightStaysStill: worst pixel lit in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }
}

@Suite struct WaterTests {
    /// The caustic web is the edges of a cell pattern, found by searching the 3×3 cells around each pixel.
    /// That search must find the true two nearest points however far the lattice has drifted, out to the
    /// far edges. The reference is an exhaustive search over a WIDER lattice (same cells, same drift), so
    /// a lattice one column or row short at the right or bottom shows up too.
    @Test(arguments: [0.0, 7, 40, 120, 600, 3600, 7211])
    func theCellSearchFindsTheTrueNearestPoints(at t: Double) {
        let unit = 373.0 / 280
        let r = Water.reduction
        let hw = (576 + r - 1) / r + 1, hh = (373 + r - 1) / r + 1
        let points = CellPoints(width: hw, height: hh, time: t, unit: unit, seed: 7)
        let reference = CellPoints(width: hw + 40, height: hh + 40, time: t, unit: unit, seed: 7)
        var misses = 0, total = 0
        for y in 0..<hh {
            for x in 0..<hw {
                let a = points.nearestTwo(Double(x), Double(y))
                let b = reference.nearestTwoExhaustive(Double(x), Double(y))
                total += 1
                if abs(a.0 - b.0) > 1e-9 || abs(a.1 - b.1) > 1e-9 { misses += 1 }
            }
        }
        #expect(misses == 0, "\(misses) of \(total) pixels found the wrong nearest points at \(t) s")
    }
}

@Suite struct WanderPointerTests {
    let size = PixelSize(width: 576, height: 373)

    func run(seed: UInt64, seconds: Double, dt: Double = 1.0 / 12) -> [(t: Double, event: PointerEvent)] {
        var w = WanderPointer(size: size, seed: seed)
        var out: [(t: Double, event: PointerEvent)] = []
        var t = 0.0
        while t < seconds {
            t += dt
            w.advance(dt: dt) { out.append((t, $0)) }
        }
        return out
    }

    @Test func theSameSeedWandersTheSameWay() {
        let a = run(seed: 5, seconds: 60), b = run(seed: 5, seconds: 60), c = run(seed: 6, seconds: 60)
        #expect(a.map(\.event) == b.map(\.event))
        #expect(a.map(\.event) != c.map(\.event))
    }

    @Test(arguments: [UInt64(1), 2, 3, 99])
    func itRoamsInsideTheSceneClicksEveryFewSecondsRestsAndLeaves(seed: UInt64) {
        let events = run(seed: seed, seconds: 180)
        var clicks: [Double] = [], lastMove = 0.0, moved = false, travelled = 0.0
        var last: Vec2?
        var restedLefts = 0, promptLefts = 0, minX = Double.infinity, maxX = -Double.infinity
        for (t, e) in events {
            switch e {
            case let .moved(x, y):
                #expect(x >= 0 && x <= Double(size.width - 1) && y >= 0 && y <= Double(size.height - 1))
                if let last { travelled += last.distance(to: Vec2(x, y)) }
                last = Vec2(x, y)
                minX = min(minX, x); maxX = max(maxX, x)
                lastMove = t
                moved = true
            case let .clicked(x, y):
                #expect(x >= 0 && x <= Double(size.width - 1) && y >= 0 && y <= Double(size.height - 1))
                clicks.append(t)
            case .left:
                #expect(moved, "left before it ever moved")
                let still = t - lastMove
                if still >= Director.pointerRestSeconds - 0.2 { restedLefts += 1 }
                else if still <= 0.2 { promptLefts += 1 }
                else { Issue.record("left after \(still) s still: neither at once nor after the rest") }
            }
        }
        #expect(clicks.count >= 12 && clicks.count <= 60, "\(clicks.count) clicks in 3 minutes")
        let gaps = zip(clicks.dropFirst(), clicks).map { $0 - $1 }
        #expect((gaps.max() ?? 99) < 30)
        #expect((gaps.min() ?? 0) > 1)
        #expect(restedLefts >= 3)
        #expect(promptLefts >= 1)
        #expect(travelled > Double(size.width) * 4)
        #expect(maxX - minX > Double(size.width) * 0.5)
    }

    @Test func itCopesWithAnySizeAndNonsenseSteps() {
        for s in [PixelSize(width: 1, height: 1), PixelSize(width: 12, height: 400), PixelSize(width: 600, height: 400)] {
            var w = WanderPointer(size: s, seed: 8)
            for dt in [0.1, .nan, -1, 3600, 0, 0.5] + [Double](repeating: 0.25, count: 400) {
                w.advance(dt: dt) { e in
                    if case let .moved(x, y) = e {
                        #expect(x >= 0 && x <= Double(s.width - 1) && y >= 0 && y <= Double(s.height - 1))
                    }
                }
            }
            #expect(w.position.isFinite)
        }
    }

    @Test func itDrivesADirectorsScene() throws {
        let small = PixelSize(width: 144, height: 94)
        let d = Director(size: small, config: AmbientConfig(), seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        let scene = try #require(d.currentScene as? TestColorScene)
        var w = WanderPointer(size: small, seed: 2)
        for _ in 0..<(12 * 90) {
            w.drive(d, dt: 1.0 / 12)
            d.step(dt: 1.0 / 12)
        }
        #expect(scene.moves > 200)
        #expect(scene.clicks >= 5)
        #expect(scene.lefts >= 2)
    }
}
