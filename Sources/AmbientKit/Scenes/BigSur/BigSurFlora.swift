import Foundation

// big-sur — what grows on the bluff at her feet, all of it moved by the wind: the Monterey cypress's
// flat, wind-flagged crown (clumps painted once as little ink sprites, slid by the gusts), pampas
// plumes, orange poppies that close at night and in the fog, lupine, tall grass. A click on the
// flowers sends up petals and a butterfly; on the cypress, a gust shakes it and it sheds.

final class BigSurFlora {
    let land: BigSurLand
    let W: Int, H: Int, k: Double
    struct Clump { var at: Vec2; var sprite: BSprite; var give: Double }
    private(set) var clumps: [Clump] = []
    struct Flower { var x: Int; var y: Int; var kind: UInt8; var height: Int; var phase: Double }
    private(set) var flowers: [Flower] = []
    struct Plume { var x: Double; var y: Double; var height: Double; var phase: Double }
    private(set) var plumes: [Plume] = []
    struct Petal { var p: Vec2; var v: Vec2; var life: Double; var ink: UInt8 }
    static let petalCap = 90
    private(set) var petals: [Petal]
    private var nextPetal = 0
    struct Butterfly { var p: Vec2; var life: Double; var seed: Double }
    static let butterflyCap = 6
    private(set) var butterflies: [Butterfly]
    private var nextButterfly = 0
    /// The cypress, shaken by a click: 1 falling to 0.
    private(set) var shake = 0.0
    private var rng: SplitMix64
    /// The crown's box (for the click).
    private(set) var crown: (x0: Double, x1: Double, y0: Double, y1: Double) = (0, 0, 0, 0)

    init(land: BigSurLand, seed: UInt64) {
        self.land = land
        W = land.W; H = land.H; k = land.k
        rng = SplitMix64(seed: seed)
        petals = [Petal](repeating: Petal(p: .zero, v: .zero, life: 0, ink: 0), count: Self.petalCap)
        butterflies = [Butterfly](repeating: Butterfly(p: .zero, life: 0, seed: 0), count: Self.butterflyCap)
        let Wd = Double(W), Hd = Double(H)
        let t = land.cypressTop
        // The crown: flat layers streaming toward the land, the way the sea wind has combed them.
        // Pads, back to front: (dx, dy, rx, ry) as shares of the view, from where the trunk forks.
        let spec: [(Double, Double, Double, Double)] = [
            (0.035, -0.112, 0.05, 0.022), (-0.048, -0.086, 0.032, 0.018), (0.09, -0.098, 0.034, 0.016),
            (-0.012, -0.066, 0.058, 0.026), (0.062, -0.074, 0.066, 0.027), (0.148, -0.062, 0.04, 0.017),
            (-0.055, -0.038, 0.04, 0.02), (0.112, -0.034, 0.058, 0.022), (0.012, -0.024, 0.056, 0.021),
        ]
        var x0 = Wd, x1 = 0.0, y0 = Hd, y1 = 0.0
        for (i, c) in spec.enumerated() {
            let rx = max(5, Int(c.2 * Wd)), ry = max(3, Int(c.3 * Hd))
            let w = rx * 2 + 1, h = ry * 2 + 1
            var rows = [[UInt8]](repeating: [UInt8](repeating: 0, count: w), count: h)
            let kk = max(0.5, k)
            for y in 0..<h {
                for x in 0..<w {
                    let nx = Double(x - rx) / Double(rx), ny = Double(y - ry) / Double(ry)
                    // Ragged at the edge in tufts, domed on top, flat underneath (the sea wind combs it).
                    let tuftEdge = Noise.smooth(Double(x) * 0.32 / kk + Double(i) * 5, Double(y) * 0.45 / kk, seed: 77) - 0.5
                    let rag = 0.36 * tuftEdge + 0.1 * (BHash.unit(x + i * 31, y * 3) - 0.5)
                    let r2 = nx * nx + ny * ny * (ny > 0 ? 2.3 : 0.85)
                    guard r2 < 0.84 + rag else { continue }
                    // Lit tufts on top, the body in mid green, the underside and the rim in shadow.
                    let tuft = Noise.smooth(Double(x) * 0.42 / kk + Double(i) * 3, Double(y) * 0.6 / kk, seed: 79)
                    var ink: UInt8 = BInk.cyp1
                    if ny > 0.3 { ink = BInk.cyp0 }
                    else if tuft > 0.52 + 0.45 * (ny + 0.2) { ink = BInk.cyp2 }
                    if r2 > 0.6 + rag { ink = ny > 0 ? BInk.outline : BInk.cyp0 }
                    if ink == BInk.cyp1, BHash.unit(x * 3 + 1, y + i * 7) < 0.07 { ink = BInk.cyp0 }
                    rows[y][x] = ink
                }
            }
            let at = Vec2(t.x + c.0 * Wd - Double(rx), t.y + c.1 * Hd - Double(ry))
            clumps.append(Clump(at: at, sprite: BSprite(cells: rows), give: 0.45 + 0.1 * Double(i) + 0.5 * max(0, c.0) + 0.6 * max(0, -c.1 - 0.06)))
            x0 = min(x0, at.x); x1 = max(x1, at.x + Double(w)); y0 = min(y0, at.y); y1 = max(y1, at.y + Double(h))
        }
        crown = (x0, x1, y0, y1)
        // Poppies and lupine over the bluff, thicker toward its edge.
        var x = 3.0
        while x < Wd - 2 {
            let xi = Int(x)
            let depth = pow(rng.unit(), 1.6)
            let y = land.fgTop[xi] + 2 + Int(depth * (Hd - Double(land.fgTop[xi]) - 4))
            if y < H - 1 {
                let big = Double(y - land.fgTop[xi]) / max(1, Hd - Double(land.fgTop[xi]))
                flowers.append(Flower(x: xi, y: y, kind: rng.chance(0.62) ? 0 : 1, height: Int((3 + 4 * big + rng.range(0, 2)) * max(0.7, k)), phase: rng.range(0, 6.28)))
            }
            x += rng.range(2.5, 8) * max(0.6, k)
        }
        flowers.sort { $0.y < $1.y }
        for fx in [0.865, 0.90, 0.93, 0.955, 0.985, 0.32, 0.345] {
            let xi = min(W - 1, Int(fx * Wd))
            plumes.append(Plume(x: Double(xi), y: Double(land.fgTop[xi]) + rng.range(2, 10) * k, height: rng.range(0.11, 0.17) * Hd * (fx < 0.5 ? 0.62 : 1), phase: rng.range(0, 6.28)))
        }
    }

    func update(dt: Double, time: Double, wind: Double) {
        shake = max(0, shake - dt * 0.7)
        if shake > 0.3, rng.chance(dt * 26) { shed(count: 1) }
        for i in 0..<petals.count where petals[i].life > 0 {
            petals[i].life -= dt
            petals[i].v.y += (petals[i].ink == BInk.rock3 || petals[i].ink == BInk.sand0 ? 60 : 9) * k * dt
            petals[i].v.x += (wind * 16 * k - petals[i].v.x) * min(1, dt * 1.2)
            petals[i].p += petals[i].v * dt
            petals[i].p.x += sin(time * 5 + Double(i)) * 6 * k * dt
        }
        for i in 0..<butterflies.count where butterflies[i].life > 0 {
            butterflies[i].life -= dt
            let s = butterflies[i].seed
            let v = Vec2(Noise.wander(time * 0.5 + s, seed: 5) * 16 + wind * 5, Noise.wander(time * 0.6 + s * 3, seed: 9) * 10 - (butterflies[i].life < 3 ? 14 : 2))
            butterflies[i].p += v * (k * dt)
        }
    }

    private func shed(count: Int) {
        for _ in 0..<count {
            let c = clumps[rng.int(0, clumps.count - 1)]
            petals[nextPetal] = Petal(p: Vec2(c.at.x + rng.range(0, Double(c.sprite.w)), c.at.y + rng.range(0, Double(c.sprite.h))),
                                      v: Vec2(rng.range(4, 22) * k, rng.range(-6, 6) * k), life: rng.range(1.5, 3.2), ink: rng.chance(0.5) ? BInk.cyp2 : BInk.cyp1)
            nextPetal = (nextPetal + 1) % Self.petalCap
        }
    }

    /// A gust in the cypress.
    func shakeCypress() {
        shake = 1
        shed(count: 12)
    }

    func hitsCypress(_ p: Vec2) -> Bool {
        p.x >= crown.x0 - 4 && p.x <= crown.x1 + 4 && p.y >= crown.y0 - 4 && p.y <= crown.y1 + 0.2 * Double(H) && p.x < 0.34 * Double(W)
    }

    /// A click among the flowers: petals, and a butterfly goes up.
    func puff(at p: Vec2) {
        let inks: [UInt8] = [BInk.poppy0, BInk.poppy1, BInk.lupine1, BInk.magenta1, BInk.poppy0]
        for _ in 0..<14 {
            petals[nextPetal] = Petal(p: p, v: Vec2(rng.range(-26, 26) * k, -rng.range(12, 40) * k), life: rng.range(1.6, 3.4), ink: inks[rng.int(0, inks.count - 1)])
            nextPetal = (nextPetal + 1) % Self.petalCap
        }
        butterflies[nextButterfly] = Butterfly(p: p + Vec2(0, -3), life: rng.range(11, 17), seed: rng.range(0, 90))
        nextButterfly = (nextButterfly + 1) % Self.butterflyCap
    }

    /// A click on the cliffs: a few pebbles and dust tumble down.
    func tumble(at p: Vec2) {
        for _ in 0..<9 {
            petals[nextPetal] = Petal(p: p + Vec2(rng.range(-3, 3), rng.range(-2, 2)), v: Vec2(rng.range(-14, 6) * k, -rng.range(0, 14) * k),
                                      life: rng.range(1.2, 2.4), ink: rng.chance(0.5) ? BInk.rock3 : BInk.sand0)
            nextPetal = (nextPetal + 1) % Self.petalCap
        }
    }

    // MARK: Drawing

    func draw(_ s: BSurf, time: Double, wind: Double, closed: Bool) {
        let gust = wind * (0.6 + 0.4 * sin(time * 0.9)) + 0.25 * sin(time * 0.37)
        // The cypress crown.
        for (i, c) in clumps.enumerated() {
            let sway = gust * 2.2 * c.give * k + shake * 3.2 * sin(time * 17 + Double(i) * 1.3) * c.give
            let lift = shake * 1.2 * sin(time * 13 + Double(i))
            s.draw(c.sprite, x: Int((c.at.x + sway).rounded()), y: Int((c.at.y + lift).rounded()))
        }
        // Pampas: a fountain of blades and tall cream plumes that lean with the wind.
        for p in plumes {
            let lean = (gust * 5 + sin(time * 1.6 + p.phase) * 1.4 * (0.4 + wind)) * k
            let bx = Int(p.x), by = Int(p.y)
            for b in -4...4 {
                let len = Int(p.height * 0.42 * (1 - abs(Double(b)) / 7))
                for t in 0..<len {
                    let f = Double(t) / Double(max(1, len))
                    s.put(bx + Int(Double(b) * 1.6 * k * f * (1 + f)) + Int(lean * f * 0.3), by - t, b & 1 == 0 ? BInk.fg2 : BInk.stem)
                }
            }
            for j in 0..<3 {
                let hgt = p.height * (1 - 0.16 * Double(j)), off = Double(j - 1) * 3.5 * k
                let n = Int(hgt)
                for t in 0..<n {
                    let f = Double(t) / Double(n)
                    let x = Int(p.x + off * f + lean * f * f), y = by - t
                    if f < 0.6 { s.put(x, y, BInk.stem); continue }
                    // The plume: feathery, fattest in its middle, shaded on the lee side.
                    let g = (f - 0.6) / 0.4
                    let half = Int((0.6 + 2.2 * sin(g * .pi) * (1 - 0.3 * g)) * max(0.7, k))
                    for dx in -half...half {
                        if abs(dx) == half, (t + dx + j) & 1 == 0 { continue }
                        s.put(x + dx, y, dx > 0 ? BInk.pampas1 : BInk.pampas0)
                    }
                }
            }
        }
        // The flowers, nodding.
        for (i, f) in flowers.enumerated() {
            let nod = Int((gust * 1.6 + sin(time * 2.3 + f.phase) * 0.8 * (0.3 + wind)).rounded())
            for t in 0..<f.height { s.put(f.x + (t > f.height / 2 ? nod : 0), f.y - t, BInk.stem) }
            let hx = f.x + nod, hy = f.y - f.height
            if f.kind == 0 {
                if closed { s.put(hx, hy, BInk.poppy0); s.put(hx, hy - 1, BInk.poppy0) } else {
                    s.put(hx - 1, hy, BInk.poppy0); s.put(hx, hy, BInk.poppy1); s.put(hx + 1, hy, BInk.poppy0)
                    s.put(hx - 1, hy - 1, BInk.poppy0); s.put(hx + 1, hy - 1, BInk.poppy0)
                    if f.height > 5 { s.put(hx, hy - 1, BInk.poppy0); s.put(hx - 1, hy - 2, BInk.poppy1); s.put(hx + 1, hy - 2, BInk.poppy1) }
                }
            } else {
                let n = 3 + f.height / 3
                for t in 0..<n {
                    s.put(hx, hy - t, (t + i) & 1 == 0 ? BInk.lupine0 : BInk.lupine1)
                    if t < n - 2 { s.put(hx + ((t & 1 == 0) ? 1 : -1), hy - t, BInk.lupine0) }
                }
            }
        }
        for p in petals where p.life > 0 { s.put(Int(p.p.x), Int(p.p.y), p.ink) }
        for b in butterflies where b.life > 0 { Self.drawButterfly(s, at: b.p, time: time + b.seed, moth: false) }
    }

    /// A monarch (or, at night, a pale moth): two wings that open and shut.
    static func drawButterfly(_ s: BSurf, at p: Vec2, time: Double, moth: Bool) {
        let x = Int(p.x), y = Int(p.y)
        let open = sin(time * 14) > -0.2
        let wing = moth ? BInk.moon : BInk.monarch, edge = moth ? BInk.moonShade : BInk.monarchDark
        s.put(x, y, BInk.outline); s.put(x, y + 1, BInk.outline)
        if open {
            s.put(x - 1, y, wing); s.put(x + 1, y, wing); s.put(x - 2, y - 1, wing); s.put(x + 2, y - 1, wing)
            s.put(x - 1, y - 1, wing); s.put(x + 1, y - 1, wing); s.put(x - 1, y + 1, wing); s.put(x + 1, y + 1, wing)
            s.put(x - 2, y - 2, edge); s.put(x + 2, y - 2, edge); s.put(x - 2, y, edge); s.put(x + 2, y, edge)
        } else {
            s.put(x - 1, y - 1, wing); s.put(x + 1, y - 1, wing); s.put(x - 1, y - 2, edge); s.put(x + 1, y - 2, edge)
        }
    }
}

extension BSprite {
    init(cells rows: [[UInt8]]) {
        h = rows.count
        w = rows.first?.count ?? 0
        cells = rows.flatMap { $0 }
    }
}
