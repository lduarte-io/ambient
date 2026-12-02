import Foundation

// The meadow's small things: grass that bends as each gust crosses it in a wave of light, the flowers in
// their weeks (pasque flowers in the melt; columbine, paintbrush, lupine and sunflowers in high summer),
// gold litter under the aspens, the tall grass at her feet, mist in the cold dawn and steam after rain.

final class HCMeadow {
    let geo: HCGeometry
    let windSeed: UInt64
    struct Tuft { var x: Int32; var y: Int32; var depth: Float; var flower: Float; var kind: UInt8; var seed: UInt16 }
    var tufts: [Tuft] = []
    struct Blade { var x: Double; var base: Double; var height: Double; var lean: Double; var phase: Double; var dark: Bool; var head: Bool }
    var blades: [Blade] = []
    var litter: [(x: Int32, y: Int32, gold: Bool)] = []
    let mistNoise: TileNoise
    /// The mist band's heart, column by column (reused each frame).
    var mistHeart: [Double]

    init(geo: HCGeometry, land: HCLand, seed: UInt64) {
        self.geo = geo
        var rng = SplitMix64(seed: seed)
        windSeed = rng.next()
        mistNoise = TileNoise(size: 64, period: 4, seed: rng.next())
        mistHeart = [Double](repeating: 0, count: max(1, geo.width))
        let u = geo.unit, W = Double(geo.width), H = Double(geo.height)
        var y = geo.meadowLine + 3 * u
        while y < H {
            let d = geo.meadowDepth(y)
            let step = (4 + 7 * d) * u
            var x = rng.range(0, step)
            while x < W {
                let xi = Int(x), yi = Int(y + rng.range(-1.5, 1.5) * u)
                if xi >= 0, xi < geo.width, yi > 0, yi < geo.height, land.kind[yi * geo.width + xi] == HLayer.meadow {
                    tufts.append(Tuft(x: Int32(xi), y: Int32(yi), depth: Float(d), flower: Float(rng.unit()), kind: UInt8(rng.int(0, 4)), seed: UInt16(rng.int(0, 65535))))
                }
                x += step * rng.range(0.7, 1.4)
            }
            y += max(2, (2.6 + 4.5 * d) * u)
        }
        var bx = 0.0
        while bx < W {
            let edge = clamp(max(1 - bx / (0.3 * W), (bx - 0.68 * W) / (0.32 * W)), 0, 1)
            if rng.chance(0.25 + 0.75 * edge) {
                // (Tall: the frame's foot is nearer her than the design's, so the grass there stands taller.)
                let base = H + 2 - rng.range(0, 5) * u, high = (6 + (9 + 18 * edge) * rng.unit()) * u * (geo.tall ? 1.8 : 1)
                blades.append(Blade(x: bx, base: base, height: high, lean: rng.range(-0.35, 0.35),
                                    phase: rng.range(0, 6.28), dark: rng.chance(0.7), head: rng.chance(0.2)))
            }
            bx += rng.range(1.2, 3.6) * u
        }
        // Where leaves come to lie: under the grove and round the cottonwood's foot.
        // (Tall: under the grove's own rows, and round the tree's foot at the design's spread.)
        for _ in 0..<420 {
            let grove = rng.chance(0.6)
            let x = grove ? W * rng.range(0, 0.33) : geo.treeBase.x + rng.range(-0.2, 0.2) * W
            let yy: Double
            if geo.tall { yy = grove ? geo.band(rng.range(0.3, 0.95)) : geo.treeBase.y + rng.range(-0.03, 0.09) * geo.rows }
            else { yy = grove ? H * rng.range(0.68, 0.9) : geo.treeBase.y + rng.range(-0.03, 0.09) * H }
            litter.append((Int32(x), Int32(yy), rng.chance(0.7)))
        }
    }

    /// How far each flower is out (pasque, columbine, paintbrush, lupine, sunflower) at this time of year.
    static func bloom(_ kind: Int, _ yp: Double) -> Double {
        switch kind {
        case 0: return smoothstep(0.07, 0.11, yp) * (1 - smoothstep(0.17, 0.22, yp))
        case 1: return smoothstep(0.24, 0.29, yp) * (1 - smoothstep(0.40, 0.46, yp))
        case 2: return smoothstep(0.21, 0.27, yp) * (1 - smoothstep(0.43, 0.5, yp))
        case 3: return smoothstep(0.19, 0.25, yp) * (1 - smoothstep(0.37, 0.43, yp))
        default: return smoothstep(0.29, 0.35, yp) * (1 - smoothstep(0.47, 0.54, yp))
        }
    }

    func drawGrass(_ f: HCFrame, time: Double, year yp: Double, gust: Double, wind: Double, night: Double) {
        let W = Double(geo.width)
        let gustPhase = time * 0.42 * (wind >= 0 ? 1 : -1)
        var blooms = [Double](repeating: 0, count: 5)
        for k in 0..<5 { blooms[k] = Self.bloom(k, yp) }
        let big = geo.unit > 0.75
        for t in tufts {
            let x = Int(t.x), y = Int(t.y)
            let base = f.ink[y * geo.width + x]
            if base >= HInk.snow, base <= HInk.snowBlue {
                // Snow: a glint that comes and goes.
                if t.flower < 0.1, sin(time * 1.7 + Double(t.seed)) > 0.8 { f.plot(x, y, HInk.snowGlint) }
                continue
            }
            guard base >= HInk.grass0, base <= HInk.mud else { continue }
            let g = Noise.smooth(Double(x) / W * 3.4 - gustPhase + Double(y) * 0.004, seed: windSeed) * (0.25 + gust * 1.5)
            let lean = g > 0.75 ? 2 : (g > 0.4 ? 1 : 0)
            let near = t.depth > 0.45
            let k = Int(t.kind)
            if Double(t.flower) < blooms[k] * 0.42 {
                let sx = x + lean
                switch k {
                case 0:
                    f.plot(sx, y - 1, HInk.fPurple); if near, big { f.plot(sx + 1, y - 1, HInk.fPurple); f.plot(sx, y - 2, HInk.fPurple); f.plot(sx + 1, y - 2, HInk.fYellow) }
                case 1:
                    f.plot(sx, y - 2, HInk.fWhite)
                    if near, big { f.plot(sx - 1, y - 2, HInk.fBlue); f.plot(sx + 1, y - 2, HInk.fBlue); f.plot(sx, y - 3, HInk.fBlue); f.plot(sx, y - 1, HInk.grass1) }
                    else { f.plot(sx, y - 1, HInk.fBlue) }
                case 2:
                    f.plot(sx, y - 2, HInk.fRed); f.plot(sx, y - 1, HInk.fRed)
                    if near, big { f.plot(sx, y - 3, HInk.fRed); f.plot(sx + 1, y - 2, HInk.fRed); f.plot(x, y, HInk.grass0) }
                case 3:
                    f.plot(sx, y - 1, HInk.fPurple); f.plot(sx, y - 2, HInk.fPurple)
                    if near, big { f.plot(sx, y - 3, HInk.fBlue); f.plot(sx, y - 4, HInk.fBlue); f.plot(x, y, HInk.grass0) }
                default:
                    f.plot(sx, y - 2, HInk.fYellow)
                    if near, big {
                        f.plot(sx - 1, y - 3, HInk.fYellow); f.plot(sx + 1, y - 3, HInk.fYellow); f.plot(sx, y - 4, HInk.fYellow)
                        f.plot(sx - 1, y - 2, HInk.fYellow); f.plot(sx + 1, y - 2, HInk.fYellow); f.plot(sx, y - 3, HInk.fCenter); f.plot(x, y - 1, HInk.grass1); f.plot(x, y, HInk.grass0)
                    }
                }
                continue
            }
            // A blade or two, bright where the gust's wave is passing.
            let tip: UInt8 = g > 0.55 ? HInk.grass3 : (t.seed & 1 == 0 ? min(HInk.grass3, base &+ 1) : max(HInk.grass0, base &- 1))
            f.plotGround(x, y, base == HInk.mud ? HInk.grass1 : max(HInk.grass0, min(HInk.grass3, base) &- 1))
            f.plotGround(x + lean, y - 1, tip)
            if near, big { f.plotGround(x + lean + (lean > 0 ? 1 : 0), y - 2, tip); if t.seed & 2 == 0 { f.plotGround(x + 2, y, tip) } }
        }
    }

    /// Fallen leaves under the trees: gold in autumn, gone under the snow.
    func drawLitter(_ f: HCFrame, amount: Double) {
        guard amount > 0.02 else { return }
        let n = Int(Double(litter.count) * min(1, amount))
        for k in 0..<n {
            let s = litter[k]
            let x = Int(s.x), y = Int(s.y)
            guard x >= 0, y >= 0, x < geo.width - 1, y < geo.height else { continue }
            // Under snow, the leaves are buried.
            let ink = f.ink[y * geo.width + x]
            guard ink < HInk.snow || ink > HInk.snowGlint else { continue }
            f.plotGround(x, y, s.gold ? HInk.goldLeaf0 : HInk.leafFall)
            if k % 3 == 0 { f.plotGround(x + 1, y, HInk.goldLeaf1) }
        }
    }

    func drawBlades(_ f: HCFrame, time: Double, year yp: Double, gust: Double, wind: Double, snow: Double) {
        let wintry = snow > 0.35
        let straw = yp > 0.52 || yp < 0.08
        for b in blades {
            let bend = b.lean + gust * (0.45 + 0.35 * sin(time * 1.5 + b.phase)) + wind * 0.012
            let stalk: UInt8 = wintry ? HInk.barkLight : (b.dark ? HInk.grass0 : HInk.grass1)
            let tip: UInt8 = wintry ? HInk.bark : (straw ? HInk.grass3 : HInk.grass2)
            let h = b.height * (wintry ? 0.65 : 1)
            let n = Int(h)
            guard n > 1 else { continue }
            var tx = 0, ty = 0
            for k in 0..<n {
                let t = Double(k) / h
                let x = Int((b.x + bend * t * t * h * 0.55).rounded()), y = Int(b.base) - k
                f.plot(x, y, k > n * 2 / 3 ? tip : stalk)
                tx = x; ty = y
            }
            if b.head {
                let head: UInt8 = wintry ? HInk.snow : (straw ? HInk.goldLeaf1 : HInk.grass3)
                f.plot(tx, ty - 1, head); f.plot(tx + 1, ty, head); f.plot(tx - 1, ty, head); f.plot(tx, ty - 2, head)
            }
        }
    }

    /// Mist lying in the meadow at a cold dawn; after a storm, steam lifting off the wet grass.
    /// Long streaks lying in the low ground, thickest along the far meadow and the creek, solid at their
    /// hearts and dithered at their edges, drifting with the air; steam rises out of them after a storm.
    /// Never over snow (a snowfield at dawn is its own pale).
    func drawMist(_ f: HCFrame, land: HCLand, amount: Double, rising: Double, time: Double) {
        guard amount > 0.04 else { return }
        let W = geo.width, H = Double(geo.height), u = geo.unit
        // (Tall: the design's own meadow depth at the one scale, so the mist lies in the far meadow as there,
        // not down the whole longer meadow.)
        let depthH = geo.tall ? geo.rows * 0.385 : H - geo.meadowLine
        let r = clamp(rising, 0, 1)
        // The band's heart wanders along its length (and its upper edge breaks into wisps as steam rises).
        let heart = geo.meadowLine + depthH * 0.16
        let wander = (9 + 10 * r) * u
        for x in 0..<W { mistHeart[x] = heart + (Noise.smooth(Double(x) * 0.02 / u + time * 0.05, seed: windSeed &+ 9) - 0.5) * 2 * wander }
        let above = (11 + 14 * r) * u, below = depthH * 0.26
        let top = max(0, Int(heart - wander - above)), bottom = min(geo.height, Int(heart + wander + below))
        guard top < bottom else { return }
        let kx = (0.09 + 0.16 * r) / u, ky = (0.75 - 0.6 * r) / u
        let drift = time * 0.07
        let lift = rising * time * 0.9 * u
        for y in top..<bottom {
            let yd = Double(y) + lift
            let row = y * W
            var n = 0.0
            for x in 0..<W {
                let dy = Double(y) - mistHeart[x]
                let e = dy / (dy < 0 ? above : below)
                guard e * e < 1 else { continue }
                if x & 1 == 0 || n == 0 { n = Double(mistNoise.sample(Double(x) * kx + drift, yd * ky)) }
                // At most a little over half the pixels: a haze the meadow shows through, never a slab.
                let d = amount * (1 - e * e) * smoothstep(0.42, 0.74, n) * 0.8
                let i = row + x
                guard d > 0.12, Double(hcBayer(x, y)) < d else { continue }
                let ink = f.ink[i]
                guard land.kind[i] >= HLayer.hill, ink < HInk.snow || ink > HInk.snowGlint else { continue }
                f.ink[i] = HInk.mist
            }
        }
    }
}
