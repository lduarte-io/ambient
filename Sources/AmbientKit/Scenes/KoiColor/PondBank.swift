import Foundation

// The pond's still geography, made once from the seed and never repainted: a mossy bank along the top and
// the right side and a lobe of land in the bottom-left corner (the left side and the bottom run off the
// picture as open water), rounded stones along the waterline, a wooden jetty, a stone lantern, flat
// stones out in the water, and where the reeds grow. Everything here is an ink under the burn-in bar —
// it stands still for hours.

final class PondBank {
    struct Clump {
        let root: Vec2
        /// Unit vector out over the water.
        let lean: Vec2
        let blades: Int
        let length: Double
        let phase: Double
        /// 0 reeds, 1 irises, 2 cattails.
        let kind: Int
    }

    struct Island {
        let center: Vec2
        let radius: Double
    }

    let width: Int
    let height: Int
    let unit: Double
    /// The bank's inks; 0 where there is water.
    let land: IndexCanvas
    /// Pixels to the nearest land (0 on it), capped at 255.
    private(set) var shore: [Float] = []
    /// The land's runs, row by row: how the bank is put back over whatever swam under it.
    private(set) var runs: [(start: Int, count: Int)] = []
    private(set) var clumps: [Clump] = []
    private(set) var islands: [Island] = []
    private(set) var lantern = Vec2.zero
    private(set) var lanternRadius = 0.0
    /// The jetty's free end, out over the water.
    private(set) var jettyEnd = Vec2.zero

    init(size: PixelSize, unit: Double, seed: UInt64) {
        width = size.width
        height = size.height
        self.unit = unit
        land = IndexCanvas(width: size.width, height: size.height)
        var rng = SplitMix64(seed: seed &+ 0xBA4C)
        let w = width, h = height
        let W = Double(w), H = Double(h)
        let o1 = rng.range(0, 50), o2 = rng.range(0, 50), o3 = rng.range(0, 50)
        let top: (Double) -> Double = { x in H * (0.06 + 0.085 * Noise.smooth(x / W * 3.3 + o1, seed: seed &+ 1)) }
        let right: (Double) -> Double = { y in
            W * (0.04 + 0.065 * Noise.smooth(y / H * 2.9 + o2, seed: seed &+ 2)) * (1 - smoothstep(0.56, 0.9, y / H))
        }
        let la = W * rng.range(0.17, 0.22), lb = H * rng.range(0.24, 0.3)

        // The ground: moss in two greens, darker toward the water.
        for y in 0..<h {
            let fy = Double(y) + 0.5
            for x in 0..<w {
                let fx = Double(x) + 0.5
                var on = fy < top(fx) || fx > W - right(fy)
                if !on {
                    let ex = fx / la, ey = (H - fy) / lb
                    let rr = 1 + 0.14 * (Noise.smooth(atan2(ey, ex) * 2.4 + o3, seed: seed &+ 3) * 2 - 1)
                    on = ex * ex + ey * ey < rr * rr
                }
                if on { land.px[y * w + x] = Ink.mossDark }
            }
        }
        let inland = Self.chamfer(width: w, height: h) { self.land.px[$0] == 0 }
        let tufts = TileNoise(size: 128, period: 16, seed: seed &+ 9)
        var water = Self.chamfer(width: w, height: h) { self.land.px[$0] != 0 }
        var rim: [Int] = []
        for y in 0..<h {
            for x in 0..<w where land.px[y * w + x] != 0 {
                let i = y * w + x
                let d = Double(inland[i])
                if d < 1.5 {
                    land.px[i] = Ink.outline
                    rim.append(i)
                } else if d > 3 * unit {
                    let n = Double(tufts.sample(Double(x) * 1.9 / unit + o1, Double(y) * 1.9 / unit))
                    if n + Double(Bayer.at(x, y) - 0.5) * 0.22 > 0.53 { land.px[i] = Ink.moss }
                    let speck = Noise.hash(x, y, seed &+ 4)
                    if speck > 0.988 { land.px[i] = Ink.padMid } else if speck < 0.003 { land.px[i] = Ink.pinkDark }
                }
            }
        }

        // Stones along the waterline, a few missing so the moss comes down to the water in places.
        for i in stride(from: rim.count - 1, to: 0, by: -1) { rim.swapAt(i, rng.int(0, i)) }
        var placed: [(Vec2, Double)] = []
        for i in rim {
            let c = Vec2(Double(i % w), Double(i / w))
            let r = (rng.chance(0.16) ? rng.range(9.5, 13) : rng.range(4.5, 8.5)) * unit
            if placed.contains(where: { $0.0.distance(to: c) < ($0.1 + r) * 0.8 }) { continue }
            placed.append((c, r))
            if rng.chance(0.2) { continue }
            // Mostly on the bank, its toe in the water.
            let s = 4.0
            let out = Vec2(Double(Self.at(water, c.x + s, c.y, w, h) - Self.at(water, c.x - s, c.y, w, h)),
                           Double(Self.at(water, c.x, c.y + s, w, h) - Self.at(water, c.x, c.y - s, w, h))).normalized
            paintStone(center: c - out * (r * rng.range(0.1, 0.45)), radius: r, rng: &rng, mossy: rng.chance(0.55))
        }
        for _ in 0..<14 {
            let x = rng.int(0, w - 1), y = rng.int(0, h - 1)
            guard Double(inland[y * w + x]) > 7 * unit else { continue }
            paintStone(center: Vec2(Double(x), Double(y)), radius: rng.range(3.5, 6.5) * unit, rng: &rng, mossy: true)
        }

        // Flat stones out in the water, off the corner lobe: the turtle's.
        water = Self.chamfer(width: w, height: h) { self.land.px[$0] != 0 }
        for (fx, fy, r) in [(0.36, 0.83, 11.5), (0.45, 0.91, 6.5), (0.29, 0.9, 5.0)] {
            let c = Vec2(W * (fx + rng.range(-0.02, 0.02)), H * (fy + rng.range(-0.015, 0.015)))
            let rad = r * unit
            guard Double(Self.at(water, c.x, c.y, w, h)) > rad + 5 * unit else { continue }
            paintStone(center: c, radius: rad, rng: &rng, mossy: r < 6, flat: true)
            islands.append(Island(center: c, radius: rad))
        }

        paintJetty(y: H * rng.range(0.5, 0.6), from: W - right(H * 0.55) - W * rng.range(0.13, 0.17))
        let lx = W * rng.range(0.62, 0.78)
        paintLantern(at: Vec2(lx, max(9 * unit, top(lx) - 6 * unit)))

        shore = Self.chamfer(width: w, height: h) { self.land.px[$0] != 0 }
        for y in 0..<h {
            var x = 0
            while x < w {
                guard land.px[y * w + x] != 0 else { x += 1; continue }
                var e = x
                while e < w, land.px[y * w + e] != 0 { e += 1 }
                runs.append((y * w + x, e - x))
                x = e
            }
        }
        plantClumps(&rng)
    }

    // MARK: Asking

    /// Pixels from here to the nearest land (off the picture counts as its edge).
    @inline(__always)
    func distance(_ p: Vec2) -> Double {
        let x = clamp(ifloor(p.x), 0, width - 1), y = clamp(ifloor(p.y), 0, height - 1)
        return Double(shore[y * width + x])
    }

    /// The way out over the water from here (unit; zero where the bank is far off).
    func away(_ p: Vec2) -> Vec2 {
        let s = 4.0
        return Vec2(distance(Vec2(p.x + s, p.y)) - distance(Vec2(p.x - s, p.y)),
                    distance(Vec2(p.x, p.y + s)) - distance(Vec2(p.x, p.y - s))).normalized
    }

    // MARK: Making

    private static func at(_ f: [Float], _ x: Double, _ y: Double, _ w: Int, _ h: Int) -> Float {
        f[clamp(ifloor(y), 0, h - 1) * w + clamp(ifloor(x), 0, w - 1)]
    }

    /// A two-pass distance field: 0 where `zero` says so, growing by pixels (diagonals 1.4), capped at 255.
    private static func chamfer(width w: Int, height h: Int, zero: (Int) -> Bool) -> [Float] {
        var d = [Float](repeating: 255, count: w * h)
        for i in 0..<(w * h) where zero(i) { d[i] = 0 }
        d.withUnsafeMutableBufferPointer { d in
            for y in 0..<h {
                for x in 0..<w {
                    let i = y * w + x
                    var v = d[i]
                    if v == 0 { continue }
                    if x > 0 { v = min(v, d[i - 1] + 1) }
                    if y > 0 {
                        v = min(v, d[i - w] + 1)
                        if x > 0 { v = min(v, d[i - w - 1] + 1.414) }
                        if x < w - 1 { v = min(v, d[i - w + 1] + 1.414) }
                    }
                    d[i] = v
                }
            }
            for y in stride(from: h - 1, through: 0, by: -1) {
                for x in stride(from: w - 1, through: 0, by: -1) {
                    let i = y * w + x
                    var v = d[i]
                    if v == 0 { continue }
                    if x < w - 1 { v = min(v, d[i + 1] + 1) }
                    if y < h - 1 {
                        v = min(v, d[i + w] + 1)
                        if x < w - 1 { v = min(v, d[i + w + 1] + 1.414) }
                        if x > 0 { v = min(v, d[i + w - 1] + 1.414) }
                    }
                    d[i] = v
                }
            }
        }
        return d
    }

    /// A rounded stone seen from above: a dark outline, three greys lit from the upper left, moss on its
    /// lit shoulder. A flat one keeps a broad pale top (somewhere to sit).
    private func paintStone(center c: Vec2, radius R: Double, rng: inout SplitMix64, mossy: Bool, flat: Bool = false) {
        let aspect = flat ? rng.range(0.82, 0.95) : rng.range(0.7, 1.0)
        let axis = Vec2.angle(rng.range(0, .pi))
        let p1 = rng.range(0, 6.28), p2 = rng.range(0, 6.28)
        let mossSeed = rng.next()
        let reach = R * 1.2 + 1
        guard let ys = land.span(c.y - reach, c.y + reach, height),
              let xs = land.span(c.x - reach, c.x + reach, width) else { return }
        let light = KoiPainter.light
        for y in ys {
            let dy = Double(y) + 0.5 - c.y
            for x in xs {
                let dx = Double(x) + 0.5 - c.x
                let u = dx * axis.x + dy * axis.y, v = (dy * axis.x - dx * axis.y) / aspect
                let d = (u * u + v * v).squareRoot()
                let th = atan2(v, u)
                let r = R * (1 + 0.09 * sin(2 * th + p1) + 0.05 * sin(3 * th + p2))
                guard d <= r else { continue }
                let lit = (dx * light.x + dy * light.y) / R + Double(Bayer.at(x, y) - 0.5) * 0.16
                var ink = lit > (flat ? 0.05 : 0.34) ? Ink.stoneLight : (lit < (flat ? -0.5 : -0.22) ? Ink.stoneDark : Ink.stone)
                if r - d < 1.15 {
                    ink = Ink.outline
                } else if mossy, lit > -0.15,
                          Noise.smooth(Double(x) * 0.2 / unit, Double(y) * 0.2 / unit, seed: mossSeed) > 0.57 {
                    ink = lit > 0.25 ? Ink.moss : Ink.mossDark
                } else if Noise.hash(x, y, mossSeed) > 0.972 {
                    ink = Ink.stoneDark // a pit, a crack
                }
                land.px[y * width + x] = ink
            }
        }
    }

    /// A corner of jetty: planks out from the right bank, two posts at its free end.
    private func paintJetty(y yc: Double, from x0: Double) {
        let half = 7.5 * unit
        let xa = max(0, ifloor(x0)), ya = max(0, ifloor(yc - half)), yb = min(height - 1, ifloor(yc + half))
        guard xa < width, ya < yb else { return }
        let plank = max(3, Int((5.5 * unit).rounded()))
        for y in ya...yb {
            for x in xa..<width {
                var ink = Ink.wood
                if y == ya || y == yb || x == xa { ink = Ink.outline }
                else if (x - xa) % plank == 0 { ink = Ink.woodDark }
                else if y == yb - 1 || (Noise.hash(x / 3, y, 91) > 0.9 && (x - xa) % plank > 1) { ink = Ink.woodDark }
                land.px[y * width + x] = ink
            }
        }
        for py in [Double(ya), Double(yb)] {
            let c = Vec2(Double(xa) + 2.5 * unit, py)
            land.disc(center: c, radius: 2.9 * unit, Ink.outline)
            land.disc(center: c, radius: 1.8 * unit, Ink.woodDark)
            land.plot(ifloor(c.x - 0.6 * unit), ifloor(c.y - 0.6 * unit), Ink.wood)
        }
        jettyEnd = Vec2(Double(xa), yc)
    }

    /// The stone lantern from straight above: its six-sided cap, lit facet by facet, and the knob on top.
    private func paintLantern(at c: Vec2) {
        let R = 7.5 * unit
        lantern = c
        lanternRadius = R
        guard let ys = land.span(c.y - R - 1, c.y + R + 1, height), let xs = land.span(c.x - R - 1, c.x + R + 1, width) else { return }
        let la = KoiPainter.light.heading
        for y in ys {
            let dy = Double(y) + 0.5 - c.y
            for x in xs {
                let dx = Double(x) + 0.5 - c.x
                let d = max(abs(dy), abs(dy) * 0.5 + abs(dx) * 0.866)
                guard d <= R else { continue }
                let a = atan2(dy, dx)
                let facet = ((a + .pi) / (.pi / 3)).rounded(.down)
                let mid = facet * (.pi / 3) - .pi + .pi / 6
                let lit = cos(mid - la)
                let seam = abs((a + .pi) / (.pi / 3) - ((a + .pi) / (.pi / 3)).rounded()) * (dx * dx + dy * dy).squareRoot() < 0.6
                var ink = lit > 0.4 ? Ink.stoneLight : (lit < -0.4 ? Ink.stoneDark : Ink.stone)
                let e = (dx * dx + dy * dy).squareRoot()
                if R - d < 1.2 || (seam && e > 2.6 * unit) { ink = Ink.outline }
                if e < 2.6 * unit { ink = e > 1.7 * unit ? Ink.outline : Ink.stoneLight }
                land.px[y * width + x] = ink
            }
        }
    }

    /// Where reeds, irises and cattails stand: spaced along the waterline, leaning out over the water.
    private func plantClumps(_ rng: inout SplitMix64) {
        var spots: [Int] = []
        for i in 0..<(width * height) where shore[i] >= 1 && shore[i] < 2 { spots.append(i) }
        guard !spots.isEmpty else { return }
        for i in stride(from: spots.count - 1, to: 0, by: -1) { spots.swapAt(i, rng.int(0, i)) }
        for i in spots where clumps.count < 13 {
            let p = Vec2(Double(i % width) + 0.5, Double(i / width) + 0.5)
            if clumps.contains(where: { $0.root.distance(to: p) < 34 * unit }) { continue }
            if islands.contains(where: { $0.center.distance(to: p) < $0.radius + 8 * unit }) { continue }
            if p.distance(to: jettyEnd) < 26 * unit || p.distance(to: lantern) < 22 * unit { continue }
            let out = away(p)
            guard out != .zero else { continue }
            let pick = rng.unit()
            clumps.append(Clump(root: p - out * (3 * unit), lean: out, blades: rng.int(5, 8),
                                length: rng.range(14, 25) * unit, phase: rng.range(0, 6.28),
                                kind: pick < 0.4 ? 0 : (pick < 0.75 ? 1 : 2)))
        }
    }
}
