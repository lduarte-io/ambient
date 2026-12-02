import Foundation

// A Japanese maple leaning over the pond from the top-left bank: its canopy of red leaves is the nearest
// thing to the eye (the picture's foreground), drawn once into two layers — the far boughs and the near
// ones — that sway a pixel or two out of step with each other; by day its shadow lies on the water and
// the bank below it, one soft dappled shape with sun flecks in it. Every ink it uses is under the
// burn-in bar (it stands there for hours).

final class PondCanopy {
    /// The box the canopy and its shadow are drawn in, in frame pixels.
    let x0: Int, y0: Int, w: Int, h: Int
    /// The far and near boughs' inks (0 none) and the shadow (1 where it falls), each w × h.
    let far: UnsafeMutablePointer<UInt8>
    let near: UnsafeMutablePointer<UInt8>
    let shadow: UnsafeMutablePointer<UInt8>
    let phase: Double

    init(bounds: Vec2, unit u: Double, seed: UInt64) {
        var rng = SplitMix64(seed: seed &+ 0x3A91E)
        let W = bounds.x, H = bounds.y
        // A broad dome of foliage over the corner, and a few boughs reaching out over the water.
        struct Clump { let c: Vec2; let r: Double; let wob: Double }
        var clumps: [Clump] = []
        let dome = Vec2(rng.range(0.05, 0.08) * W, rng.range(0.06, 0.1) * H)
        for _ in 0..<9 {
            let a = rng.range(-0.4, 2.0), d = rng.range(0.2, 1) * 34 * u
            clumps.append(Clump(c: dome + Vec2.angle(a) * d, r: rng.range(12, 17) * u, wob: rng.range(0, 6.28)))
        }
        let reach = Vec2.angle(rng.range(0.45, 0.85))
        for k in 1...4 {
            let p = dome + reach * (Double(k) * 17 * u + 22 * u) + reach.perpendicular * (rng.range(-9, 9) * u)
            clumps.append(Clump(c: p, r: (13 - 1.6 * Double(k)) * u, wob: rng.range(0, 6.28)))
        }
        // The outer clumps first, so the middle of the dome is on top.
        clumps.sort { $0.c.distance(to: dome) > $1.c.distance(to: dome) }
        let shadowOff = KoiPainter.light * (-26 * u)
        let margin = 3.0
        var lo = Vec2(Double.infinity, Double.infinity), hi = Vec2(-Double.infinity, -Double.infinity)
        for c in clumps {
            for q in [c.c, c.c + shadowOff] {
                lo = Vec2(min(lo.x, q.x - c.r * 1.2 - margin), min(lo.y, q.y - c.r * 1.2 - margin))
                hi = Vec2(max(hi.x, q.x + c.r * 1.2 + margin), max(hi.y, q.y + c.r * 1.2 + margin))
            }
        }
        x0 = max(0, ifloor(lo.x)); y0 = max(0, ifloor(lo.y))
        w = max(1, min(Int(W), ifloor(hi.x) + 1) - x0); h = max(1, min(Int(H), ifloor(hi.y) + 1) - y0)
        far = .allocate(capacity: w * h); far.initialize(repeating: 0, count: w * h)
        near = .allocate(capacity: w * h); near.initialize(repeating: 0, count: w * h)
        shadow = .allocate(capacity: w * h); shadow.initialize(repeating: 0, count: w * h)
        phase = rng.range(0, 6.28)

        let light = KoiPainter.light
        let leafSeed = rng.next()
        // The boughs, where the leaves part: from the corner out to each reaching clump.
        for c in clumps where c.c.distance(to: dome) > 30 * u {
            let steps = max(2, Int(c.c.distance(to: dome) * 1.5))
            for k in 0...steps {
                let f = Double(k) / Double(steps)
                let p = Vec2.lerp(dome, c.c, f) - Vec2(Double(x0), Double(y0))
                Self.disc(far, w, h, center: p, radius: (2.2 - 1.1 * f) * u, ink: Ink.woodDark)
            }
        }
        for (n, c) in clumps.enumerated() {
            // The outer half of the clumps sway as the far layer, the rest (the top of the dome) as the near.
            let layer = n < clumps.count / 2 ? far : near
            let cx = c.c.x - Double(x0), cy = c.c.y - Double(y0)
            let reachR = c.r * 1.2
            let ya = max(0, ifloor(cy - reachR)), yb = min(h - 1, ifloor(cy + reachR))
            let xa = max(0, ifloor(cx - reachR)), xb = min(w - 1, ifloor(cx + reachR))
            guard ya <= yb, xa <= xb else { continue }
            for y in ya...yb {
                for x in xa...xb {
                    let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                    let d = (dx * dx + dy * dy).squareRoot()
                    let th = atan2(dy, dx)
                    // A ragged rim of leaf tips.
                    let rim = c.r * (1 + 0.09 * sin(6 * th + c.wob) + 0.06 * sin(11 * th + 2 * c.wob))
                        + (Noise.hash(x + x0, y + y0, leafSeed) - 0.5) * 1.6
                    guard d <= rim else { continue }
                    let i = y * w + x
                    let toLight = d > 0.01 ? (dx * light.x + dy * light.y) / d : 0
                    // Lit on the side toward the light, a dark crescent on the far side.
                    let hl = Vec2(dx, dy) - light * (0.38 * c.r)
                    let ragged = 0.55 + 0.12 * sin(7 * atan2(hl.y, hl.x) + c.wob) + 0.1 * (Noise.hash(x + x0, y + y0, leafSeed &+ 3) - 0.5)
                    var ink = Ink.hiSh
                    if hl.length < ragged * c.r { ink = Ink.hi }
                    if d > 0.62 * c.r, toLight < -0.35 { ink = Ink.brownSh }
                    // Where this clump lies over one beneath it, its shaded edge is a dark line.
                    let under = far[i] != 0 || near[i] != 0
                    if under, rim - d < 1.4, toLight < 0.3 { ink = Ink.brownSh }
                    // Single leaves catching the light, and gaps of shade between them.
                    let leaf = Noise.hash(x + x0, y + y0, leafSeed &+ 1)
                    if leaf < 0.07 { ink = ink == Ink.hi ? Ink.hiSh : (ink == Ink.hiSh ? Ink.brownSh : Ink.outline) }
                    else if leaf > 0.95, ink == Ink.hiSh { ink = Ink.hi }
                    layer[i] = ink
                }
            }
        }
        // The outline round the whole canopy (where the near layer meets open air, and the far).
        Self.outline(far, w, h, ink: Ink.outline, against: nil)
        Self.outline(near, w, h, ink: Ink.outline, against: nil, onlyOverEmpty: far)
        // The shadow: the canopy's shape cast down and away from the light, with sun flecks through it.
        let sx = Int(shadowOff.x.rounded()), sy = Int(shadowOff.y.rounded())
        for y in 0..<h {
            for x in 0..<w where far[y * w + x] != 0 || near[y * w + x] != 0 {
                let tx = x + sx, ty = y + sy
                guard tx >= 0, ty >= 0, tx < w, ty < h else { continue }
                if Noise.hash((tx + x0) / 3, (ty + y0) / 3, leafSeed &+ 2) < 0.1 { continue }
                shadow[ty * w + tx] = 1
            }
        }
    }

    deinit {
        far.deallocate()
        near.deallocate()
        shadow.deallocate()
    }

    private static func disc(_ p: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, center c: Vec2, radius r: Double,
                             ink: UInt8) {
        let ya = max(0, ifloor(c.y - r)), yb = min(h - 1, ifloor(c.y + r))
        let xa = max(0, ifloor(c.x - r)), xb = min(w - 1, ifloor(c.x + r))
        guard ya <= yb, xa <= xb else { return }
        for y in ya...yb {
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.x, dy = Double(y) + 0.5 - c.y
                if dx * dx + dy * dy <= r * r { p[y * w + x] = ink }
            }
        }
    }

    /// Mark with `ink` every empty pixel of `p` beside a filled one (`against` nil), or every filled
    /// pixel of `p` beside one of `p` that is empty but `against` has filled (where a near bough's edge
    /// lies over a far one). `onlyOverEmpty`: the outline goes only where that layer is empty too.
    private static func outline(_ p: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, ink: UInt8,
                                against: UnsafeMutablePointer<UInt8>?, onlyOverEmpty: UnsafeMutablePointer<UInt8>? = nil) {
        let marks = UnsafeMutablePointer<Bool>.allocate(capacity: w * h)
        marks.initialize(repeating: false, count: w * h)
        defer { marks.deallocate() }
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                func filled(_ xx: Int, _ yy: Int) -> Bool {
                    xx >= 0 && yy >= 0 && xx < w && yy < h && p[yy * w + xx] != 0
                }
                if let against {
                    guard p[i] != 0 else { continue }
                    var edge = false
                    for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        let xx = x + dx, yy = y + dy
                        if xx >= 0, yy >= 0, xx < w, yy < h, p[yy * w + xx] == 0, against[yy * w + xx] != 0 { edge = true }
                    }
                    if edge { marks[i] = true }
                } else {
                    guard p[i] == 0 else { continue }
                    if let o = onlyOverEmpty, o[i] != 0 { continue }
                    if filled(x + 1, y) || filled(x - 1, y) || filled(x, y + 1) || filled(x, y - 1) { marks[i] = true }
                }
            }
        }
        for i in 0..<(w * h) where marks[i] { p[i] = ink }
    }

    /// How far each layer leans this moment: a slow sway, livelier in a gust.
    func sway(time t: Double, gust: Double) -> (far: (Int, Int), near: (Int, Int)) {
        let a = 1.0 + 1.2 * gust
        let f = (Int((sin(t * 0.31 + phase) * 0.9 * a).rounded()), Int((sin(t * 0.23 + phase * 1.7) * 0.6 * a).rounded()))
        let n = (Int((sin(t * 0.41 + phase + 1.3) * 1.4 * a).rounded()), Int((sin(t * 0.33 + phase * 0.7) * 0.9 * a).rounded()))
        return (f, n)
    }

    /// Its shadow on whatever lies below (each pixel darkened once), moving with the near boughs.
    func paintShadow(onto c: IndexCanvas, offset o: (Int, Int)) {
        for y in 0..<h {
            let ty = y0 + y + o.1
            guard ty >= 0, ty < c.height else { continue }
            let row = shadow + y * w
            var x = 0
            while x < w {
                if x + 8 <= w, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                if row[x] != 0 { c.shade(x0 + x + o.0, ty) }
                x += 1
            }
        }
    }

    func paint(onto c: IndexCanvas, time t: Double, gust: Double) {
        let s = sway(time: t, gust: gust)
        Self.blit(far, w, h, x0 + s.far.0, y0 + s.far.1, onto: c)
        Self.blit(near, w, h, x0 + s.near.0, y0 + s.near.1, onto: c)
    }

    private static func blit(_ p: UnsafeMutablePointer<UInt8>, _ w: Int, _ h: Int, _ ox: Int, _ oy: Int, onto c: IndexCanvas) {
        for y in 0..<h {
            let ty = oy + y
            guard ty >= 0, ty < c.height else { continue }
            let row = p + y * w, out = c.px + ty * c.width
            var x = 0
            while x < w {
                if x + 8 <= w, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                let v = row[x], tx = ox + x
                if v != 0, tx >= 0, tx < c.width { out[tx] = v }
                x += 1
            }
        }
    }
}
