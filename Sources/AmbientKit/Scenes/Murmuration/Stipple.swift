import Foundation

// The sky's dither. A soft light in one bit is a scatter of lit pixels whose density is the light; an
// ordered (Bayer) dither lays that scatter out on a grid, and a gradient through it reads as rows of
// dashes — the ruled bands this sky used to have. Here the thresholds are ranked as blue noise instead:
// every rank below any level is an even, grainless scatter with no rows and no columns, so a falloff
// dithers to a stipple that simply thins upward.
//
// Burn-in: the tile slides along a pixel at a time (DuskSky), so every pixel meets a whole row of
// thresholds in turn and is lit for the share of time its light is above them — the light itself, kept
// under a half everywhere.

enum Stipple {
    static let side = 64
    static let mask = 63
    static let shift = 6

    /// Thresholds strictly inside (0, 1), one per pixel of a 64 × 64 tile, ranked as blue noise.
    static let ranks: [Float] = make()

    /// Progressive void filling: each rank goes to the pixel farthest from every pixel ranked before it
    /// (least summed energy under a small Gaussian, wrapping round the tile).
    private static func make() -> [Float] {
        let n = side * side
        var out = [Float](repeating: 0, count: n)
        var energy = [Float](repeating: 0, count: n)
        var taken = [Bool](repeating: false, count: n)
        var rng = SplitMix64(seed: 0x51_1EE7_B10E)
        for i in 0..<n { energy[i] = Float(rng.unit()) * 1e-4 }
        let r = 5
        let sigma: Float = 1.6
        var kernel: [Float] = []
        for dy in -r...r {
            for dx in -r...r { kernel.append(exp(-Float(dx * dx + dy * dy) / (2 * sigma * sigma))) }
        }
        energy.withUnsafeMutableBufferPointer { e in
            taken.withUnsafeMutableBufferPointer { t in
                out.withUnsafeMutableBufferPointer { o in
                    kernel.withUnsafeBufferPointer { k in
                        for rank in 0..<n {
                            var best = 0
                            var low = Float.infinity
                            for i in 0..<n where !t[i] && e[i] < low {
                                low = e[i]
                                best = i
                            }
                            t[best] = true
                            o[best] = (Float(rank) + 0.5) / Float(n)
                            let bx = best & mask, by = best >> shift
                            var q = 0
                            for dy in -r...r {
                                let row = ((by + dy) & mask) << shift
                                for dx in -r...r {
                                    e[row | ((bx + dx) & mask)] += k[q]
                                    q += 1
                                }
                            }
                        }
                    }
                }
            }
        }
        return out
    }
}
