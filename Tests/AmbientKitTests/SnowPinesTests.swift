import Foundation
import Testing
@testable import AmbientKit

/// What the scene shows, dithered to 1 bit as the Director does. (To look at it: `AmbientRender --frames`.)
struct SnowPinesSnapshot {
    let size: PixelSize
    let canvas: Canvas
    let frame: UnsafeMutableBufferPointer<UInt8>

    init(size: PixelSize) {
        self.size = size
        canvas = Canvas(size: size)
        frame = .allocate(capacity: size.count)
    }

    func render(_ scene: SnowPines) -> [UInt8] {
        canvas.clear()
        scene.draw(into: canvas)
        canvas.dither(into: frame)
        return Array(frame)
    }
}

@Suite struct SnowPinesTests {
    let size = PixelSize(width: 576, height: 373)

    static func run(_ scene: SnowPines, seconds: Double, dt: Double = 1.0 / 12) {
        for _ in 0..<Int((seconds / dt).rounded()) { scene.update(dt: dt) }
    }

    // MARK: Determinism

    @Test func theSameSeedBuildsTheSameNight() {
        let shot = SnowPinesSnapshot(size: size)
        let a = SnowPines(size: size, seed: 42), b = SnowPines(size: size, seed: 42), c = SnowPines(size: size, seed: 43)
        for step in 0..<(12 * 60) {
            a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12); c.update(dt: 1.0 / 12)
            if step == 300 {
                for s in [a, b] { s.pointerMoved(x: 200, y: 120); s.pointerClicked(x: 210, y: 150) }
            }
            if step % 180 == 0 { #expect(shot.render(a) == shot.render(b)) }
        }
        let fa = shot.render(a)
        #expect(fa == shot.render(b))
        #expect(fa != shot.render(c))
        // Drawing is a pure read: twice in a row gives the same picture.
        #expect(fa == shot.render(a))
    }

    @Test func framesAreHardPixels() {
        let scene = SnowPines(size: size, seed: 9)
        Self.run(scene, seconds: 20)
        let canvas = Canvas(size: size)
        scene.draw(into: canvas)
        #expect(canvas.pixels.allSatisfy { $0 == 0 || $0 == 1 })
    }

    // MARK: Rail 8

    /// Rail 8 on the scene itself (before the host's orbit): sampled every 5 s for 20 minutes, no pixel is
    /// lit in nearly every sample.
    @Test(arguments: SoakLength.some([3, 12])) func nothingBrightStaysStill(seed: UInt64) {
        let size = PixelSize(width: 288, height: 187)
        let scene = SnowPines(size: size, seed: seed)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<60 { scene.update(dt: 1.0 / 12) }
            canvas.clear()
            scene.draw(into: canvas)
            canvas.dither(into: frame)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        let at = lit.firstIndex(of: lit.max() ?? 0) ?? 0
        print("snow-pines nothingBrightStaysStill seed \(seed): worst pixel lit in \(Int(worst * 100))% of samples, at (\(at % size.width), \(at / size.width))")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    /// The same at full size, where the grain is at its real density and the boughs at their real width
    /// (every 10 s for the same 20 minutes).
    @Test(arguments: SoakLength.some([5, 8])) func nothingBrightStaysStillAtFullSize(seed: UInt64) {
        let scene = SnowPines(size: size, seed: seed)
        let shot = SnowPinesSnapshot(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(120)
        for _ in 0..<samples {
            Self.run(scene, seconds: 10)
            let frame = shot.render(scene)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        let at = lit.firstIndex(of: lit.max() ?? 0) ?? 0
        print("snow-pines nothingBrightStaysStill full size seed \(seed): worst pixel lit in \(Int(worst * 100))% of samples, at (\(at % size.width), \(at / size.width))")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    // MARK: Snow on the boughs

    /// Over twenty minutes snow builds on the boughs while it falls, and boughs let go of it again and again.
    @Test func snowBuildsBoughByBoughAndIsShed() {
        let scene = SnowPines(size: size, seed: 21)
        var low = [[Double]](), rose = 0.0
        for p in scene.pines { low.append(p.boughs.map(\.load)) }
        var snowing = 0.0
        for _ in 0..<SoakLength.count(12 * 1200) {
            scene.update(dt: 1.0 / 12)
            if scene.weather.snowfall > 0.3 { snowing += 1.0 / 12 }
            for (p, pine) in scene.pines.enumerated() {
                for j in pine.boughs.indices {
                    let l = pine.boughs[j].load
                    low[p][j] = min(low[p][j], l)
                    rose = max(rose, l - low[p][j])
                }
            }
        }
        #expect(scene.sheds <= 400, "\(scene.sheds) sheds in twenty minutes is a blizzard of them")
        guard SoakLength.provesBars else { return } // what twenty minutes bring: release's
        #expect(snowing > 300, "it snowed only \(Int(snowing)) s in twenty minutes")
        // Some bough gathered a good half-load since its lowest.
        #expect(rose > 0.45, "no bough gathered more than \(rose)")
        #expect(scene.sheds >= 15, "only \(scene.sheds) sheds in twenty minutes")
    }

    /// A bough that lets go drops its snow as lumps and powder, springs up past where it rests, bobs, and
    /// settles; lumps that land on a bough below add to its load.
    @Test func aBoughShedsSpringsBackAndFeedsTheBoughBelow() {
        let scene = SnowPines(size: size, seed: 4)
        Self.run(scene, seconds: 1)
        let p = scene.pines.indices.max { scene.pines[$0].tiers.count < scene.pines[$1].tiers.count }!
        let pine = scene.pines[p]
        let j = 2 * 2 + 1
        for b in pine.boughs.indices {
            pine.boughs[b].load = b == j ? 1 : 0.1
            pine.boughs[b].capacity = 1.2
            pine.boughs[b].pending = -1
            pine.boughs[b].sag = pine.boughs[b].load * pine.tiers[b / 2].maxSag
            pine.boughs[b].sagV = 0
        }
        let below = { (pine.boughs.indices.filter { $0 % 2 == 1 && $0 > j }).reduce(0.0) { $0 + pine.boughs[$1].load } }
        let before = below(), lumps = scene.lumps.count, puffs = scene.puffs.count
        scene.shed(pine: p, bough: j, kick: 0.25)
        #expect(pine.boughs[j].load < 0.06)
        #expect(scene.lumps.count > lumps + 3)
        #expect(scene.puffs.count > puffs + 6)
        // Up past its rest, then back to it.
        let rest = pine.boughs[j].load * pine.tiers[2].maxSag
        var highest = Double.infinity
        for _ in 0..<6 { scene.update(dt: 1.0 / 12); highest = min(highest, pine.boughs[j].sag) }
        #expect(highest < rest - 0.3, "it never sprang up: lowest sag \(highest)")
        Self.run(scene, seconds: 6)
        #expect(abs(pine.boughs[j].sag - pine.boughs[j].load * pine.tiers[2].maxSag) < 0.35)
        #expect(below() > before + 0.05, "nothing landed on the boughs below")
        Self.run(scene, seconds: 10)
        #expect(!scene.lumps.contains { $0.pine == p && $0.tier == 2 })
    }

    // MARK: The pointer

    /// A click knocks the snow off the bough nearest it, and that bough only.
    @Test func aClickKnocksTheSnowOffTheNearestBough() {
        let scene = SnowPines(size: size, seed: 6)
        Self.run(scene, seconds: 2)
        for pine in scene.pines {
            for b in pine.boughs.indices {
                pine.boughs[b].load = 0.8; pine.boughs[b].capacity = 1.2; pine.boughs[b].pending = -1
            }
        }
        // The bough: one out on the open snow side of the nearest big pine, wholly on the canvas.
        let p = scene.pines.indices.last { scene.pines[$0].x > 60 && scene.pines[$0].x < Double(size.width) - 60 }!
        let pine = scene.pines[p]
        let j = 2 * (pine.tiers.count / 2)
        let at = pine.snowLine(bough: j, u: 0.65)
        let lumps = scene.lumps.count
        scene.pointerClicked(x: at.x + Double(scene.shift.x), y: at.y + Double(scene.shift.y))
        #expect(pine.boughs[j].load < 0.06)
        #expect(scene.lumps.count > lumps)
        var others = 0
        for (q, other) in scene.pines.enumerated() {
            for b in other.boughs.indices where !(q == p && b == j) && other.boughs[b].load < 0.5 { others += 1 }
        }
        #expect(others == 0)
        // A click on the open sky still finds a bough: the nearest one.
        let hit = scene.nearestBough(to: Vec2(10, 10))!
        scene.pointerClicked(x: 10, y: 10)
        #expect(scene.pines[hit.pine].boughs[hit.bough].load < 0.06)
    }

    /// The pointer is a breath of wind: the flakes round it are carried and swirled, those far off are
    /// untouched; a small curl of air shows where it is, and it is gone once the pointer has left.
    @Test func theBreathStirsTheFlakesAroundIt() {
        let scene = SnowPines(size: size, seed: 7)
        let shot = SnowPinesSnapshot(size: size)
        Self.run(scene, seconds: 3)
        // The breath needs snow in the air to stir: wait for it to be snowing (a night may open clear).
        var waited = 0
        while scene.weather.snowfall < 0.4, waited < 900 { Self.run(scene, seconds: 5); waited += 5 }
        #expect(scene.weather.snowfall >= 0.4, "no snow in a quarter of an hour")
        for f in scene.flakes.indices { scene.flakes[f].px = 0; scene.flakes[f].py = 0 }
        var path: [Vec2] = []
        for k in 0..<8 {
            let p = Vec2(180 + Double(k) * 12, 120)
            path.append(p)
            scene.pointerMoved(x: p.x, y: p.y)
            scene.update(dt: 1.0 / 12)
        }
        let reach = 36 * scene.unit
        let stirred = scene.flakes.filter { abs($0.px) + abs($0.py) > 2 }
        #expect(stirred.count >= 8, "only \(stirred.count) flakes were stirred")
        for f in scene.flakes where abs(f.px) + abs(f.py) > 0 {
            let d = path.map { $0.distance(to: Vec2(Double(f.x), Double(f.y))) }.min()!
            #expect(d < reach + 60, "a flake \(Int(d)) px from the breath was pushed")
        }
        // The curl is drawn at the pointer.
        #expect(scene.breath.glow > 0.5)
        let with = shot.render(scene)
        let c = path.last!
        var lit = 0
        for y in (Int(c.y) - 6)...(Int(c.y) + 6) { for x in (Int(c.x) - 7)...(Int(c.x) + 7) where with[y * size.width + x] == 255 { lit += 1 } }
        #expect(lit >= 5)
        scene.pointerLeft()
        Self.run(scene, seconds: 2)
        #expect(scene.breath.glow == 0)
    }

    @Test func clicksAndNonsenseNeverPileUp() {
        let scene = SnowPines(size: size, seed: 6)
        for k in 0..<400 {
            scene.pointerMoved(x: Double(k * 37 % 576), y: Double(k * 17 % 373))
            scene.pointerClicked(x: Double(k * 53 % 576), y: Double(k * 29 % 373))
            if k % 4 == 0 { scene.update(dt: 1.0 / 12) }
        }
        #expect(scene.lumps.count <= SnowPines.lumpCap)
        #expect(scene.puffs.count <= SnowPines.puffCap)
        scene.pointerClicked(x: .nan, y: 4)
        scene.pointerMoved(x: .infinity, y: .nan)
        scene.update(dt: 0.5)
        scene.update(dt: 0)
        Self.run(scene, seconds: 30, dt: 0.25)
        #expect(scene.pines.allSatisfy { $0.boughs.allSatisfy { $0.sag.isFinite && abs($0.sag) < 20 } })
    }

    // MARK: The night

    /// Now and then the cloud thins and the moon lights the stand: the snow brightens and the trees lay
    /// their shadows across it. Under a closed sky there is no moonlight and no shadow.
    @Test(arguments: [UInt64(1), 2, 3]) func theCloudThinsAndTheMoonLightsTheStand(seed: UInt64) {
        let scene = SnowPines(size: size, seed: seed)
        let shot = SnowPinesSnapshot(size: size)
        var moonlit: [UInt8]?, overcast: [UInt8]?
        var t = 0.0
        while t < 1800, moonlit == nil || overcast == nil {
            scene.update(dt: 0.25); t += 0.25
            if scene.weather.spell == .snowing { #expect(scene.moon.light < 0.15) }
            if overcast == nil, scene.weather.spell == .snowing, t > 30 { overcast = shot.render(scene) }
            if moonlit == nil, scene.moon.light > 0.6, scene.weather.clearness > 0.9 {
                #expect(scene.shadowsLaid)
                var shaded = 0
                for i in 0..<(scene.land.cols * scene.land.rows) where scene.land.shade[i] > 0 { shaded += 1 }
                #expect(shaded > 2000)
                moonlit = shot.render(scene)
            }
        }
        guard let moonlit, let overcast else { Issue.record("seed \(seed): no moonlit lull and snowfall in half an hour"); return }
        // The open snow (the bottom fifth) is brighter under the moon.
        let rows = (size.height * 4 / 5)..<size.height
        func lit(_ f: [UInt8]) -> Int { rows.reduce(0) { n, y in n + (0..<size.width).filter { f[y * size.width + $0] == 255 }.count } }
        #expect(lit(moonlit) > lit(overcast) * 3 / 2)
    }

    /// The drift lines deepen while it snows and are swept slowly downwind.
    @Test func driftsGrowWhileItSnowsAndAreSweptAlong() {
        let scene = SnowPines(size: size, seed: 11)
        var grew = false
        var t = 0.0
        while t < 900 {
            let depth = scene.driftDepth, at = scene.driftShift, sign = scene.weather.windSign
            Self.run(scene, seconds: 30, dt: 0.25); t += 30
            if scene.weather.spell == .snowing, scene.driftDepth > depth + 0.01 { grew = true }
            // Swept the way the wind blows (unless it turned in these thirty seconds).
            if scene.weather.windSign == sign { #expect((scene.driftShift - at) * sign > 1) }
        }
        #expect(grew)
        #expect(scene.driftDepth > 0.2 && scene.driftDepth <= 1)
    }

    /// A hare or a fox comes by every few minutes and leaves tracks; the falling snow fills them in.
    @Test func visitorsComeByAndTheSnowFillsTheirTracks() {
        let scene = SnowPines(size: size, seed: 3)
        var t = 0.0, kinds: Set<String> = [], crossed = false
        while t < 1200, !crossed {
            scene.update(dt: 1.0 / 12); t += 1.0 / 12
            if let v = scene.visitor {
                kinds.insert("\(v.kind)")
                #expect(abs(v.y - scene.land.laneY) < 0.06 * Double(size.height) + 6)
            } else if !kinds.isEmpty {
                crossed = true
            }
        }
        #expect(crossed, "nobody crossed in twenty minutes")
        #expect(scene.prints.count > 20)
        #expect(scene.prints.allSatisfy { abs(Double($0.y) - scene.land.laneY) < 0.06 * Double(size.height) + 10 })
        // Nobody else comes; the tracks fill in and are gone.
        scene.nextVisitor = .infinity
        Self.run(scene, seconds: 420, dt: 0.25)
        #expect(scene.prints.isEmpty)
    }

    /// A fox that has heard a mouse under the snow listens, crouches, leaps and dives in, then goes on.
    @Test func aFoxPouncesOnAMouseUnderTheSnow() {
        let scene = SnowPines(size: size, seed: 5)
        scene.nextVisitor = .infinity
        var fox = SnowPines.Visitor(kind: .fox, from: 120, dir: 1, laneY: scene.land.laneY, seed: 9)
        fox.act = .listen; fox.stalking = true; fox.pounced = true; fox.actLeft = 0.5
        scene.visitor = fox
        var acts: [SnowPines.Visitor.Act] = []
        let x0 = fox.x
        for _ in 0..<(12 * 6) {
            scene.update(dt: 1.0 / 12)
            guard let v = scene.visitor else { break }
            if acts.last != v.act { acts.append(v.act) }
        }
        #expect(Array(acts.prefix(5)) == [.listen, .crouch, .leap, .buried, .go])
        #expect(scene.prints.contains { $0.wide == 3 })
        #expect(scene.visitor!.x > x0 + 10)
    }

    // MARK: Any canvas

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319), PixelSize(width: 576, height: 373),
                      PixelSize(width: 600, height: 400)])
    func itFitsAnyCanvas(size: PixelSize) {
        for seed: UInt64 in SoakLength.some([1, 2, 3, 4]) {
            let scene = SnowPines(size: size, seed: seed)
            let shot = SnowPinesSnapshot(size: size)
            for round in 0..<4 {
                Self.run(scene, seconds: SoakLength.seconds(45))
                scene.pointerMoved(x: Double(size.width) * 2, y: -50)
                scene.pointerClicked(x: Double(round * 97 % size.width), y: Double(round * 53 % size.height))
                let frame = shot.render(scene)
                #expect(frame.contains(255))
            }
            // The slope climbs from one side to the other, under a sky with room in it.
            let land = scene.land
            let low = land.nearTop(land.rising ? 0 : size.width - 1), high = land.nearTop(land.rising ? size.width - 1 : 0)
            #expect(low - high > size.height / 4)
            #expect(high > size.height / 3)
            // The cabin stands on the far ridge where it shows, on the canvas.
            let c = land.column(land.cabinX)
            #expect(land.cabinX - scene.cabin.w > 0 && land.cabinX + scene.cabin.w < size.width)
            #expect(land.cabinY > land.farRidge[c] && land.cabinY < land.near[c])
            // Some of the stand is wholly on the canvas; every pine stands on the land.
            #expect(scene.pines.filter { $0.x - $0.tiers.last!.width > 0 && $0.x + $0.tiers.last!.width < Double(size.width) && $0.tip > 0 }.count >= 4)
            for p in scene.pines { #expect(p.foot >= Double(land.nearTop(Int(p.x)))) }
        }
    }
}
