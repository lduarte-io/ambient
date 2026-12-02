import Foundation
import Testing
@testable import AmbientKit

// starlings: the murmuration in colour over a wetland whose day passes (VX-1035 row N6). The flock is the
// 1-bit scene's own (pinned bird for bird), the hour directs it, the day is a pure function of the time
// stepped, the water mirrors the sky, nothing bright stays still, every pane size builds and runs, and a
// storm of clicks leaves it answering.

@Suite struct StarlingsTests {
    static let size = PixelSize(width: 576, height: 373)
    static let small = PixelSize(width: 288, height: 187)
    static let dt = 1.0 / 12

    static func paint(_ s: Starlings, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would.
    static func run(_ s: Starlings, seconds: Double, hand: inout WanderPointer?) {
        for _ in 0..<Int((seconds / dt).rounded()) {
            hand?.advance(dt: dt) { e in
                switch e {
                case let .moved(x, y): s.pointerMoved(x: x, y: y)
                case let .clicked(x, y): s.pointerClicked(x: x, y: y)
                case .left: s.pointerLeft()
                }
            }
            Director.advance(s, dt)
        }
    }

    static func run(_ s: Starlings, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    static func aloft(_ s: Starlings) -> Int {
        (0..<s.sim.flock.count).filter { s.sim.flock.state[$0] == Flock.aloft }.count
    }

    @Test func itIsRegisteredInColour() {
        #expect(SceneRegistry.type(named: "starlings") == Starlings.self)
        #expect(Starlings.isColor)
    }

    @Test func theSameSeedBuildsTheSameScene() {
        let a = Starlings(size: Self.size, seed: 11), b = Starlings(size: Self.size, seed: 11)
        let ca = ColorCanvas(size: Self.size), cb = ColorCanvas(size: Self.size)
        var ha: WanderPointer? = WanderPointer(size: Self.size, seed: 4), hb: WanderPointer? = WanderPointer(size: Self.size, seed: 4)
        for _ in 0..<40 {
            Self.run(a, seconds: 0.5, hand: &ha); Self.run(b, seconds: 0.5, hand: &hb)
            #expect(Self.paint(a, into: ca) == Self.paint(b, into: cb))
        }
        let other = Starlings(size: Self.size, seed: 12)
        Self.run(other, seconds: 20)
        #expect(Self.paint(other, into: cb) != Self.paint(a, into: ca))
    }

    // MARK: The flock is the 1-bit scene's

    /// With the day's direction off, every bird is where `murmuration`'s is, for the same seed and the
    /// same hand — exactly: this scene steps that scene's own simulation and paints it.
    @Test(arguments: SoakLength.some([UInt64(3), 7, 20]))
    func theFlockFliesAsTheOneBitScenesDoes(seed: UInt64) {
        let s = Starlings(size: Self.size, seed: seed)
        s.directs = false
        let m = Murmuration(size: Self.size, seed: seed)
        var hand = WanderPointer(size: Self.size, seed: seed)
        for _ in 0..<SoakLength.count(12 * 90) {
            hand.advance(dt: Self.dt) { e in
                switch e {
                case let .moved(x, y): s.pointerMoved(x: x, y: y); m.pointerMoved(x: x, y: y)
                case let .clicked(x, y): s.pointerClicked(x: x, y: y); m.pointerClicked(x: x, y: y)
                case .left: s.pointerLeft(); m.pointerLeft()
                }
            }
            Director.advance(s, Self.dt)
            Director.advance(m, Self.dt)
        }
        let a = s.sim.flock, b = m.flock
        #expect(a.count == b.count)
        var same = true
        for i in 0..<a.count where a.px[i] != b.px[i] || a.py[i] != b.py[i] || a.pz[i] != b.pz[i] || a.state[i] != b.state[i] {
            same = false
        }
        #expect(same)
        #expect(s.sim.hawk.position == m.hawk.position)
    }

    /// The hour directs the flock: down in the reeds at night, up at dusk, and the roost erupts at dawn.
    @Test func theHourDirectsTheFlock() {
        let s = Starlings(size: Self.size, seed: 5, phase: 0.86)
        s.setPhase(0.86)
        #expect(s.sim.mood == .perched)
        #expect(Self.aloft(s) < 6) // all down, but for one fluttering up for a look about
        Self.run(s, seconds: 40)
        #expect(Self.aloft(s) < 6) // the night holds them

        s.setPhase(0.57)
        #expect(s.sim.mood == .aloft)
        #expect(Self.aloft(s) > s.sim.flock.count * 9 / 10)
        Self.run(s, seconds: 60)
        #expect(Self.aloft(s) > s.sim.flock.count * 9 / 10) // and the dusk keeps them up

        // Night again, then the clock runs on into dawn: the roost goes up in waves.
        s.setPhase(0.99)
        #expect(Self.aloft(s) < 6)
        var counts: [Int] = []
        for _ in 0..<12 {
            Self.run(s, seconds: 10)
            counts.append(Self.aloft(s))
        }
        print("starlings dawn: aloft by 10 s from phase 0.99: \(counts)")
        #expect(counts.last! > s.sim.flock.count * 8 / 10)
        // By mid-morning the parties have gone and nothing of the flock is painted.
        s.setPhase(0.3)
        _ = Self.paint(s, into: ColorCanvas(size: Self.size))
        #expect(!s.partyShown.contains(true))
    }

    /// The day is the scene's own, a pure function of the time stepped: the same at 12 frames a second,
    /// at 60, and at 16x (the Director's frames of 1.33 s, sliced as it slices them), and round again
    /// after `dayLength`. (Never more than 1/15 s a call, as the Director promises: the 1-bit scene's
    /// wires are a spring that only holds still at that step.)
    @Test func theDayIsAPureFunctionOfTheTimeStepped() {
        let a = Starlings(size: Self.small, seed: 2), b = Starlings(size: Self.small, seed: 2)
        let seconds = SoakLength.seconds(100)
        for _ in 0..<Int(12 * seconds) { Director.advance(a, 1.0 / 12) }
        for _ in 0..<Int(60 * seconds) { Director.advance(b, 1.0 / 60) }
        #expect(abs(a.phase - b.phase) < 1e-6)
        #expect(abs(a.phase - (Starlings.openingPhase + seconds / Starlings.dayLength)) < 1e-6)
        guard SoakLength.provesBars else { return } // round again after a whole day: release's
        let c = Starlings(size: Self.small, seed: 2)
        let start = c.phase
        for _ in 0..<Int(Starlings.dayLength * 3 / 4) { Director.advance(c, 4.0 / 3) }
        #expect(abs(c.phase - start) < 1e-6)
    }

    // MARK: The picture

    /// The water mirrors the sky: every row of water shows a row of sky, further up the sky the nearer
    /// the water, and `reflect` puts a bird's mirror on the row that shows its sky.
    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 576, height: 373), PixelSize(width: 864, height: 559)])
    func theWaterMirrorsTheSky(size: PixelSize) {
        let s = Starlings(size: size, seed: 9)
        let land = s.land
        var last = land.waterY
        for y in land.waterY..<size.height {
            let src = land.mirrorSrc[y]
            #expect(src >= 0 && src < land.waterY)
            #expect(src <= last)
            last = src
            #expect(abs(land.reflect(Double(src)) - y) <= 3)
        }
        #expect(land.mirrorSrc[size.height - 1] <= 1)
        // And it is painted from it: at dusk the pool's rows are not one flat colour.
        s.setPhase(0.6)
        let c = ColorCanvas(size: size)
        let frame = Self.paint(s, into: c)
        let y = land.waterY + 3
        #expect(Set(frame[(y * size.width)..<((y + 1) * size.width)]).count > 3)
    }

    /// Full, never empty — by day too, with the flock away: over a minute of midday, with no hand,
    /// something moves in every third of the picture.
    @Test func middayIsNotEmpty() {
        let s = Starlings(size: Self.size, seed: 6, phase: 0.3)
        s.setPhase(0.3)
        let c = ColorCanvas(size: Self.size)
        var moved = [0, 0, 0]
        var before = Self.paint(s, into: c)
        for _ in 0..<30 {
            Self.run(s, seconds: 2)
            let now = Self.paint(s, into: c)
            for i in 0..<now.count where now[i] != before[i] { moved[(i % Self.size.width) * 3 / Self.size.width] += 1 }
            before = now
        }
        print("starlings midday: pixels changed per third over a minute: \(moved)")
        for third in moved { #expect(third > 20_000) }
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes — one whole day — no pixel is
    /// bright (luminance over 0.5) in more than ~60% of samples, left alone and under a hand.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = Self.small
        let s = Starlings(size: size, seed: 3)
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
        print("starlings nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    /// Every size the pane can reach, on both screens: it builds, runs under the hand and paints a
    /// picture with sky, water and reeds in it.
    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 288, height: 187), PixelSize(width: 490, height: 319),
                      PixelSize(width: 576, height: 373), PixelSize(width: 864, height: 559)])
    func itIsRightAtEverySize(size: PixelSize) {
        for phase in [0.05, 0.3, 0.6, 0.85] {
            let s = Starlings(size: size, seed: 21, phase: phase)
            var hand: WanderPointer? = WanderPointer(size: size, seed: 21)
            Self.run(s, seconds: SoakLength.seconds(20), hand: &hand)
            let c = ColorCanvas(size: size)
            let frame = Self.paint(s, into: c)
            #expect(Set(frame).count > 12)
            #expect(s.land.runs.count > 2 * (size.height - s.land.waterY) - 4) // water on every row below the far shore
            #expect(s.land.heads.count > size.width / 4)
            #expect(!s.land.posts.isEmpty)
        }
    }

    // MARK: The hand

    /// The pointer is the hawk, as in the 1-bit scene: it keeps with the pointer, it is painted there (a
    /// peregrine: slate, cream and a dark outline), and the air around it empties of starlings.
    @Test func thePointerIsTheHawk() {
        let s = Starlings(size: Self.size, seed: 8, phase: 0.57)
        s.setPhase(0.57)
        Self.run(s, seconds: 20)
        let f = s.sim.flock
        let r = s.sim.fearRadius * 0.6
        func near(_ p: Vec2) -> Int {
            (0..<f.count).filter { f.state[$0] == Flock.aloft && Vec2(f.sx[$0], f.sy[$0]).distance(to: p) < r }.count
        }
        var here = s.sim.centre
        s.pointerMoved(x: here.x, y: here.y)
        let before = near(s.sim.hawk.position)
        for _ in 0..<36 {
            here = Vec2.lerp(here, s.sim.centre, 0.2)
            s.pointerMoved(x: here.x, y: here.y)
            Director.advance(s, Self.dt)
        }
        #expect(s.sim.hawk.mode == .pointer)
        #expect(s.sim.hawk.position.distance(to: here) < 14 * s.unit)
        let left = near(s.sim.hawk.position)
        print("starlings hawk: \(before) birds near the pointer, \(left) after 3 s")
        #expect(before > f.count / 10)
        #expect(left * 4 <= before)
        // Painted there: the cream of its breast shows at the hawk and nowhere in the frame without it.
        let c = ColorCanvas(size: Self.size)
        let frame = Self.paint(s, into: c)
        let hp = s.sim.hawk.position
        var pale = 0
        for y in max(0, Int(hp.y) - 12)..<min(Self.size.height, Int(hp.y) + 12) {
            for x in max(0, Int(hp.x) - 12)..<min(Self.size.width, Int(hp.x) + 12) where RGB(packed: frame[y * Self.size.width + x]).luminance > 0.6 {
                pale += 1
            }
        }
        #expect(pale >= 3)
        // The hand goes: the hawk leaves.
        s.pointerLeft()
        Self.run(s, seconds: 12)
        #expect(!s.sim.hawk.isAbout)
    }

    /// The click storm (plan §5): 400 clicks at scattered points across 20 simulated seconds, in each
    /// hour that answers differently — the dusk flock in the air, the roost at night, the day with the
    /// flock away. Then, after a settle, one more click still answers (the frames after it differ from
    /// the same run without it; at night the roost goes up off the reeds; by day the ducks leave the
    /// water), and every list is bounded: the sim's pulses (8), the rings (12), the fowl (7).
    @Test(arguments: SoakLength.some([0.57, 0.86, 0.3]))
    func aClickStormLeavesItAnswering(phase: Double) {
        func storm(_ s: Starlings) {
            var r = SplitMix64(seed: 99)
            var clicks = 0
            for step in 0..<(12 * 20) {
                // 400 clicks over 240 steps: one or two a step.
                for _ in 0..<(step % 3 == 0 ? 1 : 2) where clicks < 400 {
                    s.pointerClicked(x: r.range(0, Double(Self.size.width)), y: r.range(0, Double(Self.size.height)))
                    clicks += 1
                }
                Director.advance(s, Self.dt)
                #expect(s.sim.pulses.count <= 8)
            }
            #expect(clicks == 400)
            s.pointerLeft() // the hand goes still, as the Director says after four seconds
        }
        let a = Starlings(size: Self.size, seed: 13, phase: phase), b = Starlings(size: Self.size, seed: 13, phase: phase)
        a.setPhase(phase); b.setPhase(phase)
        storm(a); storm(b)
        #expect(a.life.rings.count == 12 && a.life.fowl.count == 7 && a.life.parties.count == 3)
        #expect(a.sim.pulses.count <= 8)
        // The settle: long enough for the roost to be down again at night and the ducks back by day.
        Self.run(a, seconds: 75); Self.run(b, seconds: 75)
        let ca = ColorCanvas(size: Self.size), cb = ColorCanvas(size: Self.size)
        #expect(Self.paint(a, into: ca) == Self.paint(b, into: cb))
        if phase > 0.8 { #expect(Self.aloft(a) < 6) }
        let afloat = a.life.fowl.filter { $0.state == 0 }.count
        if phase < 0.5 { #expect(afloat > 0) }

        let p = Vec2(0.5 * Double(Self.size.width), Double(a.land.waterY) + 12 * a.unit) // on the pool
        a.pointerClicked(x: p.x, y: p.y)
        var differed = 0
        for _ in 0..<12 {
            Self.run(a, seconds: 0.25); Self.run(b, seconds: 0.25)
            if Self.paint(a, into: ca) != Self.paint(b, into: cb) { differed += 1 }
        }
        #expect(differed >= 10)
        #expect(a.life.rings.contains { $0.age < 4 })
        if phase > 0.8 {
            // The roost off the reeds.
            Self.run(a, seconds: 3)
            #expect(Self.aloft(a) > a.sim.flock.count / 3)
        }
        if afloat > 0 { #expect(a.life.fowl.filter { $0.state == 0 }.count == 0) } // the ducks off the water
        a.pointerLeft()
        // And it all comes back down.
        Self.run(a, seconds: 120)
        if phase > 0.8 { #expect(Self.aloft(a) < 6) }
        #expect(a.life.fowl.filter { $0.state == 0 }.count > 0)
    }
}
