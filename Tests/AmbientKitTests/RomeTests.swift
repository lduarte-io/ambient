import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// VX-1035 — `rome`. Every rig places the scene's own hour and weather, so a frame depends on nothing but
// the seed, the hour and the hand.

/// One Rome, stepped as the Director steps it (1/15 s, then the rest of 1/12).
final class RomeRig {
    let size: PixelSize
    let scene: RomeScene
    let canvas: ColorCanvas

    /// `weather`: 0 clear and staying clear, 2 rain, 4 the scirocco, nil the scene's own.
    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64 = 7, hour: Double? = nil, weather: Int? = 0) {
        self.size = size
        scene = RomeScene(size: size, seed: seed)
        canvas = ColorCanvas(size: size)
        if let weather { scene.place(weather: weather) }
        if let hour { scene.place(hour: hour) }
    }

    func step() {
        scene.update(dt: 1.0 / 15)
        scene.update(dt: 1.0 / 12 - 1.0 / 15)
    }

    func run(_ seconds: Double, each: ((Int) -> Void)? = nil) {
        for f in 0..<Int((seconds * 12).rounded()) {
            step()
            each?(f)
        }
    }

    func render() {
        canvas.clear(.black)
        scene.draw(into: canvas)
    }

    func hash() -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for v in canvas.pixels { h = (h ^ UInt64(v)) &* 0x100_0000_01b3 }
        return h
    }

    func drive(_ hand: inout WanderPointer) {
        hand.advance(dt: 1.0 / 12) { event in
            switch event {
            case let .moved(x, y): scene.pointerMoved(x: x, y: y)
            case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
            case .left: scene.pointerLeft()
            }
        }
    }

    /// The mean colour of a rectangle of the frame.
    func mean(x: Int, y: Int, w: Int, h: Int) -> (r: Double, g: Double, b: Double) {
        var r = 0.0, g = 0.0, b = 0.0, n = 0.0
        for yy in y..<(y + h) {
            for xx in x..<(x + w) {
                let p = canvas.color(xx, yy)
                r += Double(p.r); g += Double(p.g); b += Double(p.b); n += 1
            }
        }
        return (r / n, g / n, b / n)
    }

    func writePNG(_ url: URL, scale: Int = 2) {
        let frame = UnsafeMutableBufferPointer<UInt32>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        for i in 0..<size.count { frame[i] = canvas.pixels[i] | 0xFF00_0000 }
        guard let image = FrameImage.rgb(frame, size: size, scale: scale),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }
}

@Suite struct RomeTests {
    static let sizes: [(Int, Int)] = [(245, 160), (288, 187), (367, 239), (490, 319), (576, 373), (735, 478), (864, 559), (40, 40), (300, 90), (97, 211)]

    // MARK: The contract

    @Test func itIsRegisteredAsAColourScene() {
        #expect(RomeScene.name == "rome")
        #expect(RomeScene.isColor)
        #expect(SceneRegistry.type(named: "rome") != nil)
    }

    @Test func theSameSeedBuildsTheSameScene() {
        func run(_ seed: UInt64) -> [UInt64] {
            let r = RomeRig(seed: seed, hour: nil, weather: nil)
            var hand = WanderPointer(size: r.size, seed: 11)
            var out: [UInt64] = []
            r.run(24) { f in
                r.drive(&hand)
                if f % 48 == 47 { r.render(); out.append(r.hash()) }
            }
            return out
        }
        let a = run(5), b = run(5), c = run(6)
        #expect(a == b)
        #expect(a != c)
        #expect(Set(a).count == a.count, "the picture should keep changing")
    }

    @Test(arguments: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
    func itLaysOutAndLivesAtEverySize(_ index: Int) {
        let (w, h) = RomeTests.sizes[index]
        let size = PixelSize(width: w, height: h)
        for seed in SoakLength.some([1, 2, 3, 8, 21, 34] as [UInt64]) {
            let r = RomeRig(size: size, seed: seed, hour: nil, weather: nil)
            var hand = WanderPointer(size: size, seed: seed &+ 3)
            for (k, hour) in SoakLength.some([6.5, 12.0, 18.4, 21.5, 2.0]).enumerated() {
                r.scene.place(hour: hour)
                if k == 2 { r.scene.place(weather: 2) } else if k == 3 { r.scene.place(weather: 0) }
                r.run(4) { _ in r.drive(&hand) }
                // A click everywhere a click answers, and at the corners.
                for p in [(0.0, 0.0), (Double(w) - 1, Double(h) - 1), (Double(w) * 0.6, Double(h) * 0.85), (Double(w) * 0.3, Double(h) * 0.5)] {
                    r.scene.pointerClicked(x: p.0, y: p.1)
                }
                r.render()
            }
            var seen = Set<UInt32>()
            for v in r.canvas.pixels { seen.insert(v) }
            #expect(seen.count > 12, "\(w)×\(h) seed \(seed): the frame is nearly blank")
        }
    }

    // MARK: The day

    @Test func theDayIsAPureFunctionOfTheTimeStepped() {
        var last = RomeDay.hour(at: 0)
        var wrapped = 0
        for s in stride(from: 1.0, through: RomeDay.length, by: 1) {
            let h = RomeDay.hour(at: s)
            if h < last { wrapped += 1 }
            last = h
        }
        #expect(wrapped == 1, "the hours run forward and pass midnight once")
        for h in [0.5, 5.0, 6.2, 12, 17.2, 19.6, 23.9] {
            #expect(abs(RomeDay.hour(at: RomeDay.seconds(forHour: h)) - h) < 1e-6)
        }
        // The same seconds in different slices reach the same hour and the same town.
        let a = RomeRig(seed: 9, hour: 15), b = RomeRig(seed: 9, hour: 15)
        for _ in 0..<600 { a.scene.update(dt: 1.0 / 15) }
        for _ in 0..<300 { b.scene.update(dt: 1.0 / 15); b.scene.update(dt: 1.0 / 15) }
        #expect(abs(a.scene.hour - b.scene.hour) < 1e-9)
        #expect(abs(a.scene.hour - RomeDay.hour(at: RomeDay.seconds(forHour: 15) + 40)) < 1e-6)
        // A whole day later it is the same hour again.
        let start = a.scene.hour
        a.scene.time += RomeDay.length
        a.scene.readDay()
        #expect(abs(a.scene.hour - start) < 1e-6)
    }

    @Test func theWallsGlowInTheEveningAndGoBlueAtDusk() {
        let r = RomeRig(seed: 7, hour: 12)
        let L = r.scene.layout
        // A patch of plain wall: the church's upper order, left of the clock.
        let cb = L.front[L.church]
        let px = cb.x + cb.w / 4 + cb.w / 14 + 4, py = cb.roofY + 8
        func wall(at hour: Double) -> (r: Double, g: Double, b: Double) {
            r.scene.place(hour: hour)
            r.render()
            return r.mean(x: px, y: py, w: 4, h: 4)
        }
        let noon = wall(at: 12.5), golden = wall(at: 17.8), dusk = wall(at: 20.6), night = wall(at: 2)
        #expect(golden.r > golden.b * 2, "golden hour: the wall is orange (\(golden))")
        #expect(golden.r - golden.b > noon.r - noon.b + 30, "warmer than noon (\(noon) → \(golden))")
        #expect(dusk.b > dusk.r, "dusk: the wall is blue (\(dusk))")
        #expect(night.r + night.g + night.b < dusk.r + dusk.g + dusk.b + 30)
        #expect(noon.r + noon.g + noon.b > 500, "noon is bright (\(noon))")
        // The sky's top: blue at noon, near black at night.
        r.scene.place(hour: 2); r.render()
        let top = r.mean(x: 2, y: 1, w: 12, h: 3)
        #expect(top.r + top.g + top.b < 120, "the night sky is dark (\(top))")
    }

    /// Autumn's low light: on a day of the cooler months (seed 12) the afternoon is golden sooner, the sun
    /// rides lower and the shadows are longer than on a summer day (seed 7) at the same hour.
    @Test func autumnsLightIsLowerAndComesSooner() {
        let summer = RomeRig(seed: 7, hour: 16), autumn = RomeRig(seed: 12, hour: 16)
        #expect(!summer.scene.starlingSeason && autumn.scene.starlingSeason)
        #expect(autumn.scene.light.tintB < summer.scene.light.tintB - 0.05, "the afternoon is golden sooner")
        #expect(autumn.scene.light.tintR >= summer.scene.light.tintR)
        #expect(autumn.scene.shadowPx > summer.scene.shadowPx, "longer shadows (\(summer.scene.shadowPx) → \(autumn.scene.shadowPx))")
        summer.scene.place(hour: 13); autumn.scene.place(hour: 13)
        #expect(autumn.scene.sunPosition().y > summer.scene.sunPosition().y + 4, "a lower sun at noon")
        // Before eleven and from the golden hour on, the light is the same.
        summer.scene.place(hour: 9); autumn.scene.place(hour: 9)
        #expect(autumn.scene.light == summer.scene.light)
        summer.scene.place(hour: 18.2); autumn.scene.place(hour: 18.2)
        #expect(autumn.scene.light == summer.scene.light)
    }

    @Test func theLampsComeOnOneByOne() {
        let r = RomeRig(seed: 7, hour: 18)
        var counts: [Int] = []
        for hour in [18.0, 19.5, 19.9, 20.1, 20.3, 21.5] {
            r.scene.place(hour: hour)
            counts.append(r.scene.layout.lamps.indices.filter { r.scene.lampOn($0) && r.scene.light.lamps > 0.25 }.count)
        }
        #expect(counts.first == 0)
        #expect(counts.last == r.scene.layout.lamps.count)
        #expect(counts == counts.sorted(), "never fewer as the dusk deepens: \(counts)")
        #expect(Set(counts).count >= 3, "not all at once: \(counts)")
    }

    @Test func shuttersOpenInTheMorningAndCloseForTheRest() {
        let r = RomeRig(seed: 7, hour: 4)
        func open() -> Int { r.scene.shutters.filter { $0 == 2 }.count }
        let n = r.scene.layout.windows.count
        #expect(n > 20)
        let night = open()
        r.scene.place(hour: 10); let morning = open()
        r.scene.place(hour: 14.2); let rest = open()
        r.scene.place(hour: 18); let evening = open()
        #expect(night < n / 3, "night: \(night) of \(n) open")
        #expect(morning > n * 9 / 10, "morning: \(morning) of \(n)")
        #expect(rest < morning - n / 4, "the afternoon rest: \(rest) of \(n)")
        #expect(evening > n * 9 / 10)
        // They move by themselves as the hour comes, a leaf at a time.
        r.scene.place(hour: 12.85)
        var states = Set<UInt8>()
        r.run(60) { _ in for s in r.scene.shutters { states.insert(s) } }
        #expect(states == [0, 1, 2])
        #expect(open() < morning)
    }

    // MARK: The bar

    /// Burn-in: across the scene's whole day (twenty simulated minutes), no pixel is bright in more than
    /// 60% of the samples — the night, the dusk and the dawn give every sunlit wall its rest.
    @Test(arguments: SoakLength.some([0, 4]))
    func nothingBrightStaysStill(weather: Int) {
        let r = RomeRig(size: PixelSize(width: 480, height: 310), seed: 3, hour: 6, weather: weather)
        var lit = [Int](repeating: 0, count: r.size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            r.run(5)
            r.render()
            for i in 0..<lit.count where RGB(packed: r.canvas.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] }!
        let share = Double(lit[worst]) / Double(samples)
        let top = lit.indices.sorted { lit[$0] > lit[$1] }.prefix(6).map { "(\($0 % r.size.width),\($0 / r.size.width)) \(lit[$0] * 100 / samples)%" }
        print("rome burn-in top: \(top)")
        print("rome nothingBrightStaysStill weather \(weather): worst pixel bright in \(Int(share * 100))% of samples at (\(worst % r.size.width), \(worst / r.size.width))")
        if SoakLength.provesBars { #expect(share < 0.6, "pixel (\(worst % r.size.width), \(worst / r.size.width)) bright in \(Int(share * 100))% of samples") }
    }

    /// Full, never empty: at every hour something moves in each third of the frame, left to right and
    /// top to bottom, within a few seconds.
    @Test(arguments: [2.0, 6.2, 9.0, 13.5, 17.5, 19.4, 21.0, 23.6])
    func somethingMovesInEveryThird(hour: Double) {
        let r = RomeRig(seed: 12, hour: hour)
        r.run(3)
        r.render()
        var before = [UInt32](r.canvas.pixels)
        var changed = [Bool](repeating: false, count: r.size.count)
        for _ in 0..<8 {
            r.run(1)
            r.render()
            for i in 0..<changed.count where r.canvas.pixels[i] != before[i] { changed[i] = true }
            before = [UInt32](r.canvas.pixels)
        }
        let W = r.size.width, H = r.size.height
        for third in 0..<3 {
            var across = 0, down = 0
            for y in 0..<H {
                for x in 0..<W where changed[y * W + x] {
                    if x * 3 / W == third { across += 1 }
                    if y * 3 / H == third { down += 1 }
                }
            }
            #expect(across >= 12, "hour \(hour): the \(["left", "middle", "right"][third]) third is still (\(across) pixels moved)")
            #expect(down >= 12, "hour \(hour): the \(["top", "middle", "bottom"][third]) third is still (\(down) pixels moved)")
        }
    }

    // MARK: The pointer

    @Test func aCoinInTheFountainArcsInAndRings() {
        let a = RomeRig(seed: 7, hour: 10), b = RomeRig(seed: 7, hour: 10)
        a.run(3); b.run(3)
        let L = a.scene.layout
        b.scene.pointerClicked(x: Double(L.fountainX) + 6, y: Double(L.fountainY) + 1)
        #expect(b.scene.coins.count == 1)
        b.run(0.25); a.run(0.25)
        a.render(); b.render()
        #expect(a.hash() != b.hash(), "the coin shows in the air")
        b.run(0.6); a.run(0.6)
        #expect(b.scene.coins.isEmpty)
        #expect(b.scene.rings.count == 1)
        a.render(); b.render()
        #expect(a.hash() != b.hash(), "the ring shows on the water")
        b.run(4); a.run(4)
        #expect(b.scene.rings.isEmpty)
        a.render(); b.render()
        #expect(a.hash() == b.hash(), "and then the water is as it would have been")
    }

    @Test func aClickedWindowTurnsItsShuttersAndSomeoneLooksOut() {
        let r = RomeRig(seed: 7, hour: 1)
        r.run(1)
        let L = r.scene.layout
        let i = L.windows.indices.first { r.scene.shutters[$0] == 0 && L.windows[$0].x > 12 && L.windows[$0].x < r.size.width - 12 }!
        let w = L.windows[i]
        let cx = Double(w.x) + Double(w.w) / 2, cy = Double(w.y) + Double(w.h) / 2
        r.render()
        let before = r.hash()
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(1.5)
        #expect(r.scene.shutters[i] == 2, "it opens")
        #expect(r.scene.lookers.contains { $0.window == i })
        r.render()
        #expect(r.hash() != before)
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(1.5)
        #expect(r.scene.shutters[i] == 0, "and closes at the next click")
        #expect(!r.scene.lookers.contains { $0.window == i })
        // A clicked window goes back to its own hours after a while.
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(30)
        #expect(r.scene.shutters[i] == 2)
        r.run(15)
        #expect(r.scene.shutters[i] == 0)
    }

    @Test func theBellSendsThePigeonsUpAndTheyComeBack() {
        // 09:03: the next hour's own bell is more than the test's 25 s away.
        let r = RomeRig(seed: 7, hour: 9.05)
        r.run(2)
        #expect(r.scene.pigeons.count >= 6)
        #expect(r.scene.pigeons.allSatisfy { $0.state == 0 })
        let L = r.scene.layout
        r.scene.pointerClicked(x: Double(L.bellX), y: Double(L.bellY) + 2)
        #expect(r.scene.bellRing > 3)
        #expect(r.scene.pigeons.allSatisfy { $0.state == 1 })
        r.run(2)
        let groundTop = Double(L.groundY)
        #expect(r.scene.pigeons.allSatisfy { $0.y < groundTop }, "they are in the air")
        r.run(21)
        #expect(r.scene.pigeons.allSatisfy { $0.state == 0 }, "and down again")
        // The hours ring by themselves.
        let q = RomeRig(seed: 7, hour: 10.97)
        q.run(2.5)
        #expect(q.scene.bellRing > 0)
        #expect(q.scene.pigeons.contains { $0.state != 0 })
    }

    @Test func pigeonsShuffleAwayFromThePointerAndACatWatchesIt() {
        let r = RomeRig(seed: 7, hour: 10.2)
        r.run(2)
        let g = r.scene.pigeonGround()
        let k = r.scene.pigeons.indices.first { r.scene.pigeons[$0].x < g.x1 - 24 }!
        let p = r.scene.pigeons[k]
        r.scene.pointerMoved(x: p.x - 16, y: p.y)
        r.run(1.5)
        #expect(r.scene.pigeons[k].x > p.x + 3, "it walked off, away from the pointer")
        #expect(r.scene.pigeons[k].state == 0)
        #expect(r.scene.butterfly != nil, "the pointer has its butterfly")
        let L = r.scene.layout
        r.scene.pointerMoved(x: r.scene.ruinCat.x + 20, y: Double(L.columnY) - 4)
        r.run(0.5)
        #expect(r.scene.ruinCat.state == 2, "the cat on the ruins watches")
        r.scene.pointerLeft()
        r.run(6)
        #expect(r.scene.ruinCat.state != 2)
        #expect(r.scene.butterfly == nil)
    }

    @Test func aClickedTableBringsTheWaiter() {
        let r = RomeRig(seed: 7, hour: 10.2)
        let L = r.scene.layout
        #expect(!L.tables.isEmpty)
        r.scene.waiter.state = 0
        r.scene.waiter.timer = 60
        let t = L.tables[L.tables.count - 1]
        r.scene.pointerClicked(x: Double(t.x) + 6, y: Double(t.y) - 6)
        r.run(0.5)
        #expect(r.scene.waiter.state == 1)
        #expect(r.scene.waiter.table == L.tables.count - 1)
        var served = false
        r.run(20) { _ in if r.scene.waiter.state == 2 { served = true } }
        #expect(served, "he reached the table")
    }

    /// Plan §5's click storm: 400 clicks at scattered points across 20 simulated seconds, in the dry and
    /// in the rain; every list stays bounded (coins 8, rings 12, lookers 6, crumbs 6, walkers 16,
    /// vehicles 5); then, after a settle, one more click in the fountain still visibly answers.
    @Test(arguments: SoakLength.some([(10.2, 0), (18.5, 0), (21.5, 2)]))
    func aClickStormLeavesItAnswering(hour: Double, weather: Int) {
        let a = RomeRig(seed: 14, hour: hour, weather: weather), b = RomeRig(seed: 14, hour: hour, weather: weather)
        let L = a.scene.layout
        var rng = SplitMix64(seed: 99)
        var clicks = 0
        for f in 0..<240 {
            // 400 clicks over 240 frames: one or two a frame, half of them where a click answers.
            let n = f % 3 == 2 ? 1 : 2
            for _ in 0..<n where clicks < 400 {
                var x = rng.range(0, Double(a.size.width)), y = rng.range(0, Double(a.size.height))
                switch clicks % 6 {
                case 0: x = Double(L.fountainX) + rng.range(-20, 20); y = Double(L.fountainY) + rng.range(-5, 5)
                case 1:
                    let w = L.windows[rng.int(0, L.windows.count - 1)]
                    x = Double(w.x) + 1; y = Double(w.y) + 2
                case 2: x = Double(L.bellX); y = Double(L.bellY)
                default: break
                }
                a.scene.pointerMoved(x: x, y: y); b.scene.pointerMoved(x: x, y: y)
                a.scene.pointerClicked(x: x, y: y); b.scene.pointerClicked(x: x, y: y)
                clicks += 1
            }
            a.step(); b.step()
            for s in [a.scene, b.scene] {
                #expect(s.coins.count <= 8)
                #expect(s.rings.count <= 12)
                #expect(s.lookers.count <= 6)
                #expect(s.crumbs.count <= 6)
                #expect(s.walkers.count <= 16)
                #expect(s.vehicles.count <= 5)
            }
        }
        #expect(clicks == 400)
        a.scene.pointerLeft(); b.scene.pointerLeft()
        a.run(8); b.run(8)
        a.render(); b.render()
        #expect(a.hash() == b.hash(), "the two runs are the same until the last click")
        // One more: a coin.
        b.scene.pointerClicked(x: Double(L.fountainX) - 5, y: Double(L.fountainY) + 1)
        #expect(b.scene.coins.count == 1)
        var differed = 0
        for _ in 0..<18 {
            a.step(); b.step()
            a.render(); b.render()
            if a.hash() != b.hash() { differed += 1 }
        }
        #expect(differed >= 12, "the coin and its ring show (\(differed) of 18 frames differ)")
        // And a window still answers too.
        if let i = L.windows.indices.first(where: { L.windows[$0].x > 12 }) {
            let before = b.scene.shutterWant[i]
            b.scene.pointerClicked(x: Double(L.windows[i].x) + 1, y: Double(L.windows[i].y) + 2)
            #expect(b.scene.shutterWant[i] != before)
        }
    }

    // MARK: Weather

    @Test func theDownpourEmptiesThePiazzaAndWetsTheCobbles() {
        let r = RomeRig(seed: 7, hour: 16.5)
        r.run(20)
        let dry = r.scene.walkers.count
        #expect(dry >= 4)
        r.render()
        let L = r.scene.layout
        let sunny = r.mean(x: 4, y: L.groundY + 6, w: 40, h: 6)
        r.scene.place(weather: 2)
        r.run(45)
        #expect(r.scene.walkers.count < dry, "they hurry off (\(dry) → \(r.scene.walkers.count))")
        #expect(r.scene.rainWet > 0.9)
        #expect(r.scene.cafeShare() == 0)
        r.render()
        let wet = r.mean(x: 4, y: L.groundY + 6, w: 40, h: 6)
        #expect(wet.r < sunny.r - 20, "the light goes grey (\(sunny) → \(wet))")
        // It clears; the stones dry.
        r.scene.place(weather: 0)
        r.scene.rainWet = 1
        r.run(70)
        #expect(r.scene.rainWet < 0.05)
    }

    /// A dev aid, off unless ROME_FRAMES names a folder: the day's stations and the weathers as PNGs.
    @Test func writeFramesWhenAsked() {
        guard let dir = ProcessInfo.processInfo.environment["ROME_FRAMES"] else { return }
        let sizeText = ProcessInfo.processInfo.environment["ROME_SIZE"] ?? "576x373"
        let parts = sizeText.split(separator: "x").compactMap { Int($0) }
        let size = PixelSize(width: parts.first ?? 576, height: parts.last ?? 373)
        // ROME_SEED picks the day (seed 12 is one of autumn's, with its low light and starlings).
        let seed = UInt64(ProcessInfo.processInfo.environment["ROME_SEED"] ?? "") ?? 7
        let stations: [(String, Double, Int)] = [("0-dawn", 5.9, 0), ("1-morning", 8.2, 0), ("2-midday", 13, 0), ("3-golden", 17.6, 0),
                                                 ("4-sunset", 19.2, 0), ("5-dusk", 20.2, 0), ("6-night", 23.4, 0), ("7-rain", 16.8, 2),
                                                 ("8-scirocco", 15, 4), ("9-rain-night", 21.2, 2)]
        for (name, hour, weather) in stations {
            let r = RomeRig(size: size, seed: seed, hour: hour, weather: weather)
            var hand = WanderPointer(size: size, seed: 5)
            r.run(14) { _ in r.drive(&hand) }
            r.render()
            r.writePNG(URL(fileURLWithPath: dir).appendingPathComponent("rome-\(name).png"), scale: size.width > 600 ? 1 : 2)
        }
    }
}

