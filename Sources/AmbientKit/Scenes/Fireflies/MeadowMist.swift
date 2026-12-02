import Foundation

// Mist in the low ground: it comes and goes over many minutes (thicker as the night deepens), pooling in
// a hollow of the meadow and lying along the foot of the treeline, in dithered streaks that drift two
// ways at once. It sits LOW: the grass rooted in it pokes its tips out, nearer grass stands in front of
// it, and a firefly flying in it lights it.

final class MeadowMist {
    let geo: MeadowGeometry
    /// The rows mist can reach, and per pixel there how much it pools (0…255).
    let top: Int
    let bottom: Int
    let pool: UnsafeMutablePointer<UInt8>
    /// Per row, the depth byte the mist there lies at.
    private var rowZ: [UInt8] = []
    // Two streaky textures (tiling), drifting against each other.
    static let texW = 512, texH = 128
    let texA: [UInt8]
    let texB: [UInt8]
    /// Half the dither threshold is this fixed random tile, so thin mist is grainy, not a grid of dots.
    let grain: [Int32]
    let drift: Double

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        var rng = SplitMix64(seed: seed)
        let W = geo.width, H = geo.height, u = geo.unit, hz = geo.horizon
        // The hollow: somewhere across the middle distance.
        let hx = rng.range(0.25, 0.75) * Double(W)
        let hw = rng.range(0.28, 0.42) * Double(W)
        let dc = rng.range(0.27, 0.4)
        let dSpan = rng.range(0.1, 0.14)
        top = max(0, hz - Int(13 * u))
        bottom = min(H, Int(geo.groundY(dc + dSpan * 1.3)) + 2)
        let rows = max(0, bottom - top)
        pool = .allocate(capacity: max(1, rows * W))
        pool.initialize(repeating: 0, count: max(1, rows * W))
        drift = rng.range(2.2, 3.6) * u * (rng.chance(0.5) ? 1 : -1)
        let shapeSeed = rng.next()
        for r in 0..<rows {
            let y = Double(top + r) + 0.5
            // Mist at this row lies over ground nearer than the row's own: it has height, and swallows the
            // lower half of the grass rooted in it.
            let d = geo.depth(atY: y + 16 * u * max(0.3, geo.scale(geo.depth(atY: y)) / u))
            rowZ.append(MeadowFrame.z(d))
            // Along the treeline: thickest at its foot, thinning up the trunks and out into the field.
            let lift = (Double(hz) - y) / (13 * u)
            let edge = y < Double(hz) ? (1 - clamp(lift, 0, 1)) * 0.9 : 0.9 * (1 - smoothstep(0.03, 0.17, d))
            // In the hollow: a band of depth, shallower at its sides.
            let inBand = 1 - smoothstep(0.2, 1, abs(d - dc) / dSpan)
            for x in 0..<W {
                let fx = Double(x)
                let side = exp(-pow((fx - hx) / hw, 2) * 1.6)
                let wobble = 0.75 + 0.5 * Noise.smooth(fx / (70 * u), seed: shapeSeed)
                let hollow = inBand * side * wobble
                let patch = smoothstep(0.2, 0.75, Noise.smooth(fx / (48 * u) + 9, seed: shapeSeed &+ 1))
                let v = clamp(max(edge * (0.25 + 0.85 * patch), hollow), 0, 1)
                pool[r * W + x] = UInt8(v * 255)
            }
        }
        func texture(_ s: UInt64, _ sx: Double, _ sy: Double) -> [UInt8] {
            var t = [UInt8](repeating: 0, count: Self.texW * Self.texH)
            let tile = TileNoise(size: 64, period: 4, seed: s)  // tiles every 64·sx × 64·sy
            for y in 0..<Self.texH {
                for x in 0..<Self.texW {
                    // Stretched long and thin: streaks, not blobs.
                    let v = tile.sample(Double(x) / sx, Double(y) / sy)
                    t[y * Self.texW + x] = UInt8(clamp(Double(v) * 1.5 - 0.25, 0, 1) * 255)
                }
            }
            return t
        }
        texA = texture(rng.next(), 8, 2)
        texB = texture(rng.next(), 4, 1)
        var g = SplitMix64(seed: rng.next())
        grain = (0..<(64 * 64)).map { _ in Int32(g.next() & 0xFF) }
    }

    deinit { pool.deallocate() }

    func draw(into f: MeadowFrame, level: Double, time t: Double) {
        guard level > 0.02 else { return }
        let W = geo.width, u = geo.unit
        let lv = Int32(level * 256)
        let oA = Int(t * drift), oB = Int(-t * drift * 0.6)
        let tw = Self.texW, th = Self.texH
        // Strata: the mist lies in thin layers a few pixels apart that slowly rise and thin out.
        let layer = 5.5 * u
        let rise = t * 0.35 * u
        texA.withUnsafeBufferPointer { a in
            texB.withUnsafeBufferPointer { b in
            grain.withUnsafeBufferPointer { gr in
                for y in top..<bottom {
                    let r = y - top
                    let zm = rowZ[r]
                    let ty = (y & (th - 1)) * tw
                    let ty2 = ((y + 23) & (th - 1)) * tw
                    let s = 0.5 + 0.5 * sin((Double(y) + rise) * 2 * .pi / layer)
                    let strata = Int32((0.45 + 0.55 * s * s) * 256)
                    for x in 0..<W {
                        let p = Int32(pool[r * W + x])
                        guard p > 0 else { continue }
                        let i = y * W + x
                        guard f.z[i] <= zm else { continue }
                        let m = (Int32(a[ty + ((x + oA) & (tw - 1))]) + Int32(b[ty2 + ((x + oB) & (tw - 1))])) >> 1
                        // Density 0…~255, its texture steepened so thin mist is a few wisps, not an even
                        // dotting; a veil, never a fill — the grass shows through it.
                        let dens = (((((p * lv) >> 8) * (((m * m) >> 8) + 105)) >> 8) * strata) >> 8
                        // A floor: below it, nothing (an ordered dither of thin mist reads as rows of dots).
                        let th1 = Int32(MeadowInk.bayer(x, y) * 85) + ((gr[((y & 63) << 6) | (x & 63)] * 85) >> 8) + 54
                        if dens > th1 + 85 { f.ink[i] = MeadowInk.mist2 }
                        else if dens > th1 { f.ink[i] = MeadowInk.mist1 }
                    }
                }
            }
            }
        }
    }
}
