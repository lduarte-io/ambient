import Foundation
import Testing
@testable import AmbientKit

// shore: waves on a shore in colour pixel art (plan §6 row 16; reworked as VX-1035's S5). Determinism
// under a pinned clock, the palette, sizes, burn-in by luminance at noon and at night, the waves coming in
// sets, breaking from one end and running up the beach and back, the sand left wet and drying, the tide, a
// footprint washed away, a castle the water takes, the hand (a gull that scatters the sandpipers and the
// shoal), a click storm that leaves it answering, the weather, the light following the clock, and the
// shore left alone.

@Suite struct ShoreTests {
    static let size = PixelSize(width: 576, height: 373)
    static let small = PixelSize(width: 288, height: 187)
    static let dt = 1.0 / 12
    static let zone = TimeZone(identifier: "UTC")!

    /// A day of 2026 (172 = the June solstice) at this time, UTC.
    static func date(_ h: Int, _ m: Int, day: Int = 172) -> Date {
        Date(timeIntervalSince1970: 1_767_225_600 + Double(day - 1) * 86400 + Double(h * 3600 + m * 60))
    }

    /// A summer day of 2026 with the moon near full.
    static let fullMoonDay: Int = {
        var d = 150
        while abs(ShoreClock(date: date(0, 0, day: d), timeZone: zone).moonPhase - 0.5) > 0.02 { d += 1 }
        return d
    }()

    /// A scene on its own clock (pinned, so nothing depends on the machine or another test).
    static func make(_ size: PixelSize = size, seed: UInt64, at time: Date = date(12, 30)) -> ShoreScene {
        let env = AmbientEnvironment()
        env.now = time
        return ShoreScene(size: size, seed: seed, environment: env, timeZone: zone)
    }

    static func paint(_ s: ShoreScene, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: ShoreScene, seconds: Double, hand: inout WanderPointer?) {
        for _ in 0..<Int((seconds / dt).rounded()) {
            hand?.advance(dt: dt) { e in
                switch e {
                case let .moved(x, y): s.pointerMoved(x: x, y: y)
                case let .clicked(x, y): s.pointerClicked(x: x, y: y)
                case .left: s.pointerLeft()
                }
            }
            s.update(dt: dt)
        }
    }

    static func run(_ s: ShoreScene, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "shore")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(ShoreScene.self))
        #expect(ShoreScene.isColor)
    }

    @Test func theSameSeedClockAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = Self.make(seed: seed)
            var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 5)
            let c = ColorCanvas(size: Self.size)
            var all: [UInt32] = []
            for _ in 0..<4 {
                Self.run(s, seconds: SoakLength.seconds(15), hand: &hand)
                all += Self.paint(s, into: c)
            }
            return all
        }
        let a = frames(seed: 3)
        #expect(a == frames(seed: 3))
        #expect(a != frames(seed: 4))
    }

    @Test func throughTheDirectorItIsShownAsPainted() {
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "shore", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "shore")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 12) // colour, not the 1-bit dither
    }

    /// Indexed pixel art: at noon, in the gold evening, at dusk and at night, with clouds and the hand,
    /// every pixel is one of the palette's inks of that moment.
    @Test(arguments: [(12, 30), (19, 10), (20, 10), (23, 30), (3, 50)])
    func everyPixelIsAnInkOfThePalette(hour: Int, minute: Int) {
        let s = Self.make(seed: 6, at: Self.date(hour, minute, day: Self.fullMoonDay))
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        for step in 0..<3 {
            s.forcedCloud = step == 1 ? 0.6 : nil
            Self.run(s, seconds: SoakLength.seconds(40), hand: &hand)
            let px = Self.paint(s, into: c)
            let inks = Set(s.palette.map(\.packed))
            #expect(px.allSatisfy { inks.contains($0) })
            #expect(Set(px).count <= ShoreInk.count)
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 576, height: 373), PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = Self.make(size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        Self.run(s, seconds: SoakLength.seconds(300), hand: &hand)
        _ = Self.paint(s, into: c)
        let w = Double(size.width), h = Double(size.height)
        // The beach lies across the lower part: water above the waterline everywhere, sand below.
        for x in stride(from: 0, to: size.width, by: 7) {
            let shore = Double(s.sea.shoreY[x])
            #expect(shore > 0.4 * h && shore < 0.75 * h)
            #expect(Double(s.sea.edge[x]) >= shore - 0.01)
            #expect(Double(s.sea.edge[x]) < h + 1)
        }
        #expect(ShoreInk.isSea(s.frame.ink[3 * size.width + size.width / 2]))
        #expect(ShoreInk.isSand(s.frame.ink[(size.height - 2) * size.width + 3]) || s.frame.ink[(size.height - 2) * size.width + 3] >= ShoreInk.shell)
        #expect(s.sea.order.count <= s.sea.pool.count)
        #expect(s.sea.drops.count <= ShoreSea.dropCapacity)
        #expect(s.life.items.count <= ShoreLife.itemCapacity)
        for b in s.life.birds where b.mode != .away {
            #expect(b.p.isFinite)
            #expect(b.p.x > -60 && b.p.x < w + 60 && b.p.y > -40 && b.p.y < h + 20)
        }
        #expect(s.life.crab.p.isFinite)
        #expect(s.life.gulls.count < 10)
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — at noon (the brightest light, the sand at its palest) left alone
    /// and under a hand that keeps leaving footprints and castles; and at night, when the foam glows.
    @Test(arguments: SoakLength.some([(12, 30, false), (12, 30, true), (23, 30, false)]))
    func nothingBrightStaysStill(hour: Int, minute: Int, withHand: Bool) {
        let size = Self.small
        let s = Self.make(size, seed: 3, at: Self.date(hour, minute, day: Self.fullMoonDay))
        var hand: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            Self.run(s, seconds: 5, hand: &hand)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("shore nothingBrightStaysStill \(hour):\(minute)\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    /// The still parts of the picture — the water's ramp, the films, wet and dry sand, what lies on the
    /// sand — are never bright at noon; only what keeps moving is.
    @Test func atNoonOnlyWhatMovesIsBright() {
        let s = Self.make(seed: 1)
        s.refreshPalette()
        let moving: Set<UInt8> = [ShoreInk.caustic, ShoreInk.glint, ShoreInk.glintDim, ShoreInk.foam, ShoreInk.foamMid,
                                  ShoreInk.lace, ShoreInk.foamShade, ShoreInk.sheen, ShoreInk.birdBelly,
                                  ShoreInk.gullGrey, ShoreInk.beak]
        for i in 0..<ShoreInk.count where !moving.contains(UInt8(i)) {
            #expect(s.palette[i].luminance <= 0.5, "ink \(i) is bright at noon: \(s.palette[i].luminance)")
        }
    }

    // MARK: The waves

    /// Sheets of swash run up the beach past the waterline and slide back to it, again and again, each to
    /// its own height.
    @Test func wavesRunUpTheBeachAndSlideBack() {
        let s = Self.make(seed: 7)
        s.sea.forcedTide = 0
        let x = Self.size.width / 2
        var ups = 0, backs = 0
        var wasUp = false
        for _ in 0..<Int(SoakLength.seconds(180) / Self.dt) {
            s.update(dt: Self.dt)
            let run = Double(s.sea.edge[x] - s.sea.shoreY[x])
            if !wasUp, run > 8 * s.unit { ups += 1; wasUp = true }
            if wasUp, run < 1.5 * s.unit { backs += 1; wasUp = false }
        }
        let runups = s.sea.runups.map(Double.init)
        print("shore wavesRunUp: \(ups) up, \(backs) back; run-ups \(runups.map { Int($0) }) rows")
        guard SoakLength.provesBars else { return } // what three minutes bring: release's
        #expect(ups >= 8 && backs >= 7)
        #expect(runups.count >= 8)
        // Each to its own height: the biggest run well over half as far again as the smallest.
        let lo = runups.min() ?? 0, hi = runups.max() ?? 0
        #expect(hi > 1.5 * max(1, lo))
        #expect(hi > 0.12 * Double(Self.size.height))
    }

    /// A sheet's edge is scalloped: along the beach it runs further at its lobes than at the cusps between
    /// them, never a straight line.
    @Test func aSheetsEdgeIsScalloped() {
        let s = Self.make(seed: 8)
        s.sea.forcedTide = 0
        var best = 0.0
        for _ in 0..<Int(SoakLength.seconds(90) / Self.dt) {
            s.update(dt: Self.dt)
            var lo = Double.infinity, hi = -Double.infinity
            for x in (Self.size.width / 4)..<(Self.size.width / 4 + 100) {
                let run = Double(s.sea.edge[x] - s.sea.shoreY[x])
                lo = min(lo, run); hi = max(hi, run)
            }
            if lo > 10 { best = max(best, hi - lo) }
        }
        if SoakLength.provesBars { #expect(best > 3) }
    }

    /// No column steps out of line. Along a wave, neighbouring columns are never far apart while it rolls
    /// in, breaks and runs up the sand (the break spreads along the crest, and so does the start of the
    /// run-up, so a column that broke on the bar never leaves its neighbour, a hair deeper, far behind);
    /// and the water's edge on the sand is one line. Before, the white water and the sheets stood in
    /// vertical walls tens of rows high wherever the bar's depth just missed a column's breaking depth.
    @Test func noColumnStepsOutOfLine() {
        for seed: UInt64 in SoakLength.some([7, 11, 22]) {
            let s = Self.make(seed: seed)
            s.sea.forcedTide = 0
            let W = Self.size.width
            var worstWave: Float = 0, worstEdge: Float = 0
            for _ in 0..<Int(SoakLength.seconds(150) / Self.dt) {
                s.update(dt: Self.dt)
                for w in s.sea.order {
                    for x in 0..<(W - 1) {
                        // Rolling in, broken, or running up (draining and gone are the edge's to judge).
                        guard w.phase[x] <= ShoreWave.up, w.phase[x + 1] <= ShoreWave.up,
                              w.s[x] >= 0 || w.s[x + 1] >= 0 else { continue }
                        worstWave = max(worstWave, abs(w.s[x + 1] - w.s[x]))
                    }
                }
                for x in 0..<(W - 1) { worstEdge = max(worstEdge, abs(s.sea.edge[x + 1] - s.sea.edge[x])) }
            }
            print("shore noColumnStepsOutOfLine seed \(seed): worst step along a wave \(worstWave) rows, along the water's edge \(worstEdge) rows")
            #expect(worstWave < 8 * Float(s.unit), "seed \(seed): a wave stepped \(worstWave) rows between neighbouring columns")
            // The edge may notch a few rows at a scallop's cusp (a big sheet draining, its two sides a
            // step apart in time); a wall was tens of rows.
            #expect(worstEdge < 12 * Float(s.unit), "seed \(seed): the water's edge stepped \(worstEdge) rows")
        }
    }

    /// Waves break before they reach the beach: offshore of the waterline there is foam on the water.
    @Test func wavesBreakIntoFoamOffshore() {
        let s = Self.make(seed: 9)
        s.sea.forcedTide = 0
        let W = Self.size.width
        var most = 0
        for _ in 0..<SoakLength.count(60) {
            Self.run(s, seconds: 1)
            var offshore = 0
            for x in 0..<W {
                let shore = Int(s.sea.shoreY[x])
                for y in max(0, shore - Int(0.15 * Double(Self.size.height)))..<max(0, shore - 3) where s.sea.foam[y * W + x] > 100 {
                    offshore += 1
                }
            }
            most = max(most, offshore)
        }
        if SoakLength.provesBars { // what a minute brings: release's
            #expect(s.sea.breaks > 1000)
            #expect(most > 1500)
        }
    }

    /// Where a sheet has been the sand is left wet — glassy at first — and, out of the water's reach, it
    /// dries back.
    @Test func theSandIsLeftWetAndDries() {
        let s = Self.make(seed: 10)
        s.sea.forcedTide = 0
        Self.run(s, seconds: 30)
        let W = Self.size.width, x = W / 3
        // A pixel just past the waterline, which the water covers often.
        let y = Int(s.sea.shoreY[x]) + 4
        var maxWet: UInt8 = 0
        for _ in 0..<Int(20 / Self.dt) {
            s.update(dt: Self.dt)
            maxWet = max(maxWet, s.sea.wet[y * W + x])
        }
        #expect(maxWet >= 250) // glassy: the first moments run down fast, so a step may already have taken a little
        // Then the tide goes out a long way: that sand dries.
        s.sea.forcedTide = -0.3 * Double(Self.size.height)
        Self.run(s, seconds: 2)
        let wetNow = s.sea.wet[y * W + x]
        Self.run(s, seconds: 90)
        let later = s.sea.wet[y * W + x]
        #expect(later < wetNow && later < 40)
    }

    /// The tide creeps in and out: over a cycle the waterline moves a long way up and down the beach.
    /// (Over half a cycle the range hangs on where the tide stood at the start.)
    @Test func theTideComesInAndGoesOut() {
        let s = Self.make(Self.small, seed: 11)
        var lo = Double.infinity, hi = -Double.infinity
        for _ in 0..<SoakLength.count(Int(s.sea.tidePeriod)) {
            s.update(dt: 1)
            lo = min(lo, s.sea.meanWaterline); hi = max(hi, s.sea.meanWaterline)
        }
        print("shore theTide: the waterline moved \(Int(hi - lo)) rows")
        if SoakLength.provesBars { #expect(hi - lo > 0.08 * Double(Self.small.height)) }
    }

    // MARK: The hand

    /// A click on wet sand leaves a footprint; the next wave to reach it washes it away.
    @Test func aFootprintIsWashedAwayByAWave() {
        let s = Self.make(seed: 13)
        s.sea.forcedTide = 0
        Self.run(s, seconds: 20)
        let x = Self.size.width / 2
        // On wet sand a little up from the waterline, where the next waves run.
        let y = Double(s.sea.shoreY[x]) + 0.035 * Double(Self.size.height)
        while Double(s.sea.edge[x]) > y - 3 { s.update(dt: Self.dt) }
        s.pointerClicked(x: Double(x), y: y)
        s.pointerLeft()
        #expect(s.life.prints.count == 1)
        // It shows: the sand under it is shaded.
        let c = ColorCanvas(size: Self.size)
        let mark = s.life.prints[0]
        let withPrint = Self.paint(s, into: c)
        s.life.prints.removeAll()
        let without = Self.paint(s, into: c)
        s.life.prints.append(mark)
        let i = Int(mark.p.y) * Self.size.width + Int(mark.p.x)
        let around = (-3...3).flatMap { dy in (-3...3).map { dx in i + dy * Self.size.width + dx } }
        #expect(around.filter { withPrint[$0] != without[$0] }.count >= 4)
        var t = 0.0
        while !s.life.prints.isEmpty, t < 120 { s.update(dt: Self.dt); t += Self.dt }
        print("shore aFootprint: washed away after \(Int(t)) s")
        #expect(s.life.prints.isEmpty)
        #expect(s.life.washedPrints == 1)
    }

    /// Somebody's sandcastle on dry sand stands until the tide brings the water that far; then wave by wave
    /// it slumps and is gone. (A click there leaves a footprint, as anywhere on the sand.)
    @Test func aCastleOnDrySandIsWashedAwayWhenTheWaterComes() {
        let s = Self.make(seed: 14)
        s.sea.forcedTide = -s.sea.tideAmplitude
        Self.run(s, seconds: 10)
        let x = Self.size.width / 2
        let y = Double(Self.size.height) * 0.86
        s.life.castles.removeAll()
        s.life.castle(at: Vec2(Double(x), y))
        s.pointerClicked(x: Double(x) + 30, y: y)
        #expect(s.life.castles.count == 1)
        #expect(s.life.prints.count == 1)
        Self.run(s, seconds: 20)
        #expect(s.life.castles.first?.height == 1) // out of the water's reach it stands
        // The tide comes in high and big waves run right up.
        s.sea.forcedTide = s.sea.tideAmplitude * 1.6
        var t = 0.0, sinceWave = 1e9
        var slumping = false
        while !s.life.castles.isEmpty, t < 240 {
            slumping = slumping || (s.life.castles.first.map { $0.height < 0.8 && $0.height > 0.2 } ?? false)
            sinceWave += Self.dt
            if sinceWave > 15 { s.sea.spawn(rng: &s.rng, height: 1.6); sinceWave = 0 }
            s.update(dt: Self.dt)
            t += Self.dt
        }
        print("shore aCastle: washed away after \(Int(t)) s")
        #expect(s.life.castles.isEmpty)
        #expect(slumping) // taken little by little, not at a stroke
        #expect(s.life.washedCastles == 1)
    }

    /// The pointer is a gull: it glides after the pointer, a small bird over its small shadow; the
    /// sandpipers it comes near scatter and fly, and come down again at the water's edge.
    @Test func thePointerIsAGullThatScattersTheSandpipers() {
        let s = Self.make(seed: 15)
        Self.run(s, seconds: 10)
        let c = ColorCanvas(size: Self.size)
        // Over the water first: the shadow follows the pointer there.
        let p = Vec2(Double(Self.size.width) * 0.4, Double(Self.size.height) * 0.2)
        for k in 0..<24 {
            s.pointerMoved(x: p.x + Double(k % 2), y: p.y)
            s.update(dt: Self.dt)
        }
        #expect(s.life.handGull.p.distance(to: p) < 14 * s.unit)
        #expect(s.life.handGullFade > 0.9)
        let with = Self.paint(s, into: c).map { RGB(packed: $0).luminance }
        s.life.handGullFade = 0
        let without = Self.paint(s, into: c).map { RGB(packed: $0).luminance }
        s.life.handGullFade = 1
        var darker = 0, lighter = 0, total = 0
        for i in 0..<with.count where with[i] != without[i] {
            total += 1
            if with[i] < without[i] { darker += 1 } else { lighter += 1 }
        }
        // A bird (lighter than the water) and its shadow (darker), both small and crisp: nothing blobby.
        #expect(lighter >= 8 && darker >= 8)
        #expect(total < 80)
        // Then over to a sandpiper on the sand: it flies.
        guard let i = s.life.birds.firstIndex(where: { $0.mode == .foraging }) else { Issue.record("no sandpiper"); return }
        var q = p
        for _ in 0..<80 {
            q = q + (s.life.birds[i].p - q) * 0.2
            s.pointerMoved(x: q.x, y: q.y)
            s.update(dt: Self.dt)
            if s.life.birds[i].mode != .foraging { break }
        }
        #expect(s.life.birds[i].mode == .flying)
        #expect(s.life.flights >= 1)
        // They come down again a while later, at the water's edge.
        s.pointerLeft()
        Self.run(s, seconds: 12)
        #expect(s.life.birds.allSatisfy { $0.mode == .foraging })
    }

    /// Left alone, the sandpipers keep to the water's edge: on the sand, never far up it, never in the
    /// water — running up ahead of each sheet and back down after it.
    @Test func theSandpipersKeepToTheEdge() {
        let s = Self.make(seed: 16)
        var samples = 0, nearEdge = 0, wet = 0
        var ran = 0.0
        for _ in 0..<Int(SoakLength.seconds(120) / Self.dt) {
            s.update(dt: Self.dt)
            for b in s.life.birds where b.mode == .foraging {
                let e = Double(s.sea.edge[clamp(Int(b.p.x), 0, Self.size.width - 1)])
                samples += 1
                if b.p.y - e < 24 * s.unit { nearEdge += 1 }
                if b.p.y < e { wet += 1 }
                ran = max(ran, b.v.length)
            }
        }
        print("shore theSandpipers: \(nearEdge) of \(samples) near the edge, \(wet) in the water, fastest \(Int(ran)) px/s")
        #expect(wet == 0)
        guard SoakLength.provesBars else { return } // what two minutes bring: release's
        #expect(samples > 1000)
        #expect(Double(nearEdge) > 0.85 * Double(samples))
        #expect(ran > 40 * s.unit) // they really run
    }

    /// The shoal keeps to the water; the pointer coming over it (a gull to a fish) sends it darting away.
    @Test func theShoalDartsFromThePointer() {
        let s = Self.make(seed: 21)
        Self.run(s, seconds: 5)
        let before = s.life.shoalP
        #expect(Double(s.sea.shoreY[clamp(Int(before.x), 0, Self.size.width - 1)]) > before.y)
        for _ in 0..<12 {
            s.pointerMoved(x: s.life.shoalP.x + 6, y: s.life.shoalP.y + 3)
            s.update(dt: Self.dt)
        }
        #expect(s.life.shoalDarts >= 1)
        #expect(s.life.shoalP.distance(to: before) > 15 * s.unit)
        s.pointerLeft()
        Self.run(s, seconds: SoakLength.seconds(120))
        let p = s.life.shoalP
        #expect(p.x >= 0 && p.x < Double(Self.size.width))
        #expect(Double(s.sea.shoreY[clamp(Int(p.x), 0, Self.size.width - 1)]) > p.y)
    }

    /// Plan §5's click storm, by day and by night: 400 clicks at scattered points across 20 simulated
    /// seconds (sand and water alike); every list stays bounded (prints ≤ 40, rings ≤ 14, castles ≤ 3,
    /// spray ≤ 160, gulls ≤ 6, items ≤ 48, crab holes ≤ 4, waves ≤ the pool); and after a settle one more
    /// click still visibly answers, on the sand (a footprint) and on the water (a splash and its ring): the
    /// frames after it differ from the same run without it. Old marks make room for new ones — a click is
    /// never dropped.
    @Test(arguments: SoakLength.some([(12, 30), (23, 30)]))
    func aClickStormLeavesItAnswering(hour: Int, minute: Int) {
        func storm(_ lastClick: Vec2?) -> (frames: [[UInt32]], scene: ShoreScene) {
            let s = Self.make(seed: 31, at: Self.date(hour, minute, day: Self.fullMoonDay))
            s.sea.forcedTide = 0
            s.forcedWind = 0; s.forcedRain = 0; s.forcedCloud = 0
            var rng = SplitMix64(seed: 99)
            let w = Double(Self.size.width), h = Double(Self.size.height)
            var maxPrints = 0, maxRings = 0
            for step in 0..<Int(SoakLength.seconds(20) / Self.dt) {
                // 400 clicks over the 240 steps: one or two a step.
                for _ in 0..<(step % 3 == 0 ? 1 : 2) where step * 5 / 3 < 400 {
                    s.pointerClicked(x: rng.range(0, w), y: rng.range(0, h))
                }
                s.update(dt: Self.dt)
                maxPrints = max(maxPrints, s.life.prints.count)
                maxRings = max(maxRings, s.life.rings.count)
                #expect(s.life.prints.count <= ShoreLife.printCapacity)
                #expect(s.life.rings.count <= ShoreLife.ringCapacity)
                #expect(s.life.castles.count <= ShoreLife.castleCapacity)
                #expect(s.sea.drops.count <= ShoreSea.dropCapacity)
                #expect(s.life.gulls.count <= ShoreLife.gullCapacity)
                #expect(s.life.items.count <= ShoreLife.itemCapacity)
                #expect(s.life.holes.count <= 4)
                #expect(s.sea.order.count <= s.sea.pool.count)
            }
            if SoakLength.provesBars { // the whole storm's: release's
                #expect(maxPrints == ShoreLife.printCapacity) // the storm really filled them
                #expect(maxRings == ShoreLife.ringCapacity)
            }
            s.pointerLeft()
            Self.run(s, seconds: 6)
            if let p = lastClick { s.pointerClicked(x: p.x, y: p.y); s.pointerLeft() }
            let c = ColorCanvas(size: Self.size)
            var frames: [[UInt32]] = []
            for _ in 0..<6 {
                s.update(dt: Self.dt)
                frames.append(Self.paint(s, into: c))
            }
            return (frames, s)
        }
        let quiet = storm(nil)
        // On the sand, well up from the water; and out on the water.
        let x = Double(Self.size.width) * 0.5
        let sand = Vec2(x, Double(quiet.scene.sea.edge[Int(x)]) + 40 * quiet.scene.unit)
        let water = Vec2(x, Double(quiet.scene.sea.shoreY[Int(x)]) - 60 * quiet.scene.unit)
        for (name, at) in [("sand", sand), ("water", water)] {
            let clicked = storm(at)
            var differing = 0
            for (a, b) in zip(clicked.frames, quiet.frames) {
                for dy in -12...12 { for dx in -16...16 {
                    let i = (Int(at.y) + dy) * Self.size.width + Int(at.x) + dx
                    if a[i] != b[i] { differing += 1 }
                } }
            }
            print("shore aClickStorm \(hour):\(minute): the click after the storm on the \(name) changed \(differing) pixels near it over 6 frames")
            #expect(differing >= 40, "the click after the storm on the \(name) did not answer")
        }
        #expect(quiet.scene.life.prints.count <= ShoreLife.printCapacity)
    }

    /// The waves come in sets: runs of bigger waves building to a biggest, with lulls of small ones
    /// between; and each wave breaks first at one end, the break running along its crest.
    @Test func wavesComeInSetsAndPeel() {
        let s = Self.make(seed: 22)
        s.sea.forcedTide = 0
        var heights: [Double] = []
        var seen = Set<Int>()
        var peeled = 0, watched = 0
        var partly: [Int: Double] = [:]
        for step in 0..<Int(SoakLength.seconds(300) / Self.dt) {
            s.update(dt: Self.dt)
            for w in s.sea.order {
                if seen.insert(w.serial).inserted { heights.append(w.height) }
                // How long is the wave part swell, part broken? (Breaking everywhere at once: no time.)
                var swell = 0, broken = 0
                for x in stride(from: 0, to: Self.size.width, by: 8) {
                    if w.phase[x] == ShoreWave.swell { swell += 1 } else if w.phase[x] == ShoreWave.bore { broken += 1 }
                }
                if swell > 8, broken > 8 { partly[w.serial, default: 0] += Self.dt }
            }
            _ = step
        }
        for (_, t) in partly { watched += 1; if t > 1.0 { peeled += 1 } }
        let big = heights.filter { $0 > 0.6 }.count, small = heights.filter { $0 < 0.35 }.count
        print("shore wavesComeInSets: \(s.sea.sets) sets, \(heights.count) waves (\(big) big, \(small) small); \(peeled) of \(watched) peeled over a second or more")
        guard SoakLength.provesBars else { return } // what five minutes bring: release's
        #expect(s.sea.sets >= 5)
        #expect(big >= 8 && small >= 5)
        #expect(peeled >= 8)
    }

    /// A gull now and then comes down and stands at the water's edge, and later flies on.
    @Test func aGullLandsAtTheWatersEdge() {
        let s = Self.make(Self.small, seed: 23)
        var stood = false, stoodDry = true
        for _ in 0..<Int(SoakLength.seconds(20 * 60) / Self.dt) {
            s.update(dt: Self.dt)
            for g in s.life.gulls where g.mode == .standing {
                stood = true
                if g.p.y < Double(s.sea.edge[clamp(Int(g.p.x), 0, Self.small.width - 1)]) - 3 { stoodDry = false }
            }
        }
        print("shore aGullLands: \(s.life.gullsLanded) landed of \(s.life.gullsPassed)")
        if SoakLength.provesBars { #expect(stood && s.life.gullsLanded >= 1) }
        #expect(stoodDry)
        #expect(s.life.gulls.count <= ShoreLife.gullCapacity)
    }

    /// Weather: an onshore wind puts whitecaps on the deep water; rain dimples the water and the wet
    /// sand and greys the light; with neither, the picture has neither.
    @Test func theWeatherShowsOnThePicture() {
        func look(wind: Double, rain: Double) -> (deepFoam: Int, palette: [RGB], frame: [UInt32]) {
            let s = Self.make(seed: 24)
            s.forcedWind = wind; s.forcedRain = rain; s.forcedCloud = rain
            s.sea.forcedTide = 0
            Self.run(s, seconds: 8)
            let c = ColorCanvas(size: Self.size)
            let px = Self.paint(s, into: c)
            var foam = 0
            for y in 0..<(Self.size.height / 4) { for x in 0..<Self.size.width where ShoreInk.isFoam(s.frame.ink[y * Self.size.width + x]) { foam += 1 } }
            return (foam, s.palette, px)
        }
        let calm = look(wind: 0, rain: 0), windy = look(wind: 1, rain: 0), wet = look(wind: 0, rain: 1)
        print("shore theWeather: foam on the far water calm \(calm.deepFoam), windy \(windy.deepFoam)")
        #expect(windy.deepFoam > calm.deepFoam + 40)
        let dry = Int(ShoreInk.dry)
        #expect(wet.palette[dry].luminance < calm.palette[dry].luminance)
        #expect(wet.frame != calm.frame)
    }

    // MARK: The light

    /// The light follows the clock: noon is bright with the sun's glitter on the water; the evening's sun
    /// is low and gold, its shadows long; at night the water is deep blue, the foam phosphorescent, and the
    /// moon lays its glitter.
    @Test func theLightFollowsTheClock() {
        let day = Self.fullMoonDay
        func look(_ h: Int, _ m: Int) -> (scene: ShoreScene, palette: [RGB], glints: Int) {
            let s = Self.make(seed: 17, at: Self.date(h, m, day: day))
            s.forcedCloud = 0
            Self.run(s, seconds: 4)
            let c = ColorCanvas(size: Self.size)
            _ = Self.paint(s, into: c)
            let glints = (0..<s.frame.count).filter { s.frame.ink[$0] == ShoreInk.glint || s.frame.ink[$0] == ShoreInk.glintDim }.count
            return (s, s.palette, glints)
        }
        let noon = look(12, 30), evening = look(18, 50), night = look(0, 30)
        let dry = Int(ShoreInk.dry), foam = Int(ShoreInk.foam), mid = Int(ShoreInk.water0 + 2)
        #expect(noon.palette[dry].luminance > 2 * night.palette[dry].luminance)
        // A gold evening: the sand warmer than at noon, the shadows long.
        let warmth = { (c: RGB) in Float(c.r) / max(1, Float(c.b)) }
        #expect(warmth(evening.palette[dry]) > warmth(noon.palette[dry]) * 1.2)
        #expect((evening.scene.shadow?.length ?? 0) > 2.5 * (noon.scene.shadow?.length ?? 1))
        // Night: deep blue water, the foam glowing green-blue, the moon up.
        let n = night.palette
        #expect(n[mid].b > n[mid].r && n[mid].luminance < 0.15)
        #expect(Int(n[foam].g) > Int(n[foam].r) + 60 && n[foam].luminance > 0.5)
        #expect(night.scene.moon > 0.3)
        print("shore theLight: glints noon \(noon.glints), evening \(evening.glints), night \(night.glints)")
        #expect(noon.glints > 150)
        #expect(evening.glints > 100)
        #expect(night.glints > 30)
    }

    // MARK: Left alone

    /// The tenth minute is not the first: over an hour gulls' shadows cross, the crab digs in and comes up,
    /// the sea leaves things on the sand and takes them back and strands a jellyfish or a starfish, the
    /// sandpipers leave and come back, and the tide turns.
    @Test func leftAloneTheShoreLives() {
        let s = Self.make(Self.small, seed: 2)
        var lo = Double.infinity, hi = -Double.infinity
        var crabHidden = false, crabOut = false
        for _ in 0..<Int(SoakLength.seconds(60 * 60) / Self.dt) {
            s.update(dt: Self.dt)
            lo = min(lo, s.sea.meanWaterline); hi = max(hi, s.sea.meanWaterline)
            crabHidden = crabHidden || s.life.crab.mode == .hidden
            crabOut = crabOut || (crabHidden && s.life.crab.mode == .walking)
        }
        let l = s.life
        print("shore leftAlone: gulls \(l.gullsPassed), crab digs \(l.crabDigs), deposited \(l.deposited), taken \(l.taken), stranded \(l.stranded), reclaimed \(l.reclaimed), flights \(l.flights), leavings \(l.leavings), wrack carried \(l.wrackCarried), tide \(Int(hi - lo)) rows")
        #expect(s.sea.order.count <= s.sea.pool.count)
        guard SoakLength.provesBars else { return } // what an hour brings: release's
        // The wrack line is the highest water's: the sheets carried it on at high water, and it lies on
        // the sand (above the water) wherever there is weed on it.
        #expect(l.wrackCarried >= 1)
        let onSand = (0..<Self.small.width).filter { l.wrack[$0] > 20 && l.wrackY[$0] > s.sea.edge[$0] }.count
        let weedy = (0..<Self.small.width).filter { l.wrack[$0] > 20 }.count
        #expect(weedy > Self.small.width / 5 && onSand >= weedy * 8 / 10)
        #expect(l.gullsPassed >= 20)
        #expect(l.crabDigs >= 2 && crabOut)
        #expect(l.deposited >= 20 && l.taken >= 8)
        #expect(l.stranded >= 2 && l.reclaimed >= 1)
        #expect(l.leavings >= 1)
        #expect(hi - lo > 0.08 * Double(Self.small.height))
    }
}
