import Foundation

// What the wind brings: a leaf that flutters down now and then and lies on the sand (the rake combs
// around it; a later gust carries it off), and the grains a gust or the rake's head sends skittering.

extension SandGarden {
    struct FallenLeaf {
        enum State { case falling, resting, leaving }
        /// Where it lies, or will land.
        var position: Vec2
        var angle: Double
        let length: Double
        var state = State.falling
        /// 1 high above, 0 on the sand.
        var altitude = 1.0
        let sway: Double
        var spin: Double
        var velocity = Vec2.zero
        var age = 0.0
        let life: Double
        /// Seconds of twitching left after a gust.
        var stirred = 0.0
    }

    /// A grain in the air: a bright pixel with a short life.
    struct Speck {
        var position = Vec2.zero
        var velocity = Vec2.zero
        var life = 0.0
    }

    func spawnSpeck(at p: Vec2, velocity: Vec2, life: Double) {
        specks[speckCursor] = Speck(position: p, velocity: velocity, life: life)
        speckCursor = (speckCursor + 1) % specks.count
    }

    /// A place for a leaf: on open sand, clear of the stones and their rings.
    func leafSpot() -> Vec2 {
        var p = Vec2(bounds.x * 0.5, bounds.y * 0.5)
        for _ in 0..<40 {
            p = Vec2(rng.range(0.1, 0.9) * bounds.x, rng.range(0.12, 0.88) * bounds.y)
            let clear = stones.allSatisfy { $0.center.distance(to: p) > $0.shape.maxRadius + collar + Double($0.rings + 2) * period }
            if clear, leaves.allSatisfy({ $0.position.distance(to: p) > 40 * unit }) { break }
        }
        return p
    }

    func makeLeaf(resting: Bool) -> FallenLeaf {
        var l = FallenLeaf(position: leafSpot(), angle: rng.range(0, 2 * .pi), length: rng.range(40, 46) * unit,
                           sway: rng.range(0, 2 * .pi), spin: rng.range(-1.4, 1.4), life: rng.range(420, 900))
        if resting { l.state = .resting; l.altitude = 0 }
        return l
    }

    /// Where a leaf is drawn: a falling one swings in on the wind toward where it will lie.
    func shown(_ l: FallenLeaf) -> Vec2 {
        guard l.state == .falling else { return l.position }
        let a = l.altitude
        return l.position - wind * (46 * unit * a * a) + wind.perpendicular * (sin(time * 2.1 + l.sway) * 9 * unit * a)
    }

    func updateLitter(_ dt: Double) {
        nextLeaf -= dt
        if nextLeaf <= 0 {
            // A leaf comes while the sand is being smoothed, or just before: so the rake finds it there.
            if leaves.count < 2, stage == .smoothing || (stage == .rest && restLeft < 45) {
                leaves.append(makeLeaf(resting: false))
                nextLeaf = rng.range(260, 560)
            } else {
                nextLeaf = 4
            }
        }

        nextGust -= dt
        if nextGust <= 0 {
            nextGust = rng.range(40, 100)
            gustLeft = rng.range(1.5, 3)
            wind = Vec2.angle(prevailing + rng.range(-0.5, 0.5))
            for i in leaves.indices where leaves[i].state == .resting {
                if leaves[i].age > leaves[i].life {
                    leaves[i].state = .leaving
                    leaves[i].velocity = wind * (20 * unit)
                    leaves[i].spin = rng.range(-5, 5)
                } else {
                    // A nudge: turned and pushed a pixel or three downwind.
                    leaves[i].stirred = rng.range(0.4, 0.9)
                    leaves[i].spin = rng.range(-0.9, 0.9)
                    leaves[i].velocity = wind * (rng.range(2, 5) * unit)
                }
            }
        }
        if gustLeft > 0 {
            gustLeft -= dt
            if rng.chance(dt * 10) {
                let p = Vec2(rng.range(0, bounds.x), rng.range(0, bounds.y))
                spawnSpeck(at: p, velocity: (wind + Vec2.angle(rng.range(0, 2 * .pi)) * 0.12) * (rng.range(60, 120) * unit),
                           life: rng.range(0.4, 1.2))
            }
        }

        for i in leaves.indices {
            var l = leaves[i]
            l.age += dt
            switch l.state {
            case .falling:
                l.altitude -= dt / 4.5
                l.angle += l.spin * dt * (0.4 + l.altitude)
                if l.altitude <= 0 {
                    l.altitude = 0
                    l.state = .resting
                    for _ in 0..<4 {
                        spawnSpeck(at: l.position, velocity: Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(6, 12) * unit), life: 0.35)
                    }
                }
            case .resting:
                if l.stirred > 0 {
                    l.stirred -= dt
                    l.angle += l.spin * dt
                    let m = l.length * 0.5
                    l.position.x = clamp(l.position.x + l.velocity.x * dt, m, bounds.x - m)
                    l.position.y = clamp(l.position.y + l.velocity.y * dt, m, bounds.y - m)
                }
            case .leaving:
                l.velocity += wind * (70 * unit * dt)
                l.position += l.velocity * dt
                l.angle += l.spin * dt
                l.altitude = 0.12 + 0.1 * sin(l.age * 9)
            }
            leaves[i] = l
        }
        leaves.removeAll { l in
            l.state == .leaving && (l.position.x < -20 || l.position.y < -20 || l.position.x > bounds.x + 20 || l.position.y > bounds.y + 20)
        }

        for i in specks.indices where specks[i].life > 0 {
            specks[i].life -= dt
            specks[i].position += specks[i].velocity * dt
        }
    }

    func draw(_ l: FallenLeaf, into canvas: Canvas) {
        let p = shown(l)
        let scale = 1 + 0.5 * l.altitude
        if l.altitude > 0.02 {
            leafShape(at: p - shading.toward * (15 * unit * l.altitude), angle: l.angle, length: l.length * scale, shadow: true, into: canvas)
        }
        leafShape(at: p, angle: l.angle, length: l.length * scale, shadow: false, into: canvas)
    }

    /// A maple leaf's five lobes: their directions (radians from the middle lobe), lengths and
    /// half-widths at their widest, as fractions of the leaf's radius.
    static let lobes: [(dir: Double, length: Double, width: Double)] = (0..<5).map { k in
        let off = Double(k - 2)
        return (off * 1.12, 1 - 0.1 * off * off, 0.36 - 0.035 * abs(off))
    }

    /// Each lobe's direction as its cosine and sine, worked out once (`leafMargin` used to work them out
    /// for every pixel it was asked about).
    static let lobeTurn: [(c: Double, s: Double)] = lobes.map { (cos($0.dir), sin($0.dir)) }

    /// How far inside a maple leaf of radius `r` a point is (`along` the middle lobe, `across` it), in
    /// pixels to the nearest edge (negative outside), and which lobe it is on (-1: the palm).
    @inline(__always)
    static func leafMargin(_ along: Double, _ across: Double, _ r: Double) -> (margin: Double, lobe: Int, b: Double) {
        let rr = (along * along + across * across).squareRoot()
        var best = 0.36 * r - rr, lobe = -1, bOut = 0.0
        let lobes = SandGarden.lobes, turn = SandGarden.lobeTurn
        for k in 0..<lobes.count {
            let l = lobes[k]
            let ca = turn[k].c, sa = turn[k].s
            let a = along * ca + across * sa, b = -along * sa + across * ca
            let len = l.length * r
            guard a > 0, a < len else { continue }
            // Lanceolate: widest a little way out, tapering to a point.
            let u = a / len
            let widest = l.width * r * min(1, 0.6 + 1.4 * u)
            // The taper, `pow(1 - u, 0.75)`, is never more than 1, so the lobe is never wider here than
            // `widest`: where even that could not beat the best so far, the lobe cannot, and the taper
            // is not worked out.
            guard min(widest - abs(b), (len - a) * 0.6) > best else { continue }
            let hw = widest * pow(1 - u, 0.75)
            let m = min(hw - abs(b), (len - a) * 0.6)
            if m > best { best = m; lobe = k; bOut = b }
        }
        return (best, lobe, bOut)
    }

    /// A maple leaf lying flat: five pointed lobes on a stem. Its outline is a whole bright line where
    /// it faces the moon and a dim one elsewhere, so the bright edge travels round as the moon does; the
    /// blade is a fine even grey (a stipple a few times the bare sand's), with brighter veins running
    /// out to the tips; a pixel of dark rings it, so it reads against the comb at a glance. Lit against
    /// the sand's own slowly cycling threshold, so no pixel of it stays lit for long (a leaf may lie
    /// for many minutes); nothing bright sits at its still middle, and every gust nudges and turns it
    /// a little. `shadow` draws only its silhouette.
    func leafShape(at center: Vec2, angle: Double, length: Double, shadow: Bool, into canvas: Canvas) {
        let r = length / 2
        let ext = min(Int(r * 1.15) + 3, (LeafTile.side - 3) / 2)
        let c = cos(angle), s = sin(angle)
        let cx = ifloor(center.x), cy = ifloor(center.y)
        let px = canvas.pixels, w = canvas.width, h = canvas.height
        let shading = self.shading
        let lx = Double(shading.lx), ly = Double(shading.ly)
        let flat = max(0.3, (lx * lx + ly * ly).squareRoot())
        // Pass 1: inside or out, for the box and a pixel round it.
        let side = 2 * ext + 3, tile = leafTile
        for ty in 0..<side {
            let dy = Double(cy - ext - 1 + ty) + 0.5 - center.y
            for tx in 0..<side {
                let dx = Double(cx - ext - 1 + tx) + 0.5 - center.x
                let along = dx * c + dy * s, across = -dx * s + dy * c
                let (m, lobe, b) = SandGarden.leafMargin(along, across, r)
                let k = ty * LeafTile.side + tx
                tile.inside[k] = m > 0
                tile.near[k] = m > -1.3
                tile.vein[k] = lobe >= 0 && abs(b) < 0.5 && along * along + across * across > 0.09 * r * r
                tile.stem[k] = along < -0.2 * r && along > -0.75 * r && abs(across) < 0.6
            }
        }
        // Pass 2: paint.
        for ty in 1..<(side - 1) {
            let y = cy - ext - 1 + ty
            guard y >= 0, y < h else { continue }
            for tx in 1..<(side - 1) {
                let x = cx - ext - 1 + tx
                guard x >= 0, x < w else { continue }
                let k = ty * LeafTile.side + tx, i = y * w + x
                if shadow {
                    if tile.inside[k] || tile.stem[k], sand.still(x + 9, y + 3) < 0.8 { px[i] = 0 }
                    continue
                }
                let t = sand.threshold(x, y, shading.grain) / sand.light(x, y, shading)
                if tile.inside[k] {
                    let edge = !tile.inside[k - 1] || !tile.inside[k + 1] || !tile.inside[k - LeafTile.side] || !tile.inside[k + LeafTile.side]
                    if edge {
                        // The outline, bright where its outward side faces the moon.
                        let dx = Double(x) + 0.5 - center.x, dy = Double(y) + 0.5 - center.y
                        let face = ((dx * lx + dy * ly) / max(1e-6, (dx * dx + dy * dy).squareRoot())) / flat
                        px[i] = face > 0.05 || t < 0.5 ? 1 : 0
                    } else {
                        px[i] = t < (tile.vein[k] ? 0.62 : 0.3) ? 1 : 0
                    }
                } else if tile.stem[k] {
                    px[i] = t < 0.7 ? 1 : 0
                } else if tile.near[k] {
                    px[i] = 0
                }
            }
        }
    }

    /// Scratch for drawing a leaf, made once: big enough for the largest leaf, falling and near.
    final class LeafTile {
        static let side = 104
        let inside = LeafTile.flags(), near = LeafTile.flags(), vein = LeafTile.flags(), stem = LeafTile.flags()

        static func flags() -> UnsafeMutablePointer<Bool> {
            let p = UnsafeMutablePointer<Bool>.allocate(capacity: side * side)
            p.initialize(repeating: false, count: side * side)
            return p
        }

        deinit { for p in [inside, near, vein, stem] { p.deallocate() } }
    }

    func drawSpecks(into canvas: Canvas) {
        for sp in specks where sp.life > 0 {
            canvas.plot(sp.position, 1)
            if sp.velocity.length > 40 * unit { canvas.plot(sp.position - sp.velocity * 0.035, 1) }
        }
    }
}
