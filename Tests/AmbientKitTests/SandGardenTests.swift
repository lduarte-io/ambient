import Foundation
import Testing
@testable import AmbientKit

@Suite struct SandGardenTests {
    let size = PixelSize(width: 288, height: 187)

    func run(_ g: SandGarden, seconds: Double) {
        for _ in 0..<Int(seconds * 12) { g.update(dt: 1.0 / 12) }
    }

    /// The picture as the Director shows it: dithered to 1 bit (0 or 255 per pixel).
    func shown(_ g: SandGarden, _ canvas: Canvas) -> [UInt8] {
        canvas.clear()
        g.draw(into: canvas)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: canvas.size.count)
        defer { frame.deallocate() }
        canvas.dither(into: frame)
        return Array(frame)
    }

    func litShare(_ p: [UInt8]) -> Double { Double(p.filter { $0 == 255 }.count) / Double(p.count) }

    /// Run until the rake is resting with nothing left to do, so a pebble set down now is ringed at once.
    func untilResting(_ g: SandGarden) {
        var guardSteps = 0
        while !(g.stage == .rest && g.stroke == nil && g.restLeft > 60), guardSteps < 12 * 900 {
            g.update(dt: 1.0 / 12)
            guardSteps += 1
        }
        #expect(g.stage == .rest)
    }

    /// A spot of open sand, well clear of every stone and its rings.
    func openSand(_ g: SandGarden) -> Vec2 {
        var rng = SplitMix64(seed: 99)
        for _ in 0..<500 {
            let p = Vec2(rng.range(0.15, 0.85) * g.bounds.x, rng.range(0.15, 0.85) * g.bounds.y)
            if g.stones.allSatisfy({ $0.center.distance(to: p) > $0.shape.maxRadius + Double($0.rings + 5) * g.period }) { return p }
        }
        return Vec2(g.bounds.x * 0.5, g.bounds.y * 0.9)
    }

    func drive(_ g: SandGarden, _ p: inout WanderPointer) {
        p.advance(dt: 1.0 / 12) { e in
            switch e {
            case let .moved(x, y): g.pointerMoved(x: x, y: y)
            case let .clicked(x, y): g.pointerClicked(x: x, y: y)
            case .left: g.pointerLeft()
            }
        }
        g.update(dt: 1.0 / 12)
    }

    // MARK: Determinism

    @Test func theSameSeedBuildsTheSameGardenAndAnotherSeedAnother() {
        let a = SandGarden(size: size, seed: 42), b = SandGarden(size: size, seed: 42), c = SandGarden(size: size, seed: 43)
        let ca = Canvas(size: size), cb = Canvas(size: size), cc = Canvas(size: size)
        var pointerA = WanderPointer(size: size, seed: 5), pointerB = WanderPointer(size: size, seed: 5)
        for step in 0..<(12 * 60) {
            drive(a, &pointerA); drive(b, &pointerB)
            c.update(dt: 1.0 / 12)
            if step % 120 == 119 { #expect(shown(a, ca) == shown(b, cb), "the twins parted at step \(step)") }
        }
        #expect(shown(a, ca) != shown(c, cc))
        #expect(a.stones.contains { $0.isPebble }, "the scripted pointer never set a pebble down")
    }

    // MARK: Calm

    /// Mostly dark at every stage of a cycle: fine lines and sparse grain, never a field of white.
    @Test func itStaysMostlyDarkThroughACycle() {
        let g = SandGarden(size: size, seed: 5)
        let canvas = Canvas(size: size)
        var darkest = 1.0, brightest = 0.0
        for _ in 0..<SoakLength.count(40) {
            run(g, seconds: 15)
            let lit = litShare(shown(g, canvas))
            darkest = min(darkest, lit); brightest = max(brightest, lit)
        }
        print("sand-garden lit share over 10 minutes: \(Int(darkest * 100))% … \(Int(brightest * 100))%")
        #expect(darkest > 0.03, "the garden went black (\(darkest))")
        #expect(brightest < 0.3, "the garden is too bright (\(brightest))")
    }

    // MARK: Burn-in (rail 8, before the host's orbit)

    /// Sampled every 5 s for 20 minutes, no pixel is lit in most of the samples: the comb creeps, the
    /// moon circles, the pool of light wanders, the grains change places, the garden is re-raked. With
    /// pebbles and a leaf on the sand too.
    @Test func nothingBrightStaysStill() {
        let g = SandGarden(size: size, seed: 17)
        let canvas = Canvas(size: size)
        if !g.leaves.contains(where: { $0.state == .resting }) { g.leaves.append(g.makeLeaf(resting: true)) }
        for k in 0..<5 { g.pointerClicked(x: 40 + Double(k) * 50, y: 150 - Double(k) * 25) }
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<60 { g.update(dt: 1.0 / 12) }
            canvas.clear()
            g.draw(into: canvas)
            canvas.dither(into: frame)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("sand-garden nothingBrightStaysStill: worst pixel lit in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    // MARK: The rake

    @Test func theRakeWorksThroughItsWholeCycleAndBeginsAgain() {
        let size = PixelSize(width: 144, height: 94)
        let g = SandGarden(size: size, seed: 21)
        var seen = Set<String>()
        var mostCombed = 0.0, leastCombed = 1.0
        for step in 0..<SoakLength.count(12 * 60 * 14) {
            g.update(dt: 1.0 / 12)
            seen.insert("\(g.stage)")
            if step % 120 == 0 {
                var combed = 0
                for i in 0..<size.count where g.sand.amp[i] > 0.25 { combed += 1 }
                let share = Double(combed) / Double(size.count)
                mostCombed = max(mostCombed, share); leastCombed = min(leastCombed, share)
            }
        }
        if SoakLength.provesBars {
            #expect(seen == ["smoothing", "lines", "rings", "rest"])
            #expect(g.cycle >= 3, "only \(g.cycle) cycles in 14 minutes")
            #expect(mostCombed > 0.85, "at its fullest the comb covered \(mostCombed)")
            #expect(leastCombed < 0.1, "the board never smoothed it: \(leastCombed)")
        }
        #expect(g.stones.filter { !$0.isPebble }.count == 3)
        for i in 0..<size.count {
            #expect(g.sand.phase[i].isFinite && g.sand.amp[i].isFinite)
        }
    }

    /// The board never meets the sand in a ruled line: mid-pass, a line across its band just behind
    /// the head crosses both sand it has smoothed and sand it has not reached yet.
    @Test func theBoardsFrontIsRaggedNotRuled() {
        let g = SandGarden(size: size, seed: 4)
        var found: SandGarden.Sweep?
        for _ in 0..<(12 * 900) {
            g.update(dt: 1.0 / 12)
            if case .sweep(let sw)? = g.stroke, sw.isBoard, abs(sw.u - sw.start) > 0.5 * abs(sw.end - sw.start) {
                found = sw
                break
            }
        }
        guard let sw = found else { Issue.record("no board pass in 15 minutes"); return }
        let sign = sw.end > sw.start ? 1.0 : -1.0
        let u = sw.u - sign * 0.5 * g.boardRagged
        var smoothed = 0, waiting = 0
        var v = sw.lo + 2
        while v < sw.hi - 2 {
            let x = ifloor(u * sw.cosA - v * sw.sinA), y = ifloor(u * sw.sinA + v * sw.cosA)
            v += 1
            guard x >= 0, y >= 0, x < size.width, y < size.height else { continue }
            let a = g.sand.amp[y * size.width + x]
            guard a >= 0 else { continue }
            if a <= SandGarden.Sand.smoothed + 1e-4 { smoothed += 1 } else { waiting += 1 }
        }
        #expect(smoothed > 3 && waiting > 3, "the board's front is a straight line (\(smoothed) smoothed, \(waiting) waiting)")
    }

    @Test func everyStoneGetsItsRings() {
        let g = SandGarden(size: size, seed: 6)
        untilResting(g)
        for st in g.stones {
            #expect(st.ringedCycle == g.cycle)
            // Walk outward from the stone: bare collar, then grooves whose normals point along the ray.
            var ringed = 0, probes = 0
            for k in 0..<24 {
                let a = Double(k) / 24 * 2 * .pi
                let r = st.shape.outline(a) + g.collar + g.period * 1.5
                let x = ifloor(st.center.x + cos(a) * r), y = ifloor(st.center.y + sin(a) * r)
                guard x >= 0, y >= 0, x < size.width, y < size.height else { continue }
                probes += 1
                let i = y * size.width + x
                if g.sand.amp[i] > 0.25, abs(Double(g.sand.nx[i]) * cos(a) + Double(g.sand.ny[i]) * sin(a)) > 0.8 { ringed += 1 }
            }
            #expect(Double(ringed) >= 0.8 * Double(probes), "stone \(st.id): \(ringed) of \(probes) probes ringed")
        }
    }

    @Test func theRakeCombsAroundALeaf() {
        // Find a garden that begins with a leaf lying on it, and let the first comb finish.
        var garden: SandGarden?
        for seed in UInt64(1)...40 {
            let g = SandGarden(size: size, seed: seed)
            if g.leaves.contains(where: { $0.state == .resting }) { garden = g; break }
        }
        guard let g = garden, let leaf = g.leaves.first else {
            Issue.record("no seed in 1...40 begins with a leaf")
            return
        }
        while g.stage == .lines { g.update(dt: 1.0 / 12) }
        let c = g.leafMiddle(leaf), w = size.width
        let i = ifloor(c.y) * w + ifloor(c.x)
        #expect(g.sand.amp[i] < 0.25, "the rake combed straight over the leaf")
        // Beside the leaf (across the comb) the sand is combed, and the grooves there are pressed
        // together: the comb coordinate changes faster than one pixel per pixel.
        let across = Vec2(-g.pattern.sinA, g.pattern.cosA)
        let beside = c + across * (leaf.length * g.leafClearance + 2)
        let j = ifloor(beside.y) * w + ifloor(beside.x)
        #expect(g.sand.amp[j] > 0.25)
        let squeeze = abs(g.pattern.psi(beside.x + across.x, beside.y + across.y) - g.pattern.psi(beside.x, beside.y))
        #expect(squeeze > 1.3, "the lines beside the leaf are not bent around it (\(squeeze))")
        // Far from it the comb is straight.
        let far = abs(g.pattern.psi(c.x + 300 * across.x + across.x, c.y + 300 * across.y + across.y) - g.pattern.psi(c.x + 300 * across.x, c.y + 300 * across.y))
        #expect(abs(far - 1) < 0.25)
    }

    // MARK: The pointer

    @Test func aClickSetsDownAPebbleAndTheRakeRingsItOnItsNextPass() {
        let g = SandGarden(size: size, seed: 12)
        untilResting(g)
        let spot = openSand(g)
        let before = g.stones.count
        g.pointerClicked(x: spot.x, y: spot.y)
        #expect(g.stones.count == before + 1)
        guard let pebble = g.stones.last else { return }
        #expect(pebble.isPebble && pebble.state == .descending)
        #expect(pebble.center.distance(to: spot) < 1.5)
        run(g, seconds: 2)
        guard let down = g.stones.first(where: { $0.id == pebble.id }) else { Issue.record("the pebble vanished"); return }
        #expect(down.state == .resting)
        let i = ifloor(down.center.y) * size.width + ifloor(down.center.x)
        #expect(g.sand.amp[i] < 0, "the pebble is not on the sand")
        #expect(down.ringedCycle < g.cycle)
        run(g, seconds: 25)
        #expect(g.stones.first { $0.id == pebble.id }?.ringedCycle == g.cycle, "the rake did not ring the pebble")
        var ringed = 0
        for k in 0..<16 {
            let a = Double(k) / 16 * 2 * .pi
            let r = down.shape.outline(a) + g.collar + g.period
            let j = ifloor(down.center.y + sin(a) * r) * size.width + ifloor(down.center.x + cos(a) * r)
            if g.sand.amp[j] > 0.5, abs(Double(g.sand.nx[j]) * cos(a) + Double(g.sand.ny[j]) * sin(a)) > 0.8 { ringed += 1 }
        }
        #expect(ringed >= 13, "\(ringed) of 16 probes around the pebble are ringed")
    }

    @Test func pebblesNeverLandOnAStoneAndOldOnesAreLiftedAway() {
        let size = PixelSize(width: 144, height: 94)
        let g = SandGarden(size: size, seed: 30)
        let big = g.stones[0]
        // Eight clicks, the first three straight onto the biggest stone.
        for k in 0..<8 {
            let p = k < 3 ? big.center : Vec2(15 + Double(k) * 14, 15 + Double(k % 3) * 30)
            g.pointerClicked(x: p.x, y: p.y)
            run(g, seconds: 1.5)
        }
        run(g, seconds: 6)
        let pebbles = g.stones.filter { $0.isPebble && $0.state == .resting }
        #expect(pebbles.count == SandGarden.maxPebbles, "\(pebbles.count) pebbles rest on the sand")
        for p in g.stones where p.isPebble {
            for s in g.stones where s.id != p.id && s.state == .resting && p.state == .resting {
                #expect(p.center.distance(to: s.center) >= s.shape.maxRadius + p.shape.maxRadius - 0.5, "pebble \(p.id) sits on stone \(s.id)")
            }
        }
        // In time they are all lifted away, and the three stones remain.
        run(g, seconds: SoakLength.seconds(60 * 22))
        guard SoakLength.provesBars else { return }
        #expect(!g.stones.contains { $0.isPebble }, "\(g.stones.filter { $0.isPebble }.count) pebbles were never lifted")
        #expect(g.stones.filter { !$0.isPebble && $0.state == .resting }.count == 3)
    }

    /// The cursor is hidden, so the garden draws its own stand-in: a pebble carried over the sand (its
    /// shadow beneath it), drawn at the pointer and nowhere else, gone once the pointer rests.
    @Test func aMovingPointerCarriesAPebbleAndAStillOneLetsItGo() {
        let g = SandGarden(size: size, seed: 15), twin = SandGarden(size: size, seed: 15)
        let cg = Canvas(size: size), ct = Canvas(size: size)
        run(g, seconds: 1); run(twin, seconds: 1)
        #expect(shown(g, cg) == shown(twin, ct))
        let spot = openSand(g)
        for k in 0..<12 {
            g.pointerMoved(x: spot.x - 12 + Double(k), y: spot.y)
            g.update(dt: 1.0 / 12); twin.update(dt: 1.0 / 12)
        }
        #expect(g.held != nil && g.hoverPresence > 0.9)
        #expect(g.hover.distance(to: spot) < 4, "the carried pebble is not at the pointer")
        let a = shown(g, cg), b = shown(twin, ct)
        var near = 0, far = 0
        for y in 0..<size.height {
            for x in 0..<size.width where a[y * size.width + x] != b[y * size.width + x] {
                if Vec2(Double(x), Double(y)).distance(to: spot) < 30 { near += 1 } else { far += 1 }
            }
        }
        #expect(near > 20, "nothing is drawn at the pointer (\(near) pixels differ)")
        #expect(far == 0, "\(far) pixels differ away from the pointer")
        g.pointerLeft()
        run(g, seconds: 4)
        #expect(g.hoverPresence < 0.03)
        // Nonsense from the host is harmless.
        g.pointerMoved(x: .nan, y: 3); g.pointerClicked(x: .infinity, y: -.infinity); g.pointerClicked(x: -500, y: 9000)
        run(g, seconds: 3)
        #expect(g.stones.allSatisfy { $0.center.isFinite && $0.center.x > 0 && $0.center.x < g.bounds.x && $0.center.y > 0 && $0.center.y < g.bounds.y })
    }

    // MARK: Many stones (VX-1035 S1: "the rocks in the zen garden i'm not sure if they're stopping the
    // raking appropriately if you place a lot of them")

    func resting(_ g: SandGarden) -> [SandGarden.Stone] { g.stones.filter { $0.state == .resting } }

    /// The lists a busy hand fills stay bounded.
    func expectBounded(_ g: SandGarden, _ when: String) {
        let pebbles = g.stones.filter { $0.isPebble }
        #expect(pebbles.filter { $0.state == .resting }.count <= SandGarden.maxPebbles, "\(when): too many pebbles rest")
        #expect(pebbles.filter { $0.state == .descending }.count <= SandGarden.maxDescending, "\(when)")
        #expect(g.waiting.count <= SandGarden.maxWaiting, "\(when)")
        #expect(g.mends.count <= SandGarden.maxMends, "\(when)")
        #expect(g.stones.count <= 3 + SandGarden.maxPebbles + SandGarden.maxDescending + 12, "\(when): \(g.stones.count) stones")
        #expect(g.leaves.count <= 2, "\(when)")
    }

    /// The rake is done for now: resting, nothing in hand, every stone ringed, nothing to mend.
    func untilIdle(_ g: SandGarden, within seconds: Double = 120) {
        var n = 0
        while n < Int(seconds * 12), !(g.stage == .rest && g.stroke == nil && !g.handBusy && g.mends.isEmpty
                                       && g.stones.allSatisfy { $0.state != .descending && ($0.state != .resting || $0.ringedCycle == g.cycle) }) {
            g.update(dt: 1.0 / 12)
            n += 1
        }
    }

    /// §5's pin: 400 clicks at scattered points across 20 seconds. Red on the old code: a click past four
    /// pebbles in the air was dropped, and pebbles landing together lifted only one of the oldest, so
    /// more than four lay on the sand. Now a click that cannot land at once waits its turn (the newest
    /// waiting win), the oldest pebbles lift to make room however many land together, the last click
    /// of the storm lands, and after a settle one more click still answers — whichever stage the rake
    /// is at when the storm begins.
    @Test(arguments: SoakLength.some(["smoothing", "lines", "rings", "rest"]))
    func aClickStormLeavesTheGardenAnswering(stage: String) {
        let a = SandGarden(size: size, seed: 9), b = SandGarden(size: size, seed: 9)
        for _ in 0..<(12 * 900) where "\(a.stage)" != stage {
            a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12)
        }
        #expect("\(a.stage)" == stage)
        var rng = SplitMix64(seed: 400)
        var last = Vec2.zero
        for k in 0..<400 {
            last = Vec2(rng.range(0, a.bounds.x), rng.range(0, a.bounds.y))
            for g in [a, b] {
                g.pointerClicked(x: last.x, y: last.y)
                g.update(dt: 0.05)
            }
            if k % 10 == 9 { expectBounded(a, "click \(k + 1)") }
        }
        run(a, seconds: 4); run(b, seconds: 4)
        expectBounded(a, "after the storm")
        let reach = 2 * (8.5 * a.unit * sqrt(1.45) * 1.2) + 3
        #expect(a.stones.contains { $0.isPebble && $0.state == .resting && $0.center.distance(to: last) < reach },
                "the storm's last click never landed")
        run(a, seconds: 20); run(b, seconds: 20)
        let spot = openSand(a)
        a.pointerClicked(x: spot.x, y: spot.y)
        run(a, seconds: 3); run(b, seconds: 3)
        #expect(a.stones.contains { $0.isPebble && $0.state == .resting && $0.center.distance(to: spot) < 1.5 },
                "the click after the storm set nothing down")
        let ca = Canvas(size: size), cb = Canvas(size: size)
        let fa = shown(a, ca), fb = shown(b, cb)
        var near = 0
        for y in 0..<size.height {
            for x in 0..<size.width where fa[y * size.width + x] != fb[y * size.width + x] {
                if Vec2(Double(x), Double(y)).distance(to: spot) < 20 { near += 1 }
            }
        }
        // A pebble at this size is a few pixels across: its shading and shadow change a handful of them.
        #expect(near >= 5, "the click after the storm changed \(near) pixels round it")
        expectBounded(a, "at the end")
    }

    /// Four pebbles set down hard against the three stones, inside their rings: once the rake has
    /// walked them all, no stone's rings run through another's bare rim, every stone's own rings run
    /// round it, and between the stones the comb's lines run straight. Red on the old code: each
    /// stone's rings were stamped over everything within their reach, a neighbour's rim included.
    @Test func noRingRunsThroughAStoneWithEveryPebbleDown() {
        let size = PixelSize(width: 576, height: 373)
        let g = SandGarden(size: size, seed: 6)
        untilResting(g)
        let big = g.stones.filter { !$0.isPebble }
        for k in 0..<SandGarden.maxPebbles {
            let s = big[k % big.count]
            // Out from the stone, away from the garden's middle, just past its bare rim.
            let away = (s.center - Vec2(Double(size.width) / 2, Double(size.height) / 2)).normalized.rotated(by: Double(k) * 1.3 - 0.6)
            let p = s.center + away * (s.shape.outline(away.heading) + g.collar + 1.4 * g.period + 7 * g.unit)
            g.pointerClicked(x: p.x, y: p.y)
            run(g, seconds: 2.5)
        }
        untilIdle(g)
        let stones = resting(g)
        #expect(stones.filter { $0.isPebble }.count == SandGarden.maxPebbles)
        var rimCut = 0, rim = 0, ringsAskew = 0, rings = 0, linesAskew = 0, lines = 0
        for y in 0..<size.height {
            for x in 0..<size.width {
                let i = y * size.width + x
                guard g.sand.amp[i] >= 0 else { continue }
                let px = Double(x) + 0.5, py = Double(y) + 0.5
                var best = Double.infinity, owner = 0, outside = Double.infinity
                for (k, s) in stones.enumerated() {
                    let rho = s.shape.rho(px - s.center.x, py - s.center.y)
                    if rho < best { best = rho; owner = k }
                    outside = min(outside, rho - g.ringReach(s))
                }
                let s = stones[owner]
                let n = Vec2(Double(g.sand.nx[i]), Double(g.sand.ny[i]))
                if best > 0.8, best < g.collar - 0.8 {
                    rim += 1
                    if g.sand.amp[i] > 0.05 { rimCut += 1 }
                } else if best > g.collar + 1, best < g.collar + 1.5 * g.period {
                    // Its own rings: the groove normal points along the stone's own outward gradient.
                    let ox = px - s.center.x, oy = py - s.center.y
                    let grad = Vec2(s.shape.rho(ox + 1, oy) - best, s.shape.rho(ox, oy + 1) - best).normalized
                    rings += 1
                    if abs(n.dot(grad)) < 0.8 { ringsAskew += 1 }
                } else if outside > 3, !g.pattern.spared(px, py), g.leaves.allSatisfy({ $0.position.distance(to: Vec2(px, py)) > $0.length }) {
                    let p = g.pattern.psi(px, py)
                    let grad = Vec2(g.pattern.psi(px + 1, py) - p, g.pattern.psi(px, py + 1) - p).normalized
                    lines += 1
                    if abs(n.dot(grad)) < 0.9 { linesAskew += 1 }
                }
            }
        }
        #expect(rimCut == 0, "\(rimCut) of \(rim) pixels of the stones' bare rims carry a groove")
        #expect(Double(ringsAskew) < 0.05 * Double(rings), "\(ringsAskew) of \(rings) ring pixels do not run round their stone")
        #expect(Double(linesAskew) < 0.02 * Double(lines), "\(linesAskew) of \(lines) pixels between the stones are not the comb's lines")
    }

    /// A ringed pebble lifted away for a newer one leaves rings round an empty place; the rake comes
    /// back and combs the lines through it. Red on the old code: the empty rings stayed until the board.
    @Test func aLiftedPebblesPlaceIsCombedOver() {
        let size = PixelSize(width: 576, height: 373)
        let g = SandGarden(size: size, seed: 12)
        untilResting(g)
        var spots: [Vec2] = []
        var rng = SplitMix64(seed: 8)
        while spots.count < SandGarden.maxPebbles + 1 {
            let p = Vec2(rng.range(0.1, 0.9) * g.bounds.x, rng.range(0.12, 0.88) * g.bounds.y)
            let clear = g.stones.allSatisfy { $0.center.distance(to: p) > $0.shape.maxRadius + g.ringReach($0) + 9 * g.period }
                && spots.allSatisfy { $0.distance(to: p) > 12 * g.period }
            if clear { spots.append(p) }
        }
        var first: SandGarden.Stone?
        for (k, p) in spots.enumerated() {
            g.pointerClicked(x: p.x, y: p.y)
            untilIdle(g)
            if k == 0 { first = g.stones.last { $0.isPebble } }
        }
        guard let gone = first else { Issue.record("no first pebble"); return }
        #expect(!g.stones.contains { $0.id == gone.id },
                "the oldest pebble was not lifted: \(g.stones.filter(\.isPebble).map { "\($0.id) \($0.state) \(Int($0.landedAt))" })")
        // Where its rings were (and no other stone's reach), the comb's lines run through again.
        var ringed = 0, combed = 0
        for k in 0..<48 {
            let a = Double(k) / 48 * 2 * .pi
            for r in stride(from: g.collar + 1, to: g.ringReach(gone) - 1, by: 2.0) {
                let q = gone.center + Vec2.angle(a) * (gone.shape.outline(a) + r)
                let x = ifloor(q.x), y = ifloor(q.y)
                guard x >= 0, y >= 0, x < size.width, y < size.height, !g.pattern.spared(q.x, q.y) else { continue }
                let i = y * size.width + x
                let n = Vec2(Double(g.sand.nx[i]), Double(g.sand.ny[i]))
                let p = g.pattern.psi(Double(x) + 0.5, Double(y) + 0.5)
                let grad = Vec2(g.pattern.psi(Double(x) + 1.5, Double(y) + 0.5) - p, g.pattern.psi(Double(x) + 0.5, Double(y) + 1.5) - p).normalized
                ringed += 1
                if g.sand.amp[i] > 0.2, abs(n.dot(grad)) > 0.95, abs(Double(g.sand.phase[i]) - p) < 1e-3 { combed += 1 }
            }
        }
        #expect(Double(combed) > 0.95 * Double(ringed), "only \(combed) of \(ringed) pixels round the empty place were combed over")
    }

    /// A maple leaf reads at a glance: a fine grey blade a few times as dense as the bare sand round it,
    /// and a whole bright edge where it faces the moon.
    @Test func theLeafReadsAtAGlance() {
        let size = PixelSize(width: 200, height: 120)
        let g = SandGarden(size: PixelSize(width: 576, height: 373), seed: 3)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        canvas.clear()
        let centre = Vec2(100, 60), length = 43.0
        g.leafShape(at: centre, angle: 0.4, length: length, shadow: false, into: canvas)
        canvas.dither(into: frame)
        var blade = 0, lit = 0
        for y in 0..<size.height {
            for x in 0..<size.width {
                let d = Vec2(Double(x) + 0.5, Double(y) + 0.5) - centre
                let along = d.x * cos(0.4) + d.y * sin(0.4), across = -d.x * sin(0.4) + d.y * cos(0.4)
                guard SandGarden.leafMargin(along, across, length / 2).margin > 1.5 else { continue }
                blade += 1
                if frame[y * size.width + x] == 255 { lit += 1 }
            }
        }
        #expect(blade > 200, "the leaf is only \(blade) pixels")
        #expect(Double(lit) > 0.15 * Double(blade), "the blade is lit in \(lit) of \(blade) pixels")
    }

    // MARK: Sizes and stamina

    @Test(arguments: [(480, 310), (576, 373), (600, 400), (144, 94)])
    func itHoldsTogetherAtEverySize(w: Int, h: Int) {
        let size = PixelSize(width: w, height: h)
        let g = SandGarden(size: size, seed: 2)
        let canvas = Canvas(size: size)
        for _ in 0..<SoakLength.count(12 * 40) { g.update(dt: 1.0 / 12) }
        let lit = litShare(shown(g, canvas))
        #expect(lit > 0.03 && lit < 0.3, "lit share \(lit) at \(w)x\(h)")
        for s in g.stones {
            #expect(s.center.x > s.radius && s.center.x < Double(w) - s.radius && s.center.y > s.radius && s.center.y < Double(h) - s.radius)
        }
    }

    /// Forty minutes with a restless pointer, small: leaves fall, clouds cross, a stone is moved, and
    /// the garden stays sound.
    @Test func aLongRunWithARestlessPointerLeavesItSound() {
        let size = PixelSize(width: 120, height: 78)
        let g = SandGarden(size: size, seed: 77)
        let canvas = Canvas(size: size)
        var pointer = WanderPointer(size: size, seed: 9)
        var sawLeaf = false, sawCloud = false
        let first = Set(g.stones.map(\.id))
        for step in 0..<SoakLength.count(12 * 60 * 40) {
            drive(g, &pointer)
            sawLeaf = sawLeaf || g.leaves.contains { $0.state == .falling }
            sawCloud = sawCloud || g.gloom > 0.5
            if step % 600 == 0 { g.draw(into: canvas) }
        }
        let rearranged = !first.isSubset(of: Set(g.stones.map(\.id)))
        if SoakLength.provesBars {
            #expect(sawLeaf, "no leaf fell in forty minutes")
            #expect(sawCloud, "no cloud crossed in forty minutes")
            #expect(rearranged, "the stones were never rearranged")
            #expect(g.cycle >= 5)
        }
        #expect(g.stones.filter { !$0.isPebble && $0.state != .rising }.count == 3)
        #expect(g.stones.filter { $0.isPebble && $0.state == .resting }.count <= SandGarden.maxPebbles)
        #expect(g.leaves.count <= 2)
        for i in 0..<size.count { #expect(g.sand.phase[i].isFinite && g.sand.amp[i].isFinite && g.sand.nx[i].isFinite) }
    }
}
