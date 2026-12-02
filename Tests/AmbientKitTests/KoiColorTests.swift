import Foundation
import Testing
@testable import AmbientKit

// koi-color: the koi pond in colour pixel art (plan §6 row 2; reworked as VX-1035's S9 into a garden pond
// with a bank, pad clusters and animals). Determinism, the palette, sizes, burn-in by luminance at noon,
// dusk and night, the hand — a click (food), a click storm, a moving pointer, a resting one — and the
// pond's own life: the frog, the turtle, the ducks, the baby koi, the blooms.

@Suite struct KoiColorTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    /// A pond with its hour pinned (the scene otherwise follows the host's clock).
    static func pond(_ size: PixelSize = KoiColorTests.size, seed: UInt64, hour: Double = 13) -> KoiColorPond {
        let s = KoiColorPond(size: size, seed: seed)
        s.hourOverride = hour
        return s
    }

    static func paint(_ s: KoiColorPond, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: KoiColorPond, seconds: Double, hand: inout WanderPointer?) {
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

    static func koiNear(_ s: KoiColorPond, _ p: Vec2, within r: Double) -> Int {
        s.pond.koi.filter { $0.head.distance(to: p) < r }.count
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "koi-color")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(KoiColorPond.self))
        #expect(KoiColorPond.isColor)
        // The pond under it is the koi scene's own, from the same seed: the same koi, the same pads.
        let colour = KoiColorPond(size: Self.size, seed: 21), koi = KoiPond(size: Self.size, seed: 21)
        #expect(colour.pond.koi.map(\.head) == koi.koi.map(\.head))
        #expect(colour.pond.pads.map(\.position) == koi.pads.map(\.position))
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = Self.pond(seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "koi-color", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "koi-color")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 12) // colour, not the 1-bit dither
    }

    /// Indexed pixel art: whatever is on screen — clouds, a shower, the hand, the dragonfly — every pixel
    /// is one of the palette's inks, so there are never more colours than inks.
    @Test func everyPixelIsAnInkOfThePalette() {
        let s = Self.pond(seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        for minute in 0..<6 {
            if minute == 3 { s.nextShower = 0 }
            if minute == 4 { s.hourOverride = 19.2; s.life.ducks.next = 0 }
            if minute == 5 { s.hourOverride = 23 }
            Self.run(s, seconds: 60, hand: &hand)
            let px = Self.paint(s, into: c)
            let inks = Set(s.palette.colors.map(\.packed))
            #expect(px.allSatisfy { inks.contains($0) })
            #expect(Set(px).count <= Ink.count)
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = Self.pond(size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        Self.run(s, seconds: SoakLength.seconds(600), hand: &hand)
        _ = Self.paint(s, into: c)
        let w = Double(size.width), h = Double(size.height)
        for k in s.pond.koi {
            #expect(k.head.isFinite)
            #expect(k.head.x > -0.3 * k.length && k.head.x < w + 0.3 * k.length)
            #expect(k.head.y > -0.3 * k.length && k.head.y < h + 0.3 * k.length)
        }
        #expect(s.dragonfly.position.isFinite)
        #expect(s.pond.ripples.count < 200)
        #expect(s.life.frog.position.isFinite && s.life.turtle.position.isFinite && s.life.fryCentre.isFinite)
        #expect(s.life.fry.allSatisfy { $0.p.isFinite })
        // The garden is there at every size: a bank, pad clusters, somewhere for the frog and the turtle.
        #expect(!s.bank.runs.isEmpty && s.flora.pads.count >= 12 && !s.flora.seats.isEmpty && !s.bank.islands.isEmpty)
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps coming to rest; at
    /// noon, at dusk (the amber light, the first fireflies) and at night (the lantern lit).
    @Test(arguments: SoakLength.some([0, 1, 2, 3]))
    func nothingBrightStaysStill(arm: Int) {
        let withHand = arm == 1
        let hour = [13.0, 13, 19.1, 23.5][arm]
        let size = PixelSize(width: 288, height: 187)
        let s = Self.pond(size, seed: 3, hour: hour)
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
        print("koi-color nothingBrightStaysStill(hour \(hour)\(withHand ? ", hand" : "")): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The hand

    @Test func aMovingPointerIsTheDragonfly() {
        let s = Self.pond(seed: 7)
        var none: WanderPointer?
        Self.run(s, seconds: 5, hand: &none)
        #expect(!s.dragonfly.present) // it does not visit while the scene is new
        // A slow circle round the middle: the dragonfly comes in and keeps to the pointer.
        var p = Vec2.zero
        for i in 0..<(12 * 6) {
            let a = Double(i) / 12 * 0.9
            p = Vec2(288 + cos(a) * 110, 186 + sin(a) * 80)
            s.pointerMoved(x: p.x, y: p.y)
            s.update(dt: Self.dt)
        }
        #expect(s.dragonfly.mode == .following)
        #expect(s.dragonfly.position.distance(to: p) < 16 * s.unit)
    }

    /// A click is a pinch of food: rings, a splash, pellets on the water — and the koi rush over, mouths
    /// open, and eat them.
    @Test func aClickDropsFoodTheKoiRushToAndEat() {
        let s = Self.pond(seed: 11)
        var none: WanderPointer?
        Self.run(s, seconds: 10, hand: &none)
        let k = s.pond.koi.min { $0.depth < $1.depth }!
        var p = k.head + k.forward * (1.2 * k.length)
        if s.bank.distance(p) < 12 * s.unit { p = s.openWater(clear: 30) }
        let ripplesBefore = s.pond.ripples.count
        s.pointerClicked(x: p.x, y: p.y)
        let pellets = { s.pond.leaves.filter { $0.id >= KoiColorPond.pelletBase }.count }
        #expect(s.pond.ripples.count >= ripplesBefore + 2)
        #expect(!s.drops.isEmpty && !s.splashes.isEmpty)
        #expect(pellets() >= 3)
        Self.run(s, seconds: 0.5, hand: &none)
        #expect(s.pond.koi.contains { ($0.interestLeaf ?? 0) >= KoiColorPond.pelletBase }) // one is on its way
        var mouths = false
        for _ in 0..<(12 * 25) {
            s.update(dt: Self.dt)
            mouths = mouths || s.pond.koi.enumerated().contains { s.mouthOpen($0.offset, $0.element) }
        }
        #expect(s.eaten >= 2, "pellets eaten: \(s.eaten)")
        #expect(mouths)
        #expect(s.drops.isEmpty)
        // What is not eaten sinks; nothing is left on the water.
        Self.run(s, seconds: 45, hand: &none)
        #expect(pellets() == 0)
    }

    /// Plan §5's click storm: 400 clicks at scattered points across 20 simulated seconds leave it working.
    /// Every list stays bounded — rings: past 70 the oldest fade, and never more than `ringLimit` (120),
    /// where only the faintest (a ring all but gone) makes room; pellets: 18 afloat plus those dissolving;
    /// drops 40; splashes 5; bubbles 14 — and no click ever takes a living ring off the water. RED ON THE
    /// OLD CODE (run 2026-11-22 against main's koi-color, this storm and this per-click check): 386 of the
    /// 400 clicks took living rings off the water — it trimmed `pond.ripples` with `removeFirst` past 60.
    /// Then, after a settle, one more click still answers.
    @Test func aClickStormLeavesItWorking() {
        func storm() -> KoiColorPond {
            let s = Self.pond(seed: 5)
            var none: WanderPointer?
            Self.run(s, seconds: 8, hand: &none)
            var rng = SplitMix64(seed: 99)
            var clicks = 0
            for step in 0..<(20 * 12) {
                while clicks < (step + 1) * 400 / (20 * 12) {
                    clicks += 1
                    let before = s.pond.ripples.count
                    s.pointerClicked(x: rng.range(0, Double(Self.size.width)), y: rng.range(0, Double(Self.size.height)))
                    #expect(s.pond.ripples.count >= before + 2, "a click took rings off the water")
                }
                s.update(dt: Self.dt)
                #expect(s.pond.ripples.count <= KoiColorPond.ringLimit, "rings: \(s.pond.ripples.count)")
                #expect(s.pond.leaves.count < 90, "leaves and pellets: \(s.pond.leaves.count)")
                #expect(s.drops.count <= 40 && s.splashes.count <= 5 && s.life.bubbles.count <= KoiColorPond.bubbleCap)
            }
            #expect(clicks == 400)
            // What the limit ended was already all but invisible (strength × life left).
            #expect(s.faintestCut < 0.15, "the limit ended a ring still at \(s.faintestCut)")
            print("koi-color aClickStormLeavesItWorking: the faintest ring the limit ended was at \(s.faintestCut)")
            Self.run(s, seconds: 40, hand: &none)
            return s
        }
        let a = storm(), b = storm()
        let ca = ColorCanvas(size: Self.size), cb = ColorCanvas(size: Self.size)
        #expect(Self.paint(a, into: ca) == Self.paint(b, into: cb)) // the same storm, the same pond
        #expect(a.pond.ripples.count < 30 && a.pond.leaves.count < 12)
        for k in a.pond.koi { #expect(k.head.isFinite) }
        let p = a.openWater(clear: 30)
        _ = b.openWater(clear: 30) // keep the twins' dice in step
        let eatenBefore = a.eaten
        a.pointerClicked(x: p.x, y: p.y)
        b.pointerMoved(x: p.x, y: p.y)
        var none: WanderPointer?
        Self.run(a, seconds: 0.5, hand: &none)
        Self.run(b, seconds: 0.5, hand: &none)
        let fa = Self.paint(a, into: ca), fb = Self.paint(b, into: cb)
        #expect(zip(fa, fb).filter { $0 != $1 }.count > 60) // the rings and the food are on the water
        Self.run(a, seconds: 25, hand: &none)
        #expect(a.eaten > eatenBefore) // and the koi still come and eat
    }

    /// A pointer at rest is the dragonfly settled low over the water, tapping; the koi take it for food,
    /// come and nose at it, and lunge.
    @Test(arguments: SoakLength.some([UInt64(8), 15, 31]))
    func aRestingPointerDrawsKoiIn(seed: UInt64) {
        let fed = Self.pond(seed: seed), left = Self.pond(seed: seed)
        var none: WanderPointer?
        Self.run(fed, seconds: 20, hand: &none)
        Self.run(left, seconds: 20, hand: &none)
        let p = Vec2(0.55 * Double(Self.size.width), 0.45 * Double(Self.size.height))
        fed.pointerMoved(x: p.x, y: p.y)
        var nearFed = 0, nearLeft = 0, lunges = 0
        var lured = false
        for second in 0..<40 {
            if second == 4 { fed.pointerLeft() } // the Director says so after four still seconds
            let before = fed.ignoreUntil
            Self.run(fed, seconds: 1, hand: &none)
            Self.run(left, seconds: 1, hand: &none)
            lunges += zip(before, fed.ignoreUntil).filter { $0 != $1 }.count
            lured = lured || fed.lurePoint != nil
            guard second >= 10 else { continue }
            nearFed += Self.koiNear(fed, p, within: 0.12 * Double(Self.size.width))
            nearLeft += Self.koiNear(left, p, within: 0.12 * Double(Self.size.width))
        }
        print("koi-color aRestingPointerDrawsKoiIn(\(seed)): koi-seconds near the rest \(nearFed) fed vs \(nearLeft) left alone, \(lunges) lunges")
        #expect(lured)
        // Over the last 30 s, on average well over a koi within a body length or so of it — at least
        // twice as many as come by when nobody is there.
        #expect(nearFed >= 40 && nearFed >= 2 * nearLeft, "koi near the rest: \(nearFed) fed vs \(nearLeft) left alone")
        #expect(lunges >= 2)
        // Once it lifts off by itself the koi go back to their own business.
        Self.run(fed, seconds: 60, hand: &none)
        #expect(fed.lurePoint == nil)
        #expect(!fed.pond.koi.contains { $0.interestLeaf == KoiColorPond.lureID })
        #expect(!fed.pond.leaves.contains { $0.id == KoiColorPond.lureID })
    }

    // MARK: Left alone

    /// The tenth minute is not the first: over an hour the dragonfly visits and perches, clouds pass and
    /// a shower rings the pond.
    @Test func leftAloneTheDayTurns() {
        let s = Self.pond(PixelSize(width: 288, height: 187), seed: 2)
        var visited = false, perched = false, rained = false, clouded = false, sunny = false
        for _ in 0..<SoakLength.count(12 * 3600) {
            s.update(dt: Self.dt)
            visited = visited || s.dragonfly.present
            perched = perched || (s.dragonfly.mode == .perched && s.dragonfly.landed)
            rained = rained || s.rain > 0.8
            let sun = s.sun
            clouded = clouded || sun < 0.4
            sunny = sunny || sun > 0.95
        }
        #expect(s.pond.ripples.count < 200)
        guard SoakLength.provesBars else { return } // what an hour brings: release's
        #expect(visited && perched)
        #expect(rained)
        #expect(clouded && sunny)
        // And the animals had their hour: the frog hopped about, the ducks crossed, the turtle basked.
        #expect(s.life.frog.hops >= 20)
        #expect(s.life.ducks.crossings >= 5)
    }

    // MARK: The pond's life

    /// The frog sits on a pad big enough for it, and hops pad to pad (or plops in and swims to one).
    @Test func theFrogKeepsToThePads() {
        let s = Self.pond(seed: 4)
        #expect(s.life.frog.present)
        var sat = 0, leapt = 0, swam = 0
        for _ in 0..<SoakLength.count(12 * 600) {
            s.update(dt: Self.dt)
            let f = s.life.frog
            switch f.mode {
            case .sitting:
                sat += 1
                #expect(s.flora.seats.contains(f.pad))
                #expect(f.position.distance(to: s.flora.pads[f.pad].position) < 0.5)
            case .leaping: leapt += 1
            case .swimming:
                swam += 1
                #expect(s.bank.distance(f.position) > 0)
            }
        }
        if SoakLength.provesBars { // what ten minutes bring: release's
            #expect(s.life.frog.hops >= 12)
            #expect(sat > leapt && leapt > 0)
        }
        // A pointer brought down beside it sends it into the water.
        while s.life.frog.mode != .sitting { s.update(dt: Self.dt) }
        let at = s.life.frog.position
        s.pointerMoved(x: at.x + 3, y: at.y + 3)
        s.update(dt: Self.dt)
        #expect(s.life.frog.mode == .leaping && s.life.frog.plop)
        _ = swam
    }

    /// The ducks cross in a line, the mother first, the ducklings never left behind, and are gone.
    @Test func theDucksCrossInALine() {
        let s = Self.pond(seed: 9)
        s.life.ducks.next = 0
        var none: WanderPointer?
        Self.run(s, seconds: 1, hand: &none)
        #expect(s.life.ducks.active && (4...6).contains(s.life.ducks.ducklings.count))
        var seen = 0, worstGap = 0.0, wake = 0
        for _ in 0..<(12 * 200) where s.life.ducks.active {
            let before = s.pond.ripples.count
            s.update(dt: Self.dt)
            let d = s.life.ducks
            guard d.active else { break }
            if d.mother.x > 0, d.mother.y > 0, d.mother.x < s.bounds.x, d.mother.y < s.bounds.y {
                seen += 1
                #expect(s.bank.distance(d.mother) > 4 * s.unit) // she keeps to the water
                if s.pond.ripples.count > before { wake += 1 }
            }
            var lead = d.mother
            for k in d.ducklings {
                worstGap = max(worstGap, k.position.distance(to: lead))
                lead = k.position
            }
        }
        #expect(!s.life.ducks.active && s.life.ducks.crossings == 1)
        #expect(seen > 12 * 15) // a good while in the picture
        #expect(wake > 20)
        #expect(worstGap < 60 * s.unit, "a duckling fell \(worstGap) behind")
    }

    /// The turtle climbs out to bask on the flat stone, pulls its head in when the pointer comes near,
    /// and in time slips back into the water.
    @Test func theTurtleBasksAndHides() {
        let s = Self.pond(seed: 13)
        #expect(s.life.turtle.present)
        s.life.turtle.timer = 0
        var none: WanderPointer?
        var waited = 0.0
        while s.life.turtle.mode != .basking, waited < 240 {
            Self.run(s, seconds: 1, hand: &none)
            waited += 1
        }
        #expect(s.life.turtle.mode == .basking, "still \(s.life.turtle.mode) after \(waited) s")
        let isle = s.bank.islands[0]
        #expect(s.life.turtle.position.distance(to: isle.center) < 1)
        #expect(s.life.turtle.hidden <= 0)
        s.pointerMoved(x: isle.center.x + 10, y: isle.center.y)
        s.update(dt: Self.dt)
        #expect(s.life.turtle.hidden > 0)
        s.pointerLeft()
        // In time (its bask is 70–150 s) it slips back into the water, head out.
        waited = 0
        while s.life.turtle.mode == .basking, waited < 200 {
            Self.run(s, seconds: 1, hand: &none)
            waited += 1
        }
        #expect(s.life.turtle.mode == .swimming, "still basking after \(waited) s")
        #expect(s.life.turtle.hidden <= 0)
        // A few strokes later it is off the stone and out in the water.
        Self.run(s, seconds: 8, hand: &none)
        #expect(s.life.turtle.mode == .swimming)
        #expect(s.bank.distance(s.life.turtle.position) > 0)
    }

    /// The baby koi scatter from a splash and find each other again.
    @Test func theBabyKoiScatterAndRegroup() {
        let s = Self.pond(seed: 17)
        var none: WanderPointer?
        Self.run(s, seconds: 20, hand: &none)
        let spread = { s.life.fry.map { $0.p.distance(to: s.life.fryCentre) }.reduce(0, +) / Double(s.life.fry.count) }
        let calm = spread()
        #expect(calm < 16 * s.unit)
        let c = s.life.fryCentre
        s.pointerClicked(x: c.x, y: c.y)
        Self.run(s, seconds: 0.6, hand: &none)
        #expect(spread() > calm + 8 * s.unit)
        Self.run(s, seconds: 12, hand: &none)
        #expect(spread() < 18 * s.unit)
        #expect(s.life.fry.allSatisfy { $0.p.x > -20 && $0.p.y > -20 && $0.p.x < s.bounds.x + 20 && $0.p.y < s.bounds.y + 20 })
    }

    /// The lotus and water lilies open by day, on a slow breath of their own, and are shut at night.
    @Test func theBloomsOpenByDayAndShutAtNight() {
        let s = Self.pond(seed: 6, hour: 13)
        let blooms = s.flora.pads.indices.filter { s.flora.pads[$0].flower != nil }
        #expect(blooms.count >= 3)
        var opened = Set<Int>(), shut = Set<Int>()
        for _ in 0..<SoakLength.count(12 * 700) {
            s.update(dt: Self.dt)
            for i in blooms {
                if s.flora.pads[i].open > 0.9 { opened.insert(i) }
                if s.flora.pads[i].open < 0.1 { shut.insert(i) }
            }
        }
        if SoakLength.provesBars {
            #expect(opened.count == blooms.count) // each has had its turn
            #expect(shut.count == blooms.count)   // and none stays open
        }
        s.hourOverride = 23.5
        var none: WanderPointer?
        Self.run(s, seconds: 40, hand: &none)
        #expect(blooms.allSatisfy { s.flora.pads[$0].open < 0.02 })
    }

    /// Plan §5, "full, never empty": at twelve moments a minute apart, in every third of the picture
    /// something has moved within the second, and well over a tenth of the frame is something other
    /// than bare water.
    @Test func itIsFullNeverEmpty() {
        let s = Self.pond(seed: 7)
        let c = ColorCanvas(size: Self.size)
        var none: WanderPointer?
        let w = Self.size.width, h = Self.size.height
        for minute in 0..<SoakLength.count(12) {
            Self.run(s, seconds: 59, hand: &none)
            let a = Self.paint(s, into: c)
            let inks = Array(UnsafeBufferPointer(start: s.frame.px, count: w * h))
            Self.run(s, seconds: 1, hand: &none)
            let b = Self.paint(s, into: c)
            var moved = [0, 0, 0]
            for y in 0..<h {
                for x in 0..<w where a[y * w + x] != b[y * w + x] { moved[x * 3 / w] += 1 }
            }
            #expect(moved.allSatisfy { $0 > 40 }, "minute \(minute): moved \(moved)")
            let things = inks.filter { $0 > Ink.water5 && $0 != Ink.sand && $0 != Ink.sandDeep }.count
            #expect(things > w * h / 6, "minute \(minute): \(things) pixels of \(w * h) are not bare water")
        }
    }
}
