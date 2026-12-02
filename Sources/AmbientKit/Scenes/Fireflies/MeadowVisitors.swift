import Foundation

// Visitors at the treeline, every few minutes: a doe (sometimes with her fawn) walking along the far
// edge of the meadow, grazing, lifting her head to look about and flick her ears; or a fox trotting
// across, sitting a moment, nose down, now and then a pounce into the grass after something it hears.
// A clap startles them: the deer bound off with their white tails up; the fox freezes, then dashes.
//
// They are drawn from parts (a body, haunch and chest, a neck that lowers to graze, a head, ears, legs on
// a walking cycle, a tail), into a small mask at their depth's scale, then stamped into the frame dark
// against the far meadow with a rim of sky-light along the top, behind any grass that stands nearer.

final class MeadowVisitor {
    enum Kind { case deer, fawn, fox }
    enum Act { case walk, graze, look, trot, sit, sniff, pounce, freeze, bolt }

    let kind: Kind
    var x: Double
    let d: Double
    /// +1 walking right, -1 left.
    let dir: Double
    var act: Act
    var actLeft: Double
    var gait = 0.0
    /// 0 head up … 1 down to the grass.
    var head = 0.0
    var tailUp = 0.0
    var earFlick = 0.0
    var hop = 0.0
    var hopAge = -1.0
    var glance = false
    /// The deer it follows (a fawn's mother), as an index into the visit.
    var follows: Int?

    init(kind: Kind, x: Double, d: Double, dir: Double, act: Act, actLeft: Double) {
        self.kind = kind; self.x = x; self.d = d; self.dir = dir; self.act = act; self.actLeft = actLeft
    }
}

final class MeadowVisitors {
    let geo: MeadowGeometry
    var rng: SplitMix64
    var visit: [MeadowVisitor] = []
    var nextVisit: Double
    /// Every crossing so far (the tests count them).
    private(set) var visits = 0
    // The mask a visitor is drawn into before it is stamped: 0 empty, 1 coat, 2 fox red, 3 pale, 4 eye.
    static let maskW = 112, maskH = 80
    private var mask = [UInt8](repeating: 0, count: maskW * maskH)

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        nextVisit = rng.range(70, 200)
    }

    var present: Bool { !visit.isEmpty }

    func begin(_ kind: MeadowVisitor.Kind? = nil) {
        let dir = rng.chance(0.5) ? 1.0 : -1.0
        let W = Double(geo.width)
        let k = kind ?? (rng.chance(0.58) ? .deer : .fox)
        visits += 1
        if k == .fox {
            let d = rng.range(0.09, 0.15)
            visit = [MeadowVisitor(kind: .fox, x: dir > 0 ? -20 * geo.unit : W + 20 * geo.unit, d: d, dir: dir,
                                   act: .trot, actLeft: rng.range(3, 6))]
        } else {
            let d = rng.range(0.07, 0.12)
            let doe = MeadowVisitor(kind: .deer, x: dir > 0 ? -24 * geo.unit : W + 24 * geo.unit, d: d, dir: dir,
                                    act: .walk, actLeft: rng.range(4, 9))
            visit = [doe]
            if rng.chance(0.4) {
                let fawn = MeadowVisitor(kind: .fawn, x: doe.x - dir * 40 * geo.scale(d), d: d + 0.012, dir: dir,
                                         act: .walk, actLeft: 1)
                fawn.follows = 0
                visit.append(fawn)
            }
        }
    }

    /// A clap: they freeze, heads up (the deer's tails flash white), then bolt.
    func startle() {
        for v in visit where v.act != .bolt && v.act != .freeze {
            v.act = .freeze
            v.actLeft = v.kind == .fox ? rng.range(0.5, 0.9) : rng.range(0.35, 0.7)
            v.glance = false
            v.hop = 0
            v.hopAge = -1
            if v.kind != .fox { v.tailUp = 1 }
        }
    }

    func update(dt: Double, night: Double) {
        if visit.isEmpty {
            nextVisit -= dt
            if nextVisit <= 0 { begin() }
            return
        }
        let W = Double(geo.width)
        for (i, v) in visit.enumerated() { step(v, i, dt: dt, night: night) }
        let gone = visit.allSatisfy { v in
            let m = 30 * geo.unit
            return v.dir > 0 ? v.x > W + m : v.x < -m
        }
        if gone {
            visit.removeAll()
            nextVisit = rng.range(170, 420)
        }
    }

    private func step(_ v: MeadowVisitor, _ i: Int, dt: Double, night: Double) {
        let k = geo.scale(v.d)
        v.actLeft -= dt
        v.earFlick = max(0, v.earFlick - dt * 4)
        var speed = 0.0, gaitRate = 0.0, headTo = 0.0
        switch v.act {
        case .walk:
            speed = 17; gaitRate = 1.5
            if v.actLeft <= 0 {
                let r = rng.unit()
                if v.kind == .fawn { v.act = .walk; v.actLeft = 1 }
                else if r < 0.55 { v.act = .graze; v.actLeft = rng.range(5, 13) }
                else { v.act = .look; v.actLeft = rng.range(2, 5); v.glance = rng.chance(0.3) }
            }
        case .graze:
            headTo = 1; speed = 2.5; gaitRate = 0.35
            if rng.chance(dt / 3) { v.earFlick = 1 }
            if v.actLeft <= 0 {
                v.act = rng.chance(0.5) ? .look : .walk
                v.actLeft = v.act == .look ? rng.range(2, 4.5) : rng.range(4, 9)
                v.glance = v.act == .look && rng.chance(0.3)
            }
        case .look:
            if rng.chance(dt / 1.2) { v.earFlick = 1 }
            if v.actLeft <= 0 { v.act = .walk; v.actLeft = rng.range(4, 9); v.glance = false }
        case .trot:
            speed = 42; gaitRate = 3.2
            if v.actLeft <= 0 {
                let r = rng.unit()
                if r < 0.3 { v.act = .sit; v.actLeft = rng.range(3, 7) }
                else if r < 0.65 { v.act = .sniff; v.actLeft = rng.range(2, 4) }
                else if r < 0.82 { v.act = .pounce; v.actLeft = 0.9; v.hopAge = 0 }
                else { v.act = .trot; v.actLeft = rng.range(3, 6) }
            }
        case .sit:
            if rng.chance(dt / 2) { v.earFlick = 1 }
            if v.actLeft <= 0 { v.act = .trot; v.actLeft = rng.range(3, 6) }
        case .sniff:
            headTo = 0.8; speed = 7; gaitRate = 1
            if v.actLeft <= 0 { v.act = .trot; v.actLeft = rng.range(3, 6) }
        case .pounce:
            // A leap up and over onto whatever rustled, nose first.
            speed = 26
            v.hopAge += dt
            let p = clamp(v.hopAge / 0.9, 0, 1)
            v.hop = sin(.pi * p) * 15
            headTo = p > 0.45 ? 1 : 0
            if v.actLeft <= 0 { v.hop = 0; v.act = .sniff; v.actLeft = rng.range(1.5, 3) }
        case .freeze:
            if v.actLeft <= 0 { v.act = .bolt; v.actLeft = 1e9 }
        case .bolt:
            speed = v.kind == .fox ? 120 : 95; gaitRate = v.kind == .fox ? 5 : 2.4
            v.tailUp = v.kind == .fox ? 0 : 1
            if v.kind != .fox { v.hop = abs(sin(.pi * v.gait)) * 9 }
        }
        // A fawn keeps near its mother: it hurries when it falls behind, waits when it gets close.
        if v.kind == .fawn, let m = v.follows, visit.indices.contains(m), v.act != .bolt, v.act != .freeze {
            let mother = visit[m]
            let gap = (mother.x - v.x) * v.dir / k
            if mother.act == .bolt || mother.act == .freeze { v.act = mother.act; v.actLeft = mother.actLeft + 0.2 }
            else if gap > 30 { speed = gap > 60 ? 34 : 19; gaitRate = gap > 60 ? 2.6 : 1.6; headTo = 0 }
            else { speed = 0; gaitRate = 0; headTo = mother.head > 0.5 ? 1 : 0 }
        }
        v.head += (headTo - v.head) * approach(dt, 0.45)
        if v.act != .bolt { v.tailUp = max(0, v.tailUp - dt * 0.3) }
        v.x += v.dir * speed * k * dt
        v.gait += gaitRate * dt
    }

    // MARK: Draw

    func draw(into f: MeadowFrame, time t: Double, night: Double) {
        for v in visit.reversed() { draw(v, into: f, time: t, night: night) }
    }

    private func draw(_ v: MeadowVisitor, into f: MeadowFrame, time t: Double, night: Double) {
        let W = Self.maskW, H = Self.maskH
        for i in mask.indices { mask[i] = 0 }
        let k = geo.scale(v.d) * 1.32 * (v.kind == .fawn ? 0.7 : 1)
        // Mask coordinates: the visitor's feet at (W/2, H - 4); x forward.
        let ox = Double(W / 2), oy = Double(H - 4)
        let dir = v.dir
        func P(_ x: Double, _ y: Double) -> (Double, Double) { (ox + dir * x * k, oy + (y - v.hop) * k) }
        func disc(_ x: Double, _ y: Double, _ r: Double, _ c: UInt8) {
            let (cx, cy) = P(x, y)
            let rr = max(0.5, r * k)
            let ya = max(0, Int(cy - rr)), yb = min(H - 1, Int(cy + rr))
            let xa = max(0, Int(cx - rr)), xb = min(W - 1, Int(cx + rr))
            guard ya <= yb, xa <= xb else { return }
            for y in ya...yb {
                let dy = Double(y) + 0.5 - cy
                for x in xa...xb {
                    let dx = Double(x) + 0.5 - cx
                    if dx * dx + dy * dy <= rr * rr + 0.25 { mask[y * W + x] = c }
                }
            }
        }
        func limb(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double, _ r: Double, _ c: UInt8) {
            let (x0, y0) = P(ax, ay), (x1, y1) = P(bx, by)
            let n = max(1, Int(max(abs(x1 - x0), abs(y1 - y0)) * 2))
            let rr = r * k
            for s in 0...n {
                let q = Double(s) / Double(n)
                let cx = x0 + (x1 - x0) * q, cy = y0 + (y1 - y0) * q
                if rr < 0.75 {
                    let x = Int(cx), y = Int(cy)
                    if x >= 0, x < W, y >= 0, y < H { mask[y * W + x] = c }
                } else {
                    let ya = max(0, Int(cy - rr)), yb = min(H - 1, Int(cy + rr))
                    let xa = max(0, Int(cx - rr)), xb = min(W - 1, Int(cx + rr))
                    guard ya <= yb, xa <= xb else { continue }
                    for y in ya...yb { for x in xa...xb {
                        let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                        if dx * dx + dy * dy <= rr * rr + 0.2 { mask[y * W + x] = c }
                    } }
                }
            }
        }

        switch v.kind {
        case .deer, .fawn:
            let coat: UInt8 = 1
            let g = v.gait * 2 * .pi
            let bolting = v.act == .bolt
            // Legs: a walking cycle, or gathered and flung out in a bound.
            for (hx, off) in [(9.0, 0.0), (7.0, Double.pi), (-8.0, Double.pi * 0.5), (-10.0, Double.pi * 1.5)] {
                let swing = bolting ? (sin(g) > 0 ? 7.0 : -6.0) * (hx > 0 ? 1 : -1) : 4 * sin(g + off)
                let lift = bolting ? 3.0 : max(0, -cos(g + off)) * 2
                limb(hx, -17, hx + swing, -lift, 1.25, coat)
            }
            // Body: haunch, barrel, chest.
            limb(-8, -24, 8, -24.5, 6.6, coat)
            disc(-9.5, -25, 7.2, coat)
            disc(9, -24.5, 6.8, coat)
            // Neck and head: up and alert, or down in the grass.
            let hd = v.head
            let hx = 17 + 4 * hd, hy = -42 + 32 * hd
            limb(10, -28, hx, hy, 3.6, coat)
            disc(hx, hy, 4.2, coat)
            limb(hx, hy, hx + 6, hy + 2.5 + hd * 2, 2.2, coat)
            // Ears: back from the crown; a flick swings one.
            let ef = v.earFlick > 0.5 ? 2.5 : 0
            limb(hx - 1, hy - 3, hx - 5 - ef, hy - 9 + ef, 1.3, coat)
            limb(hx + 0.5, hy - 3.2, hx - 1.5, hy - 9.5, 1.3, coat)
            // The tail: down, or up and white in alarm.
            if v.tailUp > 0.3 {
                limb(-16, -29, -18.5, -35, 2.0, 3)
            } else {
                limb(-16, -28, -17.5, -22, 1.6, coat)
            }
            if v.kind == .fawn {
                // Dappled back.
                disc(-4, -27.5, 0.9, 3); disc(3, -27.8, 0.9, 3)
            }
            if v.glance, night > 0.25, v.act == .look, (Int(t * 3) % 7) != 0 {
                disc(hx + 1.5, hy - 0.5, 0.6, 4)
            }
        case .fox:
            let red: UInt8 = 2, dark: UInt8 = 1, pale: UInt8 = 3
            let g = v.gait * 2 * .pi
            let sitting = v.act == .sit
            if sitting {
                // Sitting: haunch on the ground, chest up, tail wrapped round the feet.
                disc(-3, -6, 5, red)
                limb(-2, -8, 4, -15, 3.3, red)
                limb(4, -14, 4.5, -1, 1.0, dark)
                limb(6, -14, 6.5, -1, 1.0, dark)
                limb(-7, -3, 6, -1.5, 2.2, red)
                disc(7.5, -1.6, 2, pale)
                let hx = 6.0, hy = -19.5
                disc(hx, hy, 3.4, red)
                limb(hx, hy + 0.5, hx + 5.5, hy + 1.5, 1.4, red)
                limb(hx - 1.5, hy - 2.5, hx - 2.5, hy - 7.5, 1.1, dark)
                limb(hx + 1, hy - 2.5, hx + 0.8, hy - 7.5, 1.1, dark)
                disc(hx + 2, hy + 3, 1.6, pale)
            } else {
                let moving = v.act == .trot || v.act == .sniff || v.act == .bolt || v.act == .pounce
                for (lx, off) in [(6.0, 0.0), (4.5, Double.pi), (-6.0, Double.pi), (-7.5, 0.0)] {
                    let swing = moving ? 3.5 * sin(g + off) : 0
                    let air = v.hop > 2 ? (lx > 0 ? 3.0 : -3.0) : 0
                    limb(lx, -7, lx + swing + air, 0, 1.2, dark)
                }
                limb(-7, -10.5, 6, -11, 4.2, red)
                disc(-7.5, -11, 4.4, red)
                disc(6.5, -11.3, 4.1, red)
                let hd = v.head
                let hx = 12 + 2 * hd, hy = -17 + 10 * hd
                limb(8, -12, hx, hy, 3.0, red)
                disc(hx, hy, 3.9, red)
                limb(hx, hy + 0.5, hx + 6, hy + 2 + hd * 1.5, 1.7, red)
                disc(hx + 1.5, hy + 3, 1.8, pale)
                let ef = v.earFlick > 0.5 ? 1.5 : 0
                limb(hx - 1.5, hy - 3, hx - 3 - ef, hy - 8.5, 1.4, dark)
                limb(hx + 1, hy - 3, hx + 0.8, hy - 8.5, 1.4, dark)
                // The brush: long, low, swaying, a pale tip.
                let sway = sin(v.gait * 2 * .pi * 0.5) * 1.5
                limb(-10, -11, -16, -9 + sway, 3.2, red)
                limb(-16, -9 + sway, -21.5, -7 + sway, 3.0, red)
                disc(-23, -6.5 + sway, 2.5, pale)
            }
        }

        // Stamp: dark against the far meadow, a rim of sky-light along the top, behind nearer grass.
        let zv = MeadowFrame.zBlade(v.d)
        let gx = Int((v.x - ox).rounded(.down)), gy = Int((geo.groundY(v.d) - oy).rounded(.down))
        for y in 0..<H {
            for x in 0..<W {
                let c = mask[y * W + x]
                guard c != 0 else { continue }
                let above = y > 0 ? mask[(y - 1) * W + x] : 0
                let ink: UInt8
                switch c {
                case 2: ink = above == 0 ? MeadowInk.coatRim : MeadowInk.fox
                case 3: ink = MeadowInk.flower
                case 4: ink = MeadowInk.lit + 2
                default: ink = above == 0 ? MeadowInk.coatRim : MeadowInk.coat
                }
                f.plot(gx + x, gy + y, ink, z: zv)
            }
        }
    }
}
