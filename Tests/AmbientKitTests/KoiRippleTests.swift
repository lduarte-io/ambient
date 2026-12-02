import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// VX-997 — `koi-ripple`, the koi pond you can touch. The pointer is driven from here (the engine's
// pointer forwarding has not merged yet): the scene's three pointer methods are called directly.

/// One scene with its canvas and 1-bit frame, stepped as the Director steps it.
final class RippleRig {
    let size: PixelSize
    let scene: KoiRipplePond
    let canvas: Canvas
    let frame: UnsafeMutableBufferPointer<UInt8>

    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64) {
        self.size = size
        scene = KoiRipplePond(size: size, seed: seed)
        canvas = Canvas(size: size)
        frame = .allocate(capacity: size.count)
        frame.initialize(repeating: 0)
    }

    deinit { frame.deallocate() }

    /// Advance by whole frames at 12 fps, each split as the Director splits it (1/15 s, then the rest).
    func run(_ seconds: Double, each: ((Int) -> Void)? = nil) {
        let frames = Int((seconds * 12).rounded())
        for f in 0..<frames {
            scene.update(dt: 1.0 / 15)
            scene.update(dt: 1.0 / 12 - 1.0 / 15)
            each?(f)
        }
    }

    func render() {
        canvas.clear()
        scene.draw(into: canvas)
        canvas.dither(into: frame)
    }

    func writePNG(_ url: URL, scale: Int = 2) {
        render()
        guard let img = FrameImage.gray(frame, size: size, scale: scale),
              let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, img, nil)
        CGImageDestinationFinalize(d)
    }
}

@Suite struct KoiRippleTests {
    let size = PixelSize(width: 576, height: 373)

    /// A point of open water: the grid point farthest from every koi and pad.
    static func openWater(_ scene: KoiRipplePond, margin: Double = 0.2) -> Vec2 {
        var best = Vec2.zero, bestGap = -1.0
        for gy in 0..<9 {
            for gx in 0..<13 {
                let p = Vec2((margin + (1 - 2 * margin) * Double(gx) / 12) * scene.bounds.x,
                             (margin + (1 - 2 * margin) * Double(gy) / 8) * scene.bounds.y)
                var gap = Double.greatestFiniteMagnitude
                for k in scene.pond.koi { for j in k.spine { gap = min(gap, j.distance(to: p)) } }
                for pad in scene.pond.pads { gap = min(gap, pad.position.distance(to: p) - pad.radius) }
                if gap > bestGap { bestGap = gap; best = p }
            }
        }
        return best
    }

    // MARK: The same hand, the same pond

    @Test func theSameSeedAndTheSameHandRenderTheSameFrames() {
        let a = RippleRig(size: PixelSize(width: 288, height: 187), seed: 42)
        let b = RippleRig(size: PixelSize(width: 288, height: 187), seed: 42)
        var hand = WanderPointer(size: a.size, seed: 9)
        for second in 0..<40 {
            for _ in 0..<12 {
                hand.advance(dt: 1.0 / 12) { event in
                    for rig in [a, b] {
                        switch event {
                        case let .moved(x, y): rig.scene.pointerMoved(x: x, y: y)
                        case let .clicked(x, y): rig.scene.pointerClicked(x: x, y: y)
                        case .left: rig.scene.pointerLeft()
                        }
                    }
                }
                a.run(1.0 / 12)
                b.run(1.0 / 12)
            }
            guard second % 5 == 4 else { continue }
            a.render()
            b.render()
            #expect(Array(a.frame) == Array(b.frame), "the two ponds parted by second \(second + 1)")
        }
        #expect(a.frame.contains(255))
        #expect(a.frame.allSatisfy { $0 == 0 || $0 == 255 })
    }

    @Test func itIsTheKoiPondOfTheSameSeed() {
        // The same koi, water and pads as `koi` builds for this seed.
        let ripple = KoiRipplePond(size: size, seed: 17)
        let koi = KoiPond(size: size, seed: 17)
        #expect(ripple.pond.koi.map(\.head) == koi.koi.map(\.head))
        #expect(ripple.pond.koi.map(\.length) == koi.koi.map(\.length))
        #expect(ripple.pond.pads.map(\.position) == koi.pads.map(\.position))
    }

    // MARK: A click

    @Test func aClickMakesRingsThatTravelOutAndFade() {
        let touched = RippleRig(seed: 5), calm = RippleRig(seed: 5)
        touched.run(3)
        calm.run(3)
        let stone = Self.openWater(touched.scene)
        touched.scene.pointerClicked(x: stone.x, y: stone.y)
        #expect(!touched.scene.waves.isEmpty)

        /// Pixels lit in the touched pond and dark in the calm one, by distance from the stone.
        func extraLit(from lo: Double, to hi: Double) -> Int {
            touched.render()
            calm.render()
            var n = 0
            for y in 0..<size.height {
                for x in 0..<size.width {
                    let d = Vec2(Double(x) + 0.5, Double(y) + 0.5).distance(to: stone)
                    let i = y * size.width + x
                    if d >= lo, d < hi, touched.frame[i] == 255, calm.frame[i] == 0 { n += 1 }
                }
            }
            return n
        }

        touched.run(1)
        calm.run(1)
        let front1 = touched.scene.waves[0].front
        #expect(front1 > 30 && front1 < 120, "the front after a second: \(front1)")
        #expect(extraLit(from: front1 - 4, to: front1 + 4) > 150, "a ring at the front")
        #expect(extraLit(from: front1 + 12, to: front1 + 60) < 40, "calm water ahead of the front")

        touched.run(1.5)
        calm.run(1.5)
        let front2 = touched.scene.waves[0].front
        #expect(front2 > front1 + 25, "the ring travels: \(front1) → \(front2)")
        #expect(extraLit(from: front2 - 4, to: front2 + 4) > 100)

        touched.run(9)
        calm.run(9)
        #expect(touched.scene.waves.isEmpty, "the water settles")
        #expect(touched.scene.splashes.isEmpty && touched.scene.droplets.isEmpty)
    }

    @Test func koiNearAStoneDartAwayAndTheFarOnesDoNot() {
        let rig = RippleRig(seed: 11)
        rig.run(5)
        let scene = rig.scene
        let victim = scene.pond.koi[0]
        let stone = victim.middle + Vec2(6, 4)
        let before = scene.pond.koi.map { $0.head.distance(to: stone) }
        let near = scene.pond.koi.indices.filter { before[$0] < scene.fleeReach * 0.6 && scene.pond.koi[$0].depth < 0.5 }
        let far = scene.pond.koi.indices.filter { before[$0] > scene.fleeReach * 2.6 }
        #expect(near.contains(0))

        scene.pointerClicked(x: stone.x, y: stone.y)
        var topSpeed = [Double](repeating: 0, count: scene.pond.koi.count)
        var sawFleeing = Set<Int>()
        rig.run(1.5) { _ in
            for i in scene.pond.koi.indices {
                topSpeed[i] = max(topSpeed[i], scene.pond.koi[i].speed / scene.pond.koi[i].length)
                if scene.minds[i].state == .fleeing { sawFleeing.insert(i) }
            }
        }
        for i in near {
            let k = scene.pond.koi[i]
            #expect(sawFleeing.contains(i), "koi \(i) never fled")
            #expect(topSpeed[i] > 1.2, "koi \(i) only reached \(topSpeed[i]) lengths a second")
            #expect(k.head.distance(to: stone) > before[i] + 0.7 * k.length,
                    "koi \(i) went from \(before[i]) to \(k.head.distance(to: stone))")
            #expect(k.depth > 0.3, "a frightened koi dives; koi \(i) is at \(k.depth)")
        }
        for i in far {
            #expect(scene.minds[i].state == .calm)
            #expect(topSpeed[i] < 0.6)
        }
    }

    @Test func theKoiThatFledComeBackToCircleTheSpot() {
        let rig = RippleRig(seed: 11)
        rig.run(5)
        let scene = rig.scene
        let stone = scene.pond.koi[0].middle + Vec2(6, 4)
        scene.pointerClicked(x: stone.x, y: stone.y)
        scene.pointerLeft()
        rig.run(1.5)
        let fled = scene.minds.indices.filter { scene.minds[$0].state != .calm }
        #expect(!fled.isEmpty)
        var cameBack = Set<Int>()
        rig.run(28) { _ in
            for i in fled where scene.minds[i].state == .curious || scene.minds[i].state == .lured || scene.minds[i].state == .nosing {
                let k = scene.pond.koi[i]
                if k.head.distance(to: stone) < 1.5 * k.length, k.depth < 0.25 { cameBack.insert(i) }
            }
        }
        #expect(!cameBack.isEmpty, "none of \(fled.count) frightened koi came back to look")
    }

    @Test func ripplesRockTheLilypads() {
        let touched = RippleRig(seed: 5), calm = RippleRig(seed: 5)
        touched.run(2)
        calm.run(2)
        let pad = touched.scene.pond.pads[0]
        // A stone a little way off the pad, on whichever side has room.
        let toCentre = (Vec2(touched.scene.bounds.x / 2, touched.scene.bounds.y / 2) - pad.position).normalized
        let stone = pad.position + toCentre * (pad.radius + 30)
        touched.scene.pointerClicked(x: stone.x, y: stone.y)
        var farthest = 0.0, swing = 0.0
        touched.run(4) { _ in
            calm.run(1.0 / 12)
            let a = touched.scene.pond.pads[0], b = calm.scene.pond.pads[0]
            farthest = max(farthest, (a.position - b.position).dot(toCentre * -1))
            swing = max(swing, abs(a.angle - b.angle))
        }
        #expect(farthest > 1.5, "the pad was pushed \(farthest) px away from the stone")
        #expect(swing > 0.03, "the pad turned \(swing) rad")
        #expect(touched.scene.rocks[0].active)
    }

    // MARK: The pointer

    @Test func aMovingPointerIsAStriderWithAWake() {
        let rig = RippleRig(seed: 3), calm = RippleRig(seed: 3)
        rig.run(2)
        calm.run(2)
        #expect(!rig.scene.strider.present)
        var ripples = 0, calmRipples = 0, worstLag = 0.0
        let from = Vec2(80, 280), to = Vec2(430, 110)
        for f in 0..<36 {
            let p = Vec2.lerp(from, to, Double(f) / 35)
            rig.scene.pointerMoved(x: p.x, y: p.y)
            rig.run(1.0 / 12)
            calm.run(1.0 / 12)
            ripples = max(ripples, rig.scene.pond.ripples.count)
            calmRipples = max(calmRipples, calm.scene.pond.ripples.count)
            if f > 3 { worstLag = max(worstLag, rig.scene.strider.place.distance(to: p)) }
        }
        #expect(rig.scene.strider.present)
        #expect(worstLag < 30, "the stand-in fell \(worstLag) px behind the pointer")
        #expect(ripples >= calmRipples + 4, "a wake: \(ripples) rings against \(calmRipples)")
        rig.run(1)
        #expect(rig.scene.strider.place.distance(to: to) < 4)
        // It is drawn: lit pixels around it that the calm pond does not have.
        rig.render()
        calm.render()
        var lit = 0
        for y in 0..<size.height {
            for x in 0..<size.width where Vec2(Double(x), Double(y)).distance(to: rig.scene.strider.place) < 14 {
                let i = y * size.width + x
                if rig.frame[i] == 255, calm.frame[i] == 0 { lit += 1 }
            }
        }
        #expect(lit > 25, "the strider is \(lit) pixels")
    }

    @Test func aRestingPointerDrawsKoiInAndThenTheStriderLeaves() {
        let rig = RippleRig(seed: 23), calm = RippleRig(seed: 23)
        rig.run(4)
        calm.run(4)
        let scene = rig.scene
        let rest = Self.openWater(scene)
        scene.pointerMoved(x: rest.x, y: rest.y)
        var nearest = Double.greatestFiniteMagnitude
        var framesNear = 0, calmFramesNear = 0    // frames with a koi's head within half a length
        var nosing = Set<Int>(), gulps = 0, sawDodge = false
        var gulped = scene.pond.koi.map(\.gulped)
        func watch(_ seconds: Double) {
            rig.run(seconds) { _ in
                calm.run(1.0 / 12)
                for (i, k) in scene.pond.koi.enumerated() {
                    nearest = min(nearest, k.head.distance(to: rest) / k.length)
                    if scene.minds[i].state == .nosing {
                        nosing.insert(i)
                        if k.gulped, !gulped[i] { gulps += 1 }
                    }
                    gulped[i] = k.gulped
                }
                if scene.pond.koi.contains(where: { $0.head.distance(to: rest) < 0.5 * $0.length }) { framesNear += 1 }
                if calm.scene.pond.koi.contains(where: { $0.head.distance(to: rest) < 0.5 * $0.length }) { calmFramesNear += 1 }
                sawDodge = sawDodge || scene.strider.dodges > 0
            }
        }
        watch(4)
        scene.pointerLeft()       // as the host says it, about four seconds into a rest
        #expect(scene.strider.present, "a rest is not a departure")
        #expect(scene.lure != nil)
        watch(26)
        #expect(!nosing.isEmpty, "no koi came to nose at the resting pointer")
        #expect(nearest < 0.35, "the nearest koi came within \(nearest) lengths")
        #expect(framesNear > 12 * 8 && framesNear > 4 * calmFramesNear,
                "a koi was at the spot for \(framesNear) frames; in an untouched pond, \(calmFramesNear)")
        #expect(gulps > 0, "they nosed but never lunged")
        #expect(sawDodge, "the strider never hopped aside")
        // Left resting, the strider goes, and the koi go back to their own business.
        watch(60)
        #expect(!scene.strider.present, "the strider is still sitting there")
        #expect(scene.lure == nil)
        #expect(scene.minds.allSatisfy { $0.state == .calm })
    }

    @Test func nonsenseFromTheHostIsHarmless() {
        let rig = RippleRig(size: PixelSize(width: 144, height: 94), seed: 2)
        let scene = rig.scene
        scene.pointerLeft()
        scene.pointerMoved(x: .nan, y: 3)
        scene.pointerClicked(x: .infinity, y: -.infinity)
        #expect(!scene.strider.present && scene.waves.isEmpty)
        scene.pointerClicked(x: -5000, y: 1e12)
        scene.pointerMoved(x: 1e300, y: -1e300)
        for _ in 0..<200 { scene.pointerClicked(x: 70, y: 40) }
        #expect(scene.waves.count <= 24)
        rig.run(3)
        rig.render()
        #expect(rig.canvas.pixels.allSatisfy { $0.isFinite })
        #expect(scene.strider.place.isFinite)
    }

    // MARK: A click storm (VX-1035 §5: "many of the scenes kind of bug if you click too many times - the
    // water ripples")

    /// 400 clicks at scattered points across 20 seconds, each handed over before its step.
    static func storm(_ scene: KoiRipplePond, seed: UInt64, after each: (() -> Void)? = nil) {
        var rng = SplitMix64(seed: seed)
        for _ in 0..<400 {
            scene.pointerClicked(x: rng.range(-10, scene.bounds.x + 10), y: rng.range(-10, scene.bounds.y + 10))
            scene.update(dt: 0.05)
            each?()
        }
    }

    static func expectBounded(_ scene: KoiRipplePond) {
        #expect(scene.waves.count <= KoiRipplePond.maxWaves)
        #expect(scene.waves.filter { $0.retire.isInfinite }.count <= KoiRipplePond.echoWaves)
        #expect(scene.splashes.count <= KoiRipplePond.maxSplashes)
        #expect(scene.droplets.count <= KoiRipplePond.maxDroplets)
        #expect(scene.pond.ripples.count <= KoiRipplePond.rippleRoom + 24)
    }

    /// Red on the old code: past fifteen rings the oldest were cut from the list, so under a quick hand
    /// rings vanished mid-ring by the hundred (and only the newest, smallest ones were ever seen). Now
    /// the oldest fade out to make room: no ring that can be seen leaves the water from one step to the
    /// next.
    @Test(arguments: SoakLength.some([UInt64(5), 31]))
    func aClickStormNeverMakesARingVanish(seed: UInt64) {
        let rig = RippleRig(seed: seed)
        let scene = rig.scene
        rig.run(3)
        var seen: [(center: Vec2, life: Double, strength: Double)] = []
        var vanished = 0
        Self.storm(scene, seed: seed &+ 400) {
            for w in seen where w.strength > 0.1 && !scene.waves.contains(where: { $0.center == w.center && $0.life == w.life }) {
                vanished += 1
            }
            seen = scene.waves.map { ($0.center, $0.life, $0.strength) }
            Self.expectBounded(scene)
        }
        #expect(vanished == 0, "\(vanished) rings vanished while they could still be seen")
    }

    /// Red on the old code: every splash in reach reset a startled koi's count to its bolt, so under a
    /// quick hand a koi could hang startled and never bolt (0.8 s and more), and once off it raced about
    /// for nearly the whole storm. Now a later splash never holds a koi back, and one that has fled once
    /// keeps low and wary while the stones keep coming — only a splash close by sends it off again.
    @Test(arguments: SoakLength.some([UInt64(5), 11, 31]))
    func koiUnderAClickStormBoltThenKeepLow(seed: UInt64) {
        let rig = RippleRig(seed: seed)
        let scene = rig.scene
        rig.run(5)
        let n = scene.pond.koi.count
        var dart = [Int](repeating: 0, count: n), startled = [Double](repeating: 0, count: n), longest = 0.0
        Self.storm(scene, seed: seed &+ 400) {
            for i in 0..<n {
                if scene.pond.koi[i].mode == .dart { dart[i] += 1 }
                if scene.minds[i].state == .startled { startled[i] += 0.05; longest = max(longest, startled[i]) } else { startled[i] = 0 }
            }
        }
        #expect(longest <= 0.35, "a koi hung startled for \(longest) s")
        #expect(dart.allSatisfy { Double($0) / 400 < 0.65 }, "dart shares \(dart.map { $0 / 4 })%")
        // Then the water settles and they come back to their own business.
        rig.run(60)
        #expect(scene.minds.allSatisfy { $0.state == .calm })
    }

    /// §5's pin: after the storm and a settle, one more click still answers — the frames after it differ
    /// from the same storm without it — and the pond is whole: every list bounded, the koi in the pond,
    /// the lilypads in it and apart.
    @Test func aClickStormLeavesThePondAnswering() {
        let a = RippleRig(seed: 9), b = RippleRig(seed: 9)
        a.run(3); b.run(3)
        Self.storm(a.scene, seed: 99)
        Self.storm(b.scene, seed: 99)
        Self.expectBounded(a.scene)
        a.run(30); b.run(30)
        #expect(a.scene.waves.isEmpty, "the water never settled")
        let stone = Self.openWater(a.scene)
        a.scene.pointerClicked(x: stone.x, y: stone.y)
        a.run(1.5); b.run(1.5)
        a.render(); b.render()
        var differ = 0
        for i in 0..<size.count where a.frame[i] != b.frame[i] { differ += 1 }
        #expect(differ > 300, "the click after the storm changed \(differ) pixels")
        let w = Double(size.width), h = Double(size.height)
        for k in a.scene.pond.koi {
            let slack = 0.25 * k.length + 1e-6
            #expect(k.head.x >= -slack && k.head.x <= w + slack && k.head.y >= -slack && k.head.y <= h + slack)
        }
        let pads = a.scene.pond.pads
        for (i, p) in pads.enumerated() {
            #expect(p.position.x > 0 && p.position.x < w && p.position.y > 0 && p.position.y < h)
            for q in pads[(i + 1)...] { #expect(p.position.distance(to: q.position) > 0.6 * (p.radius + q.radius)) }
        }
        Self.expectBounded(a.scene)
    }

    // MARK: Hours of it

    @Test func twentyMinutesOfRoughHandlingLeaveThePondWhole() {
        let rig = RippleRig(seed: 31)
        let scene = rig.scene
        var hand = WanderPointer(size: size, seed: 4)
        var extra = SplitMix64(seed: 77)
        var mostWaves = 0
        for _ in 0..<SoakLength.count(12 * 1200) {
            hand.advance(dt: 1.0 / 12) { event in
                switch event {
                case let .moved(x, y): scene.pointerMoved(x: x, y: y)
                case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
                case .left: scene.pointerLeft()
                }
            }
            // And a second, wilder hand: bursts of clicks anywhere.
            if extra.chance(0.02) {
                for _ in 0..<extra.int(1, 4) {
                    scene.pointerClicked(x: extra.range(-20, 600), y: extra.range(-20, 400))
                }
            }
            rig.run(1.0 / 12)
            mostWaves = max(mostWaves, scene.waves.count)
        }
        let w = Double(size.width), h = Double(size.height)
        for k in scene.pond.koi {
            #expect(k.head.isFinite)
            let slack = 0.25 * k.length + 1e-6
            #expect(k.head.x >= -slack && k.head.x <= w + slack && k.head.y >= -slack && k.head.y <= h + slack)
            for i in 1..<Koi.joints {
                #expect(abs(k.spine[i].distance(to: k.spine[i - 1]) - k.segLen) < 1e-6)
            }
            #expect(k.depth >= 0 && k.depth <= 1)
        }
        for p in scene.pond.pads {
            #expect(p.position.isFinite && p.angle.isFinite)
            #expect(p.position.x > -p.radius && p.position.x < w + p.radius)
            #expect(p.position.y > -p.radius && p.position.y < h + p.radius)
        }
        #expect(mostWaves <= KoiRipplePond.maxWaves)
        #expect(scene.waves.filter { $0.retire.isInfinite }.count <= KoiRipplePond.echoWaves)
        rig.render()
        #expect(rig.canvas.pixels.allSatisfy { $0.isFinite })
    }

    @Test func leftAloneItStillHasVisitors() {
        // No hand at all for fifteen minutes: a strider comes by itself and koi go to it; something
        // drops in and rings spread.
        let rig = RippleRig(size: PixelSize(width: 288, height: 187), seed: 8)
        let scene = rig.scene
        var sawStrider = false, sawStone = false, sawNosing = false, striderGone = false
        rig.run(SoakLength.seconds(900)) { _ in
            if scene.strider.present { sawStrider = true } else if sawStrider { striderGone = true }
            sawStone = sawStone || !scene.waves.isEmpty
            sawNosing = sawNosing || scene.minds.contains { $0.state == .nosing }
        }
        guard SoakLength.provesBars else { return } // what fifteen minutes bring: release's
        #expect(sawStrider && striderGone, "a strider visits, and leaves")
        #expect(sawStone)
        #expect(sawNosing)
    }

    /// Rail 8, as `koi` has it: sampled every 5 s for 20 minutes, no pixel is lit in nearly every sample
    /// — here with the worst hand there is, one that keeps coming back to rest and click on ONE spot.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(touched: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let rig = RippleRig(size: size, seed: 3)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        let spot = Vec2(150, 90)
        var hand = SplitMix64(seed: 19)
        for _ in 0..<samples {
            if touched {
                // Every 5 s the hand comes back onto the spot (within a couple of pixels, as a hand
                // does) and rests there; about every 20 s it clicks, at no particular moment — a
                // metronome clicking one exact pixel in step with the sampling would only measure itself.
                let p = spot + Vec2(hand.range(-2, 2), hand.range(-2, 2))
                rig.scene.pointerMoved(x: p.x, y: p.y)
                let pause = hand.range(0, 3)
                rig.run(pause)
                if hand.chance(0.25) { rig.scene.pointerClicked(x: p.x, y: p.y) }
                rig.run(4 - pause)
                rig.scene.pointerLeft()
                rig.run(1)
            } else {
                rig.run(5)
            }
            rig.render()
            for i in 0..<lit.count where rig.frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        let at = lit.firstIndex(of: lit.max() ?? 0) ?? 0
        print("koi-ripple nothingBrightStaysStill(touched: \(touched)): worst pixel lit in \(Int(worst * 100))% of samples, at \(at % size.width),\(at / size.width)")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
        // With the shots folder set, the heat map goes there too (white = lit in half the samples or more).
        if let dir = ProcessInfo.processInfo.environment["KOI_RIPPLE_SHOTS"] {
            for i in 0..<lit.count { rig.frame[i] = UInt8(min(255, lit[i] * 510 / samples)) }
            if let img = FrameImage.gray(rig.frame, size: size, scale: 4),
               let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: dir).appendingPathComponent("heat-\(touched).png") as CFURL,
                                                       UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(d, img, nil)
                CGImageDestinationFinalize(d)
            }
        }
    }

    /// Not a test of anything: the look-at-your-work harness. `KOI_RIPPLE_SHOTS=<dir> swift test --filter
    /// shots` plays a scripted hand over the pond and writes PNG frames there; without the variable it
    /// does nothing.
    @Test func shots() throws {
        guard let dir = ProcessInfo.processInfo.environment["KOI_RIPPLE_SHOTS"] else { return }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let seed = UInt64(ProcessInfo.processInfo.environment["KOI_RIPPLE_SEED"] ?? "") ?? 1
        let rig = RippleRig(seed: seed)
        var shot = 0, clock = 0.0
        func snap(_ label: String) {
            rig.writePNG(out.appendingPathComponent(String(format: "%02d-%@.png", shot, label)))
            shot += 1
        }
        func advance(to t: Double) {
            rig.run(t - clock)
            clock = t
        }
        advance(to: 8)
        snap("calm")
        // A stone beside a koi.
        let stone = rig.scene.pond.koi[0].middle + Vec2(18, 10)
        rig.scene.pointerClicked(x: stone.x, y: stone.y)
        for t in [0.09, 0.25, 0.5, 1.0, 1.5, 2.5, 4.0, 6.0, 9.0, 13.0, 18.0] {
            advance(to: 8 + t)
            snap(String(format: "stone+%.2f", t))
        }
        // The pointer skates across the pond and comes to rest.
        let from = Vec2(60, 300), to = Vec2(400, 130)
        let start = clock
        while clock < start + 2.0 {
            let u = (clock - start) / 2.0
            let p = Vec2.lerp(from, to, u * u * (3 - 2 * u)) + Vec2(0, 14 * sin(u * 9))
            rig.scene.pointerMoved(x: p.x, y: p.y)
            rig.run(1.0 / 12)
            clock += 1.0 / 12
            if Int((clock - start) * 12) % 6 == 0 { snap(String(format: "skate+%.2f", clock - start)) }
        }
        for t in [1.0, 4.0, 8.0, 12.0, 16.0, 20.0, 26.0, 34.0, 45.0] {
            if t == 4.0 { rig.scene.pointerLeft() }
            advance(to: start + 2 + t)
            snap(String(format: "rest+%.0f", t))
        }
    }
}
