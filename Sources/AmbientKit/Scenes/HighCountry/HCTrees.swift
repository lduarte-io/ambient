import Foundation

// What stands on the land, painted once into the land's layers far to near: spruce on the foothills, the
// cabin, willows along the creek, the beaver lodge, the boulder, the aspen grove, the two near spruce,
// the great cottonwood, the split-rail fence. Leaves are a layer over the bare wood with a threshold
// each, so a crown fills and thins leaf by leaf; snow caps the boughs, the rails and the roof the same way.

extension HCLand {
    func buildThings() {
        let W = Double(geo.width), H = Double(geo.height), u = geo.unit
        // Spruce scattered up the foothills. (Tall: as many to a design pixel of the hills as the design has.)
        for _ in 0..<(geo.tall ? Int(46 * W / u / 576) : Int(46 * W / 576)) {
            let x = rng.range(0, W)
            let xi = clamp(Int(x), 0, geo.width - 1)
            let y = rng.range(Double(geo.hillTop[xi]) + 2 * u, Double(geo.meadowTop[xi]) + 1)
            spruce(at: Vec2(x, y), height: rng.range(6, 12) * u, near: false)
        }
        cabin()
        // Willows along the creek and round the far rim of the pond.
        // Willows along the creek, in thickets of two to four.
        for k in 0..<13 {
            let t0 = rng.range(0.05, 0.95)
            let side: Double = k & 1 == 0 ? -1 : 1
            for _ in 0..<rng.int(2, 4) {
                let t = clamp(t0 + rng.range(-0.035, 0.035), 0.02, 0.98)
                let x = geo.creekX(t) + side * (geo.creekHalf(t) * 1.4 + rng.range(1, 6) * u * (0.5 + t))
                let y = geo.meadowLine + t * (H - geo.meadowLine)
                if geo.inPond(x, y) { continue }
                willow(at: Vec2(x, y), size: (2.6 + 6 * t) * u * rng.range(0.75, 1.2))
            }
        }
        for k in 0..<9 {
            let a = Double.pi + Double(k) / 8 * Double.pi
            let p = geo.pondCenter + Vec2(cos(a) * geo.pondRX * 1.08, sin(a) * geo.pondRY * 1.25)
            willow(at: p, size: rng.range(3, 5.2) * u)
        }
        lodge()
        boulder()
        // The aspen grove on the left, far trees first. (Tall: the grove at the left of the far meadow, each
        // tree its design height for its depth, the crowns standing against the dark ridge as in the design.)
        var trees: [(Vec2, Double, Int)] = []
        for k in 0..<12 {
            if geo.tall {
                let x = W * rng.range(0.015, 0.31), y = geo.band(rng.range(0.06, 0.5))
                trees.append((Vec2(x, y), geo.rows * rng.range(0.27, 0.36) * (0.62 + 0.8 * geo.meadowDepth(y)), k % 4))
                continue
            }
            let x = W * rng.range(0.015, 0.29), y = H * rng.range(0.665, 0.81)
            trees.append((Vec2(x, y), H * rng.range(0.27, 0.36) * (0.62 + 0.8 * geo.meadowDepth(y)), k % 4))
        }
        trees.sort { $0.0.y < $1.0.y }
        for t in trees { aspen(at: t.0, height: t.1, group: t.2) }
        // The two near spruce at the right edge, behind the cottonwood.
        if geo.tall {
            spruce(at: Vec2(W * 0.965, geo.band(0.66)), height: geo.rows * 0.36, near: true)
            spruce(at: Vec2(W * 0.905, geo.band(0.58)), height: geo.rows * 0.25, near: true)
        } else {
            spruce(at: Vec2(W * 0.965, H * 0.80), height: H * 0.36, near: true)
            spruce(at: Vec2(W * 0.905, H * 0.775), height: H * 0.25, near: true)
        }
        cottonwood()
        fence()
    }

    private func spruce(at p: Vec2, height h: Double, near: Bool) {
        let u = geo.unit
        let tiers = near ? max(5, Int(h / (7 * u))) : 3
        let tierH = h / Double(tiers)
        for k in 0..<tiers {
            let top = p.y - h + Double(k) * tierH * 0.86
            let half = h * 0.24 * (Double(k + 1) / Double(tiers)) + (near ? 1.5 * u : 0.6)
            let rows = Int(tierH * 1.35) + 1
            if near { spruceTiers.append((p.x, top + tierH * 0.5, half)) }
            for r in 0..<rows {
                let f = Double(r) / Double(rows)
                let w = half * pow(f, 0.8) + 0.6
                let y = Int(top) + r
                for dx in Int(-w)...Int(w) {
                    let x = Int(p.x) + dx
                    let side = Double(dx) / max(1, w)
                    let hsh = hcHash(x, y, seed &+ 70)
                    var ink: UInt8 = side < -0.2 ? (hsh > 0.45 ? HInk.spruce2 : HInk.spruce1) : (hsh > 0.7 ? HInk.spruce1 : HInk.spruce0)
                    if f > 0.78 { ink = HInk.spruce0 }
                    if !near { ink = side < 0 ? HInk.spruce1 : HInk.spruce0 }
                    let cap = f < (near ? 0.42 : 0.5) && hsh > 0.25
                    put(x, y, ink, snowAt: cap ? UInt8(60 + hsh * 120) : 255, snowInk: side < 0.1 ? HInk.snow : HInk.snowShade)
                }
            }
        }
        if near {
            for r in 0..<Int(h * 0.08) + 2 { for dx in -1...Int(max(1, u)) { put(Int(p.x) + dx, Int(p.y) - r, HInk.bark) } }
        }
    }

    private func cabin() {
        let u = geo.unit
        let c = geo.cabin
        let w = max(7, Int(15 * u)), h = max(4, Int(6.5 * u))
        let x0 = Int(c.x) - w / 2, y0 = Int(c.y) - h
        for y in 0..<h { for x in 0..<w { put(x0 + x, y0 + y, y % max(2, Int(2 * u)) == 0 ? HInk.bark : HInk.cabin) } }
        let rh = max(3, Int(4.5 * u))
        for r in 0..<rh {
            let inset = (rh - 1 - r) * 2 / 3
            // (Capped: a roof 37 rows deep or more — a frame some 3,070 rows high — went past a byte and
            // trapped. Every roof that drew before is unchanged: its rows never passed 250.)
            for x in (-2 + inset)..<(w + 2 - inset) { put(x0 + x, y0 - rh + r, HInk.cabinRoof, snowAt: UInt8(min(250, 40 + r * 6)), snowInk: r < rh / 2 ? HInk.snow : HInk.snowShade) }
        }
        let ws = max(2, Int(2.4 * u))
        for y in 0..<ws { for x in 0..<ws { put(x0 + w * 3 / 5 + x, y0 + h / 4 + y, HInk.window) } }
        for y in 0..<max(3, h * 2 / 3) { for x in 0..<max(1, Int(1.6 * u)) { put(x0 + w / 5 + x, y0 + h - 1 - y, HInk.elkDark) } }
        for y in 0..<max(2, Int(3.5 * u)) { for x in 0..<max(1, Int(1.8 * u)) { put(x0 + w - 3 - x, y0 - rh - 1 - y + rh / 2, HInk.boulder) } }
    }

    /// Where the chimney's smoke begins.
    var chimneyTop: Vec2 {
        let u = geo.unit
        let w = max(7, Int(15 * u)), h = max(4, Int(6.5 * u)), rh = max(3, Int(4.5 * u))
        return Vec2(geo.cabin.x - Double(w) / 2 + Double(w - 3), geo.cabin.y - Double(h) - Double(rh) / 2 - max(2, 3.5 * u) - 1)
    }

    var windowSpot: Vec2 {
        let u = geo.unit
        let w = max(7, Int(15 * u)), h = max(4, Int(6.5 * u))
        return Vec2(geo.cabin.x - Double(w) / 2 + Double(w * 3 / 5) + 1, geo.cabin.y - Double(h) + Double(h / 4) + 1)
    }

    /// A willow clump: many thin stems from one root, bowing outward, a leafy mass over them in their
    /// season (the cottonwood's calendar); deep snow buries the lower stems, so in winter only the red
    /// twig tips stand above the drift.
    private func willow(at p: Vec2, size r: Double) {
        let n = max(5, Int(r * 2.4))
        let key = Int(p.x * 7 + p.y * 13)
        for k in 0..<n {
            let spread = (Double(k) / Double(n - 1) - 0.5) * 1.5 + (Double(hcHash(k, key, seed &+ 71)) - 0.5) * 0.3
            let len = r * (0.75 + 0.45 * Double(hcHash(k, key, seed &+ 87)))
            let steps = Int(len * 1.5) + 1
            for s in 0...steps {
                let f = Double(s) / Double(steps)
                let a = -Double.pi / 2 + spread * (0.55 + 0.45 * f)
                let x = Int(p.x + cos(a) * len * f), y = Int(p.y + sin(a) * len * f)
                put(x, y, f > 0.55 ? HInk.willow1 : HInk.willow0, snowAt: f < 0.72 ? UInt8(70 + f * 130) : 255)
                // The leaves: a loose mass round the upper stems.
                if f > 0.3, hcHash(x, y, seed &+ 88) < 0.8 {
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1)] where hcHash(x + dx, y + dy, seed &+ 89) < 0.7 {
                        let lit = dy < 0 || hcHash(x + dx, y + dy, seed &+ 90) > 0.6
                        leaf(x + dx, y + dy, lit ? HInk.leaf1 : HInk.leaf0, at: UInt8(20 + hcHash(x + dx, y + dy, seed &+ 91) * 200), group: 4)
                    }
                }
            }
        }
    }

    private func lodge() {
        let u = geo.unit
        let c = geo.pondCenter + Vec2(geo.pondRX * 0.5, -geo.pondRY * 0.25)
        let rx = 6.5 * u, ry = 3.4 * u
        for dy in Int(-ry)...0 {
            let w = rx * (1 - pow(Double(-dy) / ry, 2)).squareRoot()
            for dx in Int(-w)...Int(w) {
                let x = Int(c.x) + dx, y = Int(c.y) + dy
                let h = hcHash(x, y, seed &+ 72)
                put(x, y, h > 0.6 ? HInk.barkLight : (h > 0.2 ? HInk.bark : HInk.elkDark), snowAt: UInt8(70 + (-dy < Int(ry / 2) ? 100 : 0)))
            }
        }
    }

    private func boulder() {
        let u = geo.unit
        let c = geo.rock
        let rx = 10 * u, ry = 5.5 * u
        for dy in Int(-ry)...Int(ry * 0.35) {
            let f = Double(dy) / ry
            let w = rx * (1 - f * f).squareRoot() * (dy > 0 ? 0.96 : 1)
            for dx in Int(-w)...Int(w) {
                let x = Int(c.x) + dx, y = Int(c.y) + dy
                let lit = Double(dx) / rx * 0.7 + f * 1.1 < -0.25 + Double(hcHash(x / 2, y / 2, seed &+ 73)) * 0.3
                put(x, y, lit ? HInk.boulderLight : (f > 0.1 ? HInk.rockDark : HInk.boulder), snowAt: f < -0.55 ? 90 : 255)
            }
        }
    }

    private func aspen(at p: Vec2, height h: Double, group: Int) {
        let u = geo.unit
        let tw = max(1.2, h * 0.026)
        let lean = rng.range(-0.06, 0.06) * h, curve = rng.range(-2, 2) * u
        func trunkX(_ f: Double) -> Double { p.x + lean * f + curve * sin(f * 3.1) }
        let rows = Int(h * 0.93)
        for r in 0..<rows {
            let f = Double(r) / h
            let w = tw * (1 - 0.55 * f)
            let y = Int(p.y) - r
            let cx = trunkX(f)
            for dx in Int(-w)...Int(w) {
                let x = Int(cx) + dx
                let scar = hcHash(Int(p.x), r / max(1, Int(1.5 * u)), seed &+ 74) > 0.86 && hcHash(x / 2, r, seed &+ 75) > 0.3
                put(x, y, scar ? HInk.aspenMark : (dx == Int(w) && w >= 1.5 ? HInk.boulderLight : HInk.aspenTrunk))
            }
            // Twigs, up and out.
            if f > 0.42, r % max(3, Int(5 * u)) == 0 {
                let side: Double = (r / max(3, Int(5 * u))) & 1 == 0 ? -1 : 1
                let len = h * 0.11 * (1.15 - f) * (0.7 + 0.6 * Double(hcHash(r, Int(p.x), seed &+ 76)))
                for s in 0...Int(len) {
                    put(Int(cx + side * Double(s) * 0.8), y - Int(Double(s) * 0.75), HInk.aspenTrunk, snowAt: s % 3 == 0 ? 170 : 255)
                }
            }
        }
        // The crown: an airy column of small round leaves.
        let cy = p.y - h * 0.68, rx = h * 0.22, ry = h * 0.34
        let dark = HInk.aspen0 + UInt8(2 * group)
        for k in 0..<13 {
            let a = rng.range(0, 6.28), d = rng.unit().squareRoot()
            let f = 0.70 - sin(a) * d * 0.34
            let c = Vec2(trunkX(f) + cos(a) * rx * d * 0.75, cy + sin(a) * ry * d * 0.8)
            let r = h * rng.range(0.10, 0.15) * (k == 0 ? 1.3 : 1)
            for dy in Int(-r)...Int(r) {
                for dx in Int(-r)...Int(r) {
                    let q = Double(dx * dx + dy * dy) / (r * r)
                    let x = Int(c.x) + dx, y = Int(c.y) + dy
                    let hsh = hcHash(x, y, seed &+ 77)
                    // The bare crown under the leaves: a haze of fine twigs, grey-lavender in winter.
                    if q < 0.8, hcHash(x, y, seed &+ 92) < 0.2 { put(x, y, dark) }
                    guard q < 0.75 + 0.3 * Double(hsh), hcHash(x, y, seed &+ 78) < 0.86 else { continue }
                    let lit = Double(dx) * -0.5 + Double(dy) * -0.8 + (Double(hsh) - 0.5) * r * 1.5 > -r * 0.12
                    leaf(x, y, dark + (lit ? 1 : 0), at: UInt8(8 + hcHash(x, y, seed &+ 79) * 236), group: UInt8(group))
                    if hsh < 0.05 { crownSpots.append((Int32(x), Int32(y), UInt8(group))) }
                }
            }
        }
    }

    private func cottonwood() {
        let u = geo.unit
        let b = geo.treeBase, h = geo.treeHeight
        let W = geo.width, H = geo.height
        var wood = [Bool](repeating: false, count: W * H)
        var clumps: [(Vec2, Double)] = []
        func stamp(_ c: Vec2, _ r: Double, trunk: Bool) {
            let ri = Int(r + 0.5)
            for dy in -ri...ri {
                for dx in -ri...ri where Double(dx * dx + dy * dy) <= r * r + 0.6 {
                    let x = Int(c.x) + dx, y = Int(c.y) + dy
                    guard x >= 0, y >= 0, x < W, y < H else { continue }
                    var ink: UInt8 = Double(dx) < -r * 0.25 ? HInk.barkLight : HInk.bark
                    if trunk, hcHash(x, y / max(2, Int(5 * u)), seed &+ 80) < 0.24 { ink = HInk.elkDark }
                    put(x, y, ink)
                    wood[y * W + x] = true
                }
            }
        }
        func limb(_ p: Vec2, _ angle: Double, _ length: Double, _ width: Double, _ depth: Int) {
            var q = p
            let steps = max(2, Int(length))
            let bend = rng.range(-0.35, 0.35)
            for s in 0...steps {
                let f = Double(s) / Double(steps)
                let a = angle + bend * f
                q = q + Vec2(sin(a), -cos(a)) * (length / Double(steps))
                stamp(q, max(0.5, width * (1 - 0.45 * f) / 2), trunk: false)
            }
            if depth <= 2 { perches.append(q) }
            if depth == 0 || length < 9 * u {
                clumps.append((q, rng.range(0.085, 0.125) * h))
                return
            }
            if depth <= 2 { clumps.append((Vec2.lerp(p, q, 0.6) + Vec2(0, -3 * u), rng.range(0.07, 0.1) * h)) }
            let kids = depth >= 3 ? 3 : 2
            for k in 0..<kids {
                let spread = (Double(k) / Double(kids - 1) - 0.5) * rng.range(1.0, 1.5)
                limb(q, (angle + bend) * 0.75 + spread + rng.range(-0.15, 0.15), length * rng.range(0.62, 0.78), width * 0.6, depth - 1)
            }
        }
        // The trunk, flared at the root, up to the fork.
        let forkH = h * 0.33
        let lean = -0.05
        var top = b
        for r in 0...Int(forkH) {
            let f = Double(r) / forkH
            top = Vec2(b.x + lean * Double(r) + sin(f * 2.4) * 1.5 * u, b.y - Double(r))
            stamp(top, (h * 0.045) * (1 + 0.9 * pow(1 - f, 4)) * (1 - 0.2 * f), trunk: true)
        }
        for (a, l) in [(-1.05, 0.30), (-0.42, 0.36), (0.22, 0.38), (0.9, 0.31)] {
            limb(top, a + rng.range(-0.1, 0.1), h * l, h * 0.05, 3)
        }
        // Snow lies along the tops of the big boughs.
        for y in 1..<H {
            for x in 1..<(W - 1) where wood[y * W + x] && !wood[(y - 1) * W + x] && wood[y * W + x - 1] && wood[y * W + x + 1] {
                let hsh = hcHash(x, y, seed &+ 81)
                put(x, y, base[y * W + x], snowAt: UInt8(50 + hsh * 110))
                if u > 0.8, y + 1 < H, wood[(y + 1) * W + x] { put(x, y + 1, base[(y + 1) * W + x], snowAt: UInt8(110 + hsh * 100), snowInk: HInk.snowShade) }
            }
        }
        // The crown.
        var lo = Vec2(.infinity, .infinity), hi = Vec2(-.infinity, -.infinity)
        for (c, r) in clumps {
            lo = Vec2(min(lo.x, c.x - r), min(lo.y, c.y - r)); hi = Vec2(max(hi.x, c.x + r), max(hi.y, c.y + r))
            for dy in Int(-r)...Int(r) {
                for dx in Int(-r)...Int(r) {
                    let q = Double(dx * dx + dy * dy) / (r * r)
                    let x = Int(c.x) + dx, y = Int(c.y) + dy
                    let hsh = hcHash(x, y, seed &+ 82)
                    guard q < 0.7 + 0.35 * Double(hcHash(x / 2, y / 2, seed &+ 83)), hcHash(x, y, seed &+ 84) < 0.88 else { continue }
                    let l = (Double(dx) * -0.55 + Double(dy) * -0.85) / r + (Double(hsh) - 0.5) * 1.1
                    leaf(x, y, l > 0.3 ? HInk.leaf2 : (l > -0.35 ? HInk.leaf1 : HInk.leaf0), at: UInt8(8 + hcHash(x, y, seed &+ 85) * 236), group: 4)
                    if hsh < 0.035 { crownSpots.append((Int32(x), Int32(y), 4)) }
                }
            }
        }
        crownMin = lo; crownMax = hi
    }

    private func fence() {
        let u = geo.unit
        let W = Double(geo.width)
        let gap = 31 * u
        var x = rng.range(4, 20) * u
        let postH = 10.5 * u, pw = max(1, Int(2.2 * u))
        var last: Vec2?
        while x < W + gap {
            let y = geo.fenceY(x)
            let top = Vec2(x, y - postH)
            if let l = last {
                // Two split rails, each a little crooked.
                for (k, f) in [0.22, 0.62].enumerated() {
                    let a = Vec2(l.x, l.y + postH * f + (k == 0 ? 0.6 : -0.4) * u), b = Vec2(top.x, top.y + postH * f + (k == 0 ? -0.5 : 0.7) * u)
                    let steps = Int(gap * 1.2)
                    for s in 0...steps {
                        let t = Double(s) / Double(steps)
                        let p = Vec2.lerp(a, b, t)
                        let px = Int(p.x), py = Int(p.y + sin(t * 3.1) * 0.8 * u)
                        put(px, py, HInk.fenceLight, snowAt: UInt8(70 + hcHash(px, k, seed &+ 86) * 90))
                        put(px, py + 1, HInk.fence)
                        if u > 1.2 { put(px, py + 2, HInk.fence) }
                    }
                }
            }
            for r in 0..<Int(postH + 2 * u) {
                for dx in 0..<pw { put(Int(x) + dx, Int(y) + Int(2 * u) - r, dx == 0 ? HInk.fenceLight : HInk.fence, snowAt: r >= Int(postH + 2 * u) - 1 ? 60 : 255) }
            }
            fencePosts.append(top)
            last = top
            x += gap * rng.range(0.92, 1.08)
        }
    }
}
