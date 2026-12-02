import Foundation
import Testing
@testable import AmbientKit

// tea-garden: a Japanese garden through the four seasons (VX-1035 plan §6 row N3). Determinism, the
// palette, sizes, the year as a pure function of time, burn-in by luminance season by season (deep winter
// on its own), each season's signature, the bounded lists and the click storm, the spout, the koi and
// the hand.

@Suite struct TeaGardenTests {
    static let size = PixelSize(width: 576, height: 373)
    static let small = PixelSize(width: 288, height: 187)
    static let dt = 1.0 / 12

    static func paint(_ s: TeaGarden, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    static func run(_ s: TeaGarden, seconds: Double, hand: inout WanderPointer?, dt: Double = dt) {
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

    static func run(_ s: TeaGarden, seconds: Double, dt: Double = dt) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none, dt: dt)
    }

    /// How many pixels of the scene's last drawn frame carry one of these inks.
    static func count(_ s: TeaGarden, _ inks: [UInt8]) -> Int {
        var n = 0
        for i in 0..<s.frame.count where inks.contains(s.frame.ink[i]) { n += 1 }
        return n
    }

    static func drawn(_ s: TeaGarden) -> TeaGarden {
        let c = ColorCanvas(size: s.size)
        s.draw(into: c)
        return s
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "tea-garden")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(TeaGarden.self))
        #expect(TeaGarden.isColor)
        #expect(TeaGardenPalette.seasons.count == 4)
        #expect(TeaGardenPalette.seasons.allSatisfy { $0.count == TG.count })
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = TeaGarden(size: Self.size, seed: seed)
            var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 5)
            let c = ColorCanvas(size: Self.size)
            var all: [UInt32] = []
            for _ in 0..<3 {
                Self.run(s, seconds: SoakLength.seconds(12), hand: &hand)
                all += Self.paint(s, into: c)
            }
            return all
        }
        let a = frames(seed: 3)
        #expect(a == frames(seed: 3))
        #expect(a != frames(seed: 4))
    }

    /// Every size the pane can reach on both screens, in every season: it builds, runs under the hand,
    /// and paints a whole garden (a pond, koi in it, the bridge, plenty of colours).
    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 288, height: 187), PixelSize(width: 490, height: 319),
                      PixelSize(width: 576, height: 373), PixelSize(width: 735, height: 478), PixelSize(width: 864, height: 559)])
    func itIsRightAtEverySize(size: PixelSize) {
        for (k, year) in [0.15, 0.40, 0.64, 0.87].enumerated() {
            let s = TeaGarden(size: size, seed: UInt64(11 + k), year: year, day: 0.5)
            var hand: WanderPointer? = WanderPointer(size: size, seed: 2)
            Self.run(s, seconds: 6, hand: &hand)
            let c = ColorCanvas(size: size)
            let px = Self.paint(s, into: c)
            #expect(Set(px).count > 24, "only \(Set(px).count) colours at \(size.width)×\(size.height)")
            #expect(!s.garden.pondSpans.isEmpty)
            #expect(s.water.koi.count >= 5)
            #expect(!s.garden.bridge.isEmpty)
            #expect(!s.garden.rakeLines.isEmpty)
            #expect(!s.plants.maple.isEmpty && !s.plants.cherry.isEmpty)
            #expect(s.water.koi.allSatisfy { s.water.inPond(Int($0.p.x), Int($0.p.y)) }, "a koi left the pond")
        }
    }

    /// The year and the day are pure functions of accumulated time: the same seconds in large steps or
    /// small ones (the Director's many calls a frame at speed) reach the same point of the year.
    @Test func theYearIsAPureFunctionOfAccumulatedTime() {
        let a = TeaGarden(size: Self.small, seed: 9), b = TeaGarden(size: Self.small, seed: 9)
        let start = a.yearPhase
        for _ in 0..<(60 * 15) { a.update(dt: 1.0 / 15) }
        for _ in 0..<(60 * 120) { b.update(dt: 1.0 / 120) }
        #expect(abs(a.yearPhase - b.yearPhase) < 1e-9)
        #expect(abs(a.dayPhase - b.dayPhase) < 1e-9)
        var moved = a.yearPhase - start
        if moved < 0 { moved += 1 }
        #expect(abs(moved - 60 / TeaGarden.yearLength) < 1e-9)
        // And a year is a year: the seasons come round in order.
        let s = TeaGarden(size: Self.small, seed: 2, year: 0.0, day: 0.5)
        var seen: [Int] = []
        for _ in 0..<Int(TeaGarden.yearLength * 4) {
            s.update(dt: 0.25)
            if seen.last != s.season { seen.append(s.season) }
        }
        #expect(Array(seen.prefix(4)) == [0, 1, 2, 3])
    }

    // MARK: Burn-in

    /// Rail 8 (`nothingBrightStaysStill`, as in SceneTests, by luminance for colour): no pixel is bright
    /// (luminance over 0.5) in more than 60% of samples. The bar as written: the whole year, twenty
    /// simulated minutes, with the hand. Then each season alone (a quarter of the year, days and nights
    /// crossing it), and deep winter — the snow field, the danger — on its own.
    @Test(arguments: SoakLength.some([("year", 0.004, 20.0), ("spring", 0.004, 5.0), ("summer", 0.254, 5.0), ("autumn", 0.504, 5.0),
                                      ("winter", 0.754, 5.0), ("deep winter", 0.80, 2.4)]))
    func nothingBrightStaysStill(_ name: String, year: Double, minutes: Double) {
        let size = Self.small
        let s = TeaGarden(size: size, seed: 3, year: year, day: 0.3)
        let startSeason = s.season
        var hand: WanderPointer? = WanderPointer(size: size, seed: 3)
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        let each = SoakLength.seconds(minutes * 60) / Double(samples)
        for _ in 0..<samples {
            Self.run(s, seconds: each, hand: &hand, dt: 1.0 / 10)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("tea-garden nothingBrightStaysStill \(name): worst pixel bright in \(Int(worst * 100))% of samples")
        if name != "year" { #expect(startSeason == min(3, Int(year * 4))) }
        if name == "deep winter" { #expect(s.weather.snowCover > 0.6, "deep winter was not under snow") }
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples (\(name))") }
    }

    // MARK: The seasons' signatures

    @Test func springIsBlossom() {
        let s = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.15, day: 0.5))
        #expect(TGPlants.cherryBloom(0.15) > 0.95)
        #expect(Self.count(s, [TG.bloom1, TG.bloom2]) > 1500, "the cherry is not a pink cloud")
        #expect(s.weather.snowCover < 0.01 && s.weather.ice < 0.01)
        // Petals come down and lie on the ground and raft on the pond.
        Self.run(s, seconds: 60)
        #expect(s.weather.litter.contains { $0.ink == TG.bloom1 || $0.ink == TG.bloom2 })
        #expect(s.water.floaters.contains { $0.age < $0.life && ($0.ink == TG.bloom1 || $0.ink == TG.bloom2) })
        // The stages: bare, buds, full, gone to leaf.
        #expect(TGPlants.cherryBloom(0.03) == 0)
        #expect(TGPlants.cherryBloom(0.095) > 0.05 && TGPlants.cherryBloom(0.095) < 0.2)
        #expect(TGPlants.cherryBloom(0.25) == 0 && TGPlants.cherryLeaf(0.3) > 0.99)
        #expect(TGPlants.azaleaBloom(0.21) > 0.95)
        let a = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.21, day: 0.5))
        #expect(Self.count(a, [TG.azalea0, TG.azalea1]) > 300, "the azaleas are not in flower")
    }

    @Test func summerIsDeepGreenIrisLotusAndRain() {
        let s = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.29, day: 0.5))
        #expect(Self.count(s, [TG.leaf0, TG.leaf1, TG.leaf2]) > 6000, "the maple is not in full green leaf")
        #expect(Self.count(s, [TG.crimson0, TG.crimson1, TG.bloom1, TG.bloom2]) < 80)
        #expect(Self.count(s, [TG.iris, TG.irisLight]) > 20, "no irises along the water")
        #expect(Self.count(s, [TG.hydr0, TG.hydr1]) > 40, "the hydrangea is not blue")
        // The rainy season is wetter than any other time of the year.
        #expect(TGWeather.wetThreshold(0.29) < TGWeather.wetThreshold(0.15))
        #expect(TGWeather.wetThreshold(0.29) < TGWeather.wetThreshold(0.42))
        var wet = 0.0
        for _ in 0..<600 { s.update(dt: 0.1); wet += s.weather.rain > 0.3 ? 1 : 0 }
        #expect(wet > 120, "it barely rained in a minute of the rainy season")
        #expect(s.weather.snowfall == 0)
        let high = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.40, day: 0.5))
        #expect(Self.count(high, [TG.pad0, TG.pad1]) > 150, "no lotus pads on the pond")
        #expect(Self.count(high, [TG.lotus]) > 4, "no lotus open by day")
    }

    @Test func autumnIsTheMapleInFlame() {
        let s = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.645, day: 0.5))
        #expect(Self.count(s, [TG.crimson0, TG.crimson1, TG.orange]) > 6000, "the maple is not in flame")
        // It turns from the top: partway through, the turned leaves sit higher than the green ones.
        let mid = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.555, day: 0.5))
        var turnedY = 0.0, turned = 0.0, greenY = 0.0, green = 0.0
        for c in mid.plants.maple {
            let ink = mid.frame.ink[Int(c.i)], y = Double(Int(c.i) / mid.geo.W)
            if [TG.gold, TG.goldLight, TG.orange, TG.crimson0, TG.crimson1].contains(ink) { turnedY += y; turned += 1 }
            if [TG.leaf0, TG.leaf1, TG.leaf2].contains(ink) { greenY += y; green += 1 }
        }
        #expect(turned > 500 && green > 500)
        #expect(turnedY / turned < greenY / green - 10, "the maple does not turn from the top")
        // Leaves let go onto the gravel and the water.
        let fall = TeaGarden(size: Self.size, seed: 1, year: 0.67, day: 0.5)
        Self.run(fall, seconds: 60)
        #expect(fall.weather.litter.count > 40)
        #expect(fall.water.floaters.contains { $0.age < $0.life })
        #expect(fall.harvest == 0 && TeaGarden(size: Self.small, seed: 1, year: 0.57, day: 0.9).harvest == 1)
    }

    @Test func winterIsSnowAndIce() {
        let s = Self.drawn(TeaGarden(size: Self.size, seed: 1, year: 0.87, day: 0.5))
        #expect(s.weather.snowCover > 0.7 && s.weather.ice > 0.8)
        #expect(TGPlants.mapleLeaf(0.87) == 0 && TGPlants.cherryLeaf(0.87) == 0)
        #expect(Self.count(s, [TG.snow0, TG.snow1]) > s.frame.count / 5, "the garden is not under snow")
        #expect(Self.count(s, [TG.ice0, TG.ice1]) > 2000, "the pond is not rimmed with ice")
        #expect(Self.count(s, [TG.camellia]) > 20, "no camellia in the snow")
        // Snow lies in a cap on the stone lantern, and open water is left in the middle of the pond.
        let g = s.garden
        var capped = 0
        for i in 0..<s.frame.count where g.kind[i] == TGKind.built && g.snowAt[i] != 0 && (s.frame.ink[i] == TG.snow0 || s.frame.ink[i] == TG.snow1) { capped += 1 }
        #expect(capped > 10, "no snow on the lantern")
        #expect(Self.count(s, [TG.water0, TG.water1]) > 500, "no open water left")
        // Snow falls, and in summer there is none of any of it.
        var snowed = 0.0
        for _ in 0..<900 { s.update(dt: 0.1); snowed = max(snowed, s.weather.snowfall) }
        #expect(snowed > 0.5)
        let summer = TeaGarden(size: Self.small, seed: 1, year: 0.4, day: 0.5)
        #expect(summer.weather.snowCover < 0.01 && summer.weather.ice < 0.01)
        // The thaw, and plum blossom on bare wood before the cherry stirs.
        #expect(TGWeather.snowTarget(0.97) == 0 && TGPlants.plumBloom(0.98) > 0.95 && TGPlants.cherryBloom(0.98) == 0)
    }

    // MARK: The hand

    /// Plan §5's click storm: 400 clicks over 20 simulated seconds, in summer and in deep winter; then,
    /// after a settle, one more click on the pond (open water in summer, ice in winter) and one on the
    /// gravel still visibly answer, and every list is within its cap.
    @Test(arguments: SoakLength.some([0.40, 0.87]))
    func aClickStormLeavesItWorking(year: Double) {
        func stormed() -> TeaGarden {
            let s = TeaGarden(size: Self.size, seed: 5, year: year, day: 0.5)
            var r = SplitMix64(seed: 99)
            for _ in 0..<400 {
                s.pointerClicked(x: r.range(0, Double(Self.size.width)), y: r.range(0, Double(Self.size.height)))
                Self.run(s, seconds: 0.05, dt: 0.05)
            }
            Self.run(s, seconds: 6)
            return s
        }
        let a = stormed(), b = stormed()
        let c = ColorCanvas(size: Self.size)
        #expect(Self.paint(a, into: c) == Self.paint(b, into: c))
        for s in [a, b] {
            #expect(s.water.rings.count <= TGWater.ringCap)
            #expect(s.water.clickRings.count <= TGWater.clickRingCap)
            #expect(s.water.cracks.count <= TGWater.crackCap)
            #expect(s.water.floaters.count <= TGWater.floaterCap)
            #expect(s.weather.motes.count <= TGWeather.moteCap)
            #expect(s.weather.litter.count <= TGWeather.litterCap)
            #expect(s.marks.count <= TeaGarden.markCap)
            #expect(s.creatures.tracks.count <= TGCreatures.trackCap)
            #expect(s.creatures.flies.count == TGCreatures.flyCount)
        }
        // One more on the pond: a pebble's rings in summer, a crack in winter's ice.
        let g = a.garden, W = a.geo.W
        let winter = year > 0.75
        var pond: Vec2?
        var gravel: Vec2?
        for i in stride(from: 0, to: a.frame.count, by: 7) {
            if pond == nil, g.kind[i] == TGKind.pond, winter ? g.rim[i] > 215 && g.rim[i] < 235 : g.rim[i] < 60 { pond = Vec2(Double(i % W), Double(i / W)) }
            if gravel == nil, g.kind[i] == TGKind.gravel, i / W > a.geo.H * 9 / 10, i % W > W * 3 / 4 { gravel = Vec2(Double(i % W), Double(i / W)) }
        }
        guard let pond, let gravel else { Issue.record("no pond or gravel to click"); return }
        let cracksBefore = a.water.cracks.filter { $0.age < 1 }.count
        a.pointerClicked(x: pond.x, y: pond.y)
        Self.run(a, seconds: 0.7); Self.run(b, seconds: 0.7)
        #expect(Self.paint(a, into: c) != Self.paint(b, into: c), "the pond no longer answers a click")
        if winter { #expect(a.water.cracks.filter { $0.age < 1 }.count > cracksBefore, "the ice no longer cracks") }
        else { #expect(a.water.clickRings.contains { $0.age > 0 && $0.age < 1 }) }
        // And one on the gravel, on a pair of fresh runs so only that click differs.
        let d = stormed(), e = stormed()
        d.pointerClicked(x: gravel.x, y: gravel.y)
        Self.run(d, seconds: 0.3); Self.run(e, seconds: 0.3)
        if !winter { #expect(Self.paint(d, into: c) != Self.paint(e, into: c), "the gravel no longer takes a mark") }
        #expect(d.marks.contains { d.time - $0.born < 1 })
        #expect(d.marks.count <= TeaGarden.markCap)
    }

    /// The ice refreezes: old cracks fade, so the list never fills and a new click always has room.
    @Test func cracksRefreezeAndTheRakeSmoothsTheGravel() {
        let s = TeaGarden(size: Self.size, seed: 5, year: 0.87, day: 0.5)
        for k in 0..<60 { s.water.crack(at: s.geo.pondC + Vec2(Double(k % 9) * 6, s.geo.pondR.y * 0.8)) }
        #expect(s.water.cracks.count == TGWater.crackCap)
        Self.run(s, seconds: 16)
        #expect(s.water.cracks.allSatisfy { $0.age >= 14 }, "old cracks never refroze")
        s.water.crack(at: s.geo.pondC + Vec2(0, s.geo.pondR.y * 0.8))
        #expect(s.water.cracks.contains { $0.age == 0 })
        // The rake: a mark in the gravel is gone once the sweep has passed.
        let g = TeaGarden(size: Self.size, seed: 5, year: 0.40, day: 0.5)
        let p = g.geo.p(0.8, 0.95)
        g.pointerClicked(x: p.x, y: p.y)
        #expect(g.marks.count == 1)
        g.rakeFront = nil
        g.nextRake = 0
        Self.run(g, seconds: 30)
        #expect(g.marks.allSatisfy { g.time - $0.born > 1000 }, "the rake did not smooth the mark")
        #expect(g.rakeFront == nil && g.time - g.lastRake < 20)
    }

    @Test func theSpoutFillsTipsAndRocksBackAndAClickTipsIt() {
        let s = TeaGarden(size: Self.size, seed: 5, year: 0.40, day: 0.5)
        var lowest = 1.0, highest = -1.0
        for _ in 0..<Int(40 / Self.dt) {
            s.update(dt: Self.dt)
            lowest = min(lowest, s.water.spoutAngle); highest = max(highest, s.water.spoutAngle)
        }
        #expect(s.water.tips >= 2, "the spout never tipped")
        #expect(lowest <= TGWater.spoutDown + 0.01 && highest > TGWater.spoutRest + 0.02, "it does not rock back past rest")
        // A click tips it now.
        while s.water.spoutPhase != 0 || s.water.spoutFill > 0.3 { s.update(dt: Self.dt) }
        let before = s.water.tips
        s.pointerClicked(x: s.geo.spout.x - 4, y: s.geo.spout.y)
        Self.run(s, seconds: 1.5)
        #expect(s.water.tips == before + 1)
    }

    @Test func theKoiGatherUnderTheHandAndTheChimeAnswers() {
        func spread(hand: Bool) -> Double {
            let s = TeaGarden(size: Self.size, seed: 8, year: 0.40, day: 0.5)
            let at = s.geo.pondC + Vec2(s.geo.pondR.x * 0.3, s.geo.pondR.y * 0.3)
            for _ in 0..<Int(40 / Self.dt) {
                if hand { s.pointerMoved(x: at.x, y: at.y) }
                s.update(dt: Self.dt)
            }
            return s.water.koi.reduce(0) { $0 + $1.p.distance(to: at) } / Double(s.water.koi.count)
        }
        #expect(spread(hand: true) < spread(hand: false) * 0.75, "the koi do not gather under the hand")
        let s = TeaGarden(size: Self.size, seed: 8, year: 0.40, day: 0.5)
        let quiet = abs(s.life.chimeV)
        s.pointerClicked(x: 4, y: 4)
        #expect(abs(s.life.chimeV) > quiet + 1, "a click in the air does not ring the chime")
        // A shake of the cherry in blossom brings petals down.
        let b = TeaGarden(size: Self.size, seed: 8, year: 0.15, day: 0.5)
        let before = b.weather.motes.filter { $0.alive }.count
        let box = b.plants.cherryBox
        b.pointerClicked(x: (box.min.x + box.max.x) / 2, y: (box.min.y + box.max.y) / 2)
        Self.run(b, seconds: 0.6)
        #expect(b.weather.motes.filter { $0.alive }.count > before + 15, "the cherry does not shed when shaken")
    }
    // MARK: The creatures and the year's nights

    /// The day's light at a placed point of the year: the scene's own rule, so a pin lands in daylight.
    static func noon(_ year: Double) -> TeaGarden { TeaGarden(size: size, seed: 4, year: year, day: 0.5) }

    /// Summer: an egret wades in the shallows and strikes (a ring on the water, now and then a fish);
    /// the hand near it puts it up, and once the hand has gone it comes back.
    @Test func theEgretWadesStrikesAndFliesFromTheHand() {
        let s = TeaGarden(size: Self.size, seed: 4, year: 0.40, day: 0.32)
        #expect(s.creatures.egret == 2, "no egret wading on a summer morning")
        let rings = s.water.rings.count
        var struck = false
        for _ in 0..<Int(20 / Self.dt) { s.update(dt: Self.dt); if s.creatures.egretStrike >= 0 { struck = true } }
        #expect(struck, "the egret never struck in twenty seconds")
        #expect(s.water.rings.count > rings || s.water.rings.contains { $0.age < $0.life })
        let spot = s.creatures.egretSpot
        s.pointerMoved(x: spot.x + 10, y: spot.y - 12)
        s.update(dt: Self.dt)
        #expect(s.creatures.egret == 3, "the hand did not put the egret up")
        s.pointerLeft()
        var back = false
        for _ in 0..<Int(120 / Self.dt) { s.update(dt: Self.dt); if s.creatures.egret == 2 { back = true; break } }
        #expect(back, "the egret never came back")
        // In winter there is none.
        #expect(Self.noon(0.87).creatures.egret == 0)
    }

    @Test func theFrogSitsOnItsStoneAndJumpsInFromTheHand() {
        let s = Self.noon(0.30)
        #expect(s.creatures.frog == 1)
        let spot = s.creatures.frogSpot
        s.pointerMoved(x: spot.x, y: spot.y - 4)
        s.update(dt: Self.dt)
        #expect(s.creatures.frog == 2)
        Self.run(s, seconds: 1)
        #expect(s.creatures.frog == 0, "the frog did not go into the water")
        s.pointerLeft()
        var out = false
        for _ in 0..<Int(30 / Self.dt) { s.update(dt: Self.dt); if s.creatures.frog == 1 { out = true; break } }
        #expect(out, "the frog never climbed back onto its stone")
    }

    /// Autumn: the crow comes for the persimmons and flies off with one; the fruit comes again next year.
    @Test func theCrowTakesAPersimmon() {
        let s = TeaGarden(size: Self.size, seed: 4, year: 0.66, day: 0.36)
        s.creatures.crowWait = 2
        let hanging = s.plants.fruitLeft
        var seen = false
        for _ in 0..<Int(90 / Self.dt) {
            s.update(dt: Self.dt)
            if s.creatures.crow == 2 { seen = true }
            if s.creatures.taken > 0 { break }
        }
        #expect(seen && s.creatures.taken > 0, "no crow took a persimmon")
        #expect(s.plants.fruitLeft == hanging - s.creatures.taken)
        #expect(TGCreatures.crowSeason(0.7) && !TGCreatures.crowSeason(0.3))
    }

    /// Winter: a wagtail runs on the snow and leaves tracks that fill in; the hand puts it up.
    @Test func theWagtailRunsOnTheSnowAndLeavesTracks() {
        let s = TeaGarden(size: Self.size, seed: 4, year: 0.85, day: 0.38)
        #expect(s.creatures.wag == 1)
        Self.run(s, seconds: 12)
        #expect(!s.creatures.tracks.isEmpty, "no tracks in the snow")
        #expect(s.creatures.tracks.count <= TGCreatures.trackCap)
        let p = s.creatures.wagP
        s.pointerMoved(x: p.x + 5, y: p.y)
        s.update(dt: Self.dt)
        #expect(s.creatures.wag == 2, "the hand did not put the wagtail up")
    }

    @Test func theWarblerSitsInThePlumAtTheYearsTurn() {
        let s = Self.noon(0.05)
        #expect(s.creatures.warb == 1)
        #expect(Self.noon(0.5).creatures.warb == 0)
        let p = s.creatures.perches[s.creatures.warbPerch]
        s.pointerClicked(x: p.x, y: p.y)
        #expect(s.creatures.warb == 3, "a click by the warbler did not startle it")
    }

    /// Summer nights have fireflies over the pond (and they come to the hand's light); winter nights none.
    @Test func firefliesOnSummerNights() {
        func glows(_ year: Double) -> Int {
            let s = TeaGarden(size: Self.size, seed: 4, year: year, day: 0.86)
            var most = 0
            for _ in 0..<12 {
                Self.run(s, seconds: 0.5)
                _ = Self.drawn(s)
                most = max(most, Self.count(s, [TG.glowCore]))
            }
            return most
        }
        #expect(glows(0.37) > 6, "no fireflies on a summer night")
        #expect(glows(0.87) == 0)
    }

    /// The festival night of high summer: lanterns set floating on the pond, fireworks over the hills.
    @Test func theFestivalNightFloatsLanternsAndFireworks() {
        let s = TeaGarden(size: Self.size, seed: 4, year: 0.44, day: 0.80)
        #expect(s.festivalSince != nil, "no festival on the night it falls")
        var lanterns = 0, fire = 0
        for _ in 0..<40 {
            Self.run(s, seconds: 1)
            _ = Self.drawn(s)
            var n = 0
            for i in 0..<s.frame.count where s.garden.kind[i] == TGKind.pond && s.frame.ink[i] == TG.paperLit { n += 1 }
            lanterns = max(lanterns, n)
            fire = max(fire, Self.count(s, [TG.fire0, TG.fire1, TG.fire2]))
        }
        #expect(lanterns > 12, "no lanterns floating on the pond")
        #expect(fire > 10, "no fireworks")
        // One night a year: a week on, nothing.
        #expect(TeaGarden(size: Self.small, seed: 4, year: 0.52, day: 0.80).festivalSince == nil)
        #expect(TeaGarden(size: Self.small, seed: 4, year: 0.44, day: 0.5).festivalSince == nil)
    }

    /// Late spring: carp streamers fly behind the wall; and on many nights a guest's shadow sits at tea.
    @Test func theStreamersAndTheGuestAtTea() {
        let flying = Self.count(Self.drawn(Self.noon(0.21)), [TG.streamRed, TG.streamBlue])
        let gone = Self.count(Self.drawn(Self.noon(0.3)), [TG.streamRed, TG.streamBlue])
        #expect(flying > gone + 30, "no carp streamers")
        // Night after night at the same hour: the guest is there on some and not on others.
        let n = TeaGarden(size: Self.size, seed: 20, year: 0.6, day: 0.79)
        var guests = 0
        for _ in 0..<8 {
            if Self.count(Self.drawn(n), [TG.paperShadow]) > 40 { guests += 1 }
            Self.run(n, seconds: TeaGarden.dayLength, dt: 0.25)
        }
        #expect(guests > 0 && guests < 8, "the guest is there every night or never (\(guests) of 8)")
    }
    /// A koi in the strip of water behind the islet, heading into it, swims clear (it was caught there,
    /// steering for the middle of the pond through the islet and turning on the spot: found by the
    /// burn-in map, a white koi held over one pixel half the time).
    @Test func noKoiIsCaughtBehindTheIslet() {
        let s = Self.noon(0.40)
        let g = s.geo
        var start: Vec2?
        var bestD = Double.infinity
        for y in Int(g.y(0.56))..<Int(g.isletC.y - g.isletR.y) {
            for x in Int(g.isletC.x - g.isletR.x * 0.5)..<Int(g.isletC.x + g.isletR.x * 0.5) where s.water.rimAt(Vec2(Double(x), Double(y))) < 230 {
                let d = abs(Double(y) - (g.isletC.y - g.isletR.y - 3))
                if d < bestD { bestD = d; start = Vec2(Double(x), Double(y)) }
            }
        }
        guard let start else { Issue.record("no water behind the islet"); return }
        for i in s.water.koi.indices {
            s.water.koi[i].p = start
            s.water.koi[i].heading = .pi / 2 + Double(i) * 0.1
        }
        var farthest = [Double](repeating: 0, count: s.water.koi.count)
        for _ in 0..<Int(30 / Self.dt) {
            s.update(dt: Self.dt)
            for (i, k) in s.water.koi.enumerated() { farthest[i] = max(farthest[i], k.p.distance(to: start)) }
        }
        let stuck = farthest.filter { $0 < 30 * g.u }.count
        #expect(stuck == 0, "\(stuck) koi still caught behind the islet after thirty seconds")
    }

    // MARK: The tall frame (VX-1100 U2)

    // On a phone held upright (293 × 633 is a 390 × 844 phone at 3×) the wide design's shares squeezed the
    // garden sideways: the bridge a hairpin, the tea house a sliver at the edge, the gravel a tall narrow bed
    // beside the pond, the pines and the pagoda crowded at the top. A tall frame now has a composition of
    // its own. These pins read only what `main` already had, so each runs on `main`'s tree too and is red
    // there (the record, `notes/vx-1100.md` U2, has the red lines).

    static let phones = [PixelSize(width: 293, height: 633), PixelSize(width: 250, height: 445), PixelSize(width: 258, height: 560)]
    static let tallCases: [(PixelSize, UInt64)] = phones.flatMap { p in [UInt64(1), 2, 3].map { (p, $0) } }

    /// The bridge's drawn pixels' box: width over height.
    static func bridgeAspect(_ s: TeaGarden) -> Double {
        let xs = s.garden.bridge.map { Int($0.x) }, ys = s.garden.bridge.map { Int($0.y) }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return 0 }
        return Double(x1 - x0 + 1) / Double(y1 - y0 + 1)
    }

    /// The shoji's paper panes, one cell: its width over its height (the run of paper in a row and in a
    /// column through a pane's middle, the commonest of each).
    static func paneAspect(_ s: TeaGarden) -> Double {
        let W = s.geo.W, panes = Set(s.garden.panes.map { Int($0) })
        var across: [Int: Int] = [:], down: [Int: Int] = [:]
        for p in panes {
            guard !panes.contains(p - 1), !panes.contains(p - W) else { continue }   // a pane's top-left corner
            var w = 0; while panes.contains(p + w) { w += 1 }
            var h = 0; while panes.contains(p + h * W) { h += 1 }
            if p % W + w < W { across[w, default: 0] += 1 }   // whole panes only (not cut by the frame's edge)
            down[h, default: 0] += 1
        }
        guard let w = across.max(by: { $0.value < $1.value })?.key, let h = down.max(by: { $0.value < $1.value })?.key else { return 0 }
        return Double(w) / Double(h)
    }

    /// A crown's cells' box: width over height.
    static func crownAspect(_ cells: [TGCell], W: Int) -> Double {
        let xs = cells.map { Int($0.i) % W }, ys = cells.map { Int($0.i) / W }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return 0 }
        return Double(x1 - x0 + 1) / Double(y1 - y0 + 1)
    }

    /// The bridge keeps its arch and its length: its drawn box is the design's shape (161 × 42 at 576 × 373,
    /// 3.86 to 1) within 15 %, where the shares made it a hairpin (1.6 to 1 at 293 × 633).
    @Test(arguments: tallCases)
    func onATallFrameTheBridgeKeepsItsArch(size: PixelSize, seed: UInt64) {
        let wide = Self.bridgeAspect(TeaGarden(size: Self.size, seed: seed, year: 0.3, day: 0.5))
        let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
        let a = Self.bridgeAspect(s)
        #expect(abs(a / wide - 1) < 0.15, "the bridge's box is \(a) to 1 at \(size.width)×\(size.height), the design's \(wide)")
        // And its near foot stands on the bank inside the frame, its far end at the islet.
        #expect(s.geo.bridgeX0 > 0 && s.geo.bridgeX1 < s.geo.isletC.x && s.geo.isletC.x + s.geo.isletR.x < s.geo.Wd)
    }

    /// The tea house is a house, not a sliver at the edge: as much of it across as the design shows for its
    /// height (141 across to 143 down at 576 × 373) at least seven tenths over; its paper panes the design's
    /// shape (within a quarter); and the guest at tea, the chime and the paper lantern all inside the frame.
    @Test(arguments: tallCases)
    func onATallFrameTheTeaHouseIsAHouse(size: PixelSize, seed: UInt64) {
        func across(_ s: TeaGarden) -> Double { Double(s.geo.W - s.geo.roofLeft) / Double(s.geo.verandaY - s.geo.eaveY) }
        let w = TeaGarden(size: Self.size, seed: seed, year: 0.3, day: 0.5)
        let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
        #expect(across(s) > 0.7 * across(w), "the tea house shows \(across(s)) across to its height, the design \(across(w))")
        let pane = Self.paneAspect(s), widePane = Self.paneAspect(w)
        #expect(abs(pane / widePane - 1) < 0.25, "a shoji pane is \(pane) to 1, the design's \(widePane)")
        // The guest at tea, drawn on a lamplit night raising the bowl (the wider of its two shadows): whole
        // on the paper, clear of the frame's edge.
        let n = TeaGarden(size: size, seed: seed, year: 0.6, day: 0.79)
        n.life.guest = 1; n.life.drinking = true
        _ = Self.drawn(n)
        let shadow = (0..<n.frame.count).filter { n.frame.ink[$0] == TG.paperShadow }.map { $0 % n.geo.W }
        let drawnWide = Int((Double(TGLife.guestDrink.w) * 2 * max(0.45, n.geo.u)))
        #expect((shadow.max() ?? 0) < n.geo.W - 1 && (shadow.max() ?? 0) - (shadow.min() ?? 0) + 1 >= drawnWide - 1,
                "the guest at tea is cut off (\(shadow.min() ?? -1)…\(shadow.max() ?? -1) of \(n.geo.W))")
        #expect(s.geo.chime.x < s.geo.Wd - 4 && s.geo.paperLantern.x > Double(s.geo.roofLeft))
    }

    /// The trees and the gravel keep their shapes: the weeping cherry's crown and the plum's are the design's
    /// shape within 15 %; the gravel bed is wider than it is deep (the design's is 1.85 to 1; the shares
    /// made a narrow bed half again as deep as wide), and it lies in front of the pond, its top below the
    /// pond's near rim, with no more than a band of the near bank (a tenth of the frame) between them.
    @Test(arguments: tallCases)
    func onATallFrameTheTreesAndTheGravelKeepTheirShapes(size: PixelSize, seed: UInt64) {
        let w = TeaGarden(size: Self.size, seed: seed, year: 0.3, day: 0.5)
        let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
        for (name, a, b) in [("cherry", s.plants.cherry, w.plants.cherry), ("plum", s.plants.plum, w.plants.plum)] {
            let ra = Self.crownAspect(a, W: s.geo.W), rb = Self.crownAspect(b, W: w.geo.W)
            #expect(abs(ra / rb - 1) < 0.15, "the \(name)'s crown is \(ra) to 1, the design's \(rb)")
        }
        let g = s.geo
        #expect(g.gravelR.x / g.gravelR.y > 1, "the gravel bed is \(g.gravelR.x / g.gravelR.y) to 1")
        let gravelTop = g.gravelC.y - g.gravelR.y, pondNear = g.pondC.y + g.pondR.y
        #expect(gravelTop >= pondNear, "the gravel's top (\(gravelTop)) is beside the pond, not in front of it (its near rim \(pondNear))")
        #expect(gravelTop - pondNear < 0.1 * g.Hd, "a band of \(gravelTop - pondNear) rows between the pond and the gravel")
    }

    /// The pines and the pagoda do not crowd the frame's top: above the pine's top and the pagoda's spire
    /// there is sky for at least 15 % of the height (the shares left 12 to 13 %).
    @Test(arguments: tallCases)
    func onATallFrameThereIsSkyAboveThePineAndThePagoda(size: PixelSize, seed: UInt64) {
        let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
        let g = s.garden, W = s.geo.W
        // The topmost row holding anything of the wood or the pagoda.
        var top = s.geo.H
        for i in 0..<(W * s.geo.wallTop) where g.kind[i] == TGKind.tree || g.base.ink[i] == TG.pagoda || g.base.ink[i] == TG.pagodaDark {
            top = i / W; break
        }
        #expect(Double(top) > 0.15 * s.geo.Hd, "the planting reaches row \(top) of \(s.geo.H)")
    }

    /// Nothing that lives in the garden is lost off a tall frame or left where a phone's bars sit (its bottom
    /// fifth): the egret's spot, the frog's stone, the warbler's perches, the persimmons, the spout, the stone
    /// lantern, the bridge, the chime, the click boxes of the maple and the cherry (half inside at least), the
    /// lanterns' lanes on the water, and the wagtail's ground.
    @Test(arguments: tallCases)
    func onATallFrameNothingThatLivesIsLost(size: PixelSize, seed: UInt64) {
        let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
        let g = s.geo, foot = 0.8 * g.Hd
        func inside(_ p: Vec2, _ what: String) {
            #expect(p.x >= 0 && p.x < g.Wd && p.y >= 0 && p.y < foot, "\(what) at \(p) is off the frame or in its bottom fifth")
        }
        inside(s.creatures.egretSpot, "the egret's spot"); inside(s.creatures.frogSpot, "the frog's stone")
        #expect(s.water.inPond(Int(s.creatures.egretSpot.x), Int(s.creatures.egretSpot.y)))
        for p in s.creatures.perches { inside(p, "a perch") }
        for p in s.plants.fruit { inside(p, "a persimmon") }
        inside(g.spout, "the spout"); inside(g.lantern, "the lantern"); inside(g.chime, "the chime")
        inside(Vec2(g.bridgeX0, g.bridgeFootY), "the bridge's near foot"); inside(Vec2(g.bridgeX1, g.bridgeFootY), "its far foot")
        for box in [s.plants.mapleBox, s.plants.cherryBox] {
            let shown = (min(box.max.x, g.Wd) - max(box.min.x, 0)) / (box.max.x - box.min.x)
            #expect(shown > 0.5 && box.max.y < foot)
        }
        for l in s.creatures.lanes { #expect(s.water.inPond(Int(l.x), Int(l.y)), "a lantern's lane starts off the water") }
        var landed = 0
        for _ in 0..<12 { s.creatures.wag = 0; s.creatures.begin(yp: 0.85, day: true); landed += s.garden.kind[Int(s.creatures.wagP.y) * g.W + Int(s.creatures.wagP.x)] == TGKind.ground ? 1 : 0 }
        #expect(landed == 12, "the wagtail landed off the moss")
    }

    /// A wide frame (and a square one, the last that is not tall) is laid out exactly as `main` laid it out:
    /// the digest of everything the layout places, from `main`'s own tree (0d81378, `TeaGardenLayoutDigest`).
    @Test func aWideFrameIsLaidOutAsBuilt() {
        let fromMain: [UInt64] = [0xA4F3_86F4_C455_C19C, 0x3562_2261_4B5C_293E, 0x2763_7FC2_A2BB_2E74, 0x36C2_BCD3_5AF7_7DB0, 0x78D3_D4BC_2CE4_C6AF]
        for ((size, seed), want) in zip(TeaGardenLayoutDigest.wide, fromMain) {
            let s = TeaGarden(size: size, seed: seed, year: 0.3, day: 0.5)
            #expect(TeaGardenLayoutDigest.of(s) == want, "\(size.width)×\(size.height) is not laid out as main laid it out")
        }
    }

    /// No size traps, tall, wide or extreme, in any season, under the hand roaming and clicking and a storm
    /// of clicks.
    @Test(arguments: [PixelSize(width: 64, height: 65), PixelSize(width: 64, height: 120), PixelSize(width: 64, height: 4096),
                      PixelSize(width: 4096, height: 64), PixelSize(width: 120, height: 160), PixelSize(width: 195, height: 422),
                      PixelSize(width: 256, height: 342), PixelSize(width: 300, height: 301), PixelSize(width: 301, height: 300),
                      PixelSize(width: 100, height: 1000), PixelSize(width: 640, height: 1400)])
    func itNeverTrapsAtAnyShape(size: PixelSize) {
        for (k, year) in [0.12, 0.30, 0.44, 0.58, 0.82, 0.87].enumerated() {
            let s = TeaGarden(size: size, seed: UInt64(30 + k), year: year, day: [0.5, 0.82][k % 2])
            var hand: WanderPointer? = WanderPointer(size: size, seed: UInt64(k))
            var r = SplitMix64(seed: UInt64(k))
            for _ in 0..<40 { s.pointerClicked(x: r.range(-5, Double(size.width) + 5), y: r.range(-5, Double(size.height) + 5)) }
            Self.run(s, seconds: SoakLength.seconds(8), hand: &hand)
            _ = Self.drawn(s)
            #expect(s.water.koi.allSatisfy { s.water.inPond(Int($0.p.x), Int($0.p.y)) } || s.garden.pondSpans.isEmpty)
        }
    }
}
