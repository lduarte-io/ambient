import Foundation

// What is behind the glass, and the grain the glass is drawn with.
//
// The night outside is painted once, twice over: SHARP (what a clear patch of glass shows — a streetlamp
// and its post, lamplit leaves, the wet road, a thin glow of sky over the treeline) and FOG (the same
// night through a misted pane — everything blurred away to soft shapes, plus the mist's own glow around
// each lamp). Both are wider than the scene, so the view can drift slowly behind the glass: the drops
// stay put while the world moves, and no lamp sits on one pixel for long.

/// A 64 × 64 blue-noise threshold tile (each rank used once, evenly spread at every density), built once
/// per process by largest-void insertion. The glass is dithered against it rather than the Bayer matrix:
/// mist is grain, not a lattice.
enum RainGrain {
    static let side = 64
    static let tile: [Float] = build()

    static func build() -> [Float] {
        let n = side, count = n * n, reach = 16
        let span = 2 * reach + 1
        var kernel = [Double](repeating: 0, count: span * span)
        for dy in -reach...reach {
            for dx in -reach...reach {
                let d2 = Double(dx * dx + dy * dy)
                kernel[(dy + reach) * span + dx + reach] = exp(-d2 / 4.5) + 0.08 * exp(-d2 / 72)
            }
        }
        var energy = [Double](repeating: 0, count: count)
        for i in 0..<count { energy[i] = Noise.hash(i, 31, 0x6A41) * 1e-6 }
        var out = [Float](repeating: 0, count: count)
        energy.withUnsafeMutableBufferPointer { e in
            kernel.withUnsafeBufferPointer { k in
                out.withUnsafeMutableBufferPointer { o in
                    for rank in 0..<count {
                        var best = 0
                        var bestE = Double.infinity
                        for i in 0..<count where e[i] < bestE {
                            bestE = e[i]
                            best = i
                        }
                        o[best] = (Float(rank) + 0.5) / Float(count)
                        e[best] = .infinity
                        let bx = best % n, by = best / n
                        for dy in -reach...reach {
                            let row = ((by + dy) & (n - 1)) * n
                            let krow = (dy + reach) * span + reach
                            for dx in -reach...reach { e[row + ((bx + dx) & (n - 1))] += k[krow + dx] }
                        }
                    }
                }
            }
        }
        return out
    }
}

final class RainOutside {
    /// The painted night is `bw × bh`: the scene plus a margin of `panX`, `panY` on every side.
    let bw: Int, bh: Int
    let panX: Int, panY: Int
    let sharp: UnsafeMutableBufferPointer<Float>
    let fog: UnsafeMutableBufferPointer<Float>
    /// The lamp's wide glow in the mist, kept apart so it can swell in a heavy shower (more water in the
    /// air to scatter it) and shrink in a lull: the pane shows `fog + halo × swell`.
    let halo: UnsafeMutableBufferPointer<Float>
    /// What lightning lights: the open sky as a clear pane shows it (1 sky, 0 trees and road), and the
    /// same through mist (blurred, and lit a little everywhere).
    let skyClear: UnsafeMutableBufferPointer<Float>
    let skyMist: UnsafeMutableBufferPointer<Float>
    /// The streetlamp's bulb, in painted-night pixels.
    let lamp: Vec2
    /// Where the road begins.
    let groundY: Double
    /// The top of the hedge the trees stand in.
    let hedgeY: Double

    init(size: PixelSize, unit u: Double, seed: UInt64) {
        var rng = SplitMix64(seed: seed)
        let W = Double(size.width), H = Double(size.height)
        panX = max(8, Int((0.1 * W).rounded()))
        panY = max(3, Int((0.035 * H).rounded()))
        bw = size.width + 2 * panX
        bh = size.height + 2 * panY
        let count = bw * bh
        sharp = .allocate(capacity: count)
        sharp.initialize(repeating: 0)
        fog = .allocate(capacity: count)
        fog.initialize(repeating: 0)
        halo = .allocate(capacity: count)
        halo.initialize(repeating: 0)
        skyClear = .allocate(capacity: count)
        skyClear.initialize(repeating: 0)
        skyMist = .allocate(capacity: count)
        skyMist.initialize(repeating: 0)

        let ox = Double(panX), oy = Double(panY)
        // The lamp stands right of centre, or (mirrored) left of it; the road's other lamps recede the
        // other way.
        let mirrored = rng.chance(0.5)
        func mx(_ f: Double) -> Double { ox + W * (mirrored ? 1 - f : f) }
        let side = mirrored ? -1.0 : 1.0
        lamp = Vec2(mx(rng.range(0.60, 0.68)), oy + H * rng.range(0.29, 0.34))
        groundY = oy + H * 0.83
        hedgeY = oy + H * 0.70
        let hedge = hedgeY
        let far: [(p: Vec2, s: Double)] = [
            (Vec2(mx(rng.range(0.24, 0.30)), oy + H * 0.53), 0.5),
            (Vec2(mx(rng.range(0.07, 0.12)), oy + H * 0.595), 0.3),
        ]

        let fine = TileNoise(size: 128, period: 32, seed: rng.next())   // leaves: features of 4 tile pixels
        let mid = TileNoise(size: 128, period: 16, seed: rng.next())    // boughs: 8
        let low = TileNoise(size: 64, period: 4, seed: rng.next())      // cloud: 16
        let ridgeSeed = rng.next()

        // The treeline: a hedge with crowns of every size standing out of it, as a signed distance
        // (negative inside); each crown is a cluster of lobes, so the tops are lumpy, never balls.
        var tree = [Float](repeating: 1e6, count: count)
        func lobe(_ cx: Double, _ cy: Double, _ R: Double, trunk: Bool) {
            let x0 = max(0, ifloor(cx - R - 1)), x1 = min(bw - 1, ifloor(cx + R + 1))
            let y0 = max(0, ifloor(cy - R - 1)), y1 = min(bh - 1, ifloor(trunk ? hedge + 1 : cy + R + 1))
            guard x0 <= x1, y0 <= y1 else { return }
            for py in y0...y1 {
                let dy = (Double(py) + 0.5 - cy) * 1.1
                for px in x0...x1 {
                    let dx = Double(px) + 0.5 - cx
                    var d = (dx * dx + dy * dy).squareRoot() - R
                    if trunk, dy > 0 { d = min(d, abs(dx) - 0.75 * R) }
                    let i = py * bw + px
                    if Float(d) < tree[i] { tree[i] = Float(d) }
                }
            }
        }
        var x = -50 * u
        while x < Double(bw) + 50 * u {
            let ridge = Noise.smooth(x / (150 * u), seed: ridgeSeed)
            let R = min(54, rng.range(18, 40) * (0.7 + 0.7 * ridge)) * u
            let cy = hedge - R * rng.range(0.55, 1.05) - ridge * 0.09 * H
            lobe(x, cy, R, trunk: true)
            // Smaller lobes on the crown's shoulders and top.
            for _ in 0..<rng.int(2, 4) {
                let a = rng.range(-2.6, -0.5)
                let r2 = R * rng.range(0.35, 0.6)
                lobe(x + cos(a) * R * 0.75, cy + sin(a) * R * 0.75, r2, trunk: false)
            }
            x += rng.range(16, 34) * u
        }

        // What a clear pane shows, and (`soft`, to be blurred) what the mist will make of it: the sky's
        // glow counts for more through mist (the mist scatters it), so the treeline still reads there as a
        // soft dark band under a paler sky.
        var soft = [Float](repeating: 0, count: count)
        let horizon = hedge - 0.2 * H
        for py in 0..<bh {
            let y = Double(py) + 0.5
            for px in 0..<bw {
                let x = Double(px) + 0.5
                let i = py * bw + px
                let dxl = x - lamp.x, dyl = y - lamp.y
                let dl = (dxl * dxl + dyl * dyl).squareRoot()
                var v = 0.0
                var scatter = 0.0
                if y >= groundY {
                    // The wet road: a pool of lamplight, and the lamp's reflection broken into dashes by
                    // the rain on it.
                    let gy = y - groundY
                    let grit = Double(fine.sample(x * 1.3, y * 1.3))
                    let pool = 0.30 * exp(-pow(dxl / (60 * u), 2) - pow((gy - 6 * u) / (10 * u), 2))
                    let dash = Double(mid.sample(x * 0.3 + 40, y * 2.6))
                    let width = (2.2 + 0.06 * gy / u) * u
                    let streak = exp(-pow(dxl / width, 2)) * exp(-gy / (60 * u)) * smoothstep(0.42, 0.52, dash)
                    v = pool * (0.4 + 1.2 * grit) + 1.1 * streak + 0.01
                    for f in far {
                        let fx = x - f.p.x
                        let fw = (1.4 + 0.05 * gy / u) * u * f.s * 2
                        v += 0.8 * exp(-pow(fx / fw, 2)) * exp(-gy / (34 * u)) * smoothstep(0.45, 0.55, dash)
                    }
                    scatter = 0.02
                } else {
                    let rough = (Double(mid.sample(x * 8 / (7 * u), y * 8 / (7 * u))) - 0.5) * 7 * u
                        + (Double(fine.sample(x * 2.1, y * 2.1)) - 0.5) * 3
                    let d = min(Double(tree[i]), hedge - y) + rough
                    // Sky: the town's glow lying low over the trees, in bands of cloud.
                    let cloud = Double(low.sample(x * 16 / (110 * u), y * 16 / (30 * u)))
                    let glow = 0.02 + 0.4 * exp(-max(0, horizon - y) / (0.1 * H))
                    let sky = glow * (0.35 + 1.1 * cloud)
                    if d < 0 {
                        // Leaves, lit where the lamp reaches them, and the crowns' edges against it.
                        let reach = 1 / (1 + pow(dl / (48 * u), 2))
                        let leaf = Double(fine.sample(x * 4 / (2.4 * u), y * 4 / (2.4 * u)))
                        let bough = Double(mid.sample(x * 8 / (13 * u) + 9, y * 8 / (13 * u) + 50))
                        var f = 1.6 * reach * smoothstep(0.52, 0.74, 0.55 * leaf + 0.5 * bough)
                        if d > -2.5 * u { f += 0.5 * reach }
                        v = min(0.85, f)
                    } else {
                        v = sky
                        scatter = 0.3 * sky
                        // Lightning lights the cloud most where the town's glow already does.
                        skyClear[i] = Float(0.45 + 0.55 * cloud)
                    }
                }
                // The lamp's own air: tight and bright, the rain in it.
                // (Through clean glass the bulb is a hard point with only a little glow round it; the wide
                // glow is the mist's.)
                v += 0.95 * exp(-dl / (3.2 * u)) + 0.12 * exp(-dl / (15 * u))
                if dyl > 0, y < groundY + 4 * u {
                    let ang = atan2(abs(dxl), dyl)
                    if ang < 0.6 { v += 0.10 * (1 - ang / 0.6) * exp(-dl / (110 * u)) }
                }
                for f in far {
                    let d = Vec2(x, y).distance(to: f.p)
                    v += 0.95 * exp(-d / (4 * u * f.s)) + 0.12 * exp(-d / (16 * u * f.s))
                }
                sharp[i] = Float(min(1, v))
                soft[i] = Float(min(1, v + scatter))
            }
        }

        // The lamp itself: a post, an arm, a shade over the bulb. Dark shapes with one lit edge.
        func put(_ px: Int, _ py: Int, _ v: Float) {
            guard px >= 0, py >= 0, px < bw, py < bh else { return }
            sharp[py * bw + px] = v
            if v < 0.5 { skyClear[py * bw + px] = 0 }
        }
        func standLamp(at p: Vec2, scale s: Double, side: Double) {
            let postX = ifloor(p.x + side * 10 * u * s)
            let top = ifloor(p.y - 8 * u * s)
            let thick = s * u >= 0.9 ? 2 : 1
            for py in top...max(top, ifloor(groundY) + 1) {
                for k in 0..<thick { put(postX + k, py, 0) }
                let lit = 0.8 * exp(-max(0, Double(py) - p.y) / (30 * u * s))
                put(side > 0 ? postX - 1 : postX + thick, py, Float(lit))
            }
            // The arm: a quarter turn from the post's top out over the road.
            let a = Vec2(Double(postX) + 0.5, Double(top)), b = Vec2(p.x, p.y - 3.2 * u * s)
            let c = Vec2(p.x + side * 3 * u * s, Double(top) - 3 * u * s)
            let steps = max(8, Int(24 * u * s))
            for k in 0...steps {
                let t = Double(k) / Double(steps)
                let q = Vec2.lerp(Vec2.lerp(a, c, t), Vec2.lerp(c, b, t), t)
                put(ifloor(q.x), ifloor(q.y), 0)
                put(ifloor(q.x), ifloor(q.y) - 1, 0)
            }
            // The shade, and the bulb under it.
            let half = max(1, Int((4.2 * u * s).rounded()))
            let shadeY = ifloor(p.y - 3.2 * u * s)
            for dx in -half...half {
                put(ifloor(p.x) + dx, shadeY, 0)
                if abs(dx) < half { put(ifloor(p.x) + dx, shadeY - 1, 0) }
            }
            let r = max(0.9, 2.5 * u * s)
            for py in ifloor(p.y - r)...ifloor(p.y + r) {
                for px in ifloor(p.x - r)...ifloor(p.x + r) {
                    let dx = Double(px) + 0.5 - p.x, dy = Double(py) + 0.5 - p.y
                    if dx * dx + dy * dy <= r * r, py > shadeY { put(px, py, 1) }
                }
            }
        }
        standLamp(at: lamp, scale: 1, side: side)
        for f in far { standLamp(at: f.p, scale: f.s, side: side) }

        // The same night through mist: blurred to soft shapes, under the mist's own thin veil and the
        // wide halo it throws around each lamp. Away from the lamps the misted pane is nearly dark.
        // Blurred enough to lose the leaves, not so much that the crowns' lumpy tops melt into one band.
        RainOutside.blur(&soft, width: bw, height: bh, radius: max(2, Int((2.6 * u).rounded())), passes: 3)
        var mist = Array(skyClear)
        RainOutside.blur(&mist, width: bw, height: bh, radius: max(2, Int((7 * u).rounded())), passes: 3)
        for i in 0..<count { skyMist[i] = 0.25 + 0.75 * mist[i] }
        for py in 0..<bh {
            let y = Double(py) + 0.5
            for px in 0..<bw {
                let x = Double(px) + 0.5
                let i = py * bw + px
                let dl = Vec2(x, y).distance(to: lamp)
                // A tight bright core where the bulb is, small enough that the view's drift carries it off
                // any one pixel, over a wide, lower glow.
                let core = dl / (0.012 * H)
                var still = 0.9 * exp(-core * core)
                for f in far {
                    let d = Vec2(x, y).distance(to: f.p)
                    still += 0.55 * f.s * exp(-d / (0.08 * H * f.s)) + 0.04 * f.s / (1 + pow(d / (0.12 * H), 2))
                }
                // The night comes through the mist faintly: the trees a darker shape against the town's
                // low glow, never a grain that fills the pane (the drops and the lamp carry the picture).
                fog[i] = Float(min(0.92, 0.003 + 0.27 * Double(soft[i]) + still))
                halo[i] = Float(0.42 * exp(-dl / (0.068 * H)) + 0.05 / (1 + pow(dl / (0.17 * H), 2)))
            }
        }
    }

    deinit {
        sharp.deallocate()
        fog.deallocate()
        halo.deallocate()
        skyClear.deallocate()
        skyMist.deallocate()
    }

    /// Repeated box blurs (three make a near-Gaussian), edges clamped.
    static func blur(_ a: inout [Float], width w: Int, height h: Int, radius r: Int, passes: Int) {
        var tmp = [Float](repeating: 0, count: w * h)
        let norm = 1 / Float(2 * r + 1)
        for _ in 0..<passes {
            for y in 0..<h {
                let row = y * w
                var sum: Float = 0
                for k in -r...r { sum += a[row + clamp(k, 0, w - 1)] }
                for x in 0..<w {
                    tmp[row + x] = sum * norm
                    sum += a[row + min(w - 1, x + r + 1)] - a[row + max(0, x - r)]
                }
            }
            for x in 0..<w {
                var sum: Float = 0
                for k in -r...r { sum += tmp[clamp(k, 0, h - 1) * w + x] }
                for y in 0..<h {
                    a[y * w + x] = sum * norm
                    sum += tmp[min(h - 1, y + r + 1) * w + x] - tmp[max(0, y - r) * w + x]
                }
            }
        }
    }
}
