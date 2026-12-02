import Foundation

// The dragonfly: a red one (an aka-tombo), the pond's own visitor and the pointer's stand-in. It flies
// the way they do — a straight dash, a dead stop, a hover with a swivel, another dash — perches on a
// pad with its wings flat, and dips its tail to the water, a tiny ring each time. This file is its
// state and its painting; where it goes is the scene's (KoiColorPond).

struct Dragonfly {
    enum Mode: Equatable {
        /// Not in the picture; the scene counts down to its next visit.
        case away
        /// Its own errands: a few dashes across the pond, now and then a dip.
        case patrol
        /// Flying to a pad and sitting on it (`landed` once there).
        case perched
        /// The pointer is moving: it is the pointer.
        case following
        /// Low over one spot, tapping the water — where a resting pointer is. The koi take it for food.
        case dipping
        /// Off over the nearest edge.
        case leaving
    }

    var mode = Mode.away
    var position = Vec2.zero
    var velocity = Vec2.zero
    var heading = 0.0
    /// 0 on the water (or a pad) … 1 high over it.
    var altitude = 1.0
    var targetAltitude = 1.0
    var target = Vec2.zero
    /// Seconds left in the current hover; while it lasts it holds still and swivels.
    var hover = 0.0
    /// Seconds left in the mode (patrol legs, a perch, a dip).
    var timer = 0.0
    var legs = 0
    var landed = false
    /// The pad it sits on, and where on it (in the pad's own turning frame).
    var perchPad = -1
    var perchOffset = Vec2.zero
    var perchTurn = 0.0
    var wingPhase = 0.0
    /// Seconds to the next tap, and how far into a tap's dip it is (0 … 1, then back).
    var tapIn = 0.0
    var tap = 0.0

    /// How far behind its centre the tip of its tail is, in units: where a tap rings the water.
    static let tailReach = 11.5

    var present: Bool { mode != .away }
    /// Wings beating (anything but sitting on a pad).
    var flying: Bool { !(mode == .perched && landed) }

    // MARK: Painting

    /// Its shadow, cast down and away from the light; the further up it flies the further off it falls.
    func paintShadow(into c: IndexCanvas, unit u: Double) {
        guard present else { return }
        let off = KoiPainter.light * -((1.5 + 9 * max(0, altitude - 0.1 * tap)) * u)
        shape(at: position + off, unit: u, shadow: true, into: c)
    }

    func paint(into c: IndexCanvas, unit u: Double) {
        guard present else { return }
        shape(at: position, unit: u, shadow: false, into: c)
    }

    /// The four wings: (root along the body, sweep back from square, breadth), each one a side.
    private static let wings: [(root: Double, sweep: Double, broad: Double)] = [(0.7, -0.22, 1.0), (-0.4, 0.22, 1.18)]

    /// The body seen from above: big dark eyes, a stout thorax, a long thin segmented abdomen, and four
    /// glassy wings held out flat — beating (alternately swept, and blurred) while it flies. Every pixel
    /// is decided once, from its centre.
    private func shape(at p: Vec2, unit u: Double, shadow: Bool, into c: IndexCanvas) {
        let f = Vec2.angle(heading), s = f.perpendicular
        let scale = 1 + 0.18 * altitude // a touch bigger when nearer the eye
        let k = u * scale
        @inline(__always) func put(_ q: Vec2, _ ink: UInt8) {
            let x = ifloor(q.x), y = ifloor(q.y)
            if shadow { c.shade(x, y) } else { c.plot(x, y, ink) }
        }

        // Wings first, so the body sits on them: a pixel inside any wing is glass (the pond seen
        // through it, lit), on any wing's rim it is the rim's pale line.
        let beat = flying ? sin(wingPhase) : 0
        let wingLen = 9.6 * k
        let reach = wingLen + 2.5 * k
        let ya = max(0, ifloor(p.y - reach)), yb = min(c.height - 1, ifloor(p.y + reach))
        let xa = max(0, ifloor(p.x - reach)), xb = min(c.width - 1, ifloor(p.x + reach))
        if ya <= yb, xa <= xb {
            // Each wing's frame: its base, its direction out, its breadth.
            var bx = (0.0, 0.0, 0.0, 0.0), by = bx, dx = bx, dy = bx, wb = bx
            var n = 0
            for wing in Self.wings {
                for side in [-1.0, 1.0] {
                    let dir = f.rotated(by: side * (.pi / 2 + wing.sweep + beat * 0.32))
                    let base = p + f * (wing.root * k)
                    switch n {
                    case 0: bx.0 = base.x; by.0 = base.y; dx.0 = dir.x; dy.0 = dir.y; wb.0 = 1.3 * k * wing.broad
                    case 1: bx.1 = base.x; by.1 = base.y; dx.1 = dir.x; dy.1 = dir.y; wb.1 = 1.3 * k * wing.broad
                    case 2: bx.2 = base.x; by.2 = base.y; dx.2 = dir.x; dy.2 = dir.y; wb.2 = 1.3 * k * wing.broad
                    default: bx.3 = base.x; by.3 = base.y; dx.3 = dir.x; dy.3 = dir.y; wb.3 = 1.3 * k * wing.broad
                    }
                    n += 1
                }
            }
            /// 0 outside, 1 glass, 2 rim.
            @inline(__always) func wing(_ qx: Double, _ qy: Double, _ bx: Double, _ by: Double,
                                        _ dx: Double, _ dy: Double, _ w: Double) -> Int {
                let vx = qx - bx, vy = qy - by
                let r = vx * dx + vy * dy
                guard r >= 0.4 * k, r <= wingLen else { return 0 }
                let a = abs(vx * -dy + vy * dx)
                let t = r / wingLen
                let half = w * pow(sin(.pi * min(1, 0.12 + t * 0.92)), 0.7)
                guard a <= half else { return 0 }
                return half - a < 0.75 || wingLen - r < 0.75 ? 2 : 1
            }
            for y in ya...yb {
                let qy = Double(y) + 0.5
                for x in xa...xb {
                    let qx = Double(x) + 0.5
                    let hit = max(wing(qx, qy, bx.0, by.0, dx.0, dy.0, wb.0), wing(qx, qy, bx.1, by.1, dx.1, dy.1, wb.1),
                                  wing(qx, qy, bx.2, by.2, dx.2, dy.2, wb.2), wing(qx, qy, bx.3, by.3, dx.3, dy.3, wb.3))
                    guard hit > 0 else { continue }
                    if shadow {
                        if Bayer.at(x, y) < 0.5 { c.shade(x, y) }
                    } else if hit == 2 {
                        c.plot(x, y, Ink.fin)
                    } else if !flying || Bayer.at(x, y) < 0.5 {
                        let i = y * c.width + x
                        c.px[i] = Ink.glazed[Int(c.px[i])]
                    }
                }
            }
            // The stigmas: a dark mark near the tip of each wing's leading edge.
            if !shadow {
                put(Vec2(bx.0 + dx.0 * wingLen * 0.84, by.0 + dy.0 * wingLen * 0.84), Ink.outline)
                put(Vec2(bx.1 + dx.1 * wingLen * 0.84, by.1 + dy.1 * wingLen * 0.84), Ink.outline)
            }
        }

        // The abdomen: a thin line of segments, red with darker joints, the tip dark.
        let tail = 12.5 * k
        var r = 1.2 * k
        while r <= tail {
            let seg = Int(r / (1.6 * k))
            let ink = r > tail - 1.2 * k ? Ink.hiSh : (seg % 2 == 0 ? Ink.hi : Ink.hiSh)
            put(p - f * r, ink)
            // Stouter near the thorax.
            if r < 4.5 * k { put(p - f * r + s * 0.9, ink) }
            r += 0.5
        }
        // The thorax, then the head with its two big eyes.
        var ty = -1.1 * k
        while ty <= 1.1 * k {
            var tx = -0.9 * k
            while tx <= 0.9 * k {
                put(p + f * ty + s * tx, ty > 0.3 * k ? Ink.hi : Ink.hiSh)
                tx += 0.5
            }
            ty += 0.5
        }
        put(p + f * (1.9 * k) + s * (0.8 * k), Ink.outline)
        put(p + f * (1.9 * k) - s * (0.8 * k), Ink.outline)
        put(p + f * (2.2 * k), Ink.hiSh)
    }
}
