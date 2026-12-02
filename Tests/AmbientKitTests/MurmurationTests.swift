import Foundation
import Testing
@testable import AmbientKit

/// A murmuration plus the canvas and frame to look at it with.
private final class Rig {
    let size: PixelSize
    let scene: Murmuration
    let canvas: Canvas
    let frame: UnsafeMutableBufferPointer<UInt8>

    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64) {
        self.size = size
        scene = Murmuration(size: size, seed: seed)
        canvas = Canvas(size: size)
        frame = .allocate(capacity: size.count)
        frame.initialize(repeating: 0)
    }

    deinit { frame.deallocate() }

    /// Steps exactly as the Director does: slices of at most 1/15 s.
    func run(_ seconds: Double, fps: Double = 12, each: ((Murmuration) -> Void)? = nil) {
        for _ in 0..<Int((seconds * fps).rounded()) {
            each?(scene)
            Director.advance(scene, 1 / fps)
        }
    }

    @discardableResult
    func render() -> [UInt8] {
        canvas.clear()
        scene.draw(into: canvas)
        canvas.dither(into: frame)
        return Array(frame)
    }

    /// Lets the flock get into the air and gather, whatever the seed opened on.
    func getAloft() {
        let s = scene
        for _ in 0..<(12 * 400) {
            if s.mood == .aloft, s.aloftCount == s.flock.count, s.moodTime > 25, s.moodLeft > 60 { return }
            if s.mood == .aloft, s.moodLeft <= 60 { s.moodLeft = 200 }
            Director.advance(s, 1.0 / 12)
        }
    }

    func aloft() -> [Int] { (0..<scene.flock.count).filter { scene.flock.state[$0] == Flock.aloft } }

    func count(within r: Double, of p: Vec2) -> Int {
        let f = scene.flock
        return aloft().filter { Vec2(f.sx[$0], f.sy[$0]).distance(to: p) < r }.count
    }

    /// How spread out the birds aloft are: the root-mean-square distance from their middle.
    func spread() -> Double {
        let f = scene.flock, ids = aloft()
        guard !ids.isEmpty else { return 0 }
        let c = ids.reduce(Vec2.zero) { $0 + Vec2(f.sx[$1], f.sy[$1]) } * (1 / Double(ids.count))
        let ms = ids.reduce(0.0) { $0 + pow(Vec2(f.sx[$1], f.sy[$1]).distance(to: c), 2) } / Double(ids.count)
        return ms.squareRoot()
    }
}

@Suite struct MurmurationTests {
    @Test func itIsRegisteredAndOneBit() {
        #expect(SceneRegistry.type(named: "murmuration") == Murmuration.self)
        #expect(!Murmuration.isColor)
        let d = Director(size: PixelSize(width: 144, height: 94), config: AmbientConfig(), seed: 4, start: "murmuration", stay: true)
        for _ in 0..<24 { d.step(dt: 1.0 / 12) }
        #expect(d.currentName == "murmuration")
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
        #expect(d.frame32.contains(0xFFFF_FFFF))
    }

    /// The same seed and the same pointer make the same picture, frame for frame.
    @Test func theSameSeedAndPointerRenderTheSameFrames() {
        func play(_ seed: UInt64) -> [[UInt8]] {
            let rig = Rig(size: PixelSize(width: 288, height: 187), seed: seed)
            var out: [[UInt8]] = []
            for step in 0..<(12 * 40) {
                if (120..<200).contains(step) { rig.scene.pointerMoved(x: 60 + Double(step - 120) * 2, y: 70) }
                if step == 200 { rig.scene.pointerLeft() }
                if step == 300 { rig.scene.pointerClicked(x: 150, y: 140) }
                Director.advance(rig.scene, 1.0 / 12)
                if step % 40 == 39 { out.append(rig.render()) }
            }
            return out
        }
        let a = play(77), b = play(77), c = play(78)
        #expect(a == b)
        #expect(a != c)
    }

    /// Rail 8 on the scene itself: sampled every 5 s for 20 minutes, no pixel is lit in most samples.
    @Test func nothingBrightStaysStill() {
        let size = PixelSize(width: 288, height: 187)
        let rig = Rig(size: size, seed: 3)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<60 { rig.scene.update(dt: 1.0 / 12) }
            rig.render()
            for i in 0..<lit.count where rig.frame[i] == 255 { lit[i] += 1 }
        }
        let top = lit.max() ?? 0
        let worst = Double(top) / Double(samples)
        let at = lit.firstIndex(of: top) ?? 0
        let over = lit.filter { Double($0) / Double(samples) > 0.4 }.count
        print("murmuration nothingBrightStaysStill: worst pixel lit in \(Int(worst * 100))% of samples, at (\(at % size.width), \(at / size.width)); \(over) pixels over 40%")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    /// The hawk is the pointer: birds near it fly away from it, the air around it empties, and when it
    /// has gone the flock closes up again.
    @Test(arguments: SoakLength.some([5, 12, 31] as [UInt64]))
    func birdsScatterFromThePointerAndTheFlockReforms(seed: UInt64) {
        let rig = Rig(seed: seed)
        let s = rig.scene, f = s.flock
        rig.getAloft()
        #expect(s.aloftCount == f.count)
        let r = s.fearRadius * 0.6
        let before = rig.spread()

        // The hawk comes in at the thick of the flock and keeps with its middle.
        var here = s.centre
        s.pointerMoved(x: here.x, y: here.y)
        #expect(s.hawk.mode == .pointer)
        let near = rig.aloft().filter { Vec2(f.sx[$0], f.sy[$0]).distance(to: s.hawk.position) < r }
        let gap = near.map { Vec2(f.sx[$0], f.sy[$0]).distance(to: s.hawk.position) }
        #expect(near.count > f.count / 8, "the pointer should start among the birds (\(near.count))")
        let follow: (Murmuration) -> Void = { s in
            here = Vec2.lerp(here, s.centre, 0.2)
            s.pointerMoved(x: here.x, y: here.y)
        }
        rig.run(0.75, each: follow)
        // Those near it have got away from it.
        var away = 0
        for (k, i) in near.enumerated() where Vec2(f.sx[i], f.sy[i]).distance(to: s.hawk.position) > gap[k] + 2 {
            away += 1
        }
        rig.run(2.25, each: follow)
        let left = rig.count(within: r, of: s.hawk.position)
        print("murmuration hawk seed \(seed): \(near.count) birds near the pointer, \(away) farther off in 0.75 s, \(left) near after 3 s")
        #expect(Double(away) / Double(max(1, near.count)) > 0.85, "\(away) of \(near.count) near birds got away")
        #expect(left * 6 <= near.count, "the air around the hawk should empty (\(near.count) → \(left))")

        // It goes; within half a minute the flock is one body again, as tight as it was.
        s.pointerLeft()
        var best = Double.infinity
        rig.run(30) { _ in best = min(best, rig.spread()) }
        #expect(s.hawk.mode == .away)
        #expect(best < before * 1.25, "the flock should re-form (spread \(before) before, \(best) at best after)")
        #expect(s.aloftCount == f.count)
    }

    /// The cursor is hidden, so the hawk is its stand-in: drawn where the pointer is while it moves, and
    /// gone once the pointer has left.
    @Test func aHawkIsDrawnAtThePointerWhileItMoves() {
        let rig = Rig(seed: 9)
        let s = rig.scene
        // The flock on the wires, so the sky up high is empty but for the hawk.
        rig.getAloft()
        s.moodLeft = 0
        for _ in 0..<(12 * 90) where s.mood != .perched { Director.advance(s, 1.0 / 12) }
        s.moodLeft = 1000
        func litNear(_ p: Vec2, _ r: Int) -> Int {
            let frame = rig.render()
            var n = 0
            for y in max(0, Int(p.y) - r)...min(rig.size.height - 1, Int(p.y) + r) {
                for x in max(0, Int(p.x) - r)...min(rig.size.width - 1, Int(p.x) + r) where frame[y * rig.size.width + x] == 255 {
                    n += 1
                }
            }
            return n
        }
        let spot = Vec2(0.5 * s.w, 0.15 * s.h)
        #expect(litNear(spot, 14) == 0)
        var p = spot - Vec2(30, 0)
        rig.run(1.5) { s in
            p = p + Vec2(1.7, 0)
            s.pointerMoved(x: p.x, y: p.y)
        }
        #expect(s.hawk.mode == .pointer)
        #expect(s.hawk.position.distance(to: p) < 6, "the hawk keeps with the pointer")
        #expect(litNear(p, 14) > 15, "a hawk is drawn at the pointer")
        s.pointerLeft()
        rig.run(10)
        #expect(s.hawk.mode == .away)
        #expect(litNear(p, 14) == 0, "and is gone once the pointer has left")
    }

    /// A click startles the whole flock off the wire, the nearest birds first.
    @Test func aClickStartlesTheWholeFlockOffTheWire() {
        let rig = Rig(seed: 9)
        let s = rig.scene, f = s.flock
        rig.getAloft()
        s.moodLeft = 0
        for _ in 0..<(12 * 90) where s.mood != .perched { Director.advance(s, 1.0 / 12) }
        #expect(s.mood == .perched)
        #expect(s.perchedCount >= f.count - 2)
        s.moodLeft = 1000
        let sitting = (0..<f.count).filter { f.state[$0] == Flock.perched }

        s.pointerClicked(x: 0.3 * s.w, y: 0.5 * s.h)
        rig.run(0.5)
        let gone = sitting.filter { f.state[$0] == Flock.aloft }
        let waiting = sitting.filter { f.state[$0] == Flock.waiting }
        #expect(!gone.isEmpty && !waiting.isEmpty, "the take-off is a wave, not a jump cut")
        let goneReach = gone.map { abs(f.slotX[$0] - 0.3 * s.w) }.max() ?? 0
        let waitingReach = waiting.map { abs(f.slotX[$0] - 0.3 * s.w) }.min() ?? 0
        #expect(goneReach < waitingReach + 0.35 * s.w, "the nearest go first")
        rig.run(4)
        #expect(s.perchedCount == 0)
        #expect(s.aloftCount == f.count)
        #expect(s.mood == .aloft)
        // And they are a flock again before long, not a line.
        rig.run(25)
        #expect(rig.spread() < 0.3 * s.w)
    }

    /// Left alone it settles on the wires and lifts again, more than once, in a quarter of an hour.
    @Test func itSettlesAndLiftsByItself() {
        let rig = Rig(seed: 21)
        let s = rig.scene
        var settles = 0, lifts = 0, mostPerched = 0
        var last = s.mood
        for _ in 0..<SoakLength.count(12 * 900) {
            Director.advance(s, 1.0 / 12)
            if s.mood != last {
                if s.mood == .perched { settles += 1 }
                if last == .perched, s.mood == .aloft { lifts += 1 }
                last = s.mood
            }
            mostPerched = max(mostPerched, s.perchedCount)
        }
        if SoakLength.provesBars {
            #expect(settles >= 2)
            #expect(lifts >= 2)
            #expect(mostPerched >= s.flock.count - 2)
        }
    }

    /// VX-1035 (S8): the picture behind the flock was redrawn; the flock and the hawk were not. Ten minutes
    /// of one seed — aloft, a settle onto the wires and the copse, sitting, a click that lifts them, the
    /// hawk at a roaming pointer — hashed bird by bird and step by step. The number was taken on the code
    /// before the redraw (the v1.0 scene); it must never change.
    @Test func theFlockAndTheHawkAreUnchangedByTheRedraw() {
        let s = Murmuration(size: PixelSize(width: 576, height: 373), seed: 21)
        let f = s.flock
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        @inline(__always) func mix(_ v: Double) {
            var b = v.bitPattern
            for _ in 0..<8 {
                hash = (hash ^ (b & 0xFF)) &* 0x100_0000_01b3
                b >>= 8
            }
        }
        var moods = Set<String>()
        for step in 0..<SoakLength.count(12 * 600) {
            let t = Double(step) / 12
            if t >= 40, t < 55 {
                s.pointerMoved(x: 100 + 380 * (t - 40) / 15, y: 90 + 40 * sin(t))
            } else if step == 12 * 55 {
                s.pointerLeft()
            }
            if step == 12 * 300 || step == 12 * 470 { s.pointerClicked(x: 0.62 * s.w, y: 0.5 * s.h) }
            if step == 12 * 301 || step == 12 * 471 { s.pointerLeft() }
            Director.advance(s, 1.0 / 12)
            moods.insert("\(s.mood)")
            guard step % 6 == 0 else { continue }
            for i in 0..<f.count {
                mix(f.px[i]); mix(f.py[i]); mix(f.pz[i]); mix(f.sx[i]); mix(f.sy[i]); mix(Double(f.state[i]))
            }
            mix(s.hawk.position.x); mix(s.hawk.position.y)
        }
        print("murmuration flock hash: \(String(hash, radix: 16)) moods \(moods.sorted())")
        // The hash is release's: taken from an optimised build of the old code over the full ten minutes
        // (a debug build's arithmetic does not reproduce it bit for bit, even at full length).
        if SoakLength.provesBars {
            #expect(moods.contains("perched") && moods.contains("aloft"), "the run should sit and fly")
            #expect(hash == Self.flockHash, "the flock moved differently: \(String(hash, radix: 16))")
        }
    }

    static let flockHash: UInt64 = 0x257d_0b5d_a90a_e178

    /// Plan §5's click storm: 400 clicks at scattered points over 20 simulated seconds — on the wire and in
    /// the air — and afterwards, once things have settled, one more click still visibly answers (the frames
    /// after it differ from the same run without it). The lists stay bounded: at most 8 frights travelling
    /// (`pulses`), the flock its own fixed size, the lines' book-keeping whole.
    @Test func aClickStormLeavesItAnswering() {
        func play(lastClick: Bool) -> [[UInt8]] {
            let rig = Rig(size: PixelSize(width: 288, height: 187), seed: 9)
            let s = rig.scene, f = s.flock
            // Down on the wire first, so the storm lands on a sitting flock as well as a flying one.
            rig.getAloft()
            s.moodLeft = 0
            for _ in 0..<(12 * 90) where s.mood != .perched { Director.advance(s, 1.0 / 12) }
            var rng = SplitMix64(seed: 5)
            var worstPulses = 0
            for k in 0..<400 {
                s.pointerClicked(x: rng.range(0, s.w), y: rng.range(0, s.h))
                worstPulses = max(worstPulses, s.pulses.count)
                // 400 clicks in 20 s: one every 0.05 s.
                if k % 3 == 2 { Director.advance(s, 0.15) }
            }
            s.pointerLeft()
            #expect(worstPulses <= 8)
            rig.run(40)
            var sitting = 0
            for i in 0..<f.count where f.state[i] == Flock.perched || f.state[i] == Flock.waiting { sitting += 1 }
            #expect(sitting == s.perchedCount)
            #expect(s.pulses.count <= 8)
            if lastClick { s.pointerClicked(x: 0.5 * s.w, y: 0.4 * s.h) }
            var out: [[UInt8]] = []
            rig.run(3) { _ in }
            out.append(rig.render())
            rig.run(2)
            out.append(rig.render())
            return out
        }
        let with = play(lastClick: true), without = play(lastClick: false)
        #expect(with != without, "a click after the storm should still be answered")
    }

    /// An hour, with a pointer that comes and goes: every bird stays a finite number inside the box and
    /// near the picture, and the book-keeping of who sits where stays whole.
    @Test(arguments: SoakLength.some([PixelSize(width: 480, height: 310), PixelSize(width: 600, height: 400)]))
    func anHourStaysSane(size: PixelSize) {
        let rig = Rig(size: size, seed: 14)
        let s = rig.scene, f = s.flock
        var rng = SplitMix64(seed: 99)
        var inView = 0, seen = 0
        for step in 0..<SoakLength.count(12 * 3600) {
            let phase = step % (12 * 97)
            if phase < 12 * 9 {
                s.pointerMoved(x: rng.range(0, s.w), y: rng.range(0, s.h))
            } else if phase == 12 * 9 {
                s.pointerLeft()
            } else if phase == 12 * 40, rng.chance(0.5) {
                s.pointerClicked(x: rng.range(0, s.w), y: rng.range(0, s.h))
            } else if phase == 12 * 44 {
                s.pointerLeft()
            }
            s.update(dt: 1.0 / 12)
            guard step % 60 == 0 else { continue }
            var sitting = 0
            for i in 0..<f.count {
                #expect(f.px[i].isFinite && f.py[i].isFinite && f.pz[i].isFinite)
                #expect(abs(f.pz[i]) < 3 * s.depth)
                seen += 1
                if f.sx[i] > 0, f.sx[i] < s.w, f.sy[i] > 0, f.sy[i] < s.h { inView += 1 }
                if f.state[i] == Flock.perched || f.state[i] == Flock.waiting { sitting += 1 }
            }
            #expect(sitting == s.perchedCount)
        }
        if SoakLength.provesBars { #expect(Double(inView) / Double(seen) > 0.97, "birds in view: \(Double(inView) / Double(seen))") }
        #expect(f.count >= 300)
    }
}

