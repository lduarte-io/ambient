import Foundation

// A visitor. Every few minutes a small bird comes to the tree: a white-eye while the tree is in blossom
// and leaf, a sparrow in autumn and winter. It is made of characters too — `(o>` perched, facing the way
// it looks; `v` and `^` in flight, a wingbeat each — flies in on a curve, settles on top of a pad (or on a
// bare branch), blinks, turns its head, hops along, and leaves when its time is up, when the shears come
// near, when a click lands by it, or when its perch is cut away. It has its own dice, so frightening it
// never changes the tree.

struct BonsaiBird {
    enum State { case away, arriving, perched, leaving }
    var state = State.away
    var x = 0.0, y = 0.0
    var from = Vec2.zero, to = Vec2.zero
    /// Progress along the flight (0…1) and how long the flight takes.
    var t = 0.0, flight = 3.0
    /// +1 faces right.
    var facing = 1.0
    /// Away: seconds to the next visit. Perched: seconds before it goes.
    var timer = 0.0
    var perchLimb = -1
    /// The leaf it stands on (an index into the scene's leaves), or -1 on bare wood (`perchNode`).
    var perchLeaf = -1
    var perchNode = 0
    var blink = 0.0, turn = 0.0, hop = 0.0
    var sparrow = false
    var rng: SplitMix64
}

extension Bonsai {
    func updateBird(_ dt: Double) {
        var b = bird
        defer { bird = b }
        switch b.state {
        case .away:
            b.timer -= dt
            guard b.timer <= 0 else { return }
            b.timer = b.rng.range(30, 70)
            guard let (limb, leaf, node, at) = choosePerch(&b.rng) else { return }
            b.perchLimb = limb
            b.perchLeaf = leaf
            b.perchNode = node
            b.sparrow = Bonsai.density(year) < 0.5 || year > 0.55
            let fromLeft = at.x > W * 0.5 ? b.rng.chance(0.25) : b.rng.chance(0.75)
            b.from = Vec2(fromLeft ? -12 : W + 12, H * b.rng.range(0.04, 0.3))
            b.to = at
            b.x = b.from.x
            b.y = b.from.y
            b.t = 0
            b.flight = b.rng.range(2.6, 4.2)
            b.facing = fromLeft ? 1 : -1
            b.state = .arriving
        case .arriving:
            guard let at = perchPoint(b) else { leave(&b); return }
            b.to = at
            b.t = min(1, b.t + dt / b.flight)
            let e = smoothstep(0, 1, b.t)
            // A curve that swoops below the straight line and pulls up onto the perch.
            let p = Vec2.lerp(b.from, b.to, e)
            b.x = p.x
            b.y = p.y + sin(b.t * .pi) * 26 * u
            if b.t >= 1 {
                b.state = .perched
                b.timer = b.rng.range(25, 70)
                b.blink = b.rng.range(1, 4)
                b.turn = b.rng.range(2, 6)
                b.hop = b.rng.range(5, 12)
            }
        case .perched:
            if b.perchLeaf >= 0, let top = crownTop(leafCellOf(b.perchLeaf).x), top != b.perchLeaf,
               leafCellOf(top).y < leafCellOf(b.perchLeaf).y {
                b.perchLeaf = top
                b.perchLimb = top / Bonsai.leavesPerPad
            }
            guard let at = perchPoint(b) else { leave(&b); return }
            b.x = at.x
            b.y = at.y
            b.timer -= dt
            b.blink -= dt
            if b.blink < -0.18 { b.blink = b.rng.range(1.5, 5) }
            b.turn -= dt
            if b.turn <= 0 {
                b.turn = b.rng.range(2, 7)
                b.facing = -b.facing
            }
            b.hop -= dt
            if b.hop <= 0 {
                b.hop = b.rng.range(5, 14)
                hopAlong(&b)
            }
            if let p = pointer, Vec2(b.x, b.y - 4).distance(to: p) < 42 * u { leave(&b) }
            if b.timer <= 0 { leave(&b) }
        case .leaving:
            b.t = min(1, b.t + dt / b.flight)
            let e = b.t * b.t
            let p = Vec2.lerp(b.from, b.to, e)
            b.x = p.x
            b.y = p.y - sin(b.t * .pi) * 10 * u
            if b.t >= 1 {
                b.state = .away
                b.timer = b.rng.range(60, 200)
            }
        }
    }

    /// Somewhere to stand: the top of a pad in leaf (the highest leaf in a column of it), or, when the
    /// tree is bare, a level stretch of branch.
    func choosePerch(_ r: inout SplitMix64) -> (limb: Int, leaf: Int, node: Int, at: Vec2)? {
        for _ in 0..<12 {
            let i = r.int(0, Bonsai.maxLimbs - 1)
            guard limbs[i].alive, !limbs[i].back, limbs[i].nodes.count >= 6 else { continue }
            let base = i * Bonsai.leavesPerPad
            if Bonsai.density(year) > 0.35, limbs[i].leafCount > 0 {
                let k = r.int(0, limbs[i].leafCount - 1)
                guard leaves[base + k].on else { continue }
                // The top of the whole crown in that column, whichever pad it belongs to.
                let column = padCell(i).x + Int(leaves[base + k].dx)
                guard let top = crownTop(column) else { continue }
                var probe = BonsaiBird(rng: r)
                probe.perchLimb = top / Bonsai.leavesPerPad
                probe.perchLeaf = top
                if let at = perchPoint(probe), at.y > H * 0.06 { return (probe.perchLimb, top, 0, at) }
            } else {
                // A bare branch: a node near the tip whose wood runs level.
                let n = limbs[i].nodes.count
                let j = r.int(n / 2, n - 2)
                let d = limbs[i].nodes[j + 1] - limbs[i].nodes[j]
                guard abs(d.y) < abs(d.x) * 0.6 else { continue }
                var probe = BonsaiBird(rng: r)
                probe.perchLimb = i
                probe.perchNode = j
                if let at = perchPoint(probe) { return (i, -1, j, at) }
            }
        }
        return nil
    }

    /// Where the bird's feet are now, if its perch is still there.
    func perchPoint(_ b: BonsaiBird) -> Vec2? {
        let i = b.perchLimb
        guard i >= 0, i < Bonsai.maxLimbs, limbs[i].alive else { return nil }
        if b.perchLeaf >= 0 {
            let k = b.perchLeaf - i * Bonsai.leavesPerPad
            guard k >= 0, k < limbs[i].leafCount, leaves[b.perchLeaf].on else { return nil }
            let c = padCell(i)
            let x = c.x + Int(leaves[b.perchLeaf].dx), y = c.y + Int(leaves[b.perchLeaf].dy)
            guard x >= 0, x < cols, y >= 0, y < rows else { return nil }
            return Vec2(Double(ox + x * Bonsai.cw + 3) + swayAt(x, y), Double(oy + y * Bonsai.ch))
        }
        guard b.perchNode < limbs[i].nodes.count else { return nil }
        let p = limbs[i].nodes[b.perchNode]
        let x = Int(((p.x - Double(ox)) / Double(Bonsai.cw)).rounded(.down)), y = Int(((p.y - Double(oy)) / Double(Bonsai.ch)).rounded(.down))
        return Vec2(p.x + (x >= 0 && x < cols && y >= 0 && y < rows ? swayAt(x, y) : 0), p.y - 2)
    }

    /// The highest leaf in leaf-cell column `x`, over every front pad: the crown's top there.
    func crownTop(_ x: Int) -> Int? {
        var best = -1, bestY = Int.max
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive && !limbs[i].back && limbs[i].leafCount > 0
            && limbs[i].nodes.count >= 3 {
            let c = padCell(i)
            let base = i * Bonsai.leavesPerPad
            for k in 0..<limbs[i].leafCount where leaves[base + k].on && c.x + Int(leaves[base + k].dx) == x {
                let y = c.y + Int(leaves[base + k].dy)
                if y < bestY { bestY = y; best = base + k }
            }
        }
        return best >= 0 ? best : nil
    }

    /// The cell a leaf shows in now.
    func leafCellOf(_ li: Int) -> (x: Int, y: Int) {
        let c = padCell(li / Bonsai.leavesPerPad)
        return (c.x + Int(leaves[li].dx), c.y + Int(leaves[li].dy))
    }

    /// A hop to the next column along the top of the crown, if it is about level.
    func hopAlong(_ b: inout BonsaiBird) {
        guard b.perchLeaf >= 0 else { return }
        let here = leafCellOf(b.perchLeaf)
        guard let next = crownTop(here.x + (b.facing > 0 ? 1 : -1)) else { return }
        if abs(leafCellOf(next).y - here.y) <= 1 {
            b.perchLeaf = next
            b.perchLimb = next / Bonsai.leavesPerPad
        }
    }

    func leave(_ b: inout BonsaiBird) {
        guard b.state == .arriving || b.state == .perched else { return }
        b.state = .leaving
        b.from = Vec2(b.x, b.y)
        let right = b.x < W * 0.5 ? b.rng.chance(0.3) : b.rng.chance(0.7)
        b.to = Vec2(right ? W + 16 : -16, H * b.rng.range(0.0, 0.2))
        b.facing = right ? 1 : -1
        b.t = 0
        b.flight = b.rng.range(1.8, 2.8)
    }

    /// A click near the bird sends it off.
    func startleBird(at p: Vec2) {
        guard bird.state == .perched || bird.state == .arriving, Vec2(bird.x, bird.y).distance(to: p) < 70 * u else { return }
        leave(&bird)
    }

    func drawBird(_ pen: BonsaiPen) {
        let b = bird
        guard b.state != .away else { return }
        let body = b.sparrow ? BonsaiPalette.sparrow : BonsaiPalette.whiteEye
        let x = Int(b.x.rounded()), y = Int(b.y.rounded())
        if b.state == .perched {
            // Standing on the perch: the glyphs' bottom row on the leaf or the wood.
            let gy = y - 7
            let eye: UInt8 = b.blink < 0 ? UInt8(ascii: "-") : UInt8(ascii: "o")
            if b.facing > 0 {
                pen.glyph(UInt8(ascii: "("), x - 8, gy, body[0])
                pen.glyph(eye, x - 2, gy, body[1])
                pen.glyph(UInt8(ascii: ">"), x + 4, gy, body[2])
            } else {
                pen.glyph(UInt8(ascii: "<"), x - 8, gy, body[2])
                pen.glyph(eye, x - 2, gy, body[1])
                pen.glyph(UInt8(ascii: ")"), x + 4, gy, body[0])
            }
        } else {
            let beat = Int(time * 7) & 1 == 0
            pen.glyph(beat ? UInt8(ascii: "v") : UInt8(ascii: "^"), x - 2, y - 4, body[0])
        }
    }
}
