import Foundation
import Testing
@testable import AmbientKit

// fireflies: the firefly meadow in colour pixel art (plan §6 row 11). Determinism, the palette, sizes,
// burn-in by luminance, the field falling into step and apart again, the hand (a resting pointer
// gathers them, a fast one scatters them, a click is a clap and a ripple through the grass), and the slow
// cycles left alone.

@Suite struct FirefliesTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: FireflyMeadow, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: FireflyMeadow, seconds: Double, hand: inout WanderPointer?) {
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

    static func run(_ s: FireflyMeadow, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// Waking fireflies within `r` screen pixels of `p`.
    static func near(_ s: FireflyMeadow, _ p: Vec2, within r: Double) -> Int {
        s.swarm.flies.filter { $0.awake && $0.screen.distance(to: p) < r }.count
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "fireflies")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(FireflyMeadow.self))
        #expect(FireflyMeadow.isColor)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = FireflyMeadow(size: Self.size, seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "fireflies", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "fireflies")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 12) // colour, not the 1-bit dither
    }

    /// Indexed pixel art: at dusk, at full night, under mist, with the moon up or not, the hand's wisp
    /// and a visitor, every pixel is one of the palette's inks of that moment — never more colours than
    /// inks.
    @Test func everyPixelIsAnInkOfThePalette() {
        let s = FireflyMeadow(size: Self.size, seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        s.visitors.begin(.deer)
        for step in 0..<6 {
            s.forcedMist = step.isMultiple(of: 2) ? 1 : nil
            Self.run(s, seconds: SoakLength.seconds(120), hand: &hand)
            let px = Self.paint(s, into: c)
            let inks = Set(s.palette.map(\.packed))
            #expect(px.allSatisfy { inks.contains($0) })
            #expect(Set(px).count <= MeadowInk.count)
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = FireflyMeadow(size: size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        s.visitors.begin(.fox)
        Self.run(s, seconds: SoakLength.seconds(600), hand: &hand)
        _ = Self.paint(s, into: c)
        let w = Double(size.width)
        for f in s.swarm.flies {
            #expect(f.screen.isFinite)
            #expect(f.x > -0.1 * w && f.x < 1.1 * w)
            #expect(f.d >= 0.03 && f.d <= 0.97)
        }
        #expect(s.wind.gusts.count < 12)
        #expect(s.grass.count > 1000)
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps coming to rest.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = FireflyMeadow(size: size, seed: 3)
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
        print("fireflies nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: Falling into step

    /// The order parameter (1 all flashing as one): low while they keep their own time, high once they
    /// have listened a while, and low again after — over and over.
    @Test(arguments: SoakLength.some([UInt64(1), 2, 3]))
    func theFieldFallsIntoStepAndApartAgain(seed: UInt64) {
        let s = FireflyMeadow(size: Self.size, seed: seed)
        var windows: [Double] = []
        for _ in 0..<SoakLength.count(20 * 3) { // 20-second windows over 20 minutes
            var acc = 0.0
            let n = Int(20 / Self.dt)
            for _ in 0..<n { s.update(dt: Self.dt); acc += s.swarm.order }
            windows.append(acc / Double(n))
        }
        print("fireflies order by 20 s (seed \(seed)): " + windows.map { String(Int($0 * 100)) }.joined(separator: " "))
        #expect(windows[0] < 0.35) // at first, a scatter of sparks
        guard SoakLength.provesBars else { return } // falling into step and apart again takes the twenty minutes
        // A few stragglers never listen, so "as one" is most of them, not all.
        guard let peak = windows.firstIndex(where: { $0 > 0.68 }) else {
            Issue.record("they never fell into step"); return
        }
        // It took a while, and passed through clusters on the way.
        #expect(peak >= 2)
        #expect(windows[..<peak].contains { $0 > 0.2 && $0 < 0.68 } || peak >= 3)
        // Then they drift apart, and later fall into step again.
        guard let apart = windows[peak...].firstIndex(where: { $0 < 0.3 }) else {
            Issue.record("they never drifted apart"); return
        }
        #expect(windows[apart...].contains { $0 > 0.68 })
    }

    @Test func eachGlowLightsTheGrassNearIt() {
        let s = FireflyMeadow(size: Self.size, seed: 8)
        Self.run(s, seconds: 30)
        let c = ColorCanvas(size: Self.size)
        // Find a frame with a flash in the near half and look round it.
        for _ in 0..<120 {
            Self.run(s, seconds: Self.dt * 2)
            guard let f = s.swarm.flies.first(where: { $0.awake && $0.d > 0.5 && s.swarm.intensity($0) > 0.8 }) else { continue }
            _ = Self.paint(s, into: c)
            var litBlades = 0
            let W = Self.size.width
            for dy in -8...8 { for dx in -8...8 {
                let x = Int(f.screen.x) + dx, y = Int(f.screen.y) + dy
                guard x >= 0, y >= 0, x < W, y < Self.size.height else { continue }
                let ink = s.frame.ink[y * W + x]
                if ink >= MeadowInk.lit, ink <= MeadowInk.lit + 2, s.frame.z[y * W + x] & 1 == 1 { litBlades += 1 }
            } }
            #expect(litBlades >= 6, "only \(litBlades) lit blade pixels round a flash")
            return
        }
        Issue.record("no near flash in ten seconds")
    }

    // MARK: The hand

    /// A pointer left still is a light they gather round: well more of them near it than when nobody is
    /// there — but a little crowd, not the whole meadow.
    @Test(arguments: [UInt64(4), 9, 21])
    func aStillPointerGathersThem(seed: UInt64) {
        let fed = FireflyMeadow(size: Self.size, seed: seed), alone = FireflyMeadow(size: Self.size, seed: seed)
        Self.run(fed, seconds: 10)
        Self.run(alone, seconds: 10)
        let p = Vec2(0.45 * Double(Self.size.width), 0.66 * Double(Self.size.height))
        fed.pointerMoved(x: p.x, y: p.y)
        var nearFed = 0, nearAlone = 0
        for second in 0..<30 {
            if second == 4 { fed.pointerLeft() } // the Director says so after four still seconds
            Self.run(fed, seconds: 1)
            Self.run(alone, seconds: 1)
            guard second >= 8 else { continue }
            nearFed += Self.near(fed, p, within: 40)
            nearAlone += Self.near(alone, p, within: 40)
        }
        print("fireflies aStillPointerGathersThem(\(seed)): firefly-seconds within 40 px \(nearFed) vs \(nearAlone) alone")
        #expect(Double(nearFed) >= 2.5 * Double(max(nearAlone, 10)), "near the light: \(nearFed) vs \(nearAlone) alone")
        let crowd = fed.swarm.flies.filter { $0.interest > 0.2 }.count
        #expect(crowd <= MeadowSwarm.crowd(fed.geo) + 2)
        // Once the light has gone they lose interest and wander off.
        Self.run(fed, seconds: 70)
        #expect(!fed.swarm.flies.contains { $0.interest > 0.05 })
    }

    /// A pointer swept fast through them scatters them: the ones it passes go dark and fly off.
    @Test func aFastPointerScattersThem() {
        let s = FireflyMeadow(size: Self.size, seed: 5)
        Self.run(s, seconds: 10)
        // Gather a crowd first, then sweep through it.
        let p = Vec2(300, 250)
        s.pointerMoved(x: p.x, y: p.y)
        Self.run(s, seconds: 20)
        let before = Self.near(s, p, within: 40)
        #expect(before >= 5)
        var x = p.x - 60
        for _ in 0..<6 {
            x += 20 // 240 px a second
            s.pointerMoved(x: x, y: p.y)
            s.update(dt: Self.dt)
        }
        let dark = s.swarm.flies.filter { $0.awake && $0.dark > 0 }
        #expect(dark.count >= before / 2)
        #expect(dark.allSatisfy { s.swarm.intensity($0) == 0 })
        s.pointerLeft()
        Self.run(s, seconds: 1.2)
        let after = Self.near(s, p, within: 40)
        print("fireflies aFastPointerScattersThem: \(before) within 40 px before the sweep, \(after) after")
        #expect(after <= before / 2)
    }

    /// A click is a clap: every firefly dark for a beat, then flashing together, from the clap outward.
    @Test(arguments: [UInt64(2), 11])
    func aClapDarkensThenFlashesTogether(seed: UInt64) {
        let s = FireflyMeadow(size: Self.size, seed: seed)
        Self.run(s, seconds: 20)
        let p = Vec2(200, 280)
        s.pointerClicked(x: p.x, y: p.y)
        let awake = s.swarm.flies.filter(\.awake).count
        // The beat: dark.
        for _ in 0..<10 {
            s.update(dt: Self.dt)
            #expect(s.swarm.flies.allSatisfy { s.swarm.intensity($0) == 0 })
        }
        // Then all at once, nearest first.
        let flashedBefore = s.swarm.flashCount
        var firstNear: Double?, firstFar: Double?
        var t = 10 * Self.dt
        for _ in 0..<12 {
            s.update(dt: Self.dt)
            t += Self.dt
            for f in s.swarm.flies where f.awake && f.flashAge < Self.dt {
                let dist = f.screen.distance(to: p)
                if dist < 60, firstNear == nil { firstNear = t }
                if dist > 300, firstFar == nil { firstFar = t }
            }
        }
        let flashed = s.swarm.flashCount - flashedBefore
        #expect(Double(flashed) >= 0.9 * Double(awake), "\(flashed) of \(awake) flashed after the beat")
        if let n = firstNear, let f = firstFar { #expect(n < f) }
        #expect(s.swarm.order > 0.85)
    }

    @Test func aClapStartlesAVisitor() {
        let s = FireflyMeadow(size: Self.size, seed: 13)
        s.visitors.begin(.deer)
        Self.run(s, seconds: 20)
        let deer = s.visitors.visit[0]
        let x0 = deer.x
        s.pointerClicked(x: 300, y: 300)
        Self.run(s, seconds: 1.2)
        #expect(deer.act == .bolt)
        #expect(deer.tailUp > 0.5)
        Self.run(s, seconds: 30)
        #expect(!s.visitors.present) // gone off the far side
        #expect(abs(deer.x - x0) > 100)
    }

    // MARK: The ripple (VX-1099)

    /// Her words (2026-11-27): "it would be nice if clicking could make a grass ripple start in
    /// fireflies." A click sets a ring of bent grass spreading over the ground from where it landed: the
    /// grass leans away from the middle, each side its own way, and a nearer place is reached first.
    @Test func aClickRipplesTheGrassOutward() {
        let s = FireflyMeadow(size: Self.size, seed: 15)
        Self.run(s, seconds: 2)
        #expect(s.wind.ripples.isEmpty)
        let p = Vec2(288, 300)
        s.pointerClicked(x: p.x, y: p.y)
        #expect(s.wind.ripples.count == 1)
        guard let r = s.wind.ripples.first else { return }
        let d = s.depth(under: p), born = s.time
        /// The strongest lean the ripple asks at `x`, and when.
        func crest(at x: Double) -> (t: Double, w: Double) {
            var best = (t: born, w: 0.0)
            var t = born
            while t < born + MeadowWind.rippleLife {
                let w = s.wind.rippleBend(r, x, depth: d, t)
                if abs(w) > abs(best.w) { best = (t, w) }
                t += 1.0 / 60
            }
            return best
        }
        let near = crest(at: p.x + 60), far = crest(at: p.x + 150), left = crest(at: p.x - 60)
        // Away from the middle: right of it leans right, left of it leans left, as hard on either side.
        #expect(near.w > 0.4)
        #expect(left.w < -0.4)
        #expect(abs(near.w + left.w) < 1e-9)
        // The ring reaches the nearer place first, spent a little by the time it is at the farther.
        #expect(near.t < far.t)
        #expect(far.w > 0.25 && far.w < near.w)
        // Ahead of the ring the grass has not heard of it.
        #expect(s.wind.rippleBend(r, p.x + 150, depth: d, born + 0.2) == 0)
        // It is a ring on the ground, seen side-on: it has gone less far up the screen than across it.
        let across = crest(at: p.x + 100).t
        let row = s.geo.depth(atY: s.geo.groundY(d) - 100 / MeadowWind.rippleFlatten)
        var up = born
        var t = born, strongest = 0.0
        while t < born + MeadowWind.rippleLife {
            // (Straight above the middle the lean is nearly nothing: a little to one side of it.)
            let w = abs(s.wind.rippleBend(r, p.x + 12, depth: row, t))
            if w > strongest { strongest = w; up = t }
            t += 1.0 / 60
        }
        #expect(abs(up - across) < 0.25)
    }

    /// The ring shows: the grass pales in a band where it is passing, as under a gust's crest — against
    /// the same meadow at the same moment with no ripple. (The ripple alone, with no clap: a clap darkens
    /// the swarm, and the fireflies' light is on the grass too.)
    @Test func theRipplePalesTheGrassWhereItPasses() {
        func level(rippled: Bool) -> Double {
            let s = FireflyMeadow(size: Self.size, seed: 15)
            s.wind.gusts.removeAll()
            s.wind.nextGust = 1e9
            Self.run(s, seconds: 2)
            if rippled { s.wind.startRipple(atX: 288, depth: s.depth(under: Vec2(288, 300)), time: s.time) }
            Self.run(s, seconds: 1)
            let c = ColorCanvas(size: Self.size)
            _ = Self.paint(s, into: c)
            // A patch the ring is crossing a second on, to the right of where the click landed.
            var sum = 0, n = 0
            for y in 280..<330 {
                for x in 340..<400 {
                    let ink = Int(s.frame.ink[y * Self.size.width + x]) - Int(MeadowInk.grass)
                    if ink >= 0, ink <= MeadowInk.grassTop { sum += ink; n += 1 }
                }
            }
            return Double(sum) / Double(max(1, n))
        }
        let calm = level(rippled: false), ringed = level(rippled: true)
        print("fireflies theRipplePalesTheGrassWhereItPasses: mean grass level \(ringed) under the ring vs \(calm) without one")
        #expect(ringed > calm + 0.3)
    }

    /// A ripple spends itself and is gone, leaving the wind exactly as it would have been; and a run of
    /// clicks never keeps more than a handful going.
    @Test func aRippleDiesAwayAndAStormOfClicksIsBounded() {
        let s = FireflyMeadow(size: Self.size, seed: 15), calm = FireflyMeadow(size: Self.size, seed: 15)
        Self.run(s, seconds: 2)
        Self.run(calm, seconds: 2)
        for k in 0..<40 { s.pointerClicked(x: Double(20 + k * 13), y: Double(200 + k * 4)) }
        #expect(s.wind.ripples.count == MeadowWind.maxRipples)
        // The ones kept are the last ones clicked.
        #expect(s.wind.ripples.last?.x0 == Double(20 + 39 * 13))
        Self.run(s, seconds: MeadowWind.rippleLife + 0.5)
        Self.run(calm, seconds: MeadowWind.rippleLife + 0.5)
        #expect(s.wind.ripples.isEmpty)
        for x in stride(from: 10.0, to: 570, by: 70) {
            #expect(s.wind.at(x, 0.5, s.time) == calm.wind.at(x, 0.5, calm.time))
        }
    }

    /// A firefly perched on a blade stays on that blade's tip while a ring passes: it asks the wind
    /// where its blade is drawn asking it (the middle of the blade's band of depth), not at the blade's
    /// own depth, which a ring narrow in depth would answer differently.
    @Test func aPerchedFireflyRidesTheRingOnItsBladesTip() {
        let s = FireflyMeadow(size: Self.size, seed: 15)
        s.wind.gusts.removeAll()
        s.wind.nextGust = 1e9
        Self.run(s, seconds: 20)
        s.wind.startRipple(atX: 288, depth: 0.8, time: s.time)
        var perchedSteps = 0, worst = 0.0, apart = 0.0
        for _ in 0..<Int(3 / Self.dt) {
            let before = s.swarm.flies.map(\.perch)
            s.update(dt: Self.dt)
            // (One that was already perched: a fly alighting this step is still where it flew to.)
            for (i, f) in s.swarm.flies.enumerated() where f.perch >= 0 && f.perch == before[i] {
                let b = s.grass.blades[f.perch]
                let drawnDepth = MeadowGrass.depth(ofBand: MeadowGrass.band(b.d))
                // Where the blade's tip is drawn, and where it would be were the wind asked at the blade.
                let drawn = s.grass.tip(f.perch, wind: s.wind.at(Double(b.x), drawnDepth, s.time), time: s.time,
                                        flutter: s.flutter)
                let own = s.grass.tip(f.perch, wind: s.wind.at(Double(b.x), Double(b.d), s.time), time: s.time,
                                      flutter: s.flutter)
                let seat = Vec2(drawn.x, drawn.y - 0.8 * s.geo.scale(Double(b.d)))
                perchedSteps += 1
                worst = max(worst, f.screen.distance(to: seat))
                apart = max(apart, drawn.distance(to: own))
            }
        }
        print("fireflies aPerchedFireflyRidesTheRingOnItsBladesTip: \(perchedSteps) perched fly-steps; off its drawn tip by at most \(worst) px; the two askings up to \(apart) px apart")
        #expect(perchedSteps > 50)
        // The ring does make the two askings differ here, so the pin is not empty…
        #expect(apart > 4)
        // …and the fly is on the tip as drawn.
        #expect(worst < 0.01)
    }

    // MARK: Left alone

    /// The tenth minute is not the first: over 45 minutes the dusk deepens to full night and comes back,
    /// mist pools and lifts, visitors cross, a shooting star falls, gusts sweep the grass, and some
    /// fireflies go to rest in the deep of the night.
    @Test func leftAloneTheNightTurns() {
        let s = FireflyMeadow(size: PixelSize(width: 288, height: 187), seed: 2)
        var dusk = false, deep = false, backToDusk = false, misty = false, clear = false
        var meteors = 0, wasMeteor = false, gustiest = 0.0
        var minAwake = 1.0
        for _ in 0..<Int(SoakLength.seconds(45 * 60) / Self.dt) {
            s.update(dt: Self.dt)
            let n = s.night
            dusk = dusk || n < 0.1
            if n > 0.9 { deep = true }
            if deep, n < 0.1 { backToDusk = true }
            misty = misty || s.mistLevel > 0.5
            clear = clear || s.mistLevel < 0.02
            let m = s.sky.meteorAge >= 0
            if m, !wasMeteor { meteors += 1 }
            wasMeteor = m
            gustiest = max(gustiest, s.wind.gustiness(144, 0.5, s.time))
            minAwake = min(minAwake, Double(s.swarm.flies.filter(\.awake).count) / Double(s.swarm.flies.count))
        }
        guard SoakLength.provesBars else { return } // what 45 minutes bring: release's
        #expect(dusk && deep && backToDusk)
        #expect(misty && clear)
        #expect(s.visitors.visits >= 2)
        #expect(meteors >= 1)
        #expect(gustiest > 0.3)
        #expect(minAwake < 0.8)
    }

    /// A gust is seen arriving: as its front crosses, the grass under it bends hard and pales, then
    /// stands again behind it.
    @Test func aGustCrossesTheFieldAsAWave() {
        let s = FireflyMeadow(size: Self.size, seed: 15)
        s.wind.gusts.removeAll()
        s.wind.nextGust = 1e9
        let W = Double(Self.size.width)
        // With the prevailing wind, as nearly all of them come.
        let dir = s.wind.prevailing
        s.wind.gusts.append(MeadowGust(born: s.time, x0: dir > 0 ? -150 : W + 150, dir: dir, speed: 80, width: 70,
                                       wavelength: 60, strength: 0.7, skew: 0))
        var peakAt: [Double] = []
        for x in dir > 0 ? [100.0, 300, 500] : [W - 100, W - 300, W - 500] {
            var best = (t: 0.0, w: 0.0)
            var t = s.time
            for _ in 0..<(12 * 12) {
                t += Self.dt
                let w = s.wind.gustiness(x, 0.5, t)
                if w > best.w { best = (t, w) }
            }
            #expect(best.w > 0.4)
            peakAt.append(best.t)
        }
        // The crest reaches each place in turn, left to right, at the gust's speed.
        #expect(peakAt[0] < peakAt[1] && peakAt[1] < peakAt[2])
        #expect(abs((peakAt[2] - peakAt[0]) - 400 / 80) < 1)
        // And the grass pales under it: a patch round the crest shows its sheen, against the same patch
        // before the gust arrived.
        let xs = dir > 0 ? [100.0, 300, 500] : [W - 100, W - 300, W - 500]
        func paleness(at t: Double, around x: Double) -> Double {
            s.time = t
            let c = ColorCanvas(size: Self.size)
            _ = Self.paint(s, into: c)
            var sum = 0, n = 0
            for y in Int(s.geo.groundY(0.25))..<Int(s.geo.groundY(0.45)) {
                for xx in Int(x - 30)..<Int(x + 30) {
                    let ink = Int(s.frame.ink[y * Self.size.width + xx]) - Int(MeadowInk.grass)
                    if ink >= 0, ink <= MeadowInk.grassTop { sum += ink; n += 1 }
                }
            }
            return Double(sum) / Double(max(1, n))
        }
        let calm = paleness(at: peakAt[1] - 3, around: xs[1])
        let crest = paleness(at: peakAt[1], around: xs[1])
        print("fireflies aGustCrossesTheFieldAsAWave: mean grass level \(crest) under the crest vs \(calm) before it")
        #expect(crest > calm + 0.5)
    }
}
