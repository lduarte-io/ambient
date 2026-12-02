import Foundation

// The deep water the jellies hang in. The whole column is ONE field of "light levels": a level per
// pixel (deep = 0, the lit top = high), turned into the water palette through an ordered-dither table,
// so the water reads as hard bands with stippled seams — never a smooth gradient. Everything that puts
// light into the water (the shafts from above, each jelly's halo, a pulse of bioluminescence) just
// moves the level under its pixels, which is why a halo is drawn in the water's own blues and two
// halos add up where they cross.

/// The scene's palette: thirteen blues of water, four-step ramps of jelly and the snow's two greys.
enum JellyPalette {
    /// The water column, deepest first. The top four are only ever reached by added light.
    static let water: [RGB] = ([
        0x020309, 0x030611, 0x040A1B, 0x061026, 0x081733, 0x0A1F41, 0x0D284F,
        0x10325E, 0x143D6D, 0x19497C, 0x21588B, 0x2C6A9B, 0x3A7EAB,
    ] as [UInt32]).map { RGB(hex: $0) }

    static let cyan = JellyRamp(0xD8F6FF, 0x7FD4F2, 0x3A8EC9, 0x1E4F8C)
    static let violet = JellyRamp(0xF0DCFF, 0xBF8DF0, 0x7B50C4, 0x412A82)
    static let teal = JellyRamp(0xD4FFEC, 0x6FE8C0, 0x2FA58E, 0x17595E)
    static let rose = JellyRamp(0xFFD9EE, 0xF08FC4, 0xB45290, 0x62295E)
    static let ice = JellyRamp(0xEAF2FF, 0x9DB4F5, 0x5468C8, 0x2B2F7E)
    /// The lion's mane: amber flesh over a rust-red mane.
    static let amber = JellyRamp(0xFFE9C4, 0xF2A65A, 0xB4572E, 0x5E2626)

    /// Every colour the scene paints (the rest live in JellyfishLife.swift): the test holds every frame to it.
    static var all: Set<UInt32> {
        var s = Set(water.map(\.packed))
        for r in [cyan, violet, teal, rose, ice, amber] { s.formUnion([r.rim, r.mid, r.body, r.deep]) }
        s.formUnion([snowDim, snowPale])
        return s
    }
}

/// Four steps of one hue, brightest first: the rim's glow, the lit flesh, the body tint, the deep tint.
struct JellyRamp {
    let rim: UInt32, mid: UInt32, body: UInt32, deep: UInt32

    init(_ rim: UInt32, _ mid: UInt32, _ body: UInt32, _ deep: UInt32) {
        self.rim = RGB(hex: rim).packed
        self.mid = RGB(hex: mid).packed
        self.body = RGB(hex: body).packed
        self.deep = RGB(hex: deep).packed
    }
}

final class JellyWater {
    /// Sixteen sub-steps to a level, so light can be added in fine amounts and still land on bands.
    static let sub = 16
    static let qMax = JellyPalette.water.count * sub - 1

    let width: Int
    let height: Int
    let unit: Double
    /// `(level sub-step, Bayer cell)` → the pixel's colour.
    private let lut: UnsafeMutableBufferPointer<UInt32>
    /// The level under every pixel, in sub-steps, valid from `paint` to the end of the frame.
    private let q: UnsafeMutableBufferPointer<UInt16>
    private let colA: UnsafeMutableBufferPointer<Float>
    private let colB: UnsafeMutableBufferPointer<Float>
    private let light: UnsafeMutableBufferPointer<Float>
    private let depthCurve: UnsafeMutableBufferPointer<Float>
    /// The sea floor: the row its sand begins at, per column (a low, gently rolling bank of sand at the
    /// foot of the water, faintly lit from far above).
    let floorTop: UnsafeMutableBufferPointer<Float>
    let floorHigh: Int
    private let seed: UInt64

    struct Shaft {
        let home: Double      // where along the top it lives, 0…1
        let width: Double     // half-width at the surface, px
        let offset: Double
        var x = 0.0
        var strength = 0.0    // levels at the surface
    }
    private(set) var shafts: [Shaft] = []
    private var tilt = 0.2
    private var reach = 100.0
    /// The slow weather far above: the whole column a little lighter or darker over minutes.
    private(set) var ambient = 1.0

    init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
        width = size.width
        height = size.height
        self.unit = unit
        seed = rng.next()
        lut = .allocate(capacity: (Self.qMax + 1) * 16)
        q = .allocate(capacity: size.count)
        q.initialize(repeating: 0)
        colA = .allocate(capacity: size.width)
        colA.initialize(repeating: 0)
        colB = .allocate(capacity: size.width)
        colB.initialize(repeating: 0)
        light = .allocate(capacity: size.width)
        light.initialize(repeating: 0)
        depthCurve = .allocate(capacity: size.height)
        floorTop = .allocate(capacity: size.width)
        let fs = rng.next()
        var high = size.height
        for x in 0..<size.width {
            let fx = Double(x) / unit
            let top = Double(size.height) - unit * (14 + 13 * Noise.smooth(fx * 0.011, seed: fs)
                + 4 * Noise.smooth(fx * 0.05 + 9, seed: fs &+ 1))
            floorTop[x] = Float(top)
            high = min(high, ifloor(top))
        }
        floorHigh = max(0, high)

        // A band holds flat for most of its depth and stipples into the next over the middle quarter.
        let top = JellyPalette.water.count - 1
        for qi in 0...Self.qMax {
            let level = Double(qi) / Double(Self.sub)
            let band = Int(level)
            let f = Float(clamp((level - Double(band) - 0.375) / 0.25, 0, 1))
            for cell in 0..<16 {
                let b = min(top, f > Dither.bayer4[cell] ? band + 1 : band)
                lut[qi << 4 | cell] = JellyPalette.water[b].packed
            }
        }
        // Near-black for the lower third, climbing to dark blue at the top.
        for y in 0..<size.height {
            let up = 1 - Double(y) / Double(max(1, size.height - 1))
            depthCurve[y] = Float((0.35 + 7.3 * pow(up, 1.3)) * Double(Self.sub))
        }
        let count = 4 + rng.int(0, 1)
        for i in 0..<count {
            shafts.append(Shaft(home: (Double(i) + rng.range(0.2, 0.8)) / Double(count),
                                width: rng.range(7, 17) * unit, offset: rng.range(0, 1000)))
        }
    }

    deinit {
        lut.deallocate()
        q.deallocate()
        colA.deallocate()
        colB.deallocate()
        light.deallocate()
        depthCurve.deallocate()
        floorTop.deallocate()
    }

    /// The floor's own light level a little below its top: a lit crest, then sand sinking into shadow.
    @inline(__always)
    private func floorLevel(_ d: Float) -> Float {
        let s = Float(Self.sub)
        if d < 1.2 { return 4.55 * s }
        if d < 3.5 { return 3.5 * s }
        return max(0.6, 2.75 - (d - 3.5) * 0.07) * s
    }

    func update(time t: Double) {
        ambient = 0.97 + 0.11 * Noise.wander(t * 0.006 + 31, seed: seed &+ 11)
        tilt = 0.16 + 0.2 * Noise.wander(t * 0.004, seed: seed &+ 12)
        reach = (0.5 + 0.2 * Noise.wander(t * 0.009 + 7, seed: seed &+ 13)) * Double(height)
        let sun = clamp(0.75 + 0.6 * Noise.wander(t * 0.0075 + 90, seed: seed &+ 14), 0, 1.3)
        for i in shafts.indices {
            let o = shafts[i].offset
            shafts[i].x = (shafts[i].home + 0.2 * Noise.wander(t * 0.011 + o, seed: seed &+ 15)) * Double(width)
                - tilt * reach * 0.4
            shafts[i].strength = sun * 2.3 * smoothstep(0.3, 0.75, Noise.smooth(t * 0.017 + o * 3, seed: seed &+ 16))
        }
    }

    // MARK: The column

    /// The whole canvas: the banded column with its slow undulating seams, and the shafts.
    func paint(into px: UnsafeMutableBufferPointer<UInt32>, time t: Double) {
        let w = width, h = height
        for x in 0..<w {
            let fx = Double(x) / unit
            colA[x] = Float((Noise.smooth(fx * 0.0062 + t * 0.011, seed: seed) - 0.5) * 30)
            colB[x] = Float((Noise.smooth(fx * 0.0105 - t * 0.008 + 40, seed: seed &+ 3) - 0.5) * 22)
        }
        let qTop = Float(Self.qMax)
        let amb = Float(ambient)
        let litRows = min(h, max(0, Int(reach)))
        guard let qp = q.baseAddress, let pp = px.baseAddress, let lp = lut.baseAddress,
              let ca = colA.baseAddress, let cb = colB.baseAddress, let lr = light.baseAddress else { return }
        for y in 0..<h {
            let fy = Double(y) / unit
            let ka = Float(sin(fy * 0.019 + t * 0.017))
            let kb = Float(cos(fy * 0.013 - t * 0.012 + 0.7))
            let base = depthCurve[y] * amb
            let qrow = qp + y * w
            // Two passes, so the first is plain arithmetic the compiler can run in vectors: the level
            // under every pixel (rounded with the 2^23 trick, which cannot trap), then the dithered colour.
            if y & 1 == 1, y >= 1, y - 1 < floorHigh {
                // The level field is smooth over a couple of rows: an odd row takes the row above's levels
                // (its own dither row still gives it its own pixels) — half the arithmetic.
                qrow.update(from: qrow - w, count: w)
            } else if y < litRows, lightRow(y) {
                for x in 0..<w {
                    let v = min(qTop, max(0, base + ca[x] * ka + cb[x] * kb + lr[x]))
                    qrow[x] = UInt16(truncatingIfNeeded: (v + 8_388_608).bitPattern)
                }
            } else {
                for x in 0..<w {
                    let v = min(qTop, max(0, base + ca[x] * ka + cb[x] * kb))
                    qrow[x] = UInt16(truncatingIfNeeded: (v + 8_388_608).bitPattern)
                }
            }
            if y >= floorHigh {
                // The sand: its own levels, so the jellies' light falls on it as on the water.
                let fy = Float(y) + 0.5
                for x in 0..<w where fy >= floorTop[x] {
                    var d = fy - floorTop[x]
                    // Faint ripples in the sand, read as a slightly lighter fleck now and then.
                    if d > 4, (x + (y >> 1) * 3) % 11 == 0 { d = 2 }
                    let v = floorLevel(d)
                    qrow[x] = UInt16(truncatingIfNeeded: (v + 8_388_608).bitPattern)
                }
            }
            let prow = pp + y * w
            let lrow = lp + ((y & 3) << 2)
            var x = 0
            while x + 4 <= w {
                prow[x] = lrow[Int(qrow[x]) << 4]
                prow[x + 1] = lrow[Int(qrow[x + 1]) << 4 | 1]
                prow[x + 2] = lrow[Int(qrow[x + 2]) << 4 | 2]
                prow[x + 3] = lrow[Int(qrow[x + 3]) << 4 | 3]
                x += 4
            }
            while x < w {
                prow[x] = lrow[Int(qrow[x]) << 4 | (x & 3)]
                x += 1
            }
        }
    }

    /// The shafts' light across one row, into `light`; false when the row has none.
    private func lightRow(_ y: Int) -> Bool {
        let fy = Double(y)
        let fade = 1 - fy / reach
        guard fade > 0 else { return false }
        var any = false
        for s in shafts where s.strength > 0.05 {
            let amount = Float(s.strength * fade * Double(Self.sub))
            if amount < 1 { continue }
            let xc = s.x + tilt * fy
            let hw = s.width * (1 + fy / Double(height) * 1.1)
            let x0 = max(0, ifloor(xc - hw)), x1 = min(width - 1, ifloor(xc + hw))
            guard x0 <= x1 else { continue }
            if !any {
                light.update(repeating: 0)
                any = true
            }
            let inv = Float(1 / hw)
            var d = Float(Double(x0) + 0.5 - xc) * inv
            for x in x0...x1 {
                light[x] += amount * (1 - d * d)
                d += inv
            }
        }
        return any
    }

    // MARK: Light added and taken

    /// A soft halo: `amount` levels at the centre, falling to nothing at `radius`.
    func addGlow(_ px: UnsafeMutableBufferPointer<UInt32>, cx: Double, cy: Double, radius full: Double, amount: Double) {
        guard full > 1, amount > 0.04, cx.isFinite, cy.isFinite else { return }
        let a = Float(amount * Double(Self.sub))
        // Out where it would add less than half a step it adds nothing: visit only the disc that counts.
        let tMin = (0.5 / Double(a)).squareRoot()
        guard tMin < 1 else { return }
        let radius = full * (1 - tMin).squareRoot()
        let y0 = max(0, ifloor(cy - radius)), y1 = min(height - 1, ifloor(cy + radius))
        guard y0 <= y1 else { return }
        let r2 = radius * radius
        let inv = Float((1 - tMin) / r2)
        for y in y0...y1 {
            let dy = Double(y) + 0.5 - cy
            let span2 = r2 - dy * dy
            if span2 <= 0 { continue }
            let span = span2.squareRoot()
            let x0 = max(0, ifloor(cx - span)), x1 = min(width - 1, ifloor(cx + span))
            if x0 > x1 { continue }
            let by = (y & 3) << 2, row = y * width
            let dy2 = Float(dy * dy)
            var dx = Float(Double(x0) + 0.5 - cx)
            for x in x0...x1 {
                let t = max(0, 1 - (dx * dx + dy2) * inv)
                dx += 1
                let add = Int((a * t * t + 8_388_608).bitPattern & 0xFFFF)
                if add <= 0 { continue }
                let i = row + x
                let nq = min(Self.qMax, Int(q[i]) + add)
                q[i] = UInt16(truncatingIfNeeded: nq)
                px[i] = lut[nq << 4 | by | (x & 3)]
            }
        }
    }

    /// A ring of light between two radii, brightest midway: a pulse of bioluminescence on its way out.
    func addRing(_ px: UnsafeMutableBufferPointer<UInt32>, cx: Double, cy: Double, inner: Double, outer: Double, amount: Double) {
        guard outer > inner, outer > 0.5, amount > 0.04, cx.isFinite, cy.isFinite else { return }
        let rin = max(0, inner)
        let y0 = max(0, ifloor(cy - outer)), y1 = min(height - 1, ifloor(cy + outer))
        guard y0 <= y1 else { return }
        let ro2 = outer * outer, ri2 = rin * rin
        let inv = Float(1 / (ro2 - ri2))
        let a = Float(amount * Double(Self.sub) * 4)
        let fri2 = Float(ri2)
        for y in y0...y1 {
            let dy = Double(y) + 0.5 - cy
            let so2 = ro2 - dy * dy
            if so2 <= 0 { continue }
            let so = so2.squareRoot()
            let si2 = ri2 - dy * dy
            let si = si2 > 0 ? si2.squareRoot() : -1
            let by = (y & 3) << 2, row = y * width
            let dy2 = Float(dy * dy)
            // Left arc and right arc (one run when the row misses the hole).
            let runs: (Int, Int, Int, Int) = si < 0
                ? (ifloor(cx - so), ifloor(cx + so), 1, 0)
                : (ifloor(cx - so), ifloor(cx - si), ifloor(cx + si), ifloor(cx + so))
            for run in 0..<2 {
                let x0 = max(0, run == 0 ? runs.0 : runs.2), x1 = min(width - 1, run == 0 ? runs.1 : runs.3)
                if x0 > x1 { continue }
                var dx = Float(Double(x0) + 0.5 - cx)
                for x in x0...x1 {
                    let t = (dx * dx + dy2 - fri2) * inv
                    dx += 1
                    if t <= 0 || t >= 1 { continue }
                    let add = Int(a * t * (1 - t))
                    if add <= 0 { continue }
                    let i = row + x
                    let nq = min(Self.qMax, Int(q[i]) + add)
                    q[i] = UInt16(truncatingIfNeeded: nq)
                    px[i] = lut[nq << 4 | by | (x & 3)]
                }
            }
        }
    }
}
