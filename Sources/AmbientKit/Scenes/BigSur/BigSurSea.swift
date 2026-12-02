import Foundation

// big-sur — the sea, which is the centre of the scene. Long swells march in from the horizon as dark
// lines (a pure function of the scene's time: wave n is at p = (g − n) / count of its way in), bend
// round the stacks, and burst up the rocks in spray that hangs and falls. In the cove each swell
// steepens, curls and breaks, the white water runs up the sand in a scalloped sheet and slides back,
// leaving a sheen that dries. Kelp rides the swell; foam turns in the cove's eddy; the sun and the
// moon lay a glitter path. The only state kept is the spray and the click rings, both fixed-size
// pools where the oldest makes room.

final class BigSurSea {
    let land: BigSurLand
    let W: Int, H: Int, k: Double
    static let travel = 54.0
    static let count = 9
    static var period: Double { travel / Double(count) }

    /// A drop of spray; it ends when it falls back past `floor`, the row it was thrown up from.
    struct Drop { var p: Vec2; var v: Vec2; var life: Double; var big: Bool; var floor: Double = 0 }
    static let dropCap = 320
    private(set) var drops: [Drop]
    private var nextDrop = 0
    struct Ring { var c: Vec2; var age: Double }
    static let ringCap = 16
    private(set) var rings: [Ring]
    private var nextRing = 0
    /// How each rock bends a passing swell, per column.
    private var bend: [[Float]] = []
    private let rocks: [BigSurLand.Rock]
    struct Kelp { var x: Double; var y: Double; var len: Int; var phase: Double }
    private(set) var kelp: [Kelp] = []
    struct Fleck { var a: Double; var r: Double; var w: Double; var len: Int }
    private var flecks: [Fleck] = []
    let eddy: Vec2
    private var rng: SplitMix64
    let seed: UInt64
    /// Scratch: how far each rock holds the wave being drawn.
    private var hold = [Double](repeating: 0, count: 4)
    /// Each swell's crest along its length, made once: how strong it stands at each column (0…1) and
    /// how far it bows up or down (−1…1). Swell n wears pattern n mod `patterns`, slid along its length.
    static let patterns = 16
    private var envelope: [Float] = []
    private var undulation: [Float] = []
    /// Wind chop between the swells.
    private let chopCount: Int

    init(land: BigSurLand, seed: UInt64) {
        self.land = land
        W = land.W; H = land.H; k = land.k
        self.seed = seed
        chopCount = Int(240 * Double(land.W) / 576 * Double(land.H) / 373)
        rng = SplitMix64(seed: seed)
        drops = [Drop](repeating: Drop(p: .zero, v: .zero, life: 0, big: false), count: Self.dropCap)
        rings = [Ring](repeating: Ring(c: .zero, age: 99), count: Self.ringCap)
        rocks = [land.stackA, land.stackB, land.archRock, land.sealRock]
        for r in rocks {
            var col = [Float](repeating: 0, count: W)
            for x in 0..<W {
                let d = (Double(x) - r.cx) / (r.halfW * 2.6)
                col[x] = Float(exp(-d * d))
            }
            bend.append(col)
        }
        let Wd = Double(W), Hd = Double(H)
        // The kelp forest's canopy, between the arch rock and her bluff.
        for _ in 0..<70 {
            let x = rng.range(0.3, 0.58) * Wd, y = rng.range(0.735, 0.8) * Hd
            if x >= 0, Int(x) < W, Int(y) < land.fgTop[Int(x)] - 3 {
                kelp.append(Kelp(x: x, y: y, len: rng.int(2, 5), phase: rng.range(0, 6.28)))
            }
        }
        eddy = Vec2(0.80 * Wd, 0.845 * Hd)
        for _ in 0..<46 {
            flecks.append(Fleck(a: rng.range(0, 6.28), r: rng.range(0.15, 1), w: rng.range(0.05, 0.11), len: rng.int(2, 5)))
        }
        envelope = [Float](repeating: 0, count: Self.patterns * W)
        undulation = [Float](repeating: 0, count: Self.patterns * W)
        let s0 = seed
        let kk = k
        /// A noise that wraps round the width, so a pattern slid along its swell has no seam.
        func wrapped(_ x: Int, _ freq: Double, _ off: Double, _ salt: UInt64) -> Double {
            let t = Double(x) / Wd
            let a = Noise.smooth(Double(x) / kk * freq + off, seed: s0 &+ salt)
            let b = Noise.smooth((Double(x) - Wd) / kk * freq + off, seed: s0 &+ salt)
            return a * (1 - t) + b * t
        }
        for j in 0..<Self.patterns {
            let jd = Double(j)
            for x in 0..<W {
                // A swell stands tall in some stretches and all but vanishes in others (wave groups
                // along the crest).
                let e = 0.68 * wrapped(x, 0.011, jd * 7.3, 21) + 0.32 * wrapped(x, 0.037, jd * 3.1, 22)
                envelope[j * W + x] = Float(smoothstep(0.32, 0.66, e))
                let u = 2 * Double.pi * Double(x) / Wd
                undulation[j * W + x] = Float(0.55 * sin(u * 3 + jd * 1.3) + 1.1 * (wrapped(x, 0.025, jd * 5.7, 23) - 0.5))
            }
        }
    }

    // MARK: The swells

    /// Where the wave that is `p` of its way in (0 the horizon … 1 her feet) lies at a column.
    @inline(__always) func swellRow(_ p: Double, _ x: Double) -> Double {
        Double(land.hz) + 1 + Double(H - land.hz) * 0.94 * p * p + 0.055 * (x - 0.5 * Double(W)) * p
    }

    func amp(_ n: Int) -> Double { 0.5 + 0.5 * Noise.smooth(Double(n) * 0.43, seed: seed &+ 5) }

    func update(dt: Double, time: Double, size: Double, wind: Double) {
        // Spray: where a swell meets a rock this step, it bursts.
        let g = time / Self.travel * Double(Self.count), g0 = (time - dt) / Self.travel * Double(Self.count)
        let first = Int(g.rounded(.down))
        for n in (first - Self.count + 1)...first {
            let p = (g - Double(n)) / Double(Self.count), p0 = (g0 - Double(n)) / Double(Self.count)
            guard p > 0.05 else { continue }
            for (ri, r) in rocks.enumerated() {
                let hit = r.baseY - 1
                if swellRow(p0, r.cx) < hit, swellRow(p, r.cx) >= hit {
                    burst(at: Vec2(r.cx - r.halfW * 0.5, r.baseY - 1), width: r.halfW * 1.4,
                          power: amp(n) * size * (ri == 3 ? 0.45 : ri == 2 ? 0.8 : 1), wind: wind)
                }
            }
            // And on the cove's point.
            let tip = Vec2(0.575 * Double(W), 0.62 * Double(H))
            if swellRow(p0, tip.x) < tip.y, swellRow(p, tip.x) >= tip.y {
                burst(at: tip, width: 0.03 * Double(W), power: amp(n) * size * 0.8, wind: wind)
            }
        }
        for i in 0..<drops.count where drops[i].life > 0 {
            drops[i].life -= dt
            drops[i].v.y += 26 * k * dt
            drops[i].v = drops[i].v * (1 - min(1, 1.5 * dt))
            drops[i].v.x += wind * 6 * k * dt
            drops[i].p += drops[i].v * dt
            if drops[i].v.y > 0, drops[i].p.y > drops[i].floor { drops[i].life = 0 }
        }
        for i in 0..<rings.count where rings[i].age < 9 { rings[i].age += dt }
    }

    func burst(at c: Vec2, width: Double, power: Double, wind: Double) {
        let count = Int(10 + 26 * power)
        for _ in 0..<count {
            let up = rng.range(18, 44) * k * (0.5 + power * 0.8)
            drops[nextDrop] = Drop(p: Vec2(c.x + rng.range(0, width), c.y - rng.range(0, 3)),
                                   v: Vec2(rng.range(-9, 9) * k + wind * 4, -up), life: rng.range(1.3, 2.7), big: rng.chance(0.3), floor: c.y + 1)
            nextDrop = (nextDrop + 1) % Self.dropCap
        }
    }

    /// A click in the water: a ring, and a little splash.
    func splash(at c: Vec2) {
        rings[nextRing] = Ring(c: c, age: 0)
        nextRing = (nextRing + 1) % Self.ringCap
        for _ in 0..<7 {
            drops[nextDrop] = Drop(p: c, v: Vec2(rng.range(-12, 12) * k, -rng.range(14, 30) * k), life: rng.range(0.6, 1.1), big: false, floor: c.y + 1)
            nextDrop = (nextDrop + 1) % Self.dropCap
        }
    }

    // MARK: Drawing

    func draw(_ s: BSurf, time: Double, size: Double, wind: Double, glitterX: Double?, glitterStrength: Double, night: Double) {
        drawChop(s, time: time, wind: wind)
        drawSwells(s, time: time, size: size)
        drawWhitecaps(s, time: time, wind: wind)
        if let gx = glitterX, glitterStrength > 0 { drawGlitter(s, time: time, x: gx, strength: glitterStrength) }
        drawFarSurf(s, time: time, size: size)
        drawKelp(s, time: time)
        drawCove(s, time: time, size: size)
        drawEddy(s, time: time)
        drawArchSurge(s, time: time, size: size)
        drawRings(s)
        for d in drops where d.life > 0 {
            let x = Int(d.p.x), y = Int(d.p.y)
            let ink = d.life < 0.45 ? BInk.foamShade : BInk.foam
            s.put(x, y, ink)
            if d.big, d.life > 0.7 { s.put(x + 1, y, ink); s.put(x, y + 1, BInk.foamShade) }
        }
    }

    private func drawSwells(_ s: BSurf, time: Double, size: Double) {
        let g = time / Self.travel * Double(Self.count)
        let first = Int(g.rounded(.down))
        let Wd = Double(W)
        for n in (first - Self.count + 1)...first {
            let p = (g - Double(n)) / Double(Self.count)
            guard p > 0.015, p < 1 else { continue }
            let a = amp(n) * min(1.6, size)
            let thick = p < 0.2 ? 1 : p < 0.5 ? (a > 0.75 ? 2 : 1) : (a > 0.7 ? 3 : 2)
            // How much each rock holds this wave back as it passes.
            for (ri, r) in rocks.enumerated() {
                let dy = swellRow(p, r.cx) - r.baseY
                hold[ri] = dy > -0.02 * Double(H) && dy < 0.09 * Double(H) ? 7 * k * (1 - abs(dy - 0.03 * Double(H)) / (0.06 * Double(H))) : 0
                if hold[ri] < 0 { hold[ri] = 0 }
            }
            let far = p < 0.12
            let j = ((n % Self.patterns) + Self.patterns) % Self.patterns
            let row = j * W
            // The crest's pattern slides along it as it comes in (the swell arrives a little obliquely).
            let slide = ((Int(p * 70 * k) + n &* 53) % W + W) % W
            // How many rows of shadowed face a full-strength stretch shows: more the nearer it is.
            let face = (0.6 + p * p * 4.4) * (0.7 + 0.45 * a) * (thick > 1 ? 1 : 0.85)
            let bow = (0.8 + 3.2 * p) * k
            for x in 0..<W {
                let xd = Double(x)
                var xs = x + slide; if xs >= W { xs -= W }
                let e = Double(envelope[row + xs])
                var y = swellRow(p, xd) + Double(undulation[row + x]) * bow
                for ri in 0..<4 where hold[ri] > 0 { y -= hold[ri] * Double(bend[ri][x]) }
                let yi = Int(y)
                if far {
                    // Far out the swells are a broken thread.
                    if e > 0.3, (x + n * 5) & 7 < 5 { s.putSea(x, yi, BInk.swellDark) }
                    continue
                }
                // The face in shadow: whole rows where the crest stands, a dithered last row, and where
                // it lies down only a scatter of pixels — so a swell swells and fades along its length.
                let f = e * face
                let rows = Int(f)
                for t in 0..<rows { s.putSea(x, yi + t, BInk.swellDark) }
                if f - Double(rows) > BHash.dither(x, yi + rows) { s.putSea(x, yi + rows, BInk.swellDark) }
                // The lit back of the swell, broken into dashes where it stands.
                if p > 0.2, e > 0.3, (x + n * 3 + Int(xd * 0.03)) % 9 < Int(1 + 7 * e * (0.6 + 0.4 * a)) { s.putSea(x, yi - 1, BInk.swellLight) }
                if p > 0.5, e > 0.7, a > 0.6, BHash.unit(x / 3, n) < 0.35 { s.putSea(x, yi - 2, BInk.swellLight) }
            }
            _ = Wd
        }
    }

    /// Wind chop on the open sea between the swells: short glints of sky and dark ripples that come and
    /// go, more of them in a wind.
    private func drawChop(_ s: BSurf, time: Double, wind: Double) {
        let count = Int(Double(chopCount) * (0.55 + 0.6 * min(1, wind)))
        let seaH = Double(H - land.hz)
        for i in 0..<count {
            let life = 1.8 + BHash.unit(i, 41) * 2.2
            let tt = time / life + BHash.unit(i, 43)
            let cell = Int(tt.rounded(.down))
            let f = tt - Double(cell)
            let p = pow(BHash.unit(i, cell &* 3 &+ 1), 1.25)
            guard p > 0.06 else { continue }
            let x = Int(BHash.unit(cell, i &* 7 &+ 5) * Double(W) + f * 4 * k)
            let y = land.hz + 2 + Int(seaH * p * 0.96)
            let len = Int(p * 3.5 * k * sin(f * .pi) + 0.6)
            guard len > 0 else { continue }
            let ink = BHash.unit(i, 47) < 0.55 ? BInk.swellLight : BInk.swellDark
            for d in 0..<len { s.putSea(x + d, y, ink) }
        }
    }

    private func drawWhitecaps(_ s: BSurf, time: Double, wind: Double) {
        guard wind > 0.3 else { return }
        let count = Int((wind - 0.3) * 150 * Double(W) / 576)
        let seaH = Double(H - land.hz)
        for i in 0..<count {
            let life = 1.4 + BHash.unit(i, 3) * 1.2
            let tt = time / life + BHash.unit(i, 7)
            let cell = Int(tt.rounded(.down))
            let f = tt - Double(cell)
            let p = pow(BHash.unit(i, cell), 1.6)
            let x = Int(BHash.unit(cell, i * 3 + 1) * Double(W) + f * 6 * wind * k)
            let y = land.hz + 2 + Int(seaH * p * 0.9)
            let len = 1 + Int(p * 4 * k * sin(f * .pi) + 0.5)
            guard len > 0 else { continue }
            for d in 0..<len { s.putSea(x + d, y, BInk.foam) }
            if p > 0.4 { s.putSea(x + 1, y + 1, BInk.foamShade) }
        }
    }

    private func drawGlitter(_ s: BSurf, time: Double, x gx: Double, strength: Double) {
        let hz = land.hz
        let rows = H - hz
        let cell = Int((time * 5).rounded(.down))
        for r in 1..<rows {
            let y = hz + r
            let p = Double(r) / Double(rows)
            let half = (2 + p * 0.11 * Double(W)) * (0.6 + 0.4 * strength)
            let dashes = 1 + Int(half * 0.34 * strength)
            for j in 0..<dashes {
                let h = BHash.unit(y * 31 + j, cell + (r & 3))
                guard h < 0.62 else { continue }
                let off = (BHash.unit(y * 17 + j * 5, cell / 2 + j) * 2 - 1)
                let x = Int(gx + off * abs(off) * half)
                let len = 1 + Int(p * 3 * h * 2)
                for d in 0..<len { s.putSea(x + d, y, BInk.glint) }
            }
        }
    }

    private func drawFarSurf(_ s: BSurf, time: Double, size: Double) {
        let cell = Int((time * 2.2).rounded(.down))
        for (i, pt) in land.farShore.enumerated() {
            let h = BHash.unit(i / 3, cell + i / 7)
            if h < 0.34 * min(1.5, size) { s.putWater(Int(pt.x), Int(pt.y), BInk.foam) }
            else if h < 0.5 { s.putWater(Int(pt.x), Int(pt.y), BInk.foamShade) }
        }
    }

    private func drawKelp(_ s: BSurf, time: Double) {
        let w = 2 * Double.pi / Self.period
        for kp in kelp {
            // The canopy rises and falls as each swell passes under it.
            let lift = sin(time * w - kp.y * 0.21 / k + kp.x * 0.012) * 1.6 * k
            let sway = sin(time * 0.7 + kp.phase) * 1.5
            let x = Int(kp.x + sway), y = Int(kp.y + lift)
            for d in 0..<kp.len { s.putWater(x + d, y, d == kp.len - 1 ? BInk.kelp1 : BInk.kelp0) }
            if kp.len > 3 { s.putWater(x + 1, y + 1, BInk.kelp1) }
        }
    }

    /// The cove wave `m` at phase `q`: 0…1 it comes in, steepens and breaks; 1…2 its white water runs up
    /// the sand and slides back; 2…3 its sheen dries.
    private func drawCove(_ s: BSurf, time: Double, size: Double) {
        let T = Self.period
        let m0 = Int((time / T).rounded(.down))
        let x0 = Int(0.47 * Double(W))
        let Hd = Double(H)
        let span = Double(W - land.coveX0)
        // Oldest first: the drying sheen, then the swash, then the wave coming in over it.
        for back in stride(from: 2, through: 0, by: -1) {
            let m = m0 - back
            let q = time / T - Double(m)
            let a = (0.55 + 0.45 * Noise.smooth(Double(m) * 0.37, seed: seed &+ 9)) * min(1.5, size)
            if q >= 1 {
                let sw = q - 1
                let run = sw < 0.26 ? sin(.pi / 2 * sw / 0.26) : sw < 0.95 ? 0.5 * (1 + cos(.pi * (sw - 0.26) / 0.69)) : 0
                let wet = 1 - (sw - 0.26) / 1.5
                for x in land.coveX0..<W {
                    let sh = land.shore[x], foot = land.cliffFoot[x]
                    let t = Double(x - land.coveX0) / span
                    let lace = 0.72 + 0.2 * sin(Double(x) * 0.085 / k + Double(m) * 1.9) + 0.12 * sin(Double(x) * 0.31 / k + Double(m) * 0.7)
                    let reach = min((sh - foot) * 0.82, (0.02 + 0.045 * t) * Hd * a * lace)
                    let top = Int(sh - reach), edge = Int(sh - reach * run)
                    let shI = Int(sh)
                    // The sheen it leaves, drying from the top.
                    if sw > 0.26, wet > 0 {
                        for y in top..<edge where BHash.dither(x, y) < wet * 1.3 {
                            s.put(x, y, edge - y <= 2 && wet > 0.55 ? BInk.sheen : BInk.sandWet)
                        }
                    }
                    // What is left of the bore's white water just off the sand, thinning as the swash
                    // runs up (so the break never vanishes in a frame).
                    if sw < 0.55 {
                        let fade = 1 - sw / 0.55
                        let reachR = 2 + Int(13 * a * k * (0.35 + 0.65 * fade))
                        let fizz = Int(time * 5)
                        for d in 0..<reachR {
                            let left = fade * (1 - Double(d) / Double(reachR + 1))
                            let h = BHash.unit(x / 2 &* 7 &+ d &* 13, fizz &+ m &* 3 &+ (x & 1))
                            if h < left * 0.4 { s.putWater(x, shI + d, BInk.foam) }
                            else if h < left * 0.8 { s.putWater(x, shI + d, BInk.foamShade) }
                        }
                    }
                    guard sw < 0.95, edge < shI else { continue }
                    // The sheet of white water: a lace edge, thinning to jade behind it.
                    for y in edge..<shI {
                        let d = y - edge
                        var ink = BInk.turq1
                        if d == 0 { ink = sw < 0.5 ? BInk.foam : BInk.foamShade }
                        else if d == 1, sw < 0.4 || (x + m) % 3 != 0 { ink = sw < 0.6 ? BInk.foam : BInk.foamShade }
                        else if (x * 3 + y * 5 + Int(time * 5)) % 7 < (sw < 0.3 ? 4 : 2) { ink = sw < 0.45 ? BInk.foam : BInk.foamShade }
                        s.put(x, y, ink)
                    }
                }
                continue
            }
            // Coming in.
            let reachOut = 0.135 * Hd
            let dist = reachOut * pow(1 - q, 1.15)
            let breakAt = 0.66
            for x in x0..<W {
                let xi = max(x, land.coveX0)
                var y = land.shore[xi] + dist
                if x < land.coveX0 { y += pow(Double(land.coveX0 - x) / k, 1.3) * 0.13 * k }
                y += sin(Double(x) * 0.05 / k + Double(m)) * 1.5 * (1 - q)
                let yi = Int(y)
                let t = Double(x - land.coveX0) / span
                let fadeIn = x < land.coveX0 ? Double(x - x0) / Double(land.coveX0 - x0) : 1
                if fadeIn < 1, BHash.dither(x, 0) > fadeIn { continue }
                let thick = q < 0.35 ? 1 : q < breakAt ? 2 : 3
                // It breaks first at the point and peels along the beach.
                let peel = 0.08 + 0.72 * t + 0.07 * sin(Double(x) * 0.13 + Double(m))
                let broke = (q - breakAt) / (1 - breakAt)
                if q > breakAt, broke > peel * 0.85 {
                    let since = broke - peel * 0.85
                    s.putWater(x, yi - 2, BInk.foam)
                    s.putWater(x, yi - 1, BInk.foam)
                    s.putWater(x, yi, BInk.foam)
                    s.putWater(x, yi + 1, BInk.foam)
                    // The white water behind the break: a fizzing field that widens as the bore rolls
                    // in and thins seaward into lace.
                    let trail = 3 + Int(min(1.4, since * 3.2) * 13 * a * k)
                    let fizz = Int(time * 5)
                    for d in 2...trail {
                        let left = 1 - Double(d) / Double(trail + 1)
                        let h = BHash.unit(x / 2 &* 7 &+ d &* 13, fizz &+ m &* 3 &+ (x & 1))
                        if h < left * 0.55 { s.putWater(x, yi + d, BInk.foam) }
                        else if h < left * 0.95 { s.putWater(x, yi + d, BInk.foamShade) }
                    }
                    if since < 0.06 { // the curl, just where it is breaking now
                        s.putWater(x, yi - 4, BInk.foam); s.putWater(x, yi - 3, BInk.foam)
                        s.putWater(x, yi - 2, BInk.swellDark)
                    }
                } else {
                    for d in 0..<thick { s.putWater(x, yi + d, BInk.swellDark) }
                    if q > 0.3 { s.putWater(x, yi - 1, q > breakAt - 0.12 ? BInk.foamShade : BInk.swellLight) }
                    if q > breakAt - 0.1, a > 0.6 { s.putWater(x, yi - 2, BInk.swellLight) }
                }
            }
        }
    }

    private func drawEddy(_ s: BSurf, time: Double) {
        let rx = 0.13 * Double(W), ry = 0.05 * Double(H)
        for (i, f) in flecks.enumerated() {
            let a = f.a + time * f.w
            let breathe = 1 + 0.12 * sin(time * 0.3 + Double(i))
            let x = Int(eddy.x + cos(a) * rx * f.r * breathe), y = Int(eddy.y + sin(a) * ry * f.r * breathe)
            guard x >= 0, x < W, y < land.fgTop[min(W - 1, max(0, x))] - 1 else { continue }
            let on = BHash.unit(i, Int(time * 1.5 + f.a)) < 0.8
            for d in 0..<f.len where on { s.putWater(x + d, y, d & 1 == 0 || f.r > 0.6 ? BInk.foam : BInk.foamShade) }
        }
    }

    /// The surge that sucks back through the arch between swells.
    private func drawArchSurge(_ s: BSurf, time: Double, size: Double) {
        let h = land.archHole
        guard h.x1 > h.x0 else { return }
        let ph = (time / Self.period).truncatingRemainder(dividingBy: 1)
        let level = Int(Double(h.y1 - h.y0) * (0.25 + 0.5 * sin(ph * .pi) * min(1.3, size)))
        for x in h.x0...h.x1 {
            for y in (h.y1 - level)..<(h.y1 + 2) {
                let n = (x * 3 + y * 5 + Int(time * 9)) % 6
                if n < 3 { s.putWater(x, y, n == 0 ? BInk.foamShade : BInk.foam) }
            }
        }
    }

    private func drawRings(_ s: BSurf) {
        for r in rings where r.age < 2.6 {
            let rad = (3 + r.age * 13) * k
            let ink = r.age < 0.9 ? BInk.foam : r.age < 1.7 ? BInk.foamShade : BInk.swellLight
            let steps = Int(rad * 5) + 8
            for i in 0..<steps {
                let a = Double(i) / Double(steps) * 2 * .pi
                if r.age > 1.2, (i + Int(r.age * 10)) % 3 == 0 { continue }
                s.putWater(Int(r.c.x + cos(a) * rad), Int(r.c.y + sin(a) * rad * 0.42), ink)
            }
            if r.age < 1.4 {
                let inner = rad * 0.55
                for i in stride(from: 0, to: steps, by: 2) {
                    let a = Double(i) / Double(steps) * 2 * .pi
                    s.putWater(Int(r.c.x + cos(a) * inner), Int(r.c.y + sin(a) * inner * 0.42), BInk.foamShade)
                }
            }
        }
    }
}
