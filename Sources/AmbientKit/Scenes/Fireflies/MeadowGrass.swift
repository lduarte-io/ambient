import Foundation

// The meadow's grass and the wind in it. The wind is a slow breeze (its windiness drifts over minutes, so
// there are calm spells and breezy ones) plus GUSTS: each a short train of crests travelling across the
// field with an oblique front, so a gust is seen arriving — the far grass paling in a band as it bends
// and shows its sheen, the band sweeping across, the near blades leaning over together as it reaches
// them and swinging back as it passes. A click sets a RIPPLE going (VX-1099): a ring spreading over the
// ground from where it landed, the grass leaning away from the middle as the ring reaches it and swinging
// back behind it, paling in a band as a gust's does — a ring on the ground, so on screen a flattened one.
//
// The ground is a CARPET (a clumped texture, lighter toward the far edge where it holds the sky, paling
// further under a gust), and over it stand BLADES: thousands of bent strokes from the far meadow to a
// tall fringe below the bottom edge, drawn back to front, each writing its depth so a near blade stays
// dark in front of a glow behind it. A few carry seed plumes, and drifts of them are flowers.

struct MeadowGust {
    var born: Double
    var x0: Double
    /// +1 blows (and travels) to the right, -1 to the left.
    var dir: Double
    var speed: Double
    var width: Double
    var wavelength: Double
    var strength: Double
    /// How far the front leads at the near edge relative to the far one, in pixels: an oblique front.
    var skew: Double
}

/// A ring of bent grass a click sets going, spreading over the ground from where it landed.
struct MeadowRipple {
    var born: Double
    /// Where it began: its column, and the row of the ground there.
    var x0: Double
    var y0: Double
    /// Its size against a ripple at the near edge: a far one is a small, slow one.
    var scale: Double
}

final class MeadowWind {
    let geo: MeadowGeometry
    var rng: SplitMix64
    let seed: UInt64
    var gusts: [MeadowGust] = []
    /// The ripples still spreading, oldest first (none until a click: the wind alone is as it was).
    private(set) var ripples: [MeadowRipple] = []
    var nextGust: Double
    /// The prevailing direction (+1 from the left); now and then a gust comes the other way.
    let prevailing: Double

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        self.seed = rng.next()
        prevailing = rng.chance(0.5) ? 1 : -1
        nextGust = rng.range(2, 7)
        gusts.reserveCapacity(12)
        ripples.reserveCapacity(Self.maxRipples)
    }

    /// 0 still … 1 a breezy spell, drifting over minutes.
    func windiness(_ t: Double) -> Double {
        smoothstep(0.18, 0.86, Noise.smooth(t / 170 + 3, seed: seed) * 0.8 + Noise.smooth(t / 47, seed: seed &+ 1) * 0.2)
    }

    /// The steady lean the whole field holds, in the prevailing direction.
    func breeze(_ t: Double) -> Double { prevailing * (0.05 + 0.17 * windiness(t)) }

    func update(t: Double, dt: Double) {
        nextGust -= dt
        let w = windiness(t)
        if nextGust <= 0 {
            nextGust = (26 - 19 * w) * rng.range(0.55, 1.45)
            let u = geo.unit, W = Double(geo.width)
            let dir = rng.chance(0.88) ? prevailing : -prevailing
            let width = rng.range(55, 130) * u
            gusts.append(MeadowGust(born: t, x0: dir > 0 ? -2.6 * width : W + 2.6 * width, dir: dir,
                                    speed: rng.range(55, 100) * u, width: width,
                                    wavelength: rng.range(42, 78) * u,
                                    strength: (0.32 + 0.55 * w) * rng.range(0.7, 1.25),
                                    skew: rng.range(-1, 1) * 150 * u))
        }
        let W = Double(geo.width)
        gusts.removeAll { g in
            let front = g.x0 + g.dir * g.speed * (t - g.born)
            return g.dir > 0 ? front - abs(g.skew) > W + 3 * g.width : front + abs(g.skew) < -3 * g.width
        }
        if !ripples.isEmpty { ripples.removeAll { t - $0.born >= Self.rippleLife } }
    }

    // MARK: Ripples

    /// How long a ripple spreads before it has died away, in seconds.
    static let rippleLife = 4.2
    /// At most this many at once: a run of clicks drops the oldest, so the wind never costs more.
    static let maxRipples = 6
    /// A ring on the ground seen side-on: its depth on screen is this much shorter than its width.
    static let rippleFlatten = 1.9
    /// Design pixels a second the rings travel, and the distance from one ring to the next.
    static let rippleSpeed = 78.0
    static let rippleSpacing = 64.0

    /// A ripple begins on the ground at column `x`, depth `d`.
    func startRipple(atX x: Double, depth d: Double, time t: Double) {
        if ripples.count >= Self.maxRipples { ripples.removeFirst() }
        ripples.append(MeadowRipple(born: t, x0: x, y0: geo.groundY(d),
                                    scale: 0.45 + 0.6 * geo.scale(d) / geo.unit))
    }

    /// The bend ripple `r` asks of grass at column `x` whose ground lies on row `y`: two rings, one
    /// behind the other, each leaning the grass away from where the ripple began as it passes; nothing
    /// ahead of them, and nothing once they have spent themselves.
    @inline(__always)
    func rippleBend(_ r: MeadowRipple, _ x: Double, groundY y: Double, _ t: Double) -> Double {
        let age = t - r.born
        guard age >= 0, age < Self.rippleLife else { return 0 }
        let u = geo.unit * r.scale
        let dx = x - r.x0
        let dy = (y - r.y0) * Self.rippleFlatten
        // How far past the middle of the pair of rings this grass is (the leading ring is half a
        // spacing ahead of it, the second half a spacing behind).
        let q = (dx * dx + dy * dy).squareRoot() - Self.rippleSpeed * u * age
        let width = 46 * u
        let e = (q - 8 * u) * (q - 8 * u) / (width * width)
        guard e < 4.6 else { return 0 }
        // It lands at once, spends itself as it spreads, and is gone by the end of its life.
        let left = 1 - age / Self.rippleLife
        let strength = 1.75 * min(1, age / 0.12) * left * (2 - left)
        // Away is left of the middle or right of it; grass straight behind or before it barely leans.
        let away = dx / (abs(dx) + 5 * u)
        return away * strength * exp(-e) * (0.5 - 0.5 * cos(2 * .pi * q / (Self.rippleSpacing * u)))
    }

    /// What ripple `r` asks of grass at `x`, depth `d` (the same, for a caller that knows the depth).
    func rippleBend(_ r: MeadowRipple, _ x: Double, depth d: Double, _ t: Double) -> Double {
        rippleBend(r, x, groundY: geo.groundY(d), t)
    }

    /// The bend the wind asks of grass at `x`, depth `d`: positive leans right. About -1.2 … 1.2.
    @inline(__always)
    func at(_ x: Double, _ d: Double, _ t: Double) -> Double {
        var w = steady(x, d, t)
        if !ripples.isEmpty {
            let y = geo.groundY(d)
            for r in ripples { w += rippleBend(r, x, groundY: y, t) }
        }
        return w
    }

    /// The wind without a click's ripples: the breeze, its shimmer and the gusts (all there is until a
    /// click; the grass's own sampling asks this alone while no ripple runs).
    @inline(__always)
    func steady(_ x: Double, _ d: Double, _ t: Double) -> Double {
        var w = breeze(t) + 0.06 * sin(t * 0.83 + x * 0.019 / geo.unit + d * 4.1)
        for g in gusts { w += gust(g, x, d, t) }
        return w
    }

    @inline(__always)
    func gust(_ g: MeadowGust, _ x: Double, _ d: Double, _ t: Double) -> Double {
        let front = g.x0 + g.dir * g.speed * (t - g.born)
        let q = g.dir * (x - front) + g.skew * (d - 0.5)
        let e = q * q / (g.width * g.width)
        guard e < 6 else { return 0 }
        return g.dir * g.strength * exp(-e) * (0.6 + 0.4 * cos(2 * .pi * q / g.wavelength))
    }

    /// How hard the gusts alone are pressing here (their sheen), 0 … ~1.
    @inline(__always)
    func gustiness(_ x: Double, _ d: Double, _ t: Double) -> Double {
        var w = 0.0
        for g in gusts { w += gust(g, x, d, t) }
        return abs(w)
    }
}

/// Small-angle sine and cosine (|a| ≤ 1.7): blades never lean past that, and this is the hot loop.
@inline(__always) private func msin(_ a: Float) -> Float {
    let a2 = a * a
    return a * (1 - a2 / 6 * (1 - a2 / 20 * (1 - a2 / 42)))
}
@inline(__always) private func mcos(_ a: Float) -> Float {
    let a2 = a * a
    return 1 - a2 / 2 * (1 - a2 / 12 * (1 - a2 / 30))
}

/// One stroke of grass where it stands: its root, depth and height, how it leans and gives to the wind,
/// its tone in the grass ramp, and what (if anything) it carries at its tip.
struct MeadowBlade {
    var x: Float
    var y: Float
    var d: Float
    var h: Float
    var lean: Float
    var stiff: Float
    var phase: Float
    var tone: Float
    var kind: MeadowGrass.Kind
    var z: UInt8
    var baseInk: UInt8
}

final class MeadowGrass {
    enum Kind: UInt8 { case blade = 0, plume = 1, flower = 2 }

    let geo: MeadowGeometry
    /// Back to front.
    let blades: [MeadowBlade]
    /// Index of the first blade of each planted row, and each row's depth (for finding a blade by place).
    let rowStart: [Int]
    let rowDepth: [Double]
    var count: Int { blades.count }

    // The carpet: per meadow pixel its ramp position × 256; per row its depth byte and wind band.
    let carpet: UnsafeMutablePointer<Int32>
    let rows: Int
    private let rowZ: [UInt8]
    /// Per row, the two wind bands it lies between and how far toward the second (so a gust's sheen
    /// fades smoothly down the field instead of stepping band by band).
    private let rowBand: [Int]
    private let rowMix: [Int32]
    /// Each row's sheen this frame, per wind cell.
    private let rowSheen: UnsafeMutablePointer<Int32>

    // The wind, sampled each frame on a coarse grid (the same function the simulation asks).
    static let bands = 20
    static let cell = 6
    let cols: Int
    let windGrid: UnsafeMutablePointer<Float>
    let sheenGrid: UnsafeMutablePointer<Int32>
    private let colOf: [Int]
    private let bayer256: [Int32] = Dither.bayer4.map { Int32($0 * 255) }
    private let wave: [Float] = (0..<256).map { Float(sin(Double($0) / 256 * 2 * .pi)) }

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        var rng = SplitMix64(seed: seed)
        let W = geo.width, H = geo.height, u = geo.unit
        let top = geo.meadowTop
        rows = max(0, H - top)
        cols = W / Self.cell + 2
        windGrid = .allocate(capacity: cols * Self.bands)
        windGrid.initialize(repeating: 0, count: cols * Self.bands)
        sheenGrid = .allocate(capacity: cols * Self.bands)
        sheenGrid.initialize(repeating: 0, count: cols * Self.bands)
        colOf = (0..<W).map { $0 / Self.cell }
        carpet = .allocate(capacity: max(1, rows * W))
        carpet.initialize(repeating: 0, count: max(1, rows * W))

        // The carpet: lighter far off (it holds the sky), clumped, the clumps squashed by distance.
        let texSeed = rng.next()
        var rz: [UInt8] = [], rb: [Int] = [], rm: [Int32] = []
        for r in 0..<rows {
            let y = top + r
            let d = geo.depth(atY: Double(y) + 0.5)
            let s = max(0.25, geo.scale(d) / u)
            rz.append(MeadowFrame.zGround(d))
            let bf = max(0, d / 1.1 * Double(Self.bands) - 0.5)
            rb.append(min(Self.bands - 2, Int(bf)))
            rm.append(Int32(clamp(bf - Double(min(Self.bands - 2, Int(bf))), 0, 1) * 256))
            let base = 3.25 - 2.9 * min(1.05, d)
            for x in 0..<W {
                let fx = Double(x), fy = Double(y)
                let clump = Noise.smooth(fx / (15 * u * s) + 40, fy / (3.2 * u * s), seed: texSeed) - 0.5
                let fine = Noise.smooth(fx / (3 * u * s), fy / (1.4 * u * s), seed: texSeed &+ 1) - 0.5
                let v = clamp(base + clump * 1.4 + fine * 0.7, 0, Double(MeadowInk.grassTop) - 0.01)
                carpet[r * W + x] = Int32(v * 256)
            }
        }
        rowZ = rz
        rowBand = rb
        rowMix = rm
        rowSheen = .allocate(capacity: max(1, rows * cols))
        rowSheen.initialize(repeating: 0, count: max(1, rows * cols))

        // The blades, row by row from the far meadow to below the bottom edge.
        let flowerSeed = rng.next()
        var list: [MeadowBlade] = []
        var starts: [Int] = [], depths: [Double] = []
        var d = 0.15
        while d < 1.08 {
            let y = geo.groundY(d)
            starts.append(list.count)
            depths.append(d)
            let gap = (2.9 + 7 * d * d) * u
            var x = rng.range(-4, gap)
            let h0 = geo.bladeHeight(d)
            let drift = Noise.smooth(Double(starts.count) * 0.21, seed: flowerSeed &+ 3)
            while x < Double(W) + 6 {
                // Flowers come in drifts; seed plumes here and there.
                let flowers = Noise.smooth(x / (70 * u) + drift * 5, seed: flowerSeed)
                var k = Kind.blade
                if d > 0.3, d < 0.98, flowers > 0.78, rng.chance(0.04) { k = .flower }
                else if d > 0.32, rng.chance(0.02) { k = .plume }
                let tall = k == .blade ? rng.range(0.55, 1.25) : rng.range(1.05, 1.3)
                let tone = Float(3.35 - 2.85 * min(1.05, d) + rng.range(-0.6, 0.6))
                list.append(MeadowBlade(
                    x: Float(x + rng.range(-0.4, 0.4) * gap),
                    y: Float(y + rng.range(-0.5, 0.5) * (1 + 2 * d) * u),
                    d: Float(d), h: Float(h0 * tall), lean: Float(rng.range(-0.22, 0.22)),
                    // Taller blades give more to the wind; flower stalks are stiffer.
                    stiff: Float((0.62 + 0.45 * (tall - 0.55)) * (k == .flower ? 0.7 : 1)),
                    phase: Float(rng.range(0, 2 * .pi)), tone: tone, kind: k,
                    z: MeadowFrame.zBlade(d), baseInk: MeadowInk.g(Int(tone - 1.1))))
                x += gap * rng.range(0.55, 1.45)
            }
            let dy = (1.7 + 3.8 * d) * u
            d = geo.depth(atY: y + dy)
        }
        starts.append(list.count)
        blades = list
        rowStart = starts
        rowDepth = depths
    }

    deinit {
        windGrid.deallocate()
        sheenGrid.deallocate()
        carpet.deallocate()
        rowSheen.deallocate()
    }

    @inline(__always) static func band(_ d: Float) -> Int { min(bands - 1, max(0, Int(d * (Float(bands) / 1.1)))) }

    /// The depth the wind is sampled at for band `b` (its middle): the wind a blade of that band is DRAWN with.
    @inline(__always) static func depth(ofBand b: Int) -> Double { (Double(b) + 0.5) / Double(bands) * 1.1 }

    /// The flutter's clock for time `t`, in radians (each blade adds its own phase).
    @inline(__always) static func flutterPhase(_ t: Double) -> Float { Float((t * 2.7).truncatingRemainder(dividingBy: 2 * .pi)) }

    /// The bend a blade takes in wind `w`, with its own flutter.
    @inline(__always)
    static func bend(_ b: MeadowBlade, wind w: Float, flutterPhase ft: Float, flutter: Float,
                     wave: UnsafeBufferPointer<Float>) -> Float {
        let f = flutter * wave[Int((ft + b.phase) * (256 / (2 * .pi))) & 255]
        return min(1.3, max(-1.3, b.stiff * w + f))
    }

    /// Where blade `i`'s tip is with the wind at `w` (the simulation asks this for a perched firefly).
    func tip(_ i: Int, wind w: Double, time t: Double, flutter: Double) -> Vec2 {
        let b = blades[i]
        let beta = wave.withUnsafeBufferPointer {
            Self.bend(b, wind: Float(w), flutterPhase: Self.flutterPhase(t), flutter: Float(flutter), wave: $0)
        }
        let a = b.lean + beta
        return Vec2(Double(b.x + b.h * msin(a)), Double(b.y - b.h * mcos(a) * (1 - 0.06 * abs(beta))))
    }

    /// The blade nearest `p` among the rows within `dd` of depth `d` (nil if none is within `reach`).
    func blade(near p: Vec2, depth d: Double, within dd: Double, reach: Double) -> Int? {
        var best: (Int, Double)?
        for r in 0..<(rowStart.count - 1) where abs(rowDepth[r] - d) < dd {
            for i in rowStart[r]..<rowStart[r + 1] {
                let b = blades[i]
                let dx = Double(b.x) - p.x
                guard abs(dx) < reach else { continue }
                let dist = abs(dx) + abs(Double(b.y - b.h) - p.y) * 0.5
                if dist < reach, dist < (best?.1 ?? .infinity) { best = (i, dist) }
            }
        }
        return best?.0
    }

    // MARK: Draw

    /// Sample the wind for this frame.
    func sampleWind(_ wind: MeadowWind, time t: Double) {
        let breeze = abs(wind.breeze(t))
        // Asked once a frame, not once a sample: with no ripple the sampling is exactly as it was.
        let rippling = !wind.ripples.isEmpty
        for b in 0..<Self.bands {
            let d = Self.depth(ofBand: b)
            // Strongest across the middle distance; the last rows under the treeline only shimmer.
            let amp = Float((1.35 - 0.75 * min(1, d)) * (0.35 + 0.65 * smoothstep(0.04, 0.2, d)))
            for c in 0..<cols {
                let x = (Double(c) + 0.5) * Double(Self.cell)
                let w = rippling ? wind.at(x, d, t) : wind.steady(x, d, t)
                windGrid[b * cols + c] = Float(w)
                let sheen = clamp((abs(w) - breeze - 0.07) * 2.3, 0, 2.2)
                sheenGrid[b * cols + c] = Int32(Float(sheen) * amp * 256)
            }
        }
        for r in 0..<rows {
            let a = sheenGrid + rowBand[r] * cols, b = a + cols, m = rowMix[r]
            let out = rowSheen + r * cols
            for c in 0..<cols { out[c] = a[c] + (((b[c] - a[c]) * m) >> 8) }
        }
    }

    func drawCarpet(into f: MeadowFrame) {
        let W = geo.width, top = geo.meadowTop
        let ink = f.ink, z = f.z
        let g0 = Int32(MeadowInk.grass), maxK = Int32(MeadowInk.grassTop)
        bayer256.withUnsafeBufferPointer { bay in
            colOf.withUnsafeBufferPointer { col in
                for r in 0..<rows {
                    let y = top + r
                    let sheen = rowSheen + r * cols
                    let base = carpet + r * W
                    let o = y * W
                    let zr = rowZ[r]
                    let by = (y & 3) << 2
                    for x in 0..<W {
                        let v = base[x] + sheen[col[x]]
                        let k = min(maxK, (v >> 8) + ((v & 255) > bay[by | (x & 3)] ? 1 : 0))
                        ink[o + x] = UInt8(truncatingIfNeeded: g0 + k)
                        z[o + x] = zr
                    }
                }
            }
        }
    }

    func drawBlades(into f: MeadowFrame, time t: Double, flutter: Float) {
        let W = geo.width, H = geo.height, Hf = Float(geo.height)
        let ink = f.ink, zbuf = f.z
        let cell = Float(Self.cell), cols = self.cols, grid = windGrid
        let ft = Self.flutterPhase(t)
        wave.withUnsafeBufferPointer { wave in
        blades.withUnsafeBufferPointer { bl in
            var band = -1
            var row = grid
            for i in 0..<bl.count {
                let b = bl[i]
                let bb = Self.band(b.d)
                if bb != band { band = bb; row = grid + bb * cols }
                // The wind here, linear between grid cells.
                let gx = max(0, b.x / cell - 0.5)
                let c = min(cols - 2, Int(gx))
                let tw = min(1, gx - Float(c))
                let w = row[c] + (row[c + 1] - row[c]) * tw
                let beta = Self.bend(b, wind: w, flutterPhase: ft, flutter: flutter, wave: wave)
                let a = b.lean + beta
                let h = b.h
                let x0 = b.x, y0 = b.y
                let x2 = x0 + h * msin(a), y2 = y0 - h * mcos(a) * (1 - 0.06 * abs(beta))
                let am = b.lean + 0.3 * beta
                let x1 = x0 + 0.5 * h * msin(am), y1 = y0 - 0.55 * h * mcos(am)
                // B(s) = P0 + s·A + s²·Q, stepped by forward differences in 16.16 fixed point.
                let ax = 2 * (x1 - x0), ay = 2 * (y1 - y0)
                let qx = x0 - 2 * x1 + x2, qy = y0 - 2 * y1 + y2
                let steps = Int(h) + 1
                let hs = 1 / Float(steps), hs2 = hs * hs
                // A gust's sheen: a blade bent over shows its paler side, all along it and most toward the
                // tip, so a gust crossing the field is a travelling band of paler grass.
                let sheen = max(0, min(2.6, (abs(beta) - 0.2) * 3.4))
                let baseInk = sheen > 0.4 ? MeadowInk.g(Int(b.tone - 1.1 + 0.6 * sheen)) : b.baseInk
                let midInk = MeadowInk.g(Int(b.tone + 0.9 * sheen))
                let tipInk = MeadowInk.g(Int(b.tone + 1.0 + 1.1 * sheen))
                let midAt = Int(Float(steps) * 0.42), tipAt = Int(Float(steps) * 0.8)
                let wideTo = b.d > 0.62 ? Int(Float(steps) * 0.45) : -1
                let z = b.z
                // A foreground blade rooted below the bottom edge: start where it comes into view.
                var k = 0
                if y0 > Hf {
                    guard y2 < Hf else { continue }
                    k = max(0, Int((y0 - Hf) / max(1, y0 - y2) * Float(steps)) - 1)
                }
                let s0 = Float(k) * hs
                let fx0 = x0 + s0 * (ax + s0 * qx), fy0 = y0 + s0 * (ay + s0 * qy)
                var fx = Int32((fx0 + 4096) * 65536), fy = Int32((fy0 + 4096) * 65536)
                var dfx = Int32((hs * ax + hs2 * qx * Float(2 * k + 1)) * 65536)
                var dfy = Int32((hs * ay + hs2 * qy * Float(2 * k + 1)) * 65536)
                let ddx = Int32(2 * hs2 * qx * 65536), ddy = Int32(2 * hs2 * qy * 65536)
                for seg in 0..<3 {
                    let end = seg == 0 ? midAt : (seg == 1 ? tipAt : steps + 1)
                    let c = seg == 0 ? baseInk : (seg == 1 ? midInk : tipInk)
                    while k < end {
                        let px = Int(fx >> 16) - 4096, py = Int(fy >> 16) - 4096
                        if UInt(bitPattern: py) < UInt(H) {
                            let o = py * W
                            if UInt(bitPattern: px) < UInt(W) { ink[o + px] = c; zbuf[o + px] = z }
                            if k < wideTo, UInt(bitPattern: px + 1) < UInt(W) { ink[o + px + 1] = baseInk; zbuf[o + px + 1] = z }
                        }
                        fx &+= dfx; fy &+= dfy; dfx &+= ddx; dfy &+= ddy
                        k += 1
                    }
                }
                switch b.kind {
                case .blade: break
                case .plume: drawPlume(f, x2, y2, a: a, d: b.d, z: z)
                case .flower: drawFlower(f, x2, y2, d: b.d, z: z)
                }
            }
        }}
    }

    private func drawPlume(_ f: MeadowFrame, _ x: Float, _ y: Float, a: Float, d: Float, z: UInt8) {
        // A seed head hanging from the tip, along the blade and drooping to its lee.
        let len = 2 + Int(d * 4 * Float(geo.unit))
        let sx = msin(a), cy = mcos(a)
        for k in 0..<len {
            let s = Float(k)
            let px = Int((x - sx * s + (a > 0 ? 0.3 : -0.3) * s * 0.5).rounded(.down))
            let py = Int((y + cy * s).rounded(.down))
            f.plot(px, py, MeadowInk.plume, z: z)
            if k == 1, d > 0.6 { f.plot(px + (a > 0 ? 1 : -1), py, MeadowInk.plume, z: z) }
        }
    }

    private func drawFlower(_ f: MeadowFrame, _ x: Float, _ y: Float, d: Float, z: UInt8) {
        // A flat umbel (Queen Anne's lace): a run of florets over a shorter one.
        let w = max(2, Int((1.2 + 3.6 * d) * Float(geo.unit)))
        let x0 = Int(x.rounded(.down)) - w / 2, yi = Int(y.rounded(.down))
        for k in 0..<w { f.plot(x0 + k, yi, MeadowInk.flower, z: z) }
        if w >= 4 { for k in 1..<(w - 1) { f.plot(x0 + k, yi + 1, MeadowInk.flower, z: z) } }
    }
}
