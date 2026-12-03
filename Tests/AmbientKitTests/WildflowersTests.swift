import Foundation
import Testing
@testable import AmbientKit

// VX-1035 — `wildflowers`, a bed grown from characters through a year. The rig steps the scene as the
// Director does (no step over 1/15 s), so what a test sees is what the show would; `year:` places the
// scene in the year (the bed is grown up to that moment by its own rules).

final class WildflowersRig {
    let size: PixelSize
    let scene: Wildflowers
    let canvas: ColorCanvas

    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64, year: Double? = nil) {
        self.size = size
        scene = Wildflowers(size: size, seed: seed, year: year)
        canvas = ColorCanvas(size: size)
    }

    /// One frame at 12 fps, in the Director's slices.
    func step() {
        scene.update(dt: 1.0 / 15)
        scene.update(dt: 1.0 / 12 - 1.0 / 15)
    }

    func run(_ seconds: Double, each: ((Int) -> Void)? = nil) {
        for f in 0..<Int((seconds * 12).rounded()) {
            step()
            each?(f)
        }
    }

    func render() {
        canvas.clear(.black)
        scene.draw(into: canvas)
    }

    func hash() -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for v in canvas.pixels { h = (h ^ UInt64(v)) &* 0x100_0000_01b3 }
        return h
    }

    func drive(_ hand: inout WanderPointer) {
        hand.advance(dt: 1.0 / 12) { event in
            switch event {
            case let .moved(x, y): scene.pointerMoved(x: x, y: y)
            case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
            case .left: scene.pointerLeft()
            }
        }
    }

    var living: [WildflowersPlant] { scene.plants.filter { $0.live } }
    func count(_ stage: WildflowersPlant.Stage) -> Int { living.filter { $0.stage == stage }.count }
    var waiting: Int { count(.seed) }

    /// Pixels painted in one of these inks (as the frame's own light has them).
    func pixels(in inks: [WildflowersInk]) -> Int {
        let wanted = Set(inks.map { scene.ink($0) })
        var n = 0
        for v in canvas.pixels where wanted.contains(v) { n += 1 }
        return n
    }

    /// The scene held at noon, so a test can count inks whatever the hour was.
    func noon() {
        scene.dayStart += 0.5 - scene.day
        scene.readClock()
        scene.readWeather(0)
    }
}

@Suite struct WildflowersTests {
    static let bloomInks: [WildflowersInk] = [
        .pasque, .bannerYellow, .bannerGold, .columbineBlue, .columbineWhite, .flaxSky, .flaxPale,
        .lupinePurple, .lupineViolet, .lupinePale, .brushScarlet, .brushOrange, .yarrowWhite, .yarrowCream,
        .firePink, .fireMagenta, .thistlePink, .sunGold, .sunDeep, .asterLavender,
    ]

    // MARK: Registered, in colour

    @Test func itIsRegisteredAndPlaysInColourThroughTheDirector() {
        #expect(SceneRegistry.type(named: "wildflowers") == Wildflowers.self)
        #expect(Wildflowers.isColor)
        let size = PixelSize(width: 490, height: 319)
        let d = Director(size: size, config: AmbientConfig(), seed: 5, start: "wildflowers", stay: true)
        #expect(d.currentName == "wildflowers")
        for _ in 0..<24 { d.step(dt: 1.0 / 12) }
        var colours = Set<UInt32>()
        for i in stride(from: 0, to: size.count, by: 3) { colours.insert(d.frame32[i]) }
        #expect(colours.count > 12, "a colour scene paints many colours: \(colours.count)")
        d.pointerMoved(x: 245, y: 150)
        d.pointerClicked(x: 245, y: 150)
        d.step(dt: 1.0 / 12)
    }

    // MARK: The same seed and hand, the same bed

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        let a = WildflowersRig(seed: 42), b = WildflowersRig(seed: 42)
        var ha = WanderPointer(size: a.size, seed: 9), hb = WanderPointer(size: b.size, seed: 9)
        for second in 0..<60 {
            for _ in 0..<12 {
                a.drive(&ha); a.step()
                b.drive(&hb); b.step()
            }
            if second % 6 == 5 {
                a.render(); b.render()
                #expect(a.hash() == b.hash(), "frames differ at \(second) s")
            }
        }
        #expect(a.scene.sownCount + a.scene.pickedCount > 0, "the hand's clicks planted or picked something")
        let other = WildflowersRig(seed: 43)
        other.run(60)
        other.render()
        a.render()
        #expect(other.hash() != a.hash(), "a different seed grows a different bed")
    }

    // MARK: The year is the accumulated time, and nothing else

    @Test(.sharedEnvironment) func theYearIsAPureFunctionOfAccumulatedTime() {
        let coarse = WildflowersRig(seed: 8, year: 0.2), fine = WildflowersRig(seed: 8, year: 0.2)
        // The same 90 seconds, in frames and in sixteen times as many slivers (as at 16×).
        coarse.run(90)
        for _ in 0..<(90 * 12 * 16) { fine.scene.update(dt: 1.0 / (12 * 16)) }
        #expect(abs(coarse.scene.clock - fine.scene.clock) < 1e-6)
        #expect(abs(coarse.scene.year - fine.scene.year) < 1e-9)
        #expect(abs(coarse.scene.year - (0.2 + 90 / Wildflowers.yearSeconds)) < 1e-9)
        #expect(coarse.scene.snowCover == fine.scene.snowCover && abs(coarse.scene.light - fine.scene.light) < 1e-9)
        // A whole year on, it is the same day of the year, one year later.
        let r = WildflowersRig(seed: 8, year: 0.6)
        r.scene.update(dt: 0.05)
        let y0 = r.scene.year
        for _ in 0..<Int(Wildflowers.yearSeconds * 15) { r.scene.update(dt: 1.0 / 15) }
        #expect(abs(r.scene.year - y0) < 1e-6 && r.scene.yearIndex == 1)
        // The wall clock is nothing to it.
        let before = AmbientEnvironment.shared.now
        defer { AmbientEnvironment.shared.now = before }
        let p = WildflowersRig(seed: 5, year: 0.4), q = WildflowersRig(seed: 5, year: 0.4)
        AmbientEnvironment.shared.now = Date(timeIntervalSince1970: 1_000_000)
        p.run(5); p.render()
        AmbientEnvironment.shared.now = Date(timeIntervalSince1970: 1_050_000)
        q.run(5); q.render()
        #expect(p.hash() == q.hash())
    }

    // MARK: Growth follows the stages

    @Test func aPlantGoesFromSeedToSproutToStemToBudToBloomToSeedHeadToDryStalk() {
        let r = WildflowersRig(seed: 11, year: 0.0)
        let slots = r.scene.plants.indices.filter { r.scene.plants[$0].live }
        #expect(slots.count >= r.scene.wantPlants - 2, "a bed of seeds at the year's start: \(slots.count)")
        #expect(slots.allSatisfy { r.scene.plants[$0].stage == .seed })
        var last = [Int: WildflowersPlant.Stage]()
        var seen = [Int: Set<Int>]()
        var backwards = 0
        // Spring to the first snow, watching every plant of the first bed.
        r.run(0.76 * Wildflowers.yearSeconds) { f in
            guard f % 12 == 0 else { return }
            for i in slots where r.scene.plants[i].live && r.scene.plants[i].wakeYear == 0 {
                let s = r.scene.plants[i].stage
                if let was = last[i], s < was { backwards += 1 }
                last[i] = s
                seen[i, default: []].insert(s.rawValue)
            }
        }
        #expect(backwards == 0, "no plant ever went back a stage")
        let whole = seen.values.filter { $0.isSuperset(of: [0, 1, 2, 3, 4, 5, 6]) }.count
        #expect(whole >= slots.count * 2 / 3, "most plants lived every stage in order: \(whole) of \(slots.count)")
        #expect(r.count(.bloom) == 0 && r.count(.dry) >= slots.count / 2, "by the first snow the bed is dry stalks")
    }

    @Test func aStemClimbsARowAtATimeAndTheTipComesUpByPixels() throws {
        let r = WildflowersRig(seed: 4, year: 0.2)
        r.scene.pointerClicked(x: 300, y: 80)
        r.run(4)
        let i = try #require(r.scene.plants.firstIndex { $0.live && $0.planted })
        var heights: [Double] = []
        r.run(40) { f in if f % 24 == 0 { heights.append(r.scene.plants[i].grow) } }
        #expect(r.scene.plants[i].sprouted)
        #expect(zip(heights, heights.dropFirst()).allSatisfy { $0 <= $1 }, "it only climbs: \(heights)")
        #expect(heights.last! > heights.first! + 2, "by rows: \(heights)")
    }

    // MARK: Each season its own world

    @Test func springIsBareSoilLateSnowSproutsAndRain() {
        let early = WildflowersRig(seed: 6, year: 0.01)
        #expect(early.scene.snowCover > 0.3 && early.scene.snowing > 0.2, "a late snow lies and falls at the year's start")
        #expect(early.count(.seed) >= early.scene.wantPlants - 2, "the bed is seeds under it")
        let r = WildflowersRig(seed: 6, year: 0.12)
        #expect(r.scene.snowCover == 0)
        let up = r.count(.sprout) + r.count(.stem)
        #expect(up >= r.scene.wantPlants / 3, "sprouts and climbing stems: \(up)")
        #expect(r.living.filter { $0.stage == .bloom }.allSatisfy { Wildflowers.species[$0.species].name == "pasque" },
                "only the pasque flowers are out yet")
        var rained = 0.0, wettest = 0.0
        r.run(150) { _ in
            rained = max(rained, r.scene.rain)
            wettest = max(wettest, r.scene.wet)
        }
        #expect(rained > 0.5 && wettest > 0.5, "a spell of spring rain soaks the soil: rain \(rained), wet \(wettest)")
    }

    @Test func summerIsFullBloomInManyColoursWithVisitors() {
        let r = WildflowersRig(seed: 6, year: 0.41)
        let blooming = r.living.filter { $0.stage == .bloom }
        #expect(blooming.count >= r.scene.wantPlants / 3, "the bed is in bloom: \(blooming.count)")
        #expect(Set(blooming.map { $0.species }).count >= 5, "many kinds at once")
        r.noon()
        r.run(0.2)
        r.render()
        let petals = r.pixels(in: WildflowersTests.bloomInks)
        #expect(petals > 400, "bloom colours fill the bed: \(petals) pixels")
        // The visitors, over the whole of summer (its storms and nights included).
        let v0 = WildflowersRig(seed: 6, year: 0.24)
        var hovered = false, fluttered = false, sipped = false, climbed = false
        v0.run(0.3 * Wildflowers.yearSeconds) { _ in
            let v = v0.scene.visitors
            if v.bees.contains(where: { $0.target >= 0 }) { hovered = true }
            if !v.butterfly.out { fluttered = true }
            if v.hummingbird.state == .sipping { sipped = true }
            if v.ladybird.state == .climbing { climbed = true }
        }
        #expect(hovered, "bees at the blooms")
        #expect(fluttered, "a butterfly")
        #expect(sipped, "a hummingbird sipping")
        #expect(climbed, "a ladybird climbing")
    }

    @Test func aSummerStormBreaksWithLightningThatLightsEveryCharacterThenARainbow() {
        let probe = Wildflowers(size: PixelSize(width: 576, height: 373), seed: 9, year: 0.3)
        let at = probe.stormAt(0)
        let r = WildflowersRig(seed: 9, year: at - 0.02)
        var struck = false, bow = 0.0, hardest = 0.0, jump = 0.0
        r.run(110) { _ in
            hardest = max(hardest, r.scene.rain)
            bow = max(bow, r.scene.rainbow)
            if r.scene.flash > 0.9, !struck {
                struck = true
                r.render()
                var lit = 0.0, dark = 0.0
                for v in r.canvas.pixels { lit += Double(RGB(packed: v).luminance) }
                let f = r.scene.flash
                r.scene.flash = 0
                r.render()
                for v in r.canvas.pixels { dark += Double(RGB(packed: v).luminance) }
                r.scene.flash = f
                jump = lit / max(1, dark)
                #expect(r.scene.boltCount >= 9, "a bolt of several glyphs")
            }
        }
        #expect(struck && r.scene.strikes >= 2, "lightning: \(r.scene.strikes) strikes")
        #expect(jump > 1.8, "the whole picture is lit for a moment: ×\(jump)")
        #expect(hardest > 0.9, "hard rain")
        #expect(bow > 0.9, "and a rainbow after")
    }

    @Test func autumnGoesToSeedSeedsDriftAndSowThemselvesLeavesFallAndFrostComes() {
        // From late summer, before most heads have let their seeds go, to the first frost.
        let r = WildflowersRig(seed: 6, year: 0.45)
        var seedsInAir = 0, leavesDown = 0
        let waiting0 = r.waiting
        r.run(0.27 * Wildflowers.yearSeconds) { _ in
            let motes = r.scene.motes[0..<r.scene.moteCount]
            seedsInAir = max(seedsInAir, motes.filter { $0.kind == .seed && !$0.resting }.count)
            leavesDown = max(leavesDown, motes.filter { $0.kind == .leaf && $0.resting }.count)
        }
        #expect(r.count(.seedHead) + r.count(.dry) > r.count(.bloom) * 3, "blooms have gone to seed")
        #expect(seedsInAir >= 2, "seeds drift off on the wind: \(seedsInAir) at once")
        #expect(r.waiting > waiting0 + 5, "and sow themselves where they land: \(waiting0) → \(r.waiting), \(r.living.count) live of \(r.scene.capPlants)")
        #expect(leavesDown >= 6, "fallen leaves gather on the soil: \(leavesDown)")
        #expect(r.scene.frost > 0.5, "first frost")
        #expect(r.scene.moteCount <= Wildflowers.maxMotes)
    }

    @Test func winterIsSnowInDriftsWithDryStalksThroughItARabbitAndSeedsWaiting() {
        let r = WildflowersRig(seed: 6, year: 0.88)
        #expect(r.scene.snowCover > 0.95)
        #expect(r.count(.bloom) == 0 && r.count(.dry) >= 5, "dry stalks stand: \(r.count(.dry))")
        #expect(r.waiting >= r.scene.wantPlants / 3, "next year's bed lies under the snow: \(r.waiting) seeds")
        let deepest = (0..<r.scene.cols).map { r.scene.driftRows($0) }.max()!
        let shallowest = (0..<r.scene.cols).map { r.scene.driftRows($0) }.min()!
        #expect(deepest > shallowest + 1.5, "the snow lies in drifts: \(shallowest)…\(deepest) rows")
        r.noon()
        r.run(0.2)
        r.render()
        #expect(r.pixels(in: [.snowLit, .snowMid, .snowDeep]) > 600, "pale glyphs over the bed")
        var hopped = false, snowed = 0.0
        r.run(150) { _ in
            if r.scene.visitors.rabbit.state == .hopping { hopped = true }
            snowed = max(snowed, r.scene.snowing)
        }
        #expect(hopped, "a rabbit crosses")
        #expect(r.scene.visitors.trackAge.contains { $0 >= 0 } || hopped, "leaving tracks")
        #expect(snowed > 0.3, "snow falls: \(snowed)")
    }

    @Test func geeseGoOverInSpringAndAutumnAndNeverInSummerOrWinter() {
        func flights(_ year: Double) -> (Int, Set<Double>) {
            let r = WildflowersRig(seed: 6, year: year)
            var n = 0, ways = Set<Double>(), was = false
            r.run(240) { _ in
                let s = r.scene.visitors.skein
                if s.on, !was { n += 1; ways.insert(s.dir) }
                was = s.on
            }
            return (n, ways)
        }
        let spring = flights(0.04), autumn = flights(0.56)
        #expect(spring.0 >= 1 && spring.1 == [-1], "spring: \(spring)")
        #expect(autumn.0 >= 1 && autumn.1 == [1], "autumn, the other way: \(autumn)")
        #expect(flights(0.3).0 == 0 && flights(0.78).0 == 0, "none in summer or winter")
    }

    @Test func theRangeWearsItsSnowLowInWinterAndHighInSummer() {
        func snowOnTheRange(_ year: Double) -> Int {
            let r = WildflowersRig(seed: 6, year: year)
            r.noon()
            r.render()
            return r.pixels(in: [.peakSnow, .peakSnowBody])
        }
        let summer = snowOnTheRange(0.4), winter = snowOnTheRange(0.92)
        #expect(summer > 0, "the highest peaks keep a little all summer")
        #expect(winter > summer * 3, "the snow line comes down the slopes: \(summer) then \(winter) pixels")
    }

    @Test func whatSeededItselfLastAutumnIsWhatComesUp() {
        let r = WildflowersRig(seed: 14, year: 0.9)
        let seeds = r.scene.plants.indices.filter { r.scene.plants[$0].live && !r.scene.plants[$0].sprouted }
        let sown = seeds.map { (r.scene.plants[$0].species, r.scene.plants[$0].x, r.scene.plants[$0].hash) }
        #expect(seeds.count >= r.scene.wantPlants / 3)
        r.run(0.42 * Wildflowers.yearSeconds)
        #expect(r.scene.yearIndex == 1 && r.scene.year > 0.3)
        var cameUp = 0
        for (i, s) in zip(seeds, sown) {
            let p = r.scene.plants[i]
            if p.live, p.hash == s.2, p.species == s.0, p.x == s.1, p.sprouted { cameUp += 1 }
        }
        #expect(cameUp >= seeds.count * 4 / 5, "\(cameUp) of \(seeds.count) seeds came up where they lay")
        #expect(r.living.filter { $0.sprouted && $0.sproutYear == 0 }.isEmpty, "last year's stalks have crumbled")
        // And the bed a year on is another bed.
        let a = WildflowersRig(seed: 14, year: 0.4), b = WildflowersRig(seed: 14, year: 0.4)
        b.run(Wildflowers.yearSeconds)
        func census(_ rig: WildflowersRig) -> [Int] {
            var n = [Int](repeating: 0, count: Wildflowers.species.count)
            for p in rig.living where p.sprouted { n[p.species] += 1 }
            return n
        }
        #expect(census(a) != census(b), "each year's bed differs: \(census(a)) then \(census(b))")
    }

    // MARK: The pointer and the click

    @Test func aClickPlantsASeedThatFallsSettlesAndGrowsInItsSeason() throws {
        let r = WildflowersRig(seed: 3, year: 0.3)
        r.scene.pointerClicked(x: 200, y: 60)
        #expect(r.scene.sownCount == 1)
        #expect(r.scene.motes[0..<r.scene.moteCount].contains { $0.kind == .sown }, "a seed is in the air")
        r.run(0.5)
        let falling = try #require(r.scene.motes[0..<r.scene.moteCount].first { $0.kind == .sown && !$0.resting })
        #expect(falling.y > 60, "falling")
        r.run(3)
        let i = try #require(r.scene.plants.firstIndex { $0.live && $0.planted })
        #expect(abs(r.scene.plants[i].x - 200) < 20 && r.scene.plants[i].word > 0, "it settled where it fell, and its name is in the soil")
        r.run(7)
        #expect(r.scene.plants[i].sprouted, "a sprout within seconds")
        r.run(100)
        #expect(r.scene.plants[i].stage >= .bud, "and a plant within two minutes: \(r.scene.plants[i].stage)")

        // In winter it waits under the snow, and comes up in spring.
        let w = WildflowersRig(seed: 3, year: 0.9)
        w.scene.pointerClicked(x: 320, y: 100)
        w.run(40)
        let j = try #require(w.scene.plants.firstIndex { $0.live && $0.planted })
        #expect(!w.scene.plants[j].sprouted && w.scene.plants[j].wakeYear == 1, "it waits")
        w.run(0.3 * Wildflowers.yearSeconds)
        #expect(w.scene.plants[j].live && w.scene.plants[j].planted && w.scene.plants[j].sprouted, "and grows in its season")
    }

    @Test func aClickOnAFullBloomPicksItThePetalsScatterAndItBudsAgain() throws {
        let r = WildflowersRig(seed: 5, year: 0.4)
        let i = try #require(r.scene.plants.indices.first {
            let p = r.scene.plants[$0]
            return p.live && p.stage == .bloom && p.open >= 1 && p.fadeAt > 0.5 && r.scene.bloomUnder(r.scene.headPoint(p)) == $0
        })
        let head = r.scene.headPoint(r.scene.plants[i])
        let motes0 = r.scene.moteCount
        r.scene.pointerClicked(x: head.x, y: head.y)
        #expect(r.scene.pickedCount == 1 && r.scene.sownCount == 0)
        let petals = r.scene.motes[motes0..<r.scene.moteCount].filter { $0.kind == .petal }
        #expect(petals.count >= 1, "its characters scatter: \(petals.count)")
        #expect(r.scene.plants[i].stage == .bud)
        r.run(35)
        #expect(r.scene.plants[i].stage == .bloom, "it flowers again")
    }

    @Test func thePointerIsABreezeStemsLeanAwayAndSpringBack() throws {
        let r = WildflowersRig(seed: 5, year: 0.4)
        let i = try #require(r.scene.plants.indices.first { r.scene.plants[$0].live && r.scene.plants[$0].grow >= 8 && r.scene.plants[$0].x > 80 })
        let p = r.scene.plants[i]
        let y = r.scene.groundY - Double(p.tall) * 4
        for k in 0..<12 {
            r.scene.pointerMoved(x: p.x + 30 - Double(k), y: y)
            r.step()
        }
        #expect(r.scene.plants[i].push < -2, "it leans away from a breeze on its right: \(r.scene.plants[i].push)")
        r.render()
        let leaning = r.hash()
        r.scene.pointerLeft()
        r.run(6)
        #expect(abs(r.scene.plants[i].push) < 0.6, "and springs back: \(r.scene.plants[i].push)")
        r.render()
        #expect(r.hash() != leaning)
    }

    @Test func beesGiveThePointerAWideBerth() throws {
        let r = WildflowersRig(seed: 6, year: 0.38)
        r.noon()
        var limit = 0
        while !r.scene.visitors.bees.contains(where: { $0.target >= 0 && $0.x > 40 && $0.x < 536 }), limit < 12 * 200 {
            r.step()
            limit += 1
        }
        let b = try #require(r.scene.visitors.bees.firstIndex { $0.target >= 0 && $0.x > 40 && $0.x < 536 })
        let at = Vec2(r.scene.visitors.bees[b].x, r.scene.visitors.bees[b].y)
        for _ in 0..<18 {
            r.scene.pointerMoved(x: at.x, y: at.y)
            r.step()
        }
        let now = Vec2(r.scene.visitors.bees[b].x, r.scene.visitors.bees[b].y)
        #expect(now.distance(to: at) > 20 * r.scene.u, "the bee moved off: \(now.distance(to: at)) px")
    }

    // MARK: A click storm leaves it working (plan §5)

    /// 400 clicks at scattered points across 20 simulated seconds, in high summer and in deep winter;
    /// then, after a settle, one more click still answers — the frames after it differ from the same run
    /// without it, and its seed is in the bed. The lists stay bounded throughout: `plants` at
    /// `capPlants` rows (the oldest and weakest wither to make room), `motes` at `maxMotes`.
    @Test(arguments: SoakLength.some([0.4, 0.9]))
    func aClickStormLeavesItWorking(year: Double) throws {
        func stormed() -> WildflowersRig {
            let r = WildflowersRig(seed: 17, year: year)
            var dice = SplitMix64(seed: 99)
            var clicks = 0, maxMotes = 0, maxLive = 0
            r.run(20) { f in
                while clicks < 400, Double(clicks) < Double(f + 1) * 400 / 240 {
                    r.scene.pointerClicked(x: dice.range(0, 576), y: dice.range(0, 373))
                    clicks += 1
                }
                maxMotes = max(maxMotes, r.scene.moteCount)
                maxLive = max(maxLive, r.scene.plants.filter { $0.live }.count)
            }
            #expect(clicks == 400 && r.scene.sownCount + r.scene.pickedCount == 400, "every click was answered")
            #expect(maxMotes <= Wildflowers.maxMotes && maxLive <= r.scene.capPlants, "bounded: \(maxMotes) motes, \(maxLive) plants")
            #expect(r.scene.plants.count == r.scene.capPlants && r.scene.motes.count == Wildflowers.maxMotes)
            r.scene.pointerLeft()
            r.run(10)
            return r
        }
        let a = stormed(), b = stormed()
        a.render(); b.render()
        #expect(a.hash() == b.hash(), "the same storm, the same bed")
        #expect(a.scene.sownCount > 300)
        #expect(a.living.filter { $0.planted }.count >= a.scene.capPlants / 3, "planted seeds hold the bed's rows")
        #expect(a.living.contains { !$0.planted } || year > 0.7, "and not every old plant was lost")
        let sown = a.scene.sownCount
        a.scene.pointerClicked(x: 301, y: 20)
        #expect(a.scene.sownCount == sown + 1)
        var differed = false
        for _ in 0..<36 {
            a.step(); b.step()
            a.render(); b.render()
            if a.hash() != b.hash() { differed = true }
        }
        #expect(differed, "one more click still visibly answers")
        #expect(a.living.contains { $0.planted && abs($0.x - 301) < 16 && $0.born > 29 }, "and its seed is in the bed — never dropped")
        #expect(a.living.count <= a.scene.capPlants && a.scene.moteCount <= Wildflowers.maxMotes)
    }

    @Test func whenTheBedIsFullTheOldestAndWeakestWitherAndTheNewSeedIsNeverTheOneLost() {
        let r = WildflowersRig(seed: 2, year: 0.4)
        var dice = SplitMix64(seed: 5)
        for k in 0..<300 {
            let i = r.scene.sow(dice.int(0, Wildflowers.species.count - 1), x: dice.range(10, 560), vigor: 1, when: .now, planted: true)
            #expect(r.scene.plants[i].live && r.scene.plants[i].planted && r.scene.plants[i].born == r.scene.clock, "seed \(k) has its row")
            if k % 10 == 0 { r.run(0.5) }
        }
        #expect(r.living.count == r.scene.capPlants)
        #expect(r.scene.witheredCount > 0, "old plants withered to make room: \(r.scene.witheredCount)")
        #expect(r.living.filter { !$0.planted && $0.sprouted }.count >= r.scene.wantPlants / 2 - 1, "but the bed kept half its standing plants")
    }

    // MARK: The soil is real Swift; the flowers are distinct

    @Test func theSoilIsThisScenesOwnSwift() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/AmbientKit/Scenes/Wildflowers")
        var text = ""
        let walker = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        for case let url as URL in walker where url.pathExtension == "swift" && url.lastPathComponent != "WildflowersSource.swift" {
            text += (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        }
        #expect(text.count > 10000)
        for line in WildflowersSource.lines {
            #expect(text.contains(line), "not found in the scene's sources: \(line)")
            #expect(line.utf8.allSatisfy { $0 >= 32 && $0 < 127 }, "the font draws ASCII only: \(line)")
        }
        #expect(WildflowersSource.lines.count >= 30)
    }

    @Test func thereAreAtLeastEightWildflowersEachItsOwnShapeAndColour() {
        let flowers = Wildflowers.species.filter { $0.habit != .grass }
        #expect(flowers.count >= 8)
        let shapes = Set(flowers.map { sp in sp.cells.map { "\($0.dx),\($0.up),\($0.glyph)" }.joined(separator: " ") })
        #expect(shapes.count == flowers.count, "no two blooms are written alike")
        let colours = Set(flowers.map { $0.cells.first { $0.dx == 0 }!.ink })
        #expect(colours.count >= 8, "nor coloured alike: \(colours.count)")
        for sp in Wildflowers.species {
            #expect(!sp.cells.isEmpty && sp.cells.contains { $0.dx == 0 && $0.up == 0 }, "\(sp.name) sits on its stem")
            #expect(sp.sprout < sp.flower && sp.flower < sp.fade && sp.fade < 0.67, "\(sp.name) keeps the year's order")
            #expect(sp.name.utf8.allSatisfy { $0 > 96 && $0 < 123 }, "every seed is a word: \(sp.name)")
        }
        for ch in Array("',|/\\()Y{}<>vo*%8&@:+#W^db\"=~_-.;xX") {
            let art = WildflowersFont.art(ch)
            #expect(art.count == WildflowersFont.cellH && art.contains { $0.contains("#") }, "\(ch)")
        }
        #expect(WildflowersFont.art("|")[0...6].allSatisfy { $0.contains("#") }, "stems join from cell to cell")
    }

    // MARK: Burn-in

    /// Rail 8 for colour: sampled every 5 s for 20 minutes — a whole year — no pixel is bright (luminance
    /// over 0.5) in more than 60% of the samples.
    @Test(arguments: SoakLength.some([(UInt64(3), 0.3), (UInt64(12), 0.8)]))
    func nothingBrightStaysStill(seed: UInt64, year: Double) {
        let r = WildflowersRig(size: PixelSize(width: 480, height: 310), seed: seed, year: year)
        var lit = [Int](repeating: 0, count: r.size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            r.run(5)
            r.render()
            for i in 0..<lit.count where RGB(packed: r.canvas.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] }!
        let share = Double(lit[worst]) / Double(samples)
        print("wildflowers nothingBrightStaysStill seed \(seed): worst pixel bright in \(Int(share * 100))% of samples at (\(worst % r.size.width), \(worst / r.size.width))")
        if SoakLength.provesBars { #expect(share < 0.6, "pixel (\(worst % r.size.width), \(worst / r.size.width)) bright in \(Int(share * 100))% of samples") }
    }

    // MARK: Any size, for hours

    @Test(arguments: [(245, 160), (288, 187), (490, 319), (576, 373), (735, 478), (864, 559)])
    func itFitsAndRunsAtEverySize(w: Int, h: Int) {
        for (seed, year) in SoakLength.some([(UInt64(1), 0.4), (2, 0.9), (77, 0.15)]) {
            let r = WildflowersRig(size: PixelSize(width: w, height: h), seed: seed, year: year)
            let s = r.scene
            #expect(s.cols == w / 6 && s.rows == h / 8, "the grid scales with the picture")
            #expect(s.soilRows >= 2 && s.groundRow > s.rows * 3 / 4 && s.wantPlants >= s.cols / 3)
            var hand = WanderPointer(size: r.size, seed: seed)
            r.run(120) { _ in r.drive(&hand) }
            r.render()
            for p in r.living {
                let crown = Wildflowers.species[p.species].crown
                #expect(p.x >= 0 && p.x <= Double(w), "seed \(seed): a plant at \(p.x)")
                #expect(p.tall + crown < s.groundRow, "seed \(seed): \(Wildflowers.species[p.species].name) fits under the sky: \(p.tall) + \(crown) of \(s.groundRow)")
            }
            #expect(r.living.count >= s.wantPlants / 2, "seed \(seed): the bed is full: \(r.living.count)")
        }
    }

    @Test func anyCanvasAtAllIsHarmless() {
        for size in [PixelSize(width: 1, height: 1), PixelSize(width: 12, height: 400), PixelSize(width: 400, height: 12),
                     PixelSize(width: 144, height: 94), PixelSize(width: 1200, height: 800)] {
            for year in [0.4, 0.9] {
                let r = WildflowersRig(size: size, seed: 5, year: year)
                var hand = WanderPointer(size: size, seed: 3)
                r.run(20) { _ in r.drive(&hand) }
                r.scene.pointerClicked(x: Double(size.width) / 2, y: Double(size.height) / 2)
                r.scene.pointerClicked(x: .nan, y: .infinity)
                r.scene.pointerMoved(x: -.infinity, y: .nan)
                r.scene.update(dt: .nan)
                r.scene.update(dt: -1)
                r.run(2)
                r.render()
            }
        }
    }

    @Test func threeYearsStayAliveAndBounded() {
        let r = WildflowersRig(seed: 31, year: 0.1)
        var hand = WanderPointer(size: r.size, seed: 4)
        var seasons = Set<Int>(), summers = [Int: Int](), most = 0
        r.run(SoakLength.seconds(3 * Wildflowers.yearSeconds)) { f in
            r.drive(&hand)
            guard f % 60 == 0 else { return }
            seasons.insert(Int(r.scene.year * 4))
            most = max(most, r.scene.moteCount)
            if r.scene.year > 0.38, r.scene.year < 0.45 {
                summers[r.scene.yearIndex] = max(summers[r.scene.yearIndex] ?? 0, r.count(.bloom))
            }
        }
        if SoakLength.provesBars { // what three years bring: release's
            #expect(seasons.count == 4, "every season came round")
            #expect(summers.count == 3 && summers.values.allSatisfy { $0 >= r.scene.wantPlants / 4 }, "every summer flowered: \(summers)")
            #expect(r.scene.strikes >= 3, "storms came: \(r.scene.strikes) strikes")
        }
        #expect(most <= Wildflowers.maxMotes && r.living.count <= r.scene.capPlants)
        r.render()
        for p in r.living {
            #expect(p.x.isFinite && p.grow.isFinite && p.push.isFinite && abs(p.push) < 100)
        }
    }
}
