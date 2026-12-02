import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// The tall frame's stills and contact sheets (VX-1100 U2): a dev aid, off unless AMBIENT_TALL_SHEETS names a
// folder. It needs only what `main` already has (the scenes' year-placing initialisers), so the same file
// copied into `main`'s tree writes the "before" stills the sheets set beside the "after".
//
//   AMBIENT_TALL_SHEETS=/abs/dir [AMBIENT_TALL_BEFORE=/abs/dir] [AMBIENT_TALL_SCENES=tea-garden,high-country]
//   [AMBIENT_TALL_LOOK=1 | AMBIENT_TALL_STRIP=1] swift test -c release --filter tallFrameSheets
//
// Every still is the scene at noon on a placed day of its year (seed 1 unless said), run on a few seconds,
// written raw (scene pixels, `stills/<name>.png`); a sheet sets stills side by side, scaled by whole numbers
// only (nearest neighbour), with a one-line `<sheet>.txt` saying what each frame is. AMBIENT_TALL_LOOK writes
// only the quick working sheet (the four seasons at the phone's size, and the phone sizes in summer);
// AMBIENT_TALL_STRIP only the high country's strip through time.

@Suite struct TallFrameSheets {
    typealias Frame = [UInt32]

    /// Where each season reads as itself in each scene: the landings the page's season glyphs turn the year
    /// to (`WebYear.swift`, VX-1100 U3), so a still is what a visitor pressing that glyph sees.
    static let seasons: [String: [Double]] = ["tea-garden": [0.12, 0.30, 0.58, 0.82], "high-country": [0.19, 0.30, 0.60, 0.85]]
    static let seasonNames = ["spring", "summer", "autumn", "winter"]

    static func make(_ scene: String, _ size: PixelSize, seed: UInt64, year: Double, day: Double) -> any AmbientScene {
        scene == "tea-garden"
            ? TeaGarden(size: size, seed: seed, year: year, day: day)
            : HighCountry(size: size, seed: seed, year: year, day: day)
    }

    /// The scene placed at `year`, `day`, run on `seconds` in twelfths, then drawn.
    static func still(_ scene: String, _ size: PixelSize, seed: UInt64 = 1, year: Double, day: Double = 0.5, seconds: Double = 4) -> Frame {
        let s = make(scene, size, seed: seed, year: year, day: day)
        for _ in 0..<Int((seconds * 12).rounded()) { s.update(dt: 1.0 / 12) }
        let c = ColorCanvas(size: size)
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Frames side by side (each may have its own size, top-aligned), `scale` × each, a 6 px grey gap,
    /// wrapping into rows of `columns`.
    static func sheet(_ frames: [(Frame, PixelSize)], scale: Int = 1, columns: Int? = nil) -> (Frame, PixelSize) {
        let gap = 6
        let perRow = max(1, min(frames.count, columns ?? frames.count))
        var rows: [[(Frame, PixelSize)]] = []
        for (i, f) in frames.enumerated() { if i % perRow == 0 { rows.append([]) }; rows[rows.count - 1].append(f) }
        let rowW = rows.map { r in r.reduce(0) { $0 + $1.1.width * scale } + (r.count - 1) * gap }
        let rowH = rows.map { r in r.map { $0.1.height * scale }.max() ?? 0 }
        let W = rowW.max() ?? 1, H = rowH.reduce(0, +) + (rows.count - 1) * gap
        var out = Frame(repeating: 0xFF3A_3A3A, count: W * H)
        var oy = 0
        for (ri, r) in rows.enumerated() {
            var ox = 0
            for (f, sz) in r {
                for y in 0..<(sz.height * scale) {
                    for x in 0..<(sz.width * scale) { out[(oy + y) * W + ox + x] = f[(y / scale) * sz.width + x / scale] }
                }
                ox += sz.width * scale + gap
            }
            oy += rowH[ri] + gap
        }
        return (out, PixelSize(width: W, height: H))
    }

    static func read(_ url: URL) -> (Frame, PixelSize)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let w = img.width, h = img.height
        var px = Frame(repeating: 0, count: w * h)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            else { return false }
            ctx.interpolationQuality = .none
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? (px.map { $0 | 0xFF00_0000 }, PixelSize(width: w, height: h)) : nil
    }

    static func write(_ img: (Frame, PixelSize), to url: URL) {
        var px = img.0
        let cg = px.withUnsafeMutableBufferPointer { FrameImage.rgb($0, size: img.1) }
        guard let cg, let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, cg, nil)
        CGImageDestinationFinalize(d)
    }

    @Test func tallFrameSheets() throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["AMBIENT_TALL_SHEETS"] else { return }
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        let stillsDir = dir.appendingPathComponent("stills", isDirectory: true)
        try FileManager.default.createDirectory(at: stillsDir, withIntermediateDirectories: true)
        let scenes = (env["AMBIENT_TALL_SCENES"] ?? "tea-garden,high-country").split(separator: ",").map(String.init)
        func save(_ name: String, _ img: (Frame, PixelSize), _ caption: String) throws {
            Self.write(img, to: dir.appendingPathComponent("\(name).png"))
            try (caption + "\n").write(to: dir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
            print("sheet \(name): \(img.1.width)x\(img.1.height)")
        }
        /// A still, written raw under `stills/` as it is made.
        func still(_ scene: String, _ w: Int, _ h: Int, season: Int, seed: UInt64 = 1, day: Double = 0.5) -> (Frame, PixelSize) {
            let size = PixelSize(width: w, height: h)
            let f = Self.still(scene, size, seed: seed, year: Self.seasons[scene]![season], day: day)
            Self.write((f, size), to: stillsDir.appendingPathComponent("\(scene)-\(w)x\(h)-\(Self.seasonNames[season])-seed\(seed).png"))
            return (f, size)
        }
        let phones = [(250, 445), (258, 560), (270, 600), (256, 342)]
        for scene in scenes {
            let four = (0..<4).map { still(scene, 293, 633, season: $0) }
            let sizes = phones.map { still(scene, $0.0, $0.1, season: 1) }
            if env["AMBIENT_TALL_STRIP"] != nil, scene == "high-country" {
                let strip = Self.highCountryStrip()
                try save("look-\(scene)-alive", Self.sheet(strip.map { $0.0 }, columns: 5), strip.map { $0.1 }.joined(separator: "; "))
                continue
            }
            if env["AMBIENT_TALL_LOOK"] != nil {
                try save("look-\(scene)", Self.sheet(four + sizes), "\(scene): 293 x 633 spring, summer, autumn, winter; then summer at 250 x 445, 258 x 560, 270 x 600, 256 x 342")
                let (f, sz) = four[1]
                let y0 = Int(env["AMBIENT_TALL_ZOOM_Y"] ?? "150") ?? 150, h = min(sz.height - y0, 330)
                let crop = Array(f[(y0 * sz.width)..<((y0 + h) * sz.width)])
                try save("look-\(scene)-zoom", Self.sheet([(crop, PixelSize(width: sz.width, height: h))], scale: 2), "\(scene): 293 x 633 summer, rows \(y0)–\(y0 + h) at 2x")
                continue
            }
            // 5: the wide still (576 x 373, summer), written in every run: `main`'s is the "before".
            let wide = still(scene, 576, 373, season: 1)
            guard let beforePath = env["AMBIENT_TALL_BEFORE"] else { continue }
            let before = URL(fileURLWithPath: beforePath, isDirectory: true).appendingPathComponent("stills", isDirectory: true)
            func old(_ w: Int, _ h: Int, _ season: Int) -> (Frame, PixelSize) {
                Self.read(before.appendingPathComponent("\(scene)-\(w)x\(h)-\(Self.seasonNames[season])-seed1.png"))
                    ?? (Frame(repeating: 0xFF00_0000, count: w * h), PixelSize(width: w, height: h))
            }
            // 1: before and after at the phone's size, the four seasons across.
            try save("1-\(scene)-before-after-293x633", Self.sheet((0..<4).map { old(293, 633, $0) } + four, columns: 4),
                     "\(scene), seed 1, noon, 293 x 633: main (top) and this branch (bottom), spring, summer, autumn, winter (the page's season landings)")
            // 2: the other phone sizes, summer.
            try save("2-\(scene)-phone-sizes", Self.sheet(sizes),
                     "\(scene), seed 1, summer noon, this branch: 250 x 445, 258 x 560, 270 x 600, 256 x 342 (a tablet upright)")
            // 3: either side of the line (taller than wide): a little wider, a square (both the wide
            // composition), a hair taller, a little taller (both the tall one).
            let sides = [(330, 300), (300, 300), (300, 301), (300, 330)].map { still(scene, $0.0, $0.1, season: 1) }
            try save("3-\(scene)-either-side-of-the-line", Self.sheet(sides),
                     "\(scene), seed 1, summer noon: 330 x 300 and 300 x 300 (wide composition, as main), 300 x 301 and 300 x 330 (the tall composition)")
            // 4: alive in the tall frame.
            let strip = scene == "tea-garden" ? Self.teaGardenStrip() : Self.highCountryStrip()
            if !strip.isEmpty {
                try save("4-\(scene)-alive-293x633", Self.sheet(strip.map { $0.0 }, columns: 5),
                         "\(scene), 293 x 633, left to right, top to bottom: " + strip.map { $0.1 }.joined(separator: "; "))
            }
            // 5: the wide still beside main's.
            let same = old(576, 373, 1).0 == wide.0
            try save("5-\(scene)-wide-576x373", Self.sheet([old(576, 373, 1), wide]),
                     "\(scene), seed 1, summer noon, 576 x 373: main (left), this branch (right); pixel for pixel the same: \(same)")
        }
    }

    /// The high country alive at 293 x 633: the weather (the summer storm, its lightning, the rainbow after;
    /// dawn mist), the creatures, the hand's stand-in at what it plays with, clicks, the night.
    static func highCountryStrip() -> [((Frame, PixelSize), String)] {
        let size = PixelSize(width: 293, height: 633)
        var out: [((Frame, PixelSize), String)] = []
        func shot(_ s: HighCountry, _ what: String) {
            let c = ColorCanvas(size: size); c.clear(.black); s.draw(into: c)
            out.append(((Array(c.pixels), size), what))
        }
        func run(_ s: HighCountry, _ seconds: Double, hand: Vec2? = nil) {
            for _ in 0..<Int((seconds * 12).rounded()) { if let hand { s.pointerMoved(x: hand.x, y: hand.y) }; s.update(dt: 1.0 / 12) }
        }
        /// Steps (a twelfth of a second each, at most `limit` seconds) until `done` holds.
        func until(_ s: HighCountry, _ limit: Double, hand: Vec2? = nil, _ done: (HighCountry) -> Bool) {
            for _ in 0..<Int(limit * 12) { if done(s) { return }; if let hand { s.pointerMoved(x: hand.x, y: hand.y) }; s.update(dt: 1.0 / 12) }
        }
        // A summer afternoon: the storm builds over the range, breaks with lightning, and leaves a rainbow.
        let a = HighCountry(size: size, seed: 4, year: 0.33, day: 0.33)
        a.weather.stormToday = true
        a.weather.start(.storm, 34)
        until(a, 20) { $0.weather.stormGrowth > 0.85 }
        shot(a, "a summer afternoon: the thunderhead towers over the range")
        until(a, 20) { $0.sky.boltLeft > 0.14 }
        shot(a, "the storm breaks: lightning on the ridge, the rain curtain")
        until(a, 60) { $0.sky.bow > 0.6 }
        shot(a, "after it: the rainbow")
        // Summer noon: the hand comes to the cottonwood and the birds lift; a click on the pond.
        let b = HighCountry(size: size, seed: 4, year: 0.36, day: 0.45)
        let crown = Vec2((b.land.crownMin.x + min(b.land.crownMax.x, Double(size.width))) / 2, (b.land.crownMin.y + b.land.crownMax.y) / 2)
        run(b, 2); run(b, 0.7, hand: crown)
        shot(b, "summer: the hand (a butterfly) comes to the cottonwood; its birds lift")
        let pond = b.geo.pondCenter + Vec2(-b.geo.pondRX * 0.3, 0)
        run(b, 1.5, hand: pond); b.pointerClicked(x: pond.x, y: pond.y); run(b, 0.4, hand: pond)
        shot(b, "a click on the pond: a stone's rings and spray")
        // Autumn: the elk cross the far meadow and the bull bugles; a click shakes the cottonwood.
        let c = HighCountry(size: size, seed: 6, year: 0.6, day: 0.3)
        c.life.elkNext = 0.1
        until(c, 90) { s in s.life.bugle > 1 && s.life.elk.contains { $0.x < Double(size.width) - 20 } }
        shot(c, "autumn: the elk cross the far meadow, the bull bugles")
        let tree = Vec2(c.geo.treeBase.x - c.geo.treeHeight * 0.2, c.geo.treeBase.y - c.geo.treeHeight * 0.75)
        c.pointerClicked(x: tree.x, y: tree.y); run(c, 1.2, hand: tree)
        shot(c, "a click shakes the cottonwood: its leaves come down")
        // A cold autumn dawn: mist lying in the meadow.
        let d = HighCountry(size: size, seed: 2, year: 0.66, day: 0.21)
        until(d, 40) { $0.weather.mist > 0.35 }
        shot(d, "a cold autumn dawn: mist in the meadow")
        // Spring: the creek in spate, the marmot up on its boulder.
        let e = HighCountry(size: size, seed: 4, year: 0.22, day: 0.42)
        until(e, 40) { $0.life.marmotUp > 1 && $0.marmotOut }
        shot(e, "spring: the creek in spate, the marmot up on its boulder")
        // Summer: the hummingbird at the flowers, the bluebird on the fence.
        let f = HighCountry(size: size, seed: 5, year: 0.38, day: 0.3)
        until(f, 20) { $0.life.hummer.distance(to: $0.life.hummerTarget) < 2 && $0.time > 3 }
        shot(f, "summer: the hummingbird at the flowers, the bluebird on the fence")
        // Summer dusk: the beaver crosses the pond.
        let g = HighCountry(size: size, seed: 4, year: 0.4, day: 0.74)
        until(g, 40) { s in
            if s.water.beaver == nil { s.water.beaverNext = min(s.water.beaverNext, 0.5) }
            return s.water.beaver.map { $0.x < s.geo.pondCenter.x + s.geo.pondRX * 0.1 } ?? false
        }
        shot(g, "a summer dusk: the beaver crosses the pond")
        // Winter: the fox mousing by the fence, its tracks; a click on the ice cracks it.
        let h = HighCountry(size: size, seed: 8, year: 0.86, day: 0.36)
        h.life.foxNext = 1
        until(h, 60) { $0.life.foxState == .dive && $0.life.foxClock > 0.5 }
        shot(h, "winter: the fox dives for a vole by the fence; its tracks")
        let ice = h.geo.pondCenter + Vec2(h.geo.pondRX * 0.3, 0)
        run(h, 1, hand: ice); h.pointerClicked(x: ice.x, y: ice.y); run(h, 0.4, hand: ice)
        shot(h, "a click on the ice cracks it; the snowflake is the hand")
        // A winter night: the stars and the Milky Way, the owl on a bough.
        let n = HighCountry(size: size, seed: 3, year: 0.92, day: 0.97)
        until(n, 20) { $0.owlOut && $0.time > 2 }
        shot(n, "a winter night: the stars, the Milky Way, the owl in the cottonwood")
        // A summer night: the moon over the range, the hand's glow (a moth).
        let m = HighCountry(size: size, seed: 7, year: 0.4, day: 0.05)
        run(m, 3, hand: m.geo.pondCenter + Vec2(0, -30))
        shot(m, "a summer night: the moon, the hand's glow over the pond")
        // The page's season landings at dusk: winter's snow at the turn of the light.
        let w = HighCountry(size: size, seed: 1, year: 0.85, day: 0.74)
        run(w, 4)
        shot(w, "a winter dusk")
        return out
    }

    /// The tea garden alive at 293 x 633: its creatures, the hand's stand-in at what it plays with, clicks.
    static func teaGardenStrip() -> [((Frame, PixelSize), String)] {
        let size = PixelSize(width: 293, height: 633)
        var out: [((Frame, PixelSize), String)] = []
        func shot(_ s: TeaGarden, _ what: String) {
            let c = ColorCanvas(size: size); c.clear(.black); s.draw(into: c)
            out.append(((Array(c.pixels), size), what))
        }
        func run(_ s: TeaGarden, _ seconds: Double, hand: Vec2? = nil) {
            for _ in 0..<Int((seconds * 12).rounded()) { if let hand { s.pointerMoved(x: hand.x, y: hand.y) }; s.update(dt: 1.0 / 12) }
        }
        // Summer morning: the egret wading and striking.
        let a = TeaGarden(size: size, seed: 4, year: 0.40, day: 0.32)
        run(a, 3); shot(a, "summer morning, the egret wading")
        // The hand over the pond: the white butterfly, the koi gathering under it.
        let at = a.geo.pondC + Vec2(-a.geo.pondR.x * 0.2, a.geo.pondR.y * 0.3)
        run(a, 10, hand: at); shot(a, "the hand over the pond: the butterfly, the koi come to it")
        // A click on the open water: a pebble's rings.
        a.pointerClicked(x: at.x, y: at.y); run(a, 0.7, hand: at); shot(a, "a click on the water: rings")
        // A click on the spout: it tips and pours.
        let spout = a.geo.spout + Vec2(-4, 2)
        a.pointerClicked(x: spout.x, y: spout.y); run(a, 0.5, hand: spout); shot(a, "a click on the spout: it tips and pours")
        // A click on the gravel: the mark it leaves.
        let gravel = Vec2(a.geo.gravelC.x - a.geo.gravelR.x * 0.2, a.geo.gravelC.y - a.geo.gravelR.y * 0.55)
        a.pointerClicked(x: gravel.x, y: gravel.y); run(a, 1, hand: gravel); shot(a, "a click on the gravel: a raked ring")
        // Spring: the carp streamers over the wall, the azaleas, the cherry shaken by a click.
        let b = TeaGarden(size: size, seed: 4, year: 0.21, day: 0.5)
        let cherry = Vec2((b.plants.cherryBox.min.x + b.plants.cherryBox.max.x) / 2, (b.plants.cherryBox.min.y + b.plants.cherryBox.max.y) / 2)
        run(b, 2); b.pointerClicked(x: cherry.x, y: cherry.y); run(b, 1.2, hand: cherry); shot(b, "late spring: the carp streamers, the azaleas, a click shakes the cherry")
        // Early summer night: fireflies, and come to the hand's glow.
        let c = TeaGarden(size: size, seed: 4, year: 0.37, day: 0.86)
        run(c, 8, hand: c.geo.pondC + Vec2(0, -c.geo.pondR.y)); shot(c, "an early summer night: fireflies at the hand's glow")
        // Autumn: the crow comes for a persimmon.
        let d = TeaGarden(size: size, seed: 4, year: 0.66, day: 0.36)
        d.creatures.crowWait = 1
        for _ in 0..<(12 * 40) where d.creatures.crow != 2 { d.update(dt: 1.0 / 12) }
        run(d, 1); shot(d, "autumn: the crow at the persimmons")
        // Winter: the wagtail on the snow and its tracks; a click on the ice cracks it.
        let e = TeaGarden(size: size, seed: 4, year: 0.85, day: 0.38)
        run(e, 12); shot(e, "winter: the wagtail running on the snow, its tracks")
        let ice = e.geo.pondC + Vec2(e.geo.pondR.x * 0.6, e.geo.pondR.y * 0.5)
        e.pointerClicked(x: ice.x, y: ice.y); run(e, 0.4, hand: ice); shot(e, "a click on the ice: it cracks; the snowflake is the hand")
        return out
    }
}
