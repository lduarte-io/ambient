import Foundation

// The open water's company and its incidents: jellyfish that pulse up and sink, the turtles that paddle
// through (and now and then swim up to a jelly and eat it in three bites), the reef shark whose pass
// bunches and parts the schools, the manta and the pod of dolphins far off, and the big school of
// fusiliers that pours through.

struct ReefJelly {
    /// Its name, so a turtle hunts this jelly and not whatever later sits at its index.
    var id = 0
    var p = Vec2.zero
    var phase = 0.0
    /// The bell's half-width at rest.
    var size = 8.0
    var tint = 0
    /// Bites taken, 0 … 3; the side they were taken from.
    var bitten = 0
    var biteRight = true
    var rising = true
    var drift = 0.0
    var held = false
}

struct ReefTurtle {
    enum Mode { case cruise, hunt, eat }
    var p = Vec2.zero
    var right = true
    var stroke = 0.0
    var baseY = 0.0
    var mode = Mode.cruise
    var biteIn = 0.0
    var hungry = false
    var age = 0.0
    /// The id of the jelly it is after, or −1.
    var prey = -1
}

struct ReefShark {
    var p = Vec2.zero
    var right = true
    var baseY = 0.0
    var phase = 0.0
}

struct ReefFarVisitor {
    var p = Vec2.zero
    var right = true
    var phase = 0.0
}

extension ReefScene {
    static let jellyTints: [(UInt8, UInt8)] = [
        (ReefInk.of("p"), ReefInk.of("P")), (ReefInk.of("v"), ReefInk.of("V")),
        (ReefInk.of("c"), ReefInk.of("C")), (ReefInk.of("m"), ReefInk.of("t")),
    ]
    /// How many jellies may be in the water at once: six on the Pro's picture, more on a bigger one.
    var jellyCap: Int { max(6, Int((6 * area).rounded())) }

    func newJelly(entering: Bool) -> ReefJelly {
        var j = ReefJelly()
        j.id = nextJellyID
        nextJellyID += 1
        j.size = rng.range(6, 10.5) * u
        j.tint = rng.int(0, 3)
        j.phase = rng.range(0, 6)
        j.drift = rng.range(-3.5, 3.5) * u
        let open = set.flipped ? rng.range(0.4, 0.95) : rng.range(0.05, 0.6)
        j.p = Vec2(open * bounds.x, entering ? Double(H) * 0.62 : rng.range(0.14, 0.5) * Double(H))
        if entering { j.p.x = j.drift > 0 ? -12 * u : bounds.x + 12 * u; j.p.y = rng.range(0.15, 0.45) * Double(H) }
        return j
    }

    func populateSwimmers() {
        for _ in 0..<min(jellyCap, max(3, Int((4 * area).rounded()))) { jellies.append(newJelly(entering: false)) }
        nextShark = rng.range(22, 45)
        nextTurtle = rng.range(6, 16)
        nextManta = rng.range(50, 110)
        nextDolphins = rng.range(80, 170)
        nextBigSchool = rng.range(35, 70)
        nextJelly = rng.range(20, 40)
    }

    func updateSwimmers(_ dt: Double) {
        updateJellies(dt)
        updateTurtles(dt)
        updateShark(dt)
        updateFarVisitors(dt)
        // The big school.
        nextBigSchool -= dt
        if nextBigSchool <= 0, !schools.contains(where: { $0.passing }) {
            nextBigSchool = rng.range(130, 240)
            let right = rng.chance(0.5)
            let y = rng.range(0.22, 0.5) * Double(H)
            let s = ReefSchool(kind: 4, count: max(30, Int(120 * area)), home: (right ? -110 * u : bounds.x + 110 * u, y, 1, 1),
                               spread: Vec2(95 * u, 20 * u), speed: 40 * u, rng: &rng)
            s.passing = true
            s.heading = right
            s.vel = Vec2(right ? 40 * u : -40 * u, 0)
            schools.append(s)
        }
        for s in schools where s.passing {
            let dir = s.vel.x >= 0 ? 1.0 : -1.0
            s.goal = Vec2(s.lead.x + dir * 80, s.home.cy + 26 * u * sin(time * 0.45))
        }
    }

    func updateJellies(_ dt: Double) {
        nextJelly -= dt
        if nextJelly <= 0 {
            nextJelly = rng.range(25, 60)
            if jellies.count < jellyCap { jellies.append(newJelly(entering: true)) }
        }
        var i = 0
        while i < jellies.count {
            var j = jellies[i]
            if !j.held {
                // It rows upward by squeezing, then rests and sinks; the band it keeps to wanders.
                let high = Double(H) * 0.13, low = Double(H) * 0.52
                if j.p.y < high { j.rising = false } else if j.p.y > low { j.rising = true }
                j.phase += dt * (j.rising ? 3.4 : 1.5)
                let squeeze = max(0, sin(j.phase))
                let vy = j.rising ? -(2 + 15 * squeeze * squeeze) * u : (4.5 - 3 * squeeze) * u
                j.p.y += vy * dt
                j.p.x += (j.drift + 2 * u * sin(time * 0.3 + Double(i))) * dt
                if let ptr = pointerNow {
                    let d = j.p - ptr
                    if d.length < 36 * u { j.p += d.normalized * (14 * u * dt) }
                }
            } else {
                j.phase += dt * 6
            }
            jellies[i] = j
            let gone = j.bitten >= 3 || j.p.x < -30 * u || j.p.x > bounds.x + 30 * u
            if gone {
                if j.bitten >= 3 { jelliesEaten += 1 }
                jellies.remove(at: i)
                for k in turtles.indices where turtles[k].prey == j.id {
                    turtles[k].mode = .cruise
                    turtles[k].prey = -1
                }
            } else {
                i += 1
            }
        }
    }

    func updateTurtles(_ dt: Double) {
        nextTurtle -= dt
        if nextTurtle <= 0, turtles.count < 2 {
            nextTurtle = rng.range(45, 100)
            var t = ReefTurtle()
            t.right = rng.chance(0.5)
            t.baseY = rng.range(0.16, 0.5) * Double(H)
            t.p = Vec2(t.right ? -20 * u - 16 : bounds.x + 20 * u + 16, t.baseY)
            t.hungry = rng.chance(0.6)
            turtles.append(t)
        }
        var i = 0
        while i < turtles.count {
            var t = turtles[i]
            t.age += dt
            let mouth = t.p + Vec2(t.right ? 14 : -14, -1)
            switch t.mode {
            case .cruise:
                t.stroke += dt * 2.4
                let glide = 0.55 + 0.45 * max(0, sin(t.stroke))
                t.p.x += (t.right ? 1 : -1) * 15 * u * glide * dt
                t.p.y += ((t.baseY + 12 * u * sin(t.age * 0.3)) - t.p.y) * approach(dt, 2.5)
                // Hungry, and a jelly ahead: go for it.
                if t.hungry, let k = jellies.indices.first(where: { jellies[$0].bitten == 0 && !jellies[$0].held &&
                        abs(jellies[$0].p.x - mouth.x) < 110 * u && (jellies[$0].p.x - mouth.x) * (t.right ? 1 : -1) > 6 &&
                        jellies[$0].p.x > 24 * u && jellies[$0].p.x < bounds.x - 24 * u }) {
                    t.mode = .hunt
                    t.prey = jellies[k].id
                }
            case .hunt:
                t.stroke += dt * 3.4
                if let h = jellies.firstIndex(where: { $0.id == t.prey }), !jellies[h].held {
                    let want = jellies[h].p + Vec2(0, -jellies[h].size * 0.3)
                    let d = want - mouth
                    if d.length < 3.5 {
                        t.mode = .eat
                        t.biteIn = 0.5
                        jellies[h].held = true
                        jellies[h].biteRight = !t.right
                    } else {
                        t.p += d.normalized * (22 * u * dt)
                        if abs(d.x) > 4 { t.right = d.x > 0 }
                    }
                } else {
                    t.mode = .cruise
                    t.prey = -1
                }
            case .eat:
                t.stroke += dt * 1.2
                t.biteIn -= dt
                let h = jellies.firstIndex { $0.id == t.prey }
                if let h, t.biteIn <= 0 {
                    t.biteIn = 0.75
                    jellies[h].bitten += 1
                    let tint = ReefScene.jellyTints[jellies[h].tint].0
                    for _ in 0..<5 {
                        motes.add(mouth, Vec2(rng.range(-16, 16), rng.range(-12, 10)), life: rng.range(0.5, 1.1),
                                  kind: .crumb, size: Int(tint))
                    }
                    // A lunge with each bite.
                    t.p.x += t.right ? 2 : -2
                    if jellies[h].bitten >= 3 { t.mode = .cruise; t.hungry = false; t.baseY = t.p.y }
                } else if h == nil {
                    t.mode = .cruise
                    t.prey = -1
                }
            }
            turtles[i] = t
            if t.p.x < -60 * u - 30 || t.p.x > bounds.x + 60 * u + 30 {
                // Gone: whatever it held drifts free.
                for k in jellies.indices where jellies[k].id == t.prey { jellies[k].held = false }
                turtles.remove(at: i)
            } else {
                i += 1
            }
        }
    }

    func updateShark(_ dt: Double) {
        if var s = shark {
            s.phase += dt
            s.p.x += (s.right ? 1 : -1) * 27 * u * dt
            s.p.y = s.baseY + 13 * u * sin(s.phase * 0.38)
            shark = (s.p.x < -70 - 40 * u || s.p.x > bounds.x + 70 + 40 * u) ? nil : s
        } else {
            nextShark -= dt
            if nextShark <= 0 {
                nextShark = rng.range(75, 150)
                var s = ReefShark()
                s.right = rng.chance(0.5)
                s.baseY = rng.range(0.24, 0.52) * Double(H)
                s.p = Vec2(s.right ? -40 - 20 * u : bounds.x + 40 + 20 * u, s.baseY)
                shark = s
            }
        }
    }

    func updateFarVisitors(_ dt: Double) {
        if var m = manta {
            m.phase += dt
            m.p.x += (m.right ? 1 : -1) * 13 * u * dt
            m.p.y += 4 * u * sin(m.phase * 0.5) * dt
            manta = (m.p.x < -60 || m.p.x > bounds.x + 60) ? nil : m
        } else {
            nextManta -= dt
            if nextManta <= 0 {
                nextManta = rng.range(150, 280)
                let right = rng.chance(0.5)
                manta = ReefFarVisitor(p: Vec2(right ? -50 : bounds.x + 50, rng.range(0.14, 0.36) * Double(H)), right: right, phase: 0)
            }
        }
        if dolphins.isEmpty {
            nextDolphins -= dt
            if nextDolphins <= 0 {
                nextDolphins = rng.range(200, 380)
                let right = rng.chance(0.5)
                for k in 0..<rng.int(3, 5) {
                    let back = Double(k) * rng.range(20, 30) * u
                    dolphins.append(ReefFarVisitor(p: Vec2(right ? -30 - back : bounds.x + 30 + back, 0), right: right,
                                                   phase: rng.range(0, 6)))
                }
            }
        } else {
            for k in dolphins.indices {
                dolphins[k].p.x += (dolphins[k].right ? 1 : -1) * 34 * u * dt
                dolphins[k].phase += dt * 2.3
            }
            dolphins.removeAll { $0.p.x < -160 * u - 60 || $0.p.x > bounds.x + 160 * u + 60 }
        }
    }

    // MARK: Drawing

    func drawJelly(_ p: ReefPen, _ j: ReefJelly, glow: Bool) {
        let (pale, deep) = ReefScene.jellyTints[j.tint % 4]
        let rim = glow ? ReefInk.of("q") : deep
        let w = ReefInk.of("w")
        let squeeze = max(0, sin(j.phase))
        let a = j.size * (1 - 0.26 * squeeze), b = j.size * (0.72 + 0.3 * squeeze)
        let cx = ifloor(j.p.x), cy = ifloor(j.p.y)
        // What the turtle has eaten is simply not there.
        let cut = [2.0, 0.3, -0.25, -0.75][min(3, j.bitten)] * a
        func eaten(_ dx: Int) -> Bool { j.biteRight ? Double(dx) > cut : Double(-dx) > cut }
        let rows = Int(b.rounded())
        for r in 0...rows {
            let dy = -rows + r
            let half = Int((a * max(0, 1 - pow(Double(dy) / max(1, b), 2)).squareRoot()).rounded())
            for dx in -half...half where !eaten(dx) {
                let edge = abs(dx) >= half || r == 0 || r == rows
                if edge {
                    p.plot(cx + dx, cy + dy, rim)
                } else if (dx + dy) & 1 == 0 {
                    // See-through: every other pixel is the water behind.
                    p.plot(cx + dx, cy + dy, dx < -half / 3 && r < rows / 2 + 1 ? w : pale)
                }
            }
        }
        // Tentacles trail from the rim; two frilled arms hang from the middle.
        let n = max(4, Int(a / 1.6))
        for t in 0..<n {
            let rx = -a * 0.85 + 1.7 * a * Double(t) / Double(n - 1)
            guard !eaten(Int(rx)) else { continue }
            let len = Int(j.size * (1.5 + 0.9 * Noise.hash(t, j.tint, 77)))
            for k in 1...max(2, len) where k % 2 == 1 || k < 4 {
                let sway = sin(time * 2.3 + Double(t) * 1.3 + Double(k) * 0.42 - j.phase * 0.5) * (0.4 + Double(k) * 0.13)
                p.plot(cx + Int((rx + sway).rounded()), cy + k + Int(squeeze * 1.5), k & 2 == 0 ? pale : deep)
            }
        }
        // The two frilled oral arms hang side by side from the middle and sway together.
        if !eaten(0) {
            let len = max(4, Int(j.size * 1.4))
            for side in stride(from: -1, through: 1, by: 2) {
                for k in 1...len {
                    let kt = Double(k) / Double(len)
                    let sway = sin(time * 1.5 + j.phase * 0.3 - kt * 2.2) * 2.2 * kt
                    let x = cx + side + Int((sway + sin(Double(k) * 0.9 + time * 2.6 + Double(side)) * 0.45).rounded())
                    let y = cy + k + Int(squeeze * 1.5)
                    p.plot(x, y, k % 4 == 0 ? deep : pale)
                    if k % 3 != 0 { p.plot(x + side, y, deep) }
                }
            }
        }
    }

    func drawTurtle(_ p: ReefPen, _ t: ReefTurtle) {
        let cycle = [0, 1, 2, 1]
        let frame = t.mode == .eat ? 1 : cycle[Int(t.stroke / (.pi / 2)) & 3]
        let s = ReefBeasts.turtle[frame]
        s.draw(p, x: ifloor(t.p.x) - s.w / 2, y: ifloor(t.p.y) - s.h / 2, flip: !t.right)
    }

    func drawShark(_ p: ReefPen) {
        guard let s = shark else { return }
        let sp = ReefBeasts.shark
        sp.draw(p, x: ifloor(s.p.x) - sp.w / 2, y: ifloor(s.p.y) - sp.h / 2, flip: !s.right, wave: -s.phase * 4.2, amp: 3.2, k: 0.2)
    }

    /// The manta and the dolphins, through the far table.
    func drawFarVisitors(_ p: ReefPen, _ inks: ReefTables) {
        var pen = p
        pen.ink = inks.far
        if let m = manta {
            let s = ReefBeasts.manta[[0, 1, 2, 1][Int(m.phase * 1.6) & 3]]
            s.draw(pen, x: ifloor(m.p.x) - s.w / 2, y: ifloor(m.p.y) - s.h / 2, flip: !m.right)
        }
        for d in dolphins {
            // They porpoise just under the surface: the pitch follows the arc.
            let y = (9 + 15 * (0.5 - 0.5 * cos(d.phase))) * u
            let slope = -sin(d.phase)
            let frame = clamp(Int((slope * 2 + 2).rounded()), 0, 4)
            let s = ReefBeasts.dolphin[frame]
            s.draw(pen, x: ifloor(d.p.x) - s.w / 2, y: ifloor(y) - s.h / 2, flip: !d.right)
        }
    }
}
