import Foundation

// What moves on the coast besides the water and the light: the spray a breaker throws (heavy drops that
// fall back and a fine mist that hangs and drifts), the gulls (wheeling at dusk, sitting the rocks at
// night, lifting and crying when the horn sounds), a squall's rain, the seal hauled out on its skerry (it
// slips into the water at the horn and climbs back), a fishing boat working the mid water under its own
// lamp, and the cottage chimney's smoke.

// MARK: Spray

final class CoastSpray {
    struct Drop {
        var x: Float, y: Float
        var vx: Float, vy: Float
        var age: Float, life: Float
        /// Pixels per metre where it was thrown (its gravity, its size), and where it is out at sea.
        var pm: Float
        var X: Float, z: Float
        var mist: Bool
    }

    static let capacity = 900
    var drops: [Drop] = []
    var rng: SplitMix64
    private(set) var thrown = 0

    init(seed: UInt64) {
        rng = SplitMix64(seed: seed)
        drops.reserveCapacity(Self.capacity)
    }

    /// A breaker at column `x`, its water at row `y`, `z` metres out.
    func burst(x: Int, y: Int, z: Double, energy e: Double, cam: CoastCamera, wind: Double) {
        let pm = Float(cam.pxPerMeter(atZ: z))
        let X = Float(cam.worldX(Double(x) + 0.5, z: z))
        let heavy = rng.int(0, 1 + Int(e * 5))
        for _ in 0..<heavy where drops.count < Self.capacity {
            let up = Float(2 + rng.range(2, 9) * e * 1.4)
            drops.append(Drop(x: Float(x) + Float(rng.range(-0.5, 0.5)), y: Float(y) - 1,
                              vx: Float(rng.range(-1.6, 1.6) + wind * 1.5) * pm, vy: -up * pm,
                              age: 0, life: Float(rng.range(1.2, 2.4)), pm: pm, X: X, z: Float(z), mist: false))
            thrown += 1
        }
        if e > 0.18, rng.chance(min(0.85, e * 1.4)) {
            for _ in 0..<rng.int(1, 2 + Int(e * 3)) where drops.count < Self.capacity {
                let up = Float(rng.range(1.5, 6) * e * 1.6)
                drops.append(Drop(x: Float(x) + Float(rng.range(-1, 1)), y: Float(y) - Float(rng.range(0, 2)),
                                  vx: Float(rng.range(-0.8, 0.8) + wind * 2.4) * pm, vy: -up * pm,
                                  age: 0, life: Float(rng.range(1.8, 3.8)), pm: pm, X: X, z: Float(z), mist: true))
                thrown += 1
            }
        }
    }

    func update(dt: Double, wind: Double) {
        let h = Float(dt)
        let drag = Float(exp(-dt * 2.2)), slow = Float(exp(-dt * 0.4))
        let blow = Float(wind * 2.4) * (1 - drag)
        var i = 0
        while i < drops.count {
            var d = drops[i]
            d.age += h
            if d.mist {
                // Fine spray: slows, hangs, drifts off with the wind and thins away.
                d.vx = d.vx * drag + blow * d.pm
                d.vy = d.vy * drag + 1.1 * d.pm * h
            } else {
                d.vy += 9.8 * d.pm * h
                d.vx *= slow
            }
            d.x += d.vx * h
            d.y += d.vy * h
            if d.age >= d.life || !d.x.isFinite {
                drops[i] = drops[drops.count - 1]
                drops.removeLast()
            } else {
                drops[i] = d
                i += 1
            }
        }
    }

    func draw(into f: CoastFrame, beam: CoastBeam) {
        for d in drops {
            let x = Int(d.x), y = Int(d.y)
            guard x >= 0, y >= 0, x < f.width, y < f.height else { continue }
            let fade = 1 - d.age / d.life
            var ink: UInt8
            if d.mist {
                guard fade * 0.9 > CoastInk.bayer(x &+ Int(d.life * 7), y) else { continue }
                ink = fade > 0.55 ? CoastInk.foamDim : CoastInk.crest
            } else {
                ink = d.age < 0.45 ? CoastInk.foam : CoastInk.foamDim
            }
            let lit = beam.light(X: Double(d.X), z: Double(d.z))
            if lit > 0.02 {
                let lv = clamp(Int(Float(lit) * 3.4 + CoastInk.bayer(x, y) - 0.2), 0, 3)
                ink = CoastInk.litBy[lv][Int(ink)]
            }
            f.ink[y * f.width + x] = ink
            // A near, heavy drop is two pixels tall.
            if !d.mist, d.pm > 20, y + 1 < f.height { f.ink[(y + 1) * f.width + x] = ink }
        }
    }
}

// MARK: Gulls

final class CoastGulls {
    enum Mode { case wheeling, landing, perched, leaving }
    struct Gull {
        var mode: Mode
        var p: Vec2
        var v: Vec2
        /// Size for its distance: 0.6 far … 1.3 near.
        var scale: Double
        var orbitPhase: Double
        var orbitRate: Double
        var orbitRX: Double
        var orbitRY: Double
        var orbitLift: Double
        var flap: Double
        var gliding: Double
        var perch: Int
        var timer: Double
        /// Seconds until it answers the foghorn (negative: not called).
        var answerIn: Double
        /// It cannot hear the same blast twice.
        var heard: Int
        /// Seconds left of its alarm: hard flapping, a climb.
        var crying = 0.0
        var seed: UInt64
    }

    let cam: CoastCamera
    let land: CoastLand
    var rng: SplitMix64
    var gulls: [Gull] = []
    var taken: [Bool]
    let center: Vec2

    init(cam: CoastCamera, land: CoastLand, seed: UInt64) {
        self.cam = cam
        self.land = land
        rng = SplitMix64(seed: seed)
        taken = [Bool](repeating: false, count: land.perches.count)
        center = Vec2(land.towerX - 40 * cam.unit, Double(land.lampY) + 26 * cam.unit)
        let count = rng.int(6, 9)
        for _ in 0..<count {
            let g = Gull(mode: .wheeling, p: center, v: .zero, scale: rng.range(0.6, 1.25),
                         orbitPhase: rng.range(0, 2 * .pi), orbitRate: rng.range(0.16, 0.32) * (rng.chance(0.85) ? 1 : -1),
                         orbitRX: rng.range(45, 150) * cam.unit, orbitRY: rng.range(10, 34) * cam.unit,
                         orbitLift: rng.range(-30, 22) * cam.unit, flap: rng.range(0, 6), gliding: 0,
                         perch: -1, timer: rng.range(4, 20), answerIn: -1, heard: -1, seed: rng.next())
            gulls.append(g)
        }
        for i in gulls.indices {
            var g = gulls[i]
            g.p = orbitPoint(g, time: 0)
            gulls[i] = g
        }
    }

    func orbitPoint(_ g: Gull, time: Double) -> Vec2 {
        let a = g.orbitPhase
        let wob = Vec2(Noise.wander(time * 0.05, seed: g.seed) * 30, Noise.wander(time * 0.07, seed: g.seed &+ 1) * 12) * cam.unit
        return Vec2(center.x + cos(a) * g.orbitRX, center.y + g.orbitLift + sin(a) * g.orbitRY) + wob
    }

    /// The far half of its circle: behind the tower.
    func behind(_ g: Gull) -> Bool { g.mode == .wheeling && sin(g.orbitPhase) < 0 }

    var flying: Int { gulls.filter { $0.mode != .perched }.count }

    /// The horn sounds from `from`: every gull answers, the nearest first (sound takes its time).
    func startle(blast: Int, from: Vec2) {
        for i in gulls.indices where gulls[i].heard != blast {
            gulls[i].heard = blast
            gulls[i].answerIn = gulls[i].p.distance(to: from) / (150 * cam.unit) + rng.range(0.05, 0.5)
        }
    }

    func update(dt: Double, time: Double, night: Double, wind: Double, answer: (Vec2, Double) -> Void) {
        let u = cam.unit
        for i in gulls.indices {
            var g = gulls[i]
            g.timer -= dt
            if g.answerIn >= 0 {
                g.answerIn -= dt
                if g.answerIn < 0 {
                    answer(g.p, g.scale)
                    // A sitting gull lifts, cries and wheels a while.
                    if g.mode == .perched || g.mode == .landing {
                        if g.perch >= 0 { taken[g.perch] = false }
                        g.perch = -1
                        g.mode = .leaving
                        g.timer = rng.range(25, 50)
                        g.v = Vec2(rng.range(-1, 1), -1) * (30 * u)
                    } else {
                        g.timer = max(g.timer, rng.range(15, 30))
                        g.v += Vec2(rng.range(-22, 22), rng.range(-46, -26)) * u
                    }
                    g.crying = rng.range(2, 3.5)
                    g.flap = 0
                    g.gliding = 0
                }
            }
            switch g.mode {
            case .wheeling, .leaving:
                g.orbitPhase += dt * g.orbitRate * (1 + 0.3 * wind)
                let target = orbitPoint(g, time: time)
                let toward = target - g.p
                let pull = g.mode == .leaving ? 1.2 : 2.2
                g.v += (toward * pull - g.v) * approach(dt, 0.7)
                if g.mode == .leaving, toward.length < 8 * u { g.mode = .wheeling }
                // As the night deepens they go to roost.
                if g.timer <= 0 {
                    g.timer = rng.range(8, 24)
                    if night > 0.55, rng.chance(0.25 + 0.6 * (night - 0.55)), let k = freePerch() {
                        taken[k] = true
                        g.perch = k
                        g.mode = .landing
                    }
                }
            case .landing:
                let target = land.perches[g.perch] - Vec2(0, 1)
                let toward = target - g.p
                let dist = toward.length
                g.v += (toward.normalized * min(42 * u, dist * 2.2) - g.v) * approach(dt, 0.45)
                if dist < 1.2 {
                    g.mode = .perched
                    g.p = target
                    g.v = .zero
                    g.timer = rng.range(30, 120)
                }
            case .perched:
                // At dusk they lift again.
                if g.timer <= 0 {
                    g.timer = rng.range(20, 90)
                    if night < 0.4, rng.chance(0.5) {
                        if g.perch >= 0 { taken[g.perch] = false }
                        g.perch = -1
                        g.mode = .leaving
                        g.v = Vec2(rng.range(-1, 1), -1) * (25 * u)
                    }
                }
            }
            if g.mode != .perched {
                g.p += g.v * dt
                // Flap a few beats, then glide; faster beats climbing or crying.
                g.crying = max(0, g.crying - dt)
                if g.gliding > 0 {
                    g.gliding -= dt
                    g.flap += dt * 1.2
                } else {
                    g.flap += dt * (g.crying > 0 ? 13 : 7.5)
                    if g.crying <= 0, rng.chance(dt * 0.35) { g.gliding = rng.range(1, 3.5) }
                }
            } else {
                g.flap += dt * 0.6
            }
            gulls[i] = g
        }
    }

    private func freePerch() -> Int? {
        let free = taken.indices.filter { !taken[$0] }
        guard !free.isEmpty else { return nil }
        return free[rng.int(0, free.count - 1)]
    }

    func draw(into f: CoastFrame, beam: CoastBeam, time: Double) {
        let u = cam.unit
        for g in gulls {
            let x = Int(g.p.x), y = Int(g.p.y)
            let hidden = behind(g)
            func put(_ px: Int, _ py: Int, _ c: UInt8) {
                guard px >= 0, py >= 0, px < f.width, py < f.height else { return }
                let i = py * f.width + px
                if hidden, land.ink[i] != CoastLand.empty { return }
                f.ink[i] = c
            }
            // Lit as it crosses the beam near the tower's height; pale while it cries.
            var body = g.crying > 0 ? CoastInk.foam : CoastInk.foamDim
            let lamp = Double(land.lampY)
            if abs(g.p.y - lamp) < 30 * u {
                let z = land.lighthouseZ + (hidden ? 1 : -1) * g.orbitRY / max(0.01, u) * 0.6
                let X = cam.worldX(g.p.x, z: z)
                let lit = beam.light(X: X, z: z, lim: CoastBeam.gullLim)
                if lit > 0.15 { body = lit > 0.5 ? CoastInk.warm4 : CoastInk.warm3 }
            }
            if g.mode == .perched {
                // Sitting: a pale body, a head that turns now and then, a dark wingtip.
                let look = Noise.smooth(time * 0.13, seed: g.seed) > 0.5 ? 1 : -1
                put(x, y, body); put(x + look, y, body); put(x + look * 2, y - 1, body)
                put(x - look, y, CoastInk.iron)
                continue
            }
            let span = (4.5 + 4.5 * g.scale) * u
            let beat = sin(g.flap)
            let lift = g.gliding > 0 ? -0.18 * span : -beat * 0.34 * span
            let elbow = g.gliding > 0 ? -0.22 * span : -beat * 0.12 * span - 0.1 * span
            let b = Vec2(Double(x) + 0.5, Double(y) + 0.5)
            for wing in 0..<2 {
                let side = wing == 0 ? -1.0 : 1.0
                let e = b + Vec2(side * 0.28 * span, elbow)
                let t = b + Vec2(side * 0.52 * span, lift)
                let steps1 = max(1, Int(0.3 * span)), steps2 = max(1, Int(0.3 * span))
                for k in 0...steps1 {
                    let p = Vec2.lerp(b, e, Double(k) / Double(steps1))
                    put(Int(p.x), Int(p.y), body)
                }
                for k in 0...steps2 {
                    let p = Vec2.lerp(e, t, Double(k) / Double(steps2))
                    put(Int(p.x), Int(p.y), k >= steps2 - (g.scale > 0.9 ? 1 : 0) ? CoastInk.iron : body)
                }
            }
            put(x, y, body)
            if g.scale > 0.9 { put(x, y + 1, body) }
        }
    }
}

// MARK: Rain

final class CoastRain {
    struct Streak { var x: Float; var y: Float; var speed: Float; var len: Int; var near: Bool }
    static let count = 460
    var streaks: [Streak] = []
    var rng: SplitMix64
    let width: Int, height: Int

    init(cam: CoastCamera, seed: UInt64) {
        rng = SplitMix64(seed: seed)
        width = cam.width; height = cam.height
        let u = Float(cam.unit)
        for _ in 0..<Self.count {
            let near = rng.chance(0.35)
            streaks.append(Streak(x: Float(rng.range(0, Double(width))), y: Float(rng.range(0, Double(height))),
                                  speed: Float(near ? rng.range(240, 330) : rng.range(150, 210)) * u,
                                  len: max(2, Int(Float(near ? rng.range(4, 7) : rng.range(2, 4)) * u)), near: near))
        }
    }

    func update(dt: Double, wind: Double) {
        let h = Float(dt), slant = Float(0.15 + 0.35 * wind)
        for i in streaks.indices {
            var s = streaks[i]
            s.y += s.speed * h
            s.x += s.speed * slant * h
            if s.y > Float(height) + Float(s.len) {
                s.y -= Float(height) + Float(s.len) * 2
                s.x = Float(rng.range(-0.2, 1.0) * Double(width))
            }
            if s.x > Float(width) { s.x -= Float(width) }
            streaks[i] = s
        }
    }

    func draw(into f: CoastFrame, amount: Double, wind: Double) {
        let active = Int(Double(Self.count) * amount)
        guard active > 0 else { return }
        let slant = 0.15 + 0.35 * wind
        for s in streaks.prefix(active) {
            let ink = s.near ? CoastInk.cloudLit : CoastInk.fog2
            for k in 0..<s.len {
                let y = Int(s.y) - k
                let x = Int(Double(s.x) - Double(k) * slant)
                guard x >= 0, y >= 0, x < f.width, y < f.height else { continue }
                f.ink[y * f.width + x] = ink
            }
        }
    }
}

// MARK: Chimney smoke

final class CoastSmoke {
    struct Puff { var p: Vec2; var age: Double; var life: Double }
    var puffs: [Puff] = []
    var next = 0.0
    var rng: SplitMix64

    init(seed: UInt64) {
        rng = SplitMix64(seed: seed)
        puffs.reserveCapacity(24)
    }

    func update(dt: Double, from: Vec2, on: Bool, wind: Double, unit: Double) {
        for i in puffs.indices {
            puffs[i].age += dt
            puffs[i].p += Vec2(wind * 9 + 1.5, -4.5) * (unit * dt)
        }
        puffs.removeAll { $0.age >= $0.life }
        guard on else { return }
        next -= dt
        if next <= 0, puffs.count < 20 {
            next = rng.range(0.9, 1.8)
            puffs.append(Puff(p: from, age: 0, life: rng.range(6, 10)))
        }
    }

    func draw(into f: CoastFrame, unit: Double) {
        for p in puffs {
            let fade = 1 - p.age / p.life
            let r = (0.8 + 2.2 * p.age / p.life) * unit
            let ri = Int(r.rounded(.up))
            for dy in -ri...ri {
                for dx in -ri...ri where Double(dx * dx + dy * dy) <= r * r {
                    let x = Int(p.p.x) + dx, y = Int(p.p.y) + dy
                    guard fade * 0.8 > Double(CoastInk.bayer(x, y)) else { continue }
                    guard x >= 0, y >= 0, x < f.width, y < f.height else { continue }
                    let i = y * f.width + x
                    if f.ink[i] < CoastInk.starDim || f.ink[i] == CoastInk.cloudDark { f.ink[i] = CoastInk.fog1 }
                }
            }
        }
    }
}

// MARK: The seal

/// A seal hauled out on the skerry off the point: it lies there, lifts its head to look about, and at the
/// horn slips into the water with a splash, to climb back out a while after.
final class CoastSeal {
    enum Mode { case lying, looking, away, climbing }
    var mode = Mode.lying
    var timer: Double
    var rng: SplitMix64
    let spot: Vec2
    let unit: Double
    private(set) var dives = 0
    /// A dive this step (the scene throws the splash).
    var splashed = false

    init(spot: Vec2, unit: Double, seed: UInt64) {
        self.spot = spot
        self.unit = unit
        rng = SplitMix64(seed: seed)
        timer = rng.range(4, 12)
    }

    func dive() {
        guard mode == .lying || mode == .looking else { return }
        mode = .away
        timer = rng.range(22, 45)
        dives += 1
        splashed = true
    }

    func update(dt: Double) {
        timer -= dt
        guard timer <= 0 else { return }
        switch mode {
        case .lying: mode = .looking; timer = rng.range(2.5, 6)
        case .looking: mode = .lying; timer = rng.range(6, 22)
        case .away: mode = .climbing; timer = 1.6
        case .climbing: mode = .lying; timer = rng.range(5, 14)
        }
    }

    /// The seal, as a sprite (head toward the open sea): a dark outline, a body, the moon-lit back that
    /// makes it read against the dark rock, an eye; lying, or with its head up looking about. The bottom
    /// row sits on the rock.
    static let lying = [
        "..OOO........",
        ".OHHHOOOOOO..",
        "OEBHHHHHHHHO.",
        "OBBBBBBBBBBOO",
        ".OOOOOOOOOOOO",
    ]
    static let looking = [
        "OOO..........",
        "OHHO.........",
        "OEHO.OOOOOO..",
        ".OHHOHHHHHHO.",
        ".OBBBBBBBBBOO",
        "..OOOOOOOOOOO",
    ]
    /// The sprites as inks (0: none), built once.
    static let sprites: [[[UInt8]]] = [lying, looking].map { rows in
        rows.map { row in
            row.map { c -> UInt8 in
                switch c {
                case "O", "E": return CoastInk.iron
                // Paler than the rock it lies on, the wet back palest (both under the burn-in line).
                case "B": return CoastInk.tower
                case "H": return CoastInk.towerLit
                default: return 0
                }
            }
        }
    }

    func draw(into f: CoastFrame) {
        guard mode != .away else { return }
        let sprite = Self.sprites[mode == .looking ? 1 : 0]
        let k = max(1, Int(unit.rounded()))
        let rows = sprite.count, cols = sprite[0].count
        // Centred on the rock's top; climbing out, it sits two rows lower, half in the water.
        let x0 = Int(spot.x) - cols * k / 2
        let y0 = Int(spot.y) - (rows - 1) * k + (mode == .climbing ? 2 * k : 0)
        for (r, row) in sprite.enumerated() {
            for (c, ink) in row.enumerated() where ink != 0 {
                for yy in 0..<k { for xx in 0..<k { f.plot(x0 + c * k + xx, y0 + r * k + yy, ink) } }
            }
        }
    }
}

// MARK: The fishing boat

/// A small fishing boat working the mid water some nights: a dark hull with a pale gunwale, a wheelhouse
/// with a lit window, a mast lamp, riding the swell slowly across, its lamp's reflection broken below.
final class CoastTrawler {
    var x = 0.0
    var row = 0.0
    var speed = 0.0
    var out = false
    var wait: Double
    var rng: SplitMix64
    let cam: CoastCamera
    private(set) var trips = 0

    init(cam: CoastCamera, seed: UInt64) {
        self.cam = cam
        rng = SplitMix64(seed: seed)
        wait = rng.range(15, 70)
    }

    func update(dt: Double, limit: (Int) -> Int) {
        if out {
            x += speed * dt
            let edge = Double(min(cam.width, limit(Int(row)))) - 14 * cam.unit
            if x < -16 * cam.unit || (speed > 0 && x > edge) {
                if speed > 0, x <= Double(cam.width) { speed = -speed } else { out = false; wait = rng.range(60, 200) }
            }
        } else {
            wait -= dt
            if wait <= 0 {
                out = true
                trips += 1
                row = Double(cam.horizon) + Double(cam.height - cam.horizon) * rng.range(0.16, 0.34)
                speed = rng.range(3.2, 5.5) * cam.unit
                x = -14 * cam.unit
            }
        }
    }

    func draw(into f: CoastFrame, sea: CoastSea, time: Double) {
        guard out else { return }
        let u = cam.unit
        let z = cam.z(atRow: row)
        let s = sea.surface(X: cam.worldX(x, z: z), z: z)
        let pm = cam.pxPerMeter(atZ: z)
        let y = Int((row - s.height * pm).rounded())
        let k = max(1, Int(u.rounded()))
        let dir = speed >= 0 ? 1 : -1
        let x0 = Int(x)
        func px(_ dx: Int, _ dy: Int, _ c: UInt8) {
            for yy in 0..<k { for xx in 0..<k { f.plot(x0 + dir * dx * k + xx, y + dy * k + yy, c) } }
        }
        // Hull: a pale gunwale over a dark body, the bow raised.
        for dx in -6...6 { px(dx, -1, CoastInk.tower) }
        for dx in -5...5 { px(dx, 0, CoastInk.iron) }
        px(7, -2, CoastInk.tower); px(6, -2, CoastInk.tower)
        // Wheelhouse aft with a lit window; the mast and its lamp.
        for dx in -4 ... -1 { for dy in -5 ... -2 { px(dx, dy, CoastInk.towerDark) } }
        px(-3, -4, CoastInk.warm4); px(-2, -4, CoastInk.warm3)
        for dy in -9 ... -2 { px(2, dy, CoastInk.iron) }
        let lamp: UInt8 = Noise.smooth(time * 3, seed: 77) > 0.35 ? CoastInk.warm5 : CoastInk.warm4
        px(2, -10, lamp)
        px(1, -10, CoastInk.warm2); px(3, -10, CoastInk.warm2); px(2, -11, CoastInk.warm2)
        // The lamp on the water: a broken warm streak under the boat.
        let len = Int(9 * u)
        for dy in stride(from: 2, to: len, by: 1) {
            if Noise.hash(dy, Int(time * 5), 23) < 0.4 { continue }
            let wob = Int((sin(time * 2.3 + Double(dy)) * 1.4).rounded())
            f.plot(x0 + dir * 2 * k + wob, y + dy, dy < len / 2 ? CoastInk.warm3 : CoastInk.warm2)
        }
    }
}
