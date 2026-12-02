import Foundation

// The planting: the great maple, the weeping cherry, the plum, the persimmon behind the wall, the
// cloud-pruned pine, the clipped azaleas, the camellia and the hydrangea. The wood and the evergreens are
// part of the backdrop; every leaf and flower is a CELL painted each frame from the year, so a crown
// opens, turns and thins leaf by leaf.

struct TGCell { var i: Int32; var shade: UInt8; var jit: UInt8; var order: UInt8 }

/// Gathers a crown's cells from overlapping ragged ellipses (later ones lie in front).
struct TGCrown {
    let W: Int, H: Int
    var mask: [UInt8]
    var minY = Int.max, maxY = Int.min

    init(W: Int, H: Int) { self.W = W; self.H = H; mask = [UInt8](repeating: 0, count: W * H) }

    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, seed: UInt64) {
        let rx = max(1.2, rx), ry = max(1.2, ry)
        for y in max(0, ifloor(cy - ry - 1))...min(H - 1, max(0, ifloor(cy + ry + 1))) {
            for x in max(0, ifloor(cx - rx - 1))...min(W - 1, max(0, ifloor(cx + rx + 1))) {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                let h = Double(tgHash(x, y, seed))
                let d = dx * dx + dy * dy
                if d + (h - 0.5) * 0.42 > 1 { continue }
                let l = -dx * 0.5 - dy * 0.8 + (h - 0.5) * 0.55
                var shade: UInt8 = l > 0.36 ? 2 : (l < -0.34 ? 0 : 1)
                if d > 0.7, dy > 0.25 { shade = 3 }
                mask[y * W + x] = shade + 1
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
    }

    func cells(seed: UInt64) -> [TGCell] {
        guard minY <= maxY else { return [] }
        var out: [TGCell] = []
        let span = Double(max(1, maxY - minY))
        for y in minY...maxY {
            for x in 0..<W where mask[y * W + x] != 0 {
                let order = Double(y - minY) / span * 200 + Double(tgHash(x, y, seed &+ 1)) * 55
                out.append(TGCell(i: Int32(y * W + x), shade: mask[y * W + x] - 1,
                                  jit: UInt8(tgHash(x, y, seed &+ 2) * 255), order: UInt8(clamp(order, 0, 255))))
            }
        }
        return out
    }
}

/// A leaf row: the ink for each shade (dark, mid, light, underside).
typealias TGRow = (UInt8, UInt8, UInt8, UInt8)

enum TGRows {
    static let green: TGRow = (TG.leaf0, TG.leaf1, TG.leaf2, TG.outline)
    static let fresh: TGRow = (TG.leaf1, TG.leaf2, TG.mapleFresh, TG.leaf0)
    static let gold: TGRow = (TG.orange, TG.gold, TG.goldLight, TG.rust)
    static let orange: TGRow = (TG.crimson1, TG.orange, TG.gold, TG.rust)
    static let crimson: TGRow = (TG.crimson0, TG.crimson1, TG.orange, TG.rust)
    static let bud: TGRow = (TG.bloom0, TG.bloom0, TG.bloom1, TG.bloom0)
    static let bloom: TGRow = (TG.bloom0, TG.bloom1, TG.bloom2, TG.bloom0)
    static let plum: TGRow = (TG.bloom1, TG.plum, TG.plum, TG.bloom0)
    // Each crown's rows, built once (no array is made while drawing).
    static let greenOnly: [TGRow] = [green]
    static let plumOnly: [TGRow] = [plum]
    static let persimmonRows: [TGRow] = [green, orange, crimson]
    static let cherryLeafRows: [TGRow] = [green, gold]
    static let cherryBloomRows: [TGRow] = [bud, bloom]
    static let mapleRows: [TGRow] = [green, fresh, gold, orange, crimson]
}

/// 0 before `a`, 1 after `b`, on a year that wraps.
@inline(__always) func tgRamp(_ yp: Double, _ a: Double, _ b: Double) -> Double { smoothstep(a, b, yp) }

final class TGPlants {
    let geo: TGGeo
    var maple: [TGCell] = []
    var cherry: [TGCell] = []
    var plum: [TGCell] = []
    var persimmon: [TGCell] = []
    var azalea: [TGCell] = []
    var mapleBox = (min: Vec2.zero, max: Vec2.zero)
    var cherryBox = (min: Vec2.zero, max: Vec2.zero)
    /// The persimmon's fruit and how many still hang; the camellia's flowers; the hydrangea's heads.
    var fruit: [Vec2] = []
    var fruitLeft = 0
    var camellias: [Vec2] = []
    var hydrangeas: [Vec2] = []
    private var rowFor = [UInt8](repeating: 0, count: 256)
    /// The weeping cherry's whips: where each hangs from, how far it falls, which side it is on.
    var strands: [(x: Double, top: Double, end: Double, side: Double)] = []
    /// A whip swings out as it falls and curls back in at its tip.
    static func whipX(_ x: Double, _ side: Double, _ t: Double, _ u: Double) -> Double { x + side * sin(t * 2.6) * 5 * u }

    static let mapleClumps: [(Double, Double, Double, Double)] = [
        (0.17, 0.145, 0.075, 0.040), (0.07, 0.19, 0.07, 0.04), (0.26, 0.20, 0.06, 0.036), (0.155, 0.235, 0.08, 0.04),
        (0.035, 0.27, 0.055, 0.036), (0.28, 0.275, 0.07, 0.036), (0.12, 0.31, 0.07, 0.036), (0.215, 0.335, 0.075, 0.036),
        (0.325, 0.35, 0.045, 0.03), (0.04, 0.36, 0.05, 0.033), (0.285, 0.405, 0.055, 0.03), (0.14, 0.395, 0.055, 0.03),
    ]
    static let pinePads: [(Double, Double, Double, Double)] = [
        (0.465, 0.405, 0.055, 0.032), (0.595, 0.372, 0.058, 0.034), (0.48, 0.305, 0.05, 0.03),
        (0.585, 0.272, 0.05, 0.028), (0.505, 0.222, 0.045, 0.027), (0.545, 0.172, 0.04, 0.027),
    ]
    static let mounds: [(Double, Double, Double, Double)] = [
        (0.215, 0.565, 0.042, 0.038), (0.33, 0.55, 0.03, 0.03), (0.62, 0.575, 0.04, 0.036),
        (0.675, 0.592, 0.028, 0.027), (0.432, 0.656, 0.026, 0.026),
    ]
    static let plumTips: [(Double, Double)] = [(0.355, 0.335), (0.40, 0.30), (0.425, 0.35), (0.38, 0.285), (0.345, 0.385)]
    static let persimmonClumps: [(Double, Double)] = [(0.605, 0.27), (0.665, 0.265), (0.635, 0.235), (0.60, 0.31), (0.67, 0.305)]
    static let camellia = (0.782, 0.655, 0.034, 0.07)
    static let hydrangea = (0.918, 0.716, 0.045, 0.052)
    static let pineTop = (0.538, 0.118)

    init(geo: TGGeo) {
        self.geo = geo
        let g = geo
        var rng = SplitMix64(seed: g.seed &+ 100)

        var c = TGCrown(W: g.W, H: g.H)
        for m in Self.mapleClumps { c.ellipse(g.x(m.0, .maple), g.y(m.1, .maple), g.w(m.2), g.h(m.3), seed: g.seed &+ 101) }
        maple = c.cells(seed: g.seed &+ 102)
        mapleBox = (Vec2(g.tall ? g.x(0, .maple) : 0, g.y(0.10, .maple)), Vec2(g.x(0.375, .maple), g.y(0.44, .maple)))

        c = TGCrown(W: g.W, H: g.H)
        c.ellipse(g.x(0.732, .cherry), g.y(0.20, .cherry), g.w(0.062), g.h(0.05), seed: g.seed &+ 103)
        for k in 0..<13 {
            let side = (Double(k) - 6) / 6
            let sx = g.x(0.732 + side * 0.068, .cherry), top = g.y(0.205 + abs(side) * 0.035, .cherry)
            let end = g.y(0.37 + rng.unit() * 0.13 - abs(side) * 0.03, .cherry)
            strands.append((sx, top, end, side))
            var y = top
            var n = 0.0
            while y < end {
                let t = (y - top) / max(1, end - top)
                c.ellipse(Self.whipX(sx, side, t, g.u) + sin(n * 1.3 + Double(k)) * 1.2 * g.u, y, (5.5 - 2.5 * t) * g.u, 4.2 * g.u, seed: g.seed &+ 104 &+ UInt64(k))
                y += 5 * g.u; n += 1
            }
        }
        cherry = c.cells(seed: g.seed &+ 105)
        cherryBox = (Vec2(g.x(0.65, .cherry), g.y(0.14, .cherry)), Vec2(g.x(0.815, .cherry), g.y(0.50, .cherry)))

        c = TGCrown(W: g.W, H: g.H)
        for t in Self.plumTips {
            let tip = g.p(t.0, t.1, .plum), fork = g.p(0.39, 0.378, .plum)
            for k in 0..<4 {
                let q = Vec2.lerp(fork, tip, 0.35 + Double(k) * 0.22)
                c.ellipse(q.x + rng.range(-2, 2) * g.u, q.y + rng.range(-2, 2) * g.u, 4.6 * g.u, 4 * g.u, seed: g.seed &+ 106)
            }
        }
        plum = c.cells(seed: g.seed &+ 107)

        c = TGCrown(W: g.W, H: g.H)
        for t in Self.persimmonClumps { c.ellipse(g.x(t.0, .persimmon), g.y(t.1, .persimmon), g.w(0.032), g.h(0.036), seed: g.seed &+ 108) }
        persimmon = c.cells(seed: g.seed &+ 109).filter { Int($0.i) / g.W < g.wallTop }
        for k in 0..<11 {
            let t = Self.persimmonClumps[k % Self.persimmonClumps.count]
            let q = Vec2(g.x(t.0, .persimmon) + g.w(rng.range(-0.026, 0.026)), min(Double(g.wallTop) - 3 * g.u, g.y(t.1, .persimmon) + g.h(rng.range(-0.02, 0.03))))
            fruit.append(q)
        }
        fruitLeft = fruit.count

        // The azaleas' flowers: scattered over each clipped dome.
        for (k, m) in g.mounds.enumerated() {
            let cx = m.x, by = m.y, rx = m.rx, ry = m.ry
            for y in ifloor(by - ry)...ifloor(by - 1) {
                for x in ifloor(cx - rx)...ifloor(cx + rx) where x >= 0 && y >= 0 && x < g.W && y < g.H {
                    let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - by) / ry
                    if dx * dx + dy * dy < 0.86, tgHash(x, y, g.seed &+ 110 &+ UInt64(k)) < 0.62 {
                        azalea.append(TGCell(i: Int32(y * g.W + x), shade: tgHash(x, y, g.seed &+ 111) < 0.4 ? 0 : 1,
                                             jit: UInt8(tgHash(x, y, g.seed &+ 112) * 255), order: 0))
                    }
                }
            }
        }
        let cm = g.camellia
        for _ in 0..<8 {
            camellias.append(Vec2(cm.x + rng.range(-0.75, 0.75) * cm.rx, cm.y - rng.range(0.15, 0.85) * cm.ry))
        }
        let hy = g.hydrangea
        for _ in 0..<7 {
            hydrangeas.append(Vec2(hy.x + rng.range(-0.8, 0.8) * hy.rx, hy.y - rng.range(0.2, 0.9) * hy.ry))
        }
    }

    // MARK: The wood (backdrop)

    private func bough(_ f: TGFrame, _ pts: [Vec2], _ w0: Double, _ w1: Double) {
        guard pts.count > 1 else { return }
        for k in 0..<(pts.count - 1) {
            let t = Double(k) / Double(pts.count - 1)
            f.stroke(pts[k], pts[k + 1], width: w0 + (w1 - w0) * t, fill: TG.bark1, edge: TG.bark0)
        }
    }

    func paintBehindWall(_ f: TGFrame, _ g: TGGeo) {
        let u = g.u
        bough(f, [g.p(0.635, 0.44, .persimmon), g.p(0.632, 0.36, .persimmon), g.p(0.636, 0.30, .persimmon)], 4 * u, 2.5 * u)
        for t in Self.persimmonClumps { f.stroke(g.p(0.636, 0.30, .persimmon), g.p(t.0, t.1, .persimmon), width: 1.4 * u, fill: TG.bark0, edge: TG.bark0) }
    }

    func paintWood(_ f: TGFrame, _ g: TGGeo) {
        let u = g.u
        // The plum: dark angular wood.
        bough(f, [g.p(0.385, 0.475, .plum), g.p(0.378, 0.42, .plum), g.p(0.39, 0.378, .plum)], 4 * u, 2.5 * u)
        for t in Self.plumTips {
            let mid = Vec2.lerp(g.p(0.39, 0.378, .plum), g.p(t.0, t.1, .plum), 0.5) + Vec2(0, -3 * u)
            f.stroke(g.p(0.39, 0.378, .plum), mid, width: 1.5 * u, fill: TG.bark0, edge: TG.bark0)
            f.stroke(mid, g.p(t.0, t.1, .plum), width: 1, fill: TG.bark0, edge: TG.bark0)
        }
        // The pine: a leaning trunk, a bough to each pad, the pads clipped into clouds.
        let trunk = [g.p(0.53, 0.52, .pine), g.p(0.515, 0.42, .pine), g.p(0.54, 0.33, .pine), g.p(0.52, 0.24, .pine), g.p(0.538, 0.16, .pine)]
        bough(f, trunk, 6.5 * u, 2.5 * u)
        for (k, p) in Self.pinePads.enumerated() {
            let at = trunk[min(trunk.count - 1, 1 + k * 3 / 5)]
            f.stroke(Vec2(at.x, g.y(p.1, .pine) + 2 * u), g.p(p.0, p.1, .pine), width: 2 * u, fill: TG.bark1, edge: TG.bark0)
        }
        for (k, p) in Self.pinePads.enumerated() {
            f.blob(g.x(p.0, .pine), g.y(p.1, .pine), g.w(p.2), g.h(p.3), dark: TG.pine0, mid: TG.pine1, light: TG.pine2, rim: TG.outline, seed: g.seed &+ 120 &+ UInt64(k), flatBase: true)
        }
        // The cherry: a trunk, and whips that arch out and weep.
        bough(f, [g.p(0.737, 0.545, .cherry), g.p(0.726, 0.43, .cherry), g.p(0.737, 0.31, .cherry), g.p(0.732, 0.22, .cherry)], 7 * u, 3 * u)
        for (k, st) in strands.enumerated() where k % 2 == 0 || abs(st.side) > 0.6 {
            let crown = g.p(0.732, 0.235, .cherry)
            var prev = crown
            for j in 1...6 {
                let t = Double(j) / 6
                let q = Vec2(crown.x + (st.x - crown.x) * t, crown.y + (st.top - crown.y) * t - sin(.pi * t) * 5 * u)
                f.line(prev, q, TG.bark0); prev = q
            }
            let n = max(2, Int((st.end - st.top) / (3 * u)))
            for j in 1...n {
                let t = Double(j) / Double(n)
                let q = Vec2(Self.whipX(st.x, st.side, t, u), st.top + (st.end - st.top) * t)
                f.line(prev, q, TG.bark0); prev = q
            }
        }
        // The maple: a great leaning trunk, a bough into every tier, twigs at the ends.
        let fork = g.p(0.122, 0.425, .maple)
        bough(f, [g.p(0.062, 0.652, .maple), g.p(0.078, 0.53, .maple), g.p(0.105, 0.46, .maple), fork], 10 * u, 6 * u)
        for (k, m) in Self.mapleClumps.enumerated() {
            let end = g.p(m.0, m.1 + 0.008, .maple)
            let mid = Vec2.lerp(fork, end, 0.5) + Vec2(0, (k % 2 == 0 ? -5 : 4) * u)
            f.stroke(fork, mid, width: 3.2 * u, fill: TG.bark1, edge: TG.bark0)
            f.stroke(mid, end, width: 1.8 * u, fill: TG.bark1, edge: TG.bark0)
            for t in 0..<5 {
                let a = -2.6 + Double(t) * 0.55 + Double(k) * 0.3
                f.line(end, end + Vec2(cos(a) * g.w(m.2) * 0.8, sin(a) * g.h(m.3) * 0.9 - 1), TG.bark0)
            }
        }
        // The clipped mounds, the camellia, the hydrangea.
        for (k, m) in g.mounds.enumerated() {
            f.blob(m.x, m.y, m.rx, m.ry, dark: TG.leaf0, mid: TG.leaf1, light: TG.leaf2, rim: TG.outline, seed: g.seed &+ 130 &+ UInt64(k), flatBase: true)
        }
        let cm = g.camellia
        f.blob(cm.x, cm.y, cm.rx, cm.ry, dark: TG.pine0, mid: TG.pine1, light: TG.pine2, rim: TG.outline, seed: g.seed &+ 140, flatBase: true)
        let hy = g.hydrangea
        f.blob(hy.x, hy.y, hy.rx, hy.ry, dark: TG.leaf0, mid: TG.leaf1, light: TG.leaf2, rim: TG.outline, seed: g.seed &+ 141, flatBase: true)
    }

    // MARK: The year in each crown

    /// How much of the maple is in leaf (0…1) and how far the cherry is in blossom.
    static func mapleLeaf(_ yp: Double) -> Double { tgRamp(yp, 0.07, 0.17) * (1 - tgRamp(yp, 0.655, 0.775)) }
    static func cherryBloom(_ yp: Double) -> Double {
        (0.12 * tgRamp(yp, 0.06, 0.10) + 0.88 * tgRamp(yp, 0.10, 0.135)) * (1 - tgRamp(yp, 0.175, 0.23))
    }
    static func cherryLeaf(_ yp: Double) -> Double { tgRamp(yp, 0.19, 0.25) * (1 - tgRamp(yp, 0.62, 0.70)) }
    static func plumBloom(_ yp: Double) -> Double { yp > 0.5 ? tgRamp(yp, 0.925, 0.965) : 1 - tgRamp(yp, 0.035, 0.075) }
    static func plumLeaf(_ yp: Double) -> Double { tgRamp(yp, 0.08, 0.14) * (1 - tgRamp(yp, 0.60, 0.67)) }
    static func persimmonLeaf(_ yp: Double) -> Double { tgRamp(yp, 0.11, 0.18) * (1 - tgRamp(yp, 0.61, 0.68)) }
    static func azaleaBloom(_ yp: Double) -> Double { tgRamp(yp, 0.15, 0.185) * (1 - tgRamp(yp, 0.24, 0.285)) }
    static func hydrangeaBloom(_ yp: Double) -> Double { tgRamp(yp, 0.235, 0.27) * (1 - tgRamp(yp, 0.37, 0.42)) }
    static func camelliaBloom(_ yp: Double) -> Double { yp > 0.5 ? tgRamp(yp, 0.77, 0.80) * (1 - tgRamp(yp, 0.975, 0.998)) : 0 }
    /// How far the maple has turned (0 green … 1 all crimson).
    static func mapleTurn(_ yp: Double) -> Double { tgRamp(yp, 0.50, 0.66) }

    /// Leaves of one tree: cells whose `jit` is under `amount` show, in the row their `order` earns.
    private func paint(_ f: TGFrame, _ cells: [TGCell], amount: Double, rows: [TGRow]) {
        guard amount > 0.004 else { return }
        let cut = UInt8(clamp(amount * 256, 0, 255))
        let full = amount >= 0.996
        let ink = f.ink
        cells.withUnsafeBufferPointer { buf in
            for c in buf where full || c.jit < cut {
                let r = rows[Int(rowFor[Int(c.order)])]
                let v: UInt8
                switch c.shade { case 0: v = r.0; case 1: v = r.1; case 2: v = r.2; default: v = r.3 }
                ink[Int(c.i)] = v
            }
        }
    }

    /// As `paint`, but the cells that show are the ones whose `jit` is OVER the cut (so leaves come in
    /// exactly where the blossom has gone).
    private func paintOver(_ f: TGFrame, _ cells: [TGCell], amount: Double, rows: [TGRow]) {
        guard amount > 0.004 else { return }
        let cut = UInt8(clamp((1 - amount) * 256, 0, 255))
        let ink = f.ink
        cells.withUnsafeBufferPointer { buf in
            for c in buf where c.jit >= cut {
                let r = rows[Int(rowFor[Int(c.order)])]
                let v: UInt8
                switch c.shade { case 0: v = r.0; case 1: v = r.1; case 2: v = r.2; default: v = r.3 }
                ink[Int(c.i)] = v
            }
        }
    }

    /// Sets which row each `order` (0 = the top of the crown) is in: `stage(o)` for o in 0…1.
    private func setRows(_ stage: (Double) -> Int) {
        for o in 0..<256 { rowFor[o] = UInt8(stage(Double(o) / 255)) }
    }

    /// Keeps the persimmon behind the wall and behind everything in the backdrop that stands before it.
    func clip(to garden: TGGarden) {
        persimmon = persimmon.filter { garden.kind[Int($0.i)] == TGKind.sky || garden.kind[Int($0.i)] == TGKind.hill }
    }

    func drawBehindWall(_ f: TGFrame, yp: Double, kind: UnsafeMutablePointer<UInt8>) {
        // The persimmon: green, then orange and red from the top, then bare with its fruit left hanging.
        setRows { o in
            let q = (yp - (0.54 + 0.04 * o)) / 0.05
            return q < 0 ? 0 : (q < 0.5 ? 1 : 2)
        }
        paint(f, persimmon, amount: Self.persimmonLeaf(yp), rows: TGRows.persimmonRows)
        let ripe = tgRamp(yp, 0.53, 0.57) * (1 - tgRamp(yp, 0.84, 0.88))
        if ripe > 0.05 {
            let r = max(1, Int((1.6 * geo.u).rounded()))
            for k in 0..<fruitLeft {
                let q = fruit[k]
                for dy in -r...r {
                    for dx in -r...r where dx * dx + dy * dy <= r * r + 1 {
                        let x = Int(q.x) + dx, y = Int(q.y) + dy
                        guard x >= 0, y >= 0, x < geo.W, y < geo.H, kind[y * geo.W + x] <= TGKind.hill else { continue }
                        f.plot(x, y, dx + dy < 0 ? TG.persimmon : TG.orange)
                    }
                }
                f.plot(Int(q.x), Int(q.y) - r - 1, TG.outline)
            }
        }
    }

    func draw(_ f: TGFrame, yp: Double) {
        let g = geo
        // The plum: blossom on bare wood at winter's end, small leaves after.
        setRows { _ in 0 }
        paintOver(f, plum, amount: Self.plumLeaf(yp) * 0.8, rows: TGRows.greenOnly)
        paint(f, plum, amount: Self.plumBloom(yp) * 0.75, rows: TGRows.plumOnly)

        // The cherry: buds, the pink cloud, then leaves where the petals were; yellow before they fall.
        let bloom = Self.cherryBloom(yp)
        setRows { o in yp > 0.5 && (yp - (0.56 + 0.04 * o)) > 0 ? 1 : 0 }
        paintOver(f, cherry, amount: Self.cherryLeaf(yp) * 0.9, rows: TGRows.cherryLeafRows)
        setRows { _ in bloom < 0.14 ? 0 : 1 }
        paint(f, cherry, amount: bloom, rows: TGRows.cherryBloomRows)

        // The maple: fresh leaves red at the tips, deep green, then turning from the top — gold, orange,
        // crimson — and letting go.
        let freshUntil = 0.2
        setRows { o in
            if yp < freshUntil { return yp < 0.15 + 0.05 * (1 - o) ? 1 : 0 }
            let q = (yp - (0.50 + 0.10 * o)) / 0.075
            return q < 0 ? 0 : (q < 0.33 ? 2 : (q < 0.66 ? 3 : 4))
        }
        paint(f, maple, amount: Self.mapleLeaf(yp), rows: TGRows.mapleRows)

        // The azaleas flare magenta.
        let az = Self.azaleaBloom(yp)
        if az > 0.01 {
            let cut = UInt8(clamp(az * 255, 0, 255))
            for c in azalea where c.jit < cut { f.ink[Int(c.i)] = c.shade == 0 ? TG.azalea0 : TG.azalea1 }
        }
        // The hydrangea's blue heads in the rainy season.
        let hb = Self.hydrangeaBloom(yp)
        if hb > 0.05 {
            let r = (1.2 + 2.6 * hb) * g.u
            for (k, q) in hydrangeas.enumerated() {
                f.disc(q.x + 0.5, q.y + 0.5, r + 0.8, TG.outline)
                f.disc(q.x, q.y, r, k % 3 == 0 ? TG.irisLight : TG.hydr0)
                f.plot(Int(q.x) - 1, Int(q.y) - 1, TG.hydr1)
                if r > 2 { f.plot(Int(q.x), Int(q.y) - 2, TG.hydr1); f.plot(Int(q.x) + 1, Int(q.y), TG.hydr1) }
            }
        }
        // The camellia, red in the snow.
        let cb = Self.camelliaBloom(yp)
        if cb > 0.05 {
            let n = Int((Double(camellias.count) * cb).rounded())
            let r = max(1.2, 1.9 * g.u)
            for q in camellias.prefix(n) {
                f.disc(q.x, q.y, r, TG.camellia)
                f.plot(Int(q.x), Int(q.y), TG.yellow)
            }
        }
    }

    /// A random leaf or petal cell of a crown that is showing, as a point (nil if the crown is bare).
    func point(in cells: [TGCell], _ rng: inout SplitMix64) -> Vec2? {
        guard !cells.isEmpty else { return nil }
        let c = cells[rng.int(0, cells.count - 1)]
        return Vec2(Double(Int(c.i) % geo.W), Double(Int(c.i) / geo.W))
    }
}
