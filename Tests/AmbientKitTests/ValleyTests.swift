import Foundation
import Testing
@testable import AmbientKit

// valley: a year in a valley (plan §6 row 5). Determinism, the palette, sizes, burn-in by luminance, the
// seasons advancing (the crown, the snow, the ice, the light), the year's events, and the hand — birds
// lifting from the tree, a stone in the pond, a crack in the ice, a shake of the tree, the stand-in —
// and (VX-1035) its frames pinned unchanged with no click, and a click storm that leaves it answering.

@Suite struct ValleyTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: Valley, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: Valley, seconds: Double, hand: inout WanderPointer?, dt: Double = dt) {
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

    static func run(_ s: Valley, seconds: Double, dt: Double = dt) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none, dt: dt)
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "valley")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(Valley.self))
        #expect(Valley.isColor)
        #expect(ValleyPalette.seasons.allSatisfy { $0.count == VInk.count })
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = Valley(size: Self.size, seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "valley", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "valley")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 16)
    }

    /// Indexed pixel art: every pixel is an ink of one of the two light steps the hour stands between,
    /// so a frame never shows more than two inks' worth of colours.
    @Test func everyPixelIsAnInkOfThePalette() {
        let s = Valley(size: Self.size, seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        for _ in 0..<SoakLength.count(10) {
            Self.run(s, seconds: 37, hand: &hand)
            let px = Self.paint(s, into: c)
            var inks = Set<UInt32>()
            for k in 0...Valley.steps { for i in 0..<VInk.count { inks.insert(s.luts[k * 256 + i]) } }
            #expect(px.allSatisfy { inks.contains($0) })
            #expect(Set(px).count <= 2 * VInk.count)
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = Valley(size: size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        for _ in 0..<SoakLength.count(6) {
            Self.run(s, seconds: 100, hand: &hand, dt: 1.0 / 8)
            _ = Self.paint(s, into: c)
        }
        #expect(s.weather.particles.count <= ValleyWeather.maxParticles)
        #expect(s.weather.particles.allSatisfy { $0.p.isFinite })
        #expect(s.pond.rings.count < 100)
        #expect(s.life.birds.allSatisfy { $0.p.isFinite })
        #expect(s.tree.sw < size.width && s.tree.origin.x + s.tree.sw / 2 > 0)
        #expect(s.geo.pondTop.contains { $0 > s.geo.eye })
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes — a whole year — no pixel is
    /// bright (luminance over 0.5) in more than ~60% of samples, left alone and under a wandering hand.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = Valley(size: size, seed: 3)
        var hand: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            Self.run(s, seconds: 5, hand: &hand, dt: 1.0 / 10)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("valley nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The year

    /// Over twenty minutes the whole year goes by: the crown blossoms, leafs out, turns and goes bare;
    /// snow lies and the pond freezes in winter and both are gone in summer; the palette moves with it;
    /// and days and nights cross it several times a season.
    @Test(arguments: SoakLength.some([UInt64(1), 7, 21]))
    func theSeasonsAdvance(seed: UInt64) {
        let s = Valley(size: PixelSize(width: 288, height: 187), seed: seed)
        var seasons = Set<Int>()
        var maxBloom = 0.0, maxTurned = 0.0, minLeaves = 1.0, maxLeaves = 0.0
        var snowInWinter = 0.0, iceInWinter = 0.0, snowInSummer = 0.0
        var nights = 0, wasNight = s.light > 1.5
        var grassBySeason = [Int: UInt32]()
        let dayL = UnsafeMutablePointer<UInt32>.allocate(capacity: 256), duskL = UnsafeMutablePointer<UInt32>.allocate(capacity: 256)
        let nightL = UnsafeMutablePointer<UInt32>.allocate(capacity: 256)
        defer { dayL.deallocate(); duskL.deallocate(); nightL.deallocate() }
        let step = 1.0 / 6
        for k in 0..<SoakLength.count(Int(Valley.yearLength / step)) {
            s.update(dt: step)
            let yp = s.yearPhase
            seasons.insert(s.season)
            let crown = s.tree.clumps
            let bloom = crown.reduce(0) { $0 + $1.bloom } / Double(crown.count)
            let leaves = crown.reduce(0) { $0 + $1.leaves } / Double(crown.count)
            maxBloom = max(maxBloom, bloom)
            maxLeaves = max(maxLeaves, leaves)
            minLeaves = min(minLeaves, leaves)
            maxTurned = max(maxTurned, crown.reduce(0) { $0 + ValleyTree.turned(yp, $1.jitter) } / Double(crown.count) * leaves)
            if yp > 0.8 && yp < 0.98 { snowInWinter = max(snowInWinter, s.weather.snowCover); iceInWinter = max(iceInWinter, s.weather.ice) }
            if yp > 0.3 && yp < 0.45 { snowInSummer = max(snowInSummer, s.weather.snowCover) }
            let night = s.light > 1.5
            if night && !wasNight { nights += 1 }
            wasNight = night
            if k % 300 == 0 {
                // The season's own day palette (weather and hour aside).
                let m = s.seasonMix
                ValleyPalette.build(season: m, overcast: 0, moon: 0, flash: false, day: dayL, dusk: duskL, night: nightL)
                grassBySeason[s.season] = dayL[Int(VInk.grass2)]
            }
        }
        guard SoakLength.provesBars else { return } // the whole year's: release's
        #expect(seasons == [0, 1, 2, 3])
        #expect(maxBloom > 0.7, "the crown never blossomed")
        #expect(maxLeaves > 0.8 && minLeaves < 0.05, "leaves \(minLeaves)…\(maxLeaves)")
        #expect(maxTurned > 0.4, "the crown never turned")
        #expect(snowInWinter > 0.6, "winter snow \(snowInWinter)")
        #expect(iceInWinter > 0.6, "winter ice \(iceInWinter)")
        #expect(snowInSummer == 0)
        // About thirteen days in the year: three or four a season.
        #expect(nights >= 12 && nights <= 15, "\(nights) nights")
        #expect(Set(grassBySeason.values).count >= 3, "the meadow wore \(Set(grassBySeason.values).count) colours")
    }

    /// The year's events turn up in their seasons: showers and storms, snowfall, geese, the fox, the
    /// swallows and the fireflies, a rainbow.
    @Test func theYearsEventsComeInTheirSeasons() {
        var rain = false, snow = false, storm = false, bow = false, geese = false, fox = false
        var swallows = false, fireflies = false, bolt = false, mist = false
        var misplaced: [String] = []
        for seed in SoakLength.some([UInt64(2), 5]) {
            let s = Valley(size: PixelSize(width: 288, height: 187), seed: seed)
            let step = 1.0 / 8
            var lastEvent = s.weather.event, geeseWere = s.life.geeseActive
            for _ in 0..<SoakLength.count(Int(2 * Valley.yearLength / step)) {
                s.update(dt: step)
                let w = s.weather
                let yp = s.yearPhase
                if w.rain > 0.2 { rain = true; if w.temperature <= 0 { misplaced.append("rain at \(w.temperature)°") } }
                if w.snowfall > 0.2 { snow = true; if w.temperature >= 1 { misplaced.append("snow at \(w.temperature)°") } }
                // Each event is judged by when it began.
                if w.event != lastEvent, w.event == .storm, s.season != 1 { misplaced.append("a storm in season \(s.season)") }
                lastEvent = w.event
                if w.event == .storm && w.stormBuilt { storm = true }
                if s.sky.boltLeft > 0 { bolt = true }
                if s.sky.bow > 0.5 { bow = true }
                if s.life.geeseActive && !geeseWere {
                    geese = true
                    if !(yp > 0.5 && yp < 0.72) && !(yp > 0.06 && yp < 0.2) { misplaced.append("geese at \(yp)") }
                }
                geeseWere = s.life.geeseActive
                if s.life.foxActive { fox = true }
                if s.swallowsOut { swallows = true; if s.season == 3 { misplaced.append("swallows in winter") } }
                if s.fireflyAmount > 0.5 { fireflies = true; if s.season > 1 { misplaced.append("fireflies in season \(s.season)") } }
                if w.mist > 0.3 { mist = true }
            }
        }
        #expect(misplaced.isEmpty, "\(Set(misplaced).sorted().prefix(6))")
        guard SoakLength.provesBars else { return } // what two years bring: release's
        #expect(rain && snow && storm && bolt)
        #expect(bow, "no rainbow in two years of two valleys")
        #expect(geese && fox && swallows && fireflies && mist)
    }

    @Test func differentSeedsOpenAtDifferentTimesOfYear() {
        let phases = (0..<12).map { Valley(size: PixelSize(width: 160, height: 104), seed: UInt64($0)).season }
        #expect(Set(phases).count >= 3)
    }

    // MARK: The hand

    /// Coming near the tree lifts its birds; once the hand has gone they circle back to their perches.
    @Test(arguments: [UInt64(4), 11])
    func birdsLiftWhenThePointerComesNearAndComeBack(seed: UInt64) {
        let s = Valley(size: Self.size, seed: seed)
        Self.run(s, seconds: 2)
        let present = ValleyLife.birdsIn(s.season)
        let perched = { s.life.birds.prefix(present).filter { $0.state == .perched }.count }
        // Settle any bird that is out on its own.
        for _ in 0..<60 where perched() < present { Self.run(s, seconds: 1) }
        #expect(perched() == present)
        // Far from the tree: nothing.
        s.pointerMoved(x: Double(Self.size.width) - 5, y: Double(Self.size.height) - 5)
        Self.run(s, seconds: 0.5)
        #expect(perched() == present)
        // Into the crown: every one lifts.
        let b = s.tree.crownBounds
        s.pointerMoved(x: (b.min.x + b.max.x) / 2, y: b.max.y)
        Self.run(s, seconds: 0.5)
        #expect(perched() == 0)
        let lifted = s.life.birds.prefix(present).map(\.p)
        Self.run(s, seconds: 1.5)
        for (before, after) in zip(lifted, s.life.birds.prefix(present).map(\.p)) { #expect(after.distance(to: before) > 10) }
        // While the hand stays by the tree they keep off.
        Self.run(s, seconds: 20)
        #expect(perched() == 0)
        s.pointerLeft()
        var home = Set<Int>()
        for _ in 0..<60 {
            Self.run(s, seconds: 1)
            for (i, bird) in s.life.birds.prefix(present).enumerated() where bird.state == .perched { home.insert(i) }
        }
        #expect(home.count == present, "only \(home.count) of \(present) came home")
    }

    @Test func aClickOnOpenWaterDropsAStoneAndOnIceCracksIt() {
        let s = Valley(size: Self.size, seed: 8)
        Self.run(s, seconds: 1)
        let p = s.geo.pondCenter
        s.weather.ice = 0
        let rings = s.pond.rings.count
        s.pointerClicked(x: p.x, y: p.y)
        #expect(s.pond.rings.count == rings + 3)
        #expect(s.pond.droplets.count >= 8)
        #expect(s.pond.cracks.isEmpty)
        // The rings spread and fade.
        let r0 = s.pond.rings.last!
        Self.run(s, seconds: 1)
        #expect(s.pond.rings.contains { $0.c == r0.c && $0.age > 0.9 })
        Self.run(s, seconds: 4)
        #expect(!s.pond.rings.contains { $0.c == r0.c })
        // Frozen: a click cracks it instead, and the cracks stay until the thaw.
        s.weather.ice = 1
        let before = s.pond.rings.count
        s.pointerClicked(x: p.x, y: p.y)
        #expect(s.pond.cracks.count >= 10)
        #expect(s.pond.rings.count <= before)
        #expect(s.pond.cracks.allSatisfy { $0.a.distance(to: p) < 120 && $0.b.distance(to: p) < 120 })
        // And they are drawn: dark lines on the ice round the point.
        let c = ColorCanvas(size: Self.size)
        _ = Self.paint(s, into: c)
        var dark = 0
        for y in Int(p.y) - 8...Int(p.y) + 8 {
            for x in Int(p.x) - 30...Int(p.x) + 30 where s.frame.get(x, y) == VInk.water { dark += 1 }
        }
        #expect(dark > 12, "\(dark) crack pixels")
    }

    // MARK: Unchanged but for the ice (VX-1035 S1, R-1035-1: "leave the existing one as is")

    /// FNV-1a, 64-bit, over a colour frame's pixels.
    static func hash(_ px: UnsafeMutableBufferPointer<UInt32>) -> UInt64 {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        for p in px {
            for shift in stride(from: 0, to: 32, by: 8) {
                h ^= UInt64((p >> UInt32(shift)) & 0xFF)
                h = h &* 0x0000_0100_0000_01B3
            }
        }
        return h
    }

    /// The scene driven directly at 1/15 s (the Director's largest step), never through the Director,
    /// and hashed at each of `times` seconds; `clicks` land at their second, before that frame's steps.
    static func hashes(seed: UInt64, size: PixelSize, times: [Double],
                       clicks: [(at: Double, where: (Valley) -> Vec2)] = []) -> [UInt64] {
        let s = Valley(size: size, seed: seed)
        let c = ColorCanvas(size: size)
        var out: [UInt64] = []
        var steps = 0
        var pending = clicks.sorted { $0.at < $1.at }
        for t in times {
            while steps < Int((t * 15).rounded()) || (pending.first.map { Double(steps) / 15 >= $0.at } ?? false) {
                if let next = pending.first, Double(steps) / 15 >= next.at {
                    let p = next.where(s)
                    s.pointerClicked(x: p.x, y: p.y)
                    pending.removeFirst()
                    continue
                }
                s.update(dt: 1.0 / 15)
                steps += 1
            }
            c.clear(.black)
            s.draw(into: c)
            out.append(hash(c.pixels))
        }
        return out
    }

    static func spell(_ hashes: [UInt64]) -> String {
        hashes.map { String(format: "0x%016llX", $0) }.joined(separator: ", ")
    }

    static let pinTimes: [Double] = [0, 1, 5, 30, 120]

    /// With no click, the valley paints exactly what it painted before the ice fix (the hashes were
    /// taken from the code before it): summer and deep winter, the Pro's size and the Air's.
    @Test(arguments: [(UInt64(8), 576, 373), (6, 576, 373), (26, 490, 319), (33, 490, 319)])
    func withNoClickTheValleyPaintsWhatItAlwaysDid(seed: UInt64, w: Int, h: Int) {
        let got = Self.hashes(seed: seed, size: PixelSize(width: w, height: h), times: Self.pinTimes)
        print("valley pin seed \(seed) \(w)x\(h): \(Self.spell(got))")
        #expect(got == Self.unchanged[seed], "the valley moved: \(Self.spell(got))")
    }

    /// The first crack of a winter, and the first stone of a summer, draw exactly as they did.
    @Test(arguments: [UInt64(6), 8])
    func theFirstCrackAndTheFirstStoneDrawAsTheyDid(seed: UInt64) {
        let got = Self.hashes(seed: seed, size: Self.size, times: [2, 2.2, 4, 12, 40],
                              clicks: [(2, { $0.geo.pondCenter })])
        print("valley first-click pin seed \(seed): \(Self.spell(got))")
        #expect(got == Self.firstClick[seed], "the first click moved: \(Self.spell(got))")
    }

    /// Taken from the code before the ice fix (branch `vx-1035/clicks` at `c3b1916`, release and debug alike).
    static let unchanged: [UInt64: [UInt64]] = [
        8: [0x4BD7_3B16_B469_D908, 0xB754_0408_3B03_33B9, 0xF432_74C0_813A_7644, 0xBADA_8305_C781_BC56, 0x585C_54CA_71C0_7E49],
        6: [0xAEC4_8A17_6AFE_D73B, 0x7F03_5912_D93F_A5F6, 0x28F4_9A1B_3D15_B6EB, 0x68F8_9A0B_F52A_4DFD, 0x754A_A555_0DDC_1466],
        26: [0x2DFA_7796_278E_FE61, 0x01E5_0A9F_703F_C5D9, 0x801B_6513_982E_6BF7, 0x732F_424D_2537_66E7, 0x9483_32DF_4D5D_0926],
        33: [0x13A2_82C7_403F_633D, 0xD9DD_F5CF_B3C2_444F, 0xDB32_90FF_4743_716C, 0x2227_0F10_73BF_D734, 0x57A3_60A6_6B45_8438],
    ]
    /// Seed 6 opens in deep winter (the click cracks the ice), seed 8 in summer (it drops a stone).
    static let firstClick: [UInt64: [UInt64]] = [
        6: [0xCADA_0513_3CE6_FA82, 0xD630_EB13_DADE_75F3, 0x0134_E9BC_234D_8DA2, 0x48F8_85F7_D0D1_A328, 0x1FFD_FE56_EFB3_76D2],
        8: [0xBF15_B154_7426_02AD, 0x80E6_2EAA_DE19_5FAA, 0x7B94_CAF1_72A3_0672, 0x78D9_6C9A_E628_9F86, 0x8CB1_A0AF_54B3_5BC1],
    ]

    // MARK: A click storm (VX-1035 §5: "breaking the ice stops doing anything")

    /// A point on the pond, anywhere on it.
    static func onThePond(_ s: Valley, _ rng: inout SplitMix64) -> Vec2 {
        let g = s.geo
        for _ in 0..<50 {
            let x = rng.range(g.pondCenter.x - g.pondRadius.x, g.pondCenter.x + g.pondRadius.x)
            let xi = Int(x)
            guard xi >= 0, xi < g.width, g.pondTop[xi] >= 0 else { continue }
            return Vec2(x, Double(rng.int(g.pondTop[xi], g.pondBottom[xi])))
        }
        return g.pondCenter
    }

    /// `count` clicks spread evenly over `seconds`, each handed over before its step, as the Director does.
    static func storm(_ s: Valley, count: Int = 400, seconds: Double = 20, seed: UInt64,
                      at point: (Valley, inout SplitMix64) -> Vec2, after each: ((Vec2) -> Void)? = nil) {
        var rng = SplitMix64(seed: seed)
        let dt = seconds / Double(count)
        for _ in 0..<count {
            let p = point(s, &rng)
            s.pointerClicked(x: p.x, y: p.y)
            each?(p)
            s.update(dt: dt)
        }
    }

    /// The lists the valley's hand fills stay bounded, however hard it clicks.
    static func expectBounded(_ s: Valley) {
        #expect(s.pond.cracks.count <= ValleyPond.maxCracks)
        #expect(s.pond.cracks.filter(\.standing).count <= ValleyPond.standingCracks)
        #expect(s.pond.rings.count <= ValleyPond.maxRings)
        #expect(s.pond.droplets.count <= ValleyPond.maxDroplets)
        #expect(s.pond.floaters.count <= 70)
        #expect(s.weather.particles.count <= ValleyWeather.maxParticles)
    }

    /// Red on the old code: the ice took about ten clicks (`cracks` filled to 240, and nothing emptied it
    /// before the thaw), and then no click cracked it for the rest of the winter. Now old cracks refreeze
    /// to make room, so every click cracks it.
    @Test func everyClickCracksTheIceAllWinterLong() {
        let s = Valley(size: Self.size, seed: 6)
        #expect(s.weather.ice > 0.95)
        var cracked = 0
        Self.storm(s, seed: 1, at: { v, rng in Self.onThePond(v, &rng) }) { p in
            if s.pond.cracks.contains(where: { $0.a == p && $0.standing }) { cracked += 1 }
        }
        #expect(cracked == 400, "only \(cracked) of 400 clicks cracked the ice")
        Self.expectBounded(s)
        #expect(s.weather.ice > 0.9, "the storm outlasted the winter")
    }

    /// Red on the old code: rings were refused once ninety stood, so a quick hand's stones stopped
    /// splashing. Now the most-spent rings fade out to make room, and every stone splashes.
    @Test func everyClickOnOpenWaterThrowsAStone() {
        let s = Valley(size: Self.size, seed: 8)
        #expect(s.weather.ice == 0)
        var splashed = 0
        Self.storm(s, seed: 2, at: { v, rng in Self.onThePond(v, &rng) }) { p in
            let fresh = s.pond.rings.filter { $0.c == p && $0.age == 0 }.count
            let thrown = s.pond.droplets.filter { $0.p == p && $0.age == 0 }.count
            if fresh == 3 && thrown == 10 { splashed += 1 }
        }
        #expect(splashed == 400, "only \(splashed) of 400 stones splashed")
        Self.expectBounded(s)
    }

    /// §5's pin: 400 clicks at scattered points across the whole picture in 20 seconds, in deep winter
    /// (the ice) and in summer (open water, the tree); after a settle, one more click on the pond still
    /// answers — the frames after it differ from the same storm without it — and every list is bounded.
    @Test(arguments: [UInt64(6), 8])
    func aClickStormLeavesTheValleyAnswering(seed: UInt64) {
        let a = Valley(size: Self.size, seed: seed), b = Valley(size: Self.size, seed: seed)
        let anywhere: (Valley, inout SplitMix64) -> Vec2 = { v, rng in
            Vec2(rng.range(0, Double(v.geo.width)), rng.range(0, Double(v.geo.height)))
        }
        Self.storm(a, seed: 3, at: anywhere)
        Self.storm(b, seed: 3, at: anywhere)
        Self.expectBounded(a)
        Self.run(a, seconds: 4)
        Self.run(b, seconds: 4)
        let p = a.geo.pondCenter + Vec2(a.geo.pondRadius.x * 0.3, 0)
        a.pointerClicked(x: p.x, y: p.y)
        Self.run(a, seconds: 0.5)
        Self.run(b, seconds: 0.5)
        let ca = ColorCanvas(size: Self.size), cb = ColorCanvas(size: Self.size)
        let fa = Self.paint(a, into: ca), fb = Self.paint(b, into: cb)
        var near = 0
        for y in 0..<Self.size.height {
            for x in 0..<Self.size.width where fa[y * Self.size.width + x] != fb[y * Self.size.width + x] {
                if Vec2(Double(x), Double(y)).distance(to: p) < 60 { near += 1 }
            }
        }
        #expect(near > 20, "the click after the storm changed \(near) pixels round it")
        Self.expectBounded(a)
    }

    @Test func aClickOnTheTreeShakesIt() {
        let s = Valley(size: Self.size, seed: 10)
        Self.run(s, seconds: 1)
        let b = s.tree.crownBounds
        s.pointerClicked(x: (b.min.x + b.max.x) / 2, y: (b.min.y + b.max.y) / 2)
        #expect(s.tree.shake == 1)
        Self.run(s, seconds: 0.25)
        let lifted = s.life.birds.prefix(ValleyLife.birdsIn(s.season)).filter { $0.state != .perched }.count
        #expect(lifted == ValleyLife.birdsIn(s.season))
        Self.run(s, seconds: 1)
        #expect(s.tree.shake < 0.1)
    }

    /// The hand's stand-in: something small appears at the pointer while it moves, and goes when it
    /// has gone.
    @Test func thePointerHasAStandIn() {
        let s = Valley(size: Self.size, seed: 13)
        let c = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 1)
        let p = Vec2(Double(Self.size.width) * 0.8, Double(Self.size.height) * 0.3)
        for _ in 0..<12 {
            s.pointerMoved(x: p.x, y: p.y)
            s.update(dt: Self.dt)
        }
        #expect(s.life.handFade > 0.9)
        #expect(s.life.handShown.distance(to: p) < 12)
        let marks: Set<UInt8> = [VInk.flower, VInk.flower2, VInk.gold1, VInk.glow, VInk.glowCore, VInk.snow, VInk.bird]
        func near() -> Int {
            _ = Self.paint(s, into: c)
            var n = 0
            let h = s.life.handShown
            for y in Int(h.y) - 3...Int(h.y) + 3 { for x in Int(h.x) - 3...Int(h.x) + 3 where marks.contains(s.frame.get(x, y)) { n += 1 } }
            return n
        }
        #expect(near() >= 2)
        s.pointerLeft()
        Self.run(s, seconds: 2)
        #expect(s.life.handFade < 0.05)
    }
}
