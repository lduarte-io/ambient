import Foundation

// The street trees: the year's first carriers. Each is grown once from its seed into a small picture —
// a trunk and boughs, and over them a crown of leaf pixels that each know when in the year they come,
// when they turn and when they let go — and painted every frame through the day of the year: bare twigs,
// buds, blossom (the cherries in full pink), new pale leaves, summer's deep green, the turning in stages
// (each kind to its own colours), the thinning, bare again. A tree keeps its own small lag, so a street
// never turns all at once.

struct CityTree {
    enum Kind: UInt8 { case cherry, maple, ginkgo, plane }

    var x: Int
    var r: Int
    var seed: UInt64
    var kind = Kind.maple
    /// How far behind the year this tree runs (a phase).
    var lag = 0.0
    /// The picture's place and size.
    var ox = 0, oy = 0, w = 0, h = 0
    /// Per pixel of the crown: 0 none, 1 the shaded underside, 2 the body, 3 lit from above.
    var shade: [UInt8] = []
    /// When the pixel's leaf comes in spring and goes in autumn (low comes first and goes last).
    var order: [UInt8] = []
    /// When it blossoms and when it turns (low first: the top of the crown leads).
    var turn: [UInt8] = []
    /// Trunk, boughs and twigs: 0 none, 1 bark, 2 bark in the light.
    var wood: [UInt8] = []
    /// The crown's middle, for whatever falls from it.
    var crownY = 0

    init(x: Int, r: Int, seed: UInt64, groundY G: Int) {
        self.x = x
        self.r = r
        self.seed = seed
        var rng = SplitMix64(seed: seed)
        let pick = rng.unit()
        kind = pick < 0.3 ? .cherry : pick < 0.58 ? .maple : pick < 0.8 ? .ginkgo : .plane
        lag = rng.range(0, 0.028)
        let R = Double(r)
        let cx = Double(x) + 1, cy = Double(G - 31)
        crownY = G - 31
        ox = x - r - 6
        oy = G - 31 - r - 4
        w = 2 * r + 14
        h = G + 14 - oy
        let n = w * h
        shade = [UInt8](repeating: 0, count: n)
        order = shade
        turn = shade
        wood = shade

        // The trunk, with a root flare, and five boughs fanning into the crown, each with twigs.
        func mark(_ px: Int, _ py: Int, _ v: UInt8) {
            let lx = px - ox, ly = py - oy
            if lx >= 0, ly >= 0, lx < w, ly < h, wood[ly * w + lx] < v { wood[ly * w + lx] = v }
        }
        func stroke(_ a: Vec2, _ b: Vec2, _ v: UInt8) {
            let d = b - a
            let steps = max(1, Int(max(abs(d.x), abs(d.y)) * 1.5))
            for k in 0...steps {
                let p = a + d * (Double(k) / Double(steps))
                mark(Int(p.x.rounded(.down)), Int(p.y.rounded(.down)), v)
            }
        }
        for y in (G - 19)...(G + 12) { mark(x, y, 2); mark(x + 1, y, 1) }
        mark(x - 1, G + 12, 1); mark(x + 2, G + 12, 1)
        let fork = Vec2(Double(x) + 0.5, Double(G - 18))
        let boughs = 5
        for k in 0..<boughs {
            let a = -Double.pi / 2 + (Double(k) - Double(boughs - 1) / 2) * 0.52 + rng.range(-0.1, 0.1)
            let len = R * rng.range(0.8, 1.0)
            let tip = Vec2(cx + cos(a) * len, cy + 3 + sin(a) * len * 0.8)
            stroke(fork, tip, k < 2 ? 2 : 1)
            for s in 0..<2 {
                let from = Vec2.lerp(fork, tip, s == 0 ? 0.45 : 0.72)
                let ta = a + (s == 0 ? -0.75 : 0.7) + rng.range(-0.15, 0.15)
                stroke(from, from + Vec2(cos(ta), sin(ta) * 0.9) * (R * rng.range(0.3, 0.45)), 1)
            }
        }

        // The crown: a clump of overlapping rounds, lit from the upper left, shaded underneath, and
        // broken into leaves by a little grain.
        var discs: [(c: Vec2, r: Double)] = []
        for _ in 0..<12 {
            discs.append((Vec2(cx + rng.range(-R * 0.62, R * 0.62), cy + rng.range(-R * 0.5, R * 0.36)), R * rng.range(0.44, 0.6)))
        }
        let s32 = UInt32(truncatingIfNeeded: seed)
        for ly in 0..<h {
            for lx in 0..<w {
                let px = ox + lx, py = oy + ly
                let p = Vec2(Double(px) + 0.5, Double(py) + 0.5)
                var body = false, lit = false, under = false
                for d in discs {
                    let a = p - d.c
                    if a.x * a.x + a.y * a.y <= d.r * d.r { body = true }
                    let b = p - (d.c + Vec2(-1.2, -1.8))
                    let rl = d.r - 2.3
                    if rl > 0, b.x * b.x + b.y * b.y <= rl * rl { lit = true }
                    let u = p - (d.c + Vec2(0.4, 1.7))
                    if u.x * u.x + u.y * u.y <= (d.r + 0.3) * (d.r + 0.3) { under = true }
                }
                guard body || under else { continue }
                let i = ly * w + lx
                let grain = CityHash.unit(s32 &+ UInt32(truncatingIfNeeded: px &* 131), UInt32(truncatingIfNeeded: py))
                if body {
                    shade[i] = lit ? (grain > 0.3 ? 3 : 2) : (grain < 0.16 ? 1 : 2)
                } else {
                    shade[i] = 1
                }
                let cell = CityHash.u32(s32 &+ UInt32(truncatingIfNeeded: (px >> 1) &* 7919), UInt32(truncatingIfNeeded: py >> 1))
                order[i] = UInt8(cell % 255)
                let patch = CityHash.unit(s32 &+ 17 &+ UInt32(truncatingIfNeeded: (px / 3) &* 104_729), UInt32(truncatingIfNeeded: py / 3))
                let height = Float(clamp((Double(py) - (cy - R)) / (2 * R), 0, 1))
                turn[i] = UInt8(clamp((height * 0.42 + patch * 0.58) * 254, 0, 254))
            }
        }
    }
}

extension CityScene {
    /// The leaf colours of one kind at one stage, darkest first (daylight colours).
    static func turnedLeaves(_ kind: CityTree.Kind, stage: Int) -> (UInt32, UInt32, UInt32) {
        if stage == 0 { return (0x6E7422, 0x98A02E, 0xB4B83C) }
        switch (kind, stage) {
        case (.maple, 1): return (0x96441C, 0xC06A26, 0xD88A30)
        case (.maple, _): return (0x74201A, 0xA83020, 0xC84A28)
        case (.ginkgo, 1): return (0x94782A, 0xC09A2C, 0xD4B43A)
        case (.ginkgo, _): return (0x8E6E1E, 0xBC8E22, 0xD0A82E)
        case (.cherry, 1): return (0x9A4A20, 0xC06428, 0xD68432)
        case (.cherry, _): return (0x742A20, 0xA03A24, 0xBC562C)
        case (.plane, 1): return (0x84561E, 0xAC782A, 0xC4943A)
        case (.plane, _): return (0x583618, 0x805024, 0x9C6C34)
        }
    }

    /// The street tree under a click, if any: a crown pixel it is wearing now, or its wood, within a pixel.
    func treeAt(_ px: Int, _ py: Int) -> Int? {
        for (n, t) in layout.trees.enumerated() {
            let lx0 = px - t.ox, ly0 = py - t.oy
            guard lx0 >= -1, ly0 >= -1, lx0 <= t.w, ly0 <= t.h else { continue }
            let p = CityYear.wrap(year.phase - t.lag)
            let dressed = CityYear.leaf(p) > 0.08 || (t.kind == .cherry && CityYear.blossom(p) > 0.08)
            for dy in -1...1 {
                for dx in -1...1 {
                    let lx = lx0 + dx, ly = ly0 + dy
                    guard lx >= 0, ly >= 0, lx < t.w, ly < t.h else { continue }
                    let i = ly * t.w + lx
                    if t.wood[i] != 0 || (dressed && t.shade[i] != 0) { return n }
                }
            }
        }
        return nil
    }

    /// A click on a tree shakes it: down come petals in blossom time, leaves (a few green ones in
    /// summer, a flurry once they have turned), snow off the boughs in winter, and the crown sways.
    func shakeTree(_ n: Int) {
        treeShake[n] = 1.3
        let t = layout.trees[n]
        let p = CityYear.wrap(year.phase - t.lag)
        let w = weather.wind
        if t.kind == .cherry, CityYear.blossom(p) > 0.12 {
            for _ in 0..<14 { events.shed(from: t, petal: true, layout: layout, wind: w, rng: &rng) }
        } else if CityYear.leaf(p) > 0.15 {
            let turned = CityYear.turned(p) > 0.15
            for _ in 0..<(turned ? 16 : 6) {
                let col = turned ? RGB(hex: CityScene.turnedLeaves(t.kind, stage: rng.int(0, 2)).1) : RGB(hex: 0x4E8E3A)
                events.shed(from: t, petal: false, layout: layout, wind: w, rng: &rng, colour: col)
            }
        } else if snow.depth > 0.06 {
            for _ in 0..<14 { events.shed(from: t, petal: false, layout: layout, wind: w, rng: &rng, snow: true) }
        } else {
            for _ in 0..<3 { events.shed(from: t, petal: false, layout: layout, wind: w, rng: &rng, colour: RGB(hex: 0x6A4A2A)) }
        }
    }

    func drawTrees(_ c: ColorCanvas) {
        let yp = year.phase
        let twinkle = UInt32(truncatingIfNeeded: Int(time * 2.2))
        let swayRow = layout.groundY - 19
        for (ti, t) in layout.trees.enumerated() {
            let p = CityYear.wrap(yp - t.lag)
            // A shaken tree's crown sways, the boughs with it, settling as the shake dies.
            let shake = treeShake[ti]
            let sway = shake > 0 ? Int((sin(time * 24 + Double(ti)) * 2.2 * min(1, shake / 0.9)).rounded()) : 0
            let cherry = t.kind == .cherry
            let leafT = Int(CityYear.leaf(p) * 255)
            let blossomT = Int(CityYear.blossom(p) * (cherry ? 255 : 70))
            let budT = Int(CityYear.bud(p) * 120)
            let turnT = Int(CityYear.turned(p) * 255 * 1.5)
            let fresh = Float(CityYear.fresh(p))
            // This frame's little palettes, through the light.
            let g0 = light.still(RGB(hex: 0x2A5A2A).mixed(RGB(hex: 0x4A7A2A), fresh))
            let g1 = light.still(RGB(hex: 0x3A7A3A).mixed(RGB(hex: 0x6AA63A), fresh))
            let g2 = light.still(RGB(hex: 0x5A9A44).mixed(RGB(hex: 0x94C24E), fresh))
            let y = CityScene.turnedLeaves(t.kind, stage: 0)
            let o = CityScene.turnedLeaves(t.kind, stage: 1)
            let r = CityScene.turnedLeaves(t.kind, stage: 2)
            let y0 = light.still(RGB(hex: y.0)), y1 = light.still(RGB(hex: y.1)), y2 = light.still(RGB(hex: y.2))
            let o0 = light.still(RGB(hex: o.0)), o1 = light.still(RGB(hex: o.1)), o2 = light.still(RGB(hex: o.2))
            let r0 = light.still(RGB(hex: r.0)), r1 = light.still(RGB(hex: r.1)), r2 = light.still(RGB(hex: r.2))
            let b0 = light.still(RGB(hex: cherry ? 0x8A4866 : 0x7E8A50))
            let b1 = light.still(RGB(hex: cherry ? 0xB05E86 : 0xA4B068))
            let b2 = light.still(RGB(hex: cherry ? 0xC8749C : 0xBCC47C))
            // A petal catching the light: bright, and never the same one for long.
            let glint = light.lit(RGB(hex: cherry ? 0xFFD6E6 : 0xF2F4CC))
            let bark = light.still(RGB(hex: 0x4A3222)), barkLit = light.still(RGB(hex: 0x6E4E36))
            let budCol = light.still(RGB(hex: 0x9CC050))
            let s32 = UInt32(truncatingIfNeeded: t.seed)
            let snowT = Float(snow.depth)
            for ly in 0..<t.h {
                let py = t.oy + ly
                let row = ly * t.w
                for lx in 0..<t.w {
                    let i = row + lx
                    let s = t.shade[i]
                    let wd = t.wood[i]
                    guard s != 0 || wd != 0 else { continue }
                    let px = t.ox + lx + (py < swayRow ? sway : 0)
                    if s != 0 {
                        let ord = Int(t.order[i]), tn = Int(t.turn[i])
                        if tn < blossomT, ord < 235 || cherry {
                            var col = s == 1 ? b0 : s == 2 ? b1 : b2
                            if s == 3, light.lamps < 0.5,
                               CityHash.unit(s32 &+ UInt32(truncatingIfNeeded: px &* 53 &+ py), twinkle) < 0.16 { col = glint }
                            c.plot(px, py, col)
                            continue
                        }
                        if ord < leafT {
                            let stage = turnT - tn
                            let col: RGB
                            if stage < 0 { col = s == 1 ? g0 : s == 2 ? g1 : g2 }
                            else if stage < 46 { col = s == 1 ? y0 : s == 2 ? y1 : y2 }
                            else if stage < 112 { col = s == 1 ? o0 : s == 2 ? o1 : o2 }
                            else { col = s == 1 ? r0 : s == 2 ? r1 : r2 }
                            c.plot(px, py, col)
                            continue
                        }
                        // A bud on the bare twig: one pixel of a cell.
                        if ord < budT, wd == 0, px & 1 == 0, py & 1 == 0, s != 1 { c.plot(px, py, budCol); continue }
                    }
                    if wd != 0 {
                        c.plot(px, py, wd == 2 ? barkLit : bark)
                        // Snow lying along the top of a bare bough.
                        if snowT > 0.1, ly > 0, t.wood[i - t.w] == 0, py < t.crownY + t.r,
                           CityHash.unit(s32 &+ UInt32(truncatingIfNeeded: px), UInt32(truncatingIfNeeded: py)) < snowT * 1.1,
                           px >= 0, px < W { c.plot(px, py - 1, snowAt(px, py - 1)) }
                    }
                }
            }
        }
    }
}
