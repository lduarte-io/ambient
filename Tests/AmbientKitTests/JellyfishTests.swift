import Foundation
import Testing
@testable import AmbientKit

// jellyfish: deep water in colour pixel art (plan §6 row 12). Determinism, the palette, sizes, burn-in by
// luminance, the hand — the jellies drift away from the pointer, a click's pulse lights every jelly it
// passes, a moving pointer stirs up a wake and shows its stand-in — and the water changing when left alone.

@Suite struct JellyfishTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: JellyfishScene, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: JellyfishScene, seconds: Double, hand: inout WanderPointer?) {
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

    static func run(_ s: JellyfishScene, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// A jelly whose bell is inside the picture.
    static func onScreen(_ j: Jelly, _ s: JellyfishScene) -> Bool {
        j.pos.x > 0 && j.pos.x < s.bounds.x && j.pos.y > 0 && j.pos.y < s.bounds.y
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "jellyfish")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(JellyfishScene.self))
        #expect(JellyfishScene.isColor)
        // The first company: a lion's mane close by, moon jellies, every layer peopled.
        let s = JellyfishScene(size: Self.size, seed: 1)
        #expect(s.jellies.contains { $0.kind == .mane })
        #expect(s.jellies.filter { $0.kind == .moon }.count >= 4)
        for layer in 0..<3 { #expect(s.jellies.filter { $0.layer == layer }.count >= s.wanted[layer] - 1) }
        #expect(s.jellies.count >= 30)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = JellyfishScene(size: Self.size, seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "jellyfish", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "jellyfish")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 12) // colour, not the 1-bit dither
    }

    /// Pixel art: whatever is on screen — a pulse, the wake, a swarm — every pixel is one of the scene's
    /// own colours.
    @Test func everyPixelIsAColourOfThePalette() {
        let palette = JellyPalette.all
        #expect(palette.count <= 40)
        let s = JellyfishScene(size: Self.size, seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        for minute in 0..<6 {
            if minute == 2 { s.nextSwarm = 0 }
            Self.run(s, seconds: 60, hand: &hand)
            let px = Self.paint(s, into: c)
            let strays = px.filter { !palette.contains($0) }
            #expect(strays.isEmpty, "\(strays.count) pixels off the palette, e.g. \(String(strays.first ?? 0, radix: 16))")
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = JellyfishScene(size: size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        var seen = 0, samples = 0
        for _ in 0..<SoakLength.count(10) {
            Self.run(s, seconds: 60, hand: &hand)
            _ = Self.paint(s, into: c)
            for j in s.jellies {
                #expect(j.pos.isFinite)
                #expect(j.tentacles.allSatisfy { $0.nodes.allSatisfy(\.isFinite) })
            }
            let residents = s.jellies.filter { !$0.visitor }
            samples += residents.count
            seen += residents.filter { Self.onScreen($0, s) }.count
            #expect(residents.count == s.wanted.reduce(0, +))
            #expect(s.jellies.count <= JellyfishScene.jellyCap)
            #expect(s.pulses.count <= JellyfishScene.pulseCap * 2)
        }
        // The residents keep to the water in view (a newcomer swims in, a leaver swims out).
        if SoakLength.provesBars { #expect(Double(seen) / Double(samples) > 0.8, "residents in view \(seen) of \(samples)") }
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps clicking and resting.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = JellyfishScene(size: size, seed: 3)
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
        print("jellyfish nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The hand

    /// A pointer beside a jelly: the jelly drifts gently away — clearly further than it would have gone on
    /// its own, and never flung.
    @Test(arguments: [UInt64(4), 9, 21])
    func jelliesDriftAwayFromThePointer(seed: UInt64) throws {
        let pushed = JellyfishScene(size: Self.size, seed: seed), alone = JellyfishScene(size: Self.size, seed: seed)
        let mid = Vec2(Double(Self.size.width) / 2, Double(Self.size.height) / 2)
        let i = try #require(pushed.jellies.indices.filter { !pushed.jellies[$0].visitor && Self.onScreen(pushed.jellies[$0], pushed) }
            .min { pushed.jellies[$0].pos.distance(to: mid) < pushed.jellies[$1].pos.distance(to: mid) })
        let j = pushed.jellies[i], twin = alone.jellies[i]
        #expect(j.pos == twin.pos)
        // The pointer just to one side of the bell, circling a little (it is moving, so it stays).
        let spot = j.pos + Vec2(j.radius * 0.9, 0)
        var moved = 0.0
        for step in 0..<(12 * 8) {
            let a = Double(step) * 0.5
            pushed.pointerMoved(x: spot.x + cos(a) * 2, y: spot.y + sin(a) * 2)
            let before = j.pos
            pushed.update(dt: Self.dt)
            alone.update(dt: Self.dt)
            moved = max(moved, j.pos.distance(to: before) / Self.dt)
        }
        let away = j.pos.distance(to: spot), awayAlone = twin.pos.distance(to: spot)
        print("jellyfish jelliesDriftAwayFromThePointer(\(seed)): \(Int(away)) px from the pointer vs \(Int(awayAlone)) left alone; top speed \(Int(moved)) px/s")
        #expect(away > awayAlone + 8, "pushed \(away) vs alone \(awayAlone)")
        #expect(moved < 40 * pushed.unit, "flung at \(moved) px/s")
    }

    /// A click sends a ring of light out across the water; every jelly and comb jelly in view lights up as
    /// it passes, and so does the snow; the picture is brighter than the same water left alone.
    @Test func aClickSendsAPulseThatEveryJellyAnswers() {
        let s = JellyfishScene(size: Self.size, seed: 8), alone = JellyfishScene(size: Self.size, seed: 8)
        Self.run(s, seconds: 5)
        Self.run(alone, seconds: 5)
        let inView = s.jellies.filter { Self.onScreen($0, s) }
        #expect(inView.allSatisfy { $0.flash == 0 })
        s.pointerClicked(x: 200, y: 150)
        s.pointerLeft()
        #expect(s.pulses.count == 1)
        let id = s.pulses[0].id, life = s.pulses[0].life
        var snowLit = 0, brighter = 0, frames = 0
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        func light(_ px: [UInt32]) -> Double { px.reduce(0) { $0 + Double(RGB(packed: $1).luminance) } }
        var t = 0.0
        while t < life {
            Self.run(s, seconds: 0.5)
            Self.run(alone, seconds: 0.5)
            t += 0.5
            snowLit = max(snowLit, s.snow.lit.filter { $0 > 0.5 }.count)
            frames += 1
            if light(Self.paint(s, into: c)) > light(Self.paint(alone, into: c2)) { brighter += 1 }
        }
        #expect(s.pulses.isEmpty)
        #expect(inView.allSatisfy { $0.litBy == id }, "\(inView.filter { $0.litBy != id }.count) of \(inView.count) jellies never lit")
        #expect(!s.floorJellies.isEmpty && s.floorJellies.allSatisfy { $0.litBy == id })
        #expect(snowLit > 10)
        #expect(brighter * 4 >= frames * 3, "brighter in \(brighter) of \(frames) frames")
        // And the light fades: a little later every jelly is back to its own glow.
        Self.run(s, seconds: 5)
        #expect(s.jellies.allSatisfy { $0.flash < 0.1 })
    }

    /// A moving pointer stirs the water's own light — a wake of sparks — and is shown by a small bright
    /// mote where the hidden cursor is; once it has gone still both fade.
    @Test func aMovingPointerLeavesAWakeAndAStandIn() {
        let s = JellyfishScene(size: Self.size, seed: 2)
        Self.run(s, seconds: 3)
        #expect(s.sparks.alive == 0)
        // A slow pass across, two pixels a frame.
        var p = Vec2(120, 200)
        for _ in 0..<24 {
            p.x += 2
            s.pointerMoved(x: p.x, y: p.y)
            s.update(dt: Self.dt)
        }
        #expect(s.sparks.alive >= 6)
        let c = ColorCanvas(size: Self.size)
        _ = Self.paint(s, into: c)
        #expect(c.color(Int(p.x), Int(p.y)) == RGB(packed: JellyPalette.teal.rim))
        s.pointerLeft()
        Self.run(s, seconds: 3)
        #expect(s.sparks.alive == 0)
        #expect(s.hand == nil)
    }

    /// The click storm (plan §5): 400 clicks at scattered points over 20 seconds leave it working — the
    /// pulses stay a short list (at most twice `pulseCap`: past the cap the oldest fade out fast), the
    /// jellies stay under `jellyCap`, the sparks are a fixed pool — and after a settle one more click still
    /// answers: a fresh pulse goes out, the frames differ from the same water without it, and the jellies
    /// it reaches light up.
    @Test func aClickStormLeavesItWorking() {
        func stormed() -> JellyfishScene {
            let s = JellyfishScene(size: Self.size, seed: 11)
            var rng = SplitMix64(seed: 99)
            var most = 0
            for f in 0..<240 {
                let clicks = (f + 1) * 400 / 240 - f * 400 / 240
                for _ in 0..<clicks {
                    s.pointerClicked(x: rng.range(0, s.bounds.x), y: rng.range(0, s.bounds.y))
                    most = max(most, s.pulses.count)
                }
                s.update(dt: Self.dt)
                #expect(s.pulses.count <= JellyfishScene.pulseCap * 2)
                #expect(s.jellies.count <= JellyfishScene.jellyCap)
            }
            #expect(most <= JellyfishScene.pulseCap * 2)
            #expect(s.pulseIDs == 400)
            s.pointerLeft()
            Self.run(s, seconds: 12)
            #expect(s.pulses.isEmpty)
            return s
        }
        let s = stormed(), alone = stormed()
        s.pointerClicked(x: 288, y: 186)
        s.pointerLeft()
        #expect(s.pulses.count == 1)
        let id = s.pulses[0].id
        let c = ColorCanvas(size: Self.size), c2 = ColorCanvas(size: Self.size)
        var differ = 0
        for _ in 0..<6 {
            Self.run(s, seconds: 0.5)
            Self.run(alone, seconds: 0.5)
            if Self.paint(s, into: c) != Self.paint(alone, into: c2) { differ += 1 }
        }
        #expect(differ == 6)
        #expect(s.jellies.filter { $0.litBy == id }.count >= 5)
    }

    // MARK: Left alone

    /// Newcomers swim in from out of view and are not taken for gone before they arrive: a swarm of
    /// thimbles born below the bottom edge rises into the picture, and so do residents entering from below.
    @Test func aSwarmRisesIntoViewFromBelow() {
        let s = JellyfishScene(size: Self.size, seed: 5)
        s.nextSwarm = 0
        var most = 0
        for _ in 0..<60 {
            Self.run(s, seconds: 1)
            most = max(most, s.jellies.filter { $0.visitor && $0.kind == .thimble && Self.onScreen($0, s) }.count)
        }
        #expect(most >= 5, "at most \(most) thimbles in view")
        // A resident born below the bottom edge is still there a moment later.
        let j = s.makeJelly(.moon, layer: 0, at: Vec2(200, s.bounds.y + 30), heading: 0, visitor: false)
        j.hang()
        s.add(j)
        Self.run(s, seconds: 0.5)
        #expect(s.jellies.contains { $0 === j })
    }

    /// The tenth minute is not the first: over forty minutes a swarm of thimbles rises through, the
    /// shafts of light come and go, and jellies leave and newcomers arrive.
    @Test func leftAloneTheWaterChanges() {
        let s = JellyfishScene(size: PixelSize(width: 288, height: 187), seed: 2)
        var swarm = false
        var weakest = Double.infinity, strongest = 0.0
        var inStep = 0.0, outOfStep = 1.0
        var lowX = s.floorJellies.map(\.x), highX = lowX
        for step in 0..<SoakLength.count(12 * 60 * 40) {
            s.update(dt: Self.dt)
            guard step % 12 == 0 else { continue }
            for (i, f) in s.floorJellies.enumerated() {
                lowX[i] = min(lowX[i], f.x)
                highX[i] = max(highX[i], f.x)
            }
            inStep = max(inStep, s.syncPull)
            outOfStep = min(outOfStep, s.syncPull)
            swarm = swarm || s.jellies.contains { $0.visitor && $0.kind == .thimble }
            let light = s.water.shafts.reduce(0) { $0 + $1.strength }
            weakest = min(weakest, light)
            strongest = max(strongest, light)
        }
        #expect(s.jellies.count <= JellyfishScene.jellyCap)
        guard SoakLength.provesBars else { return } // what forty minutes bring: release's
        #expect(swarm)
        // The upside-down jellies shuffle about the sand rather than lie on one spot.
        #expect(zip(lowX, highX).allSatisfy { $1 - $0 > 20 }, "shuffled over \(zip(lowX, highX).map { $1 - $0 })")
        #expect(s.blooms >= 2, "\(s.blooms) blooms")
        #expect(s.arrivals >= 10, "\(s.arrivals) newcomers")
        #expect(strongest > 2 * weakest + 1)
        // The pulses fall into step and out of it again.
        #expect(inStep > 0.9 && outOfStep < 0.05, "pull ranged \(outOfStep)…\(inStep)")
    }
}
