import Foundation

// One jelly: a bell that rows itself along its own axis, and the chains that trail from it. The bell is
// drawn as pixel art straight from its shape — a bright rim, a stippled (see-through) body, the inner
// dome, and each kind's own markings — so a contraction really narrows and lengthens it. Tentacles and
// oral arms are follow-the-leader chains like the koi's spine: the bell drags the first joint, every
// link keeps its length, and a slow wave and the current sway what trails.

enum JellyKind: CaseIterable {
    /// A wide pale saucer with four rings inside and a short fringe.
    case moon
    /// A tall striped bell with long ruffled arms and long fine tentacles.
    case nettle
    /// A flat clear dish with glowing dots along the rim and a curtain of fine tentacles.
    case crystal
    /// A small freckled bell, rose-coloured, with a few very long tentacles.
    case mauve
    /// A tiny thimble with a bright core. They also come through in swarms.
    case thimble
    /// The rare giant: a broad pale bell over a great mane.
    case mane

    var weight: Double {
        switch self {
        case .moon: 3
        case .nettle: 2.2
        case .crystal: 2
        case .mauve: 1.7
        case .thimble: 1.1
        case .mane: 0
        }
    }

    /// A kind by chance for a layer (0 near, 1 middle, 2 far): the far crowd has no thimbles (they would
    /// be a single pixel), and the mane is never picked by chance.
    static func pick(_ rng: inout SplitMix64, layer: Int = 1) -> JellyKind {
        func w(_ k: JellyKind) -> Double { layer == 2 && k == .thimble ? 0 : k.weight }
        let total = allCases.reduce(0) { $0 + w($1) }
        var r = rng.unit() * total
        for k in allCases {
            r -= w(k)
            if r < 0 { return k }
        }
        return .moon
    }
}

struct JellyTentacle {
    var nodes: [Vec2]
    let seg: Double
    /// Where on the margin it roots, −1 … 1.
    let across: Double
    let phase: Double
    /// Sideways sway at the tip, px/s.
    let sway: Double
    let wave: Double
    let isArm: Bool
    let width: Double
    let twists: Double
}

final class Jelly {
    enum Mode { case swim, rest }

    let kind: JellyKind
    let ramp: JellyRamp
    let seed: UInt64
    /// The bell's half-width at rest, px.
    let radius: Double
    let aspect: Double
    let skirt: Double
    /// 0 near … 1 far: far jellies are smaller, dimmer and slower.
    let depth: Double
    /// Which of the three layers it swims in: 0 near, 1 middle, 2 far.
    var layer: Int { depth < 0.33 ? 0 : depth < 0.67 ? 1 : 2 }
    /// Its own patch of the water (fractions of the frame), so the company spreads over the whole picture.
    var home = Vec2(0.5, 0.5)
    /// A near one crosses the picture slowly: its patch moves this way (+1 right, −1 left, 0 stays).
    var crossDir = 0.0
    var crossRate = 0.0
    /// A bloom's member keeps this place in the bloom's loose crowd (px from its centre).
    var bloomOffset: Vec2?
    let noiseOffset: Double
    /// A visitor (the swarm, the giant) leaves for good; a resident is replaced when it goes.
    let visitor: Bool
    let unit: Double
    /// The push one whole stroke gives, px/s (the bell's squeeze is spread over the stroke's first quarter).
    let thrust: Double
    /// How fast the water takes the push back, 1/s: low enough that a jelly glides between strokes.
    let drag: Double
    /// Its slow fall when it stops rowing, px/s.
    let sink: Double
    let basePeriod: Double

    var pos: Vec2
    var vel = Vec2.zero
    /// 0 = straight up, positive leans right.
    var heading: Double
    var phase: Double
    var period: Double
    /// How contracted the bell is, 0 … 1, and the margin's own lagging copy of it.
    var c = 0.0
    var cl = 0.0
    var mode = Mode.swim
    var restLeft = 0.0
    var strokesLeft = 0
    /// Lit by a passing pulse, 1 fading to 0; and the last pulse that lit it (each lights it once).
    var flash = 0.0
    var litBy = -1
    /// A resident's time before it moves on; a leaving jelly heads out and is replaced once gone.
    var stayLeft = 0.0
    var leaving = false
    /// A newcomer swims in from out of view; until its bell has been in the picture it cannot be gone.
    var arrived = false
    var age = 0.0
    var tentacles: [JellyTentacle] = []
    /// The longest thing it trails, px.
    var reach = 0.0
    /// Its slow turn about its own axis: a moon jelly's four rings ride round with it.
    var roll: Double
    let rollRate: Double
    private var own: SplitMix64

    init(kind: JellyKind, at pos: Vec2, heading: Double, depth: Double, unit: Double, visitor: Bool,
         rng: inout SplitMix64) {
        self.kind = kind
        self.pos = pos
        self.heading = heading
        self.depth = depth
        self.unit = unit
        self.visitor = visitor
        seed = rng.next()
        noiseOffset = rng.range(0, 1000)
        phase = rng.unit()
        roll = rng.range(0, 2 * .pi)
        rollRate = rng.range(0.05, 0.12) * (rng.chance(0.5) ? 1 : -1)

        let design: Double
        switch kind {
        case .moon: design = rng.range(11, 20); aspect = rng.range(0.52, 0.62); skirt = 0.2; ramp = JellyPalette.cyan
        case .nettle: design = rng.range(9.5, 15); aspect = rng.range(0.82, 0.98); skirt = 0.3; ramp = JellyPalette.violet
        case .crystal: design = rng.range(9, 15); aspect = rng.range(0.4, 0.48); skirt = 0.16; ramp = JellyPalette.teal
        case .mauve: design = rng.range(7, 11); aspect = rng.range(0.72, 0.86); skirt = 0.28; ramp = JellyPalette.rose
        case .thimble:
            design = rng.range(2.8, 4.3); aspect = rng.range(1.05, 1.3); skirt = 0.3
            ramp = rng.chance(0.5) ? JellyPalette.teal : JellyPalette.cyan
        case .mane: design = rng.range(22, 27); aspect = rng.range(0.5, 0.58); skirt = 0.24; ramp = JellyPalette.amber
        }
        let scale = Jelly.scale(depth: depth)
        radius = max(kind == .thimble ? 1.3 : 1.6, design * unit * scale)
        basePeriod = (1.5 + design * 0.18) * rng.range(0.9, 1.12)
        period = basePeriod
        drag = 1.15
        sink = 2.1 * unit * scale
        let cruise = rng.range(3.6, 5.4) * unit * scale * (kind == .thimble ? 1.3 : kind == .mane ? 0.7 : 1)
        // A kick of J decaying at `drag` averages J / (drag × period): this J cruises at `cruise`.
        thrust = cruise * drag * basePeriod
        c = Jelly.pulse(phase)
        cl = c
        own = SplitMix64(seed: seed ^ 0x5717_C0DE)
        strokesLeft = own.int(5, 14)

        buildTentacles(&rng)
    }

    /// How much bigger than its design a jelly at this depth looks: big and close at 0, a few pixels
    /// across at 1.
    static func scale(depth: Double) -> Double { 1.5 * pow(0.085, depth) }

    // MARK: Rowing

    /// One step of the jelly's own swimming: the stroke clock, the push along its axis as the bell
    /// squeezes, the water's drag, a slow turn toward `want` (it can only turn while it rows), and the
    /// drift of the water around it (`drift`, px/s: the current, the pointer's nudge).
    func swim(dt: Double, want: Double, drift: Vec2, beat: Double = 0, pull: Double = 0) {
        let before = c
        switch mode {
        case .swim:
            phase += dt / period
            if pull > 0 {
                // Pulled toward the common beat: strokes fall into step while the pull lasts, and drift
                // apart again on their own periods when it fades.
                var d = beat - phase
                d -= d.rounded()
                phase += d * pull * 1.3 * dt
                if phase < 0 { phase += 1 }
            }
            if phase >= 1 {
                phase -= 1
                period = basePeriod * own.range(0.9, 1.12)
                strokesLeft -= 1
                if strokesLeft <= 0 {
                    // Now and then it stops rowing and hangs, sinking, its bell slack.
                    mode = .rest
                    restLeft = own.range(4, 11)
                    strokesLeft = own.int(6, 16)
                }
            }
            c = Jelly.pulse(phase)
            let dc = c - before
            let turn = angleDelta(from: heading, to: want)
            if dc > 0 {
                vel += axis * (thrust * dc)
                // Turning is an uneven stroke: it comes mostly with the squeeze.
                heading += clamp(turn, -1, 1) * dc * 0.42
            }
            heading += clamp(turn, -1, 1) * 0.03 * dt
        case .rest:
            // A slack bell still flutters a little, without rowing.
            phase += dt / (period * 1.7)
            if phase >= 1 { phase -= 1 }
            let slack = 0.28 * Jelly.pulse(phase)
            c = c > slack ? max(slack, c - dt * 0.9) : slack
            restLeft -= dt
            // A slack bell rights itself slowly, mouth down.
            heading += clamp(angleDelta(from: heading, to: 0), -0.06 * dt, 0.06 * dt)
            if restLeft <= 0 { wake() }
        }
        cl += (c - cl) * approach(dt, 0.22)
        roll += rollRate * dt
        age += dt
        vel = vel * exp(-drag * dt)
        let fall = mode == .rest ? sink : sink * 0.3
        pos += (vel + drift + Vec2(0, fall)) * dt
        flash = max(0, flash - dt / 2.4)
    }

    /// Stop rowing and hang a while, sinking.
    func rest(for seconds: Double) {
        guard mode == .swim else { return }
        mode = .rest
        restLeft = seconds
    }

    /// Back to rowing, from the top of a stroke.
    func wake() {
        guard mode == .rest else { return }
        mode = .swim
        phase = 0
    }

    private func buildTentacles(_ rng: inout SplitMix64) {
        let R = radius
        // A far jelly is a few pixels: a handful of short chains says as much as a full curtain.
        let fine = R >= 13 ? 1.0 : R >= 7 ? 0.6 : R >= 3.5 ? 0.4 : 0.3
        func add(count fullCount: Int, length: ClosedRange<Double>, nodes fullNodes: Int, spread: Double, arm: Bool,
                 width: Double = 0, jitter: Double = 0.06, centre: Double = 0) {
            let count = fine < 1 ? max(arm ? 1 : 2, Int((Double(fullCount) * fine).rounded())) : fullCount
            let nodes = fine < 1 ? max(4, Int((Double(fullNodes) * (fine + 0.15)).rounded())) : fullNodes
            guard count > 0 else { return }
            for i in 0..<count {
                let even = count == 1 ? 0 : Double(i) / Double(count - 1) * 2 - 1
                let across = clamp(centre + even * spread + rng.range(-jitter, jitter), -1, 1)
                let len = rng.range(length.lowerBound, length.upperBound) * R
                let seg = max(1.2, len / Double(nodes - 1))
                reach = max(reach, seg * Double(nodes - 1))
                tentacles.append(JellyTentacle(nodes: Array(repeating: pos, count: nodes), seg: seg, across: across,
                                               phase: rng.range(0, 2 * .pi), sway: rng.range(2.5, 6) * unit,
                                               wave: rng.range(0.5, 1.1), isArm: arm, width: width,
                                               twists: rng.range(1.6, 2.6)))
            }
        }
        switch kind {
        case .moon:
            add(count: max(7, Int(R * 0.7)), length: 0.45...0.85, nodes: 4, spread: 0.97, arm: false)
            add(count: 4, length: 0.9...1.5, nodes: 6, spread: 0.3, arm: true, width: max(2, R * 0.16))
        case .nettle:
            add(count: 8, length: 3.6...6.2, nodes: 14, spread: 0.95, arm: false)
            add(count: 4, length: 2.6...4, nodes: 10, spread: 0.28, arm: true, width: max(2.5, R * 0.26))
        case .crystal:
            add(count: max(10, Int(R * 0.9)), length: 1.3...2.7, nodes: 8, spread: 0.97, arm: false)
        case .mauve:
            add(count: 7, length: 3.2...5.2, nodes: 12, spread: 0.92, arm: false)
            add(count: 4, length: 1.6...2.5, nodes: 8, spread: 0.25, arm: true, width: max(2, R * 0.24))
        case .thimble:
            add(count: 4, length: 3...6, nodes: 6, spread: 0.9, arm: false)
        case .mane:
            // The mane: eight clusters of long fine tentacles hanging from the lobes, of every length,
            // that tangle as they trail; and a curtain of broad folded arms in the middle.
            for k in 0..<8 {
                let centre = (Double(k) + 0.5) / 8 * 1.9 - 0.95
                add(count: 5, length: 2.4...6.4, nodes: 16, spread: 0.05, arm: false, jitter: 0.05, centre: centre)
            }
            add(count: 8, length: 1.4...2.8, nodes: 10, spread: 0.5, arm: true, width: max(4, R * 0.2))
        }
        hang()
    }

    /// Lays every chain straight out behind the bell (a fresh jelly, before the water has it).
    func hang() {
        let a = axis, p = Vec2(-a.y, a.x)
        for i in tentacles.indices {
            let root = self.root(of: tentacles[i], a: a, p: p)
            let dir = (a * -1 + p * (tentacles[i].across * 0.3)).normalized
            for k in tentacles[i].nodes.indices {
                tentacles[i].nodes[k] = root + dir * (tentacles[i].seg * Double(k))
            }
        }
    }

    // MARK: Shape

    var axis: Vec2 { Vec2(sin(heading), -cos(heading)) }
    var bellW: Double { radius * (1 - 0.26 * c) }
    var bellH: Double { radius * aspect * (1 + 0.2 * c) }
    var skirtLen: Double { max(1, radius * skirt * (0.75 + 0.9 * cl)) }
    /// The margin's half-width as a share of the bell's: it lags the bell, so it flares as the bell
    /// squeezes and is still tucked as the bell reopens — the rowing stroke.
    var margin: Double { 1.03 - 0.5 * cl }

    /// The stroke: a quick squeeze over the first quarter, then a long reopening.
    static func pulse(_ phase: Double) -> Double {
        if phase < 0.24 { return smoothstep(0, 0.24, phase) }
        let x = min(1, (phase - 0.24) / 0.7)
        return pow(1 - x, 2.1) * (1 - 0.3 * x)
    }

    private func root(of t: JellyTentacle, a: Vec2, p: Vec2) -> Vec2 {
        let S = skirtLen
        if t.isArm { return pos - a * (S * 0.35) + p * (bellW * 0.8 * t.across) }
        return pos - a * (S * (0.7 + 0.28 * (1 - t.across * t.across))) + p * (bellW * margin * t.across)
    }

    // MARK: Chains

    static let cosStep = cos(0.75), sinStep = sin(0.75)

    func updateTentacles(dt: Double, time: Double, current: Double) {
        let a = axis, p = Vec2(-a.y, a.x)
        let s1 = approach(dt, 0.16), s2 = approach(dt, 0.45), s3 = approach(dt, 1.1)
        for ti in tentacles.indices {
            let root = self.root(of: tentacles[ti], a: a, p: p)
            let seg = tentacles[ti].seg
            let phase = tentacles[ti].phase, sway = tentacles[ti].sway, wave = tentacles[ti].wave
            let fall = (tentacles[ti].isArm ? 1.3 : 2.1) * unit
            let rest = (a * -1 + p * (tentacles[ti].across * 0.4)).normalized
            // The sway's wave runs down the chain 0.75 rad a joint: one sine and cosine per chain, then
            // stepped joint to joint by the angle-difference rule.
            let start = time * wave + phase - 0.75
            var sn = sin(start), cs = cos(start)
            tentacles[ti].nodes.withUnsafeMutableBufferPointer { n in
                let count = n.count
                n[0] = root
                let inv = 1 / Double(count - 1)
                for i in 1..<count {
                    var q = n[i]
                    let f = Double(i) * inv
                    q.x += (current + sway * f * sn) * dt
                    let ns = sn * Jelly.cosStep - cs * Jelly.sinStep
                    cs = cs * Jelly.cosStep + sn * Jelly.sinStep
                    sn = ns
                    q.y += fall * dt
                    // The first joints are stiff: they leave the bell along its axis.
                    if i <= 3 {
                        let home = root + rest * (seg * Double(i))
                        q = Vec2.lerp(q, home, i == 1 ? s1 : i == 2 ? s2 : s3)
                    }
                    var d = q - n[i - 1]
                    let len = d.length
                    d = len > 1e-9 ? d * (seg / len) : rest * seg
                    n[i] = n[i - 1] + d
                }
            }
        }
    }

    // MARK: Draw

    /// The four colours this jelly wears right now: a middle one a step dimmer, a far one a dim
    /// silhouette, a lit one a step brighter.
    private var colours: (UInt32, UInt32, UInt32, UInt32) {
        let lit = flash > 0.3
        switch (layer, lit) {
        case (0, false): return (ramp.rim, ramp.mid, ramp.body, ramp.deep)
        case (0, true): return (ramp.rim, ramp.rim, ramp.mid, ramp.body)
        case (1, false): return (ramp.mid, ramp.body, ramp.deep, ramp.deep)
        case (1, true): return (ramp.rim, ramp.mid, ramp.body, ramp.deep)
        case (_, false): return (ramp.body, ramp.deep, ramp.deep, ramp.deep)
        default: return (ramp.mid, ramp.body, ramp.deep, ramp.deep)
        }
    }

    func draw(_ px: UnsafeMutableBufferPointer<UInt32>, width w: Int, height h: Int, time: Double) {
        let (c0, c1, c2, c3) = colours
        // Fine tentacles first, the arms over them, the bell over all.
        for t in tentacles where !t.isArm {
            let count = t.nodes.count
            // A third of the threads catch more light than the rest, so a curtain has depth.
            let pale = t.phase < 2.1
            let lightTo = pale ? 0.5 : 0.22, dotFrom = pale ? 0.72 : 0.55
            for i in 0..<(count - 1) {
                let f = Double(i) / Double(count - 1)
                Jelly.line(px, w, h, t.nodes[i], t.nodes[i + 1], f < lightTo ? c2 : c3, dotted: f >= dotFrom)
            }
            // Beads of sting along the thread.
            var i = 2
            while i < count - 1 {
                let n = t.nodes[i]
                Jelly.plot(px, w, h, ifloor(n.x), ifloor(n.y), i * 3 < count * 2 ? c1 : c2)
                i += 3
            }
        }
        for t in tentacles where t.isArm { drawArm(px, w, h, t, time: time, light: c1, mid: c2, dark: c3) }
        drawBell(px, w, h, c0, c1, c2, c3)
    }

    /// A ruffled ribbon: it twists as it trails, showing its lit face and then its shaded one.
    private func drawArm(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int, _ h: Int, _ t: JellyTentacle,
                         time: Double, light: UInt32, mid: UInt32, dark: UInt32) {
        let count = t.nodes.count
        let inv = 1 / Double(count - 1)
        let steps = max(1, Int((t.seg * 1.3).rounded(.up)))
        // The twist turns a fixed angle a step: one sine and cosine for the whole arm, then stepped.
        let dph = t.twists * 2 * .pi * inv / Double(steps)
        let cd = cos(dph), sd = sin(dph)
        let ph0 = -time * 0.8 + t.phase
        var sn = sin(ph0), cs = cos(ph0)
        for i in 0..<(count - 1) {
            let a = t.nodes[i], d = t.nodes[i + 1] - a
            let normal = d.perpendicular.normalized
            for k in 0..<steps {
                let f = (Double(i) + Double(k) / Double(steps)) * inv
                let c = a + d * (Double(k) / Double(steps))
                defer {
                    let ns = sn * cd + cs * sd
                    cs = cs * cd - sn * sd
                    sn = ns
                }
                let half = max(0.5, t.width * (1 - 0.72 * f) * (0.4 + 0.6 * abs(cs))) * 0.5
                let off = sn * t.width * 0.45 * (0.25 + 0.75 * f)
                let colour = f > 0.8 ? dark : cs > 0.15 ? light : cs > -0.5 ? mid : dark
                var s = -half
                while s <= half {
                    let q = c + normal * (off + s)
                    Jelly.plot(px, w, h, ifloor(q.x), ifloor(q.y), colour)
                    s += 0.8
                }
            }
        }
    }

    private func drawBell(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int, _ h: Int,
                          _ c0: UInt32, _ c1: UInt32, _ c2: UInt32, _ c3: UInt32) {
        let a = axis, p = Vec2(-a.y, a.x)
        let W = bellW, H = bellH, S = skirtLen, m = margin
        // The bell's own box — across ±W (a flared margin a touch wider), along from the skirt's hem to
        // the dome's top — turned with the bell: only those pixels are visited.
        let wide = W * max(1.05, m * 1.05)
        let hTop = H + 1, hBot = -1.25 * S - 1
        let spanX = abs(p.x) * wide, spanY = abs(p.y) * wide
        let x0 = max(0, ifloor(pos.x + min(a.x * hTop, a.x * hBot) - spanX - 1))
        let x1 = min(w - 1, ifloor(pos.x + max(a.x * hTop, a.x * hBot) + spanX + 1))
        let y0 = max(0, ifloor(pos.y + min(a.y * hTop, a.y * hBot) - spanY - 1))
        let y1 = min(h - 1, ifloor(pos.y + max(a.y * hTop, a.y * hBot) + spanY + 1))
        guard x0 <= x1, y0 <= y1 else { return }
        let invW = 1 / W, invH = 1 / H, invS = 1 / S
        // The inner dome (the hollow under the bell), a little lower and smaller than the outer.
        let drop = S * 0.55
        let invWi = 1 / (W * 0.8), invHi = 1 / (H * 0.72 + drop)
        let big = radius >= 8.5, small = kind == .thimble, tiny = radius < 4.5
        let rimLine = 1.25 * invS
        let lappets = big && kind != .crystal
        let lapK = Double.pi / max(3, W * m / (kind == .mane ? 4.5 : 4))
        let stripes = kind == .nettle ? 7.0 : kind == .mane ? 9.0 : kind == .crystal ? 8.0 : 0

        for y in y0...y1 {
            let dy = Double(y) + 0.5 - pos.y
            let row = y * w
            for x in x0...x1 {
                let dx = Double(x) + 0.5 - pos.x
                let u = dx * p.x + dy * p.y
                let hh = dx * a.x + dy * a.y
                let checker = (x ^ y) & 1 == 0
                var colour: UInt32 = 0
                if hh >= 0 {
                    let nu = u * invW, nh = hh * invH
                    let f = nu * nu + nh * nh
                    if f > 1 { continue }
                    if kind == .mane, f > 0.86, Noise.hash(ifloor(u * 0.4), ifloor(hh * 0.4), seed) < 0.3 * (f - 0.86) / 0.14 {
                        continue // a lumpy, uneven crown
                    }
                    // Distance in from the dome's edge, in pixels.
                    let g = 2 * (nu * nu * invW * invW + nh * nh * invH * invH).squareRoot()
                    let dist = (1 - f) / max(1e-6, g)
                    if dist < 1.05 {
                        colour = nh > 0.25 ? c0 : c1
                    } else if small {
                        // A thimble: a bright core in a clear shell.
                        let ch = nh - 0.3
                        colour = nu * nu + ch * ch < 0.2 ? c0 : checker ? c2 : 0
                    } else if tiny {
                        // A far one is a few pixels: a dim body inside its rim.
                        colour = checker || nh > 0.4 ? c2 : 0
                    } else {
                        let iu = u * invWi, ih = (hh + drop) * invHi
                        let fi = iu * iu + ih * ih
                        colour = marking(nu: nu, nh: nh, u: u, hh: hh, fi: fi, dist: dist, stripes: stripes,
                                         x: x, y: y, c0, c1, c2, c3)
                        if colour == 0 {
                            if big, dist < 2.1 {
                                colour = c2
                            } else if big, dist > 2.6, dist < 4.3, nu > -0.74, nu < -0.16, nh > 0.3 {
                                colour = c1 // the sheen along the lit shoulder
                            } else if kind == .moon {
                                // A moon jelly is nearly clear: a faint stipple, and its rings carry it.
                                colour = (x ^ y) & 1 == 0 && (x & 2) == (y & 2) ? c2 : checker ? c3 : 0
                            } else if fi > 1 {
                                colour = checker ? c2 : 0
                            } else if fi > 0.86 {
                                colour = checker ? c1 : c2
                            } else if x & 1 == 0, y & 1 == 0 {
                                colour = c3
                            }
                        }
                    }
                } else {
                    let s = -hh * invS
                    if s > 1.2 { continue }
                    let wm = W * (1 + (m - 1) * s * s)
                    let au = abs(u)
                    if au > wm { continue }
                    let nm = clamp(u / (W * m), -1, 1)
                    var limit = 0.72 + 0.28 * (1 - nm * nm)
                    if kind == .mane {
                        // The mane's margin: deep, uneven lobes — a ragged hem.
                        let lobe = u * lapK
                        let cut = 0.35 + 0.45 * Noise.hash(ifloor(lobe / .pi), 7, seed)
                        limit = 1.15 - cut * (1 - abs(sin(lobe)))
                    } else if lappets { limit -= 0.3 * (1 - abs(sin(u * lapK))) }
                    if s > limit { continue }
                    if s > limit - rimLine {
                        // The margin: a bright hem, beaded on the crystal jelly.
                        colour = kind == .crystal ? (ifloor(u * 0.5) & 1 == 0 ? c0 : c2) : c0
                    } else if au > wm - 1.15 {
                        colour = c1
                    } else if small || tiny {
                        colour = checker ? c2 : 0
                    } else {
                        let iu = u * invWi, ih = (hh + drop) * invHi
                        let fi = iu * iu + ih * ih
                        if fi > 1 { colour = checker ? c2 : 0 }
                        else if fi > 0.86 { colour = checker ? c1 : c2 }
                        else if x & 1 == 0, y & 1 == 0 { colour = c3 }
                    }
                }
                if colour != 0 { px[row + x] = colour }
            }
        }
    }

    /// Each kind's own markings inside the dome; 0 = none here.
    @inline(__always)
    private func marking(nu: Double, nh: Double, u: Double, hh: Double, fi: Double, dist: Double, stripes: Double,
                         x: Int, y: Int, _ c0: UInt32, _ c1: UInt32, _ c2: UInt32, _ c3: UInt32) -> UInt32 {
        switch kind {
        case .moon:
            // The four rings (the gonads' horseshoes) round the stomach, seen from the side as the bell
            // slowly turns: the near ones low and full, the far ones high and faint through the bell.
            var best: UInt32 = 0
            for k in 0..<4 {
                let th = roll + Double(k) * .pi / 2
                let front = cos(th)
                let cu = 0.44 * sin(th), ch = 0.36 - 0.1 * front
                let ru = 0.15 + 0.05 * front, rh = 0.13 + 0.03 * front
                let du = (nu - cu) / ru, dh = (nh - ch) / rh
                let g = du * du + dh * dh
                guard g < 1, g > 0.4 else { continue }
                if front > 0 { return c1 }
                best = c2
            }
            return best
        case .nettle, .mane, .crystal:
            guard nh < 0.9, dist > 1.6 else { return 0 }
            // Which meridian of the dome this pixel lies on.
            let merid = asin(clamp(nu / max(0.05, (1 - nh * nh).squareRoot()), -1, 1)) / .pi + 0.5
            let band = merid * stripes
            let t = band - band.rounded(.down)
            if kind == .crystal { return t < 0.16 && y & 1 == 0 ? c2 : 0 }
            if t < 0.36 { return kind == .nettle ? c2 : (x ^ y) & 1 == 0 ? c1 : c2 }
            return 0
        case .mauve:
            // Freckles, fixed to the bell.
            guard dist > 2 else { return 0 }
            let hsh = Noise.hash(ifloor(u * 0.62), ifloor(hh * 0.62), seed)
            return hsh < 0.13 ? c1 : 0
        case .thimble:
            return 0
        }
    }

    // MARK: Pixels

    @inline(__always)
    static func plot(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int, _ h: Int, _ x: Int, _ y: Int, _ c: UInt32) {
        guard x >= 0, y >= 0, x < w, y < h else { return }
        px[y * w + x] = c
    }

    static func line(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int, _ h: Int, _ a: Vec2, _ b: Vec2,
                     _ c: UInt32, dotted: Bool) {
        let dx = b.x - a.x, dy = b.y - a.y
        let span = max(abs(dx), abs(dy))
        guard span.isFinite, span < 4096, a.isFinite else { return }
        let steps = max(1, Int(span.rounded(.up)))
        let inv = 1 / Double(steps)
        for k in 0..<steps {
            let t = Double(k) * inv
            let x = ifloor(a.x + dx * t), y = ifloor(a.y + dy * t)
            if dotted, (x ^ y) & 1 != 0 { continue }
            guard x >= 0, y >= 0, x < w, y < h else { continue }
            px[y * w + x] = c
        }
    }
}
