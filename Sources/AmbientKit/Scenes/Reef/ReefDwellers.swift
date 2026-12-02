import Foundation

// What lives on the reef itself: the moray that slides out of its hole and gapes, the octopus that
// creeps along the crest wearing the colour of whatever it crosses and jets off in a puff of ink, the
// seahorse on its sea fan, a crab and a hermit crab on the sand, the garden eels that sink as anything
// passes, a starfish inching, a cleaner shrimp, a lobster's feelers, and the vent's bubbles.

struct ReefEel {
    enum Mode { case lurk, emerge, gape, retreat }
    var mode = Mode.lurk
    var out = 8.0
    var timer = 6.0
}

struct ReefOctopus {
    enum Mode { case creep, jet, settle }
    var mode = Mode.creep
    var p = Vec2.zero, v = Vec2.zero
    var goalX = 0.0
    var wait = 0.0
    /// Its own colour, worn while it walks and after a fright.
    static let ownSkin = ReefInk.of("r"), ownShade = ReefInk.of("R")
    var skin = ReefOctopus.ownSkin, shade = ReefOctopus.ownShade
    var seen = ReefInk.of("h")
    var seenFor = 0.0
    var timer = 0.0
    var look = Vec2.zero
    var blanch = 0.0
}

struct ReefCrab {
    var x = 0.0, y = 0.0
    var goal = 0.0
    var wait = 0.0
    var step = 0.0
    var alarm = 0.0
    var hermit = false
    var tucked = 0.0
}

/// The seahorse: it holds a sea fan by its tail, shifting its grip up and down, and now and then lets go
/// and swims, upright and bobbing, to another fan.
struct ReefSeahorse {
    var fan = 0
    var p = Vec2.zero
    var hold = 30.0
    var swimming = false
    var right = true
    /// Where on the fan it grips, as a share of the fan's height.
    var up = 0.55, upGoal = 0.55
}

struct ReefGardenEel {
    var x = 0.0, y = 0.0
    var tall = 12.0
    var out = 1.0
    var shy = 0.0
    var seed = 0
}

extension ReefScene {
    /// The side of the picture the open water is on, seen from the wall: −1 left, 1 right.
    var seaward: Double { self.set.flipped ? 1 : -1 }

    func populateDwellers() {
        octopus.p = Vec2(set.eelHole.x + seaward * 30 * u, 0)
        octopus.p.y = topY(octopus.p.x) - 2
        octopus.goalX = octopus.p.x
        let sandY = Double(H) * 0.9
        var crab = ReefCrab()
        crab.x = bounds.x * 0.3; crab.y = sandY + 8 * u; crab.goal = crab.x
        crabs.append(crab)
        var hermit = ReefCrab()
        hermit.hermit = true
        hermit.x = bounds.x * 0.62; hermit.y = sandY - 4 * u; hermit.goal = hermit.x
        crabs.append(hermit)
        let n = max(5, Int(8 * area.squareRoot()))
        for i in 0..<n {
            var e = ReefGardenEel()
            e.x = set.eelPatch.x + (Double(i) - Double(n) / 2) * 8 * u + rng.range(-3, 3) * u
            e.y = floorY(e.x) + rng.range(8, 22) * u
            e.tall = rng.range(9, 17) * u
            e.seed = i
            gardenEels.append(e)
        }
        nextVent = rng.range(2, 5)
        if !fans.isEmpty {
            seahorse.p = fanGrip(0, seahorse.up)
            seahorse.hold = rng.range(20, 60)
            seahorse.right = seaward > 0
        }
    }

    func updateDwellers(_ dt: Double) {
        updateEel(dt)
        updateOctopus(dt)
        updateCrabs(dt)
        updateGardenEels(dt)
        updateSeahorse(dt)
        // The lobster ducks into its crevice when anything comes near, and now and then on its own.
        let lobsterShy = near(Vec2(set.crevice.x + seaward * 8 * u, set.crevice.y - 4 * u), 30 * u)
            || sin(time * 0.07 + 1) > 0.93
        lobsterOut += ((lobsterShy ? 0 : 1) - lobsterOut) * approach(dt, lobsterShy ? 0.15 : 1.5)
        // The vent: a burst of bubbles every few seconds, and a stray one from the reef now and then.
        nextVent -= dt
        if nextVent <= 0 {
            if ventBurst <= 0 { ventBurst = rng.range(0.8, 1.8) }
            nextVent = rng.range(4, 9)
        }
        if ventBurst > 0 {
            ventBurst -= dt
            if Int((ventBurst + dt) * 9) != Int(ventBurst * 9) {
                motes.add(Vec2(set.vent.x + rng.range(-2, 2), set.vent.y - 2), Vec2(rng.range(-4, 4), -14),
                          life: 14, kind: .bubble, size: rng.int(0, 2))
            }
        }
        if rng.chance(dt * 0.35) {
            let x = rng.range(0.05, 0.95) * bounds.x
            motes.add(Vec2(x, topY(x) - 2), Vec2(0, -10), life: 12, kind: .bubble, size: rng.int(0, 1))
        }
        // By night the water sparks.
        if dark > 0.55, rng.chance(dt * 9 * area) {
            motes.add(Vec2(rng.range(0, bounds.x), rng.range(0.05, 0.8) * bounds.y), Vec2(rng.range(-5, 5), rng.range(-4, 4)),
                      life: rng.range(0.8, 2), kind: .spark)
        }
    }

    func near(_ at: Vec2, _ reach: Double) -> Bool {
        if let p = pointerNow, p.distance(to: at) < reach { return true }
        for t in threats where t.p.distance(to: at) < reach + t.radius * 0.5 { return true }
        return false
    }

    func updateEel(_ dt: Double) {
        let hole = Vec2(set.eelHole.x, set.eelHole.y)
        eel.timer -= dt
        let alarmed = near(hole + Vec2(seaward * 10, 0), 26 * u)
        // Lurking, the snout and the eye show; out, the head and a length of body, swaying.
        let lurk = 8.0, outAll = 15 + 20 * u
        switch eel.mode {
        case .lurk:
            eel.out += (lurk - eel.out) * approach(dt, 0.3)
            if eel.timer <= 0, !alarmed { eel.mode = .emerge; eel.timer = 3.5 }
        case .emerge:
            eel.out += (outAll - eel.out) * approach(dt, 1.3)
            if alarmed { eel.mode = .retreat } else if eel.timer <= 0 { eel.mode = .gape; eel.timer = rng.range(6, 12) }
        case .gape:
            eel.out = outAll + sin(time * 0.9) * 2
            if alarmed || eel.timer <= 0 { eel.mode = .retreat }
        case .retreat:
            eel.out += (lurk - eel.out) * approach(dt, alarmed ? 0.12 : 0.6)
            if eel.out < lurk + 1 { eel.mode = .lurk; eel.timer = rng.range(5, 14) }
        }
    }

    func startleOctopus(from at: Vec2) {
        guard octopus.mode != .jet else { return }
        octopus.mode = .jet
        octopus.timer = 1.5
        octopus.blanch = 1
        octopus.skin = ReefOctopus.ownSkin; octopus.shade = ReefOctopus.ownShade; octopus.seenFor = 0
        let away = (octopus.p - at).normalized
        octopus.v = Vec2((abs(away.x) > 0.2 ? away.x : seaward) * 95 * u, -70 * u)
        for _ in 0..<7 {
            motes.add(octopus.p + Vec2(rng.range(-3, 3), rng.range(-2, 3)), Vec2(rng.range(-9, 9), rng.range(-7, 5)),
                      life: rng.range(1.6, 3), kind: .ink)
        }
    }

    func updateOctopus(_ dt: Double) {
        var o = octopus
        o.blanch = max(0, o.blanch - dt * 0.7)
        let wallLo = set.flipped ? 0.04 : 0.56, wallHi = set.flipped ? 0.44 : 0.96
        switch o.mode {
        case .creep:
            o.wait -= dt
            if o.wait <= 0 {
                // A short walk along the reef, then a sit.
                let step = rng.range(25, 75) * u * (rng.chance(0.5) ? 1 : -1)
                o.goalX = clamp(o.p.x + step, wallLo * bounds.x, wallHi * bounds.x)
                o.wait = rng.range(12, 22)
            }
            let dx = o.goalX - o.p.x
            // Walking, it wears its own red; sitting a moment, it takes the colour of what it sits on.
            let under = set.ink(ifloor(o.p.x), ifloor(o.p.y) + 4)
            if abs(dx) > 1.5 {
                o.p.x += (dx > 0 ? 1 : -1) * 6.5 * u * dt * (0.6 + 0.4 * sin(time * 2.2))
                o.seenFor = 0
                o.skin = ReefOctopus.ownSkin; o.shade = ReefOctopus.ownShade
            } else if ReefInk.isSolid(under) {
                if under == o.seen { o.seenFor += dt } else { o.seen = under; o.seenFor = 0 }
                if o.seenFor > 1.2, o.skin != under {
                    o.skin = under
                    o.shade = ReefSet.pairs.first { $0.0 == under }?.1 ?? ReefInk.of("H")
                    if o.shade == under { o.shade = ReefInk.of("H") }
                }
            }
            o.p.y += (topY(o.p.x) - 2 - o.p.y) * approach(dt, 0.25)
            octopus = o
            if let p = pointerNow, pointerSpeed > 70 * u, p.distance(to: o.p) < 34 * u { startleOctopus(from: p) }
            for t in threats where t.p.distance(to: o.p) < t.radius * 0.9 { startleOctopus(from: t.p) }
            o = octopus
        case .jet:
            o.timer -= dt
            o.v = o.v * (1 - approach(dt, 1.1))
            o.p += o.v * dt
            o.p.x = clamp(o.p.x, 8, bounds.x - 8)
            o.p.y = max(12, o.p.y)
            if o.timer <= 0 { o.mode = .settle; o.goalX = clamp(o.p.x, wallLo * bounds.x, wallHi * bounds.x) }
        case .settle:
            let target = Vec2(o.goalX, topY(o.goalX) - 2)
            let d = target - o.p
            if d.length < 2 { o.mode = .creep; o.wait = rng.range(3, 8) } else { o.p += d.normalized * min(d.length, 24 * u * dt) }
        }
        // It watches the pointer, else the nearest big thing, else looks ahead.
        var watch: Vec2?
        if let p = pointerNow { watch = p } else if let s = shark { watch = s.p } else if let t = turtles.first { watch = t.p }
        let want = watch.map { ($0 - o.p).normalized } ?? Vec2(seaward, 0)
        o.look += (want - o.look) * approach(dt, 0.3)
        octopus = o
    }

    func updateCrabs(_ dt: Double) {
        for i in crabs.indices {
            var c = crabs[i]
            let at = Vec2(c.x, c.y)
            c.wait -= dt
            c.alarm = max(0, c.alarm - dt)
            c.tucked = max(0, c.tucked - dt)
            if let p = pointerNow, p.distance(to: at) < 30 * u {
                if c.hermit { c.tucked = 2.5 } else {
                    c.alarm = 1.2
                    c.goal = clamp(c.x + (c.x > p.x ? 50 : -50) * u, 10, bounds.x - 10)
                }
            }
            if c.wait <= 0 {
                c.goal = rng.range(0.08, 0.92) * bounds.x
                c.wait = rng.range(6, 18)
            }
            let speed = (c.hermit ? 3 : (c.alarm > 0 ? 26 : 8)) * u
            let dx = c.goal - c.x
            if abs(dx) > 1, c.tucked <= 0 {
                c.x += (dx > 0 ? 1 : -1) * speed * dt
                c.step += dt * (c.hermit ? 3 : 9)
            }
            crabs[i] = c
        }
    }

    func updateGardenEels(_ dt: Double) {
        for i in gardenEels.indices {
            var e = gardenEels[i]
            let at = Vec2(e.x, e.y - e.tall * 0.5)
            var shy = near(at, 34 * u)
            for c in crabs where abs(c.x - e.x) < 16 * u && abs(c.y - e.y) < 22 * u { shy = true }
            for r in rovers where r.p.distance(to: at) < 20 * u { shy = true }
            for t in turtles where t.p.distance(to: at) < 40 * u { shy = true }
            if shy { e.shy = rng.range(1.5, 4) }
            e.shy = max(0, e.shy - dt)
            if e.shy > 0 {
                e.out += (0.12 - e.out) * approach(dt, 0.18)
            } else {
                e.out += (1 - e.out) * approach(dt, 2.2)
            }
            gardenEels[i] = e
        }
    }

    // MARK: Drawing

    /// The moray: `eel.out` is how far its snout reaches from the middle of its hole. Behind that middle
    /// nothing is drawn (it is inside the rock), so a lurking eel shows only its snout and eye.
    func drawEel(_ p: ReefPen) {
        let G = ReefInk.of("G"), L = ReefInk.of("L"), k = ReefInk.of("k"), spot = ReefInk.of("8")
        let hx = ifloor(set.eelHole.x), hy = set.eelHole.y
        let dir = seaward > 0 ? 1 : -1
        let head = ReefArt.moray[eel.mode == .gape && sin(time * 2.1) > 0.1 ? 1 : 0]
        let reach = max(1, Int(eel.out.rounded()))
        let bodyCols = max(0, reach - head.w + 4)
        func waveY(_ i: Int) -> Int {
            let t = Double(i) / Double(max(1, reach))
            return ifloor(hy + sin(Double(i) * 0.3 + time * 1.4) * 2 * t)
        }
        // The body's column, top to bottom: outline, green ×4 (spotted in the middle), olive belly, outline.
        for i in 0..<bodyCols {
            let x = hx + dir * i, y = waveY(i)
            for r in 0..<7 {
                let v = r == 0 || r == 6 ? k : (r == 5 ? L : G)
                p.plot(x, y - 3 + r, (r == 2 || r == 3) && (i * 5 + r * 3) % 7 < 2 ? spot : v)
            }
        }
        // The head, its first columns over the body's last; clipped at the hole's middle.
        let start = reach - head.w
        let hyTip = waveY(max(0, start + 4)) - 4
        for sy in 0..<head.h {
            for sx in 0..<head.w {
                let v = head.cells[sy * head.w + sx]
                let along = start + sx
                guard v != 0, along >= 0 else { continue }
                p.plot(hx + dir * along, hyTip + sy, v)
            }
        }
    }

    func drawShrimp(_ p: ReefPen) {
        let hop = max(0, sin(time * 1.3)) * 3
        let s = ReefArt.shrimp[Int(time * 3) & 1]
        let x = set.eelHole.x - seaward * 4 * u + sin(time * 0.4) * 3
        s.draw(p, x: ifloor(x), y: ifloor(set.eelHole.y + 7 * u + 2 - hop), flip: seaward < 0)
    }

    /// The spiny lobster: its front out of the crevice by `lobsterOut` (ducking back when anything comes
    /// near), and two long feelers sweeping the water.
    func drawLobster(_ p: ReefPen) {
        let r = ReefInk.of("r"), O = ReefInk.of("O"), k = ReefInk.of("k")
        let c = set.crevice
        let dir = seaward > 0 ? 1 : -1
        let s = ReefArt.lobster
        let show = Int((Double(s.w - 3) * lobsterOut).rounded()) + 3
        let cx = ifloor(c.x), top = ifloor(c.y) + 1 - s.h
        for sy in 0..<s.h {
            for sx in 0..<s.w {
                let v = s.cells[sy * s.w + sx], along = sx - (s.w - show)
                guard v != 0, along >= 0 else { continue }
                p.plot(cx + dir * along, top + sy, v)
            }
        }
        // The feelers, from the head: thick at the root, swept up and forward.
        let reach = (8 + 20 * lobsterOut) * u
        let rootX = Double(cx + dir * (show - 3)), rootY = Double(top + 1)
        for j in 0..<2 {
            let a = -0.35 - Double(j) * 0.5 + 0.22 * sin(time * 0.9 + Double(j) * 2)
            var d = 0.0
            while d < reach {
                let bend = sin(d * 0.25 + time * 1.4 + Double(j)) * d * 0.06
                let x = ifloor(rootX + Double(dir) * cos(a) * d), y = ifloor(rootY + sin(a) * d + bend)
                p.plot(x, y, Int(d) % 5 == 4 ? O : r)
                if d < reach * 0.3 { p.plot(x, y + 1, k) }
                d += 1
            }
        }
    }

    func drawStarfish(_ p: ReefPen) {
        let creep = sin(time * 0.05) * 9 * u
        let s = ReefArt.starfish
        s.draw(p, x: ifloor(set.starfish.x + creep) - 3, y: ifloor(set.starfish.y + cos(time * 0.037) * 3 * u) - 3)
    }

    /// The point on fan `i`'s middle rib at `up` of its height, leaning with the surge.
    func fanGrip(_ i: Int, _ up: Double) -> Vec2 {
        let a = set.fans[i], r = fans[i].radius
        return Vec2(a.x + surge(a.x) * 3.2 * u * pow(clamp(up, 0, 1), 1.5), a.y - up * r)
    }

    func updateSeahorse(_ dt: Double) {
        guard !fans.isEmpty, fans.count == set.fans.count else { return }
        var s = seahorse
        if s.swimming {
            let d = fanGrip(s.fan, s.up) - s.p
            if d.length < 1.5 {
                s.swimming = false
                s.hold = rng.range(45, 95)
                s.right = seaward > 0
            } else {
                s.p += d.normalized * min(d.length, 10 * u * dt)
                if abs(d.x) > 1 { s.right = d.x > 0 }
            }
        } else {
            s.hold -= dt
            if abs(s.up - s.upGoal) < 0.02, rng.chance(dt * 0.08) { s.upGoal = rng.range(0.3, 0.75) }
            s.up += (s.upGoal - s.up) * approach(dt, 3)
            s.p = fanGrip(s.fan, s.up)
            if s.hold <= 0, fans.count > 1 {
                var next = rng.int(0, fans.count - 2)
                if next >= s.fan { next += 1 }
                s.fan = next
                s.up = rng.range(0.3, 0.75)
                s.upGoal = s.up
                s.swimming = true
            }
        }
        seahorse = s
    }

    /// The seahorse, its tail's tip (column 8, row 14 of the picture) at its grip.
    func drawSeahorse(_ p: ReefPen) {
        guard !fans.isEmpty else { return }
        let h = seahorse
        let s = ReefArt.seahorse
        let bob = sin(time * 1.3) * (h.swimming ? 2.2 : 1.2)
        let x = h.right ? ifloor(h.p.x) - 8 : ifloor(h.p.x) - (s.w - 9)
        let y = ifloor(h.p.y + bob) - 14
        s.draw(p, x: x, y: y, flip: !h.right)
        // The fin on its back, a blur.
        p.plot(h.right ? x - 1 : x + s.w, y + 8 + (Int(time * 12) & 1), ReefInk.of("m"))
    }

    func drawCrab(_ p: ReefPen, _ c: ReefCrab) {
        if c.hermit {
            let s = ReefArt.hermit[c.tucked > 0 ? 2 : (Int(c.step) & 1)]
            s.draw(p, x: ifloor(c.x) - 4, y: ifloor(c.y) - 5, flip: c.goal < c.x)
        } else {
            let s = ReefArt.crab[c.alarm > 0 ? 0 : (Int(c.step) & 1)]
            s.draw(p, x: ifloor(c.x) - 5, y: ifloor(c.y) - 5 - (c.alarm > 0 ? 1 : 0))
        }
    }

    func drawGardenEels(_ p: ReefPen) {
        // Grey, dark-spotted, a lighter flank: their lower bodies hardly move, so nothing here is a bright
        // ink (burn-in).
        let m = ReefInk.of("E"), flank = ReefInk.of("i"), k = ReefInk.of("k"), n = ReefInk.of("n")
        for e in gardenEels {
            let tall = Int((e.tall * e.out).rounded())
            guard tall > 0 else { continue }
            let lean = surge(e.x) * 0.1
            var x = 0
            for i in 0..<tall {
                let fi = Double(i)
                x = ifloor(e.x + sin(time * 1.2 + Double(e.seed) * 1.9 + fi * 0.25) * fi * 0.14 + lean * fi)
                let y = ifloor(e.y) - i
                p.plot(x - 1, y, k); p.plot(x, y, (i + e.seed) % 4 == 0 ? n : m); p.plot(x + 1, y, flank); p.plot(x + 2, y, k)
            }
            // The head, turned into the current: a snout and an eye.
            let y = ifloor(e.y) - tall
            let face = surge(e.x) > 0 ? 1 : -1
            let hx = face > 0 ? x : x + 1
            p.plot(hx - face, y, m); p.plot(hx, y, flank); p.plot(hx + face, y, m); p.plot(hx + face * 2, y, k)
            p.plot(hx, y - 1, k); p.plot(hx - face, y - 1, k); p.plot(hx + face, y - 1, k)
            p.plot(hx, y, n)
        }
    }

    func drawOctopus(_ p: ReefPen, _ inks: ReefTables) {
        // Its own ink table: the reef's, with the two skin slots repainted.
        for i in 0..<ReefInk.count { skinTable[i] = inks.base[i] }
        let pale = ReefInk.of("W")
        skinTable[Int(ReefInk.skin)] = inks.base[Int(octopus.blanch > 0.45 ? pale : octopus.skin)]
        skinTable[Int(ReefInk.skinShade)] = inks.base[Int(octopus.shade)]
        skinTable.withUnsafeBufferPointer { table in
            var pen = p
            pen.ink = table.baseAddress!
            let o = octopus
            // (cx, cy): the middle of the head's bottom row, where the arms root.
            let cx = ifloor(o.p.x), cy = ifloor(o.p.y)
            let A = ReefInk.skin, a = ReefInk.skinShade, k = ReefInk.of("k"), W = ReefInk.of("W")
            // Eight arms (six show): draped outward over the rock and curling up at the tips, or trailing
            // straight behind a jet.
            let len = Int(14 * u) + 5
            let back = o.v.normalized * -1
            for j in 0..<6 {
                let side = Double(j) - 2.5
                let sign = side < 0 ? -1.0 : 1.0
                var x = Double(cx) + side * 1.7, y = Double(cy) + 1
                let base = Double.pi / 2 - side * 0.5
                for s in 0..<len {
                    let t = Double(s) / Double(len)
                    if o.mode == .jet {
                        x += back.x + side * 0.1; y += back.y + 0.1
                    } else {
                        let a0 = base - sign * 2.6 * t * t * t + sin(time * 1.6 + Double(j) * 1.4 + t * 5) * 0.3
                        x += cos(a0); y += sin(a0) * 0.8
                    }
                    let xi = ifloor(x), yi = ifloor(y)
                    if t < 0.55 {
                        pen.plot(xi, yi, A); pen.plot(xi, yi + 1, a)
                        pen.plot(xi, yi - 1, k); pen.plot(xi, yi + 2, k)
                        if s % 3 == 1, o.mode != .jet { pen.plot(xi, yi + 1, W) }
                    } else {
                        pen.plot(xi, yi, t > 0.85 ? a : A)
                        pen.plot(xi, yi + 1, k)
                    }
                }
            }
            let s = ReefArt.octopus
            s.draw(pen, x: cx - 6, y: cy - 12)
            // The eyes, at the head's sides, follow what it watches.
            let lx = o.look.x > 0.3 ? 1 : 0, ly = o.look.y > 0.4 ? 1 : 0
            let w = ReefInk.of("w"), n = ReefInk.of("n")
            for ex in stride(from: cx - 4, through: cx + 3, by: 7) {
                let ey = cy - 3
                pen.plot(ex, ey - 1, k); pen.plot(ex + 1, ey - 1, k)
                pen.plot(ex, ey, w); pen.plot(ex + 1, ey, w); pen.plot(ex, ey + 1, w); pen.plot(ex + 1, ey + 1, w)
                pen.plot(ex + lx, ey + ly, n)
            }
        }
    }
}

