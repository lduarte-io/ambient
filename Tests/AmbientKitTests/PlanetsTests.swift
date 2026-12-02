import Foundation
import Testing
@testable import AmbientKit

// planets (VX-1099): a ringed giant, its moons and a drifting sky in colour pixel art, for stargazing.tech.
// Determinism, the palette, every size (tall, tiny and wide ones too), burn-in by luminance, alive over
// minutes and hours, the hand — a moving pointer is a small star trailing stardust and brightens the stars
// round it, a figure near it draws itself, a click sends a shooting star from the sky, lightning from the
// giant's face and light round the rings — the click storm, and the frame's cost.

@Suite struct PlanetsTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: PlanetsScene, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: PlanetsScene, seconds: Double, hand: inout WanderPointer?) {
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

    static func run(_ s: PlanetsScene, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// Run and draw every frame (the shading sweep is the draw's), `seconds` long.
    static func play(_ s: PlanetsScene, seconds: Double, canvas c: ColorCanvas) {
        for _ in 0..<Int((seconds / dt).rounded()) {
            s.update(dt: dt)
            c.clear(.black)
            s.draw(into: c)
        }
    }

    static func light(_ px: [UInt32]) -> Double { px.reduce(0) { $0 + Double(RGB(packed: $1).luminance) } }

    static func changed(_ a: [UInt32], _ b: [UInt32]) -> Double {
        Double(zip(a, b).filter { $0 != $1 }.count) / Double(max(1, a.count))
    }

    /// A canvas pixel of the giant where `want` holds, nearest the giant's centre.
    static func giantPixel(_ s: PlanetsScene, _ want: (UInt8) -> Bool) -> (x: Int, y: Int)? {
        var best: (Int, Int)?, bestD = Double.infinity
        for i in 0..<s.giant.n where want(s.giant.pFlag[i]) {
            let x = Int(s.giant.pX[i]), y = Int(s.giant.pY[i])
            let d = Vec2(Double(x), Double(y)).distance(to: s.giant.center)
            if d < bestD { bestD = d; best = (x, y) }
        }
        return best.map { (x: $0.0, y: $0.1) }
    }

    // MARK: The basics

    @Test func itIsRegisteredAsAColourSceneOfPlaces() {
        let type = SceneRegistry.type(named: "planets")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(PlanetsScene.self))
        #expect(PlanetsScene.isColor)
        #expect(PlanetsScene.group == .places)
        #expect(PlanetsScene.title == "Planets")
        let s = PlanetsScene(size: Self.size, seed: 1)
        #expect(s.moons.count == 2)
        #expect(s.giant.n > 20_000)
        #expect(PlanetsFigure.library.count >= 8)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = PlanetsScene(size: Self.size, seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "planets", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "planets")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 20) // colour, not the 1-bit dither
    }

    /// Pixel art: whatever is on screen — a comet, a shower, the rocket, lightning, the hand — every pixel
    /// is one of the scene's own inks.
    @Test func everyPixelIsAnInkOfThePalette() {
        let palette = Set(PlanetsInk.packed)
        #expect(PlanetsInk.packed.count == PlanetsInk.count)
        #expect(palette.count == PlanetsInk.count, "two inks share a colour")
        let s = PlanetsScene(size: Self.size, seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        s.nextComet = 1
        s.nextRocket = 2
        s.nextShower = 3
        s.nextEruption = 4
        for step in 0..<SoakLength.count(16, floor: 2) {
            Self.run(s, seconds: 15, hand: &hand)
            let px = Self.paint(s, into: c)
            let strays = px.filter { !palette.contains($0) }
            #expect(strays.isEmpty, "\(strays.count) pixels off the palette at step \(step), e.g. \(String(strays.first ?? 0, radix: 16))")
        }
    }

    /// Every size the show can be asked for — the panes' sizes, a portrait phone, a tiny one, a very wide
    /// one — builds, runs under a busy hand and draws, with everything finite and every list capped.
    @Test(arguments: [PixelSize(width: 576, height: 373), PixelSize(width: 288, height: 187),
                      PixelSize(width: 195, height: 422), PixelSize(width: 480, height: 310),
                      PixelSize(width: 490, height: 319), PixelSize(width: 600, height: 400),
                      PixelSize(width: 245, height: 160), PixelSize(width: 864, height: 559),
                      PixelSize(width: 1, height: 1), PixelSize(width: 9, height: 6),
                      PixelSize(width: 40, height: 300), PixelSize(width: 1000, height: 90)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = PlanetsScene(size: size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        s.nextComet = 5
        s.nextRocket = 8
        s.nextShower = 10
        s.nextEruption = 12
        for _ in 0..<SoakLength.count(8, floor: 2) {
            Self.run(s, seconds: 30, hand: &hand)
            _ = Self.paint(s, into: c)
            // Clicks everywhere, the corners and edges too.
            for (fx, fy) in [(0.0, 0.0), (1.0, 1.0), (0.5, 0.5), (0.57, 0.53), (0.99, 0.01), (0.3, 0.7)] {
                s.pointerClicked(x: fx * Double(size.width), y: fy * Double(size.height))
            }
            #expect(s.visitors.shooting.count <= PlanetsVisitors.shootingCap)
            #expect(s.visitors.flashes.count <= PlanetsVisitors.flashCap)
            #expect(s.giant.waves.count <= PlanetsGiant.waveCap)
            #expect(s.figures.drawings.count <= PlanetsConstellations.drawCap + 2)
            #expect(s.visitors.motes.allSatisfy { $0.p.isFinite })
            #expect(s.moons.allSatisfy { $0.position.x.isFinite && $0.position.z.isFinite })
        }
        _ = Self.paint(s, into: c)
    }

    /// Hours on end, at the show's largest slice, with draws now and then: the drifts, turns and timers
    /// stay finite and small, and the frame still draws.
    @Test func itRunsForHours() {
        let size = PixelSize(width: 288, height: 187)
        let s = PlanetsScene(size: size, seed: 21)
        let c = ColorCanvas(size: size)
        let hours = SoakLength.seconds(30 * 3600, floor: 3600)
        var t = 0.0
        while t < hours {
            s.update(dt: 0.5)
            t += 0.5
            if Int(t) % 1800 == 0 && t.truncatingRemainder(dividingBy: 1) == 0 { _ = Self.paint(s, into: c) }
        }
        #expect(s.time >= hours - 1)
        #expect(s.giant.zoneTurn.allSatisfy { $0 >= 0 && $0 < Double(s.giant.lonN) })
        #expect(s.giant.ringTurn.allSatisfy { $0 >= 0 && $0 < Double(PlanetsGiant.thetaBins) })
        #expect(s.moons.allSatisfy { $0.angle >= 0 && $0.angle < 2 * Double.pi + 1e-9 })
        #expect(s.sky.panNear.isFinite && s.sky.panNear < 1e7)
        let px = Self.paint(s, into: c)
        #expect(Set(px).count > 12)
    }

    // MARK: Burn-in

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps clicking and resting;
    /// at the small landscape size and at a portrait one.
    @Test(arguments: SoakLength.some([(false, 0), (true, 0), (false, 1)]))
    func nothingBrightStaysStill(withHand: Bool, shape: Int) {
        let size = shape == 0 ? PixelSize(width: 288, height: 187) : PixelSize(width: 195, height: 422)
        let s = PlanetsScene(size: size, seed: 3)
        var hand: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            // Drawn every frame of the last second, so the shading sweep is current.
            Self.run(s, seconds: 4, hand: &hand)
            for _ in 0..<12 {
                Self.run(s, seconds: Self.dt, hand: &hand)
                c.clear(.black)
                s.draw(into: c)
            }
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("planets nothingBrightStaysStill\(withHand ? " (hand)" : "") \(size.width)x\(size.height): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: Alive

    /// The picture keeps changing: frames a minute apart differ widely, and the tenth minute is not the
    /// first (the sun has swung, the sky has drifted, the giant has turned).
    @Test func thePictureKeepsChanging() {
        let size = PixelSize(width: 288, height: 187)
        let s = PlanetsScene(size: size, seed: 4)
        let c = ColorCanvas(size: size)
        Self.play(s, seconds: 2, canvas: c)
        let first = Self.paint(s, into: c)
        var previous = first
        var least = 1.0
        for _ in 0..<SoakLength.count(10, floor: 2) {
            Self.run(s, seconds: 59)
            Self.play(s, seconds: 1, canvas: c)
            let now = Self.paint(s, into: c)
            least = min(least, Self.changed(previous, now))
            previous = now
        }
        print("planets thePictureKeepsChanging: least change a minute apart \(Int(least * 100))%, first to last \(Int(Self.changed(first, previous) * 100))%")
        #expect(least > 0.1, "only \(Int(least * 100))% of pixels changed in a minute")
        if SoakLength.provesBars { #expect(Self.changed(first, previous) > 0.4) }
    }

    /// Left alone for forty minutes everything comes round: comets, the rocket, a meteor shower, figures
    /// drawing themselves, a storm erupting, lightning on the night side, the aurora, shooting stars; and
    /// the sun swings, so the terminator moves.
    @Test func leftAloneTheSkyComesRound() {
        let s = PlanetsScene(size: PixelSize(width: 288, height: 187), seed: 2)
        var auroraHigh = 0.0, auroraLow = 1.0
        var alphaLow = Double.infinity, alphaHigh = -Double.infinity
        var nearAndFar = Set<Bool>()
        var shadowSeen = false, eclipsed = false
        for step in 0..<SoakLength.count(12 * 60 * 40) {
            s.update(dt: Self.dt)
            guard step % 12 == 0 else { continue }
            auroraHigh = max(auroraHigh, s.giant.aurora)
            auroraLow = min(auroraLow, s.giant.aurora)
            alphaLow = min(alphaLow, s.sunAngles.alpha)
            alphaHigh = max(alphaHigh, s.sunAngles.alpha)
            for m in s.moons {
                nearAndFar.insert(m.isNear)
                if m.shadow(on: s.giant) != nil { shadowSeen = true }
                let P = m.position * (1 / s.giant.radius), L = s.giant.light
                let pl = P.dot(L)
                if pl < 0, P.dot(P) - pl * pl < 1 { eclipsed = true }
            }
        }
        print("planets leftAloneTheSkyComesRound: comets \(s.visitors.comets), rockets \(s.visitors.rockets), showers \(s.showers), figures \(s.figures.drawn), eruptions \(s.eruptions), lightning \(s.visitors.lightning), shooting stars \(s.visitors.shootingStars), aurora \(auroraLow)…\(auroraHigh)")
        #expect(nearAndFar.count == 2)
        guard SoakLength.provesBars else { return } // what forty minutes bring: release's
        #expect(s.visitors.comets >= 3)
        #expect(s.visitors.rockets >= 4)
        #expect(s.showers >= 1)
        #expect(s.figures.drawn >= 10)
        #expect(s.eruptions >= 2)
        #expect(s.visitors.lightning >= 300)
        #expect(s.visitors.shootingStars >= 60)
        #expect(auroraHigh > 0.8 && auroraLow < 0.1)
        #expect(alphaHigh - alphaLow > 50 * Double.pi / 180)
        #expect(shadowSeen && eclipsed)
    }

    /// The bands turn: the giant's face a few seconds on is not the face now, and the zones turn at their
    /// own speeds (so their storms slide past one another).
    @Test func theGiantTurnsZoneByZone() {
        let s = PlanetsScene(size: Self.size, seed: 7)
        let before = s.giant.zoneTurn
        Self.run(s, seconds: 30)
        let moved = zip(before, s.giant.zoneTurn).map { b, a in (a - b + Double(s.giant.lonN)).truncatingRemainder(dividingBy: Double(s.giant.lonN)) }
        #expect(moved.allSatisfy { $0 > 10 })
        #expect(Set(moved.map { Int($0) }).count >= 5)
    }

    // MARK: The hand

    /// A moving pointer is a small four-pointed star with stardust behind it, and the stars round it
    /// brighten; still, the star fades, and gone, the sky settles.
    @Test func aMovingPointerIsAStarTrailingStardust() {
        let s = PlanetsScene(size: Self.size, seed: 2), alone = PlanetsScene(size: Self.size, seed: 2)
        Self.run(s, seconds: 2)
        Self.run(alone, seconds: 2)
        #expect(s.visitors.motes.filter { $0.life > 0 }.isEmpty)
        var p = Vec2(40, 300)
        for _ in 0..<24 {
            p.x += 3
            s.pointerMoved(x: p.x, y: p.y)
            s.update(dt: Self.dt)
            alone.update(dt: Self.dt)
        }
        #expect(s.visitors.motes.filter { $0.life > 0 }.count >= 4)
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        let px = Self.paint(s, into: c), px2 = Self.paint(alone, into: c2)
        #expect(c.color(Int(p.x), Int(p.y)) == .white)
        #expect(c.color(Int(p.x) + 2, Int(p.y)) == RGB(packed: PlanetsInk.packed[Int(PlanetsInk.pink)]))
        // Brighter round the pointer than the same sky alone.
        func near(_ px: [UInt32]) -> Double {
            var sum = 0.0
            for y in max(0, Int(p.y) - 30)..<min(373, Int(p.y) + 30) {
                for x in max(0, Int(p.x) - 30)..<min(576, Int(p.x) + 30) { sum += Double(RGB(packed: px[y * 576 + x]).luminance) }
            }
            return sum
        }
        #expect(near(px) > near(px2) + 2)
        s.pointerLeft()
        Self.run(s, seconds: 3)
        #expect(s.hand == nil)
        #expect(s.visitors.motes.filter { $0.life > 0 }.isEmpty)
        #expect(s.sky.handGlow < 0.1)
    }

    /// Bring the pointer near a figure in the sky and it draws itself, line by line; then it holds and
    /// fades. The same sky left alone does not draw it.
    @Test(arguments: SoakLength.some([UInt64(1), 8, 13]))
    func aFigureNearThePointerDrawsItself(seed: UInt64) throws {
        let s = PlanetsScene(size: Self.size, seed: seed), alone = PlanetsScene(size: Self.size, seed: seed)
        s.nextFigure = 1e9
        alone.nextFigure = 1e9
        // A figure wholly in view and clear of the giant.
        let x0 = Double(Int(s.sky.panMid.rounded(.down)))
        let slot = try #require(s.figures.visibleSlots(pan: s.sky.panMid).first { slot in
            s.figures.stars(slot: slot).points.allSatisfy { p in
                let x = Int(p.x - x0), y = Int(p.y)
                return x > 8 && y > 8 && x < 568 && y < 365 && s.giant.pixel(at: x, y) == nil
            }
        })
        let box = s.figures.screenBox(slot: slot, pan: s.sky.panMid)
        let mid = Vec2((box.min.x + box.max.x) / 2, (box.min.y + box.max.y) / 2)
        // A little circling there.
        for k in 0..<12 {
            s.pointerMoved(x: mid.x + cos(Double(k)) * 3, y: mid.y + sin(Double(k)) * 3)
            s.update(dt: Self.dt)
            alone.update(dt: Self.dt)
        }
        #expect(s.figures.isDrawing(slot))
        #expect(s.figures.drawnByHand >= 1)
        #expect(!alone.figures.isDrawing(slot))
        s.pointerLeft()
        // Its lines draw: more of the frame differs from the same sky alone as it goes on, a line's worth.
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 0.5)
        Self.run(alone, seconds: 0.5)
        let early = Self.changed(Self.paint(s, into: c), Self.paint(alone, into: c2)) * Double(Self.size.count)
        Self.run(s, seconds: 3.5)
        Self.run(alone, seconds: 3.5)
        let later = Self.changed(Self.paint(s, into: c), Self.paint(alone, into: c2)) * Double(Self.size.count)
        #expect(later > early + 30, "\(early) then \(later) pixels differ")
        // It holds, then fades away.
        Self.run(s, seconds: PlanetsConstellations.holdSeconds + PlanetsConstellations.fadeSeconds + 10)
        #expect(!s.figures.isDrawing(slot))
        print("planets aFigureNearThePointerDrawsItself(\(seed)): \(Int(early)) then \(Int(later)) pixels differ from the sky alone")
    }

    /// A click on the sky sends a shooting star from that point, out and away.
    @Test func aClickOnTheSkySendsAShootingStar() throws {
        let s = PlanetsScene(size: Self.size, seed: 5)
        Self.run(s, seconds: 1)
        s.nextShootingStar = 1e9
        let before = s.visitors.shootingStars
        // Left of the giant, high: it flies out leftward, away from the giant.
        let p = Vec2(110, 50)
        #expect(s.giant.pixel(at: 110, 50) == nil)
        s.pointerClicked(x: p.x, y: p.y)
        #expect(s.visitors.shootingStars == before + 1)
        #expect(s.visitors.shooting.last?.start == p)
        Self.run(s, seconds: 2 * Self.dt)
        let c = ColorCanvas(size: Self.size)
        _ = Self.paint(s, into: c)
        let star = try #require(s.visitors.shooting.first { $0.start == p })
        let head = star.head
        #expect(head.distance(to: p) > 10)
        // Its white head is on screen where it has flown.
        let hx = Int(head.x), hy = Int(head.y)
        try #require(hx >= 2 && hy >= 2 && hx < 574 && hy < 371)
        var white = false
        for dy in -2...2 { for dx in -2...2 where c.color(hx + dx, hy + dy) == .white { white = true } }
        #expect(white)
        Self.run(s, seconds: 2)
        #expect(s.visitors.shooting.isEmpty)
    }

    /// A click on the giant's face flashes lightning in its clouds there; a click on the rings sends light
    /// running both ways round the ringlet.
    @Test func aClickOnTheGiantFlashesAndOnTheRingsRunsLight() throws {
        let s = PlanetsScene(size: Self.size, seed: 9), alone = PlanetsScene(size: Self.size, seed: 9)
        for t in [s, alone] { t.nextLightning = 1e9; t.nextShootingStar = 1e9; Self.run(t, seconds: 1) }
        let face = try #require(Self.giantPixel(s) { $0 & (PlanetsPixel.disc | PlanetsPixel.anyRing) == PlanetsPixel.disc })
        s.pointerClicked(x: Double(face.x) + 0.5, y: Double(face.y) + 0.5)
        alone.pointerMoved(x: Double(face.x) + 0.5, y: Double(face.y) + 0.5)
        #expect(s.visitors.flashes.count == 1 && s.visitors.flashes[0].big)
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        s.update(dt: Self.dt); alone.update(dt: Self.dt)
        let a = Self.paint(s, into: c), b = Self.paint(alone, into: c2)
        #expect(Self.light(a) > Self.light(b))
        // The rings: a ring pixel off the face.
        let ring = try #require(Self.giantPixel(s) { $0 & PlanetsPixel.ring != 0 && $0 & PlanetsPixel.disc == 0 })
        s.pointerClicked(x: Double(ring.x) + 0.5, y: Double(ring.y) + 0.5)
        alone.pointerMoved(x: Double(ring.x) + 0.5, y: Double(ring.y) + 0.5)
        #expect(s.giant.waves.count == 1)
        Self.run(s, seconds: 1.5); Self.run(alone, seconds: 1.5)
        let wa = Self.paint(s, into: c), wb = Self.paint(alone, into: c2)
        // White and cyan on the rings where the twin has none.
        let white = RGB.white.packed, cyan = PlanetsInk.packed[Int(PlanetsInk.cyan)]
        var lit = 0
        for i in 0..<s.giant.n where s.giant.pFlag[i] & PlanetsPixel.ring != 0 {
            let k = Int(s.giant.pIdx[i])
            if (wa[k] == white || wa[k] == cyan) && wb[k] != wa[k] { lit += 1 }
        }
        #expect(lit >= 8, "\(lit) ring pixels lit by the wave")
        Self.run(s, seconds: PlanetsGiant.Wave.life)
        #expect(s.giant.waves.isEmpty)
    }

    /// The click storm (plan §5): 400 clicks at scattered points over 20 seconds leave it working — every
    /// list stays capped — and after a settle one more click on the sky still answers.
    @Test func aClickStormLeavesItWorking() {
        let s = PlanetsScene(size: Self.size, seed: 11)
        var rng = PlanetsDice(seed: 99)
        for f in 0..<240 {
            let clicks = (f + 1) * 400 / 240 - f * 400 / 240
            for _ in 0..<clicks { s.pointerClicked(x: rng.range(0, 576), y: rng.range(0, 373)) }
            s.update(dt: Self.dt)
            #expect(s.visitors.shooting.count <= PlanetsVisitors.shootingCap)
            #expect(s.visitors.flashes.count <= PlanetsVisitors.flashCap)
            #expect(s.giant.waves.count <= PlanetsGiant.waveCap)
        }
        s.pointerLeft()
        Self.run(s, seconds: 12)
        #expect(s.visitors.shooting.isEmpty || s.visitors.shooting.allSatisfy { $0.age < 1.2 })
        let before = s.visitors.shootingStars
        s.pointerClicked(x: 30, y: 30)
        #expect(s.visitors.shootingStars == before + 1)
    }

    // MARK: The secret clicks (VX-1100)

    /// A finger's wander round one spot, whole pixels, none more than three from the first.
    static let wander: [(Double, Double)] = [(0, 0), (2, -1), (-1, 2), (1, 1), (-2, -1), (0, 2), (2, 1), (-1, -2), (1, -1), (-2, 1)]

    /// `n` clicks round `p`, `gap` seconds of the scene's time apart, the first at once.
    static func tap(_ s: PlanetsScene, _ p: Vec2, times n: Int, gap: Double = 0.25, from k0: Int = 0) {
        for k in 0..<n {
            if k > 0 { run(s, seconds: gap) }
            let o = wander[(k0 + k) % wander.count]
            s.pointerClicked(x: p.x + o.0, y: p.y + o.1)
        }
    }

    /// A summoned figure's stars on screen now.
    static func screenStars(_ s: PlanetsScene, _ f: PlanetsConstellations.Summoned) -> [(x: Int, y: Int)] {
        let x0 = Double(Int(s.sky.panMid.rounded(.down)))
        return f.points.map { (x: Int($0.x - x0), y: Int($0.y)) }
    }

    /// Every star, with its flare's two-pixel reach, inside the frame.
    static func isWhole(_ stars: [(x: Int, y: Int)], _ size: PixelSize) -> Bool {
        stars.allSatisfy { $0.x >= 2 && $0.y >= 2 && $0.x + 2 < size.width && $0.y + 2 < size.height }
    }

    /// No star (with its flare) and no line of the figure on the giant or its rings.
    static func isClear(_ s: PlanetsScene, _ f: PlanetsConstellations.Summoned) -> Bool {
        let stars = screenStars(s, f)
        for p in stars {
            for k in -2...2 where s.giant.pixel(at: p.x + k, p.y) != nil || s.giant.pixel(at: p.x, p.y + k) != nil { return false }
        }
        for e in PlanetsFigure.library[f.figure].edges {
            let a = Vec2(Double(stars[e.0].x) + 0.5, Double(stars[e.0].y) + 0.5)
            let b = Vec2(Double(stars[e.1].x) + 0.5, Double(stars[e.1].y) + 0.5)
            for k in 0...64 {
                let p = Vec2.lerp(a, b, Double(k) / 64)
                if s.giant.pixel(at: Int(p.x.rounded(.down)), Int(p.y.rounded(.down))) != nil { return false }
            }
        }
        return true
    }

    static func boxCentre(_ stars: [(x: Int, y: Int)]) -> Vec2 {
        let xs = stars.map(\.x), ys = stars.map(\.y)
        return Vec2(Double(xs.min()! + xs.max()!) / 2, Double(ys.min()! + ys.max()!) / 2)
    }

    /// The tall frame a phone's page shows (390 × 844 points at 3×, four device pixels a scene pixel).
    static let phone = PixelSize(width: 293, height: 633)

    /// Five clicks in one place, a finger's wander apart: one of the hand-made figures forms centred there
    /// (within 2 px of the middle of the clicks), whole inside the frame and clear of the giant for its
    /// whole life as it drifts; it draws itself star by star, holds, fades, and is gone — at a wide frame
    /// and a phone's tall one.
    @Test(arguments: [(PixelSize(width: 576, height: 373), 0.12, 0.2), (PlanetsTests.phone, 0.5, 0.14)])
    func fiveClicksInOnePlaceFormAFigureThere(size: PixelSize, fx: Double, fy: Double) throws {
        let s = PlanetsScene(size: size, seed: 4)
        s.nextFigure = 1e9
        Self.run(s, seconds: 1)
        let p = Vec2((fx * Double(size.width)).rounded(.down) + 0.5, (fy * Double(size.height)).rounded(.down) + 0.5)
        Self.tap(s, p, times: 4)
        #expect(s.figures.summoned.isEmpty)
        Self.tap(s, p, times: 1, from: 4)
        try #require(s.figures.summoned.count == 1)
        let f = s.figures.summoned[0]
        let stars = Self.screenStars(s, f)
        let place = p + Vec2(0, 0.2) // the middle of the five clicks
        let centre = Self.boxCentre(stars)
        #expect(centre.distance(to: place) <= 2, "centred at \(centre), the clicks' middle \(place)")
        #expect(Self.isWhole(stars, size))
        #expect(Self.isClear(s, f))
        // It draws itself: the lit stars come one by one; then it holds, fades, and is gone.
        let c = ColorCanvas(size: size)
        var litSeen = Set<Int>()
        var life = 0.0
        while !s.figures.summoned.isEmpty, life < 60 {
            Self.run(s, seconds: 0.5)
            life += 0.5
            guard let g = s.figures.summoned.first else { break }
            #expect(Self.isWhole(Self.screenStars(s, g), size), "out of the frame at \(life) s")
            #expect(Self.isClear(s, g), "behind the giant at \(life) s")
            _ = Self.paint(s, into: c)
            let white = RGB.white.packed
            litSeen.insert(Self.screenStars(s, g).filter { c.pixels[$0.y * size.width + $0.x] == white }.count)
        }
        #expect(litSeen.count >= 3, "the stars lit by turns: \(litSeen.sorted())")
        let shortest = PlanetsConstellations.summonHold + PlanetsConstellations.summonFade
        #expect(life >= shortest && life <= shortest + 20, "it lived \(life) s")
        #expect(s.figures.summoned.isEmpty)
        print("planets fiveClicksInOnePlaceFormAFigureThere \(size.width)x\(size.height): figure \(f.figure), \(stars.count) stars, lived \(life) s")
    }

    /// The widest span between two of a figure's points, `scale` pixels to its box's unit (its aspect
    /// applied): the same however the figure is turned.
    static func span(_ figure: PlanetsFigure, scale: Double) -> Double {
        let pts = figure.points.map { Vec2($0.x * scale * figure.aspect.0, $0.y * scale * figure.aspect.1) }
        var most = 0.0
        for a in pts { for b in pts { most = max(most, a.distance(to: b)) } }
        return most
    }

    /// R-U1-2: the summoned figure is sized by the frame's short side. On a phone's tall frame it is about
    /// one and a half times what the scene's own scale gives (the rule the first build used on every
    /// frame), every hand-made figure, and five clicks there form one that large; on a wide frame its scale
    /// is the scene's own to the bit, so the figure is exactly the one built first.
    @Test func onATallFrameTheSummonedFigureIsLarger() throws {
        for size in [PixelSize(width: 576, height: 373), PixelSize(width: 288, height: 187),
                     PixelSize(width: 864, height: 559), PixelSize(width: 1000, height: 90), PixelSize(width: 9, height: 6)] {
            let f = PlanetsScene(size: size, seed: 3).figures
            #expect(f.summonUnit == f.unit, "\(size.width)x\(size.height): \(f.summonUnit) against \(f.unit)")
        }
        for size in [Self.phone, PixelSize(width: 195, height: 422)] {
            let f = PlanetsScene(size: size, seed: 3).figures
            let k = f.summonUnit / f.unit
            #expect(k > 1.5 && k < 1.6, "\(size.width)x\(size.height): \(k)×")
            // Every hand-made figure, untilted: its box against the box the scene's own scale gives it.
            for (i, figure) in PlanetsFigure.library.enumerated() {
                let shape = try #require(f.summonShape(i, scale: 1, tilt: 0))
                let xs = shape.stars.map(\.x), ys = shape.stars.map(\.y)
                let own = PlanetsConstellations.summonSize * f.unit
                let ownW = own * figure.aspect.0 * ((figure.points.map(\.x).max() ?? 0) - (figure.points.map(\.x).min() ?? 0))
                let ownH = own * figure.aspect.1 * ((figure.points.map(\.y).max() ?? 0) - (figure.points.map(\.y).min() ?? 0))
                let w = Double(xs.max()! - xs.min()!), h = Double(ys.max()! - ys.min()!)
                #expect(w >= 1.5 * ownW - 1 && h >= 1.5 * ownH - 1 && w <= 1.6 * ownW + 1 && h <= 1.6 * ownH + 1,
                        "\(size.width)x\(size.height) figure \(i): \(w) × \(h), the scene's own scale \(ownW) × \(ownH)")
            }
        }
        // Five clicks on a phone: the figure that forms, however it is turned, is the larger one.
        let s = PlanetsScene(size: Self.phone, seed: 9)
        s.nextFigure = 1e9
        Self.tap(s, Vec2(146.5, 88.5), times: 5)
        let g = try #require(s.figures.summoned.first)
        var span = 0.0
        for a in g.points { for b in g.points { span = max(span, a.distance(to: b)) } }
        let own = Self.span(PlanetsFigure.library[g.figure], scale: PlanetsConstellations.summonSize * s.figures.unit)
        #expect(span >= 1.45 * own, "\(span) px across, the scene's own scale \(own)")
        print("planets onATallFrameTheSummonedFigureIsLarger: \(s.figures.summonUnit / s.figures.unit)× on 293x633, figure \(g.figure) \(Int(span)) px across (the scene's own scale \(Int(own)))")
    }

    /// The inks at the middles of a figure's lines (those long enough to draw there), from the scene's own
    /// ink canvas after a draw.
    static func lineInks(_ s: PlanetsScene, figure: PlanetsFigure, points: [Vec2]) -> [UInt8] {
        let x0 = Double(Int(s.sky.panMid.rounded(.down)))
        return figure.edges.compactMap { e in
            let a = points[e.0], b = points[e.1]
            guard a.distance(to: b) > 8 else { return nil }
            let m = (a + b) * 0.5 + Vec2(0.5 - x0, 0.5)
            return s.canvas.get(Int(m.x.rounded(.down)), Int(m.y.rounded(.down)))
        }
    }

    /// R-U1-3: a summoned figure's lines are one step brighter than the sky's own: while both draw and hold,
    /// starMid where a sky figure's are starDim, in the same frame; through its fade they are never white
    /// and never dimmer than a sky figure's at the same point of its fade.
    @Test func theSummonedLinesAreAStepBrighter() throws {
        let s = PlanetsScene(size: Self.size, seed: 7)
        // Nothing else across the lines: no timed figure, shooting star, shower, comet or rocket.
        (s.nextFigure, s.nextShootingStar, s.nextShower, s.nextComet, s.nextRocket) = (1e9, 1e9, 1e9, 1e9, 1e9)
        Self.run(s, seconds: 1)
        try #require(s.autoFigure())
        let slot = s.figures.drawings[0].slot
        let box = s.figures.screenBox(slot: slot, pan: s.sky.panMid)
        // Five clicks on open sky on the other side of the frame from the sky's figure.
        Self.tap(s, Vec2(box.min.x > 288 ? 60.5 : 470.5, 40.5), times: 5)
        let g = try #require(s.figures.summoned.first)
        Self.run(s, seconds: 7)
        try #require(s.figures.drawings.first?.phase == 1 && s.figures.summoned.first?.drawing.phase == 1)
        let c = ColorCanvas(size: Self.size)
        _ = Self.paint(s, into: c)
        let sky = Self.lineInks(s, figure: s.figures.stars(slot: slot).figure, points: s.figures.stars(slot: slot).points)
        let mine = Self.lineInks(s, figure: PlanetsFigure.library[g.figure], points: s.figures.summoned[0].points)
        try #require(sky.count >= 3 && mine.count >= 3)
        #expect(sky.filter { $0 == PlanetsInk.starDim }.count * 4 >= sky.count * 3, "the sky's lines: \(sky)")
        #expect(mine.filter { $0 == PlanetsInk.starMid }.count * 4 >= mine.count * 3, "the summoned lines: \(mine)")
        #expect(!mine.contains(PlanetsInk.starDim))
        // Through its fade (while its lines still draw): starMid, then starDim — never white.
        var seen = Set<UInt8>()
        Self.run(s, seconds: PlanetsConstellations.summonHold - 6)
        while let f = s.figures.summoned.first, f.drawing.phase < 2 || f.drawing.phaseTime < 0.8 * f.drawing.fade {
            _ = Self.paint(s, into: c)
            if f.drawing.phase == 2 { seen.formUnion(Self.lineInks(s, figure: PlanetsFigure.library[f.figure], points: f.points)) }
            Self.run(s, seconds: 0.25)
        }
        #expect(seen.contains(PlanetsInk.starMid) && seen.contains(PlanetsInk.starDim), "\(seen.sorted())")
        #expect(!seen.contains(PlanetsInk.white) && !seen.contains(PlanetsInk.starFaint), "\(seen.sorted())")
        print("planets theSummonedLinesAreAStepBrighter: the sky's lines \(sky), the summoned \(mine), fading \(seen.sorted())")
    }

    /// The run is measured from its first click: four more within the radius of it count, even when they
    /// are farther than that from one another.
    @Test func theRunIsMeasuredFromItsFirstClick() {
        let s = PlanetsScene(size: Self.size, seed: 2)
        let p = Vec2(80.5, 70.5), r = PlanetsClickRun.radius - 0.5
        s.pointerClicked(x: p.x, y: p.y)
        for (dx, dy) in [(r, 0.0), (-r, 0.0), (0.0, r), (0.0, -r)] {
            Self.run(s, seconds: 0.25)
            s.pointerClicked(x: p.x + dx, y: p.y + dy)
        }
        #expect(s.figures.summoned.count == 1)
    }

    /// Four clicks in one place summon nothing, and following them drew no number: the secret's own dice
    /// are where a fresh scene's are.
    @Test func fourClicksSummonNothingAndDrawNoNumber() {
        let s = PlanetsScene(size: Self.size, seed: 8)
        Self.tap(s, Vec2(90.5, 60.5), times: 4)
        #expect(s.run.count == 4)
        Self.run(s, seconds: 10)
        #expect(s.figures.summoned.isEmpty && s.visitors.liftOffs.isEmpty)
        var a = s.secretDice, b = PlanetsDice(seed: PlanetsScene.secretSeed(8))
        #expect(a.next() == b.next())
    }

    /// Five clicks a little farther apart than the radius, each a new place: nothing.
    @Test func fiveClicksOverSeveralPlacesSummonNothing() {
        let s = PlanetsScene(size: Self.size, seed: 3)
        for k in 0..<12 {
            s.pointerClicked(x: 40.5 + Double(k) * (PlanetsClickRun.radius + 1.5), y: 50.5)
            Self.run(s, seconds: 0.25)
        }
        // Back and forth between two places.
        for k in 0..<12 {
            s.pointerClicked(x: k % 2 == 0 ? 60.5 : 90.5, y: 300.5)
            Self.run(s, seconds: 0.25)
        }
        #expect(s.figures.summoned.isEmpty && s.visitors.liftOffs.isEmpty && s.run.count == 1)
    }

    /// A quiet spell ends the run: four clicks, a pause past the spell, one more — nothing; four more in
    /// the new run make it five — the figure. Clicks just inside the spell keep the run going.
    @Test func aQuietSpellStartsOver() {
        let s = PlanetsScene(size: Self.size, seed: 5)
        let p = Vec2(70.5, 90.5)
        Self.tap(s, p, times: 4)
        Self.run(s, seconds: PlanetsClickRun.spell + 0.25)
        #expect(s.run.count == 0)
        Self.tap(s, p, times: 1)
        #expect(s.figures.summoned.isEmpty && s.run.count == 1)
        Self.tap(s, p, times: 3, from: 1)
        #expect(s.figures.summoned.isEmpty)
        Self.tap(s, p, times: 1, from: 4)
        #expect(s.figures.summoned.count == 1)
        // Slow clicks, each a little inside the spell: still a run.
        let t = PlanetsScene(size: Self.size, seed: 5)
        Self.tap(t, p, times: 5, gap: PlanetsClickRun.spell - 0.25)
        #expect(t.figures.summoned.count == 1)
    }

    /// Ten clicks in one place: the figure at the fifth, and at the tenth the scene's own rocket lifts off
    /// from the place (seen there at once, red, gathering speed out across the wider side of the sky, a
    /// trail of exhaust behind it, gone off the far side); and the count starts over — clicking straight on,
    /// the eleventh to fourteenth summon nothing, the fifteenth a second figure, the twentieth a second
    /// rocket — at a wide frame and a phone's tall one.
    @Test(arguments: [PixelSize(width: 576, height: 373), PlanetsTests.phone])
    func tenClicksLaunchTheRocketAndStartOver(size: PixelSize) throws {
        let p = Vec2(Double(size.width) * 0.3 + 0.5, Double(size.height) * 0.2 + 0.5)
        // Straight on from ten, no pause: the eleventh is the first of a new run.
        let q = PlanetsScene(size: size, seed: 6)
        Self.tap(q, p, times: 14)
        #expect(q.figures.summonedCount == 1 && q.visitors.summonedRockets == 1 && q.run.count == 4)
        Self.tap(q, p, times: 1, from: 14)
        #expect(q.figures.summonedCount == 2)
        Self.tap(q, p, times: 5, from: 15)
        #expect(q.visitors.summonedRockets == 2 && q.run.count == 0)
        // One rocket, watched.
        let s = PlanetsScene(size: size, seed: 6)
        s.nextRocket = 1e9
        Self.tap(s, p, times: 9)
        #expect(s.figures.summoned.count == 1 && s.visitors.liftOffs.isEmpty)
        Self.tap(s, p, times: 1, from: 9)
        try #require(s.visitors.liftOffs.count == 1)
        #expect(s.visitors.summonedRockets == 1 && s.run.count == 0)
        let r0 = s.visitors.liftOffs[0].rocket
        #expect(Vec2(r0.x, r0.y).distance(to: p) < 4, "it lifts off at \(r0.x), \(r0.y)")
        #expect(r0.dir > 0) // the wider side of the sky is to the right of a place at 0.3
        #expect(s.visitors.rocket == nil) // not the passing rocket's slot
        // A moment later it is on screen, red, and has left a trail.
        Self.run(s, seconds: 0.5)
        let c = ColorCanvas(size: size)
        _ = Self.paint(s, into: c)
        let r = s.visitors.liftOffs[0].rocket
        let red = PlanetsInk.packed[Int(PlanetsInk.rocketRed)]
        var reds = 0
        for y in max(0, Int(r.y) - 8)..<min(size.height, Int(r.y) + 8) {
            for x in max(0, Int(r.x) - 10)..<min(size.width, Int(r.x) + 10) where c.pixels[y * size.width + x] == red { reds += 1 }
        }
        #expect(reds >= 6, "\(reds) red pixels where the rocket is")
        #expect(s.visitors.motes.filter { $0.life > 0 }.count >= 20)
        // It gathers speed to two or three times the passing rocket's and is gone off the far side.
        Self.run(s, seconds: 3)
        #expect(s.visitors.liftOffs[0].v >= 50 * s.visitors.unit)
        var gone = 0.0
        while !s.visitors.liftOffs.isEmpty, gone < 30 { Self.run(s, seconds: 0.5); gone += 0.5 }
        #expect(s.visitors.liftOffs.isEmpty)
        print("planets tenClicksLaunchTheRocketAndStartOver \(size.width)x\(size.height): gone \(gone + 3.5) s after the tenth click")
    }

    /// The passing rocket's drawing as VX-1099 drew it, held here so that any change to it is seen, and its
    /// letters' inks.
    static let passingRocket: [String] = [
        ".rR............",
        ".rrR...........",
        "..WWWWWWWWrr...",
        ".gWWWWkkWWWrrr.",
        ".gWWWkcckWWWRrr",
        ".gwwwwkkwwwRrR.",
        "..wwwwwwwwRR...",
        ".rrR...........",
        ".rR............",
    ]
    static let passingInks: [Character: UInt8] = ["W": PlanetsInk.iceLit, "w": PlanetsInk.iceMid, "r": PlanetsInk.rocketRed,
                                                  "R": PlanetsInk.spotMid, "k": PlanetsInk.night0, "c": PlanetsInk.cyan,
                                                  "g": PlanetsInk.paleMid]

    /// How many of a drawing's inked cells are on the scene's ink canvas as drawn, placed at `ox`, `oy` and
    /// turned to fly left when `dir` < 0; and how many it has.
    static func onCanvas(_ s: PlanetsScene, cells: [UInt8], w: Int, h: Int, ox: Int, oy: Int, dir: Double) -> (Int, Int) {
        var hits = 0, all = 0
        for y in 0..<h {
            for x in 0..<w where cells[y * w + x] != 0 {
                all += 1
                if s.canvas.get(ox + (dir > 0 ? x : w - 1 - x), oy + y) == cells[y * w + x] { hits += 1 }
            }
        }
        return (hits, all)
    }

    /// R-U1-5: the summoned rocket is a drawing of its own — about twice the passing rocket's length and
    /// taller with it, in the scene's inks, with single-pixel detail no doubled-up small one could have
    /// (drawn at the scene's native pixel) — and, summoned, that drawing is what flies, its flame behind
    /// it, whole from top to bottom however near an edge she clicked; while the passing rocket, crossing
    /// the same sky, is the drawing it always was, pixel for pixel.
    @Test func theSummonedRocketIsItsOwnLongerDrawing() throws {
        #expect(PlanetsSprites.rocket == Self.passingRocket)
        #expect(PlanetsSprites.rocketCells == Self.passingRocket.flatMap { $0.map { Self.passingInks[$0] ?? 0 } })
        func extent(_ rows: [String]) -> (w: Int, h: Int) {
            let xs = rows.flatMap { r in r.enumerated().filter { $0.element != "." }.map(\.offset) }
            let ys = rows.enumerated().filter { $0.element.contains { $0 != "." } }.map(\.offset)
            return (xs.max()! - xs.min()! + 1, ys.max()! - ys.min()! + 1)
        }
        let small = extent(PlanetsSprites.rocket), big = extent(PlanetsSprites.liftOff)
        let long = Double(big.w) / Double(small.w), tall = Double(big.h) / Double(small.h)
        #expect(long >= 1.8 && long <= 2.3, "\(big.w) px long against \(small.w)")
        #expect(tall >= 1.6 && tall <= 2.3, "\(big.h) px tall against \(small.h)")
        #expect(PlanetsSprites.liftOff.allSatisfy { $0.count == PlanetsSprites.liftOffW })
        let all = PlanetsSprites.liftOffCells + PlanetsSprites.liftOffFlameCells.flatMap { $0 }
        #expect(all.allSatisfy { Int($0) < PlanetsInk.count })
        #expect(PlanetsSprites.liftOffFlameCells.allSatisfy { $0.count == PlanetsSprites.liftOffFlameW * PlanetsSprites.liftOffFlameH })
        // A cell unlike all four of its neighbours (the porthole's glint): no doubled-up drawing has one.
        let (cw, ch, cells) = (PlanetsSprites.liftOffW, PlanetsSprites.liftOffH, PlanetsSprites.liftOffCells)
        var lone = 0
        for y in 1..<(ch - 1) {
            for x in 1..<(cw - 1) where cells[y * cw + x] != 0 {
                let v = cells[y * cw + x]
                if cells[y * cw + x - 1] != v, cells[y * cw + x + 1] != v, cells[(y - 1) * cw + x] != v, cells[(y + 1) * cw + x] != v { lone += 1 }
            }
        }
        #expect(lone >= 1)

        // In the sky: a passing rocket crossing, and ten clicks at the very top edge.
        let s = PlanetsScene(size: Self.size, seed: 6)
        (s.nextShootingStar, s.nextShower, s.nextComet, s.nextRocket, s.nextFigure) = (1e9, 1e9, 1e9, 1e9, 1e9)
        var d = PlanetsDice(seed: 1)
        s.visitors.launchRocket(dice: &d)
        Self.run(s, seconds: 6)
        let passing = try #require(s.visitors.rocket)
        try #require(passing.x > 20 && passing.x < 556)
        Self.tap(s, Vec2(380.5, 1.5), times: 10)
        try #require(s.visitors.liftOffs.count == 1)
        var frames = 0
        let c = ColorCanvas(size: Self.size)
        while !s.visitors.liftOffs.isEmpty, frames < 200 {
            Self.run(s, seconds: Self.dt)
            frames += 1
            _ = Self.paint(s, into: c)
            guard let r2 = s.visitors.liftOffs.first else { break }
            let oy = Int((r2.rocket.y + s.visitors.rocketBob(r2.rocket)).rounded(.down)) - PlanetsSprites.liftOffH / 2
            #expect(oy >= 0 && oy + PlanetsSprites.liftOffH <= Self.size.height, "rows \(oy)…\(oy + PlanetsSprites.liftOffH - 1)")
            guard frames == 12 else { continue }
            // A second after the tenth click: its own drawing where it flies, its flame behind it…
            let ox = Int(r2.rocket.x.rounded(.down)) - PlanetsSprites.liftOffW / 2
            let (hit, of) = Self.onCanvas(s, cells: PlanetsSprites.liftOffCells, w: PlanetsSprites.liftOffW, h: PlanetsSprites.liftOffH,
                                          ox: ox, oy: oy, dir: r2.rocket.dir)
            #expect(hit * 10 >= of * 9, "\(hit) of \(of) of its drawing's pixels on screen")
            var flame = 0
            for y in (oy + 6)...(oy + 10) {
                for k in 0...6 {
                    let x = r2.rocket.dir > 0 ? ox - k : ox + PlanetsSprites.liftOffW - 1 + k
                    let ink = s.canvas.get(x, y)
                    if ink == PlanetsInk.white || ink == PlanetsInk.gold || ink == PlanetsInk.tanHi || ink == PlanetsInk.tanLit { flame += 1 }
                }
            }
            #expect(flame >= 4, "\(flame) flame pixels behind it")
            // …and the passing rocket, pixel for pixel as it always was.
            if let p = s.visitors.rocket {
                let px = Int(p.x.rounded(.down)) - PlanetsSprites.rocketW / 2
                let py = Int((p.y + s.visitors.rocketBob(p)).rounded(.down)) - PlanetsSprites.rocketH / 2
                let cells = Self.passingRocket.flatMap { $0.map { Self.passingInks[$0] ?? 0 } }
                let (h2, of2) = Self.onCanvas(s, cells: cells, w: 15, h: 9, ox: px, oy: py, dir: p.dir)
                #expect(h2 == of2, "\(h2) of \(of2) of the passing rocket's pixels as drawn")
            } else {
                Issue.record("the passing rocket has gone")
            }
        }
        #expect(s.visitors.liftOffs.isEmpty)
        print("planets theSummonedRocketIsItsOwnLongerDrawing: \(big.w) × \(big.h) px against \(small.w) × \(small.h) (\(long)× long), gone after \(frames) frames")
    }

    /// One after another, never the same figure twice running.
    @Test func neverTheSameFigureTwiceRunning() {
        let s = PlanetsScene(size: Self.size, seed: 10)
        var picks: [Int] = []
        for _ in 0..<SoakLength.count(40, floor: 10) {
            Self.tap(s, Vec2(60.5, 60.5), times: 5)
            picks.append(s.figures.lastSummoned)
            Self.run(s, seconds: PlanetsClickRun.spell + 0.5)
        }
        #expect(zip(picks, picks.dropFirst()).allSatisfy { $0 != $1 }, "\(picks)")
        #expect(Set(picks).count >= min(picks.count, 6))
    }

    /// On the giant's face, and on its rings, a figure would be hidden: it forms in the nearest clear sky
    /// instead, whole and clear — wide and tall. (The clicks still do what they always did there.)
    @Test(arguments: [PixelSize(width: 576, height: 373), PlanetsTests.phone])
    func onTheGiantItFormsInTheNearestClearSky(size: PixelSize) throws {
        for (k, kind) in ["face", "ring"].enumerated() {
            let s = PlanetsScene(size: size, seed: 7)
            s.nextLightning = 1e9
            let want: (UInt8) -> Bool = kind == "face"
                ? { $0 & (PlanetsPixel.disc | PlanetsPixel.anyRing) == PlanetsPixel.disc }
                : { $0 & PlanetsPixel.ring != 0 && $0 & PlanetsPixel.disc == 0 }
            let at = try #require(Self.giantPixel(s, want))
            let p = Vec2(Double(at.x) + 0.5, Double(at.y) + 0.5)
            Self.tap(s, p, times: 5)
            #expect(kind == "face" ? s.visitors.lightning == 5 : s.giant.waves.count == 5)
            try #require(s.figures.summoned.count == 1, "\(kind)")
            let f = s.figures.summoned[0]
            let stars = Self.screenStars(s, f)
            #expect(Self.isWhole(stars, size), "\(kind)")
            #expect(Self.isClear(s, f), "\(kind)")
            let moved = Self.boxCentre(stars).distance(to: p)
            print("planets onTheGiantItFormsInTheNearestClearSky \(size.width)x\(size.height) \(kind) \(k): from \(at) to \(Self.boxCentre(stars)), \(Int(moved)) px")
        }
    }

    /// Near a corner, the figure comes in as far as it must to be whole, and no farther than it must.
    @Test(arguments: [PixelSize(width: 576, height: 373), PlanetsTests.phone])
    func nearACornerItIsWholeInsideTheFrame(size: PixelSize) throws {
        for p in [Vec2(1.5, 1.5), Vec2(Double(size.width) - 1.5, 1.5), Vec2(1.5, Double(size.height) - 1.5)] {
            let s = PlanetsScene(size: size, seed: 1)
            Self.tap(s, p, times: 5)
            try #require(s.figures.summoned.count == 1)
            let stars = Self.screenStars(s, s.figures.summoned[0])
            #expect(Self.isWhole(stars, size))
            // As near the corner as the margins allow: its nearest star is within a few pixels of an edge.
            let gapX = min(stars.map(\.x).min()!, size.width - 1 - stars.map(\.x).max()!)
            let gapY = min(stars.map(\.y).min()!, size.height - 1 - stars.map(\.y).max()!)
            #expect(gapX <= PlanetsConstellations.summonMargin + 8 && gapY <= PlanetsConstellations.summonMargin + 1, "\(gapX) \(gapY)")
        }
    }

    /// The secret keeps to itself: once a summoned figure has gone, the frame is the frame of the same
    /// scene, given the same clicks, where the run was broken off just before the fifth.
    @Test func theSecretLeavesTheRestOfTheSkyAsItWas() {
        let s = PlanetsScene(size: Self.size, seed: 12), t = PlanetsScene(size: Self.size, seed: 12)
        let p = Vec2(100.5, 80.5)
        for u in [s, t] { Self.tap(u, p, times: 4) }
        Self.run(s, seconds: 0.25); Self.run(t, seconds: 0.25)
        t.run = PlanetsClickRun() // the twin's run is forgotten: its fifth click is a first
        for u in [s, t] { u.pointerClicked(x: p.x, y: p.y) }
        #expect(s.figures.summoned.count == 1 && t.figures.summoned.isEmpty)
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 2); Self.run(t, seconds: 2)
        #expect(Self.paint(s, into: c) != Self.paint(t, into: c2))
        Self.run(s, seconds: 40); Self.run(t, seconds: 40)
        #expect(s.figures.summoned.isEmpty)
        #expect(Self.paint(s, into: c) == Self.paint(t, into: c2))
    }

    /// A storm of clicks in one place (four hundred in twenty seconds, then the soak's burst of twenty at
    /// once) stays bounded: a few figures at most, two rockets at most; and it all clears away.
    @Test func aStormInOnePlaceStaysBounded() {
        let s = PlanetsScene(size: Self.size, seed: 11)
        let p = Vec2(200.5, 60.5)
        var most = (figures: 0, rockets: 0)
        for f in 0..<240 {
            let clicks = (f + 1) * 400 / 240 - f * 400 / 240
            for k in 0..<clicks { s.pointerClicked(x: p.x + Self.wander[k].0, y: p.y + Self.wander[k].1) }
            s.update(dt: Self.dt)
            most = (max(most.figures, s.figures.summoned.count), max(most.rockets, s.visitors.liftOffs.count))
        }
        for _ in 0..<20 { s.pointerClicked(x: p.x, y: p.y) }
        most = (max(most.figures, s.figures.summoned.count), max(most.rockets, s.visitors.liftOffs.count))
        #expect(most.figures <= PlanetsConstellations.summonCap + 1 && most.rockets <= PlanetsVisitors.liftOffCap)
        #expect(s.figures.summonedCount >= 40 && s.visitors.summonedRockets >= 40)
        #expect(s.visitors.motes.allSatisfy { $0.p.isFinite })
        s.pointerLeft()
        Self.run(s, seconds: 60)
        #expect(s.figures.summoned.isEmpty && s.visitors.liftOffs.isEmpty)
        print("planets aStormInOnePlaceStaysBounded: \(s.figures.summonedCount) figures and \(s.visitors.summonedRockets) rockets summoned, at most \(most.figures) and \(most.rockets) at once")
    }

    /// Runs of ten at every size from the smallest the web allows up (and the Mac's odd ones): the centre,
    /// the corners, the giant's face; nothing traps, every list stays capped, and where a figure has room
    /// it is whole inside the frame.
    @Test(arguments: [PixelSize(width: 64, height: 64), PixelSize(width: 64, height: 120), PixelSize(width: 120, height: 64),
                      PixelSize(width: 80, height: 80), PixelSize(width: 96, height: 64), PlanetsTests.phone,
                      PixelSize(width: 195, height: 422), PixelSize(width: 576, height: 373), PixelSize(width: 1000, height: 90),
                      PixelSize(width: 1600, height: 1000), PixelSize(width: 1, height: 1), PixelSize(width: 9, height: 6),
                      PixelSize(width: 40, height: 300), PixelSize(width: 400, height: 500), PixelSize(width: 120, height: 160)])
    func runsOfClicksNeverTrap(size: PixelSize) {
        let s = PlanetsScene(size: size, seed: 13)
        let c = ColorCanvas(size: size)
        let w = Double(size.width), h = Double(size.height)
        var places = [Vec2(w / 2, h / 2), Vec2(0, 0), Vec2(w - 0.01, h - 0.01), Vec2(w - 0.01, 0), Vec2(0, h - 0.01)]
        if let face = Self.giantPixel(s, { $0 & PlanetsPixel.disc != 0 }) { places.append(Vec2(Double(face.x), Double(face.y))) }
        for p in places {
            Self.tap(s, p, times: 10, gap: 0.1)
            for f in s.figures.summoned where size.width >= 64 && size.height >= 64 {
                #expect(Self.isWhole(Self.screenStars(s, f), size), "\(size.width)x\(size.height) at \(p)")
            }
            Self.run(s, seconds: 3)
            _ = Self.paint(s, into: c)
            #expect(s.figures.summoned.count <= PlanetsConstellations.summonCap + 1)
            #expect(s.visitors.liftOffs.count <= PlanetsVisitors.liftOffCap)
            #expect(s.visitors.motes.allSatisfy { $0.p.isFinite })
        }
        Self.run(s, seconds: 30)
        _ = Self.paint(s, into: c)
        if size.width >= 64 && size.height >= 64 { #expect(s.figures.summonedCount == places.count) }
    }

    // MARK: Light on the machine

    /// The frame's cost at the Pro's size, update and draw together, in release: the best of five passes
    /// of 60 frames each (the best, so a busy machine running other suites does not make it flake).
    @Test func aFrameIsLight() {
        let s = PlanetsScene(size: Self.size, seed: 1)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 1)
        let c = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 30, hand: &hand)
        var best = Double.infinity
        for _ in 0..<5 {
            let t0 = DispatchTime.now().uptimeNanoseconds
            for _ in 0..<60 {
                hand?.advance(dt: Self.dt) { e in
                    switch e {
                    case let .moved(x, y): s.pointerMoved(x: x, y: y)
                    case let .clicked(x, y): s.pointerClicked(x: x, y: y)
                    case .left: s.pointerLeft()
                    }
                }
                s.update(dt: Self.dt)
                s.draw(into: c)
            }
            let per = Double(DispatchTime.now().uptimeNanoseconds - t0) / 60 / 1e6
            best = min(best, per)
        }
        print(String(format: "planets aFrameIsLight: %.3f ms a frame at 576x373 (best of five)", best))
        if SoakLength.provesBars { #expect(best < 1.0, "\(best) ms a frame") }
    }
}
