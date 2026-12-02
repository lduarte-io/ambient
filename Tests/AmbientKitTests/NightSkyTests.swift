import Foundation
import Testing
@testable import AmbientKit

/// What the scene shows, dithered to 1 bit as the Director does. (To look at it: `AmbientRender --frames`.)
struct NightSkySnapshot {
    let size: PixelSize
    let canvas: Canvas
    let frame: UnsafeMutableBufferPointer<UInt8>

    init(size: PixelSize) {
        self.size = size
        canvas = Canvas(size: size)
        frame = .allocate(capacity: size.count)
    }

    func render(_ scene: NightSky) {
        canvas.clear()
        scene.draw(into: canvas)
        canvas.dither(into: frame)
    }
}

@Suite struct NightSkyTests {
    let size = PixelSize(width: 576, height: 373)

    static func run(_ scene: NightSky, seconds: Double) {
        for _ in 0..<Int(seconds * 12) { scene.update(dt: 1.0 / 12) }
    }

    func lit(_ scene: NightSky, _ shot: NightSkySnapshot) -> [UInt8] {
        shot.render(scene)
        return Array(shot.frame)
    }

    // MARK: Determinism

    @Test func theSameSeedBuildsTheSameNight() {
        let shot = NightSkySnapshot(size: size)
        let a = NightSky(size: size, seed: 42), b = NightSky(size: size, seed: 42), c = NightSky(size: size, seed: 43)
        for step in 0..<(12 * 90) {
            a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12); c.update(dt: 1.0 / 12)
            if step == 300 {
                for s in [a, b] { s.pointerMoved(x: 200, y: 120); s.pointerClicked(x: 210, y: 100) }
            }
            if step % 180 == 0 { #expect(lit(a, shot) == lit(b, shot)) }
        }
        let fa = lit(a, shot)
        #expect(fa == lit(b, shot))
        #expect(fa != lit(c, shot))
        // Drawing is a pure read: twice in a row gives the same picture.
        #expect(fa == lit(a, shot))
    }

    @Test func playingWithThePointerDoesNotChangeTheNightItself() {
        let a = NightSky(size: size, seed: 7), b = NightSky(size: size, seed: 7)
        for step in 0..<(12 * 240) {
            a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12)
            if step % 40 == 0, step < 12 * 60 {
                a.pointerMoved(x: Double(100 + step / 3), y: 150)
                a.pointerClicked(x: Double(100 + step / 3), y: 150)
            }
            if step == 12 * 60 { a.pointerLeft() }
        }
        #expect(a.moon.phase == b.moon.phase && a.moon.position == b.moon.position)
        #expect(a.meteors.nextSporadic == b.meteors.nextSporadic)
        #expect(a.skyAngle == b.skyAngle)
        #expect(abs(angleDelta(from: a.dome.azimuth, to: b.dome.azimuth)) < 1e-9)
    }

    // MARK: Rail 8

    /// Rail 8 on the scene itself (before the host's orbit): sampled every 5 s for 20 minutes, no pixel is
    /// lit in nearly every sample.
    @Test(arguments: SoakLength.some([3, 12])) func nothingBrightStaysStill(seed: UInt64) {
        let size = PixelSize(width: 288, height: 187)
        let scene = NightSky(size: size, seed: seed)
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
        print("night-sky nothingBrightStaysStill seed \(seed): worst pixel lit in \(Int(worst * 100))% of samples, at (\(at % size.width), \(at / size.width))")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    /// The same at full size, where the stipple is at its real density and the dome at its real width
    /// (every 10 s for the same 20 minutes: a full-size frame is the costly part).
    @Test func nothingBrightStaysStillAtFullSize() {
        let scene = NightSky(size: size, seed: 5)
        let shot = NightSkySnapshot(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(120)
        for _ in 0..<samples {
            Self.run(scene, seconds: 10)
            shot.render(scene)
            for i in 0..<lit.count where shot.frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        let at = lit.firstIndex(of: lit.max() ?? 0) ?? 0
        print("night-sky nothingBrightStaysStill full size: worst pixel lit in \(Int(worst * 100))% of samples, at (\(at % size.width), \(at / size.width))")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    // MARK: The sky

    @Test func theSkyWheelsRoundThePoleAndPolarisBarelyMoves() {
        let sky = NightSky(size: size, seed: 2)
        let dubhe = sky.sky.place(ra: 11.062, dec: 61.75), polaris = sky.sky.place(ra: 2.530, dec: 89.26)
        let a0 = sky.skyAngle
        let d0 = sky.sky.screen(dubhe, angle: a0), p0 = sky.sky.screen(polaris, angle: a0)
        Self.run(sky, seconds: 180)   // a quarter turn
        let d1 = sky.sky.screen(dubhe, angle: sky.skyAngle), p1 = sky.sky.screen(polaris, angle: sky.skyAngle)
        let pole = sky.sky.pole
        // Same distance from the pole, a quarter of the way round, anticlockwise on screen (y down).
        #expect(abs(d0.distance(to: pole) - d1.distance(to: pole)) < 1e-6)
        let turned = angleDelta(from: (d0 - pole).heading, to: (d1 - pole).heading)
        #expect(abs(turned + .pi / 2) < 1e-6)
        #expect(d0.distance(to: d1) > 100)
        // Polaris turns too, in a circle a few pixels wide: near enough still to steer by, never still.
        #expect(p0.distance(to: p1) > 1 && p0.distance(to: p1) < 6)
    }

    @Test func theDipperPointsAtPolaris() {
        // Merak → Dubhe, carried on about five times their spacing, lands on the pole star.
        let sky = NightSky(size: size, seed: 2).sky
        let merak = sky.place(ra: 11.031, dec: 56.38), dubhe = sky.place(ra: 11.062, dec: 61.75)
        let polaris = sky.place(ra: 2.530, dec: 89.26)
        let aim = dubhe + (dubhe - merak) * 5.1
        #expect(aim.distance(to: polaris) < 0.12 * dubhe.distance(to: polaris))
    }

    @Test(arguments: SoakLength.some([9, 21, 77])) func theMoonCrossesSetsAndComesBackInAnotherPhase(seed: UInt64) {
        let size = self.size
        var rng = SplitMix64(seed: seed)
        var moon = NightSky.Moon(size: size, unit: 1, rng: &rng)
        #expect(moon.isUp)
        var phases: Set<Int> = [], sawDark = false, sawHigh = false, lightest = 1.0, brightest = 0.0
        var risings = 0, wasUp = true
        // Three hours: a lunation or two.
        for _ in 0..<SoakLength.count(4 * 3 * 3600) {
            moon.update(dt: 0.25, rng: &rng)
            #expect(moon.position.isFinite)
            if moon.isUp {
                phases.insert(Int(moon.phase * 20))
                sawHigh = sawHigh || moon.altitude > 0.5
                // A moon that rises is never the invisible new one.
                #expect(moon.illumination > 0.04)
                if !wasUp { risings += 1 }
            } else {
                sawDark = true
            }
            wasUp = moon.isUp
            lightest = min(lightest, moon.light)
            brightest = max(brightest, moon.light)
        }
        guard SoakLength.provesBars else { return } // what three hours bring: release's
        #expect(sawDark && sawHigh)
        #expect(risings >= 12, "only \(risings) moonrises in three hours")
        #expect(phases.count >= 12, "three hours showed only \(phases.count) of twenty phase steps")
        #expect(lightest == 0 && brightest > 0.8)
    }

    @Test func meteorsSatellitesAndTheDomeAllHappenInTwentyMinutes() {
        let sky = NightSky(size: size, seed: 4)
        var meteors = 0, satellites = 0, swept = 0.0, last = sky.dome.azimuth, hadMeteor = false, hadSatellite = false
        for _ in 0..<SoakLength.count(12 * 1200) {
            sky.update(dt: 1.0 / 12)
            if !sky.meteors.meteors.isEmpty, !hadMeteor { meteors += 1 }
            hadMeteor = !sky.meteors.meteors.isEmpty
            if !sky.meteors.satellites.isEmpty, !hadSatellite { satellites += 1 }
            hadSatellite = !sky.meteors.satellites.isEmpty
            swept += abs(angleDelta(from: last, to: sky.dome.azimuth))
            last = sky.dome.azimuth
            #expect(sky.meteors.meteors.count <= 30)
        }
        guard SoakLength.provesBars else { return } // what twenty minutes bring: release's
        #expect(meteors >= 10, "only \(meteors) meteors in twenty minutes")
        #expect(satellites >= 1)
        #expect(swept > 3, "the dome turned only \(swept) rad")
    }

    @Test func cloudComesInSpellsVeilsTheMoonAndShutsTheDome() {
        // Three nights of forty minutes: each has clear sky and a spell of wisps; between them a wisp
        // crosses the moon and the dome shuts its slit for the cloud.
        var veiled = false, shut = false
        for seed: UInt64 in SoakLength.some([4, 5, 6]) {
            let sky = NightSky(size: size, seed: seed)
            var sawClear = false, sawSpell = false, maxWisps = 0
            for _ in 0..<SoakLength.count(4 * 2400) {
                sky.update(dt: 0.25)
                let w = sky.clouds.clouds.count
                maxWisps = max(maxWisps, w)
                sawClear = sawClear || w == 0
                sawSpell = sawSpell || sky.clouds.weather > 0.6
                if sky.moon.isUp, sky.moon.veil > 0.25 { veiled = true }
                shut = shut || sky.dome.slit < 0.05
                #expect(w <= 9)
            }
            if SoakLength.provesBars { #expect(sawClear && sawSpell && maxWisps >= 3, "seed \(seed): clear \(sawClear) spell \(sawSpell) wisps \(maxWisps)") }
        }
        guard SoakLength.provesBars else { return } // what three nights bring: release's
        #expect(veiled, "no wisp crossed the moon in three nights")
        #expect(shut, "the dome never shut its slit in three nights")
    }

    @Test func anOwlVisitsSitsAndGoesAndTheReticleSendsItOff() {
        let sky = NightSky(size: size, seed: 1)
        #expect(!sky.owl.perches.isEmpty)
        var perchedAt: Double?
        var t = 0.0
        while t < 1800, perchedAt == nil {
            sky.update(dt: 0.25); t += 0.25
            if sky.owl.state == .perched { perchedAt = t }
        }
        guard perchedAt != nil, let at = sky.owl.perched(shift: sky.shift) else {
            Issue.record("no owl came to sit in half an hour"); return
        }
        // It sits on a perch against the sky, and its eyes show unless it blinks or looks away.
        #expect(sky.owl.perches.contains { $0.x + sky.shift.x == Int(at.x) && $0.y + sky.shift.y == Int(at.y) })
        // The reticle a little way off: it turns its head to watch.
        sky.pointerMoved(x: at.x + 40, y: at.y - 4)
        sky.update(dt: 0.25)
        #expect(sky.owl.state == .perched && sky.owl.look == 1)
        // Too close: it goes.
        sky.pointerMoved(x: at.x + 6, y: at.y - 4)
        sky.update(dt: 0.25)
        #expect(sky.owl.state == .flying)
        sky.pointerLeft()
        for _ in 0..<(4 * 60) { sky.update(dt: 0.25) }
        #expect(sky.owl.state == .away)
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319), PixelSize(width: 600, height: 400),
                      PixelSize(width: 144, height: 94)])
    func itFitsAnyCanvas(size: PixelSize) {
        let sky = NightSky(size: size, seed: 1)
        let shot = NightSkySnapshot(size: size)
        for round in 0..<6 {
            Self.run(sky, seconds: SoakLength.seconds(100))
            sky.pointerMoved(x: Double(size.width) * 2, y: -50)
            sky.pointerClicked(x: Double(round * 97 % size.width), y: Double(round * 53 % size.height))
            shot.render(sky)
            #expect(shot.frame.contains(255))
            // The dome stands wholly on the canvas and the pole star is in the sky above the land.
            let f = sky.domeFoot
            #expect(f.x - Int(sky.dome.radius) > 0 && f.x + Int(sky.dome.radius) < size.width)
            #expect(f.y < size.height && f.y - sky.dome.drumHeight - Int(sky.dome.radius) > 0)
            #expect(Int(sky.sky.pole.y) < sky.land.horizon(atCanvasX: Int(sky.sky.pole.x), shift: sky.shift) - size.height / 4)
        }
    }

    // MARK: The pointer

    @Test func aClickSendsAShootingStarFromThatPoint() {
        let sky = NightSky(size: size, seed: 6)
        let shot = NightSkySnapshot(size: size)
        Self.run(sky, seconds: 2)
        let before = sky.meteors.meteors.count
        sky.pointerClicked(x: 300, y: 90)
        #expect(sky.meteors.meteors.count == before + 1)
        let star = sky.meteors.meteors.last!
        #expect(star.kind == .wish)
        #expect(star.origin == Vec2(300, 90))
        // The flash is on the canvas at the click, at once.
        shot.render(sky)
        #expect(shot.frame[90 * size.width + 300] == 255)
        // It flies: half a second on it is well away, heading down the sky, and it has drawn a streak.
        Self.run(sky, seconds: 0.5)
        let flying = sky.meteors.meteors.first { $0.kind == .wish }!
        #expect(flying.position.distance(to: Vec2(300, 90)) > 80)
        #expect(flying.position.y > 90)
        shot.render(sky)
        let p = flying.position
        #expect(shot.frame[Int(p.y) * size.width + Int(p.x)] == 255)
        // Then it is gone, its train fades, and nothing is left behind.
        Self.run(sky, seconds: 6)
        #expect(!sky.meteors.meteors.contains { $0.kind == .wish })
        #expect(sky.meteors.trains.isEmpty && sky.meteors.flashes.isEmpty)
    }

    @Test func aShootingStarFollowsTheWayThePointerWasGoing() {
        let sky = NightSky(size: size, seed: 6)
        for k in 0..<12 {
            sky.pointerMoved(x: 100 + Double(k) * 14, y: 80 + Double(k) * 5)
            sky.update(dt: 1.0 / 12)
        }
        sky.pointerClicked(x: 254, y: 135)
        let star = sky.meteors.meteors.last!
        let going = Vec2(14, 5).normalized
        #expect(star.direction.dot(going) > 0.97)
    }

    @Test func aClickOnTheHillStartsItsStarInTheSkyAbove() {
        let sky = NightSky(size: size, seed: 6)
        sky.pointerClicked(x: 80, y: 360)
        let star = sky.meteors.meteors.last!
        #expect(Int(star.origin.y) < sky.land.horizon(atCanvasX: 80, shift: sky.shift))
        #expect(abs(star.origin.x - 80) < 1)
    }

    @Test func clicksNeverPileUpWithoutEnd() {
        let sky = NightSky(size: size, seed: 6)
        for k in 0..<400 {
            sky.pointerClicked(x: Double(k % 500) + 20, y: Double(k % 150) + 10)
            if k % 5 == 0 { sky.update(dt: 1.0 / 12) }
        }
        #expect(sky.meteors.meteors.count <= 30)
        #expect(sky.meteors.flashes.count <= 14)
        #expect(sky.meteors.trains.count <= 30)
        sky.pointerClicked(x: .nan, y: 4)
        sky.pointerMoved(x: .infinity, y: .nan)
        Self.run(sky, seconds: 1)
    }

    @Test func theMovingPointerIsAReticleThatGathersLightAndItFadesWhenThePointerLeaves() {
        let sky = NightSky(size: size, seed: 8), still = NightSky(size: size, seed: 8)
        let shot = NightSkySnapshot(size: size)
        Self.run(sky, seconds: 1); Self.run(still, seconds: 1)
        let x = 150 + 23 * 6, y = 60 + 23 * 2
        for k in 0..<24 {
            sky.pointerMoved(x: 150 + Double(k) * 6, y: 60 + Double(k) * 2)
            sky.update(dt: 1.0 / 12); still.update(dt: 1.0 / 12)
        }
        let with = lit(sky, shot), without = lit(still, shot)
        // The ring's ticks stand round the pointer and its middle is left clear for the sky.
        let r = Int(sky.pointer.radius.rounded())
        for (dx, dy) in [(r - 1, 0), (-(r - 1), 0), (0, r - 1), (0, -(r - 1))] {
            #expect(with[(y + dy) * size.width + x + dx] == 255)
        }
        #expect(with[y * size.width + x] == without[y * size.width + x])
        // Inside the ring the sky is brighter than it would be: the telescope gathers light.
        var inside = 0, insideStill = 0
        for py in (y - r + 2)...(y + r - 2) {
            for px in (x - r + 2)...(x + r - 2) where (px - x) * (px - x) + (py - y) * (py - y) < (r - 2) * (r - 2) {
                inside += with[py * size.width + px] == 255 ? 1 : 0
                insideStill += without[py * size.width + px] == 255 ? 1 : 0
            }
        }
        #expect(inside >= insideStill)
        #expect(with != without)
        // The host says it left (or went still): the reticle goes, and the sky is as it would have been.
        sky.pointerLeft()
        Self.run(sky, seconds: 8); Self.run(still, seconds: 8)
        #expect(sky.pointer.glow == 0)
        #expect(lit(sky, shot) == lit(still, shot))
    }

    @Test func theDomeTurnsToWatchThePointer() {
        let sky = NightSky(size: size, seed: 8)
        let foot = sky.domeFoot
        for _ in 0..<(12 * 8) {
            sky.pointerMoved(x: Double(foot.x) - 220, y: 100)
            sky.update(dt: 1.0 / 12)
        }
        #expect(sky.dome.shownAzimuth < -0.9 && sky.dome.slitShows)
        for _ in 0..<(12 * 8) {
            sky.pointerMoved(x: Double(foot.x) + 150, y: 100)
            sky.update(dt: 1.0 / 12)
        }
        #expect(sky.dome.shownAzimuth > 0.6 && sky.dome.slitShows)
        // It turns back to the night's own work once the pointer has gone.
        sky.pointerLeft()
        Self.run(sky, seconds: 4)
        #expect(sky.dome.shownAzimuth == sky.dome.azimuth)
    }

    @Test func aClickOnTheDomeSendsUpTheLaser() {
        let sky = NightSky(size: size, seed: 8)
        Self.run(sky, seconds: 1)
        #expect(sky.dome.laserShown == 0)
        let foot = sky.domeFoot
        sky.pointerClicked(x: Double(foot.x), y: Double(foot.y) - 14)
        Self.run(sky, seconds: 1)
        #expect(sky.dome.laserShown > 0.9)
        Self.run(sky, seconds: 20)
        #expect(sky.dome.laserShown == 0)
    }
}
