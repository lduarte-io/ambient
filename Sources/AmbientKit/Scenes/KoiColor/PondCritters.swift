import Foundation

// The pond's small life, each a little state machine stepped by the scene: a frog that sits on a pad,
// blinks, puffs its throat and hops pad to pad (the pads dip, rings spread) or plops in and swims; a
// turtle that paddles about and climbs out to bask on the flat stone, pulling in its head when the
// pointer comes near; a mother duck leading a line of ducklings across with a wake, the last one
// dawdling and then hurrying; a school of baby koi that darts and regroups; water striders; a butterfly;
// bubbles; petals and a maple leaf on the slow current; at dusk and night, fireflies and the lantern's
// light trembling on the water; by day, the maple's shadow (PondCanopy) on the water and the bank.

struct PondFrog {
    enum Mode { case sitting, leaping, swimming }
    var mode = Mode.sitting
    var present = false
    var pad = 0
    var target = 0
    var position = Vec2.zero
    var heading = -Double.pi / 2
    var from = Vec2.zero
    var to = Vec2.zero
    var t = 0.0
    var span = 0.4
    var plop = false
    var nextHop = 8.0
    var blink = 0.0
    var nextBlink = 3.0
    var puff = 0.0
    var puffs = 0
    var nextCroak = 6.0
    var hops = 0
}

struct PondTurtle {
    enum Mode { case swimming, climbing, basking }
    var mode = Mode.swimming
    var present = false
    var position = Vec2.zero
    var heading = 0.0
    var target = Vec2.zero
    var timer = 30.0
    var paddle = 0.0
    /// Seconds its head stays in.
    var hidden = 0.0
}

struct PondDuckling {
    var position: Vec2
    var heading: Double
}

struct PondDuckFamily {
    var active = false
    var next = 90.0
    var a = Vec2.zero
    var b = Vec2.zero
    var c = Vec2.zero
    var s = 0.0
    var length = 1.0
    var mother = Vec2.zero
    var heading = 0.0
    var ducklings: [PondDuckling] = []
    var wakeIn = 0.0
    var paddle = 0.0
    var dawdle = 0.0
    var nextDawdle = 5.0
    var crossings = 0
}

struct PondFry {
    var p: Vec2
    var v: Vec2
    /// Which colouring (`PondSprites.fry`).
    let kind: Int
    let slot: Vec2
    var wag: Double
}

struct PondStrider {
    var p: Vec2
    var v = Vec2.zero
    var heading: Double
    var rest: Double
}

struct PondButterfly {
    var present = false
    var p = Vec2.zero
    var target = Vec2.zero
    var heading = 0.0
    var flap = 0.0
    var rest = 0.0
    var stops = 0
    var next = 40.0
}

/// A damselfly: it darts from perch to perch (reed tips, pad rims) by day and sits with its wings folded.
struct PondDamsel {
    var p: Vec2
    var target: Vec2
    var heading: Double
    var rest: Double
    var flap = 0.0
}

/// A snail on one big pad, creeping round it.
struct PondSnail {
    var pad: Int
    var angle: Double
    let speed: Double
}

struct PondFirefly {
    let home: Vec2
    let phase: Double
}

struct PondBubble {
    var p: Vec2
    var age: Double
    let life: Double
}

struct PondFloater {
    var p: Vec2
    var v = Vec2.zero
    var angle: Double
    let spin: Double
    /// 0 a petal, 1 a small yellow leaf, 2 the maple leaf.
    let kind: Int
}

struct PondWildlife {
    var frog = PondFrog()
    var turtle = PondTurtle()
    var ducks = PondDuckFamily()
    var fry: [PondFry] = []
    var fryCentre = Vec2.zero
    var fryHeading = 0.0
    var fryPanic = -5.0
    var seed: UInt64 = 0
    var striders: [PondStrider] = []
    var butterfly = PondButterfly()
    var fireflies: [PondFirefly] = []
    var bubbles: [PondBubble] = []
    var nextBubble = 2.0
    var floaters: [PondFloater] = []
    var damsels: [PondDamsel] = []
    var snail: PondSnail?
}

extension KoiColorPond {
    static let bubbleCap = 14
    /// Units from the duck to her first duckling, and between ducklings.
    static let duckLead = 16.0, duckGap = 9.5
    static let striderLegs: [(Double, Double)] = [(2.2, 2.6), (2.2, -2.6), (-2.4, 2.8), (-2.4, -2.8)]
    /// The frog with its eyes shut.
    static let frogBlink: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(Ink.yellow)] = Ink.padLight
        t[Int(Ink.outline)] = Ink.padMid
        return t
    }()

    /// PondSprites are drawn for the Pro's size; they follow the picture's scale.
    var critterScale: Double { max(0.5, unit / 1.33) }

    func setUpWildlife() {
        let u = unit
        var w = PondWildlife()
        w.seed = rng.next()
        if !flora.seats.isEmpty {
            w.frog.present = true
            w.frog.pad = flora.seats[rng.int(0, flora.seats.count - 1)]
            w.frog.position = flora.pads[w.frog.pad].position
            w.frog.heading = rng.range(0, 2 * .pi)
            w.frog.nextHop = rng.range(6, 16)
        }
        w.turtle.present = !bank.islands.isEmpty
        w.turtle.position = openWater(clear: 16)
        w.turtle.target = openWater(clear: 16)
        w.turtle.heading = (w.turtle.target - w.turtle.position).heading
        w.turtle.timer = rng.range(25, 70)
        w.ducks.next = rng.range(45, 120)
        w.fryCentre = openWater(clear: 24)
        w.fryHeading = rng.range(0, 2 * .pi)
        let kinds = [0, 1, 0, 2, 1, 3, 0, 1, 2, 0, 1, 3, 0, 1]
        for i in 0..<kinds.count {
            w.fry.append(PondFry(p: w.fryCentre + Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(0, 12) * u), v: .zero,
                             kind: kinds[i],
                             slot: Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(3, 14) * u), wag: rng.range(0, 6)))
        }
        for _ in 0..<3 {
            w.striders.append(PondStrider(p: openWater(clear: 10), heading: rng.range(0, 2 * .pi), rest: rng.range(0, 2)))
        }
        w.butterfly.next = rng.range(15, 60)
        for _ in 0..<2 {
            let p = openWater(clear: 10)
            w.damsels.append(PondDamsel(p: p, target: p, heading: rng.range(0, 6.28), rest: rng.range(1, 6)))
        }
        if let big = flora.pads.indices.max(by: { flora.pads[$0].pad.radius < flora.pads[$1].pad.radius }) {
            w.snail = PondSnail(pad: big, angle: rng.range(0, 6.28), speed: rng.range(0.025, 0.04) * (rng.chance(0.5) ? 1 : -1))
        }
        for _ in 0..<14 {
            var p = Vec2(rng.range(0, bounds.x), rng.range(0, bounds.y))
            for _ in 0..<12 where bank.distance(p) > 34 * u { p = Vec2(rng.range(0, bounds.x), rng.range(0, bounds.y)) }
            w.fireflies.append(PondFirefly(home: p, phase: rng.range(0, 6.28)))
        }
        for i in 0..<9 {
            w.floaters.append(PondFloater(p: openWater(clear: 6), angle: rng.range(0, 6.28), spin: rng.range(-0.3, 0.3),
                                      kind: i == 0 ? 2 : (i < 3 ? 1 : 0)))
        }
        life = w
    }

    /// A random spot of water at least `clear` units from any bank.
    func openWater(clear: Double) -> Vec2 {
        var p = Vec2(bounds.x / 2, bounds.y / 2)
        for _ in 0..<24 {
            p = Vec2(rng.range(0.08, 0.92) * bounds.x, rng.range(0.1, 0.9) * bounds.y)
            if bank.distance(p) > clear * unit { break }
        }
        return p
    }

    func ring(at p: Vec2, strength: Double, speed: Double = 7, life: Double = 2, rings: Int = 1) {
        pond.ripples.append(Ripple(center: p, life: life, speed: speed * unit, strength: strength, rings: rings))
    }

    /// Something hit the water here: the baby koi scatter from it, then find each other again.
    func startle(at p: Vec2, reach: Double) {
        guard life.fryCentre.distance(to: p) < reach + 14 * unit else { return }
        life.fryPanic = 1.2
        life.fryHeading = (life.fryCentre - p).heading
        for i in life.fry.indices {
            let away = (life.fry[i].p - p).normalized.rotated(by: rng.range(-0.7, 0.7))
            life.fry[i].v = (away == .zero ? Vec2.angle(rng.range(0, 6.28)) : away) * (rng.range(45, 80) * unit)
        }
    }

    func updateWildlife(_ dt: Double) {
        let night = Self.light(hour: hour).night
        updateFrog(dt)
        updateTurtle(dt)
        updateDucks(dt)
        updateFry(dt)
        updateSmall(dt, night: night)
    }

    // MARK: The frog

    func updateFrog(_ dt: Double) {
        guard life.frog.present, flora.pads.indices.contains(life.frog.pad),
              flora.pads.indices.contains(life.frog.target) else { return }
        var f = life.frog
        let u = unit
        f.nextBlink -= dt
        f.blink -= dt
        if f.nextBlink <= 0 {
            f.nextBlink = rng.range(1.5, 5)
            f.blink = 0.16
        }
        switch f.mode {
        case .sitting:
            f.position = flora.pads[f.pad].position
            f.nextCroak -= dt
            if f.nextCroak <= 0 {
                f.nextCroak = rng.range(7, 18)
                f.puffs = rng.int(2, 4)
                f.puff = 0
            }
            if f.puffs > 0 {
                f.puff += dt
                if f.puff >= 0.55 {
                    f.puff = 0
                    f.puffs -= 1
                }
            }
            f.nextHop -= dt
            let scared = hand.map { sinceMove < 0.3 && $0.distance(to: f.position) < 15 * u } ?? false
            guard f.nextHop <= 0 || scared else { break }
            f.nextHop = rng.range(8, 24)
            let here = f.position
            let others = flora.seats.filter { $0 != f.pad }
            guard !others.isEmpty else { break }
            let near = others.filter { flora.pads[$0].position.distance(to: here) < 80 * u }
            // Mostly a hop to a pad in reach; sometimes (or startled) a plop and a swim.
            f.plop = scared || near.isEmpty || rng.chance(0.2)
            f.target = f.plop ? others[rng.int(0, others.count - 1)] : near[rng.int(0, near.count - 1)]
            let dest = flora.pads[f.target].position
            f.heading = (dest - here).heading
            f.from = here
            f.to = f.plop ? here + Vec2.angle(f.heading) * (flora.pads[f.pad].pad.radius + 6 * u) : dest
            f.span = clamp(f.from.distance(to: f.to) / (120 * u), 0.28, 0.6)
            f.t = 0
            f.mode = .leaping
            f.puffs = 0
            f.hops += 1
            flora.dip(f.pad, for: 0.5)
            ring(at: here, strength: 0.55)
        case .leaping:
            f.t += dt / f.span
            if !f.plop { f.to = flora.pads[f.target].position }
            f.position = Vec2.lerp(f.from, f.to, min(1, f.t))
            guard f.t >= 1 else { break }
            if f.plop {
                f.mode = .swimming
                f.t = 0
                ring(at: f.position, strength: 0.9, speed: 10, life: 3, rings: 3)
                splashes.append(Splash(center: f.position))
                if splashes.count > 5 { splashes.removeFirst() }
                startle(at: f.position, reach: 55 * u)
            } else {
                f.pad = f.target
                f.mode = .sitting
                flora.dip(f.pad, for: 0.6)
                ring(at: f.position, strength: 0.75, speed: 8, life: 2.6, rings: 2)
            }
        case .swimming:
            f.t += dt
            let d = flora.pads[f.target].position - f.position
            if d.length < max(2, flora.pads[f.target].pad.radius * 0.45) {
                // At the pad's edge it climbs up with a little hop to the middle (and sits there).
                f.mode = .leaping
                f.plop = false
                f.from = f.position
                f.to = flora.pads[f.target].position
                f.span = 0.22
                f.t = 0
                ring(at: f.position, strength: 0.6)
            } else {
                // A kick and a glide.
                f.heading = d.heading
                f.position += d.normalized * (30 * u * (0.45 + 0.55 * abs(sin(f.t * 5))) * dt)
            }
        }
        life.frog = f
    }

    // MARK: The turtle

    func updateTurtle(_ dt: Double) {
        guard life.turtle.present, let isle = bank.islands.first else { return }
        var t = life.turtle
        let u = unit
        func swim(to target: Vec2, speed: Double, dodge: Bool) {
            var turn = clamp(angleDelta(from: t.heading, to: (target - t.position).heading) * 1.6, -1.0, 1.0)
            if dodge {
                let ahead = t.position + Vec2.angle(t.heading) * (12 * u)
                if bank.distance(ahead) < 9 * u {
                    let out = bank.away(ahead)
                    if out != .zero { turn = clamp(angleDelta(from: t.heading, to: out.heading) * 3, -2.2, 2.2) }
                }
            }
            t.heading += turn * dt
            t.position += Vec2.angle(t.heading) * (speed * u * dt)
            t.paddle += dt * 1.4
        }
        switch t.mode {
        case .swimming:
            t.timer -= dt
            if t.position.distance(to: t.target) < 8 * u { t.target = openWater(clear: 16) }
            if t.timer <= 0 { t.mode = .climbing }
            swim(to: t.target, speed: 6.5, dodge: true)
        case .climbing:
            let d = isle.center - t.position
            if d.length < 2.5 {
                t.mode = .basking
                t.position = isle.center
                t.timer = rng.range(70, 150)
                ring(at: isle.center, strength: 0.5, speed: 6, life: 2.4)
            } else if d.length < 16 * u {
                // Up onto the stone, straight.
                t.heading += clamp(angleDelta(from: t.heading, to: d.heading), -3 * dt, 3 * dt)
                t.position += d.normalized * (4.5 * u * dt)
                t.paddle += dt * 1.4
            } else {
                swim(to: isle.center, speed: 6, dodge: false)
            }
        case .basking:
            t.timer -= dt
            t.hidden -= dt
            if let h = hand, sinceMove < 1, h.distance(to: t.position) < 36 * u { t.hidden = 2.5 }
            if t.timer <= 0, t.hidden <= 0 {
                t.mode = .swimming
                t.target = openWater(clear: 16)
                t.timer = rng.range(50, 120)
                t.heading = (t.target - t.position).heading
                ring(at: t.position, strength: 0.6, speed: 7, life: 2.6, rings: 2)
            }
        }
        t.position.x = clamp(t.position.x, 4, bounds.x - 4)
        t.position.y = clamp(t.position.y, 4, bounds.y - 4)
        life.turtle = t
    }

    // MARK: The ducks

    static func bezier(_ a: Vec2, _ b: Vec2, _ c: Vec2, _ t: Double) -> Vec2 {
        Vec2.lerp(Vec2.lerp(a, b, t), Vec2.lerp(b, c, t), t)
    }

    func updateDucks(_ dt: Double) {
        var d = life.ducks
        let u = unit
        if !d.active {
            d.next -= dt
            if d.next <= 0, rain < 0.5 {
                // In over the open left side and out over the bottom (or the other way), in an arc
                // through the middle of the pond that keeps clear of the banks.
                for _ in 0..<8 {
                    var a = Vec2(-16 * u, rng.range(0.24, 0.56) * bounds.y)
                    var c = Vec2(rng.range(0.5, 0.9) * bounds.x, bounds.y + 16 * u)
                    let b = Vec2(rng.range(0.45, 0.7) * bounds.x, rng.range(0.25, 0.5) * bounds.y)
                    if rng.chance(0.5) { swap(&a, &c) }
                    var ok = true
                    for i in 1..<24 {
                        let q = Self.bezier(a, b, c, Double(i) / 24)
                        if q.x > 0, q.y > 0, q.x < bounds.x, q.y < bounds.y, bank.distance(q) < 10 * u {
                            ok = false
                            break
                        }
                    }
                    guard ok else { continue }
                    d.a = a; d.b = b; d.c = c
                    d.s = 0
                    d.length = max(1, a.distance(to: b) + b.distance(to: c)) * 0.9
                    d.active = true
                    d.mother = a
                    d.heading = (b - a).heading
                    let back = (a - b).normalized
                    d.ducklings.removeAll(keepingCapacity: true)
                    for i in 0..<rng.int(4, 6) {
                        d.ducklings.append(PondDuckling(position: a + back * ((Self.duckLead + Double(i) * Self.duckGap) * u),
                                                        heading: d.heading))
                    }
                    d.crossings += 1
                    d.dawdle = 0
                    d.nextDawdle = rng.range(4, 9)
                    break
                }
                if !d.active { d.next = 30 }
            }
            life.ducks = d
            return
        }
        d.paddle += dt
        d.s += 11 * u * dt / d.length
        let m = Self.bezier(d.a, d.b, d.c, d.s) // past 1 it carries on out of the picture
        let dir = m - d.mother
        if dir.length > 1e-6 { d.heading = dir.heading }
        d.mother = m
        d.wakeIn -= dt
        let wake = d.wakeIn <= 0
        if wake {
            d.wakeIn = 0.42
            ring(at: m - Vec2.angle(d.heading) * (5 * u), strength: 0.42, speed: 6.5, life: 1.9)
        }
        // The line: each follows the one ahead; the last dawdles, then hurries to catch up.
        d.nextDawdle -= dt
        if d.nextDawdle <= 0 {
            d.nextDawdle = rng.range(7, 13)
            d.dawdle = rng.range(1.4, 2.4)
        }
        d.dawdle -= dt
        for i in d.ducklings.indices {
            let lead = i == 0 ? d.mother : d.ducklings[i - 1].position
            let v = lead - d.ducklings[i].position
            let dist = v.length
            let last = i == d.ducklings.count - 1
            let gap = (i == 0 ? Self.duckLead : Self.duckGap) * u
            if last, d.dawdle > 0 { continue }
            guard dist > gap else { continue }
            let hurry = last && dist > gap * 1.6
            d.ducklings[i].position += v.normalized * min(dist - gap, (hurry ? 30 : 15) * u * dt)
            d.ducklings[i].heading = v.heading
            if hurry, wake { ring(at: d.ducklings[i].position, strength: 0.3, speed: 4, life: 1) }
        }
        let tail = d.ducklings.last?.position ?? d.mother
        let m12 = 12 * u
        if d.s > 1, tail.x < -m12 || tail.y < -m12 || tail.x > bounds.x + m12 || tail.y > bounds.y + m12 {
            d.active = false
            d.next = rng.range(150, 330)
        }
        if d.s > 3 {
            d.active = false
            d.next = 120
        }
        life.ducks = d
    }

    // MARK: The baby koi

    func updateFry(_ dt: Double) {
        guard !life.fry.isEmpty else { return }
        let u = unit, t = pond.time
        var c = life.fryCentre, h = life.fryHeading
        h += Noise.wander(t * 0.11, seed: life.seed) * 1.2 * dt
        let ahead = c + Vec2.angle(h) * (24 * u)
        var want: Double?
        if bank.distance(ahead) < 22 * u {
            let out = bank.away(ahead)
            if out != .zero { want = out.heading }
        }
        if ahead.x < 14 * u || ahead.y < 14 * u || ahead.x > bounds.x - 14 * u || ahead.y > bounds.y - 14 * u {
            want = (Vec2(bounds.x * 0.5, bounds.y * 0.5) - c).heading
        }
        if let w = want { h += clamp(angleDelta(from: h, to: w), -2.6 * dt, 2.6 * dt) }
        life.fryPanic -= dt
        let panic = life.fryPanic
        c += Vec2.angle(h) * ((panic > 0 ? 34 : 8.5) * u * dt)
        c.x = clamp(c.x, 6, bounds.x - 6)
        c.y = clamp(c.y, 6, bounds.y - 6)
        life.fryCentre = c
        life.fryHeading = h
        // The pointer sweeping close, or a koi darting through, scatters them.
        if panic < -1.5 {
            if let hd = hand, sinceMove < 0.12, hd.distance(to: c) < 26 * u {
                startle(at: hd, reach: 40 * u)
            } else if let k = pond.koi.first(where: { $0.mode == .dart && $0.head.distance(to: c) < 30 * u }) {
                startle(at: k.head, reach: 40 * u)
            }
        }
        let maxV = (panic > 0 ? 80.0 : 24.0) * u
        let drag = exp(-dt / 0.9)
        let n = life.fry.count
        for i in 0..<n {
            var f = life.fry[i]
            var acc = Vec2.zero
            if panic < 0.55 { acc += (c + f.slot.rotated(by: t * 0.3 + Double(i)) - f.p) * 3.2 }
            for j in 0..<n where j != i {
                let d = f.p - life.fry[j].p
                let dist = d.length
                if dist < 3.5 * u, dist > 1e-6 { acc += d * (40 * u * (1 - dist / (3.5 * u)) / dist) }
            }
            f.v = (f.v + acc * dt) * drag
            let sp = f.v.length
            if sp > maxV { f.v = f.v * (maxV / sp) }
            f.p += f.v * dt
            f.wag += dt * (7 + sp / u * 0.6)
            life.fry[i] = f
        }
    }

    // MARK: Small things

    func updateSmall(_ dt: Double, night: Double) {
        let u = unit, t = pond.time
        let middle = Vec2(bounds.x / 2, bounds.y / 2)
        // Striders: a stroke, a glide, a rest.
        for i in life.striders.indices {
            var s = life.striders[i]
            s.rest -= dt
            if s.rest <= 0 {
                s.rest = rng.range(0.5, 2.4)
                s.heading += rng.range(-1.3, 1.3)
                let ahead = s.p + Vec2.angle(s.heading) * (18 * u)
                if bank.distance(ahead) < 10 * u {
                    let out = bank.away(ahead)
                    s.heading = out != .zero ? out.heading : (middle - s.p).heading
                } else if ahead.x < 8 || ahead.y < 8 || ahead.x > bounds.x - 8 || ahead.y > bounds.y - 8 {
                    s.heading = (middle - s.p).heading
                }
                s.v = Vec2.angle(s.heading) * (rng.range(34, 60) * u)
                ring(at: s.p, strength: 0.3, speed: 4, life: 0.9)
            }
            s.v = s.v * exp(-dt / 0.2)
            s.p += s.v * dt
            life.striders[i] = s
        }
        // Bubbles rise in twos and threes, swell and pop into a ring.
        life.nextBubble -= dt
        if life.nextBubble <= 0 {
            life.nextBubble = rng.range(1.2, 3.5)
            if life.bubbles.count < Self.bubbleCap - 3, !pond.koi.isEmpty {
                let from = rng.chance(0.4) ? pond.koi[rng.int(0, pond.koi.count - 1)].head : openWater(clear: 8)
                for j in 0..<rng.int(1, 3) {
                    life.bubbles.append(PondBubble(p: from + Vec2(rng.range(-3, 3), rng.range(-3, 3)) * u,
                                               age: -Double(j) * 0.35, life: rng.range(1.4, 2.4)))
                }
            }
        }
        var i = 0
        while i < life.bubbles.count {
            life.bubbles[i].age += dt
            if life.bubbles[i].age >= life.bubbles[i].life {
                ring(at: life.bubbles[i].p, strength: 0.32, speed: 3.5, life: 0.9)
                life.bubbles.remove(at: i)
            } else {
                i += 1
            }
        }
        // Petals and leaves ride a slow turning current, kept off the bank and in the picture.
        for i in life.floaters.indices {
            var f = life.floaters[i]
            let k = Double(i) * 5
            var cur = (f.p - middle).perpendicular.normalized * (1.5 * u)
                + Vec2(Noise.wander(t * 0.017 + k, seed: life.seed &+ 3), Noise.wander(t * 0.017 + k + 77, seed: life.seed &+ 3)) * (2.2 * u)
            if bank.distance(f.p) < 8 * u { cur += bank.away(f.p) * (4 * u) }
            if f.p.x < 6 { cur.x += 3 * u }
            if f.p.y < 6 { cur.y += 3 * u }
            if f.p.x > bounds.x - 6 { cur.x -= 3 * u }
            if f.p.y > bounds.y - 6 { cur.y -= 3 * u }
            f.v += (cur - f.v) * approach(dt, 4)
            f.p += f.v * dt
            f.angle += f.spin * dt
            life.floaters[i] = f
        }
        // The butterfly: by day, in over an edge, a few stops among the reeds and blooms, and away.
        var b = life.butterfly
        if !b.present {
            b.next -= dt
            if b.next <= 0, night < 0.2, rain < 0.2 {
                b.present = true
                b.stops = rng.int(3, 6)
                b.p = nearestEdge(to: somewhere(), out: 8 * u)
                b.target = flutterSpot()
                b.rest = 0
            }
        } else {
            b.flap += dt
            if night > 0.4 || rain > 0.5 { b.stops = 0 }
            if b.rest > 0 {
                b.rest -= dt
                if b.rest <= 0 {
                    b.stops -= 1
                    b.target = b.stops <= 0 ? nearestEdge(to: b.p, out: 14 * u) : flutterSpot()
                }
            } else {
                let d = b.target - b.p
                if d.length < 2.5 {
                    if b.stops <= 0 {
                        b.present = false
                        b.next = rng.range(50, 170)
                    } else {
                        b.rest = rng.range(3, 9)
                    }
                } else {
                    b.heading = d.heading
                    b.p += (d.normalized * (24 * u) + d.normalized.perpendicular * (sin(b.flap * 5.2) * 13 * u)) * dt
                }
            }
        }
        life.butterfly = b
        // The damselflies: by day a dart to a perch, a rest there; at night (or in rain) they keep still.
        let awake = night < 0.35 && rain < 0.4
        for i in life.damsels.indices {
            var d = life.damsels[i]
            d.flap += dt
            if d.rest > 0 {
                if awake { d.rest -= dt }
                if d.rest <= 0 {
                    // Sometimes the other one's perch, so now and then they chase.
                    d.target = rng.chance(0.15) ? life.damsels[(i + 1) % life.damsels.count].p : flutterSpot()
                }
            } else {
                let v = d.target - d.p
                let dist = v.length
                if dist < 1.5 {
                    d.p = d.target
                    d.rest = rng.range(2, 9)
                } else {
                    d.heading = v.heading
                    d.p += v * (min(1, 70 * u * dt / dist))
                }
            }
            life.damsels[i] = d
        }
        // The snail creeps round its pad.
        if var sn = life.snail {
            sn.angle += sn.speed * dt
            life.snail = sn
        }
    }

    /// Somewhere a butterfly would settle: a reed's tip, a bloom, or anywhere.
    func flutterSpot() -> Vec2 {
        if !bank.clumps.isEmpty, rng.chance(0.55) {
            let c = bank.clumps[rng.int(0, bank.clumps.count - 1)]
            return c.root + c.lean * (c.length * 0.7)
        }
        if !flora.pads.isEmpty, rng.chance(0.6) { return flora.pads[rng.int(0, flora.pads.count - 1)].position }
        return somewhere()
    }

    // MARK: Painting, in four layers

    /// Under the surface: the baby koi, the swimming turtle, the frog on its way to another pad.
    func paintUnderwater() {
        let u = unit, cs = critterScale
        let away = KoiPainter.light * -1
        let sx = away.x * 3 * u, sy = away.y * 3 * u
        let lead = life.fryHeading
        for f in life.fry {
            // Each a tiny outlined fish, its tail wagging, facing the way it swims (or the school's way).
            let heading = (f.v.length > 2 * u ? f.v.heading : lead) + sin(f.wag) * 0.18
            stamper.draw(PondSprites.fry[f.kind % PondSprites.fry.count], at: f.p, heading: heading, scale: cs,
                         into: frame, shadow: Vec2(sx, sy))
        }
        let t = life.turtle
        if t.present, t.mode != .basking {
            stamper.draw(PondSprites.turtle, at: t.position, heading: t.heading, scale: cs, flip: Int(t.paddle) % 2 == 1,
                         into: frame, shadow: away * (5 * u))
        }
        let f = life.frog
        if f.present, f.mode == .swimming {
            stamper.draw(Int(f.t * 3.2) % 2 == 0 ? PondSprites.frogLeap : PondSprites.frogSit, at: f.position, heading: f.heading,
                         scale: cs, into: frame, outline: Ink.subDark, remap: Ink.submerged)
        }
    }

    /// On the surface, over the pads: bubbles, petals and leaves, the striders, the sitting frog, the ducks.
    func paintOnTheWater() {
        let u = unit, cs = critterScale
        let away = KoiPainter.light * -1
        for b in life.bubbles where b.age > 0 {
            let x = ifloor(b.p.x), y = ifloor(b.p.y)
            if b.age < b.life * 0.5 {
                frame.plot(x, y, Ink.caustic)
            } else {
                frame.plot(x, y - 1, Ink.causticHi)
                frame.plot(x - 1, y, Ink.caustic)
                frame.plot(x + 1, y, Ink.caustic)
                frame.plot(x, y + 1, Ink.caustic)
            }
        }
        for f in life.floaters {
            let d = Vec2.angle(f.angle)
            let x = ifloor(f.p.x), y = ifloor(f.p.y)
            switch f.kind {
            case 2:
                stamper.draw(PondSprites.maple, at: f.p, heading: f.angle, scale: cs, into: frame, outline: Ink.brownSh)
            case 1:
                frame.plot(ifloor(f.p.x - d.x * 1.3), ifloor(f.p.y - d.y * 1.3), Ink.goldSh)
                frame.plot(x, y, Ink.gold)
                frame.plot(ifloor(f.p.x + d.x * 1.3), ifloor(f.p.y + d.y * 1.3), Ink.gold)
                frame.plot(ifloor(f.p.x + d.x * 2.6), ifloor(f.p.y + d.y * 2.6), Ink.goldSh)
            default:
                frame.plot(ifloor(f.p.x - d.x * 1.2), ifloor(f.p.y - d.y * 1.2), Ink.pink)
                frame.plot(ifloor(f.p.x + d.x * 1.2), ifloor(f.p.y + d.y * 1.2), Ink.pink)
                frame.plot(x, y, Ink.pinkLight)
            }
        }
        for s in life.striders {
            let fwd = Vec2.angle(s.heading), sd = fwd.perpendicular
            for (a, b) in Self.striderLegs {
                let q = s.p + fwd * (a * cs) + sd * (b * cs)
                frame.shade(ifloor(q.x) + 1, ifloor(q.y) + 1)
                frame.plot(ifloor(q.x), ifloor(q.y), Ink.subDark)
            }
            frame.plot(ifloor(s.p.x - fwd.x * 1.2), ifloor(s.p.y - fwd.y * 1.2), Ink.outline)
            frame.plot(ifloor(s.p.x + fwd.x * 1.2), ifloor(s.p.y + fwd.y * 1.2), Ink.outline)
            frame.plot(ifloor(s.p.x), ifloor(s.p.y), Ink.outline)
        }
        if let sn = life.snail, flora.pads.indices.contains(sn.pad) {
            let pad = flora.pads[sn.pad]
            let at = pad.position + Vec2.angle(sn.angle) * (pad.pad.radius * 0.62)
            stamper.draw(PondSprites.snail, at: at, heading: sn.angle + (sn.speed > 0 ? .pi / 2 : -.pi / 2), scale: cs,
                         into: frame)
        }
        let f = life.frog
        if f.present, f.mode == .sitting, flora.pads.indices.contains(f.pad) {
            let dip = flora.pads[f.pad].dip > 0 ? 1.0 : 0.0
            stamper.draw(f.puffs > 0 && f.puff < 0.3 ? PondSprites.frogPuff : PondSprites.frogSit,
                         at: f.position + Vec2(dip, dip), heading: f.heading, scale: cs, into: frame,
                         remap: f.blink > 0 ? Self.frogBlink : nil, shadow: Vec2(1, 2))
        }
        let d = life.ducks
        if d.active {
            for k in d.ducklings.indices.reversed() {
                stamper.draw(PondSprites.duckling, at: d.ducklings[k].position,
                             heading: d.ducklings[k].heading + sin(d.paddle * 9 + Double(k)) * 0.18, scale: cs,
                             into: frame, shadow: away * (2.5 * u))
            }
            stamper.draw(PondSprites.duck, at: d.mother, heading: d.heading + sin(d.paddle * 5) * 0.06, scale: cs,
                         into: frame, shadow: away * (3 * u))
        }
    }

    /// On the bank and its stones: the basking turtle, the lantern's light at night, the maple's shadow by day.
    func paintOnTheBank(night: Double) {
        let u = unit, cs = critterScale
        let away = KoiPainter.light * -1
        let time = pond.time
        let t = life.turtle
        if t.present, t.mode == .basking {
            stamper.draw(t.hidden > 0 ? PondSprites.shell : PondSprites.turtle, at: t.position, heading: t.heading, scale: cs,
                         into: frame, shadow: away * (2 * u))
        }
        if night > 0.08 {
            // The lantern is lit: a flame at its window, and its light on the water below it in broken,
            // trembling streaks (every other row, each its own length and sway) — a reflection, not a slab.
            let c = bank.lantern + away * (20 * u)
            let rx = 13 * u, ry = 15 * u
            let fw = frame.width
            var dy = -ry, k = 0
            while dy <= ry {
                let y = ifloor(c.y + dy)
                let fall = 1 - (dy / ry) * (dy / ry)
                let n = Noise.smooth(time * 1.1 + Double(k) * 0.77, seed: life.seed &+ 11)
                let half = rx * fall.squareRoot() * (0.25 + 0.75 * n) * min(1, night * 1.4)
                let wob = (sin(time * 1.9 + Double(k) * 1.3) * 1.6 + sin(time * 0.7 + Double(k) * 0.4)) * u
                let xa = max(0, ifloor(c.x + wob - half)), xb = min(fw - 1, ifloor(c.x + wob + half))
                if y >= 0, y < frame.height, xa <= xb {
                    for x in xa...xb {
                        let i = y * fw + x
                        let ink = frame.px[i]
                        guard ink <= Ink.causticHi || (ink >= Ink.sand && ink <= Ink.pebble) else { continue }
                        // Broken toward its ends.
                        let along = abs(Double(x) + 0.5 - c.x - wob) / max(half, 1)
                        if along > 0.55, Bayer.at(x + k, y) < Float(along - 0.45) { continue }
                        frame.px[i] = Ink.lampWater
                    }
                }
                dy += 2
                k += 1
            }
            let w = bank.lantern + away * (bank.lanternRadius * 0.55)
            let lit = Noise.smooth(time * 2.3, seed: life.seed &+ 9) > 0.45
            frame.plot(ifloor(w.x), ifloor(w.y), lit ? Ink.glow : Ink.lampWater)
            frame.plot(ifloor(w.x) + 1, ifloor(w.y), Ink.lampWater)
        }
        let sunny = sun * (1 - night)
        if sunny > 0.35 {
            let gust = gustLeft > 0 ? 1.0 : rain
            canopy.paintShadow(onto: frame, offset: canopy.sway(time: time, gust: gust).near)
        }
    }

    /// Above it all: the frog mid-leap, the butterfly, the fireflies.
    func paintInTheAir(night: Double) {
        let u = unit, cs = critterScale
        let away = KoiPainter.light * -1
        let time = pond.time
        let f = life.frog
        if f.present, f.mode == .leaping {
            let alt = sin(.pi * clamp(f.t, 0, 1))
            stamper.draw(PondSprites.frogLeap, at: f.position, heading: f.heading, scale: cs * (1 + 0.25 * alt),
                         into: frame, shadow: away * ((2 + 10 * alt) * u))
        }
        for d in life.damsels {
            let resting = d.rest > 0
            stamper.draw(resting || sin(d.flap * 40) > 0 ? PondSprites.damselRest : PondSprites.damselFly, at: d.p,
                         heading: d.heading, scale: cs, into: frame, shadow: resting ? Vec2(1, 1) : away * (6 * u))
        }
        let b = life.butterfly
        if b.present {
            let open = b.rest > 0 ? sin(b.flap * 2.2) > -0.3 : sin(b.flap * 34) > 0
            stamper.draw(open ? PondSprites.butterflyOpen : PondSprites.butterflyShut, at: b.p, heading: b.heading, scale: cs,
                         into: frame, shadow: b.rest > 0 ? Vec2(1, 1) : away * (7 * u))
        }
        let dusk = Self.light(hour: hour).dusk
        let glow = clamp(max(night, dusk * 0.9) * 1.3, 0, 1)
        if glow > 0.05 {
            let count = Int(Double(life.fireflies.count) * glow)
            for i in 0..<count {
                let ff = life.fireflies[i]
                guard sin(time * 1.6 + ff.phase) > 0.1 else { continue }
                let k = Double(i)
                let p = ff.home + Vec2(Noise.wander(time * 0.13 + k * 7, seed: life.seed &+ 5),
                                       Noise.wander(time * 0.11 + k * 13 + 50, seed: life.seed &+ 5)) * (26 * u)
                let x = ifloor(p.x), y = ifloor(p.y)
                frame.plot(x + 1, y, Ink.glowDim)
                frame.plot(x - 1, y, Ink.glowDim)
                frame.plot(x, y + 1, Ink.glowDim)
                frame.plot(x, y - 1, Ink.glowDim)
                frame.plot(x, y, Ink.glow)
            }
        }
    }
}
