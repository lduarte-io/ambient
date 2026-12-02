import Foundation

// The light in the water: the glinting underside of the surface, shafts that slant down from it and
// drift, and the caustic net that ripples over the sand and the reef. All three only choose, pixel by
// pixel, a lighter ink for what is already painted — the shaft table or the lit table — so the picture
// stays hard pixels in the reef's own palette.

final class ReefWater {
    let W: Int, H: Int
    let u: Double
    private let texA: [UInt8], texB: [UInt8]
    static let tex = 128

    struct Shaft {
        var x: Double, width: Double, reach: Double, seed: UInt64
    }
    private(set) var shafts: [Shaft] = []
    let slant: Double

    init(size: PixelSize, rng: inout SplitMix64) {
        W = size.width; H = size.height
        u = Double(size.height) / 373
        func bytes(_ seed: UInt64) -> [UInt8] {
            let t = TileNoise(size: ReefWater.tex, period: 5, seed: seed)
            return t.values.map { UInt8(clamp($0 * 255, 0, 255)) }
        }
        texA = bytes(rng.next())
        texB = bytes(rng.next())
        slant = rng.chance(0.5) ? 0.34 : -0.34
        let n = max(4, W / Int(80 * u))
        for i in 0..<n {
            let x = (Double(i) + rng.range(0.1, 0.9)) / Double(n) * Double(W) * 1.2 - Double(W) * 0.1
            shafts.append(Shaft(x: x, width: rng.range(9, 30) * u, reach: rng.range(0.45, 0.8), seed: rng.next()))
        }
    }

    /// The surface seen from below: scalloped glints that travel along the top rows.
    func paintSurface(_ p: ReefPen, time t: Double, glint: UInt8) {
        let rows = max(3, Int(4 * u))
        let c = p.ink[Int(glint)]
        for x in 0..<W {
            let fx = Double(x) / u
            let s = sin(fx * 0.11 + t * 1.1 + 2 * sin(fx * 0.031 - t * 0.4))
            for y in 0..<rows {
                let bar = 0.5 + 0.45 * Double(y) / Double(rows - 1)
                if s > bar { p.px[y * W + x] = c }
            }
        }
    }

    /// Shafts of light from the surface, dithered thinner with depth and at their edges.
    func paintShafts(_ p: ReefPen, art: UnsafeBufferPointer<UInt8>, shaft: UnsafePointer<UInt32>, time t: Double,
                     sun: Double) {
        guard sun > 0.04 else { return }
        for s in shafts {
            let breath = Noise.smooth(t / 7, seed: s.seed)
            let strength = clamp((breath - 0.25) * 1.7, 0, 1) * sun
            guard strength > 0.03 else { continue }
            // Shafts sway wide: one that stood still would hold a bright stripe on the water (burn-in).
            let x0 = s.x + 64 * u * Noise.wander(t / 19, seed: s.seed &+ 5) + 18 * u * sin(t * 0.21 + Double(s.seed & 63))
            let deep = Int(s.reach * Double(H))
            for y in 0..<min(H, deep) {
                let fade = 1 - Double(y) / Double(deep)
                let left = x0 + slant * Double(y)
                let width = s.width * (1 + 0.5 * Double(y) / Double(H))
                let a = max(0, Int(left)), b = min(W - 1, Int(left + width))
                guard a <= b else { continue }
                let row = y * W, by = (y & 3) << 2
                for x in a...b {
                    let edge = min(1, min(Double(x) - left, left + width - Double(x)) / (3 * u) + 0.25)
                    let d = Float(strength * (0.25 + 0.75 * fade) * edge)
                    if Dither.bayer4[by | (x & 3)] < d { p.px[row + x] = shaft[Int(art[row + x])] }
                }
            }
        }
    }

    /// The caustic net: bright where two drifting fields of noise cancel. It lights only solid things.
    func paintCaustics(_ p: ReefPen, art: UnsafeBufferPointer<UInt8>, lit: UnsafePointer<UInt32>, time t: Double,
                       from top: Int, sun: Double) {
        guard sun > 0.03, top < H else { return }
        let m = ReefWater.tex - 1
        let oxA = Int(t * 5.5), oyA = Int(t * 1.9), oxB = Int(-t * 4.1) , oyB = Int(t * 3.1)
        let span = Double(max(1, H - top))
        texA.withUnsafeBufferPointer { ta in
            texB.withUnsafeBufferPointer { tb in
                for y in top..<H {
                    let depth = Double(y - top) / span
                    let thr = Int((15 - 6 * depth) * (0.35 + 0.65 * sun))
                    let ra = ((y * 2 + oyA) & m) * ReefWater.tex, rb = ((y * 2 + oyB) & m) * ReefWater.tex
                    let row = y * W
                    for x in 0..<W {
                        let v = Int(ta[ra + ((x + oxA) & m)]) + Int(tb[rb + ((x + oxB) & m)]) - 255
                        if v < thr, v > -thr { p.px[row + x] = lit[Int(art[row + x])] }
                    }
                }
            }
        }
    }
}
