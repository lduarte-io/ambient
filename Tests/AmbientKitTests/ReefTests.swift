import Foundation
import Testing
@testable import AmbientKit

// reef: a coral reef in colour pixel art (VX-1035 row N1). Registration and group; determinism; the
// palette (every pixel an ink of the light in force); every size; burn-in by luminance, noon and night;
// the click storm (plan §5); something swimming in every third; the pointer (a fast pass scatters the
// schools, a slow one lures them, the garden eels sink, the octopus watches); a turtle eating a jelly;
// the reef changing when left alone; the scene's time a pure function of the dt it is given.

@Suite struct ReefTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    /// A reef with its own clock pinned to `hour` (UTC), so no other suite's clock leaks in.
    static func make(_ size: PixelSize = size, seed: UInt64, hour: Int = 12) -> ReefScene {
        let env = AmbientEnvironment()
        env.now = Date(timeIntervalSince1970: 86400 * 20000 + Double(hour) * 3600)
        return ReefScene(size: size, seed: seed, environment: env, timeZone: TimeZone(identifier: "UTC")!)
    }

    static func paint(_ s: ReefScene, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step `seconds` under a scripted hand (or none), as the Director would: the hand, then the step.
    static func run(_ s: ReefScene, seconds: Double, hand: inout WanderPointer?) {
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

    static func run(_ s: ReefScene, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// Every list the reef keeps, against its cap.
    static func expectBounded(_ s: ReefScene, _ residents: Int, _ rovers: Int) {
        #expect(s.food.count <= ReefScene.foodCap)
        #expect(s.motes.all.count == ReefMotes.cap)
        #expect(s.jellies.count <= s.jellyCap)
        #expect(s.turtles.count <= 2)
        #expect(s.schools.count <= residents + 1)
        #expect(s.dolphins.count <= 5)
        #expect(s.threats.count <= 4)
        #expect(s.rovers.count == rovers)
    }

    /// Where the small fish are (the far school is out in the blue, not counted).
    static func swimmers(_ s: ReefScene) -> [Vec2] {
        var out: [Vec2] = []
        for school in s.schools where !school.far { for f in school.fish { out.append(Vec2(f.x, f.y)) } }
        out += s.rovers.map(\.p)
        out += s.jellies.map(\.p)
        out += s.turtles.map(\.p)
        if let shark = s.shark { out.append(shark.p) }
        return out.filter { $0.x >= 0 && $0.x < s.bounds.x && $0.y >= 0 && $0.y < s.bounds.y }
    }

    // MARK: What it is

    @Test func itIsRegisteredAsAColourSceneInTheWater() {
        let type = SceneRegistry.type(named: "reef")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(ReefScene.self))
        #expect(ReefScene.isColor)
        #expect(ReefScene.group == .water)
        #expect(ReefScene.title == "Reef")
        let s = Self.make(seed: 1)
        #expect(s.schools.filter { !$0.far }.count >= 5)
        #expect(Set(s.rovers.map(\.kind)).count == 5)
        #expect(s.jellies.count >= 3)
        #expect(s.crabs.contains { $0.hermit } && s.crabs.contains { !$0.hermit })
        #expect(s.gardenEels.count >= 5)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "reef", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "reef")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 24)
    }

    /// Pixel art: whatever is on screen, every pixel is an ink of the reef's palette as the light in force
    /// paints it (as painted, under the net, in a shaft, or far off) — no blends, no ramps.
    @Test(arguments: [12, 23])
    func everyPixelIsAnInkOfTheLightInForce(hour: Int) {
        let s = Self.make(seed: 6, hour: hour)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        let n = ReefInk.count
        for minute in 0..<6 {
            if minute == 2 { s.nextShark = 0; s.nextTurtle = 0; s.nextBigSchool = 0; s.nextManta = 0; s.nextDolphins = 0 }
            Self.run(s, seconds: SoakLength.seconds(45), hand: &hand)
            let px = Self.paint(s, into: c)
            let level = ReefLight.level(dark: s.dark, cloud: s.cloud)
            var inks = Set<UInt32>()
            for table in [s.light.base, s.light.lit, s.light.shaft, s.light.far] {
                for i in 0..<n { inks.insert(table[level * n + i]) }
            }
            let strays = px.filter { !inks.contains($0) }
            #expect(strays.isEmpty, "\(strays.count) pixels off the palette, e.g. \(String(strays.first ?? 0, radix: 16))")
        }
    }

    // MARK: Sizes

    /// From the Air's smallest pane picture to the Pro's largest: it builds, steps under a hand and draws;
    /// what lives on the rock stands on it; everything stays finite and every list bounded.
    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 288, height: 187),
                      PixelSize(width: 490, height: 319), PixelSize(width: 576, height: 373),
                      PixelSize(width: 735, height: 478), PixelSize(width: 864, height: 559)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = Self.make(size, seed: 12)
        let residents = s.schools.count, rovers = s.rovers.count
        let set = s.set
        for a in set.fans + set.whips + set.anemones {
            let x = clamp(Int(a.x), 0, size.width - 1)
            #expect(a.x >= 0 && a.x < Double(size.width))
            #expect(a.y >= Double(set.top[x] - 2) && a.y <= Double(set.top[x] + 6), "an anchor off the rock at \(a.x), \(a.y)")
        }
        for a in [set.clam, set.eelHole, set.crevice, set.vent, set.starfish, set.eelPatch] {
            #expect(a.x >= 0 && a.x < Double(size.width) && a.y >= 0 && a.y < Double(size.height))
        }
        #expect((0..<size.width).allSatisfy { set.top[$0] <= set.sand[$0] })
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        for step in 0..<8 {
            if step == 2 { s.nextShark = 0; s.nextTurtle = 0; s.nextBigSchool = 0; s.nextManta = 0; s.nextDolphins = 0 }
            Self.run(s, seconds: SoakLength.seconds(20), hand: &hand)
            _ = Self.paint(s, into: c)
            Self.expectBounded(s, residents, rovers)
            for school in s.schools { #expect(school.fish.allSatisfy { $0.x.isFinite && $0.y.isFinite }) }
            #expect(s.rovers.allSatisfy { $0.p.isFinite })
            #expect(s.octopus.p.isFinite && s.jellies.allSatisfy { $0.p.isFinite })
        }
        #expect(Self.swimmers(s).count >= 20)
    }

    // MARK: Burn-in

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — by day, by day under a hand, and by night.
    @Test(arguments: SoakLength.some(Array(zip([12, 12, 23], [false, true, false]))))
    func nothingBrightStaysStill(hour: Int, withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = Self.make(size, seed: 3, hour: hour)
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
        let worst = lit.indices.max { lit[$0] < lit[$1] } ?? 0
        let share = Double(lit[worst]) / Double(samples)
        print("reef nothingBrightStaysStill(\(hour):00\(withHand ? ", hand" : "")): worst pixel bright in \(Int(share * 100))% of samples, at \(worst % size.width), \(worst / size.width)")
        if SoakLength.provesBars { #expect(share < 0.6, "a pixel was bright in \(Int(share * 100))% of samples") }
    }

    // MARK: The click storm (plan §5)

    /// 400 clicks at scattered points across 20 simulated seconds, by day and by night. Every list stays
    /// within its cap all through (the food: the oldest crumbs dissolve to make room, new clicks are never
    /// dropped). After a settle, one more click still answers: its food appears and the fish rush to it,
    /// the frames after it differ from the same run without it, and a click at the octopus still sends it
    /// jetting off in a puff of ink.
    @Test(arguments: SoakLength.some([12, 23]))
    func aClickStormLeavesItWorking(hour: Int) throws {
        let a = Self.make(seed: 4, hour: hour), b = Self.make(seed: 4, hour: hour)
        let residents = a.schools.count, rovers = a.rovers.count
        var rngA = SplitMix64(seed: 99), rngB = SplitMix64(seed: 99)
        var clicks = 0
        for step in 0..<240 {
            let due = (step + 1) * 400 / 240
            while clicks < due {
                a.pointerClicked(x: rngA.range(0, a.bounds.x), y: rngA.range(0, a.bounds.y))
                b.pointerClicked(x: rngB.range(0, b.bounds.x), y: rngB.range(0, b.bounds.y))
                clicks += 1
            }
            a.update(dt: Self.dt)
            b.update(dt: Self.dt)
            Self.expectBounded(a, residents, rovers)
        }
        #expect(clicks == 400)
        #expect(a.food.count == ReefScene.foodCap)
        // Settle: the food is eaten or rots away, the octopus comes back to the rock.
        Self.run(a, seconds: 60)
        Self.run(b, seconds: 60)
        Self.expectBounded(a, residents, rovers)
        #expect(a.octopus.mode == .creep)
        // One more click, beside the chromis.
        let school = try #require(a.schools.first { $0.kind == 0 })
        let at = school.lead + Vec2(0, -14)
        let fed = a.food.count
        a.pointerClicked(x: at.x, y: at.y)
        #expect(a.food.count == min(ReefScene.foodCap, fed + 4))
        let ca = ColorCanvas(size: Self.size), cb = ColorCanvas(size: Self.size)
        var differ = 0, feeding = 0
        for _ in 0..<24 {
            a.update(dt: Self.dt); b.update(dt: Self.dt)
            if Self.paint(a, into: ca) != Self.paint(b, into: cb) { differ += 1 }
            feeding = max(feeding, a.schools.reduce(0) { $0 + $1.fish.filter(\.feeding).count })
        }
        #expect(differ == 24, "the click showed in \(differ) of 24 frames")
        #expect(feeding >= 5, "\(feeding) fish came to the food")
        // And the octopus still answers.
        a.pointerClicked(x: a.octopus.p.x, y: a.octopus.p.y)
        #expect(a.octopus.mode == .jet)
    }

    // MARK: Full, never empty

    /// At every minute for twelve minutes, in both layouts (the wall right, the wall left): something
    /// swims in each third of the picture across, and between frames a second apart pixels change in
    /// every third across and every third down.
    @Test(arguments: SoakLength.some([UInt64(1), 3]))
    func somethingSwimsInEveryThird(seed: UInt64) {
        let s = Self.make(seed: seed)
        let c = ColorCanvas(size: Self.size)
        let w = Self.size.width, h = Self.size.height
        for minute in 0..<SoakLength.count(12) {
            Self.run(s, seconds: 60)
            var counts = [0, 0, 0]
            for p in Self.swimmers(s) { counts[min(2, Int(p.x / s.bounds.x * 3))] += 1 }
            #expect(counts.allSatisfy { $0 >= 3 }, "minute \(minute): swimmers by third \(counts)")
            let before = Self.paint(s, into: c)
            Self.run(s, seconds: 1)
            let after = Self.paint(s, into: c)
            var across = [0, 0, 0], down = [0, 0, 0]
            for i in 0..<before.count where before[i] != after[i] {
                across[min(2, (i % w) * 3 / w)] += 1
                down[min(2, (i / w) * 3 / h)] += 1
            }
            let third = w * h / 3
            #expect((across + down).allSatisfy { $0 * 100 > third }, "minute \(minute): changed \(across) across, \(down) down")
        }
    }

    // MARK: The pointer

    /// A fast pass through a school scatters it: far fewer fish are near the pointer as it goes than are
    /// in the same water left alone.
    @Test(arguments: [UInt64(2), 5])
    func aFastPointerScattersTheSchools(seed: UInt64) throws {
        let pushed = Self.make(seed: seed), alone = Self.make(seed: seed)
        Self.run(pushed, seconds: 5)
        Self.run(alone, seconds: 5)
        // Through the chromis, along their leader's line, at 300 px/s; counted once the pointer is up to
        // speed (from a third of a second in), while it is still short of the school.
        let lead = try #require(pushed.schools.first { $0.kind == 0 }).lead
        let dir = lead.x > pushed.bounds.x / 2 ? -1.0 : 1.0
        var p = Vec2(lead.x - dir * 200, lead.y)
        var nearPushed = 0, nearAlone = 0
        for step in 0..<24 {
            p.x += dir * 300 * Self.dt
            pushed.pointerMoved(x: p.x, y: p.y)
            pushed.update(dt: Self.dt)
            alone.update(dt: Self.dt)
            guard step >= 4 else { continue }
            func near(_ s: ReefScene) -> Int {
                s.schools.filter { !$0.far }.reduce(0) { $0 + $1.fish.filter { Vec2($0.x, $0.y).distance(to: p) < 16 }.count }
            }
            nearPushed += near(pushed)
            nearAlone += near(alone)
        }
        print("reef aFastPointerScattersTheSchools(\(seed)): \(nearPushed) fish-steps near the pointer vs \(nearAlone) left alone")
        #expect(nearAlone >= 15)
        #expect(nearPushed * 2 < nearAlone)
    }

    /// A slow pointer is a lure: the nearest school's leader comes over to it.
    @Test func aSlowPointerDrawsASchoolAlong() throws {
        let lured = Self.make(seed: 7), alone = Self.make(seed: 7)
        let lead = try #require(lured.schools.first { $0.kind == 2 }).lead
        let spot = Vec2(clamp(lead.x + 120, 20, lured.bounds.x - 20), clamp(lead.y - 30, 30, lured.bounds.y * 0.6))
        for step in 0..<(12 * 8) {
            let a = Double(step) * 0.4
            lured.pointerMoved(x: spot.x + cos(a) * 1.5, y: spot.y + sin(a) * 1.5)
            lured.update(dt: Self.dt)
            alone.update(dt: Self.dt)
        }
        let dLured = try #require(lured.schools.first { $0.kind == 2 }).lead.distance(to: spot)
        let dAlone = try #require(alone.schools.first { $0.kind == 2 }).lead.distance(to: spot)
        print("reef aSlowPointerDrawsASchoolAlong: the leader \(Int(dLured)) px from the lure vs \(Int(dAlone)) left alone")
        #expect(dLured < 40)
        #expect(dLured + 40 < dAlone)
    }

    /// The garden eels sink into the sand when the pointer hovers over them and rise again when it has
    /// gone; the octopus turns its eyes to the pointer.
    @Test func theGardenEelsSinkAndTheOctopusWatches() {
        let s = Self.make(seed: 8), alone = Self.make(seed: 8)
        Self.run(s, seconds: 4)
        Self.run(alone, seconds: 4)
        let patch = Vec2(s.set.eelPatch.x, s.set.eelPatch.y - 12)
        for step in 0..<24 {
            s.pointerMoved(x: patch.x + Double(step % 4), y: patch.y)
            s.update(dt: Self.dt)
            alone.update(dt: Self.dt)
        }
        let out = s.gardenEels.map(\.out).reduce(0, +) / Double(s.gardenEels.count)
        let outAlone = alone.gardenEels.map(\.out).reduce(0, +) / Double(alone.gardenEels.count)
        #expect(out < 0.45, "the eels \(out) out under the pointer")
        #expect(outAlone > 0.7, "the eels \(outAlone) out left alone")
        // The octopus looks toward the pointer (it is off to one side of it).
        let side = s.octopus.p.x < patch.x ? 1.0 : -1.0
        #expect(s.octopus.look.x * side > 0.3)
        s.pointerLeft()
        Self.run(s, seconds: 8)
        #expect(s.gardenEels.map(\.out).reduce(0, +) / Double(s.gardenEels.count) > 0.7)
        #expect(s.wrasseShown == 0)
    }

    // MARK: Left alone

    /// A hungry turtle swims up to a jelly and eats it in three bites; the jelly is gone and counted.
    @Test func aTurtleEatsAJelly() throws {
        let s = Self.make(seed: 10)
        s.nextTurtle = 1e9; s.nextJelly = 1e9; s.nextShark = 1e9
        s.turtles.removeAll()
        var jelly = s.newJelly(entering: false)
        jelly.p = Vec2(s.bounds.x * 0.5, s.bounds.y * 0.3)
        jelly.drift = 0
        s.jellies = [jelly]
        var t = ReefTurtle()
        t.p = Vec2(s.bounds.x * 0.5 - 90, s.bounds.y * 0.3)
        t.baseY = t.p.y
        t.right = true
        t.hungry = true
        s.turtles = [t]
        var bitten = 0
        for _ in 0..<(12 * 30) {
            s.update(dt: Self.dt)
            bitten = max(bitten, s.jellies.first { $0.id == jelly.id }?.bitten ?? bitten)
            if s.jelliesEaten > 0 { break }
        }
        #expect(s.jelliesEaten == 1)
        #expect(bitten >= 2)
        #expect(!s.jellies.contains { $0.id == jelly.id })
        let turtle = try #require(s.turtles.first)
        #expect(turtle.mode == .cruise && !turtle.hungry)
    }

    /// The tenth minute is not the first: over forty minutes the shark, a turtle, the manta, the dolphins
    /// and the big school all come by, a cloud dims the light, dusk and night come and go, the moray comes
    /// out to gape, the clam snaps shut, the octopus moves about, a turtle eats a jelly — and every list
    /// stays bounded.
    @Test func leftAloneTheReefChanges() {
        let s = Self.make(PixelSize(width: 288, height: 187), seed: 2)
        let residents = s.schools.count, rovers = s.rovers.count
        var shark = false, turtle = false, manta = false, dolphins = false, big = false, gape = false, shut = false
        var cloud = 0.0, darkest = 0.0, lightest = 1.0
        var octoLo = Double.infinity, octoHi = -Double.infinity
        for step in 0..<SoakLength.count(12 * 60 * 40) {
            s.update(dt: Self.dt)
            guard step % 6 == 0 else { continue }
            shark = shark || s.shark != nil
            turtle = turtle || !s.turtles.isEmpty
            manta = manta || s.manta != nil
            dolphins = dolphins || !s.dolphins.isEmpty
            big = big || s.schools.contains { $0.passing }
            gape = gape || s.eel.mode == .gape
            shut = shut || s.clam.shutFor > 0
            cloud = max(cloud, s.cloud)
            darkest = max(darkest, s.dark); lightest = min(lightest, s.dark)
            octoLo = min(octoLo, s.octopus.p.x); octoHi = max(octoHi, s.octopus.p.x)
            if step % 120 == 0 { Self.expectBounded(s, residents, rovers) }
        }
        print("reef leftAloneTheReefChanges: \(s.jelliesEaten) jellies eaten in forty minutes")
        guard SoakLength.provesBars else { return } // what forty minutes bring: release's
        #expect(shark && turtle && manta && dolphins && big)
        #expect(gape && shut)
        #expect(cloud > 0.5)
        #expect(darkest > 0.85 && lightest < 0.05)
        #expect(octoHi - octoLo > 20)
        #expect(s.jelliesEaten >= 1, "no jelly eaten in forty minutes")
    }

    /// Speed (plan §5): the reef's time is the dt it has been given, however it is sliced, and its light
    /// is a function of that time and the injected clock alone.
    @Test func itsTimeIsTheDtItIsGiven() {
        let fine = Self.make(seed: 5), coarse = Self.make(seed: 5)
        let seconds = SoakLength.seconds(900)
        for _ in 0..<Int(30 * seconds) { fine.update(dt: 1.0 / 30) }
        for _ in 0..<Int(15 * seconds) { coarse.update(dt: 1.0 / 15) }
        #expect(abs(fine.time - seconds) < 1e-6 && abs(coarse.time - seconds) < 1e-6)
        #expect(abs(fine.dark - coarse.dark) < 1e-9)
    }
}
