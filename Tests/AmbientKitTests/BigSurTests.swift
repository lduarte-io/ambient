import Foundation
import Testing
@testable import AmbientKit

// big-sur: the California coast from a bluff (VX-1035 plan §6 row N5). Determinism, sizes, burn-in by
// luminance, the day's light and its fog, the cove's wave running up the sand and back, the clock as a
// pure function of dt, the pointer's answers, and the click storm (plan §5).

@Suite struct BigSurTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: BigSur, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    static func run(_ s: BigSur, seconds: Double, hand: inout WanderPointer?, dt: Double = dt) {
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

    static func run(_ s: BigSur, seconds: Double, dt: Double = dt) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none, dt: dt)
    }

    /// A scene at an hour of its day, in settled weather.
    static func make(_ size: PixelSize = size, seed: UInt64 = 5, at phase: Double = 0.3, fog: Double? = 0, storm: Double? = 0) -> BigSur {
        let s = BigSur(size: size, seed: seed)
        s.place(dayPhase: phase, day: 2)
        s.fogOverride = fog
        s.stormOverride = storm
        return s
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "big-sur")
        #expect(type != nil)
        #expect(type?.isColor == true)
        #expect(BigSur.name == "big-sur")
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = BigSur(size: Self.size, seed: seed)
            var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 9)
            let c = ColorCanvas(size: Self.size)
            var out: [UInt32] = []
            for _ in 0..<4 {
                Self.run(s, seconds: 6, hand: &hand)
                out += Self.paint(s, into: c)
            }
            return out
        }
        #expect(frames(seed: 11) == frames(seed: 11))
        #expect(frames(seed: 11) != frames(seed: 12))
    }

    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 576, height: 373), PixelSize(width: 600, height: 400), PixelSize(width: 864, height: 559)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        for phase in [0.1, 0.3, 0.6, 0.85] {
            let s = Self.make(size, seed: 3, at: phase, fog: nil, storm: phase == 0.3 ? 1 : nil)
            var hand: WanderPointer? = WanderPointer(size: size, seed: 4)
            let c = ColorCanvas(size: size)
            Self.run(s, seconds: 8, hand: &hand)
            for corner in [(0.0, 0.0), (Double(size.width) - 1, Double(size.height) - 1), (-40.0, 9999.0)] { s.pointerClicked(x: corner.0, y: corner.1) }
            let frame = Self.paint(s, into: c)
            #expect(Set(frame).count > 12, "the frame is nearly one colour at \(size)")
            // The layout keeps its proportions: sky at the top, the bluff at the bottom, sea between.
            #expect(BInk.isSky(s.land.base[2 * size.width + size.width / 3]))
            #expect(s.land.depth[(size.height - 2) * size.width + size.width / 2] == 9)
            #expect(BInk.isWater(s.land.base[Int(Double(size.height) * 0.5) * size.width + size.width / 8]))
            #expect(s.land.coveX0 < size.width && s.land.shore[size.width - 1] > s.land.cliffFoot[size.width - 1])
        }
    }

    // MARK: Burn-in

    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = BigSur(size: size, seed: 3)
        var hand: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240) // one whole day of the scene, every five seconds
        for _ in 0..<samples {
            Self.run(s, seconds: 5, hand: &hand, dt: 1.0 / 10)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worstAt = lit.indices.max { lit[$0] < lit[$1] } ?? 0
        let worst = Double(lit[worstAt]) / Double(samples)
        let top = lit.indices.sorted { lit[$0] > lit[$1] }.prefix(8).map { "(\($0 % size.width),\($0 / size.width)) \(lit[$0] * 100 / samples)%" }
        // Where in the day the worst pixel, and the worst one well away from it, are bright (the same
        // run again: it is deterministic).
        let far = lit.indices.filter { abs($0 % size.width - worstAt % size.width) + abs($0 / size.width - worstAt / size.width) > 16 }
        let second = far.max { lit[$0] < lit[$1] } ?? worstAt
        let again = BigSur(size: size, seed: 3)
        var hand2: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        var when: [[String]] = [[], []]
        var from: [Double?] = [nil, nil]
        for _ in 0..<samples {
            Self.run(again, seconds: 5, hand: &hand2, dt: 1.0 / 10)
            c.clear(.black)
            again.draw(into: c)
            for (j, at) in [worstAt, second].enumerated() {
                let bright = RGB(packed: c.pixels[at]).luminance > 0.5
                if bright, from[j] == nil { from[j] = again.dayPhase }
                if !bright, let f = from[j] { when[j].append(String(format: "%.3f–%.3f", f, again.dayPhase)); from[j] = nil }
            }
        }
        for j in 0..<2 { if let f = from[j] { when[j].append(String(format: "%.3f–end", f)) } }
        let phases = "worst bright at \(when[0].joined(separator: ", ")); next (\(second % size.width),\(second / size.width)) \(lit[second] * 100 / samples)% at \(when[1].joined(separator: ", "))"
        print("big-sur nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples, of \(size.width)×\(size.height); \(lit.filter { Double($0) > 0.5 * Double(samples) }.count) pixels over 50%; worst: \(top.joined(separator: " ")); \(phases)")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The day

    @Test(.sharedEnvironment) func theClockIsAPureFunctionOfAccumulatedTime() {
        let a = BigSur(size: Self.size, seed: 8), b = BigSur(size: Self.size, seed: 8)
        let start = a.dayPhase
        AmbientEnvironment.shared.now = Date(timeIntervalSince1970: 0)
        for _ in 0..<(15 * 90) { a.update(dt: 1.0 / 15) }
        AmbientEnvironment.shared.now = Date(timeIntervalSince1970: 500_000)
        for _ in 0..<(60 * 90) { b.update(dt: 1.0 / 60) }
        AmbientEnvironment.shared.followWallClock()
        #expect(abs(a.dayPhase - b.dayPhase) < 1e-6)
        var moved = a.dayPhase - start
        if moved < 0 { moved += 1 }
        #expect(abs(moved - 90 / BigSur.dayLength) < 1e-6, "ninety seconds is ninety seconds of its twenty-minute day")
    }

    @Test func theLightPassesThroughTheWholeDay() {
        let c = ColorCanvas(size: Self.size)
        func sky(_ phase: Double) -> (top: RGB, low: RGB, mean: Float) {
            let s = Self.make(at: phase)
            let f = Self.paint(s, into: c)
            var sum: Float = 0
            for p in f { sum += RGB(packed: p).luminance }
            // Left of the sun's path and clear of clouds as may be: sample a column's own inks.
            return (RGB(packed: s.lut[Int(BInk.sky0)]), RGB(packed: s.lut[Int(BInk.sky7)]), sum / Float(f.count))
        }
        let grey = sky(0.12), noon = sky(0.3), golden = sky(0.555), sunset = sky(0.615), dusk = sky(0.665), night = sky(0.85)
        #expect(noon.top.b > noon.top.r + 80, "midday is a brilliant blue")
        #expect(abs(Int(grey.low.r) - Int(grey.low.b)) < 30, "the marine layer's morning is grey")
        #expect(golden.low.r > golden.low.b + 100 && sunset.low.r > sunset.low.b + 100, "the horizon burns orange")
        #expect(sunset.top.luminance < noon.top.luminance)
        #expect(dusk.mean < noon.mean && night.mean < dusk.mean, "it darkens into night")
        #expect(night.mean < 0.22)
        #expect(Set([grey.low, noon.low, golden.low, sunset.low, dusk.low, night.low].map(\.packed)).count == 6)
    }

    @Test func theFogLiesOnTheWaterInTheMorningAndBurnsOff() {
        let s = BigSur(size: Self.size, seed: 6)
        var morning = 0.0, midday = 1.0
        for day in 0..<6 {
            s.place(dayPhase: 0.09, day: day); morning = max(morning, s.fog)
            #expect(s.fog > 0.55, "every morning has its marine layer")
            s.place(dayPhase: 0.32, day: day); midday = min(midday, s.fog)
            #expect(s.fog == 0, "it has burned off by midday")
        }
        // The bank hides the far headlands and the bridge; the clear hour shows them.
        let c = ColorCanvas(size: Self.size)
        let foggy = Self.make(at: 0.3, fog: 1), clear = Self.make(at: 0.3, fog: 0)
        let a = Self.paint(foggy, into: c), b = Self.paint(clear, into: c)
        let l = clear.land
        var hidden = 0, far = 0
        for y in 0..<l.H { for x in 0..<l.W where l.depth[y * l.W + x] == 2 || l.depth[y * l.W + x] == 3 {
            far += 1
            if a[y * l.W + x] == foggy.lut[Int(BInk.fog0)] || a[y * l.W + x] == foggy.lut[Int(BInk.fog1)] { hidden += 1 }
        } }
        #expect(a != b)
        #expect(Double(hidden) > 0.2 * Double(far), "the fog bank covers the far headlands (\(hidden) of \(far))")
    }

    @Test func someDaysBringAStormSwellAndSomeNightsTheFog() {
        let s = BigSur(size: Self.size, seed: 2)
        var storms = 0, nightFogs = 0, whales = 0
        for day in 0..<60 {
            s.place(dayPhase: 0.42, day: day)
            if s.storm > 0.9 { storms += 1; #expect(s.swellSize > 1.5) } else { #expect(s.swellSize < 1.3) }
            s.place(dayPhase: 0.9, day: day)
            if s.fog > 0.5 { nightFogs += 1 }
            if s.whaleDay(day) { whales += 1 }
        }
        #expect(storms > 3 && storms < 30, "storm swells come now and then (\(storms) of 60)")
        #expect(nightFogs > 10 && nightFogs < 50)
        #expect(whales > 15 && whales < 55)
    }

    // MARK: The sea

    /// Over a few swells the white water runs up the sand above the still-water line, and slides all
    /// the way back.
    @Test func aWaveBreaksRunsUpTheSandAndSlidesBack() {
        let s = Self.make(at: 0.3)
        let c = ColorCanvas(size: Self.size)
        let l = s.land
        var most = 0, least = Int.max, breaking = 0
        for _ in 0..<Int(3 * BigSurSea.period / Self.dt) {
            s.update(dt: Self.dt)
            let f = Self.paint(s, into: c)
            let foam = s.lut[Int(BInk.foam)], shade = s.lut[Int(BInk.foamShade)]
            var onSand = 0, inWater = 0
            for x in stride(from: l.coveX0 + 4, to: l.W, by: 3) {
                for y in Int(l.cliffFoot[x])..<Int(l.shore[x]) where f[y * l.W + x] == foam || f[y * l.W + x] == shade { onSand += 1 }
                for y in Int(l.shore[x])..<min(l.H, Int(l.shore[x]) + 40) where f[y * l.W + x] == foam { inWater += 1 }
            }
            most = max(most, onSand); least = min(least, onSand); breaking = max(breaking, inWater)
        }
        #expect(most > 60, "white water runs up the sand (\(most))")
        #expect(least < most / 6, "and slides back (\(least))")
        #expect(breaking > 80, "the wave breaks white in the cove (\(breaking))")
    }

    @Test func swellsBurstIntoSprayOnTheStacks() {
        let s = Self.make(at: 0.3)
        var most = 0
        for _ in 0..<Int(20 / Self.dt) {
            s.update(dt: Self.dt)
            most = max(most, s.sea.drops.filter { $0.life > 0 && $0.p.y < s.land.stackA.baseY - 4 }.count)
        }
        #expect(most > 12, "spray goes up the rocks (\(most))")
        #expect(s.sea.drops.count == BigSurSea.dropCap)
    }

    // MARK: The pointer

    @Test func theAnimalsAnswerThePointer() {
        let a = Self.make(), b = Self.make()
        let otter = a.life.otterHome
        Self.run(a, seconds: 0.5); Self.run(b, seconds: 0.5)
        #expect(!a.life.otterLooks && !a.life.sealsAlert)
        a.pointerMoved(x: otter.x + 20, y: otter.y - 10)
        Self.run(a, seconds: 1); Self.run(b, seconds: 1)
        #expect(a.life.otterLooks, "the otter looks up")
        a.pointerMoved(x: a.land.sealRock.cx, y: a.land.sealRock.baseY - 12)
        Self.run(a, seconds: 1); Self.run(b, seconds: 1)
        #expect(a.life.sealsAlert, "the seals lift their heads")
        // A gull veers from the hand held where it flies.
        let g = b.life.gulls[0].p
        a.pointerMoved(x: g.x + 6, y: g.y + 4)
        Self.run(a, seconds: 2); Self.run(b, seconds: 2)
        let moved = a.life.gulls[0].p.distance(to: b.life.gulls[0].p)
        #expect(moved > 8, "the gull veered \(moved) px")
        a.pointerLeft()
        Self.run(a, seconds: 3)
        #expect(!a.life.otterLooks && !a.life.sealsAlert)
        // The stand-in is drawn while the hand is there.
        let c = ColorCanvas(size: Self.size)
        let c1 = Self.make(), c2 = Self.make()
        c1.pointerMoved(x: 300, y: 60)
        Self.run(c1, seconds: 1); Self.run(c2, seconds: 1)
        #expect(Self.paint(c1, into: c) != Self.paint(c2, into: c))
    }

    @Test func aClickNearTheOtterSendsItUnderAndItSurfacesElsewhere() {
        let s = Self.make()
        let home = s.life.otterHome
        s.pointerClicked(x: home.x + 5, y: home.y)
        #expect(s.life.otterUnder > 0)
        #expect(s.life.otterHome != home)
        Self.run(s, seconds: 4)
        #expect(s.life.otterUnder == 0)
    }

    // MARK: The click storm (plan §5)

    /// Where a click lands for each kind of answer: open water, the bluff's flowers, the cypress, the sky.
    static func targets(_ s: BigSur) -> [(name: String, at: Vec2)] {
        let l = s.land
        let W = Double(l.W), H = Double(l.H)
        return [("water", Vec2(0.5 * W, 0.53 * H)), ("flowers", Vec2(0.5 * W, 0.95 * H)),
                ("cypress", Vec2((s.flora.crown.x0 + s.flora.crown.x1) / 2, (s.flora.crown.y0 + s.flora.crown.y1) / 2)),
                ("sky", Vec2(0.45 * W, 0.12 * H))]
    }

    @Test(arguments: SoakLength.some([0.3, 0.1, 0.62, 0.85]))
    func aClickStormLeavesItWorking(phase: Double) {
        for target in 0..<4 {
            let a = Self.make(seed: 7, at: phase, fog: nil, storm: nil), b = Self.make(seed: 7, at: phase, fog: nil, storm: nil)
            var rng = SplitMix64(seed: 99)
            // 400 clicks at scattered points across 20 simulated seconds, on both.
            let steps = Int(20 / Self.dt)
            var clicked = 0
            for i in 0..<steps {
                while clicked < (i + 1) * 400 / steps {
                    let x = rng.range(0, Double(Self.size.width)), y = rng.range(0, Double(Self.size.height))
                    a.pointerClicked(x: x, y: y); b.pointerClicked(x: x, y: y)
                    clicked += 1
                }
                a.update(dt: Self.dt); b.update(dt: Self.dt)
            }
            #expect(clicked == 400)
            // Every list it keeps is a fixed pool: the oldest makes room.
            #expect(a.sea.drops.count == BigSurSea.dropCap && a.sea.rings.count == BigSurSea.ringCap)
            #expect(a.flora.petals.count == BigSurFlora.petalCap && a.flora.butterflies.count == BigSurFlora.butterflyCap)
            #expect(a.life.gulls.count == 6)
            Self.run(a, seconds: 8); Self.run(b, seconds: 8)
            let c = ColorCanvas(size: Self.size)
            #expect(Self.paint(a, into: c) == Self.paint(b, into: c))
            // One more click still visibly answers.
            let t = Self.targets(a)[target]
            a.pointerClicked(x: t.at.x, y: t.at.y)
            var differs = false
            for _ in 0..<6 where !differs {
                Self.run(a, seconds: 0.25); Self.run(b, seconds: 0.25)
                differs = Self.paint(a, into: c) != Self.paint(b, into: c)
            }
            #expect(differs, "after the storm a click on the \(t.name) at phase \(phase) changed nothing")
        }
    }

    @Test func leftAloneForAnHourItStaysBoundedAndAlive() {
        let size = PixelSize(width: 288, height: 187)
        let s = BigSur(size: size, seed: 13)
        let c = ColorCanvas(size: size)
        var last: [UInt32] = []
        var changes = 0
        for _ in 0..<60 {
            Self.run(s, seconds: 60, dt: 1.0 / 8)
            let f = Self.paint(s, into: c)
            if f != last { changes += 1 }
            last = f
        }
        #expect(changes == 60)
        #expect(s.sea.drops.count == BigSurSea.dropCap && s.flora.petals.count == BigSurFlora.petalCap)
        #expect(s.dayIndex >= 3, "three of its days have gone by")
    }
}
