import Foundation

// The unseen rake. A cycle is: the flat board smooths the sand in broad passes; the rake combs the whole
// garden in straight (or gently waved) lines, pass beside pass, bending around any leaf that lies there;
// then it walks a ring around each stone that lay there when the rings began; then it rests, and the
// grooves slowly soften, until the board comes back. A pebble set down while it rests gets its rings
// at once (the rest's clock keeps running meanwhile, so a busy hand never stalls the cycle), and where
// a pebble was lifted away the rake walks round its place once more, combing the lines back through it.
//
// Rings are one field, not one stone's at a time (VX-1035): a pixel takes the rings of the stone it
// lies nearest (the distance outside each outline), if any stone's rings reach it. So the rings of two
// near stones meet along the line between them and their outer rings merge into one contour round the
// pair, whichever the rake walked first; no ring ever runs through another stone.
//
// Nothing is stamped ahead of the rake: each step stamps only the sliver of sand its head has just
// crossed, straight into the sand's fields. The board's front is ragged and its sides fray, so smoothed
// sand never meets raked sand in a ruled line; the sand the head shoves is drawn over the picture
// (`drawHead`), so it travels with the head and leaves nothing behind.

extension SandGarden {
    /// One cycle's comb: lines at an angle, optionally waved, flowing around obstacles the way a
    /// stream flows around a post (the stream function of a uniform flow past a cylinder).
    struct LinePattern {
        var cosA = 1.0, sinA = 0.0
        var waveAmp = 0.0, waveK = 0.0, wavePhase = 0.0
        var obstacles: [(x: Double, y: Double, r2: Double)] = []
        /// How far a line can stray from its straight course.
        var margin = 1.0

        /// The comb coordinate: grooves are its level lines, one per period.
        func psi(_ x: Double, _ y: Double) -> Double {
            var p = -x * sinA + y * cosA
            if waveAmp != 0 { p += waveAmp * sin((x * cosA + y * sinA) * waveK + wavePhase) }
            for o in obstacles {
                let dx = x - o.x, dy = y - o.y
                p -= (-dx * sinA + dy * cosA) * o.r2 / max(dx * dx + dy * dy, o.r2 * 0.6)
            }
            return p
        }

        /// Under something the rake went around: left as it was.
        func spared(_ x: Double, _ y: Double) -> Bool {
            for o in obstacles where (x - o.x) * (x - o.x) + (y - o.y) * (y - o.y) < o.r2 { return true }
            return false
        }
    }

    /// One straight pass, of the rake or of the board.
    struct Sweep {
        var cosA: Double, sinA: Double
        /// The band it covers, across its travel: in the comb coordinate (rake) or plain distance (board).
        var lo: Double, hi: Double
        var start: Double, end: Double
        /// The head's place along its travel.
        var u: Double
        var isBoard: Bool
    }

    /// One walk around a stone — or around the place where a lifted pebble lay (`mend`).
    struct Orbit {
        var stoneID: Int
        var angle: Double
        var swept = 0.0
        var dir: Double
        /// The rings reach this far outside the stone's outline.
        var reach: Double
        var omega: Double
        /// The lifted pebble whose place is being combed over, if this is a mend.
        var mend: Stone? = nil
        /// How deep the mended grooves are cut where there were none: as deep as the sand round about.
        var mendDepth: Float = 1
    }

    enum Stroke { case sweep(Sweep), orbit(Orbit) }

    /// Bare sand is left this wide around a stone before its first ring.
    var collar: Double { 0.45 * period }
    /// How far a stone's rings reach outside its outline.
    func ringReach(_ s: Stone) -> Double { collar + Double(s.rings) * period }
    var boardWidth: Double { rakeWidth * 2.4 }
    /// How far the board's front edge can lag its head, and how far its smoothing frays past its band.
    var boardRagged: Double { 2.2 * period }
    var boardFeather: Double { 2.6 * period }

    // MARK: The cycle

    func chooseAngle() -> Double {
        let r = rng.unit()
        if r < 0.5 { return rng.range(-0.14, 0.14) }
        if r < 0.68 { return .pi / 2 + rng.range(-0.14, 0.14) }
        return (rng.chance(0.5) ? 1 : -1) * rng.range(0.3, 0.85)
    }

    /// The span of the canvas across a direction (`v = -x sin + y cos`).
    func across(_ c: Double, _ s: Double) -> (lo: Double, hi: Double) {
        let vs = [0.0, -bounds.x * s, bounds.y * c, -bounds.x * s + bounds.y * c]
        return (vs.min()!, vs.max()!)
    }

    func beginCycle() {
        cycle += 1
        stage = .smoothing
        // The board wipes every ring: no stone has rings of the rake's round it any more.
        for i in stones.indices { stones[i].touched = false }
        nextAngle = chooseAngle()
        let a = rng.chance(0.5) ? nextAngle : nextAngle + .pi / 2
        boardCos = cos(a); boardSin = sin(a)
        let span = across(boardCos, boardSin)
        bandV0 = span.lo - rng.range(0, boardWidth * 0.5)
        bandCount = Int(((span.hi - bandV0) / boardWidth).rounded(.up))
        band = 0
        pause = 1.5
        if cycle % 3 == 0 { rearrange() }
    }

    func beginLines() {
        stage = .lines
        // The comb now passes over the whole garden, so no lifted pebble's place is left to mend.
        mends.removeAll()
        var p = LinePattern()
        p.cosA = cos(nextAngle); p.sinA = sin(nextAngle)
        if rng.chance(0.35) {
            p.waveAmp = rng.range(3, 9) * unit
            p.waveK = 2 * .pi / (rng.range(70, 150) * unit)
            p.wavePhase = rng.range(0, 2 * .pi)
        }
        var widest = 0.0
        for l in leaves where l.state == .resting {
            let o = leafMiddle(l), r = l.length * leafClearance
            p.obstacles.append((o.x, o.y, r * r))
            widest = max(widest, r)
        }
        p.margin = p.waveAmp + 1.4 * widest + 2
        pattern = p
        let span = across(p.cosA, p.sinA)
        bandV0 = span.lo - p.margin - rng.range(0, rakeWidth * 0.5)
        bandCount = Int(((span.hi + p.margin - bandV0) / rakeWidth).rounded(.up))
        band = 0
        pause = 2
    }

    /// A maple leaf's lobes spread forward of its stem: the middle of what lies on the sand.
    func leafMiddle(_ l: FallenLeaf) -> Vec2 { l.position + Vec2.angle(l.angle) * (l.length * 0.1) }
    /// The rake keeps this far (times the leaf's length) from a leaf's middle.
    var leafClearance: Double { 0.5 }

    /// Now and then, between cycles, one of the big stones is lifted away and another set down elsewhere.
    func rearrange() {
        let big = stones.indices.filter { !stones[$0].isPebble && stones[$0].state == .resting }
        guard big.count >= 3, incoming == nil else { return }
        let k = big[rng.int(0, big.count - 1)]
        let radius = stones[k].radius * rng.range(0.85, 1.18)
        var spot: Vec2?
        for _ in 0..<40 {
            let m = radius + 3 * period
            let p = Vec2(rng.range(m, bounds.x - m), rng.range(m, bounds.y - m))
            let clear = stones.allSatisfy { $0.id == stones[k].id || $0.center.distance(to: p) > $0.radius + radius + (($0.isPebble ? 2 : 7) * period) }
            if clear, leaves.allSatisfy({ $0.position.distance(to: p) > radius + 4 * period }) { spot = p; break }
        }
        guard let spot else { return }
        lift(k)
        incoming = makeStone(radius: clamp(radius, 9 * unit, 27 * unit), pebble: false, at: spot)
        incomingAt = time + 3
    }

    func lift(_ k: Int) {
        guard stones[k].state == .resting else { return }
        unbake(stones[k])
        stones[k].state = .rising
        guard stones[k].isPebble else { return }
        if stones[k].touched {
            // Rings round an empty place: the rake comes back to comb them over.
            mends.append(stones[k])
            if mends.count > SandGarden.maxMends { mends.removeFirst(mends.count - SandGarden.maxMends) }
        } else {
            // Never ringed: under it the sand is as the rake last left it round about.
            restoreSpot(of: stones[k])
        }
    }

    // MARK: Choosing and making strokes

    func nextStroke() {
        switch stage {
        case .smoothing:
            while band < bandCount, stroke == nil { stroke = makeSweep(band, board: true).map(Stroke.sweep); band += 1 }
            if stroke == nil { beginLines() }
        case .lines:
            while band < bandCount, stroke == nil { stroke = makeSweep(band, board: false).map(Stroke.sweep); band += 1 }
            if stroke == nil { stage = .rings; ringsFrom = time; pause = 1.5 }
        case .rings:
            // Only what lay on the sand when the rings began: a pebble set down meanwhile waits for the
            // rest, so a busy hand can never keep the rake from finishing.
            if let s = nextUnringed(landedBefore: ringsFrom) {
                stroke = .orbit(makeOrbit(s))
            } else {
                stage = .rest
                restLeft = rng.range(150, 230)
            }
        case .rest:
            // The rest's clock runs while the rake rings late pebbles; when it is out, the board comes.
            if restLeft <= 0 {
                beginCycle()
            } else if handBusy {
                pause = 0.4
            } else if let s = nextUnringed(landedBefore: .infinity) {
                stroke = .orbit(makeOrbit(s))
            } else if !mends.isEmpty {
                stroke = .orbit(makeMend(mends.removeFirst()))
            } else if let k = stones.firstIndex(where: { $0.leaving && $0.state == .resting }) {
                lift(k)
            }
        }
    }

    /// The nearest stone on the sand, set down before `time`, the rake has not ringed this cycle.
    func nextUnringed(landedBefore time: Double) -> Stone? {
        stones.filter { $0.state == .resting && !$0.leaving && $0.ringedCycle < cycle && $0.landedAt < time }
            .min { $0.center.distance(to: head) < $1.center.distance(to: head) }
    }

    /// The stretch of a band (`lo...hi` across) that lies on the canvas, along its travel.
    func extent(_ c: Double, _ s: Double, _ lo: Double, _ hi: Double) -> (lo: Double, hi: Double)? {
        let corners = [Vec2(0, 0), Vec2(bounds.x, 0), Vec2(bounds.x, bounds.y), Vec2(0, bounds.y)]
        var a = Double.infinity, b = -Double.infinity
        for k in 0..<4 {
            let p = corners[k], q = corners[(k + 1) & 3]
            let up = p.x * c + p.y * s, vp = -p.x * s + p.y * c
            let uq = q.x * c + q.y * s, vq = -q.x * s + q.y * c
            var t0 = 0.0, t1 = 1.0
            if abs(vq - vp) < 1e-9 {
                if vp < lo || vp > hi { continue }
            } else {
                let ta = (lo - vp) / (vq - vp), tb = (hi - vp) / (vq - vp)
                t0 = max(0, min(ta, tb)); t1 = min(1, max(ta, tb))
                if t0 > t1 { continue }
            }
            for t in [t0, t1] {
                let u = up + (uq - up) * t
                a = min(a, u); b = max(b, u)
            }
        }
        return a <= b ? (a, b) : nil
    }

    func makeSweep(_ k: Int, board: Bool) -> Sweep? {
        let c = board ? boardCos : pattern.cosA, s = board ? boardSin : pattern.sinA
        let width = board ? boardWidth : rakeWidth
        let lo = bandV0 + Double(k) * width
        let m = board ? boardFeather : pattern.margin
        guard let e = extent(c, s, lo - m, lo + width + m) else { return nil }
        let forward = (k + cycle) % 2 == 0
        // The board runs on past the far edge until the last of its ragged front has crossed it.
        let over = 3 + (board ? boardRagged : 0)
        let a = (forward ? e.lo : e.hi) + (forward ? -3 : 3), b = (forward ? e.hi : e.lo) + (forward ? over : -over)
        return Sweep(cosA: c, sinA: s, lo: lo, hi: lo + width, start: a, end: b, u: a, isBoard: board)
    }

    func makeOrbit(_ s: Stone) -> Orbit {
        let reach = ringReach(s)
        let mid = s.radius + reach * 0.5
        return Orbit(stoneID: s.id, angle: (head - s.center).heading, dir: rng.chance(0.5) ? 1 : -1,
                     reach: reach, omega: 27 * unit / mid)
    }

    /// A walk round a lifted pebble's place, combing the lines back through it.
    func makeMend(_ s: Stone) -> Orbit {
        var o = makeOrbit(s)
        o.mend = s
        // As deep as the grooves just outside it, so the mended patch does not stand out.
        var sum: Float = 0, n: Float = 0
        let r = s.shape.maxRadius + o.reach + 3
        for k in 0..<16 {
            let p = s.center + Vec2.angle(Double(k) / 16 * 2 * .pi) * r
            let x = ifloor(p.x), y = ifloor(p.y)
            guard x >= 0, y >= 0, x < sand.width, y < sand.height else { continue }
            let a = sand.amp[y * sand.width + x]
            if a > 0.2 { sum += a; n += 1 }
        }
        o.mendDepth = n > 0 ? sum / n : Sand.floor + 0.3
        return o
    }

    /// The resting stones (other than `id`) whose rings could reach within `r` of `c`.
    func neighbours(of c: Vec2, within r: Double, except id: Int) -> [Stone] {
        stones.filter {
            $0.id != id && $0.state == .resting && $0.center.distance(to: c) < r + $0.shape.maxRadius + ringReach($0) + 2
        }
    }

    // MARK: Moving

    func updateRake(_ dt: Double) {
        if stage == .rest { restLeft -= dt }
        guard let current = stroke else {
            pause -= dt
            if pause <= 0 { nextStroke() }
            return
        }
        let wobble = 0.92 + 0.16 * Noise.wander(time * 0.6, seed: noiseSeed)
        switch current {
        case .sweep(var sw):
            let total = abs(sw.end - sw.start), done = abs(sw.u - sw.start), left = total - done
            let ease = min(1, (done + 4 * unit) / (16 * unit), (left + 4 * unit) / (16 * unit))
            let speed = (sw.isBoard ? 84 : 46) * unit
            let step = min(left, speed * ease * wobble * dt)
            let nu = sw.u + (sw.end > sw.start ? step : -step)
            stamp(sw, from: sw.u, to: nu)
            sw.u = nu
            let mid = (sw.lo + sw.hi) / 2
            head = Vec2(nu * sw.cosA - mid * sw.sinA, nu * sw.sinA + mid * sw.cosA)
            // Sand kicked up along the head.
            if rng.chance(sw.isBoard ? 0.9 : 0.6) {
                let v = rng.range(sw.lo, sw.hi)
                let along = Vec2(sw.cosA, sw.sinA) * (sw.end > sw.start ? 1 : -1)
                let p = Vec2(nu * sw.cosA - v * sw.sinA, nu * sw.sinA + v * sw.cosA)
                spawnSpeck(at: p + along * 1.5, velocity: along * (rng.range(6, 16) * unit) + Vec2.angle(rng.range(0, 2 * .pi)) * (3 * unit),
                           life: rng.range(0.2, 0.5))
            }
            if left - step < 1e-6 {
                stroke = nil
                pause = rng.range(0.5, 1.1)
            } else {
                stroke = .sweep(sw)
            }
        case .orbit(var o):
            let k = stones.firstIndex(where: { $0.id == o.stoneID && $0.state == .resting })
            guard let st = o.mend ?? k.map({ stones[$0] }) else {
                stroke = nil
                return
            }
            let total = 2 * .pi + 0.1, left = total - o.swept
            let ease = min(1, (o.swept + 0.08) / 0.5, (left + 0.08) / 0.5)
            let step = min(left, o.omega * ease * wobble * dt)
            let a1 = o.angle + o.dir * step
            if o.mend != nil {
                stampMend(o, around: st, from: o.angle, to: a1)
            } else {
                if let k { stones[k].touched = true }
                stamp(o, around: st, from: o.angle, to: a1)
            }
            o.angle = a1
            o.swept += step
            head = st.center + Vec2.angle(a1) * (st.radius + o.reach * 0.5)
            if rng.chance(0.6) {
                let r = st.shape.outline(a1) + rng.range(collar, o.reach)
                let along = Vec2.angle(a1).perpendicular * o.dir
                spawnSpeck(at: st.center + Vec2.angle(a1) * r + along * 1.5,
                           velocity: along * (rng.range(5, 12) * unit) + Vec2.angle(rng.range(0, 2 * .pi)) * (3 * unit),
                           life: rng.range(0.2, 0.5))
            }
            if left - step < 1e-6 {
                if o.mend == nil, let k { stones[k].ringedCycle = cycle }
                stroke = nil
                pause = rng.range(0.8, 1.4)
            } else {
                stroke = .orbit(o)
            }
        }
    }

    // MARK: Stamping

    /// How far the board's front edge lags its head at `v` across the band: a board dragged by hand
    /// never meets the sand in a ruled line.
    func boardLag(_ v: Double) -> Double {
        let n = 0.65 * Noise.smooth(v * 0.07, seed: noiseSeed &+ UInt64(cycle) &* 7)
            + 0.35 * Noise.smooth(v * 0.29 + 5, seed: noiseSeed &+ UInt64(cycle) &* 7 &+ 1)
        return n * boardRagged
    }

    /// The groove phase of the board's drag streaks at `v` across its travel: unevenly spaced, a streak
    /// every few grooves' width.
    func streakPhase(_ v: Double) -> Float {
        Float(v * SandGarden.streak + period * 1.6 * Noise.smooth(v * 0.05, seed: noiseSeed &+ 41))
    }

    /// How far the board's smoothing frays past the side of its band at `u` along it (0…1 of `boardFeather`).
    func boardFray(_ u: Double, side: Int) -> Double {
        Noise.smooth(u * 0.045 + Double(side) * 61, seed: noiseSeed &+ UInt64(cycle) &* 13)
    }

    /// Stamp the sliver a sweep's head crossed between `u0` and `u1`.
    func stamp(_ sw: Sweep, from u0: Double, to u1: Double) {
        let a = min(u0, u1), b = max(u0, u1)
        guard b > a else { return }
        let c = sw.cosA, s = sw.sinA
        let m = sw.isBoard ? boardFeather : pattern.margin
        let lagged = sw.isBoard ? boardRagged : 0
        let sign = sw.end > sw.start ? 1.0 : -1.0
        var minX = Double.infinity, maxX = -Double.infinity, minY = Double.infinity, maxY = -Double.infinity
        func corner(_ u: Double, _ v: Double) {
            let x = u * c - v * s, y = u * s + v * c
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
        corner(a - lagged, sw.lo - m); corner(b + lagged, sw.lo - m); corner(a - lagged, sw.hi + m); corner(b + lagged, sw.hi + m)
        let w = sand.width
        let xs = span(ifloor(minX) - 1, ifloor(maxX) + 1, w), ys = span(ifloor(minY) - 1, ifloor(maxY) + 1, sand.height)
        guard !xs.isEmpty, !ys.isEmpty else { return }
        let smoothed = Sand.smoothed
        for y in ys {
            let py = Double(y) + 0.5
            for x in xs {
                let px = Double(x) + 0.5
                var u = px * c + py * s
                let i = y * w + x
                if sw.isBoard {
                    let v = -px * s + py * c
                    guard v >= sw.lo - boardFeather, v < sw.hi + boardFeather else { continue }
                    u += sign * boardLag(v)
                    guard u > a, u <= b, sand.amp[i] >= 0 else { continue }
                    // Past the band's side the smoothing frays out: the grooves there are only softened.
                    let out = max(sw.lo - v, v - sw.hi)
                    if out > 0 {
                        let reach = boardFeather * (0.35 + 0.65 * boardFray(u, side: v < sw.lo ? 0 : 1))
                        guard out < reach, sand.amp[i] > smoothed else { continue }
                        let k = Float(1 - out / reach)
                        sand.amp[i] -= (sand.amp[i] - smoothed) * k * k
                        continue
                    }
                    // Smoothed flat, but for the faint streaks the board drags.
                    sand.amp[i] = smoothed
                    sand.phase[i] = streakPhase(v)
                    sand.nx[i] = Float(-s); sand.ny[i] = Float(c)
                } else {
                    guard u > a, u <= b, sand.amp[i] >= 0 else { continue }
                    let p = pattern.psi(px, py)
                    guard p >= sw.lo, p < sw.hi, !pattern.spared(px, py) else { continue }
                    let gx = pattern.psi(px + 1, py) - p, gy = pattern.psi(px, py + 1) - p
                    let gl = max(1e-6, (gx * gx + gy * gy).squareRoot())
                    sand.amp[i] = 1
                    sand.phase[i] = Float(p)
                    sand.nx[i] = Float(gx / gl); sand.ny[i] = Float(gy / gl)
                }
            }
        }
        shadeRect(xs.lowerBound, ys.lowerBound, xs.upperBound - 1, ys.upperBound - 1)
    }

    /// Stamp the wedge of rings an orbit's head crossed between two angles: every pixel in it that lies
    /// nearer this stone than any other and that some stone's rings reach.
    func stamp(_ o: Orbit, around st: Stone, from a0: Double, to a1: Double) {
        let (aa, ab) = a0 <= a1 ? (a0, a1) : (a1, a0)
        guard ab > aa else { return }
        let d0 = Vec2.angle(aa), d1 = Vec2.angle(ab), mid = d0 + d1
        let c = st.center
        let others = neighbours(of: c, within: st.shape.maxRadius + o.reach + collar + 6 * period, except: st.id)
        let reaches = others.map { ringReach($0) }
        let rOut = st.shape.maxRadius + max(o.reach, reaches.max() ?? 0) + 1
        var minX = c.x, maxX = c.x, minY = c.y, maxY = c.y
        let p0 = c + d0 * rOut, p1 = c + d1 * rOut
        minX = min(minX, p0.x, p1.x); maxX = max(maxX, p0.x, p1.x)
        minY = min(minY, p0.y, p1.y); maxY = max(maxY, p0.y, p1.y)
        let w = sand.width
        let xs = span(ifloor(minX) - 1, ifloor(maxX) + 1, w), ys = span(ifloor(minY) - 1, ifloor(maxY) + 1, sand.height)
        guard !xs.isEmpty, !ys.isEmpty else { return }
        for y in ys {
            let dy = Double(y) + 0.5 - c.y
            for x in xs {
                let dx = Double(x) + 0.5 - c.x
                // Inside the wedge: past d0, short of d1, and on their side of the stone.
                guard d0.x * dy - d0.y * dx >= 0, dx * d1.y - dy * d1.x > 0, dx * mid.x + dy * mid.y > 0 else { continue }
                let i = y * w + x
                guard sand.amp[i] >= 0 else { continue }
                let rho = st.shape.rho(dx, dy)
                if others.isEmpty {
                    guard rho < o.reach else { continue }
                } else {
                    var covered = rho < o.reach, nearest = true
                    let px = Double(x) + 0.5, py = Double(y) + 0.5
                    for (b, other) in others.enumerated() {
                        let rb = other.shape.rho(px - other.center.x, py - other.center.y)
                        if rb < rho { nearest = false; break }
                        if rb < reaches[b] { covered = true }
                    }
                    guard nearest, covered else { continue }
                }
                if rho < collar {
                    sand.amp[i] = 0
                    continue
                }
                let gx = st.shape.rho(dx + 1, dy) - rho, gy = st.shape.rho(dx, dy + 1) - rho
                let gl = max(1e-6, (gx * gx + gy * gy).squareRoot())
                // Phase falls outward, so the creeping comb carries the rings away from the stone.
                sand.amp[i] = 1
                sand.phase[i] = Float(-rho)
                sand.nx[i] = Float(-gx / gl); sand.ny[i] = Float(-gy / gl)
            }
        }
        shadeRect(xs.lowerBound, ys.lowerBound, xs.upperBound - 1, ys.upperBound - 1)
    }
}

extension SandGarden {
    /// Stamp the wedge a mend's head crossed: where the lifted pebble's rings were, the field as the rest
    /// of the garden now has it — the rings of the stones still there where theirs reach (if the rake has
    /// already walked them this cycle), and elsewhere the comb's lines, running on through.
    func stampMend(_ o: Orbit, around st: Stone, from a0: Double, to a1: Double) {
        let (aa, ab) = a0 <= a1 ? (a0, a1) : (a1, a0)
        guard ab > aa else { return }
        let d0 = Vec2.angle(aa), d1 = Vec2.angle(ab), mid = d0 + d1
        let c = st.center
        let rOut = st.shape.maxRadius + o.reach + 1
        let others = neighbours(of: c, within: rOut, except: st.id)
        let reaches = others.map { ringReach($0) }
        var minX = c.x, maxX = c.x, minY = c.y, maxY = c.y
        let p0 = c + d0 * rOut, p1 = c + d1 * rOut
        minX = min(minX, p0.x, p1.x); maxX = max(maxX, p0.x, p1.x)
        minY = min(minY, p0.y, p1.y); maxY = max(maxY, p0.y, p1.y)
        let w = sand.width
        let xs = span(ifloor(minX) - 1, ifloor(maxX) + 1, w), ys = span(ifloor(minY) - 1, ifloor(maxY) + 1, sand.height)
        guard !xs.isEmpty, !ys.isEmpty else { return }
        for y in ys {
            let dy = Double(y) + 0.5 - c.y
            for x in xs {
                let dx = Double(x) + 0.5 - c.x
                guard d0.x * dy - d0.y * dx >= 0, dx * d1.y - dy * d1.x > 0, dx * mid.x + dy * mid.y > 0 else { continue }
                let i = y * w + x
                guard sand.amp[i] >= 0, st.shape.rho(dx, dy) < o.reach + 0.5 else { continue }
                restore(i, Double(x) + 0.5, Double(y) + 0.5, others, reaches, depth: sand.amp[i] > 0.2 ? sand.amp[i] : o.mendDepth)
            }
        }
        shadeRect(xs.lowerBound, ys.lowerBound, xs.upperBound - 1, ys.upperBound - 1)
    }

    /// One pixel of sand as the rake has the garden now: the rings of the nearest stone where any
    /// stone's rings reach (if the rake has walked that stone this cycle), else the comb's lines (if it
    /// has combed this far), cut `depth` deep. Left as it is where neither has come yet.
    func restore(_ i: Int, _ px: Double, _ py: Double, _ others: [Stone], _ reaches: [Double], depth: Float) {
        var best = Double.infinity, owner = -1, covered = false
        for (b, other) in others.enumerated() {
            let rb = other.shape.rho(px - other.center.x, py - other.center.y)
            if rb < best { best = rb; owner = b }
            if rb < reaches[b] { covered = true }
        }
        if covered, owner >= 0 {
            let s = others[owner]
            guard s.ringedCycle == cycle || s.touched else { return }   // its own walk will ring it
            if best < collar { sand.amp[i] = 0; return }
            let ox = px - s.center.x, oy = py - s.center.y
            let gx = s.shape.rho(ox + 1, oy) - best, gy = s.shape.rho(ox, oy + 1) - best
            let gl = max(1e-6, (gx * gx + gy * gy).squareRoot())
            sand.amp[i] = depth
            sand.phase[i] = Float(-best)
            sand.nx[i] = Float(-gx / gl); sand.ny[i] = Float(-gy / gl)
        } else {
            guard stage != .smoothing, !pattern.spared(px, py) else { return }
            let p = pattern.psi(px, py)
            // Mid-comb, only where the comb has already passed (the passes go band by band).
            if stage == .lines, Int(((p - bandV0) / rakeWidth).rounded(.down)) >= band - 1 { return }
            let gx = pattern.psi(px + 1, py) - p, gy = pattern.psi(px, py + 1) - p
            let gl = max(1e-6, (gx * gx + gy * gy).squareRoot())
            sand.amp[i] = depth
            sand.phase[i] = Float(p)
            sand.nx[i] = Float(gx / gl); sand.ny[i] = Float(gy / gl)
        }
    }

    /// A pebble the rake never ringed is lifted: the place where it lay (and the bare rim round it)
    /// takes the sand of the garden round about at once, as deep as the grooves beside it.
    func restoreSpot(of st: Stone) {
        let c = st.center
        let rOut = st.shape.maxRadius + 2.2 * unit + 2
        let others = neighbours(of: c, within: rOut, except: st.id)
        let reaches = others.map { ringReach($0) }
        var sum: Float = 0, n: Float = 0
        for k in 0..<12 {
            let p = c + Vec2.angle(Double(k) / 12 * 2 * .pi) * (rOut + 2)
            let x = ifloor(p.x), y = ifloor(p.y)
            guard x >= 0, y >= 0, x < sand.width, y < sand.height else { continue }
            let a = sand.amp[y * sand.width + x]
            if a > 0.2 { sum += a; n += 1 }
        }
        guard n > 0 else { return }   // nothing raked round it to carry on
        let depth = sum / n
        let w = sand.width
        let xs = span(ifloor(c.x - rOut), ifloor(c.x + rOut), w), ys = span(ifloor(c.y - rOut), ifloor(c.y + rOut), sand.height)
        guard !xs.isEmpty, !ys.isEmpty else { return }
        for y in ys {
            for x in xs {
                let i = y * w + x
                let px = Double(x) + 0.5, py = Double(y) + 0.5
                guard sand.amp[i] >= 0, sand.amp[i] < 0.2, st.shape.rho(px - c.x, py - c.y) < 2.2 * unit + 1 else { continue }
                restore(i, px, py, others, reaches, depth: depth)
            }
        }
        shadeRect(xs.lowerBound, ys.lowerBound, xs.upperBound - 1, ys.upperBound - 1)
    }
}

// MARK: The head, seen by what it pushes

extension SandGarden {
    /// The rake itself is never drawn, only the sand it shoves: a small mound ahead of every tine where
    /// a groove is being cut, and ahead of the board a ragged berm. Drawn over the picture each frame,
    /// so it travels with the head and leaves nothing behind.
    func drawHead(into canvas: Canvas) {
        guard let stroke else { return }
        let drift = Double(shading.drift)
        /// A pushed grain at `p`, lit with the strength `v` against the grain's threshold.
        func push(_ p: Vec2, _ v: Float) {
            let x = ifloor(p.x), y = ifloor(p.y)
            guard x >= 0, y >= 0, x < canvas.width, y < canvas.height else { return }
            if v * sand.light(x, y, shading) > sand.threshold(x, y, shading.grain) { canvas.pixels[y * canvas.width + x] = 1 }
        }
        /// The little crescent of sand a tine shoves ahead of itself and to either side.
        func mound(_ p: Vec2, _ ahead: Vec2, _ side: Vec2) {
            push(p + ahead * 1.2, 1.3)
            push(p + ahead * 1.0 + side, 0.8)
            push(p + ahead * 1.0 - side, 0.8)
            push(p + ahead * 2.2, 0.6)
            push(p + ahead * 2.0 + side, 0.25)
            push(p + ahead * 2.0 - side, 0.25)
        }
        /// How near a groove phase is to a crest, 0 (on it) … period / 2.
        func offCrest(_ phase: Double) -> Double {
            var d = (phase + drift).truncatingRemainder(dividingBy: period)
            if d < 0 { d += period }
            return min(d, period - d)
        }
        switch stroke {
        case .sweep(let sw):
            let c = sw.cosA, s = sw.sinA
            let sign = sw.end > sw.start ? 1.0 : -1.0
            let along = Vec2(c, s) * sign
            if sw.isBoard {
                // The berm: a ridge of sand along the board's ragged front, thinning at the band's ends.
                var v = sw.lo
                while v < sw.hi {
                    let u = sw.u - sign * boardLag(v)
                    let p = Vec2(u * c - v * s, u * s + v * c)
                    let ends = Float(min(1, min(v - sw.lo, sw.hi - v) / (0.8 * period)))
                    push(p + along * 0.8, 0.9 * ends)
                    push(p + along * 1.8, 0.55 * ends)
                    push(p + along * 2.8, 0.25 * ends)
                    v += 0.5
                }
            } else {
                let m = pattern.margin
                var v = sw.lo - m
                while v < sw.hi + m {
                    let p = Vec2(sw.u * c - v * s, sw.u * s + v * c)
                    let psi = pattern.psi(p.x, p.y)
                    if psi >= sw.lo, psi < sw.hi, !pattern.spared(p.x, p.y) {
                        // A tine is cutting here: its mound sits just ahead, and a little spills to the sides.
                        let near = offCrest(psi)
                        if near < 0.9 {
                            mound(p, along, along.perpendicular)
                        } else if near < 1.8 {
                            push(p + along * 1.2, 0.35)
                        }
                    }
                    v += 0.5
                }
            }
        case .orbit(let o):
            guard let st = o.mend ?? stones.first(where: { $0.id == o.stoneID && $0.state == .resting }) else { return }
            let dir = Vec2.angle(o.angle), ahead = dir.perpendicular * o.dir
            let edge = st.shape.outline(o.angle)
            var rho = collar
            while rho < o.reach {
                let p = st.center + dir * (edge + rho)
                let near = offCrest(-rho)
                if near < 0.9 {
                    mound(p, ahead, dir)
                } else if near < 1.8 {
                    push(p + ahead * 1.2, 0.35)
                }
                rho += 0.5
            }
        }
    }
}
