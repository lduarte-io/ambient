import Foundation

// What passes through: shooting stars (one now and then, a shower every so often, and one from wherever
// she clicks the sky), a comet on its long slow pass with a blue ion tail and a curved pink-gold dust tail
// streaming away from the sun, a little rocket puttering across with a flickering flame, stardust (the
// pointer's trail and the sparks of a click), and lightning in the giant's clouds. And (VX-1100) the
// rocket the secret clicks summon, a drawing of its own twice the passing one's length, lifting off from
// where she clicked.

/// A shooting star: a white head and a tail running gold, pink, violet.
struct PlanetsShootingStar {
    var start: Vec2
    var velocity: Vec2
    var age = 0.0
    var life: Double
    var length: Double

    var head: Vec2 { start + velocity * age }
}

/// One mote of stardust.
struct PlanetsMote {
    var p = Vec2.zero
    var v = Vec2.zero
    var age = 0.0
    var life = 0.0
    var ink: UInt8 = 0
}

/// A flash of lightning in the giant's clouds.
struct PlanetsFlash {
    let at: Vec2
    var age = 0.0
    let life: Double
    let big: Bool
    let seed: UInt64
}

/// The comet: a slow pass on a gentle curve.
struct PlanetsComet {
    var start: Vec2
    var velocity: Vec2
    var pull: Vec2
    var age = 0.0
    var life: Double
    var head: Vec2 { start + velocity * age + pull * (0.5 * age * age) }
    var heading: Vec2 { (velocity + pull * age).normalized }
}

/// The little rocket: across the sky with a bob, its flame flickering.
struct PlanetsRocket {
    var x: Double
    var y: Double
    let dir: Double          // +1 rightward, −1 leftward
    let speed: Double
    var age = 0.0
    let bob: Double
}

enum PlanetsSprites {
    /// The rocket, nose to the right, lit from above: W white, w its shaded underside, r red, R deep red,
    /// k the porthole's dark rim, c its glass, g the grey nozzle.
    static let rocket: [String] = [
        ".rR............",
        ".rrR...........",
        "..WWWWWWWWrr...",
        ".gWWWWkkWWWrrr.",
        ".gWWWkcckWWWRrr",
        ".gwwwwkkwwwRrR.",
        "..wwwwwwwwRR...",
        ".rrR...........",
        ".rR............",
    ]

    /// The rocket the secret clicks summon (VX-1100, R-U1-5): a drawing of its own, about twice the passing
    /// rocket's length (29 pixels to its 14), at the scene's native pixel in the same manner and inks —
    /// nose to the right, lit from above. Its body is the passing rocket's ice ramp, with the darkest step
    /// (D) along its underside; the nose an ogive cone, lit red over deep red, its seam to the body bowed
    /// as the small one's is; a round porthole, rim k, glass c, a glint of white (#); swept fins top and
    /// bottom; a bell nozzle in the passing rocket's grey (g), lit (p) above and dim (G) below.
    static let liftOff: [String] = [
        ".rR...........................",
        ".rrrR.........................",
        ".rrrrrR.......................",
        "..rrrrrrrR....................",
        "......WWWWWWWWWWWWWrrrrr......",
        ".....WWWWWWWWWWWWWWWrrrrrr....",
        ".pp..WWWWWWWkkkWWWWWWrrrrrrr..",
        ".gggpWWWWWWk#cckWWWWWrrrrrrrr.",
        ".ggggWWWWWWkccckWWWWWRrrrrrrrr",
        ".gggGwwwwwwkccckwwwwwRrrrrrRR.",
        ".GG..wwwwwwwkkkwwwwwwRrrrRRR..",
        ".....wwwwwwwwwwwwwwwRrrRRR....",
        "......DDDDDDDDDDDDDRRRRR......",
        "..rrrrrrrR....................",
        ".rrrrrR.......................",
        ".rrrR.........................",
        ".rR...........................",
    ]
    /// Its flame, four flickering frames of 7 × 5, the right-hand column against the nozzle's mouth
    /// (the drawing's column 0, rows 6…10): # white, o gold, h tangerine, l its deeper glow — the passing
    /// rocket's flame's inks, a flame its size.
    static let liftOffFlame: [[String]] = [
        ["......h", "....hoo", "..lho##", "....hoo", "......h"],
        [".......", ".....ho", "...lho#", ".....ho", "......."],
        ["....hhh", "..hoooo", "llho###", "..hoooo", "....hhh"],
        [".....hh", "...lhoo", ".lhoo##", "....hoo", ".....hh"],
    ]

    static func ink(_ ch: Character) -> UInt8 {
        switch ch {
        case "W": PlanetsInk.iceLit
        case "w": PlanetsInk.iceMid
        case "r": PlanetsInk.rocketRed
        case "R": PlanetsInk.spotMid
        case "k": PlanetsInk.night0
        case "c": PlanetsInk.cyan
        case "g": PlanetsInk.paleMid
        // The summoned rocket's (never in the passing rocket's drawing).
        case "D": PlanetsInk.iceDark
        case "#": PlanetsInk.white
        case "p": PlanetsInk.paleLit
        case "G": PlanetsInk.paleDim
        case "o": PlanetsInk.gold
        case "h": PlanetsInk.tanHi
        case "l": PlanetsInk.tanLit
        default: 0
        }
    }

    static let rocketCells: [UInt8] = rocket.flatMap { row in row.map(ink) }
    static let rocketW = rocket[0].count
    static let rocketH = rocket.count

    static let liftOffCells: [UInt8] = liftOff.flatMap { row in row.map(ink) }
    static let liftOffW = liftOff[0].count
    static let liftOffH = liftOff.count
    static let liftOffFlameCells: [[UInt8]] = liftOffFlame.map { f in f.flatMap { row in row.map(ink) } }
    static let liftOffFlameW = 7
    static let liftOffFlameH = 5
    /// The drawing's row the flame's top row sits beside.
    static let liftOffFlameRow = 6
}

final class PlanetsVisitors {
    let width: Int
    let height: Int
    let unit: Double

    /// Stardust's colours.
    static let dustInks: [UInt8] = [PlanetsInk.white, PlanetsInk.gold, PlanetsInk.pink, PlanetsInk.cyan]
    static let shootingCap = 18
    var shooting: [PlanetsShootingStar] = []
    static let moteCount = 160
    var motes = [PlanetsMote](repeating: PlanetsMote(), count: moteCount)
    var nextMote = 0
    static let flashCap = 8
    var flashes: [PlanetsFlash] = []
    var comet: PlanetsComet?
    var rocket: PlanetsRocket?

    /// A rocket the secret clicks summoned (VX-1100, `PlanetsSecret.swift`): a rocket of its own drawing,
    /// twice the passing one's length (`PlanetsSprites.liftOff`, R-U1-5), lifting off from where she clicked
    /// in a puff of stardust and gathering speed to two or three times the passing one's, a thick sparkling
    /// exhaust behind it, out across the wider side of the sky.
    struct LiftOff {
        var rocket: PlanetsRocket
        /// Its speed now, pixels a second (it gathers to `rocket.speed`).
        var v: Double
        /// Exhaust owed, in motes (a steady rate however the scene's time is sliced).
        var smoke = 0.0
    }
    /// At most two at once (a third takes the oldest's place): a storm of clicks stays bounded.
    static let liftOffCap = 2
    /// Seconds from its lift-off to full speed, and motes of exhaust a second (fitted to its size).
    static let liftOffSeconds = 1.2
    static let liftOffSmoke = 36.0
    /// The exhaust leaves from this far behind its middle (the end of its flame), ± `liftOffPlume` across.
    static let liftOffTail = 19.0
    static let liftOffPlume = 2.0
    /// It is gone once its middle is this far past the frame's edge (its flame's last pixel with it).
    static let liftOffGone = 24.0
    var liftOffs: [LiftOff] = []

    /// Counts, for the record and the tests.
    var shootingStars = 0
    var comets = 0
    var rockets = 0
    var lightning = 0
    var summonedRockets = 0

    init(size: PixelSize, unit: Double) {
        width = size.width
        height = size.height
        self.unit = max(0.2, unit)
        shooting.reserveCapacity(Self.shootingCap)
        flashes.reserveCapacity(Self.flashCap)
    }

    // MARK: Making them

    /// A shooting star from `p` heading `direction` (a unit vector).
    func shoot(from p: Vec2, direction: Vec2, dice: inout PlanetsDice, bright: Bool = true) {
        if shooting.count >= Self.shootingCap {
            // The oldest is hurried to its end.
            if let i = shooting.indices.max(by: { shooting[$0].age / shooting[$0].life < shooting[$1].age / shooting[$1].life }) {
                shooting.remove(at: i)
            }
        }
        let speed = dice.range(150, 230) * unit
        shooting.append(PlanetsShootingStar(start: p, velocity: direction * speed, life: dice.range(0.7, 1.15),
                                            length: dice.range(30, 50) * unit * (bright ? 1 : 0.7)))
        shootingStars += 1
    }

    /// A pinch of stardust at `p`.
    func burst(at p: Vec2, count: Int, speed: Double, dice: inout PlanetsDice) {
        for _ in 0..<count {
            let a = dice.range(0, 2 * Double.pi)
            let s = dice.range(0.3, 1) * speed * unit
            emit(PlanetsMote(p: p, v: Vec2.angle(a) * s, life: dice.range(0.5, 1.3), ink: Self.dustInks[dice.int(0, 3)]))
        }
    }

    func emit(_ m: PlanetsMote) {
        motes[nextMote] = m
        nextMote = (nextMote + 1) % Self.moteCount
    }

    func flash(at p: Vec2, big: Bool, dice: inout PlanetsDice) {
        if flashes.count >= Self.flashCap { flashes.removeFirst() }
        flashes.append(PlanetsFlash(at: p, life: big ? dice.range(0.55, 0.8) : dice.range(0.25, 0.45), big: big, seed: dice.next()))
        lightning += 1
    }

    /// A comet in from one side, across the upper sky.
    func launchComet(dice: inout PlanetsDice) {
        let w = Double(width), h = Double(height)
        let fromLeft = dice.chance(0.5)
        let y0 = h * dice.range(0.08, 0.4)
        let start = Vec2(fromLeft ? -40 * unit : w + 40 * unit, y0)
        let life = dice.range(80, 130)
        let across = (w + 80 * unit) / life
        let velocity = Vec2((fromLeft ? 1 : -1) * across, h * dice.range(-0.04, 0.12) / life)
        let pull = Vec2(0, h * dice.range(0.05, 0.18) / (life * life))
        comet = PlanetsComet(start: start, velocity: velocity, pull: pull, life: life)
        comets += 1
    }

    func launchRocket(dice: inout PlanetsDice) {
        let w = Double(width), h = Double(height)
        let dir: Double = dice.chance(0.5) ? 1 : -1
        rocket = PlanetsRocket(x: dir > 0 ? -12 : w + 12, y: h * dice.range(0.12, 0.88), dir: dir,
                               speed: dice.range(16, 24) * unit, bob: dice.range(0, 6))
        rockets += 1
    }

    /// A summoned rocket lifts off at `p` (VX-1100), heading for the wider side of the sky. Its bob starts
    /// level, so it sits exactly where she clicked as it goes; near the top or bottom edge it starts just
    /// far enough in that the whole of it, fins and bob, stays inside the frame. The puff it lifts off in
    /// is sized to its body.
    func summonRocket(at p: Vec2, dice: inout PlanetsDice) {
        let w = Double(width), h = Double(height)
        let dir: Double = p.x < w / 2 ? 1 : -1
        let m = Double(PlanetsSprites.liftOffH / 2) + 1 + 2.2 * unit
        let at = Vec2(clamp(p.x, 0, w), clamp(p.y, min(m, h / 2), max(h / 2, h - m)))
        let r = PlanetsRocket(x: at.x, y: at.y, dir: dir, speed: dice.range(52, 64) * unit,
                              bob: dice.chance(0.5) ? 0 : Double.pi)
        if liftOffs.count >= Self.liftOffCap { liftOffs.removeFirst() }
        liftOffs.append(LiftOff(rocket: r, v: r.speed * 0.15))
        burst(at: at, count: 28, speed: 36, dice: &dice)
        summonedRockets += 1
    }

    /// The summoned rockets' time (nothing to do, and nothing done, while there are none).
    func updateLiftOffs(dt: Double, dice: inout PlanetsDice) {
        guard !liftOffs.isEmpty else { return }
        for i in liftOffs.indices {
            var s = liftOffs[i]
            s.rocket.age += dt
            s.v = min(s.rocket.speed, s.v + s.rocket.speed * dt / Self.liftOffSeconds)
            s.rocket.x += s.rocket.dir * s.v * dt
            s.smoke += dt * Self.liftOffSmoke
            while s.smoke >= 1 {
                s.smoke -= 1
                let r = s.rocket
                let tail = Vec2(r.x - r.dir * Self.liftOffTail,
                                r.y + rocketBob(r) + dice.range(-Self.liftOffPlume, Self.liftOffPlume))
                // The passing rocket's gold and tangerine, and now and then a mote of stardust.
                let k = dice.int(0, 7)
                let ink = k < 4 ? PlanetsInk.gold : k < 6 ? PlanetsInk.tanHi : Self.dustInks[k == 6 ? 0 : 2]
                emit(PlanetsMote(p: tail, v: Vec2(-r.dir * dice.range(8, 20), dice.range(-5, 5)) * unit,
                                 life: dice.range(0.7, 1.5), ink: ink))
            }
            liftOffs[i] = s
        }
        let w = Double(width), gone = Self.liftOffGone
        liftOffs.removeAll { ($0.rocket.dir > 0 && $0.rocket.x > w + gone) || ($0.rocket.dir < 0 && $0.rocket.x < -gone) }
    }

    // MARK: Time

    func update(dt: Double, dice: inout PlanetsDice) {
        for i in shooting.indices { shooting[i].age += dt }
        shooting.removeAll { $0.age >= $0.life }
        for i in motes.indices where motes[i].life > 0 {
            motes[i].age += dt
            motes[i].p += motes[i].v * dt
            motes[i].v = motes[i].v * exp(-dt * 1.6)
            if motes[i].age >= motes[i].life { motes[i].life = 0 }
        }
        for i in flashes.indices { flashes[i].age += dt }
        flashes.removeAll { $0.age >= $0.life }
        if var c = comet {
            c.age += dt
            comet = c.age >= c.life ? nil : c
        }
        if var r = rocket {
            r.age += dt
            r.x += r.dir * r.speed * dt
            // A puff of exhaust behind it, every so often.
            if dice.chance(min(1, dt * 9)) {
                let tail = Vec2(r.x - r.dir * 9, r.y + rocketBob(r))
                emit(PlanetsMote(p: tail, v: Vec2(-r.dir * dice.range(4, 10), dice.range(-3, 3)) * unit,
                                 life: dice.range(0.6, 1.2), ink: dice.chance(0.5) ? PlanetsInk.gold : PlanetsInk.tanHi))
            }
            let w = Double(width)
            rocket = (r.dir > 0 && r.x > w + 20) || (r.dir < 0 && r.x < -20) ? nil : r
        }
    }

    func rocketBob(_ r: PlanetsRocket) -> Double { sin(r.age * 1.3 + r.bob) * 2.2 * unit }

    // MARK: Drawing

    /// The far things: shooting stars and the comet (the giant passes in front of them).
    func drawFar(into c: PlanetsCanvas, time: Double, sunAway: Vec2) {
        if let comet { drawComet(c, comet, time: time, away: sunAway) }
        for s in shooting { drawShootingStar(c, s) }
    }

    /// The near things: the rocket, the stardust.
    func drawNear(into c: PlanetsCanvas, time: Double) {
        if let r = rocket { drawRocket(c, r, time: time) }
        for s in liftOffs { drawLiftOff(c, s.rocket, time: time) }
        for m in motes where m.life > 0 {
            let f = m.age / m.life
            let ink: UInt8 = f < 0.5 ? m.ink : f < 0.8 ? PlanetsInk.starMid : PlanetsInk.starDim
            c.plot(ifloor(m.p.x), ifloor(m.p.y), ink)
        }
    }

    private func drawShootingStar(_ c: PlanetsCanvas, _ s: PlanetsShootingStar) {
        let head = s.head
        let dir = s.velocity.normalized
        // The tail grows in its first moments and the whole streak thins away at the end.
        let grow = min(1, s.age / 0.18)
        let end = max(0, 1 - max(0, s.age - (s.life - 0.3)) / 0.3)
        let len = s.length * grow
        let steps = max(1, Int(len.rounded(.up)))
        for k in 0...steps {
            let t = Double(k) / Double(max(1, steps))
            let p = head - dir * (t * len)
            let x = ifloor(p.x), y = ifloor(p.y)
            // Thinner towards the tail: skip pixels by the dither as it goes.
            let keep = (1 - t) * end
            guard keep > PlanetsDither.at(x, y) * 0.9 else { continue }
            let ink: UInt8 = t < 0.08 ? PlanetsInk.white : t < 0.3 ? PlanetsInk.gold : t < 0.6 ? PlanetsInk.pink : PlanetsInk.nebV5
            c.plot(x, y, ink)
        }
        if end > 0.5 {
            let x = ifloor(head.x), y = ifloor(head.y)
            c.plot(x, y, PlanetsInk.white)
            c.plot(x + (dir.x > 0 ? 1 : -1), y, PlanetsInk.white)
        }
    }

    private func drawComet(_ c: PlanetsCanvas, _ k: PlanetsComet, time: Double, away: Vec2) {
        let head = k.head
        let u = unit
        // Fade in and out at the ends of its pass.
        let presence = min(1, min(k.age / 8, (k.life - k.age) / 8))
        guard presence > 0 else { return }
        let back = k.heading * -1
        // The dust tail: a broad fan curving back along its path, gold by the head, then pink, rose and
        // violet, thinning to a dither at its edges and its end, shimmering as it goes.
        let dustLen = 118 * u * presence
        let dSteps = max(1, Int(dustLen))
        for s in 0...dSteps {
            let t = Double(s) / Double(dSteps)
            let dir = (away + back * (0.8 * t)).normalized
            let spine = head + dir * (t * dustLen)
            let width = 1.2 + t * 9 * u
            let half = Int(width.rounded(.up))
            let across = dir.perpendicular
            for w in -half...half {
                let q = spine + across * Double(w)
                let x = ifloor(q.x), y = ifloor(q.y)
                let edge = abs(Double(w)) / max(1, width)
                let shimmer = Noise.smooth(Double(s) * 0.22 - time * 1.4, Double(w) * 0.5 + 9, seed: 77)
                let density = (1 - t * 0.85) * (1 - edge * edge) * (0.55 + 0.65 * shimmer)
                guard density > PlanetsDither.at(x, y) * 0.8 else { continue }
                let ink: UInt8 = density > 0.82 && t < 0.25 ? PlanetsInk.gold
                    : density > 0.6 ? PlanetsInk.pink : density > 0.4 ? PlanetsInk.roseLit
                    : density > 0.24 ? PlanetsInk.nebV5 : PlanetsInk.nebV4
                c.plot(x, y, ink)
            }
        }
        // The ion tail: straight away from the sun, thin, blue and flickering.
        let ionLen = 150 * u * presence
        let iSteps = max(1, Int(ionLen))
        let across = away.perpendicular
        for s in 0...iSteps {
            let t = Double(s) / Double(iSteps)
            let p = head + away * (t * ionLen)
            let x = ifloor(p.x), y = ifloor(p.y)
            let flick = Noise.smooth(Double(s) * 0.12 - time * 2.4, 3.3, seed: 91)
            let density = (1 - t) * (0.6 + 0.7 * flick)
            guard density > PlanetsDither.at(x, y) * 0.7 else { continue }
            c.plot(x, y, density > 0.75 ? PlanetsInk.cyan : density > 0.4 ? PlanetsInk.cometBlue : PlanetsInk.cometDeep)
            if t < 0.3 {
                let q = p + across * 1.2
                c.plot(ifloor(q.x), ifloor(q.y), density > 0.6 ? PlanetsInk.cometBlue : PlanetsInk.cometDeep)
            }
        }
        // The head: a white core in a cyan coma in a dithered blue halo.
        let r = max(1.5, 2.4 * u)
        let halo = r + 2.5 * u
        let hx0 = ifloor(head.x - halo), hx1 = ifloor(head.x + halo)
        let hy0 = ifloor(head.y - halo), hy1 = ifloor(head.y + halo)
        for y in hy0...hy1 {
            for x in hx0...hx1 {
                let dx = Double(x) + 0.5 - head.x, dy = Double(y) + 0.5 - head.y
                let d = (dx * dx + dy * dy).squareRoot()
                if d <= r * 0.55 { c.plot(x, y, PlanetsInk.white) }
                else if d <= r { c.plot(x, y, PlanetsInk.cyan) }
                else if d <= halo, (1 - (d - r) / (halo - r)) > PlanetsDither.at(x, y) { c.plot(x, y, PlanetsInk.cometBlue) }
            }
        }
        c.plot(ifloor(head.x), ifloor(head.y), PlanetsInk.white)
    }

    private func drawRocket(_ c: PlanetsCanvas, _ r: PlanetsRocket, time: Double) {
        let w = PlanetsSprites.rocketW, h = PlanetsSprites.rocketH
        let ox = Int(r.x.rounded(.down)) - w / 2
        let oy = Int((r.y + rocketBob(r)).rounded(.down)) - h / 2
        let cells = PlanetsSprites.rocketCells
        for y in 0..<h {
            for x in 0..<w {
                let ink = cells[y * w + x]
                guard ink != 0 else { continue }
                let sx = r.dir > 0 ? x : w - 1 - x
                c.plot(ox + sx, oy + y, ink)
            }
        }
        // The flame: three to five flickering pixels behind the nozzle.
        let flick = Int((time * 14).truncatingRemainder(dividingBy: 4).rounded(.down)) & 3
        let fx = r.dir > 0 ? ox : ox + w - 1
        let step = r.dir > 0 ? -1 : 1
        let fy = oy + h / 2
        c.plot(fx, fy, PlanetsInk.white)
        c.plot(fx + step, fy, PlanetsInk.gold)
        c.plot(fx + 2 * step, fy, flick < 2 ? PlanetsInk.tanHi : PlanetsInk.gold)
        if flick != 1 { c.plot(fx + 3 * step, fy, PlanetsInk.tanLit) }
        if flick == 0 || flick == 2 { c.plot(fx + step, fy - 1, PlanetsInk.tanHi); c.plot(fx + step, fy + 1, PlanetsInk.tanHi) }
    }

    /// A summoned rocket: its own drawing (turned to fly left when it must) and its own flame, flickering
    /// on the passing rocket's beat, out of the nozzle's mouth.
    private func drawLiftOff(_ c: PlanetsCanvas, _ r: PlanetsRocket, time: Double) {
        let w = PlanetsSprites.liftOffW, h = PlanetsSprites.liftOffH
        let ox = Int(r.x.rounded(.down)) - w / 2
        let oy = Int((r.y + rocketBob(r)).rounded(.down)) - h / 2
        let cells = PlanetsSprites.liftOffCells
        for y in 0..<h {
            for x in 0..<w {
                let ink = cells[y * w + x]
                guard ink != 0 else { continue }
                c.plot(ox + (r.dir > 0 ? x : w - 1 - x), oy + y, ink)
            }
        }
        let flick = Int((time * 14).truncatingRemainder(dividingBy: 4).rounded(.down)) & 3
        let flame = PlanetsSprites.liftOffFlameCells[flick]
        let fw = PlanetsSprites.liftOffFlameW, fy = oy + PlanetsSprites.liftOffFlameRow
        for y in 0..<PlanetsSprites.liftOffFlameH {
            for x in 0..<fw {
                let ink = flame[y * fw + x]
                guard ink != 0 else { continue }
                let col = x - (fw - 1) // the drawing's columns −6…0, behind the nozzle
                c.plot(ox + (r.dir > 0 ? col : w - 1 - col), fy + y, ink)
            }
        }
    }

    /// Lightning over the giant's face, only where the face shows.
    func drawFlashes(into c: PlanetsCanvas, giant: PlanetsGiant) {
        for f in flashes {
            let t = f.age / f.life
            // Two or three flickers.
            let on = Int((f.age * 22).rounded(.down)) % 3 != 1 || t < 0.2
            guard on else { continue }
            let glowR = (f.big ? 14 : 5) * unit * (1 - 0.4 * t)
            let x0 = ifloor(f.at.x - glowR), x1 = ifloor(f.at.x + glowR)
            let y0 = ifloor(f.at.y - glowR), y1 = ifloor(f.at.y + glowR)
            for y in y0...y1 {
                for x in x0...x1 where giant.faceShows(x, y) {
                    let dx = Double(x) + 0.5 - f.at.x, dy = Double(y) + 0.5 - f.at.y
                    let d = (dx * dx + dy * dy).squareRoot() / glowR
                    guard d < 1 else { continue }
                    let v = (1 - d) * (1 - t)
                    if v > PlanetsDither.at(x, y) * 0.9 {
                        c.plot(x, y, v > 0.55 ? PlanetsInk.cyan : v > 0.3 ? PlanetsInk.iceMid : PlanetsInk.paleMid)
                    }
                }
            }
            // The bolt: a jagged white line through the glow.
            guard t < 0.7 else { continue }
            var dice = PlanetsDice(seed: f.seed)
            var p = f.at + Vec2(dice.range(-1, 1), -glowR * 0.6)
            let segs = f.big ? 5 : 3
            for _ in 0..<segs {
                let q = p + Vec2(dice.range(-2.5, 2.5) * unit, glowR * 1.2 / Double(segs))
                let d = q - p
                let steps = max(1, Int(max(abs(d.x), abs(d.y)).rounded(.up)))
                for k in 0...steps {
                    let s = p + d * (Double(k) / Double(steps))
                    let x = ifloor(s.x), y = ifloor(s.y)
                    if giant.faceShows(x, y) { c.plot(x, y, PlanetsInk.white) }
                }
                p = q
            }
        }
    }
}

extension PlanetsCanvas {
    func disc(center c: Vec2, radius r: Double, _ ink: UInt8) {
        guard r >= 0, c.isFinite else { return }
        let ya = max(0, ifloor(c.y - r)), yb = min(height - 1, ifloor(c.y + r))
        let xa = max(0, ifloor(c.x - r)), xb = min(width - 1, ifloor(c.x + r))
        guard ya <= yb, xa <= xb else { return }
        let r2 = r * r
        for y in ya...yb {
            let dy = Double(y) + 0.5 - c.y
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.x
                if dx * dx + dy * dy <= r2 { px[y * width + x] = ink }
            }
        }
    }

    func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ ink: UInt8) {
        for yy in y..<(y + h) { for xx in x..<(x + w) { plot(xx, yy, ink) } }
    }
}
