import Foundation
import Testing
@testable import AmbientKit

// lighthouse: a night coast in colour pixel art (plan §6 row 10; reworked under VX-1035 S4). Determinism,
// the palette, sizes, burn-in by luminance, the beam (it sweeps, the lamp pulses with it, it lights what
// it passes over and flares toward the viewer), the breakers, the hand (a boat's lantern riding the swell
// where the pointer is; a click sounds the foghorn — the lamp flares, the gulls lift, the seal dives), a
// storm of clicks, and the slow cycles left alone.

@Suite struct LighthouseTests {
    static let size = PixelSize(width: 576, height: 373)
    static let small = PixelSize(width: 288, height: 187)
    static let dt = 1.0 / 12

    static func paint(_ s: LighthouseCoast, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    /// Step a scene `seconds` under a scripted hand (or none), as the Director would: the hand first,
    /// then the step.
    static func run(_ s: LighthouseCoast, seconds: Double, hand: inout WanderPointer?) {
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

    static func run(_ s: LighthouseCoast, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// A seed whose headland stands on the right (unmirrored), or the left.
    static func seed(mirrored: Bool) -> UInt64 {
        var k: UInt64 = 1
        while LighthouseCoast(size: small, seed: k).mirrored != mirrored { k += 1 }
        return k
    }

    static func isWarm(_ ink: UInt8) -> Bool { ink >= CoastInk.warm1 && ink <= CoastInk.warm5 }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "lighthouse")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(LighthouseCoast.self))
        #expect(LighthouseCoast.isColor)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = LighthouseCoast(size: Self.size, seed: seed)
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
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "lighthouse", stay: true)
        for _ in 0..<24 { d.step(dt: Self.dt) }
        #expect(d.currentName == "lighthouse")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 12) // colour, not the 1-bit dither
    }

    /// The headland stands on either side: the frame is drawn for the right and mirrored for the left.
    @Test func theHeadlandStandsOnEitherSide() {
        for mirrored in [false, true] {
            let s = LighthouseCoast(size: Self.small, seed: Self.seed(mirrored: mirrored))
            let c = ColorCanvas(size: Self.small)
            Self.run(s, seconds: 2)
            _ = Self.paint(s, into: c)
            let towerX = s.toScene(s.land.towerX)
            #expect(mirrored ? towerX < Double(Self.small.width) / 2 : towerX > Double(Self.small.width) / 2)
            let y = s.land.towerBaseY - 3
            let painted = RGB(packed: c.pixels[y * Self.small.width + Int(towerX)])
            let ink = s.frame.ink[y * Self.small.width + Int(s.land.towerX)]
            #expect(painted == s.palette[Int(ink)])
        }
    }

    /// Indexed pixel art: at dusk, in fog, in a squall's rain, with the hand's boat, the foghorn's rings
    /// and the flare, every pixel is one of the palette's inks of that moment.
    @Test func everyPixelIsAnInkOfThePalette() {
        let s = LighthouseCoast(size: Self.size, seed: 6)
        var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 2)
        let c = ColorCanvas(size: Self.size)
        for step in 0..<6 {
            s.forcedFog = step == 1 ? 0.9 : nil
            s.forcedStorm = step == 3 ? 1 : nil
            Self.run(s, seconds: 90, hand: &hand)
            if step == 4 { s.beam.theta = 0 } // the flare
            let px = Self.paint(s, into: c)
            let inks = Set(s.palette.map(\.packed))
            #expect(px.allSatisfy { inks.contains($0) })
            #expect(Set(px).count <= CoastInk.count)
        }
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319),
                      PixelSize(width: 600, height: 400)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = LighthouseCoast(size: size, seed: 12)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        s.forcedStorm = 1
        Self.run(s, seconds: SoakLength.seconds(300), hand: &hand)
        s.forcedStorm = nil
        Self.run(s, seconds: SoakLength.seconds(300), hand: &hand)
        _ = Self.paint(s, into: c)
        // The lamp is up the tower, above the horizon; the tower stands on land below it.
        #expect(s.land.lampY < s.cam.horizon - 20)
        #expect(s.land.towerBaseY < s.cam.horizon)
        #expect(s.land.lampHeight > s.cam.camH)
        // The swells break on the land's foot: every rock column has a waterline below the horizon.
        let feet = (0..<size.width).filter { s.land.footY[$0] >= 0 }
        #expect(feet.count > size.width / 4)
        #expect(feet.allSatisfy { s.land.footY[$0] > s.cam.horizon && s.land.footY[$0] < size.height })
        #expect(s.spray.drops.count <= CoastSpray.capacity)
        #expect(s.spray.drops.allSatisfy { $0.x.isFinite && $0.y.isFinite })
        #expect(s.gulls.gulls.allSatisfy { $0.p.isFinite })
        #expect(s.boat.isFinite)
    }

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps coming to rest.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = Self.small
        let s = LighthouseCoast(size: size, seed: 3)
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
        print("lighthouse nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The beam

    /// The lens turns at a steady rate, a full turn every `period` seconds, for hours.
    @Test func theBeamSweepsRound() {
        let s = LighthouseCoast(size: Self.small, seed: 4)
        #expect(s.beam.period > 10 && s.beam.period < 20)
        var turned = 0.0
        var last = s.beam.theta
        for _ in 0..<Int(s.beam.period * 5 / Self.dt) {
            s.update(dt: Self.dt)
            turned += angleDelta(from: last, to: s.beam.theta)
            last = s.beam.theta
        }
        #expect(abs(turned - 5 * 2 * .pi) < 0.2)
    }

    /// The shaft swings across the sky: pointing to one side, its light lies on that side of the lamp;
    /// pointing to the other, on the other.
    @Test func theShaftSwingsAcrossTheSky() {
        let s = LighthouseCoast(size: Self.size, seed: Self.seed(mirrored: false))
        s.forcedFog = 0
        s.forcedStorm = 0
        Self.run(s, seconds: 3)
        let c = ColorCanvas(size: Self.size)
        func warmSky(theta: Double) -> (left: Int, right: Int) {
            s.beam.theta = theta
            _ = Self.paint(s, into: c)
            var l = 0, r = 0
            let W = Self.size.width
            for y in 0..<s.cam.horizon {
                for x in 0..<W where Self.isWarm(s.frame.ink[y * W + x]) {
                    guard abs(y - s.land.lampY) > 12 || abs(x - s.land.lampX) > 30 else { continue }
                    if x < s.land.lampX { l += 1 } else { r += 1 }
                }
            }
            return (l, r)
        }
        let toLeft = warmSky(theta: -.pi / 2), toRight = warmSky(theta: .pi / 2)
        print("lighthouse theShaftSwingsAcrossTheSky: left-pointing \(toLeft), right-pointing \(toRight)")
        #expect(toLeft.left > 200 && toLeft.left > 10 * max(1, toLeft.right))
        #expect(toRight.right > 40 && toRight.right > 4 * max(1, toRight.left))
    }

    /// The lamp room pulses with the sweep: its glass is bright only while the lens faces the viewer —
    /// a brief flare, a small part of each turn — and dim warm the rest of the time.
    @Test func theLampPulsesWithTheSweepAndFlaresTowardTheViewer() {
        let s = LighthouseCoast(size: Self.small, seed: 5)
        let c = ColorCanvas(size: Self.small)
        let W = Self.small.width
        let lampX = Int(s.toScene(Double(s.land.lampX))), lampY = s.land.lampY
        var bright = 0, n = 0
        var peakFlare = 0.0, haloAtPeak = 0, haloAway = 0
        for _ in 0..<Int(s.beam.period / Self.dt) {
            s.update(dt: Self.dt)
            _ = Self.paint(s, into: c)
            let lum = RGB(packed: c.pixels[lampY * W + lampX]).luminance
            if lum > 0.5 { bright += 1 }
            n += 1
            // The halo: warm pixels round the lamp.
            var halo = 0
            for dy in -6...6 { for dx in -6...6 where abs(dx) + abs(dy) > 3 {
                if Self.isWarm(s.frame.ink[(s.land.lampY + dy) * W + s.land.lampX + dx]) { halo += 1 }
            } }
            if s.beam.flare > peakFlare { peakFlare = s.beam.flare; haloAtPeak = halo }
            if cos(s.beam.theta) < -0.5 { haloAway = max(haloAway, halo) }
        }
        let share = Double(bright) / Double(n)
        print("lighthouse theLampPulses: lamp bright \(Int(share * 100))% of a turn; halo \(haloAtPeak) at the flare, \(haloAway) facing away")
        #expect(share > 0.05 && share < 0.45)
        #expect(peakFlare > 0.95)
        #expect(haloAtPeak > 3 * max(1, haloAway))
    }

    /// The tower is white and red, banded, and never bright in itself: whatever the hour, the moon or the
    /// weather, its wall's inks stay under the burn-in line (only light falling on it — the flare, the
    /// horn's pulse — brightens it), and its lit face is plainly paler than the sky behind it.
    @Test func theTowerIsBandedWhiteAndRedAndNeverBrightInItself() {
        let s = LighthouseCoast(size: Self.small, seed: 7)
        let c = ColorCanvas(size: Self.small)
        var brightest: Float = 0
        let wall: Set<UInt8> = [CoastInk.tower, CoastInk.towerLit, CoastInk.redLit, CoastInk.redDark]
        var contrast: Float = 1
        for k in 0..<90 {
            s.forcedStorm = k % 9 == 4 ? 1 : nil
            Self.run(s, seconds: 20)
            _ = Self.paint(s, into: c)
            for p in s.land.towerPixels {
                let ink = s.land.ink[p.index]
                #expect(wall.contains(ink))
                brightest = max(brightest, s.palette[Int(ink)].luminance)
            }
            contrast = min(contrast, s.palette[Int(CoastInk.towerLit)].luminance - s.palette[Int(CoastInk.sky(3))].luminance)
        }
        #expect(s.land.towerPixels.contains { $0.red } && s.land.towerPixels.contains { !$0.red })
        // Bands: going down the tower's axis the wall changes between white and red at least four times.
        let W = Self.small.width
        var changes = 0, last: Bool?
        for y in s.land.galleryY..<s.land.towerBaseY {
            let ink = s.land.ink[y * W + s.land.lampX + 2]
            guard wall.contains(ink) else { continue }
            let red = ink == CoastInk.redLit || ink == CoastInk.redDark
            if let l = last, l != red { changes += 1 }
            last = red
        }
        print("lighthouse theTowerIsBanded: brightest wall ink \(brightest); least contrast with the sky \(contrast); \(changes) band changes")
        #expect(changes >= 4)
        #expect(brightest <= 0.5)
        #expect(contrast > 0.15)
    }

    /// Where the beam passes over the water it catches the crests: as it swings round to face the
    /// viewer it sweeps the near water; pointing out to sea, the far water toward the horizon; swung
    /// round over the land, neither. Spray in its path glows.
    @Test func theBeamLightsTheWaterAndTheSprayItPassesOver() {
        let s = LighthouseCoast(size: Self.size, seed: Self.seed(mirrored: false))
        s.forcedFog = 0
        s.forcedStorm = 0
        Self.run(s, seconds: 20)
        let c = ColorCanvas(size: Self.size)
        let W = Self.size.width
        let split = s.land.footY[s.land.xTip] + 6
        func warm(theta: Double) -> (near: Int, far: Int) {
            s.beam.theta = theta
            _ = Self.paint(s, into: c)
            var near = 0, far = 0
            for y in (s.cam.horizon + 1)..<Self.size.height {
                for x in 0..<s.land.xTip where Self.isWarm(s.frame.ink[y * W + x]) {
                    if y >= split { near += 1 } else { far += 1 }
                }
            }
            return (near, far)
        }
        let facing = warm(theta: -0.1), seaward = warm(theta: -2.6), landward = warm(theta: 1.3)
        print("lighthouse theBeamLightsTheWater: facing \(facing), out to sea \(seaward), over the land \(landward)")
        #expect(facing.near > 400)
        #expect(seaward.far > 60)
        #expect(landward.near + landward.far < min(facing.near, seaward.far) / 8)
        // A drop of spray inside the beam's sweep is lit; outside it, it is not.
        let z = s.land.lighthouseZ - 30
        let X = s.land.lighthouseX - 30
        s.beam.theta = atan2(X - s.land.lighthouseX, s.land.lighthouseZ - z)
        #expect(s.beam.light(X: X, z: z) > 0.5)
        s.beam.theta += 1.2
        #expect(s.beam.light(X: X, z: z) == 0)
    }

    // MARK: The breakers

    /// Swells break on the rocks: crests reach the waterline and throw spray, and a breaker peels along
    /// the foot of the headland, reaching its far point first and the near shore after.
    @Test func swellsBreakOnTheRocksAndPeelAlongThem() {
        let s = LighthouseCoast(size: Self.size, seed: Self.seed(mirrored: false))
        var hits: [Int: [Double]] = [:]
        var t = 0.0
        var surging = 0
        for _ in 0..<Int(60 / Self.dt) {
            s.update(dt: Self.dt)
            t += Self.dt
            for imp in s.sea.impacts { hits[imp.x, default: []].append(t) }
            surging = max(surging, s.sea.surges.filter { $0.age < 1 }.count)
        }
        #expect(s.spray.thrown > 100)
        #expect(surging > 10)
        // Along the headland's own foot, one crest arrives at the far point and then, moments later, at
        // the near shore: from each far hit, the next near hit follows within the time the swell takes
        // to run that far, never at the same instant.
        let tip = s.land.xTip
        let far = (tip..<(tip + 6)).compactMap { hits[$0] }.flatMap { $0 }
        let nearCols = (tip..<Self.size.width).filter { s.land.footY[$0] >= 0 && s.land.zFoot[$0] < s.land.zFoot[tip] * 0.5 }
        let near = nearCols.compactMap { hits[$0] }.flatMap { $0 }
        #expect(!far.isEmpty && !near.isEmpty)
        let c = s.sea.train1.omega / s.sea.train1.k
        let run = (s.land.zFoot[tip] - (nearCols.map { s.land.zFoot[$0] }.max() ?? 0)) / c
        var lags: [Double] = []
        for f in far where f < 45 {
            if let next = near.filter({ $0 > f }).min() { lags.append(next - f) }
        }
        print("lighthouse swellsBreak: \(s.spray.thrown) drops; far-to-near lags \(lags.map { String(format: "%.1f", $0) }) for a run of \(String(format: "%.1f", run)) s")
        #expect(!lags.isEmpty)
        #expect(lags.allSatisfy { $0 > 0.3 && $0 < run * 1.6 + 1 })
    }

    // MARK: The hand

    /// A moving pointer is a small boat's lantern on the swell where the pointer is; it rides the waves;
    /// once the hand has gone it fades into the dark.
    @Test func thePointerIsABoatsLanternRidingTheSwell() {
        let s = LighthouseCoast(size: Self.size, seed: Self.seed(mirrored: true))
        let c = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 5)
        _ = Self.paint(s, into: c)
        #expect(s.lanternOnScreen == nil)
        // Out on the open water (the headland is on the left).
        let p = Vec2(Double(Self.size.width) * 0.62, Double(Self.size.height) * 0.78)
        var ys: [Double] = []
        for k in 0..<(12 * 4) {
            s.pointerMoved(x: p.x + Double(k % 2), y: p.y)
            s.update(dt: Self.dt)
            _ = Self.paint(s, into: c)
            if let l = s.lanternOnScreen { ys.append(l.y) }
        }
        guard let l = s.lanternOnScreen else { Issue.record("no lantern"); return }
        #expect(abs(l.x - p.x) < 12)
        #expect(l.y < p.y && l.y > p.y - 30)
        // It rides the swell: up and down while the hand holds it there.
        let rise = (ys.max() ?? 0) - (ys.min() ?? 0)
        print("lighthouse thePointerIsABoatsLantern: lantern \(l) for a pointer at \(p); bobbed \(rise) px")
        #expect(rise > 2)
        // Warm light round it on the frame (the frame is drawn unmirrored).
        var warm = 0
        for dy in -4...4 { for dx in -4...4 {
            let x = Int(l.x) + dx, y = Int(l.y) + dy
            if Self.isWarm(s.frame.ink[y * Self.size.width + (Self.size.width - 1 - x)]) { warm += 1 }
        } }
        #expect(warm >= 6)
        // Once the hand has gone the boat fades into the dark.
        s.pointerLeft()
        Self.run(s, seconds: 4)
        _ = Self.paint(s, into: c)
        #expect(s.lanternOnScreen == nil)
    }

    /// Over the sky the boat lies on the horizon below the pointer; over the headland it keeps to the
    /// open water beside it.
    @Test func theBoatKeepsToTheWater() {
        let s = LighthouseCoast(size: Self.size, seed: Self.seed(mirrored: false))
        let u = s.cam.unit
        s.pointerMoved(x: 100, y: 20)
        #expect(s.boatTarget!.y <= Double(s.cam.horizon) + 6 * u)
        #expect(abs(s.boatTarget!.x - 100) < 1)
        let y = Double(s.land.footY[Self.size.width - 1]) - 4
        s.pointerMoved(x: Double(Self.size.width) - 10, y: y)
        let t = s.boatTarget!
        #expect(t.x < Double(s.land.seaLimitX[Int(t.y)]))
    }

    /// A click sounds the foghorn, shown as things of the scene: the lamp flares at once and twice more,
    /// the gulls answer (the sitting ones lift off the rocks), the seal slips off its rock.
    @Test func aClickSoundsTheFoghornTheLampFlaresAndTheGullsLift() {
        let s = LighthouseCoast(size: Self.size, seed: 8)
        s.forcedFog = 0
        Self.run(s, seconds: 5)
        // Some gulls sitting the rocks, as at night.
        for i in s.gulls.gulls.indices.prefix(3) {
            s.gulls.gulls[i].mode = .perched
            s.gulls.gulls[i].perch = i
            s.gulls.gulls[i].p = s.land.perches[i]
            s.gulls.taken[i] = true
        }
        s.seal.mode = .lying
        let answersBefore = s.answers
        s.pointerClicked(x: 200, y: 300)
        #expect(s.beam.pulse == 1)
        var pulses = 1
        var last = s.beam.pulse
        for _ in 0..<Int(4 / Self.dt) {
            s.update(dt: Self.dt)
            if s.beam.pulse > last { pulses += 1 }
            last = s.beam.pulse
        }
        #expect(pulses == 3)
        #expect(s.seal.mode == .away && s.seal.dives >= 1)
        Self.run(s, seconds: 6)
        print("lighthouse aClickSoundsTheFoghorn: \(s.answers - answersBefore) answers, \(pulses) pulses")
        #expect(s.answers - answersBefore >= s.gulls.gulls.count)
        #expect(s.gulls.gulls.prefix(3).allSatisfy { $0.mode != .perched })
        #expect(s.beam.pulse == 0)
        // The seal climbs back out in time.
        Self.run(s, seconds: 60)
        #expect(s.seal.mode != .away)
    }

    /// The horn shows: the frame right after a click is brighter round the lamp than the same frame
    /// without it, with the lens turned away (so it is the horn's flare, not the sweep's).
    @Test func theHornFlaresTheLamp() {
        func halo(click: Bool) -> Int {
            let s = LighthouseCoast(size: Self.size, seed: 8)
            s.forcedFog = 0
            Self.run(s, seconds: 5)
            s.beam.theta = .pi * 0.75
            if click { s.pointerClicked(x: 200, y: 300) }
            let c = ColorCanvas(size: Self.size)
            _ = Self.paint(s, into: c)
            var warm = 0
            let W = Self.size.width
            for dy in -14...14 { for dx in -14...14 where abs(dx) + abs(dy) > 6 {
                if Self.isWarm(s.frame.ink[(s.land.lampY + dy) * W + s.land.lampX + dx]) { warm += 1 }
            } }
            return warm
        }
        let with = halo(click: true), without = halo(click: false)
        print("lighthouse theHornFlaresTheLamp: \(with) warm pixels round the lamp with the horn, \(without) without")
        #expect(with > without + 60)
    }

    /// Plan §5's click storm: 400 clicks at scattered points across 20 simulated seconds, in clear
    /// weather, in fog and in a squall; then, after a settle, one more click still answers — the frames
    /// after it differ from the same run without it — and every list the scene keeps stays bounded: the
    /// spray (CoastSpray.capacity), the gulls (a fixed flock), the smoke (20 puffs), the rain (a fixed
    /// pool); the horn keeps no list at all (a pulse is one number, restarted by each click).
    @Test(arguments: [0, 1, 2])
    func aStormOfClicksLeavesTheHornAnswering(state: Int) {
        func run(lastClick: Bool) -> (frames: [[UInt32]], scene: LighthouseCoast) {
            let s = LighthouseCoast(size: Self.size, seed: 21)
            s.forcedFog = state == 1 ? 0.8 : 0
            s.forcedStorm = state == 2 ? 1 : 0
            var rng = SplitMix64(seed: 99)
            var clicks = 0
            Self.run(s, seconds: 5)
            for step in 0..<Int(20 / Self.dt) {
                // 400 clicks over 240 steps: one or two a step.
                for _ in 0..<(step % 3 == 0 ? 1 : 2) where clicks < 400 {
                    clicks += 1
                    s.pointerClicked(x: rng.range(0, Double(Self.size.width)), y: rng.range(0, Double(Self.size.height)))
                }
                s.update(dt: Self.dt)
                #expect(s.spray.drops.count <= CoastSpray.capacity)
                #expect(s.smoke.puffs.count <= 20)
            }
            #expect(clicks == 400)
            Self.run(s, seconds: 30) // the settle
            s.pointerLeft()
            Self.run(s, seconds: 6)
            if lastClick { s.pointerClicked(x: 120, y: 300) }
            let c = ColorCanvas(size: Self.size)
            var frames: [[UInt32]] = []
            for _ in 0..<6 {
                s.update(dt: Self.dt)
                frames.append(Self.paint(s, into: c))
            }
            return (frames, s)
        }
        let a = run(lastClick: true), b = run(lastClick: false)
        #expect(a.scene.gulls.gulls.count == b.scene.gulls.gulls.count)
        #expect(a.scene.gulls.gulls.allSatisfy { $0.p.isFinite })
        #expect(a.scene.rain.streaks.count == CoastRain.count)
        var differing = 0
        for k in 0..<a.frames.count { differing += zip(a.frames[k], b.frames[k]).filter { $0 != $1 }.count }
        print("lighthouse aStormOfClicks (state \(state)): \(differing) pixels differ over six frames after the last click")
        #expect(differing > 300)
        #expect(a.scene.beam.pulse > 0)
    }

    // MARK: Left alone

    /// The tenth minute is not the first: over an hour and more, dusk deepens to night and comes back, the
    /// moon rises and sets, ships cross the horizon, fog banks come and go (the foghorn sounds on its own),
    /// a squall builds with rain and clears, the keeper's window is lit and goes dark, gulls wheel at dusk
    /// and roost at night.
    @Test func leftAloneTheNightTurns() {
        let s = LighthouseCoast(size: Self.small, seed: 2)
        var dusk = false, deep = false, backToDusk = false
        var moonUp = false, moonDown = false, foggy = false, clear = false
        var rained = false, calm = false, lit = false, dark = false
        var roosting = 0, wheelingAtDusk = 0
        for _ in 0..<Int(SoakLength.seconds(70 * 60) / Self.dt) {
            s.update(dt: Self.dt)
            let n = s.night
            dusk = dusk || n < 0.1
            if n > 0.9 { deep = true }
            if deep, n < 0.1 { backToDusk = true }
            moonUp = moonUp || (s.sky.moonUp && s.sky.moonLight > 0.3)
            moonDown = moonDown || !s.sky.moonUp
            foggy = foggy || s.fogLevel > 0.5
            clear = clear || s.fogLevel < 0.02
            rained = rained || s.rainAmount > 0.8
            calm = calm || s.storm == 0
            lit = lit || s.keeperLit
            dark = dark || !s.keeperLit
            if n > 0.9 { roosting = max(roosting, s.gulls.gulls.filter { $0.mode == .perched }.count) }
            if n < 0.1 { wheelingAtDusk = max(wheelingAtDusk, s.gulls.flying) }
        }
        print("lighthouse leftAlone: ships \(s.sky.ships), squalls \(s.squalls), horns \(s.hornsSounded), roosting \(roosting), wheeling at dusk \(wheelingAtDusk)")
        guard SoakLength.provesBars else { return } // what seventy minutes bring: release's
        #expect(dusk && deep && backToDusk)
        #expect(moonUp && moonDown)
        #expect(s.sky.ships >= 3)
        #expect(foggy && clear)
        #expect(rained && calm && s.squalls >= 1)
        #expect(lit && dark)
        #expect(roosting >= s.gulls.gulls.count / 2)
        #expect(wheelingAtDusk >= s.gulls.gulls.count / 2)
        #expect(s.hornsSounded >= 1)
    }
}
