import Foundation

// The lone tree on the knoll: a trunk forking into limbs and twigs (grown once per seed), and a crown of
// clumps whose year runs on the valley's clock — bare twigs with buds at the thaw, a crown of pink
// blossom that sheds petals on the wind, fresh leaves coming in under it, deep summer green, then clump
// by clump turning gold and red and thinning leaf by leaf to bare again, snow along its branches in
// winter. The crown is painted into a sprite only when the year has moved it a little; the wind sways it
// as it is stamped (the top moves most).

final class ValleyTree {
    struct Segment { var a: Vec2; var b: Vec2; var ra: Double; var rb: Double; var depth: Int }
    struct Clump {
        var center: Vec2
        var radius: Double
        var jitter: Double
        /// Turns red (true) or gold.
        var red: Bool
        var back: Bool
        var seed: UInt64
        var bloom = 0.0
        var leaves = 0.0
    }

    let geo: ValleyGeometry
    let height: Double
    var segments: [Segment] = []
    var tips: [Vec2] = []
    var clumps: [Clump] = []
    /// Where a bird may sit (sprite coordinates of its feet).
    var perches: [Vec2] = []

    // The sprite.
    let sw: Int
    let sh: Int
    /// The sprite's top-left on the canvas (before sway).
    let origin: (x: Int, y: Int)
    let sprite: UnsafeMutablePointer<UInt8>
    private var paintedKey = -1
    /// Per sprite row, this frame's sway offset.
    let rowShift: UnsafeMutablePointer<Int>

    var sway = 0.0
    var shake = 0.0
    var snowOn = 0.0

    init(geo: ValleyGeometry, seed: UInt64) {
        self.geo = geo
        var rng = SplitMix64(seed: seed)
        height = Double(geo.height) * rng.range(0.25, 0.28)
        let ht = height
        sw = Int(ht * 1.75) + 8
        sh = Int(ht * 1.22) + 6
        let base = geo.treeBase
        origin = (Int(base.x) - sw / 2, Int(base.y) - sh + 3)
        sprite = .allocate(capacity: sw * sh)
        sprite.initialize(repeating: 0, count: sw * sh)
        rowShift = .allocate(capacity: sh)
        rowShift.initialize(repeating: 0, count: sh)

        // The skeleton, in sprite coordinates.
        let root = Vec2(Double(sw) / 2, Double(sh) - 3)
        let u = geo.unit
        let lean = rng.range(-0.08, 0.08)
        func grow(_ p: Vec2, _ angle: Double, _ length: Double, _ radius: Double, _ depth: Int) {
            let end = p + Vec2.angle(angle) * length
            segments.append(Segment(a: p, b: end, ra: radius, rb: max(0.5, radius * 0.7), depth: depth))
            if depth >= 4 {
                tips.append(end)
                return
            }
            let spreads: [Double] = depth == 0 ? [-1.05, -0.42, 0.22, 0.95]
                : (rng.chance(0.45) ? [-0.6, 0.0, 0.55] : [-0.45, 0.45])
            for s in spreads {
                var a = angle + s * (depth == 0 ? 1 : 0.8) + rng.range(-0.14, 0.14)
                // Keep the crown a broad dome: the outer limbs reach out, the rest lift.
                a += angleDelta(from: a, to: -.pi / 2) * (depth == 0 ? 0.0 : 0.14)
                let len = length * (depth == 0 ? rng.range(0.85, 1.0) : rng.range(0.62, 0.76))
                grow(end, a, len, radius * (depth == 0 ? 0.62 : 0.68), depth + 1)
            }
        }
        grow(root, -.pi / 2 + lean, ht * 0.3, max(1.8, 3.8 * u), 0)

        // Clumps: one at every tip, more along the outer limbs, a few deep inside.
        for (k, t) in tips.enumerated() {
            clumps.append(Clump(center: t + Vec2(rng.range(-2, 2), rng.range(-3, 1)) * u, radius: ht * rng.range(0.11, 0.15),
                                jitter: rng.unit(), red: rng.chance(0.4), back: false, seed: rng.next() &+ UInt64(k)))
        }
        for s in segments where s.depth >= 1 && s.depth <= 3 {
            let c = Vec2.lerp(s.a, s.b, rng.range(0.45, 0.85))
            clumps.append(Clump(center: c, radius: ht * rng.range(0.11, 0.15), jitter: rng.unit(), red: rng.chance(0.4),
                                back: true, seed: rng.next()))
        }
        // Clumps never reach below the fork.
        let forkY = root.y - ht * 0.4
        for i in clumps.indices where clumps[i].center.y > forkY { clumps[i].center.y = forkY - rng.range(0, 6) * u }
        // Perches: the upper sides of middle limbs.
        for s in segments where s.depth == 2 || s.depth == 3 {
            let d = s.b - s.a
            guard abs(d.y) < abs(d.x) * 1.4 else { continue }
            perches.append(Vec2.lerp(s.a, s.b, 0.55) - Vec2(0, (s.ra + s.rb) * 0.5 + 0.5))
        }
        if perches.isEmpty { perches = tips }
    }

    deinit {
        sprite.deallocate()
        rowShift.deallocate()
    }

    // MARK: The year

    /// Blossom and leaves for this point in the year (0 = the thaw, 0.25 summer, 0.5 autumn, 0.75 winter).
    static func bloom(_ yp: Double, _ j: Double) -> Double {
        smoothstep(0.06 + 0.03 * j, 0.1 + 0.03 * j, yp) * (1 - smoothstep(0.17 + 0.04 * j, 0.23 + 0.04 * j, yp))
    }
    static func leaves(_ yp: Double, _ j: Double) -> Double {
        smoothstep(0.14 + 0.03 * j, 0.24 + 0.03 * j, yp) * (1 - smoothstep(0.585 + 0.07 * j, 0.70 + 0.05 * j, yp))
    }
    static func turned(_ yp: Double, _ j: Double) -> Double {
        smoothstep(0.50 + 0.08 * j, 0.615 + 0.07 * j, yp)
    }
    static func buds(_ yp: Double) -> Double {
        smoothstep(0.02, 0.06, yp) * (1 - smoothstep(0.12, 0.2, yp))
    }

    /// Advance the crown to `yp`; returns how many petals and leaves it let go this step (in pixels of
    /// crown).
    func advance(yearPhase yp: Double) -> (petals: Double, leaves: Double) {
        var petals = 0.0, fallen = 0.0
        for i in clumps.indices {
            let b = Self.bloom(yp, clumps[i].jitter), l = Self.leaves(yp, clumps[i].jitter)
            let area = clumps[i].radius * clumps[i].radius * 3.1
            if b < clumps[i].bloom { petals += (clumps[i].bloom - b) * area }
            if l < clumps[i].leaves { fallen += (clumps[i].leaves - l) * area }
            clumps[i].bloom = b
            clumps[i].leaves = l
        }
        return (petals, fallen)
    }

    // MARK: Painting

    func paint(yearPhase yp: Double) {
        let key = Int(yp * 500) &* 31 &+ Int(snowOn * 12)
        guard key != paintedKey else { return }
        paintedKey = key
        sprite.update(repeating: 0, count: sw * sh)
        // The back of the crown, then the wood, then the front.
        for c in clumps where c.back { paintClump(c, turned: Self.turned(yp, c.jitter)) }
        paintWood(yp)
        for c in clumps where !c.back { paintClump(c, turned: Self.turned(yp, c.jitter)) }
        // Buds on the twigs at the thaw.
        let bud = Self.buds(yp)
        if bud > 0.02 {
            for (k, t) in tips.enumerated() where Double(valleyHash(k, 3, 77)) < bud {
                put(Int(t.x), Int(t.y), Self.bloom(yp, 0.5) > 0.2 ? VInk.bloom1 : VInk.leaf2)
                put(Int(t.x) + 1, Int(t.y) - 1, VInk.leaf1)
            }
        }
    }

    @inline(__always) private func put(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < sw, y < sh else { return }
        sprite[y * sw + x] = ink
    }

    private func paintWood(_ yp: Double) {
        for s in segments {
            let d = s.b - s.a
            let len = max(1, d.length)
            let n = d * (1 / len)
            let steps = Int(len * 1.6) + 1
            for k in 0...steps {
                let t = Double(k) / Double(steps)
                let p = s.a + d * t
                let r = s.ra + (s.rb - s.ra) * t
                let ri = Int(r.rounded(.up))
                for oy in -ri...ri {
                    for ox in -ri...ri {
                        let q = Vec2(Double(ox), Double(oy))
                        guard q.x * q.x + q.y * q.y <= r * r + 0.3 else { continue }
                        // Lit on the side toward the light (left), dark on the other.
                        let side = q.x * n.y - q.y * n.x
                        let lit = (side * (n.y < 0 ? 1 : -1)) < -r * 0.25
                        put(Int(p.x) + ox, Int(p.y) + oy, lit ? VInk.barkLight : VInk.bark)
                    }
                }
            }
            // Twigs off the finest branches.
            if s.depth == 4 {
                let a = atan2(d.y, d.x)
                for k in 0..<2 {
                    let off = k == 0 ? -0.6 : 0.55
                    let tl = len * (0.5 + 0.2 * Double(k))
                    let end = s.b + Vec2.angle(a + off) * tl
                    var q = s.b
                    let stepV = (end - s.b) * (1 / max(1, tl * 1.4))
                    for _ in 0..<Int(tl * 1.4) { q += stepV; put(Int(q.x), Int(q.y), VInk.bark) }
                }
            }
        }
        // Snow along the tops of the limbs.
        guard snowOn > 0.05 else { return }
        for y in 1..<sh {
            for x in 0..<sw {
                let i = y * sw + x
                let ink = sprite[i]
                guard ink == VInk.bark || ink == VInk.barkLight, sprite[i - sw] == 0 else { continue }
                if Double(valleyHash(x, y, 31)) < snowOn {
                    sprite[i - sw] = VInk.snow
                    if y > 1, sprite[i - 2 * sw] == 0, Double(valleyHash(x, y, 32)) < snowOn * 0.5 { sprite[i - 2 * sw] = VInk.snow }
                }
            }
        }
    }

    private func paintClump(_ c: Clump, turned: Double) {
        let bloom = c.bloom * 0.92, leaves = c.leaves * 0.95
        guard bloom > 0.01 || leaves > 0.01 else { return }
        let r = c.radius
        let ya = max(0, Int(c.center.y - r - 1)), yb = min(sh - 1, Int(c.center.y + r + 1))
        let xa = max(0, Int(c.center.x - r - 1)), xb = min(sw - 1, Int(c.center.x + r + 1))
        guard ya <= yb, xa <= xb else { return }
        let lobes = Double(5 + Int(c.seed % 3)), ph = Double(c.seed % 628) / 100
        for y in ya...yb {
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.center.x, dy = Double(y) + 0.5 - c.center.y
                let d = (dx * dx + dy * dy).squareRoot()
                let edge = r * (0.86 + 0.14 * sin(atan2(dy, dx) * lobes + ph))
                guard d <= edge else { continue }
                let b = valleyBayer(x, y)
                var light = (-0.55 * dx - 0.83 * dy) / r + Double(b - 0.5) * 0.45
                if c.back { light -= 0.45 }
                let tone = light > 0.3 ? 2 : (light > -0.25 ? 1 : 0)
                let hb = Double(valleyHash(x, y, 101)), hl = Double(valleyHash(x, y, 202)), ht = Double(valleyHash(x &+ 7, y, 303))
                var ink: UInt8 = 0
                if hb < bloom {
                    ink = tone == 2 ? VInk.bloom1 : (tone == 1 ? (b < 0.5 ? VInk.bloom1 : VInk.bloom0) : VInk.bloom0)
                } else if hl < leaves {
                    if ht < turned {
                        ink = c.red ? (tone == 2 ? VInk.gold1 : VInk.gold0) : (tone == 2 ? VInk.gold2 : (tone == 1 ? VInk.gold1 : VInk.gold0))
                    } else {
                        ink = VInk.leaf0 + UInt8(tone)
                    }
                }
                if ink != 0 { sprite[y * sw + x] = ink }
            }
        }
    }

    // MARK: Stamping and sampling

    /// Set this frame's sway (from the wind and any shake), row by row.
    func prepareSway(time: Double) {
        let u = geo.unit
        let amp = (1.3 * sway + shake * 2.2 * sin(time * 26)) * u
        for y in 0..<sh {
            let f = clamp((Double(sh) - 3 - Double(y)) / height, 0, 1.2)
            rowShift[y] = Int((amp * pow(f, 1.7)).rounded())
        }
    }

    func stamp(into f: ValleyFrame) {
        for y in 0..<sh {
            let ty = origin.y + y
            guard ty >= 0, ty < f.height else { continue }
            let row = sprite + y * sw
            let ox = origin.x + rowShift[y]
            for x in 0..<sw where row[x] != 0 { f.plot(ox + x, ty, row[x]) }
        }
    }

    /// The tree's ink at a canvas point, or 0.
    @inline(__always) func ink(at x: Int, _ y: Int) -> UInt8 {
        let sy = y - origin.y
        guard sy >= 0, sy < sh else { return 0 }
        let sx = x - origin.x - rowShift[sy]
        guard sx >= 0, sx < sw else { return 0 }
        return sprite[sy * sw + sx]
    }

    /// A canvas point for a sprite point, with this frame's sway.
    func canvasPoint(_ p: Vec2) -> Vec2 {
        let sy = clamp(Int(p.y), 0, sh - 1)
        return Vec2(p.x + Double(origin.x + rowShift[sy]), p.y + Double(origin.y))
    }

    /// The crown's bounds on the canvas.
    var crownBounds: (min: Vec2, max: Vec2) {
        var lo = Vec2(.infinity, .infinity), hi = Vec2(-.infinity, -.infinity)
        for c in clumps {
            lo.x = min(lo.x, c.center.x - c.radius); lo.y = min(lo.y, c.center.y - c.radius)
            hi.x = max(hi.x, c.center.x + c.radius); hi.y = max(hi.y, c.center.y + c.radius)
        }
        let o = Vec2(Double(origin.x), Double(origin.y))
        return (lo + o, hi + o)
    }

    /// A random point inside a clump that still has something to drop (canvas coordinates).
    func pointInCrown(_ rng: inout SplitMix64, wantBloom: Bool) -> Vec2? {
        guard !clumps.isEmpty else { return nil }
        for _ in 0..<6 {
            let c = clumps[rng.int(0, clumps.count - 1)]
            if wantBloom ? c.bloom > 0.05 : c.leaves > 0.05 {
                let p = c.center + Vec2.angle(rng.range(0, 2 * .pi)) * (c.radius * rng.unit().squareRoot())
                return canvasPoint(p)
            }
        }
        return nil
    }
}
