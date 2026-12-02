import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// high-country: seasons in the Colorado high country (VX-1035 plan §6 row N2). Determinism, sizes,
// burn-in by luminance (the whole year, and deep winter on its own), each season's signature, the year
// as a pure function of accumulated dt, the pointer, the clicks by place, and the click storm.

@Suite struct HighCountryTests {
    static let size = PixelSize(width: 576, height: 373)
    static let small = PixelSize(width: 288, height: 187)
    static let dt = 1.0 / 12

    static func paint(_ s: HighCountry, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    static func run(_ s: HighCountry, seconds: Double, hand: inout WanderPointer?, dt: Double = dt) {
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

    static func run(_ s: HighCountry, seconds: Double, dt: Double = dt) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none, dt: dt)
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "high-country")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(HighCountry.self))
        #expect(HighCountry.isColor)
        #expect(HCPalette.seasons.allSatisfy { $0.count == HInk.count })
        // Every ink was given a colour (the unset marker is magenta).
        #expect(HCPalette.seasons.allSatisfy { !$0.enumerated().contains { $0.offset < Int(HInk.aspen0) || $0.offset >= Int(HInk.aspen0) + 8 ? $0.element == RGB(hex: 0xFF00FF) : false } })
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = HighCountry(size: Self.size, seed: seed)
            var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 5)
            let c = ColorCanvas(size: Self.size)
            var all: [UInt32] = []
            for _ in 0..<3 {
                Self.run(s, seconds: SoakLength.seconds(12), hand: &hand)
                all += Self.paint(s, into: c)
            }
            return all
        }
        let a = frames(seed: 3)
        #expect(a == frames(seed: 3))
        #expect(a != frames(seed: 4))
    }

    @Test(arguments: [PixelSize(width: 245, height: 160), PixelSize(width: 288, height: 187), PixelSize(width: 490, height: 319),
                      PixelSize(width: 576, height: 373), PixelSize(width: 735, height: 478), PixelSize(width: 864, height: 559)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        for year in SoakLength.some([0.12, 0.38, 0.6, 0.88]) {
            let s = HighCountry(size: size, seed: 9, year: year, day: 0.45)
            var hand: WanderPointer? = WanderPointer(size: size, seed: 2)
            let c = ColorCanvas(size: size)
            Self.run(s, seconds: 12, hand: &hand)
            let px = Self.paint(s, into: c)
            #expect(Set(px).count > 12)
            #expect(s.life.birds.allSatisfy { $0.p.isFinite })
            #expect(!s.land.creekCells.isEmpty && !s.land.pondCells.isEmpty && !s.land.fencePosts.isEmpty)
            #expect(s.geo.treeBase.x < Double(size.width) && s.land.crownMax.y > s.land.crownMin.y)
        }
    }

    /// The share of samples in which the worst pixel was bright, and where it is (x, y, its layer).
    static func worstBright(_ s: HighCountry, size: PixelSize, samples: Int, hand: inout WanderPointer?) -> (Double, String) {
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        var inks = [[UInt8]](repeating: [], count: size.count)
        for _ in 0..<samples {
            run(s, seconds: 5, hand: &hand, dt: 1.0 / 10)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1; inks[i].append(s.frame.ink[i]) }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] } ?? 0
        let layers = ["sky", "peak", "ridge", "hill", "meadow", "creek", "pond", "thing"]
        // Which inks it wore while bright, most worn first.
        var count: [UInt8: Int] = [:]
        for k in inks[worst] { count[k, default: 0] += 1 }
        let worn = count.sorted { $0.value > $1.value }.prefix(4).map { "\($0.key)×\($0.value)" }.joined(separator: " ")
        let where_ = "at (\(worst % size.width), \(worst / size.width)), \(layers[Int(min(7, s.land.kind[worst]))]); bright as inks \(worn)"
        return (Double(lit[worst]) / Double(samples), where_)
    }

    /// Rail 8 by luminance: sampled every 5 s for 20 minutes — a whole year — no pixel is bright in more
    /// than 60% of samples, left alone and under a wandering hand.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let s = HighCountry(size: Self.small, seed: 3)
        var hand: WanderPointer? = withHand ? WanderPointer(size: Self.small, seed: 3) : nil
        let (worst, at) = Self.worstBright(s, size: Self.small, samples: SoakLength.count(240), hand: &hand)
        print("high-country nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples, \(at)")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    /// Each season on its own holds the same bar — deep winter's snow field above all: its drifts are
    /// shaded and their shadows lengthen and shorten, cloud shadows cross it, the low sun is up for little
    /// of the day. (Summer is the close one: its long day keeps the white aspen bark bright, and a passing
    /// cloud's shadow is what greys it.)
    @Test(arguments: SoakLength.some([0.0, 0.25, 0.5, 0.75]))
    func nothingBrightStaysStillInASeason(start: Double) {
        let s = HighCountry(size: Self.small, seed: 5, year: start + 0.01, day: 0.3)
        var hand: WanderPointer?
        let (worst, at) = Self.worstBright(s, size: Self.small, samples: SoakLength.count(57), hand: &hand)
        print("high-country season at \(start): worst pixel bright in \(Int(worst * 100))% of samples, \(at)")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The year

    @Test func theYearIsAPureFunctionOfAccumulatedTime() {
        let a = HighCountry(size: Self.small, seed: 2, year: 0.1, day: 0.2)
        let b = HighCountry(size: Self.small, seed: 2, year: 0.1, day: 0.2)
        for _ in 0..<1200 { a.update(dt: 1.0 / 12) }       // 100 s in frames
        for _ in 0..<1500 { b.update(dt: 1.0 / 15) }       // 100 s in the slices a fast show uses
        #expect(abs(a.yearPhase - b.yearPhase) < 1e-9)
        #expect(abs(a.dayPhase - b.dayPhase) < 1e-9)
        #expect(abs(a.yearPhase - (0.1 + 100 / HighCountry.yearLength)) < 1e-9)
        // A year is twenty minutes and holds some thirteen days.
        #expect(HighCountry.yearLength == 1200 && HighCountry.yearLength / HighCountry.dayLength > 12)
    }

    @Test func springIsTheMelt() {
        let s = HighCountry(size: Self.size, seed: 11, year: 0.02, day: 0.4)
        let snowLine0 = s.weather.peaks(s.yearPhase)
        #expect(s.weather.snowCover > 0.5, "the meadow opens the spring under old snow")
        Self.run(s, seconds: 150)   // to year 0.145
        #expect(s.creekHigh > 0.6, "the creek runs high in the melt")
        #expect(HCMeadow.bloom(0, s.yearPhase) > 0.9, "pasque flowers")
        #expect(s.leafOut(0) < 0.05, "the aspens are still bare in the melt")
        Self.run(s, seconds: 110)   // to year 0.237, the last of spring
        #expect(s.weather.snowCover < 0.1)
        #expect(s.leafOut(0) > 0.9 && s.leafOut(4) > 0.8, "the aspens and the cottonwood in new leaf")
        #expect(s.weather.peaks(s.yearPhase) < snowLine0 - 0.3, "the snow line has climbed the peaks")
    }

    @Test func summerBuildsAThunderstorm() {
        let s = HighCountry(size: Self.size, seed: 4, year: 0.30, day: 0.2)
        var stormed = false, struck = false, hailed = false, bow = false, tower = 0.0
        #expect(s.weather.snowCover == 0 && s.weather.ice == 0)
        for _ in 0..<Int(260 / Self.dt) {
            s.update(dt: Self.dt)
            if s.weather.event == .storm { stormed = true }
            if s.sky.boltLeft > 0 { struck = true }
            if s.weather.hail > 0 { hailed = true }
            if s.sky.bow > 0.3 { bow = true }
            tower = max(tower, s.sky.clouds.map(\.storm).max() ?? 0)
        }
        #expect(stormed && struck && hailed && bow, "storm \(stormed) lightning \(struck) hail \(hailed) rainbow \(bow)")
        #expect(tower > 0.8, "the thunderhead towered")
        #expect(HCMeadow.bloom(1, 0.33) > 0.9 && HCMeadow.bloom(2, 0.33) > 0.9 && HCMeadow.bloom(4, 0.4) > 0.9)
        #expect(s.weather.peaks(0.4) < 0.3, "only the couloirs hold snow in high summer")
    }

    @Test func autumnTurnsTheAspensAndBringsTheElk() {
        // The stands turn on their own weeks: green, lime, gold, orange, bare.
        let green = HCPalette.aspen(0.45, group: 0).1, gold = HCPalette.aspen(0.565, group: 0).1
        #expect(green.g > green.r && gold.r > gold.g && gold.g > gold.b)
        #expect(HCPalette.aspen(0.565, group: 3).1 != gold, "a late stand is still on its way")
        let s = HighCountry(size: Self.size, seed: 6, year: 0.55, day: 0.3)
        var elk = false, bugle = false, leaves = false, frost = false
        for _ in 0..<Int(200 / Self.dt) {
            s.update(dt: Self.dt)
            if !s.life.elk.isEmpty { elk = true }
            if s.life.bugle > 0 { bugle = true }
            if s.weather.particles.contains(where: { $0.kind == .leaf }) { leaves = true }
            if s.weather.frost > 0.3 { frost = true }
        }
        #expect(elk && bugle && leaves && frost, "elk \(elk) bugle \(bugle) leaves \(leaves) frost \(frost)")
        #expect(s.leafOut(0) < 0.2, "the aspens have shed")
        #expect(s.weather.peaks(0.7) > s.weather.peaks(0.5) + 0.3, "the first snow has come to the peaks")
    }

    @Test func winterIsDeepSnowAndTheFoxMousing() {
        let s = HighCountry(size: Self.size, seed: 8, year: 0.80, day: 0.3)
        var trot = false, pounce = false, hare = false, snowed = false
        for _ in 0..<Int(240 / Self.dt) {
            s.update(dt: Self.dt)
            if s.life.foxState == .trot { trot = true }
            if s.life.foxState == .dive { pounce = true }
            if s.life.hare != nil { hare = true }
            if s.weather.snowfall > 0.3 { snowed = true }
        }
        #expect(s.weather.snowCover > 0.7 && s.weather.ice > 0.9)
        #expect(trot && pounce && snowed, "trot \(trot) pounce \(pounce) snowfall \(snowed) hare \(hare)")
        #expect(!s.life.tracks.isEmpty && s.life.tracks.count <= HCLife.maxTracks)
        #expect(s.leafOut(0) == 0 && s.leafOut(4) == 0)
        // The seasons are different pictures.
        let c = ColorCanvas(size: Self.size)
        let winter = Self.paint(s, into: c)
        let summer = Self.paint(HighCountry(size: Self.size, seed: 8, year: 0.38, day: 0.5), into: c)
        let changed = zip(winter, summer).reduce(0) { $0 + ($1.0 != $1.1 ? 1 : 0) }
        #expect(changed > Self.size.count / 2)
    }

    // MARK: The hand

    @Test func birdsLiftWhenThePointerComesNearAndComeBack() {
        let s = HighCountry(size: Self.size, seed: 4, year: 0.35, day: 0.45)
        Self.run(s, seconds: 2)
        let mid = Vec2((s.land.crownMin.x + s.land.crownMax.x) / 2, (s.land.crownMin.y + s.land.crownMax.y) / 2)
        s.pointerMoved(x: mid.x, y: mid.y)
        #expect(s.life.birds.contains { $0.air > 0 })
        s.pointerLeft()
        Self.run(s, seconds: 12)
        #expect(s.life.birds.filter { $0.air <= 0 }.count >= 4, "they come back to the boughs")
    }

    @Test func aClickAnswersByPlace() {
        let summer = HighCountry(size: Self.size, seed: 4, year: 0.36, day: 0.45)
        let pond = summer.geo.pondCenter
        let rings = summer.water.rings.count
        summer.pointerClicked(x: pond.x, y: pond.y)
        #expect(summer.water.rings.count == rings + 2 && summer.water.cracks.isEmpty, "a stone's rings on open water")
        summer.pointerClicked(x: summer.geo.treeBase.x, y: summer.geo.treeBase.y - summer.geo.treeHeight * 0.6)
        #expect(summer.shake == 1 && summer.life.birds.contains { $0.air > 0 })
        Self.run(summer, seconds: 0.5)
        #expect(summer.weather.particles.contains { $0.kind == .leaf }, "the shaken tree drops leaves")
        summer.life.marmotHidden = 0
        summer.pointerClicked(x: summer.geo.rock.x + 20, y: summer.geo.rock.y + 14)
        #expect(summer.life.marmotHidden > 0 && summer.life.flushed.count == 1, "the marmot goes down its hole; a bird flushes")

        let winter = HighCountry(size: Self.size, seed: 4, year: 0.88, day: 0.45)
        #expect(winter.weather.ice > 0.9)
        winter.pointerClicked(x: pond.x, y: pond.y)
        #expect(winter.water.cracks.count == 1, "a crack in the ice")
        let before = winter.weather.particles.count
        winter.pointerClicked(x: winter.geo.treeBase.x, y: winter.geo.treeBase.y - winter.geo.treeHeight * 0.6)
        #expect(winter.weather.particles.count >= min(HCWeather.maxParticles, before + 30), "snow off the boughs")
        Self.run(winter, seconds: HCWater.crackLife + 1)
        #expect(winter.water.cracks.isEmpty, "the crack refreezes")
    }

    @Test func thePointerHasAStandIn() {
        let s = HighCountry(size: Self.size, seed: 4, year: 0.36, day: 0.45)
        let c = ColorCanvas(size: Self.size)
        Self.run(s, seconds: 1)
        let without = Self.paint(s, into: c)
        s.pointerMoved(x: 120, y: 60)
        Self.run(s, seconds: 0.6)
        s.life.handShown = Vec2(120, 60)
        let with = Self.paint(s, into: c)
        var near = 0
        for y in 52...68 { for x in 112...128 where with[y * Self.size.width + x] != without[y * Self.size.width + x] { near += 1 } }
        #expect(near >= 4)
    }

    /// Plan §5: 400 clicks at scattered points across 20 simulated seconds, in summer and in deep winter;
    /// then, after a settle, one more click still answers — the frames after it differ from the same run
    /// without it — and every list stays inside its cap (old things make room; a new click is never dropped).
    @Test(arguments: SoakLength.some([0.36, 0.88]))
    func aClickStormLeavesItWorking(year: Double) {
        func stormed() -> HighCountry {
            let s = HighCountry(size: Self.size, seed: 12, year: year, day: 0.42)
            var r = SplitMix64(seed: 99)
            for k in 0..<400 {
                let p: Vec2
                switch k % 4 {
                case 0: p = s.geo.pondCenter + Vec2(r.range(-0.8, 0.8) * s.geo.pondRX, r.range(-0.7, 0.7) * s.geo.pondRY)
                case 1: p = Vec2(r.range(s.land.crownMin.x, s.land.crownMax.x), r.range(s.land.crownMin.y, s.geo.treeBase.y))
                default: p = Vec2(r.range(0, Double(Self.size.width)), r.range(0, Double(Self.size.height)))
                }
                s.pointerClicked(x: p.x, y: p.y)
                s.pointerMoved(x: p.x, y: p.y)
                for _ in 0..<3 { s.update(dt: 1.0 / 60) }   // 400 clicks in 20 s
                #expect(s.water.rings.count <= HCWater.maxRings && s.water.cracks.count <= HCWater.maxCracks)
                #expect(s.weather.particles.count <= HCWeather.maxParticles && s.life.flushed.count <= HCLife.maxFlushed)
                #expect(s.life.puffs.count <= HCLife.maxPuffs && s.water.floaters.count <= HCWater.maxFloaters && s.life.tracks.count <= HCLife.maxTracks)
            }
            s.pointerLeft()
            return s
        }
        let a = stormed(), b = stormed()
        Self.run(a, seconds: 3); Self.run(b, seconds: 3)
        let c = ColorCanvas(size: Self.size)
        #expect(Self.paint(a, into: c) == Self.paint(b, into: c), "the two runs are the same run")
        // One more click: on the pond (a stone, or a crack in the ice), then in the meadow.
        let pond = a.geo.pondCenter
        a.pointerClicked(x: pond.x, y: pond.y)
        if year > 0.75 { #expect(a.water.cracks.last.map { $0.age == 0 } == true, "the newest crack landed") }
        else { #expect(a.water.rings.count >= 2) }
        Self.run(a, seconds: 0.25); Self.run(b, seconds: 0.25)
        let fa = Self.paint(a, into: c), fb = Self.paint(b, into: c)
        let diff = zip(fa, fb).reduce(0) { $0 + ($1.0 != $1.1 ? 1 : 0) }
        #expect(diff >= 8, "the click after the storm still shows (\(diff) pixels differ)")
        a.pointerClicked(x: 60, y: Double(Self.size.height) - 30)
        #expect(a.life.flushed.last.map { $0.age == 0 } == true, "and a bird still flushes from the meadow")
    }

    // MARK: The tall frame (VX-1100 U2)

    // On a phone held upright (293 × 633 is a 390 × 844 phone at 3×) the design's shares sized everything by
    // the frame's height: the cottonwood's crown filled the middle and hid the range and the meadow, the
    // great summit sat against the top with no sky over it, the grove was crowded against the edge, and the
    // fence, the fox's run and the robins lay in the frame's bottom fifth, where a phone's bars sit. A tall
    // frame now has a composition of its own. These pins read only what `main` already had, so each runs on
    // `main`'s tree too (the record, `notes/vx-1100.md` U2, has the red lines).

    static let phones = [PixelSize(width: 293, height: 633), PixelSize(width: 250, height: 445), PixelSize(width: 258, height: 560)]
    static let tallCases: [(PixelSize, UInt64)] = phones.flatMap { p in [UInt64(1), 2, 3].map { (p, $0) } }

    /// Whether something stands over a pixel of the land: a trunk, a bough, a spruce, a cabin (`thing`), or a
    /// crown's leaves in their season (any leaf laid over it).
    static func covered(_ s: HighCountry, _ i: Int) -> Bool { s.land.kind[i] == HLayer.thing || s.land.overAt[i] < 255 }

    /// The great summit: the highest point of the range's line across the frame (its column, its row).
    static func summit(_ s: HighCountry) -> (x: Int, y: Int) {
        let g = s.geo
        let x = (0..<g.width).min { g.peakTop[$0] < g.peakTop[$1] } ?? 0
        return (x, g.peakTop[x])
    }

    /// The range is the subject: of its face (every pixel from the peaks' line down to the forested ridge,
    /// column by column) no more than a tenth lies under anything standing on the land — the cottonwood, the
    /// aspens, the spruce. (`main`: 39–51 %, the crown over the middle of the range. Here 0–1 % on the
    /// taller phones; on the shortest, 250 × 445, the crown's top meets the forested ridge at the right
    /// and hides 2–6 %, the foot of the peaks there.)
    @Test(arguments: tallCases)
    func onATallFrameTheRangeIsNotHidden(size: PixelSize, seed: UInt64) {
        let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
        let g = s.geo
        var face = 0, under = 0
        for x in 0..<g.width {
            for y in max(0, g.peakTop[x])..<min(g.height, g.ridgeTop[x]) {
                face += 1
                if Self.covered(s, y * g.width + x) { under += 1 }
            }
        }
        let share = Double(under) / Double(max(1, face))
        #expect(share <= 0.1, "\(Int(share * 100)) % of the range's face is hidden at \(size.width)×\(size.height)")
    }

    /// The great summit stands whole in the upper part of the frame with sky over it: at least an eighth of
    /// the frame's height above it (the sun, the clouds, the hawk, the weather), at most three tenths down,
    /// its column away from the edges, and nothing standing within a tenth of the frame's width round it.
    @Test(arguments: tallCases)
    func onATallFrameThereIsSkyAboveTheSummit(size: PixelSize, seed: UInt64) {
        let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
        let g = s.geo, top = Self.summit(s)
        let H = Double(g.height), W = Double(g.width)
        #expect(Double(top.y) >= H / 8 && Double(top.y) <= 0.3 * H, "the summit is at row \(top.y) of \(g.height)")
        #expect(Double(top.x) > 0.2 * W && Double(top.x) < 0.8 * W, "the summit is at column \(top.x) of \(g.width)")
        let r = Int(W / 10)
        var near = 0
        for y in max(0, top.y - r)..<min(g.height, top.y + r) {
            for x in max(0, top.x - r)..<min(g.width, top.x + r) where Self.covered(s, y * g.width + x) { near += 1 }
        }
        #expect(near == 0, "\(near) pixels of wood or leaf round the summit")
    }

    /// The cottonwood frames the view, sized by the frame's width: its crown's box narrower than the frame
    /// (here 0.75–0.89 of it, a part past the right edge; the shares made it 1.3–1.7 times the frame), its
    /// foot in the right third.
    @Test(arguments: tallCases)
    func onATallFrameTheTreeIsSizedToTheWidth(size: PixelSize, seed: UInt64) {
        let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
        let W = Double(s.geo.width)
        let across = s.land.crownMax.x - s.land.crownMin.x
        #expect(across <= 0.95 * W, "the crown is \(Int(across)) across in a frame of \(s.geo.width)")
        #expect(s.geo.treeBase.x >= 0.67 * W)
    }

    /// The meadow under the range is open: of the land from the forested ridge down to the top of the frame's
    /// bottom fifth, under half lies under a crown, a trunk or anything else standing there (the grove, the
    /// cottonwood, the spruce on the hills, the willows, the fence): the far forest, the pond, the creek and
    /// the meadow show. (`main`: 59–66 %; here 34–43 %.)
    @Test(arguments: tallCases)
    func onATallFrameTheMeadowIsOpen(size: PixelSize, seed: UInt64) {
        let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
        let g = s.geo, foot = Int(0.8 * Double(g.height))
        var land = 0, under = 0
        for x in 0..<g.width {
            for y in max(0, g.ridgeTop[x])..<foot {
                land += 1
                if Self.covered(s, y * g.width + x) { under += 1 }
            }
        }
        let share = Double(under) / Double(max(1, land))
        #expect(share < 0.5, "\(Int(share * 100)) % of the meadow is under the trees at \(size.width)×\(size.height)")
    }

    /// Nothing that lives is lost off a tall frame or left where a phone's bars sit (its bottom fifth): the
    /// tree's perches, the boulder (the marmot's), the pond (the beaver's, the trout's), the cabin, the fence
    /// posts (the bluebird's) and the fox's run along the fence, where the elk cross, the hare's run, the
    /// robins' and the hummingbird's ground, the hawk's whole circle; the crown's click box at least half in;
    /// and the pond's water shows (no more than 3 % of it under a leaf: the water is the trout's and the
    /// beaver's, and it holds the range).
    @Test(arguments: tallCases)
    func onATallFrameNothingThatLivesIsLost(size: PixelSize, seed: UInt64) {
        let s = HighCountry(size: size, seed: seed, year: 0.6, day: 0.4)
        let g = s.geo, W = Double(g.width), foot = 0.8 * Double(g.height)
        func inside(_ p: Vec2, _ what: String) {
            #expect(p.x >= 0 && p.x < W && p.y >= 0 && p.y < foot, "\(what) at (\(Int(p.x)), \(Int(p.y))) is off the frame or in its bottom fifth")
        }
        for p in s.life.perches { inside(p, "a perch") }
        let shaded = s.land.pondCells.filter { s.land.overAt[Int($0.index)] < 255 }.count
        #expect(Double(shaded) <= 0.03 * Double(s.land.pondCells.count), "\(shaded) of the pond's \(s.land.pondCells.count) cells under leaves")
        inside(g.rock - Vec2(0, 6 * g.unit), "the marmot"); inside(g.pondCenter + Vec2(0, g.pondRY), "the pond's near rim"); inside(g.cabin, "the cabin")
        for p in s.land.fencePosts where p.x >= 0 && p.x < W { inside(p + Vec2(0, 10.5 * g.unit), "a fence post's foot") }
        for k in 0...20 { let x = W * Double(k) / 20; inside(Vec2(min(x, W - 1), g.fenceY(x) + 5 * g.unit), "the fox's run") }
        let shown = (min(s.land.crownMax.x, W) - max(s.land.crownMin.x, 0)) / (s.land.crownMax.x - s.land.crownMin.x)
        #expect(shown > 0.5 && s.land.crownMax.y < foot)
        // The herd, the hare, the robins, the hummingbird: called up again and again, wherever they land.
        for _ in 0..<12 {
            s.life.elk.removeAll(); s.life.elkNext = 0
            s.life.updateElk(dt: 0.1, time: 0, season: true, cold: false, sunUp: true)
            for e in s.life.elk { inside(Vec2(W / 2, e.y), "an elk") }
            s.life.hare = nil; s.life.hareNext = 0
            s.life.updateSmall(dt: 0.01, time: 0, summer: true, winter: true, night: 1, posts: s.land.fencePosts, spring: false)
            if let h = s.life.hare { inside(Vec2(W / 2, h.y), "the hare") }
            s.life.hummerStay = 0
            s.life.updateSmall(dt: 0.01, time: 0, summer: true, winter: false, night: 0, posts: s.land.fencePosts, spring: false)
            inside(s.life.hummerTarget, "the hummingbird's flower")
            inside(s.life.robinSpot(), "a robin")
        }
        for k in 0..<40 { s.life.hawkPhase = Double(k) * 0.37; inside(s.life.hawkSpot(g), "the hawk") }
    }

    /// No size traps, tall, wide or extreme, in any season, under the hand roaming and clicking and a storm
    /// of clicks.
    @Test(arguments: [PixelSize(width: 64, height: 64), PixelSize(width: 64, height: 65), PixelSize(width: 64, height: 120),
                      PixelSize(width: 64, height: 4096), PixelSize(width: 4096, height: 64), PixelSize(width: 120, height: 160),
                      PixelSize(width: 195, height: 422), PixelSize(width: 256, height: 342), PixelSize(width: 300, height: 301),
                      PixelSize(width: 301, height: 300), PixelSize(width: 100, height: 1000), PixelSize(width: 640, height: 1400)])
    func itNeverTrapsAtAnyShape(size: PixelSize) {
        let c = ColorCanvas(size: size)
        for (k, year) in [0.19, 0.30, 0.45, 0.60, 0.85, 0.95].enumerated() {
            let s = HighCountry(size: size, seed: UInt64(30 + k), year: year, day: [0.5, 0.9][k % 2])
            var hand: WanderPointer? = WanderPointer(size: size, seed: UInt64(k))
            var r = SplitMix64(seed: UInt64(k))
            for _ in 0..<40 { s.pointerClicked(x: r.range(-5, Double(size.width) + 5), y: r.range(-5, Double(size.height) + 5)) }
            Self.run(s, seconds: SoakLength.seconds(8), hand: &hand)
            _ = Self.paint(s, into: c)
            #expect(s.life.birds.allSatisfy { $0.p.isFinite })
        }
    }

    /// A frame so large that the cabin's roof is 37 rows deep (a square of about 3,070 rows and up, wide or
    /// square) builds and draws: the roof's snow line passed a byte there and trapped (on `main` the same
    /// line trapped at 64 × 4096, where the height set the scale).
    @Test func aHugeFrameBuildsItsCabin() {
        let size = PixelSize(width: 3100, height: 3100)
        let s = HighCountry(size: size, seed: 1, year: 0.85, day: 0.5)
        s.update(dt: 1.0 / 12)
        _ = Self.paint(s, into: ColorCanvas(size: size))
        #expect(s.land.chimneyTop.y > 0)
    }

    /// A wide frame (and a square one, the last that is not tall) is laid out exactly as `main` laid it out:
    /// the digest of everything the layout places, from `main`'s own tree (0d81378, `HighCountryLayoutDigest`).
    @Test func aWideFrameIsLaidOutAsBuilt() {
        let fromMain: [UInt64] = [0xA560_6AB1_E277_1274, 0x5A4D_6E46_D0A9_0BB3, 0x1841_C9F1_386A_F0D6, 0x0B23_F842_DCA2_3787, 0x3249_0268_3DCE_F700]
        for ((size, seed), want) in zip(HighCountryLayoutDigest.wide, fromMain) {
            let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
            #expect(HighCountryLayoutDigest.of(s) == want, "\(size.width)×\(size.height) is not laid out as main laid it out")
        }
        #expect(fromMain.count == HighCountryLayoutDigest.wide.count)
    }

    /// Not a pin: prints the wide frames' layout digests (run in `main`'s tree, they are the numbers above).
    @Test func printTheWideLayoutDigests() {
        guard ProcessInfo.processInfo.environment["HC_DIGEST"] != nil else { return }
        for (size, seed) in HighCountryLayoutDigest.wide {
            let s = HighCountry(size: size, seed: seed, year: 0.3, day: 0.5)
            print("DIGEST \(size.width)x\(size.height) seed \(seed): 0x\(String(HighCountryLayoutDigest.of(s), radix: 16, uppercase: true))")
        }
    }

    static func writePNG(_ px: UnsafeMutableBufferPointer<UInt32>, size: PixelSize, scale: Int, to path: String) {
        guard let img = FrameImage.rgb(px, size: size, scale: scale),
              let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
    }

    /// Not a pin: with HC_ZOOM=dir set, writes each animal close up (4×): the season placed, the scene
    /// stepped until the animal is in the pose, a box round it cropped.
    @Test func zoo() throws {
        guard let dir = ProcessInfo.processInfo.environment["HC_ZOOM"] else { return }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let size = Self.size
        let c = ColorCanvas(size: size)
        func shot(_ name: String, year: Double, day: Double, seconds: Double = 40, hand: Vec2? = nil, until: (HighCountry) -> Vec2?) {
            let s = HighCountry(size: size, seed: 7, year: year, day: day)
            var at: Vec2?
            for _ in 0..<Int(seconds / Self.dt) {
                if let h = hand { s.pointerMoved(x: h.x, y: h.y) }
                s.update(dt: Self.dt)
                if let p = until(s) { at = p; break }
            }
            guard let p = at else { print("zoo: no \(name)"); return }
            c.clear(.black); s.draw(into: c)
            let w = 72, h = 44
            let x0 = clamp(Int(p.x) - w / 2, 0, size.width - w), y0 = clamp(Int(p.y) - h * 2 / 3, 0, size.height - h)
            let crop = UnsafeMutableBufferPointer<UInt32>.allocate(capacity: w * h)
            for y in 0..<h { for x in 0..<w { crop[y * w + x] = c.pixels[(y0 + y) * size.width + x0 + x] } }
            Self.writePNG(crop, size: PixelSize(width: w, height: h), scale: 5, to: "\(dir)/\(name).png")
            crop.deallocate()
        }
        let fox = { (s: HighCountry) in s.life.foxNext = min(s.life.foxNext, 1) }
        shot("fox-trot", year: 0.86, day: 0.36) { fox($0); return $0.life.foxState == .trot && $0.life.fox.x > 60 && $0.life.fox.x < 500 ? $0.life.fox : nil }
        shot("fox-listen", year: 0.86, day: 0.36) { fox($0); return $0.life.foxState == .listen ? $0.life.fox : nil }
        shot("fox-leap", year: 0.86, day: 0.36) { fox($0); return $0.life.foxState == .leap && $0.life.foxClock > 0.35 ? $0.life.fox : nil }
        shot("fox-dive", year: 0.86, day: 0.36) { fox($0); return $0.life.foxState == .dive && $0.life.foxClock > 0.6 ? $0.life.fox : nil }
        let herd = { (s: HighCountry) in if s.life.elk.isEmpty { s.life.elkNext = min(s.life.elkNext, 1) } }
        shot("elk", year: 0.6, day: 0.3, seconds: 60) { s in herd(s); return s.life.elk.first { !$0.bull && $0.x > 100 && $0.x < 480 }.map { Vec2($0.x, $0.y) } }
        shot("bull", year: 0.6, day: 0.3, seconds: 80) { s in herd(s); return s.life.bugle > 1 ? s.life.elk.first { $0.bull }.map { Vec2($0.x, $0.y) } : nil }
        shot("marmot", year: 0.33, day: 0.4) { $0.life.marmotUp > 0.5 ? $0.geo.rock : nil }
        shot("hare", year: 0.86, day: 0.66, seconds: 100) { s in s.life.hare.flatMap { $0.x > 60 && $0.x < 500 ? $0 : nil } }
        shot("owl", year: 0.86, day: 0.9) { s in s.owlOut ? s.geo.treeBase + Vec2(0, -s.geo.treeHeight * 0.5) : nil }
        shot("hummer", year: 0.33, day: 0.45) { s in s.life.hummer.distance(to: s.life.hummerTarget) < 2 ? s.life.hummer : nil }
        shot("bluebird", year: 0.15, day: 0.45) { s in s.life.blueAir <= 0 && s.time > 3 ? s.life.blue : nil }
        shot("hawk", year: 0.3, day: 0.45) { s in s.time > 5 ? s.life.hawkSpot(s.geo) : nil }
        shot("cabin", year: 0.86, day: 0.75) { s in s.time > 6 ? s.geo.cabin : nil }
        shot("tree-birds", year: 0.33, day: 0.45) { s in s.time > 3 ? s.life.perches[0] : nil }
        shot("robin", year: 0.2, day: 0.4) { s in s.time > 4 ? s.life.robins[0].p : nil }
        shot("pond", year: 0.38, day: 0.45) { s in s.time > 2 && s.weather.gust < 0.3 ? s.geo.pondCenter : nil }
        shot("beaver", year: 0.4, day: 0.74) { s in
            if s.water.beaver == nil { s.water.beaverNext = min(s.water.beaverNext, 0.5) }
            return s.water.beaver.flatMap { $0.x < s.geo.pondCenter.x + s.geo.pondRX * 0.2 ? $0 : nil }
        }
    }

    /// Not a pin: with HC_GALLERY=dir set, writes the year as PNGs to look at (each season at dawn, noon,
    /// dusk and night, and the turns between).
    @Test func gallery() throws {
        guard let dir = ProcessInfo.processInfo.environment["HC_GALLERY"] else { return }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let c = ColorCanvas(size: Self.size)
        let only = ProcessInfo.processInfo.environment["HC_ONLY"]
        var shots: [(String, Double, Double, Double)] = []
        for (name, y) in [("1spring", 0.125), ("2summer", 0.375), ("3autumn", 0.6), ("4winter", 0.875)] {
            // Dawn and dusk by that season's own sun (the shot runs 6 s, a fifteenth of a day).
            let df = 0.43 + 0.09 * cos(2 * .pi * (y - 0.375)), run = 6 / HighCountry.dayLength
            for (hour, d) in [("dawn", 0.5 - df / 2 + 0.005 - run), ("noon", 0.5 - run), ("dusk", 0.5 + df / 2 + 0.012 - run), ("night", 0.95)] {
                shots.append(("\(name)-\(hour)", y, d, 6))
            }
        }
        for y in [0.03, 0.07, 0.2, 0.25, 0.3, 0.45, 0.5, 0.54, 0.57, 0.64, 0.68, 0.72, 0.77, 0.82, 0.95] { shots.append((String(format: "turn-%.2f", y), y, 0.45, 8)) }
        if only == "storm" {
            // One summer storm from the first cumulus to the bow: a frame every 2 s.
            let s = HighCountry(size: Self.size, seed: 4, year: 0.33, day: 0.33)
            s.weather.stormToday = true
            s.weather.start(.storm, 34)
            var struck = false
            for k in 0..<36 {
                for _ in 0..<24 {
                    Self.run(s, seconds: 1.0 / 12)
                    if !struck, s.sky.boltLeft > 0.12 {
                        struck = true
                        c.clear(.black); s.draw(into: c)
                        Self.writePNG(c.pixels, size: Self.size, scale: 1, to: "\(dir)/storm-bolt.png")
                    }
                }
                c.clear(.black); s.draw(into: c)
                let tag = s.weather.event == .storm ? String(format: "g%.2f", s.weather.stormGrowth) : "\(s.weather.event)"
                Self.writePNG(c.pixels, size: Self.size, scale: 1, to: String(format: "%@/storm-%02d-%@.png", dir, k, tag))
            }
            return
        }
        for (name, year, day, secs) in shots where only == nil || name.contains(only!) {
            let s = HighCountry(size: Self.size, seed: 7, year: year, day: day)
            Self.run(s, seconds: secs)
            c.clear(.black); s.draw(into: c)
            guard let img = FrameImage.rgb(c.pixels, size: Self.size, scale: 1),
                  let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(dir)/\(name).png") as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}
