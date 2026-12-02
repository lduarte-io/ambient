import Foundation

// The firefly meadow's geometry and everything above the grass: a banded indigo sky, the far wooded ridge
// and the near treeline, stars that come out as the night deepens and slowly wheel, a slow moon that
// rises behind the trees, changes phase from pass to pass and leaves the field moonless for a while, thin
// clouds that catch the afterglow (and the moon), the odd shooting star.

/// Where things are: the horizon, and the meadow's depth (0 at the far treeline, 1 a little past the
/// bottom edge, at the viewer's feet).
struct MeadowGeometry {
    let width: Int
    let height: Int
    /// Scene pixels per design pixel (designed at 373 rows, the Pro).
    let unit: Double
    let horizon: Int
    /// Rows from the horizon to depth 1, which lies a little below the bottom edge.
    let span: Double

    init(size: PixelSize) {
        width = max(1, size.width)
        height = max(2, size.height)
        unit = max(0.12, Double(height) / 373)
        horizon = max(1, min(height - 1, Int((Double(height) * 0.47).rounded())))
        span = max(1, Double(height - horizon) + 16 * unit)
    }

    @inline(__always)
    func groundY(_ d: Double) -> Double { Double(horizon) + span * pow(max(0, d), 1.6) }
    /// The depth whose ground lies on row `y` (unclamped above 1, for the foreground below the edge).
    @inline(__always)
    func depth(atY y: Double) -> Double { pow(max(0, (y - Double(horizon)) / span), 0.625) }
    /// Screen pixels per design pixel for something standing at depth `d`.
    @inline(__always)
    func scale(_ d: Double) -> Double { (0.24 + 0.76 * d) * unit }
    /// How tall the grass stands at depth `d`, in screen pixels.
    @inline(__always)
    func bladeHeight(_ d: Double) -> Double { (2.5 + 46 * pow(max(0, d), 1.4)) * unit }
    /// The first meadow row (the treeline's foot covers the two above it).
    var meadowTop: Int { min(height, horizon + 2) }
}

final class MeadowSky {
    struct Star {
        var x: Double
        var y: Int
        var phase: Double
        var rate: Double
        /// 0 the brightest … 1 the faintest: a star shows once the night is deep enough for it.
        var magnitude: Double
        var big: Bool
    }

    struct Cloud {
        var x: Double
        var y: Int
        var speed: Double
        var width: Int
        /// Horizontal runs, top first: row offset, start, length.
        var runs: [(dy: Int, x0: Int, len: Int)]
    }

    let geo: MeadowGeometry
    var rng: SplitMix64
    /// Sky, ridge and treeline as inks, painted once; and their depth bytes (0 sky, 1 trees).
    let backInk: UnsafeMutablePointer<UInt8>
    let backZ: UnsafeMutablePointer<UInt8>
    /// Per column, the first row that is not sky.
    private(set) var skyline: [Int]
    var stars: [Star] = []
    var clouds: [Cloud] = []
    var starDrift = 0.0

    // The moon: `moonU` runs 0…1 across the sky; past 1 the field is moonless for `moonGap` seconds.
    var moonU: Double
    var moonGap = 0.0
    /// 0 new, 0.5 full, 1 new again.
    var moonAge: Double
    let moonRadius: Double
    let moonSeed: UInt64
    private(set) var moonCenter = Vec2.zero
    /// How much moonlight the meadow has, 0…1.
    private(set) var moonLight = 0.0

    var meteorIn: Double
    var meteorAge = -1.0
    var meteorLife = 0.7
    var meteorFrom = Vec2.zero
    var meteorVelocity = Vec2.zero

    static let moonPass = 23.0 * 60

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        backInk = .allocate(capacity: geo.width * geo.height)
        backInk.initialize(repeating: 0, count: geo.width * geo.height)
        backZ = .allocate(capacity: geo.width * geo.height)
        backZ.initialize(repeating: 0, count: geo.width * geo.height)
        skyline = [Int](repeating: geo.horizon, count: geo.width)
        moonRadius = max(3, 10.5 * geo.unit)
        moonSeed = rng.next()
        moonU = rng.range(0.10, 0.34)
        moonAge = rng.range(0.16, 0.44)
        meteorIn = rng.range(70, 260)
        paintBackdrop(seed: rng.next())

        let w = Double(geo.width), h = Double(geo.horizon)
        let count = max(10, Int(w * h / 900))
        for _ in 0..<count {
            stars.append(Star(x: rng.range(0, w), y: Int(h * 0.94 * pow(rng.unit(), 1.25)),
                              phase: rng.range(0, 2 * .pi), rate: rng.range(0.35, 1.5),
                              magnitude: rng.unit(), big: rng.chance(0.08)))
        }
        for i in 0..<5 {
            clouds.append(makeCloud(x: rng.range(-0.2, 1.0) * w, slot: i))
        }
        placeMoon()
    }

    deinit {
        backInk.deallocate()
        backZ.deallocate()
    }

    // MARK: The backdrop

    private func paintBackdrop(seed: UInt64) {
        let W = geo.width, H = geo.height, hz = geo.horizon, u = geo.unit
        let bands = 8
        for y in 0..<min(hz, H) {
            let pos = pow(Double(y) / Double(hz), 1.7) * Double(bands - 1)
            let i = min(bands - 2, Int(pos))
            let t = Float(clamp((pos - Double(i) - 0.22) / 0.56, 0, 1))
            for x in 0..<W {
                backInk[y * W + x] = MeadowInk.bayer(x, y) < t ? UInt8(i + 1) : UInt8(i)
            }
        }

        // The far ridge: low wooded hills.
        var far = [Int](repeating: hz, count: W)
        for x in 0..<W {
            let fx = Double(x) / u
            let hgt = (6 + 17 * Noise.smooth(fx / 120 + 3, seed: seed &+ 1)
                + 3 * Noise.smooth(fx / 9, seed: seed &+ 2) + 1.5 * Noise.smooth(fx / 3, seed: seed &+ 3)) * u
            far[x] = max(0, hz - Int(hgt))
            for y in far[x]..<hz { backInk[y * W + x] = MeadowInk.ridge; backZ[y * W + x] = 1 }
        }
        // The near treeline: a hedge, round crowns and a few firs, taller toward the edges.
        var crown = [Double](repeating: 0, count: W)
        for x in 0..<W {
            let fx = Double(x) / u
            crown[x] = (3 + 5 * Noise.smooth(fx / 26 + 5, seed: seed &+ 5) + 1.5 * Noise.smooth(fx / 4, seed: seed &+ 6)) * u
        }
        var tx = -14 * u
        while tx < Double(W) + 14 * u {
            let fx = tx / Double(W)
            let edge = max(1 - smoothstep(0, 0.3, fx), 0.85 * smoothstep(0.74, 1, fx))
            let e = clamp(0.18 + 0.6 * Noise.smooth(tx / (150 * u) + 9, seed: seed &+ 7) + 0.6 * edge, 0.18, 1.15)
            if rng.chance(0.36) {
                let th = (14 + 27 * rng.unit()) * e * u
                let hw = max(2, th * rng.range(0.17, 0.24))
                for dx in Int(-hw)...Int(hw) {
                    let x = Int(tx) + dx
                    guard x >= 0, x < W else { continue }
                    let f = 1 - abs(Double(dx)) / hw
                    // Tiered boughs: the outline steps in every few rows.
                    let tier = (f * th).truncatingRemainder(dividingBy: 6 * u) < 2 * u ? 1.6 * u : 0
                    crown[x] = max(crown[x], f * th - tier)
                }
            } else {
                let rx = (6 + 9 * rng.unit()) * u * (0.7 + 0.5 * e)
                let ry = rx * rng.range(0.72, 1.05)
                let cy = (3 + 9 * rng.unit()) * e * u + ry
                let lobes = [(0.0, cy, rx, ry), (-rx * 0.62, cy * 0.8, rx * 0.6, ry * 0.62),
                             (rx * 0.6, cy * 0.84, rx * 0.56, ry * 0.6)]
                for (ox, oy, lrx, lry) in lobes {
                    for dx in Int(-lrx)...Int(lrx) {
                        let x = Int(tx + ox) + dx
                        guard x >= 0, x < W else { continue }
                        let q = Double(dx) / lrx
                        crown[x] = max(crown[x], oy + lry * (1 - q * q).squareRoot())
                    }
                }
            }
            tx += rng.range(5, 17) * u * (1.35 - 0.6 * e)
        }
        for x in 0..<W {
            let top = max(0, hz + 1 - Int(crown[x]))
            for y in top..<min(H, hz + 2) { backInk[y * W + x] = MeadowInk.trees; backZ[y * W + x] = 1 }
            skyline[x] = max(0, min(far[x], top))
        }
    }

    private func makeCloud(x: Double, slot: Int) -> Cloud {
        let u = geo.unit
        let width = max(12, Int(rng.range(50, 150) * u))
        let rows = rng.int(2, 4)
        var runs: [(dy: Int, x0: Int, len: Int)] = []
        for i in 0..<rows {
            let f = (Double(i) + 0.5) / Double(rows)
            let profile = 0.4 + 0.6 * sin(.pi * pow(f, 0.75))
            let len = max(4, Int(Double(width) * profile * rng.range(0.65, 1)))
            runs.append((dy: i * 2, x0: Int(rng.range(0, Double(max(1, width - len)))), len: len))
        }
        // Five lanes down the sky, so clouds never stack into one bar.
        let lane = (Double(slot % 5) + rng.range(0.1, 0.9)) / 5
        return Cloud(x: x, y: Int((0.1 + 0.68 * lane) * Double(geo.horizon)),
                     speed: rng.range(0.45, 1.25) * u, width: width, runs: runs)
    }

    // MARK: Update

    func update(dt: Double, night: Double) {
        starDrift += dt * 0.045 * geo.unit
        for i in clouds.indices {
            clouds[i].x += clouds[i].speed * dt
            if clouds[i].x > Double(geo.width) + 8 {
                clouds[i] = makeCloud(x: 0, slot: i)
                clouds[i].x = -Double(clouds[i].width) - rng.range(4, 120)
            }
        }

        if moonGap > 0 {
            moonGap -= dt
            if moonGap <= 0 {
                moonU = 0
                moonAge = (moonAge + rng.range(0.10, 0.17)).truncatingRemainder(dividingBy: 1)
                // Never a pass with nothing to see: step over the days around the new moon.
                if moonAge < 0.13 || moonAge > 0.87 { moonAge = 0.13 + rng.range(0, 0.05) }
            }
        } else {
            moonU += dt / MeadowSky.moonPass
            if moonU >= 1 { moonGap = rng.range(200, 330) }
        }
        placeMoon()

        if meteorAge >= 0 {
            meteorAge += dt
            if meteorAge > meteorLife { meteorAge = -1 }
        } else {
            // More of them once the night is deep.
            meteorIn -= dt * (0.55 + 0.9 * night)
            if meteorIn <= 0 { launchMeteor() }
        }
    }

    func launchMeteor() {
        meteorIn = rng.range(150, 420)
        meteorAge = 0
        meteorLife = rng.range(0.55, 0.9)
        let w = Double(geo.width), h = Double(geo.horizon)
        meteorFrom = Vec2(rng.range(0.15, 0.85) * w, rng.range(0.04, 0.4) * h)
        let side = rng.chance(0.5) ? 1.0 : -1.0
        meteorVelocity = Vec2(side * rng.range(120, 210), rng.range(45, 100)) * geo.unit
    }

    /// How full the moon is, 0…1.
    var moonFullness: Double { moonAge <= 0.5 ? moonAge * 2 : (1 - moonAge) * 2 }
    var moonUp: Bool { moonGap <= 0 }

    private func placeMoon() {
        guard moonGap <= 0 else {
            moonLight += (0 - moonLight) * 0.02
            if moonLight < 0.002 { moonLight = 0 }
            return
        }
        let w = Double(geo.width), h = Double(geo.horizon)
        let arc = sin(.pi * clamp(moonU, 0, 1))
        moonCenter = Vec2(-0.07 * w + 1.14 * w * moonU, h + moonRadius - (h * 0.86 + moonRadius) * pow(arc, 0.8))
        moonLight = smoothstep(0.05, 0.3, arc) * (0.3 + 0.7 * moonFullness)
    }

    // MARK: Draw

    func draw(into f: MeadowFrame, time: Double, night: Double) {
        let W = geo.width, hz = geo.horizon
        f.ink.update(from: backInk, count: f.count)
        f.z.update(from: backZ, count: f.count)
        let px = f.ink
        let moonUp = moonGap <= 0
        let clear = moonRadius * 1.7
        // Stars come out from the top down as the afterglow goes, the brightest first.
        let shown = 0.3 + 0.7 * night
        let lowest = Double(hz) * (0.5 + 0.5 * night)

        for s in stars where s.magnitude < shown && Double(s.y) < lowest {
            var fx = (s.x - starDrift).truncatingRemainder(dividingBy: Double(W))
            if fx < 0 { fx += Double(W) }
            let x = min(W - 1, Int(fx)), y = s.y
            guard y < skyline[x] else { continue }
            if moonUp, abs(Double(x) - moonCenter.x) < clear, abs(Double(y) - moonCenter.y) < clear { continue }
            let v = sin(s.phase + time * s.rate) + 0.35 * sin(s.phase * 3 + time * s.rate * 2.7)
            if v < -0.75 { continue }
            let bright = v > 0.92 - 0.5 * (1 - s.magnitude / shown)
            px[y * W + x] = bright ? MeadowInk.starBright : MeadowInk.starDim
            if s.big, bright {
                if x > 0 { px[y * W + x - 1] = MeadowInk.starDim }
                if x < W - 1 { px[y * W + x + 1] = MeadowInk.starDim }
                if y > 0 { px[(y - 1) * W + x] = MeadowInk.starDim }
                if y + 1 < skyline[x] { px[(y + 1) * W + x] = MeadowInk.starDim }
            }
        }

        if meteorAge >= 0 {
            let head = meteorFrom + meteorVelocity * meteorAge
            let back = meteorVelocity.normalized
            let fade = 1 - meteorAge / meteorLife
            let tail = Int((6 + 14 * fade) * geo.unit)
            for k in 0...max(0, tail) {
                let p = head - back * Double(k)
                let x = Int(p.x), y = Int(p.y)
                guard x >= 0, x < W, y >= 0, y < skyline[x] else { continue }
                px[y * W + x] = k < 2 ? MeadowInk.starBright : (k < tail / 2 || (k & 1) == 0 ? MeadowInk.starDim : MeadowInk.sky5)
            }
        }

        if moonUp { drawMoon(px) }

        for c in clouds {
            let near = moonUp && abs(c.x + Double(c.width) / 2 - moonCenter.x) < Double(c.width) / 2 + moonRadius * 5
            let reach = moonRadius * 5.5, reach2 = reach * reach
            for (i, run) in c.runs.enumerated() {
                let x0 = Int(c.x) + run.x0
                for row in 0..<2 {
                    let y = c.y + run.dy + row
                    let xa = max(0, x0), xb = min(W, x0 + run.len)
                    guard y >= 0, y < hz, xa < xb else { continue }
                    let above = i > 0 ? c.runs[i - 1] : nil
                    for x in xa..<xb where y < skyline[x] {
                        var ink = MeadowInk.cloudDark
                        if row == 0 {
                            // The top edge catches the light where no run above covers it: the afterglow
                            // under a low cloud at dusk, the moon near it.
                            let covered = above.map { x >= Int(c.x) + $0.x0 && x < Int(c.x) + $0.x0 + $0.len } ?? false
                            if !covered {
                                var lit = Float(max(0, 1 - night * 1.4) * Double(y) / Double(hz))
                                if near {
                                    let dx = Double(x) - moonCenter.x, dy = Double(y) - moonCenter.y
                                    let d2 = dx * dx + dy * dy
                                    if d2 < reach2 { lit = max(lit, Float(moonLight * 1.3 * (1 - d2 / reach2))) }
                                }
                                if lit > MeadowInk.bayer(x, y) * 0.8 { ink = MeadowInk.cloudLit }
                            }
                        }
                        px[y * W + x] = ink
                    }
                }
            }
        }
    }

    private func drawMoon(_ px: UnsafeMutablePointer<UInt8>) {
        let W = geo.width
        let r = moonRadius, c = moonCenter
        let halo = r * 3.3
        let y0 = max(0, Int(c.y - halo)), y1 = min(geo.horizon, Int(c.y + halo) + 1)
        let x0 = max(0, Int(c.x - halo)), x1 = min(W, Int(c.x + halo) + 1)
        guard y0 < y1, x0 < x1 else { return }
        let k = moonFullness
        let waxing = moonAge <= 0.5
        let terminator = cos(.pi * k)
        let tilt = -0.42, ct = cos(tilt), st = sin(tilt)
        let glow = Float(moonLight)
        for y in y0..<y1 {
            let dy = Double(y) + 0.5 - c.y
            for x in x0..<x1 where y < skyline[x] {
                let dx = Double(x) + 0.5 - c.x
                let d2 = dx * dx + dy * dy
                if d2 <= r * r {
                    let nx = (dx * ct - dy * st) / r, ny = (dx * st + dy * ct) / r
                    let limb = max(0, 1 - ny * ny).squareRoot()
                    let lit = waxing ? nx >= limb * terminator : -nx >= limb * terminator
                    if lit {
                        let mare = Noise.smooth(nx * 2.1 + 7, ny * 2.1 + 3, seed: moonSeed)
                        px[y * W + x] = mare > 0.6 ? MeadowInk.moonMare : MeadowInk.moonLit
                    } else {
                        px[y * W + x] = MeadowInk.moonDark
                    }
                } else if d2 < halo * halo {
                    let d = d2.squareRoot()
                    let f = Float(1 - (d - r) / (halo - r)) * glow
                    let t = MeadowInk.bayer(x, y)
                    if f > 0.5 + 0.45 * t { px[y * W + x] = MeadowInk.sky7 }
                    else if f > 0.08 + 0.5 * t { px[y * W + x] = max(px[y * W + x], MeadowInk.sky5) }
                }
            }
        }
    }
}
