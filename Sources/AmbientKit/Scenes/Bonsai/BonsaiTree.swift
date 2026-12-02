import Foundation

// The bonsai's wood: how it grows, thickens, is drawn onto the character grid, and is cut.
//
// Growth is a branching process. The trunk climbs a line with movement (an S of one bend or two that
// brings the apex back over the pot) and breaks its primary branches at planned heights, alternating
// sides, the lowest longest. Every branch is a turtle that steps `ds` pixels at a time along its own
// curve (out and up from where it breaks, levelling and drooping a little, its tip lifting toward the
// light), breaks side shoots behind its tip, and ends in a pad of leaves. The wood thickens by the pipe
// model — a node's radius grows with the square root of the foliage it carries — over a floor that gives
// the trunk a bonsai's years (heavy at the base, flaring into the soil, tapering hard) and the primaries
// a strong start; wood never shrinks, so a tree pruned and regrown many times keeps its heavy trunk.
// Every limb is rasterized onto the 6×8 grid: edges become / \ | _ ~ by the slope of the wood's own edge,
// cells deep inside it become code.

extension Bonsai {
    /// Nodes a second at full vigour, by depth.
    static let growSpeed: [Double] = [0.40, 0.36, 0.30, 0.26]
    /// The thinnest wood, by depth.
    static let minRadius: [Float] = [3.2, 1.6, 1.1, 0.8]
    /// The trunk's rise per node.
    static let dh = ds * 0.92

    // MARK: Planting

    func plantTrunk(curl: Double) {
        limbs[0].reset()
        limbs[0].alive = true
        limbs[0].depth = 0
        limbs[0].side = curl
        limbs[0].growing = true
        limbs[0].target = trunkNodes
        limbs[0].lineBase = rng.int(0, BonsaiSource.lines.count - 1)
        limbs[0].nodes.append(Vec2(baseX, trunkBaseY))
        limbs[0].rad.append(Bonsai.minRadius[0])
        trunkCurl = curl
        newTrunkLine(from: 0)
        limbs[0].nodes[0].x = trunkX(0)
        limbs[0].padRX = rng.range(34, 44) * u
        limbs[0].padRY = rng.range(13, 16) * u
        makePad(0)
        planPrimaries(above: 0)
    }

    /// The trunk's centre at height `h` above where it is planted.
    @inline(__always)
    func trunkX(_ h: Double) -> Double {
        let t = h / treeH
        let s = sin(2 * .pi * trunkF * t + trunkPhase) - sin(trunkPhase)
        return baseX + trunkOffX + trunkCurl * trunkA * s * (1 - 0.3 * t) + trunkLean * t * t
            + Noise.wander(t * 3, seed: trunkSeed) * 2.5 * u
    }

    /// A new line for the leader, continuing from node `m` (0 = a new tree).
    func newTrunkLine(from m: Int) {
        trunkA = W * rng.range(0.045, 0.08) * (m == 0 ? 1 : 0.55)
        trunkF = rng.range(0.7, 1.05)
        trunkPhase = rng.range(-0.2, 0.5)
        trunkSeed = rng.next()
        if m > 0 { trunkCurl = rng.chance(0.5) ? 1 : -1 }
        trunkOffX = 0
        trunkLean = 0
        // The apex comes back over toward the middle of the picture.
        let apexWant = W * (0.5 + rng.range(-0.05, 0.05))
        trunkLean = (apexWant - trunkX(treeH)) * rng.range(0.55, 0.9)
        if m > 0 {
            let h = Double(m) * Bonsai.dh
            trunkOffX = limbs[0].nodes[m].x - trunkX(h)
        }
    }

    /// Where the trunk will break its primaries, above node `m`: alternating sides from the outside of the
    /// first bend, now and then one to the back.
    func planPrimaries(above m: Int) {
        plan.removeAll(keepingCapacity: true)
        planNext = 0
        let top = Double(limbs[0].target)
        let lo = max(Double(m + 4), Double(trunkNodes) * 0.27), hi = top * 0.78
        guard hi > lo + 3 else { return }
        let n = m == 0 ? wantPrimaries : max(1, Int(((hi - lo) / (Double(trunkNodes) * 0.12)).rounded()))
        // The first branch on the outside of the curve it grows from.
        let h0 = lo * Bonsai.dh
        let straight = baseX + (trunkX(top * Bonsai.dh) - baseX) * h0 / (top * Bonsai.dh)
        let bulge = trunkX(h0) - straight
        var side = abs(bulge) > 3 ? (bulge > 0 ? 1.0 : -1.0) : (rng.chance(0.5) ? 1.0 : -1.0)
        for k in 0..<n {
            let f = n == 1 ? 0.5 : Double(k) / Double(n - 1)
            let node = Int(lo + (hi - lo) * pow(f, 0.85) + rng.range(-1.5, 1.5))
            let back = k > 0 && k < n - 1 && rng.chance(0.3)
            plan.append((node: max(m + 2, node), side: back ? (rng.chance(0.5) ? 1.0 : -1.0) : side, back: back))
            if !back { side = -side }
        }
    }

    func primaryCount() -> Int {
        var n = 0
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive && limbs[i].depth == 1 { n += 1 }
        return n
    }

    func aliveCount() -> Int {
        var n = 0
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive { n += 1 }
        return n
    }

    func freeSlot() -> Int? {
        for i in 1..<Bonsai.maxLimbs where !limbs[i].alive { return i }
        return nil
    }

    /// A new limb breaking from node `n` of limb `p`.
    @discardableResult
    func spawnLimb(parent p: Int, node n: Int, depth d: Int, side s: Double, back: Bool, up: Bool) -> Int {
        guard d <= 3, n >= 0, n < limbs[p].nodes.count, let i = freeSlot() else { return -1 }
        limbs[i].reset()
        limbs[i].alive = true
        limbs[i].parent = p
        limbs[i].parentNode = n
        limbs[i].depth = d
        limbs[i].side = s
        limbs[i].back = back
        limbs[i].nodes.append(limbs[p].nodes[n])
        limbs[i].rad.append(Bonsai.minRadius[d])
        limbs[i].lineBase = rng.int(0, BonsaiSource.stream.count - 1)
        limbs[i].growing = true
        limbs[i].carry = rng.unit()
        shape(i, up: up, from: 0)
        switch d {
        case 1: limbs[i].padRX = rng.range(30, 40) * u; limbs[i].padRY = rng.range(11, 14.5) * u
        case 2: limbs[i].padRX = rng.range(20, 28) * u; limbs[i].padRY = rng.range(9, 12) * u
        default: limbs[i].padRX = rng.range(13, 18) * u; limbs[i].padRY = rng.range(7, 9) * u
        }
        if back { limbs[i].padRX *= 0.85 }
        makePad(i)
        woodDirty = true
        return i
    }

    /// The limb's heading at node `n`, in its own frame (0 straight out on its side, negative up).
    func alpha(_ l: Int, at n: Int) -> Double {
        let c = limbs[l].nodes.count
        guard c >= 2 else { return l == 0 ? -.pi / 2 : limbs[l].a0 }
        let j = clamp(n, 1, c - 1)
        let d = limbs[l].nodes[j] - limbs[l].nodes[j - 1]
        return atan2(d.y, d.x * limbs[l].side)
    }

    /// Choose a limb's curve and length, from node `n0` on (0: a new limb; its stub's end: regrowth).
    func shape(_ i: Int, up: Bool, from n0: Int) {
        let d = limbs[i].depth, s = limbs[i].side
        let start = limbs[i].nodes[n0]
        let t = clamp((trunkBaseY - start.y) / treeH, 0, 1)
        var length: Double
        var a0: Double, a1: Double, a2: Double
        let p = limbs[i].parent
        switch d {
        case 1:
            length = (0.40 - 0.25 * t) * W * rng.range(0.8, 1.12)
            a0 = -(0.3 + 0.45 * t) * rng.range(0.85, 1.15)
            a1 = rng.range(-0.05, 0.26) * (1.25 - t)
            a2 = -rng.range(0.2, 0.55)
            if limbs[i].back {
                length *= rng.range(0.22, 0.32)
                a0 = -0.8; a1 = -0.45; a2 = -0.35
            }
        case 2:
            let ap = alpha(p, at: limbs[i].parentNode)
            let rest = Double(max(4, limbs[p].target - limbs[i].parentNode)) * Bonsai.ds
            length = clamp(rest * rng.range(0.4, 0.65), 15 * u, 80 * u)
            if up {
                a0 = ap - rng.range(0.35, 0.65)
                a1 = min(ap, 0.1) - rng.range(0.1, 0.3)
                a2 = -rng.range(0.25, 0.5)
            } else {
                a0 = ap + rng.range(0.3, 0.55)
                a1 = ap + rng.range(0, 0.2)
                a2 = -rng.range(0.05, 0.35)
                length *= 0.75
            }
        default:
            let ap = alpha(p, at: limbs[i].parentNode)
            length = rng.range(9, 22) * u
            a0 = ap + (up ? -1.0 : 1.0) * rng.range(0.5, 0.9)
            a1 = a0 * 0.5 - 0.2
            a2 = -rng.range(0.3, 0.7)
        }
        if n0 > 0 {
            // Regrowth carries on from the stub's own heading, then finds a new way.
            a0 = alpha(i, at: n0)
            length = d == 1 ? length * rng.range(0.45, 0.75) : length * rng.range(0.6, 1.0)
        }
        a0 = clamp(a0, -1.45, 0.6)
        a1 = clamp(a1, -1.35, 0.45)
        a2 = clamp(a2, -1.2, 0.3)
        // Keep the tip inside the picture.
        let room = s > 0 ? (W * 0.955 - start.x) : (start.x - W * 0.045)
        length = max(4 * Bonsai.ds, min(length, room * 1.2))
        limbs[i].a0 = a0
        limbs[i].a1 = a1
        limbs[i].a2 = a2
        limbs[i].wobble = d == 1 ? rng.range(0.08, 0.2) : rng.range(0.1, 0.26)
        limbs[i].wobbleSeed = rng.range(0, 1000)
        limbs[i].curveStart = n0
        limbs[i].curveLen = max(3, Int(length / Bonsai.ds))
        limbs[i].target = n0 + 1 + limbs[i].curveLen
        // Side shoots break behind the tip as it grows.
        let len = limbs[i].curveLen
        switch d {
        case 1:
            limbs[i].nextShoot = n0 + max(4, Int(Double(len) * rng.range(0.32, 0.42)))
            limbs[i].shootGap = max(4, Int(Double(len) * rng.range(0.16, 0.24)))
        case 2:
            limbs[i].nextShoot = len >= 8 ? n0 + max(3, Int(Double(len) * rng.range(0.4, 0.6))) : .max
            limbs[i].shootGap = max(3, Int(Double(len) * rng.range(0.3, 0.45)))
        default:
            limbs[i].nextShoot = .max
        }
        limbs[i].shootFlip = rng.chance(0.62) ? 1 : -1
    }

    // MARK: Growth

    func growTree(_ dt: Double, vigor: Double) {
        let count = aliveCount()
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive {
            if !limbs[i].growing {
                if limbs[i].regrowAt >= 0, time >= limbs[i].regrowAt, vigor > 0.25 { regrow(i) }
                continue
            }
            guard vigor > 0 else { continue }
            limbs[i].carry += dt * Bonsai.growSpeed[limbs[i].depth] * vigor
            while limbs[i].carry >= 1, limbs[i].growing {
                limbs[i].carry -= 1
                if i == 0 { addTrunkNode() } else { addBranchNode(i, crowded: count >= wantLimbs + 4) }
            }
        }
    }

    func addTrunkNode() {
        let n = limbs[0].nodes.count
        let h = Double(n) * Bonsai.dh
        limbs[0].nodes.append(Vec2(trunkX(h), trunkBaseY - h))
        limbs[0].rad.append(Bonsai.minRadius[0])
        if n + 1 >= limbs[0].target { limbs[0].growing = false }
        while planNext < plan.count, plan[planNext].node <= n {
            let b = plan[planNext]
            planNext += 1
            spawnLimb(parent: 0, node: b.node, depth: 1, side: b.side, back: b.back, up: true)
        }
        woodDirty = true
    }

    func addBranchNode(_ i: Int, crowded: Bool) {
        let n = limbs[i].nodes.count
        let last = limbs[i].nodes[n - 1]
        let t = clamp(Double(n - limbs[i].curveStart) / Double(limbs[i].curveLen), 0, 1)
        let a0 = limbs[i].a0, a1 = limbs[i].a1, a2 = limbs[i].a2
        var a = a0 * (1 - t) * (1 - t) + 2 * a1 * t * (1 - t) + a2 * t * t
        a += limbs[i].wobble * Noise.wander(Double(n) * 0.11 + limbs[i].wobbleSeed, seed: noiseSeed &+ 11)
        // Never down into the pot.
        let floorY = soilY - 16 * u
        if last.y > floorY - 12 { a = min(a, -0.15) }
        let q = Vec2(last.x + limbs[i].side * cos(a) * Bonsai.ds, last.y + sin(a) * Bonsai.ds)
        if q.x < W * 0.03 || q.x > W * 0.97 || q.y < H * 0.075 || q.y > floorY {
            limbs[i].growing = false
            limbs[i].target = n
            return
        }
        limbs[i].nodes.append(q)
        limbs[i].rad.append(Bonsai.minRadius[limbs[i].depth])
        if n + 1 >= limbs[i].target { limbs[i].growing = false }
        woodDirty = true
        if n + 1 >= limbs[i].nextShoot, n + 3 < limbs[i].target {
            limbs[i].nextShoot += limbs[i].shootGap
            if !crowded {
                let up = limbs[i].shootFlip > 0
                limbs[i].shootFlip = rng.chance(0.75) ? -limbs[i].shootFlip : limbs[i].shootFlip
                spawnLimb(parent: i, node: max(1, n - 1), depth: limbs[i].depth + 1, side: limbs[i].side,
                          back: limbs[i].back, up: up)
            }
        }
    }

    /// A cut limb grows again from its stub, another way.
    func regrow(_ i: Int) {
        limbs[i].regrowAt = -1
        limbs[i].scar = false
        limbs[i].growing = true
        limbs[i].carry = 0
        let m = limbs[i].nodes.count - 1
        if i == 0 {
            newTrunkLine(from: m)
            limbs[0].target = max(m + 10, Int(Double(trunkNodes) * rng.range(0.85, 1.02)))
            planPrimaries(above: m)
        } else {
            shape(i, up: true, from: m)
        }
    }

    /// Now and then a bud breaks where there is room: how the tree fills in after the shears.
    func bud() {
        guard seasonVigor > 0.3, aliveCount() < wantLimbs else { return }
        let trunkN = limbs[0].nodes.count
        if primaryCount() < wantPrimaries - 1, trunkN > Int(Double(trunkNodes) * 0.4) {
            // A gap on the trunk where a primary was lost.
            let lo = Int(Double(trunkNodes) * 0.27), hi = Int(Double(trunkN) * 0.84)
            guard hi > lo else { return }
            for _ in 0..<6 {
                let n = rng.int(lo, hi)
                var clear = true, left = 0, right = 0
                for k in 1..<Bonsai.maxLimbs where limbs[k].alive && limbs[k].depth == 1 {
                    if abs(limbs[k].parentNode - n) < 7 { clear = false }
                    if limbs[k].side < 0 { left += 1 } else { right += 1 }
                }
                if clear {
                    let side: Double = left == right ? (rng.chance(0.5) ? 1 : -1) : (left < right ? -1 : 1)
                    spawnLimb(parent: 0, node: n, depth: 1, side: side, back: false, up: true)
                    return
                }
            }
            return
        }
        for _ in 0..<6 {
            let p = rng.int(1, Bonsai.maxLimbs - 1)
            guard limbs[p].alive, limbs[p].depth == 1 || limbs[p].depth == 2 else { continue }
            let c = limbs[p].nodes.count
            guard c >= 8 else { continue }
            var kids = 0
            let n = rng.int(Int(Double(c) * 0.3), Int(Double(c) * 0.85))
            var clear = true
            for k in 1..<Bonsai.maxLimbs where limbs[k].alive && limbs[k].parent == p {
                kids += 1
                if abs(limbs[k].parentNode - n) < 4 { clear = false }
            }
            guard clear, kids < (limbs[p].depth == 1 ? 4 : 2) else { continue }
            spawnLimb(parent: p, node: n, depth: limbs[p].depth + 1, side: limbs[p].side, back: limbs[p].back,
                      up: rng.chance(0.65))
            return
        }
    }

    // MARK: The wood thickens

    /// The pipe model: each node's radius moves toward a size set by the foliage beyond it.
    func thicken(_ dt: Double) {
        let L = Bonsai.maxLimbs
        for i in 0..<L {
            mass[i] = limbs[i].alive
                ? limbs[i].padGrow * Double(limbs[i].leafCount) + Double(limbs[i].nodes.count) * 0.35 : 0
        }
        for d in stride(from: 3, through: 1, by: -1) {
            for i in 0..<L where limbs[i].alive && limbs[i].depth == d {
                let p = limbs[i].parent
                if p >= 0, limbs[p].alive { mass[p] += mass[i] }
            }
        }
        let k = 0.6
        let flareH = 22 * u
        let rate = approach(dt, 22)
        for i in 0..<L where limbs[i].alive {
            let n = limbs[i].nodes.count
            guard n > 0, n <= scratch.count else { continue }
            for j in 0..<n { scratch[j] = 0 }
            for c in 1..<L where limbs[c].alive && limbs[c].parent == i {
                scratch[min(limbs[c].parentNode, n - 1)] += mass[c]
            }
            let depth = limbs[i].depth
            var acc = limbs[i].padGrow * Double(limbs[i].leafCount)
            let rmin = Double(Bonsai.minRadius[depth])
            // A branch is never thicker where it joins than most of what it joins.
            var cap = depth == 0 ? 30 * u : 30 * u
            if depth > 0, limbs[i].parent >= 0 {
                let p = limbs[i].parent
                cap = Double(limbs[p].rad[min(limbs[i].parentNode, limbs[p].rad.count - 1)]) * 0.78
            }
            for j in stride(from: n - 1, through: 0, by: -1) {
                acc += scratch[j] + 0.35
                var r = rmin + k * acc.squareRoot() * (depth == 0 ? 1.0 : 0.82)
                if depth == 0 {
                    // A bonsai's trunk: years of thickening, heavy at the base and tapering hard.
                    let h = Double(j) * Bonsai.dh
                    let t = min(1, h / treeH)
                    r = max(r, 3.5 * u + 21 * u * pow(1 - t, 0.9))
                    // The flare into the roots, strongest where the trunk meets the soil.
                    let above = h - (trunkBaseY - soilY)
                    if above < flareH { r *= 1 + 0.85 * pow(1 - max(0, above) / flareH, 2) }
                } else {
                    if depth == 1 { r = max(r, 1.6 + 5.2 * u * pow(1 - Double(j) / Double(max(n, 24)), 1.3)) }
                    r = min(r, max(rmin, cap))
                }
                let cur = Double(limbs[i].rad[j])
                if r > cur { limbs[i].rad[j] = Float(cur + (r - cur) * rate) }
            }
        }
        woodDirty = true
    }

    // MARK: The wood on the grid

    /// Draw every limb onto the cell grid: which limb owns each cell (the thicker wins), and the glyph its
    /// edge wants — / \ | by the slope of the wood's edge there, ~ along a top and _ along an underside —
    /// or, inside wood a few cells thick, a cell of code.
    func rasterWood() {
        woodDirty = false
        for c in woodCells { cellLimb[Int(c)] = -1 }
        woodCells.removeAll(keepingCapacity: true)
        for d in 0...3 {
            for i in 0..<Bonsai.maxLimbs where limbs[i].alive && limbs[i].depth == d { rasterLimb(i) }
        }
        for r in 0..<rowAnchor.count { rowAnchor[r] = -1 }
        footL = -1
        footR = -1
        for c in woodCells {
            let ci = Int(c)
            let x = ci % cols, y = ci / cols
            if y == soilRow - 1, cellLimb[ci] == 0 {
                footL = footL < 0 ? x : min(footL, x)
                footR = max(footR, x)
            }
            guard x > 0, x < cols - 1, y > 0, y < rows - 1 else { continue }
            // A cell whose centre lies well inside its wood (whatever way the wood runs) is bark: code. Just
            // above the soil there is nothing below to ask, so the code runs on into the ground.
            let surrounded = cellLimb[ci - 1] >= 0 && cellLimb[ci + 1] >= 0 && cellLimb[ci - cols] >= 0
                && (y == soilRow - 1 || cellLimb[ci + cols] >= 0)
            if cellR[ci] >= 6.5, cellIn[ci] >= 4.2 || surrounded {
                cellShade[ci] = 0
                if cellLimb[ci] == 0, y < soilRow, rowAnchor[y] < 0 || Int(rowAnchor[y]) > x {
                    rowAnchor[y] = Int16(x)
                }
            }
        }
    }

    func rasterLimb(_ i: Int) {
        let n = limbs[i].nodes.count
        guard n >= 1 else { return }
        let cwD = Double(Bonsai.cw), chD = Double(Bonsai.ch)
        let oxD = Double(ox), oyD = Double(oy)
        let thinTwig = limbs[i].depth >= 2
        for j in 0..<max(1, n - 1) {
            let p0 = limbs[i].nodes[j], p1 = limbs[i].nodes[min(j + 1, n - 1)]
            let r0 = Double(limbs[i].rad[j]), r1 = Double(limbs[i].rad[min(j + 1, n - 1)])
            let d = p1 - p0
            let len2 = max(1e-9, d.dot(d))
            let len = len2.squareRoot()
            let dir = len > 1e-6 ? d * (1 / len) : Vec2(0, -1)
            let rm = max(r0, r1)
            let x0 = Int(((min(p0.x, p1.x) - rm - 3 - oxD) / cwD).rounded(.down))
            let x1 = Int(((max(p0.x, p1.x) + rm + 3 - oxD) / cwD).rounded(.down))
            let y0 = Int(((min(p0.y, p1.y) - rm - 4 - oyD) / chD).rounded(.down))
            let y1 = Int(((max(p0.y, p1.y) + rm + 4 - oyD) / chD).rounded(.down))
            let drds = len > 1e-6 ? (r1 - r0) / len : 0
            let ya = max(0, y0), yb = min(soilRow - 1, y1), xa = max(0, x0), xb = min(cols - 1, x1)
            guard ya <= yb, xa <= xb else { continue }
            for cy in ya...yb {
                for cx in xa...xb {
                    let c = Vec2(oxD + Double(cx) * cwD + 3, oyD + Double(cy) * chD + 4)
                    let t = clamp((c - p0).dot(d) / len2, 0, 1)
                    let q = p0 + d * t
                    let v = c - q
                    let r = r0 + (r1 - r0) * t
                    let off = v.length
                    let inside = off <= r + 0.5 || (abs(v.x) <= 3 && abs(v.y) <= 4)
                    guard inside else { continue }
                    let ci = cy * cols + cx
                    let existing = cellLimb[ci]
                    if existing >= 0 {
                        if Int(existing) == i || Float(r) <= cellR[ci] { continue }
                    } else {
                        woodCells.append(Int32(ci))
                    }
                    cellLimb[ci] = Int16(i)
                    cellNode[ci] = Int16(t < 0.5 ? j : min(j + 1, n - 1))
                    cellR[ci] = Float(r)
                    cellIn[ci] = Float(r - off)
                    // The edge's own slope: the centre line, leaned by the taper on this side.
                    let thin = r < 4.6 || off < 1.6
                    let nOut = thin ? Vec2.zero : v * (1 / off)
                    let e = thin ? dir : dir + nOut * drds
                    let h = bonsaiHash(ci, i)
                    // A thin level line picks the stroke at its own height in the cell, so it runs on.
                    cellGlyph[ci] = Bonsai.edgeGlyph(e, nOut, h, twig: thinTwig, lineY: thin ? q.y - (c.y - 4) : -1)
                    let shade: UInt8
                    if thin { shade = thinTwig ? 4 : 2 }
                    else if nOut.x < -0.35 || nOut.y < -0.6 { shade = 3 }
                    else if nOut.x > 0.35 || nOut.y > 0.6 { shade = 1 }
                    else { shade = 2 }
                    cellShade[ci] = shade
                }
            }
        }
    }

    static let slash = UInt8(ascii: "/"), backslash = UInt8(ascii: "\\"), bar = UInt8(ascii: "|")
    static let under = UInt8(ascii: "_"), tilde = UInt8(ascii: "~"), dash = UInt8(ascii: "-")

    /// The glyph for wood whose edge runs along `e` (y down), on the side `nOut` faces.
    static func edgeGlyph(_ e: Vec2, _ nOut: Vec2, _ h: UInt32, twig: Bool, lineY: Double) -> UInt8 {
        var ex = e.x, ey = e.y
        if ey > 0 { ex = -ex; ey = -ey }
        let ax = abs(ex), ay = -ey
        if ay < 0.45 * ax {
            if nOut.y < -0.6 { return tilde }
            if nOut.y > 0.3 || abs(nOut.x) > 0.5 { return under }
            if lineY >= 0 {
                if lineY < 2.6 { return tilde }
                if lineY < 5 { return dash }
                return under
            }
            return h % 5 == 0 ? tilde : under
        }
        let s = ex / max(1e-9, ay)
        if s > 0.42 { return slash }
        if s < -0.42 { return backslash }
        return bar
    }

    // MARK: The shears

    /// The lowest node the leader may be cut at: above its highest primary, and well up the trunk.
    func trunkCutFloor() -> Int {
        var top = 0
        for k in 1..<Bonsai.maxLimbs where limbs[k].alive && limbs[k].depth == 1 && limbs[k].parent == 0 {
            top = max(top, limbs[k].parentNode)
        }
        return max(top + 3, Int(Double(trunkNodes) * 0.6))
    }

    /// What a click at `p` would cut: the branch nearest the shears (a click in a pad takes the branch
    /// holding it), cut a little way back so a branch comes away, not a tip.
    func nearestCut(to p: Vec2) -> (limb: Int, node: Int)? {
        let reach = 26.0 * u
        var best = reach * reach, bl = -1, bn = 0
        let trunkFloor = trunkCutFloor()
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive {
            let n = limbs[i].nodes.count
            let first = i == 0 ? trunkFloor : 1
            guard n > first else { continue }
            for j in first..<n {
                let q = limbs[i].nodes[j]
                let dx = q.x - p.x, dy = q.y - p.y
                let d2 = dx * dx + dy * dy
                if d2 < best { best = d2; bl = i; bn = j }
            }
            if limbs[i].padGrow > 0.15, Bonsai.density(year) > 0.2 {
                let c = padCenter(i)
                let ex = (p.x - c.x) / max(1, limbs[i].padRX), ey = (p.y - c.y) / max(1, limbs[i].padRY)
                let e2 = ex * ex + ey * ey
                if e2 < 1 {
                    let d2 = e2 * reach * reach * 0.6
                    if d2 < best { best = d2; bl = i; bn = n - 1 }
                }
            }
        }
        guard bl >= 0 else { return nil }
        let n = limbs[bl].nodes.count
        if bl == 0 { return n - 4 > trunkFloor ? (0, max(trunkFloor, min(bn, n - 4))) : nil }
        var cut = min(bn, max(0, n - 7))
        if limbs[bl].depth >= 2, cut < 3 { cut = 0 }
        return (bl, cut)
    }

    /// Cut limb `i` at node `n`: everything beyond falls (the glyphs that drew it, its leaves, every limb
    /// that grew from the part cut off), and the stub waits to grow again. `n` 0 takes the whole limb.
    func prune(limb i: Int, node n0: Int) {
        guard i >= 0, i < Bonsai.maxLimbs, limbs[i].alive else { return }
        if woodDirty { rasterWood() }
        var n = n0
        if i == 0 { n = max(n, trunkCutFloor()) }
        guard n < limbs[i].nodes.count else { return }
        for k in 0..<Bonsai.maxLimbs { doomed[k] = false }
        if n == 0 { doomed[i] = true }
        for k in 1..<Bonsai.maxLimbs where limbs[k].alive && limbs[k].parent == i && limbs[k].parentNode >= n {
            doomed[k] = true
        }
        for _ in 0..<3 {
            for k in 1..<Bonsai.maxLimbs where limbs[k].alive && !doomed[k] && limbs[k].parent >= 0 && doomed[limbs[k].parent] {
                doomed[k] = true
            }
        }
        let cutAt = limbs[i].nodes[n]
        // The glyphs fall: every cell of wood beyond the cut, and every leaf on what is cut away.
        for c in woodCells {
            let ci = Int(c)
            let l = Int(cellLimb[ci])
            guard l >= 0, (l == i && Int(cellNode[ci]) >= n) || doomed[l] else { continue }
            let x = ci % cols, y = ci / cols
            let px = Double(ox + x * Bonsai.cw) + swayAt(x, y), py = Double(oy + y * Bonsai.ch)
            let (g, col) = woodLook(ci)
            guard g > 32 else { continue }
            let far = Float((Vec2(px, py) - cutAt).length)
            spawnMote(x: Float(px), y: Float(py), glyph: g, kind: .bark, color: col,
                      delay: Float(rng.range(0, 0.25)) + far * 0.003)
        }
        for k in 0..<Bonsai.maxLimbs where doomed[k] || (k == i) {
            shedPad(k, delayed: true)
        }
        for k in 0..<Bonsai.maxLimbs where doomed[k] { limbs[k].alive = false }
        if n > 0 {
            let drop = limbs[i].nodes.count - n
            limbs[i].nodes.removeLast(drop)
            limbs[i].rad.removeLast(drop)
            limbs[i].growing = false
            limbs[i].target = n
            limbs[i].nextShoot = .max
            limbs[i].scar = true
            limbs[i].regrowAt = time + rng.range(18, 50)
            if i == 0 { planNext = plan.count }
        }
        let g = glints.indices.min { glints[$0].age > glints[$1].age } ?? 0
        glints[g] = BonsaiGlint(x: cutAt.x, y: cutAt.y, age: 0)
        pruneCount += 1
        woodDirty = true
    }

    /// The shears' own choice: what has grown out furthest goes first; a hard pruning takes primaries
    /// back hard, and sometimes the leader.
    func autoPrune(hard: Bool, allowTrunk: Bool) {
        if allowTrunk {
            let floor = trunkCutFloor(), n = limbs[0].nodes.count
            if n > floor + 8 {
                prune(limb: 0, node: rng.int(floor, n - 5))
                return
            }
        }
        var total = 0.0
        for i in 1..<Bonsai.maxLimbs where limbs[i].alive && limbs[i].nodes.count >= 4 {
            total += pruneWeight(i, hard: hard)
        }
        guard total > 0 else { return }
        var r = rng.unit() * total
        for i in 1..<Bonsai.maxLimbs where limbs[i].alive && limbs[i].nodes.count >= 4 {
            r -= pruneWeight(i, hard: hard)
            if r < 0 {
                let n = limbs[i].nodes.count
                let f = hard ? (limbs[i].depth == 1 ? rng.range(0.3, 0.62) : rng.range(0.3, 0.7)) : rng.range(0.45, 0.85)
                var cut = Int(Double(n) * f)
                if limbs[i].depth == 3, rng.chance(0.5) { cut = 0 }
                prune(limb: i, node: max(limbs[i].depth == 1 ? 3 : 0, min(cut, n - 2)))
                return
            }
        }
    }

    func pruneWeight(_ i: Int, hard: Bool) -> Double {
        let n = Double(limbs[i].nodes.count)
        let byDepth: Double
        switch limbs[i].depth {
        case 1: byDepth = hard ? 2.2 : 0.35
        case 2: byDepth = hard ? 0.6 : 1.0
        default: byDepth = 0.7
        }
        return n * byDepth * (limbs[i].growing ? 0.5 : 1)
    }
}
