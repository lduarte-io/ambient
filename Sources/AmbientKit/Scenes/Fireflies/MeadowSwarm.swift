import Foundation

// The fireflies. Each one is a little clock: a phase that comes round every two and a half seconds or so
// (each at its own rate, a few percent off its neighbours'), flashing as it comes round. A flash seen
// nudges every clock near it forward — the more, the nearer that one was to flashing itself — and one
// pushed all the way flashes a beat later: pulse-coupled oscillators (Mirollo–Strogatz) with a reaction
// delay, so a falling-into-step rolls across the meadow as a wave of light.
//
// How closely they listen is a slow MOOD. For minutes they keep their own time and the field twinkles at
// random; then they begin to listen and little clusters fall into step, clusters merge, waves roll, and
// the whole meadow breathes light together; then they stop listening, their own rates pull them apart,
// and it is a scatter of sparks again.
//
// They fly slowly in three dimensions over the grass (a little J-shaped rise as each flash goes), now and
// then ride a grass tip as it sways, and some go to rest as the night deepens. Each glow lights the grass
// near it: tips at its own depth, while nearer blades stand dark across it.
//
// The hand: a still pointer is a warm light they gather round, curious, circling and courting it in step;
// a fast one scatters the ones it passes, dark. A click is a clap: every firefly goes dark for a beat, then
// they flash together, from the clap outward.

struct MeadowFirefly {
    var x: Double
    var d: Double
    /// Height above the grass roots, in design pixels.
    var alt: Double
    var vx = 0.0, vd = 0.0, valt = 0.0
    /// The clock: 0 just flashed … 1 flashing.
    var theta: Double
    var period: Double
    var flashAge = 9.0
    /// Seconds until a flash it has been pushed into (or the clap's); negative: none pending.
    var fireIn = -1.0
    /// Seconds left kept dark (startled).
    var dark = 0.0
    var glow: Double
    var off: Double
    /// Its usual height, as a multiple of the grass's height where it is.
    var homeMul: Double
    var perch = -1
    var perchLeft = 0.0
    /// 0…1: drawn to the light at the pointer.
    var interest = 0.0
    var orbitAngle: Double
    var orbitRadius: Double
    var orbitSpeed: Double
    var orbitDepth: Double
    /// Below the night's waking fraction it is out; above it, resting in the grass.
    var sleepKey: Double
    var awake = true
    /// A straggler keeps its own time whatever the others do (there are always a few), so even when the
    /// field flashes as one, a spark or two goes off between.
    var deaf = false
    /// Where it is on screen.
    var screen = Vec2.zero
}

/// What the scene knows of the pointer, as the fireflies see it.
struct MeadowHand {
    var position: Vec2
    /// The depth of meadow it reads as being over.
    var depth: Double
    /// How fast it is moving, screen pixels a second (smoothed).
    var speed: Double
    /// At rest: they may gather.
    var still: Bool
    /// 0…1: how strongly a resting light draws them (fades once the pointer has gone).
    var pull: Double
}

final class MeadowSwarm {
    enum Mood { case apart, gathering, together, loosening }

    let geo: MeadowGeometry
    var rng: SplitMix64
    let seed: UInt64
    var flies: [MeadowFirefly] = []
    var mood = Mood.apart
    var moodLeft: Double
    var moodSpan: Double
    private var fired: [Int] = []
    /// Every flash so far (the tests count them).
    private(set) var flashCount = 0
    /// A pointer moving faster than this (screen widths of 576 a second, per unit) scatters them.
    static let fastSpeed = 105.0
    static let scatterReach = 72.0
    static let gatherReach = 175.0
    private let litFlat: [UInt8]

    init(geo: MeadowGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        self.seed = rng.next()
        moodLeft = rng.range(15, 45)
        moodSpan = moodLeft
        litFlat = MeadowInk.litBy.flatMap { $0 }
        let W = Double(geo.width), H = Double(geo.height), hz = Double(geo.horizon)
        let n = max(30, Int(104 * W * H / (576 * 373)))
        flies.reserveCapacity(n)
        fired.reserveCapacity(n)
        for _ in 0..<n {
            let y = hz + 3 + (H - hz - 6) * pow(rng.unit(), 1.25)
            let d = clamp(geo.depth(atY: y), 0.04, 0.96)
            let high = rng.chance(0.12)
            let homeMul = high ? rng.range(2.2, 4.5) : rng.range(0.6, 1.5)
            let gauss = (rng.unit() + rng.unit() + rng.unit() - 1.5) * 2
            var f = MeadowFirefly(x: rng.range(0, W), d: d, alt: 0, theta: rng.unit(),
                                  period: 2.5 * (1 + 0.085 * gauss), glow: rng.range(0.85, 1.15),
                                  off: rng.range(0, 1000), homeMul: homeMul,
                                  orbitAngle: rng.range(0, 2 * .pi), orbitRadius: rng.range(12, 46),
                                  orbitSpeed: (rng.chance(0.5) ? 1 : -1) * rng.range(0.25, 0.7),
                                  orbitDepth: rng.range(-0.05, 0.05), sleepKey: rng.unit())
            f.alt = grassAlt(d) * homeMul
            f.deaf = rng.chance(0.12)
            f.screen = Vec2(f.x, geo.groundY(f.d) - f.alt * geo.scale(f.d))
            flies.append(f)
        }
    }

    /// How tall the grass stands at depth `d`, in design pixels.
    @inline(__always) func grassAlt(_ d: Double) -> Double { geo.bladeHeight(d) / geo.scale(d) }

    /// How closely they listen to each other's flashes, 0…1 (the mood).
    var listening: Double {
        switch mood {
        case .apart: return 0
        case .gathering: return smoothstep(0, 1, 1 - moodLeft / moodSpan)
        case .together: return 1
        case .loosening: return smoothstep(0, 1, moodLeft / moodSpan)
        }
    }

    /// How far into step they are: 1 all flashing as one, near 0 each to its own time (the Kuramoto
    /// order parameter over the waking ones).
    var order: Double {
        var c = 0.0, s = 0.0, n = 0.0
        for f in flies where f.awake {
            let th = f.fireIn >= 0 ? 0 : f.theta
            c += cos(2 * .pi * th); s += sin(2 * .pi * th); n += 1
        }
        return n > 0 ? (c * c + s * s).squareRoot() / n : 0
    }

    /// The brightness of a flash this old: a quick swell, a slower fade.
    @inline(__always) static func brightness(age a: Double) -> Double {
        if a < 0.07 { return a / 0.07 }
        if a > 1.5 { return 0 }
        return exp(-(a - 0.07) / 0.27)
    }

    func intensity(_ f: MeadowFirefly) -> Double {
        guard f.awake else { return 0 }
        return Self.brightness(age: f.flashAge) * f.glow * (1 + 0.15 * f.interest)
    }

    // MARK: Update

    func update(dt: Double, time t: Double, grass: MeadowGrass, wind: MeadowWind, flutter: Double,
                hand: MeadowHand?, awake fraction: Double) {
        moodLeft -= dt
        if moodLeft <= 0 {
            switch mood {
            case .apart: mood = .gathering; moodSpan = rng.range(100, 190)
            case .gathering: mood = .together; moodSpan = rng.range(60, 130)
            case .together: mood = .loosening; moodSpan = rng.range(35, 70)
            case .loosening: mood = .apart; moodSpan = rng.range(70, 170)
            }
            moodLeft = moodSpan
        }
        fired.removeAll(keepingCapacity: true)
        // A light draws a little crowd, not the whole meadow: the nearest come first.
        var crowd = 0
        for f in flies where f.interest > 0.2 { crowd += 1 }
        for i in flies.indices {
            var f = flies[i]
            let wake = f.sleepKey < fraction
            if wake != f.awake {
                f.awake = wake
                if !wake { f.interest = 0; f.fireIn = -1 }
            }
            f.flashAge += dt
            if f.dark > 0 { f.dark -= dt }
            if f.fireIn >= 0 {
                f.fireIn -= dt
                if f.fireIn < 0 {
                    if f.awake, f.dark <= 0 { fire(&f, i) } else { f.theta = 0 }
                }
            } else {
                f.theta += dt / f.period * (1 + 0.03 * Noise.wander(t * 0.4 + f.off, seed: seed))
                if f.theta >= 1 {
                    if f.awake, f.dark <= 0 { fire(&f, i) } else { f.theta -= 1 }
                }
            }
            move(&f, dt: dt, t: t, grass: grass, wind: wind, flutter: flutter, hand: hand, crowd: &crowd)
            flies[i] = f
        }
        couple()
    }

    private func fire(_ f: inout MeadowFirefly, _ i: Int) {
        f.flashAge = 0
        f.theta = 0
        f.fireIn = -1
        fired.append(i)
        flashCount += 1
    }

    /// Each flash this step nudges the clocks that saw it.
    private func couple() {
        guard !fired.isEmpty else { return }
        // Neighbours first: early on they hear only the flashes close by, so little clusters fall into
        // step on their own; the reach widens late, and the clusters merge.
        let L = listening
        let eps = 0.12 * pow(L, 0.7)
        let reach = (40 + 240 * L * L) * geo.unit, reach2 = reach * reach
        let close = 90 * geo.unit, close2 = close * close
        for j in fired {
            let pj = flies[j].screen
            let keen = flies[j].interest > 0.5
            for i in flies.indices where i != j {
                let f = flies[i]
                guard f.awake, !f.deaf, f.fireIn < 0, f.dark <= 0, f.theta > 0.22 else { continue }
                let dx = f.screen.x - pj.x, dy = f.screen.y - pj.y
                let dist2 = dx * dx + dy * dy
                // Two courting the same light listen closely to each other.
                let e = keen && f.interest > 0.5 && dist2 < close2 ? max(eps, 0.22) : (dist2 < reach2 ? eps : 0)
                guard e > 0 else { continue }
                flies[i].theta += e * f.theta
                if flies[i].theta >= 1 {
                    flies[i].theta = 1
                    flies[i].fireIn = rng.range(0.08, 0.17)
                }
            }
        }
    }

    /// How many gather round a resting light at most.
    static func crowd(_ geo: MeadowGeometry) -> Int { max(6, Int(14 * Double(geo.width) / 576)) }

    private func move(_ f: inout MeadowFirefly, dt: Double, t: Double, grass: MeadowGrass, wind: MeadowWind,
                      flutter: Double, hand: MeadowHand?, crowd: inout Int) {
        let u = geo.unit, W = Double(geo.width)
        if f.perch >= 0 {
            f.perchLeft -= dt
            if f.perchLeft > 0, f.dark <= 0, f.interest < 0.3, f.awake || f.perchLeft > 0 {
                let i = f.perch
                let b = grass.blades[i]
                // While a click's ripple is passing, ask the wind where the blade is DRAWN asking it: at
                // the middle of its band of depth (MeadowGrass.sampleWind). A ring is narrow in depth, and
                // asked at the blade's own depth it would carry the fly a quarter-wave off the tip it sits
                // on. With no ripple the fly asks as it always has.
                let depth = wind.ripples.isEmpty ? Double(b.d) : MeadowGrass.depth(ofBand: MeadowGrass.band(b.d))
                let w = wind.at(Double(b.x), depth, t)
                let tip = grass.tip(i, wind: w, time: t, flutter: flutter)
                f.d = Double(b.d)
                let s = geo.scale(f.d)
                f.x = tip.x
                f.alt = (geo.groundY(f.d) - tip.y) / s + 0.8
                f.vx = 0; f.vd = 0; f.valt = 0
                f.screen = Vec2(f.x, geo.groundY(f.d) - f.alt * s)
                return
            }
            f.perch = -1
            f.valt = 5
        }
        let s = geo.scale(f.d)
        let near = s / u
        var tx = Noise.wander(t * 0.085 + f.off, seed: seed) * 11 * u * (0.35 + 0.65 * near)
        var td = Noise.wander(t * 0.05 + f.off + 31, seed: seed &+ 1) * 0.018
        let home = grassAlt(f.d) * f.homeMul
        var ta = Noise.wander(t * 0.11 + f.off + 77, seed: seed &+ 2) * 6 + (home - f.alt) * 0.3
        // The J: a little rise as it flashes.
        if f.flashAge < 0.7 { ta += 10 * (1 - f.flashAge / 0.7) }
        if f.x < 6 * u { tx += (6 * u - f.x) * 0.8 }
        if f.x > W - 6 * u { tx -= (f.x - (W - 6 * u)) * 0.8 }
        if f.d < 0.05 { td += (0.05 - f.d) * 0.6 }
        if f.d > 0.95 { td -= (f.d - 0.95) * 0.6 }

        if let hand, f.awake {
            let away = f.screen - hand.position
            let dist = away.length
            let fast = hand.speed > Self.fastSpeed * u
            let reach = Self.scatterReach * u * (f.interest > 0.3 ? 2 : 1)
            if fast, dist < reach, f.dark < 0.3 {
                // Scattered: dark at once, and off.
                f.dark = rng.range(1.4, 2.6)
                f.flashAge = 9
                f.interest = 0
                let dir = dist > 1e-6 ? away * (1 / dist) : Vec2.angle(rng.range(0, 2 * .pi))
                let push = (1 - dist / reach) * 70 * u + 22 * u
                f.vx += dir.x * push
                f.valt -= dir.y * push / s
                f.vd += (rng.unit() - 0.5) * 0.08
            } else if hand.still, hand.pull > 0, dist < Self.gatherReach * u {
                let member = f.interest > 0.2
                if member || crowd < Self.crowd(geo) {
                    f.interest = min(1, f.interest + dt * 0.4 * hand.pull * (1.15 - dist / (Self.gatherReach * u)))
                    if !member, f.interest > 0.2 { crowd += 1 }
                } else {
                    // The crowd is full: the rest lose interest.
                    f.interest = max(0, f.interest - dt * 0.25)
                }
            }
            if hand.pull <= 0 { f.interest = max(0, f.interest - dt * 0.06) }
        } else {
            f.interest = max(0, f.interest - dt * 0.06)
        }

        if f.interest > 0.01, let hand {
            // Circling the light: an ellipse round it, a little above, each at its own radius and pace.
            f.orbitAngle += f.orbitSpeed * dt
            let target = hand.position + Vec2(cos(f.orbitAngle) * f.orbitRadius,
                                              sin(f.orbitAngle) * f.orbitRadius * 0.55 - 3) * u
            let tdep = clamp(hand.depth + f.orbitDepth, 0.04, 0.96)
            let talt = max(2, (geo.groundY(tdep) - target.y) / geo.scale(tdep))
            let k = f.interest
            tx = tx * (1 - k) + (target.x - f.x) / 1.1 * k
            td = td * (1 - k) + (tdep - f.d) / 1.4 * k
            ta = ta * (1 - k) + (talt - f.alt) / 1.1 * k
        }
        let a = approach(dt, 0.8)
        f.vx += (tx - f.vx) * a
        f.vd += (td - f.vd) * a
        f.valt += (ta - f.valt) * a
        f.x += f.vx * dt
        f.d = clamp(f.d + f.vd * dt, 0.03, 0.97)
        f.alt = clamp(f.alt + f.valt * dt, 1, 170)
        f.screen = Vec2(f.x, geo.groundY(f.d) - f.alt * geo.scale(f.d))

        // Now and then one settles on a grass tip and rides it.
        if f.interest < 0.05, f.dark <= 0, f.alt < grassAlt(f.d) * 1.3, rng.chance(dt / 40) {
            if let b = grass.blade(near: f.screen, depth: f.d, within: 0.025, reach: 9 * u), grass.blades[b].d < 0.96 {
                f.perch = b
                f.perchLeft = rng.range(5, 20)
            }
        }
    }

    /// A clap at `p`: every firefly dark for a beat, then all flashing together, from the clap outward.
    func clap(at p: Vec2) {
        let u = geo.unit
        for i in flies.indices where flies[i].awake {
            let dist = flies[i].screen.distance(to: p)
            flies[i].flashAge = 9
            flies[i].dark = 0
            flies[i].theta = 1
            flies[i].fireIn = 1.05 + dist / (1500 * u) + rng.range(0, 0.04)
            flies[i].interest *= 0.4
            if dist < 45 * u {
                flies[i].perch = -1
                flies[i].valt += 12
            }
        }
    }

    // MARK: Draw

    /// Each glow lights what is near it at its own depth (grass tips, mist, a flower); nearer things stay
    /// dark across it.
    func drawLight(into f: MeadowFrame) {
        let W = geo.width, H = geo.height, u = geo.unit
        let ink = f.ink, z = f.z
        litFlat.withUnsafeBufferPointer { lit in
            for fly in flies where fly.awake {
                let I = intensity(fly)
                guard I > 0.05 else { continue }
                let zf = Int32(MeadowFrame.z(fly.d))
                let R = (2.5 + 9 * I) * (0.3 + 0.72 * fly.d) * u
                let R2 = R * R
                let cx = fly.screen.x, cy = fly.screen.y
                let y0 = max(0, Int(cy - R)), y1 = min(H - 1, Int(cy + R))
                let x0 = max(0, Int(cx - R)), x1 = min(W - 1, Int(cx + R))
                guard y0 <= y1, x0 <= x1 else { continue }
                for y in y0...y1 {
                    let dy = Double(y) + 0.5 - cy
                    for x in x0...x1 {
                        let dx = Double(x) + 0.5 - cx
                        let r2 = dx * dx + dy * dy
                        guard r2 < R2 else { continue }
                        let i = y * W + x
                        let zp = Int32(z[i])
                        guard zp + 30 >= zf, zp <= zf + 10 else { continue }
                        var v = Float(I * (1 - r2 / R2))
                        // A blade's edge that faces the light catches it; its far side, less.
                        let side = dx < 0 ? 1 : -1
                        if zp & 1 == 1, x + side >= 0, x + side < W, Int32(z[i + side]) >= zp - 1 { v *= 0.62 }
                        let b = MeadowInk.bayer(x, y)
                        var level = v > 0.84 + 0.12 * b ? 3 : (v > 0.5 + 0.3 * b ? 2 : (v > 0.1 + 0.4 * b ? 1 : 0))
                        // The ground under the grass takes only a faint, broken light.
                        if zp & 1 == 0 { level = v > 0.35 + 0.55 * b ? 1 : 0 }
                        guard level > 0 else { continue }
                        ink[i] = lit[level << 8 | Int(ink[i])]
                    }
                }
            }
        }
    }

    /// The lights themselves, over everything at or behind them.
    func drawFlies(into f: MeadowFrame) {
        for fly in flies where fly.awake {
            let I = intensity(fly)
            guard I > 0.04 else { continue }
            let zf = MeadowFrame.z(fly.d) &+ 3
            let x = Int(fly.screen.x.rounded(.down)), y = Int(fly.screen.y.rounded(.down))
            let big = fly.d > 0.72
            func dot(_ c: UInt8) {
                f.plot(x, y, c, z: zf)
                if big { f.plot(x + 1, y, c, z: zf); f.plot(x, y + 1, c, z: zf); f.plot(x + 1, y + 1, c, z: zf) }
            }
            if I > 0.5 {
                if fly.d > 0.35, I > 0.62 {
                    // A cross of light round the core (round the 2×2 core of a near one).
                    let e = big ? 2 : 1, h = MeadowInk.lit + 2
                    f.plot(x - 1, y, h, z: zf); f.plot(x + e, y, h, z: zf)
                    f.plot(x, y - 1, h, z: zf); f.plot(x, y + e, h, z: zf)
                    if big {
                        f.plot(x - 1, y + 1, h, z: zf); f.plot(x + 2, y + 1, h, z: zf)
                        f.plot(x + 1, y - 1, h, z: zf); f.plot(x + 1, y + 2, h, z: zf)
                    }
                    if fly.d > 0.84, I > 0.75 {
                        let g = MeadowInk.lit + 1
                        f.plot(x - 2, y, g, z: zf); f.plot(x + 3, y, g, z: zf)
                        f.plot(x, y - 2, g, z: zf); f.plot(x, y + 3, g, z: zf)
                        f.plot(x - 1, y - 1, g, z: zf); f.plot(x + 2, y - 1, g, z: zf)
                        f.plot(x - 1, y + 2, g, z: zf); f.plot(x + 2, y + 2, g, z: zf)
                    }
                }
                dot(MeadowInk.core)
            } else if I > 0.25 {
                dot(MeadowInk.lit + 2)
            } else if I > 0.1 {
                dot(MeadowInk.lit + 1)
            } else {
                f.plot(x, y, MeadowInk.lit, z: zf)
            }
        }
    }
}
