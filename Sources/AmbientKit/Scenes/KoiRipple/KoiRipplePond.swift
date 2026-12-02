import Foundation

// SCENE — the koi pond you can touch. It is the `koi` pond itself (a `KoiPond` it owns and steps: the
// same koi, water, pads and leaves, built from the same seed), plus the things a hand does to a pond:
//
//   · a click drops a stone — a splash, a train of rings that rock the lilypads and push the leaves;
//     koi within reach dart away and dive, wait, then come back up to circle the spot;
//   · a moving pointer is a water strider skating the surface, a pair of tiny rings at every stroke;
//   · a pointer at rest is a strider at rest, and koi take it for food: they come over, hover with
//     their noses at it and lunge — it hops aside — until they lose interest, or it skates away.
//
// Left alone it is not the `koi` scene either: now and then a strider comes skating in by itself and
// settles (and the koi go to see), and once in a long while something drops in from a tree.
//
// A hand may click as fast as it likes (VX-1035): every click throws its stone. When the water holds
// as many rings as it can show, the oldest give way by fading out — none vanishes mid-ring — and the
// splashes and droplets make room the same way. A koi that has fled once keeps low and wary while the
// stones keep coming, and only a splash close by sends it off again; a later splash never holds back a
// koi about to bolt.
//
// The koi are steered from outside: after the pond's own step this scene turns a koi's heading, pulls
// its depth and sets its mode, all through the state the pond already keeps. Nothing under `Scenes/Koi/`
// is changed, so `koi` stays as it was.

public final class KoiRipplePond: AmbientScene {
    public static let name = "koi-ripple"
    public static let summary = "The koi pond you can touch: click for ripples, rest the pointer and the koi come nosing"

    /// What a koi currently makes of the hand.
    struct Mind {
        enum State { case calm, startled, fleeing, wary, curious, lured, nosing }
        var state = State.calm
        var timer = 0.0
        var focus = Vec2.zero
        var orbit = 1.0
        /// 0 timid … 1 bold: how soon it comes back, how close it circles, how readily it is lured.
        let boldness: Double
        var closeness = 0.0
        var ignoreLureUntil = 0.0
        var lunge = 0.0
        var wasGulped = false
    }

    /// A lilypad rocking on a passing ring: a damped sway added on top of the pond's own drift.
    struct Rock {
        var dir = Vec2.zero
        var amp = 0.0
        var twist = 0.0
        var age = 0.0
        var active = false

        func offset(_ t: Double) -> Vec2 { dir * (amp * exp(-t / 1.1) * sin(2 * .pi * 0.85 * t)) }
        func turn(_ t: Double) -> Double { twist * exp(-t / 1.3) * sin(2 * .pi * 0.7 * t) }
    }

    struct Splash {
        var center: Vec2
        var age = 0.0
        var drift: Vec2
        static let life = 1.5
    }

    struct Droplet {
        var position: Vec2
        var velocity: Vec2
        var age = 0.0
        let life: Double
    }

    let pond: KoiPond
    let size: PixelSize
    let bounds: Vec2
    let unit: Double
    var rng: SplitMix64
    var minds: [Mind]
    var rocks: [Rock]
    var waves: [StoneWave] = []
    var splashes: [Splash] = []
    var droplets: [Droplet] = []
    var strider = Strider()
    var lureAge = 0.0
    var lastLure: Vec2?
    /// Seconds since the hand last did anything; the pond's own visitors wait for quiet.
    var sinceHand = 1e6
    /// A strider that came by itself: the points it means to skate through, last one its resting place.
    var visitPath: [Vec2] = []
    var visitPause = 0.0
    var nextVisit: Double
    var nextFall: Double
    private let painter: WavePainter
    private var order: [Int]

    /// The rings that run their course at once (a click's three among them); past it the oldest fade out.
    static let standingWaves = 18
    /// Lilypads ring back only while fewer than this run.
    static let echoWaves = 24
    /// Every ring, fading ones too: past it the faintest of the fading go.
    static let maxWaves = 40
    static let maxSplashes = 24
    static let maxDroplets = 40
    /// The hand's small rings (a strider's strokes, droplets landing, a koi bolting) are added to the
    /// pond's own only while it holds fewer than this.
    static let rippleRoom = 96

    var fleeReach: Double { 105 * unit }
    var lureReach: Double { 0.5 * bounds.x }

    /// Where koi think there is food: a strider that has settled.
    var lure: Vec2? {
        strider.present && !strider.leaving && strider.calmFor > 0.9 ? strider.place : nil
    }

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        pond = KoiPond(size: size, seed: seed)
        bounds = pond.bounds
        unit = pond.unit
        rng = SplitMix64(seed: seed ^ 0x5249_5050_4C45)
        var r = rng
        minds = pond.koi.map { _ in Mind(boldness: r.unit()) }
        rng = r
        rocks = Array(repeating: Rock(), count: pond.pads.count)
        nextVisit = rng.range(40, 110)
        nextFall = rng.range(150, 380)
        painter = WavePainter(size: size)
        order = Array(pond.koi.indices)
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        sinceHand = 0
        visitPath.removeAll()   // a strider that came by itself is the hand's from now on
        if !strider.present || strider.leaving {
            // A fresh strider lands where the pointer is.
            strider = Strider()
            strider.present = true
            strider.position = p
            strider.strokeFrom = p
            strider.target = p
            strider.lastTarget = p
            strider.heading = rng.range(0, 2 * .pi)
            addRipple(Ripple(center: p, life: 1.4, speed: 6 * unit, strength: 0.5, rings: 1))
            return
        }
        if p.distance(to: strider.target) > 0.4 { strider.stillFor = 0 }
        strider.target = p
    }

    public func pointerLeft() {
        // The pointer went still or left: the strider rests where it is. It leaves by itself, later.
        guard strider.present, !strider.leaving, visitPath.isEmpty else { return }
        strider.target = strider.position
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        pointerMoved(x: p.x, y: p.y)
        dropStone(at: p, weight: 1)
        // The strider is flung aside by the splash, and skates back.
        strider.knock += Vec2.angle(rng.range(0, 2 * .pi)) * (9 * unit)
        strider.calmFor = 0
    }

    // MARK: A stone

    func dropStone(at p: Vec2, weight: Double) {
        // Keep the water readable (and the frame cheap) however fast the clicking: the oldest rings give way.
        makeRoomForWaves(3)
        let u = unit
        waves.append(StoneWave(center: p, age: 0, life: 6.2, startRadius: 0, reach: 185 * u * weight,
                               amp: weight, wavelength: 9.5 * u, crests: 4, spread: 120 * u, pushes: true))
        waves.append(StoneWave(center: p, age: -0.95, life: 4.6, startRadius: 0, reach: 110 * u * weight,
                               amp: 0.6 * weight, wavelength: 8.5 * u, crests: 2, spread: 90 * u, pushes: false))
        waves.append(StoneWave(center: p, age: -1.9, life: 3.4, startRadius: 0, reach: 62 * u * weight,
                               amp: 0.4 * weight, wavelength: 8 * u, crests: 1, spread: 70 * u, pushes: false))
        splashes.append(Splash(center: p, drift: Vec2.angle(rng.range(0, 2 * .pi)) * (1.5 * u)))
        // The oldest stones have sunk nearly from sight by now.
        if splashes.count > Self.maxSplashes { splashes.removeFirst(splashes.count - Self.maxSplashes) }
        let drops = rng.int(5, 8)
        // The oldest droplets are nearly down.
        if droplets.count + drops > Self.maxDroplets { droplets.removeFirst(min(droplets.count, droplets.count + drops - Self.maxDroplets)) }
        for _ in 0..<drops {
            let dir = Vec2.angle(rng.range(0, 2 * .pi))
            droplets.append(Droplet(position: p + dir * (2 * u), velocity: dir * (rng.range(22, 60) * u * weight),
                                    life: rng.range(0.28, 0.6)))
        }
        frighten(from: p, weight: weight)
    }

    /// Room for `n` more rings: past `standingWaves` the oldest running rings fade out (one not yet
    /// left goes at once — it was never seen); past `maxWaves` the faintest of the fading go.
    func makeRoomForWaves(_ n: Int) {
        var standing = waves.reduce(0) { $0 + ($1.retire.isInfinite ? 1 : 0) }
        for i in waves.indices where standing + n > Self.standingWaves && waves[i].retire.isInfinite {
            waves[i].retire = waves[i].age > 0 ? StoneWave.retireTime : 0
            standing -= 1
        }
        waves.removeAll { $0.retire <= 0 }
        while waves.count + n > Self.maxWaves,
              let k = waves.indices.filter({ waves[$0].retire.isFinite }).min(by: { waves[$0].retire < waves[$1].retire }) {
            waves.remove(at: k)
        }
    }

    /// One of the hand's small rings, while the pond has room for it.
    func addRipple(_ r: Ripple) {
        if pond.ripples.count < Self.rippleRoom { pond.ripples.append(r) }
    }

    func frighten(from p: Vec2, weight: Double) {
        for i in pond.koi.indices {
            let k = pond.koi[i]
            let dist = min(k.head.distance(to: p), k.middle.distance(to: p))
            let reach = fleeReach * weight * (1 - 0.45 * k.depth)
            if dist < reach {
                // The nearest go first; the rest a beat behind.
                let start = 0.02 + 0.2 * (dist / reach) + rng.range(0, 0.06)
                switch minds[i].state {
                case .startled:
                    // About to bolt: a later splash never holds it back, and it bolts from the newest.
                    minds[i].timer = min(minds[i].timer, start)
                    minds[i].closeness = max(minds[i].closeness, 1 - dist / reach)
                    minds[i].focus = p
                case .fleeing:
                    // Already away: it runs from the newest splash too.
                    minds[i].focus = p
                case .wary where dist > 0.45 * reach:
                    // It has fled once and is keeping low; a splash that is not close keeps it down longer.
                    minds[i].focus = p
                    minds[i].timer = max(minds[i].timer, 2.2 + 3.5 * (1 - minds[i].boldness))
                default:
                    minds[i].state = .startled
                    minds[i].closeness = 1 - dist / reach
                    minds[i].timer = start
                    minds[i].focus = p
                }
            } else if dist < reach * 2.3, minds[i].state == .calm || minds[i].state == .curious
                        || minds[i].state == .lured || minds[i].state == .nosing {
                // Further off: it notices, waits for the water to settle, and comes to look.
                minds[i].state = .wary
                minds[i].timer = 1.5 + dist / (40 * unit) + rng.range(0, 2.5) + 3 * (1 - minds[i].boldness)
                minds[i].focus = p
                if k.mode == .pause { k.mode = .cruise; k.modeLeft = 8 }
            }
        }
    }

    // MARK: Update

    public func update(dt: Double) {
        pond.update(dt: dt)
        if minds.count != pond.koi.count { minds = pond.koi.map { _ in Mind(boldness: 0.5) } }
        if rocks.count != pond.pads.count { rocks = Array(repeating: Rock(), count: pond.pads.count) }

        sinceHand += dt
        updateVisitors(dt)
        updateStrider(dt)
        updateWaves(dt)
        updateRocks(dt)
        updateSplashes(dt)
        noticeLure(dt)
        for i in pond.koi.indices { think(i, dt) }
    }

    /// The pond's own events, while the hand is away: a strider skating in to rest, something falling in.
    func updateVisitors(_ dt: Double) {
        if !visitPath.isEmpty, strider.present, !strider.leaving {
            // Lead the strider along its path at a skate, with a breather at each turn.
            if visitPause > 0 {
                visitPause -= dt
            } else {
                let goal = visitPath[0]
                let gap = goal - strider.target
                let stride = 95 * unit * dt
                strider.stillFor = 0
                if gap.length <= stride {
                    strider.target = goal
                    visitPath.removeFirst()
                    visitPause = visitPath.isEmpty ? 0 : rng.range(0.4, 2.2)
                } else {
                    strider.target += gap.normalized * stride
                }
            }
        } else if !visitPath.isEmpty {
            visitPath.removeAll()
        }
        guard sinceHand > 45 else { return }
        if !strider.present {
            nextVisit -= dt
            if nextVisit <= 0 {
                nextVisit = rng.range(110, 260)
                beginVisit()
            }
        }
        nextFall -= dt
        if nextFall <= 0 {
            nextFall = rng.range(240, 560)
            let p = Vec2(rng.range(0.14, 0.86) * bounds.x, rng.range(0.14, 0.86) * bounds.y)
            if !pond.pads.contains(where: { $0.position.distance(to: p) < $0.radius + 3 }) {
                dropStone(at: p, weight: rng.range(0.55, 0.8))
            }
        }
    }

    func beginVisit() {
        // In over a random edge, a turn or two across open water, then a place to sit.
        let m = 12 * unit
        let along = rng.range(0.15, 0.85)
        let entry: Vec2
        switch rng.int(0, 3) {
        case 0: entry = Vec2(-m, along * bounds.y)
        case 1: entry = Vec2(bounds.x + m, along * bounds.y)
        case 2: entry = Vec2(along * bounds.x, -m)
        default: entry = Vec2(along * bounds.x, bounds.y + m)
        }
        strider = Strider()
        strider.present = true
        strider.position = entry
        strider.strokeFrom = entry
        strider.target = entry
        strider.lastTarget = entry
        visitPath.removeAll()
        for _ in 0..<rng.int(2, 3) {
            visitPath.append(Vec2(rng.range(0.14, 0.86) * bounds.x, rng.range(0.16, 0.84) * bounds.y))
        }
        strider.heading = (visitPath[0] - entry).heading
        visitPause = 0
    }

    func updateStrider(_ dt: Double) {
        guard strider.present else { return }
        if let (a, b) = strider.update(dt, unit: unit, rng: &rng) {
            let resting = a == b
            addRipple(Ripple(center: a, life: resting ? 1.5 : 1.1, speed: (resting ? 5 : 4.5) * unit,
                             strength: resting ? 0.36 : 0.46, rings: 1))
            if !resting {
                addRipple(Ripple(center: b, life: 1.1, speed: 4.5 * unit, strength: 0.46, rings: 1))
            }
        }
        if !strider.leaving, strider.stillFor > 38 || strider.dodges >= 5 {
            // Enough: off the nearest edge.
            strider.leaving = true
            let p = strider.place
            strider.position = p
            strider.knock = .zero
            let exits = [Vec2(-14 * unit, p.y), Vec2(bounds.x + 14 * unit, p.y),
                         Vec2(p.x, -14 * unit), Vec2(p.x, bounds.y + 14 * unit)]
            let nearest = exits.min { $0.distance(to: p) < $1.distance(to: p) } ?? exits[0]
            strider.perch = .zero
            strider.target = nearest + Vec2.angle(rng.range(0, 2 * .pi)) * (20 * unit)
            strider.target.x = nearest.x == p.x ? strider.target.x : nearest.x
            strider.target.y = nearest.y == p.y ? strider.target.y : nearest.y
        }
        if strider.leaving {
            let p = strider.position, m = 10 * unit
            if p.x < -m || p.y < -m || p.x > bounds.x + m || p.y > bounds.y + m { strider.present = false }
        }
    }

    func updateWaves(_ dt: Double) {
        var standing = waves.reduce(0) { $0 + ($1.retire.isInfinite ? 1 : 0) }
        for i in waves.indices {
            let before = waves[i].front
            let wasWaiting = waves[i].age <= 0
            waves[i].age += dt
            if waves[i].retire.isFinite { waves[i].retire -= dt }
            guard waves[i].age > 0 else { continue }
            let wave = waves[i]
            guard wave.pushes else { continue }
            let after = wave.front
            let force = wave.strength
            guard force > 0.04 else { continue }
            let from = wasWaiting ? -1 : before
            // Lilypads the front has just reached rock, are shoved a little, and send a ring of their own.
            for p in pond.pads.indices {
                let pad = pond.pads[p]
                let d = pad.position - wave.center
                let dist = d.length
                guard dist > from, dist <= after else { continue }
                let dir = dist > 1e-6 ? d.normalized : Vec2.angle(rng.range(0, 2 * .pi))
                let lightness = clamp(14 * unit / pad.radius, 0.6, 1.5)   // small pads rock more
                let amp = 3.4 * unit * force * lightness
                if !rocks[p].active || amp > rocks[p].amp * exp(-rocks[p].age / 1.1) {
                    rocks[p] = Rock(dir: dir, amp: amp, twist: (rng.chance(0.5) ? 1 : -1) * 0.2 * force * lightness,
                                    age: 0, active: true)
                }
                pond.pads[p].velocity += dir * (1.3 * unit * force * lightness)
                if standing < Self.echoWaves, waves.count < Self.maxWaves {
                    waves.append(StoneWave(center: pad.position, age: -0.15, life: 2.4, startRadius: pad.radius * 0.96,
                                           reach: 24 * unit, amp: 0.5 * force, wavelength: 6 * unit, crests: 1,
                                           spread: 30 * unit, pushes: false))
                    standing += 1
                }
            }
            for l in pond.leaves.indices where pond.leaves[l].phase != .falling {
                let d = pond.leaves[l].position - wave.center
                let dist = d.length
                guard dist > from, dist <= after, dist > 1e-6 else { continue }
                pond.leaves[l].velocity += d.normalized * (9 * unit * force)
                pond.leaves[l].spin += rng.range(-0.9, 0.9) * force
            }
        }
        waves.removeAll { $0.done }
    }

    func updateRocks(_ dt: Double) {
        for p in rocks.indices where rocks[p].active {
            let t0 = rocks[p].age, t1 = t0 + dt
            pond.pads[p].position += rocks[p].offset(t1) - rocks[p].offset(t0)
            pond.pads[p].angle += rocks[p].turn(t1) - rocks[p].turn(t0)
            rocks[p].age = t1
            if t1 > 5 { rocks[p].active = false }
        }
        // The pond's own banks and pad-to-pad spacing are gentle, made for a slow current. Stones push
        // harder, so here the banks push back harder too, shoved pads part sooner, and none runs away.
        let top = 9 * unit
        for p in pond.pads.indices {
            var pad = pond.pads[p]
            let m = pad.radius + 3
            if pad.position.x < m { pad.velocity.x += (m - pad.position.x) * 1.4 * dt }
            if pad.position.x > bounds.x - m { pad.velocity.x -= (pad.position.x - (bounds.x - m)) * 1.4 * dt }
            if pad.position.y < m { pad.velocity.y += (m - pad.position.y) * 1.4 * dt }
            if pad.position.y > bounds.y - m { pad.velocity.y -= (pad.position.y - (bounds.y - m)) * 1.4 * dt }
            for q in pond.pads.indices where q != p {
                let d = pad.position - pond.pads[q].position
                let overlap = pad.radius + pond.pads[q].radius + 2 - d.length
                if overlap > 0 { pad.velocity += d.normalized * (overlap * 0.7 * dt) }
            }
            let v = pad.velocity.length
            if v > top { pad.velocity = pad.velocity * (top / v) }
            pad.position.x = clamp(pad.position.x, 0.3 * pad.radius, bounds.x - 0.3 * pad.radius)
            pad.position.y = clamp(pad.position.y, 0.3 * pad.radius, bounds.y - 0.3 * pad.radius)
            pond.pads[p] = pad
        }
    }

    func updateSplashes(_ dt: Double) {
        for i in splashes.indices { splashes[i].age += dt }
        splashes.removeAll { $0.age >= Splash.life }
        for i in droplets.indices {
            droplets[i].age += dt
            droplets[i].position += droplets[i].velocity * dt
            droplets[i].velocity = droplets[i].velocity * exp(-dt / 0.3)
            if droplets[i].age >= droplets[i].life {
                addRipple(Ripple(center: droplets[i].position, life: 1.2, speed: 5 * unit, strength: 0.5, rings: 1))
            }
        }
        droplets.removeAll { $0.age >= $0.life }
    }

    // MARK: What the koi make of it

    func noticeLure(_ dt: Double) {
        guard let lure else {
            if lureAge > 0, let last = lastLure {
                // The food has gone: whoever was after it noses about where it was, then gives up.
                for i in minds.indices where minds[i].state == .lured || minds[i].state == .nosing {
                    minds[i].state = .curious
                    minds[i].focus = last
                    minds[i].timer = rng.range(3, 7)
                    minds[i].ignoreLureUntil = pond.time + rng.range(8, 20)
                    minds[i].orbit = rng.chance(0.5) ? 1 : -1
                }
            }
            lureAge = 0
            return
        }
        lureAge += dt
        lastLure = lure
        let engaged = minds.filter { $0.state == .lured || $0.state == .nosing }.count
        guard engaged < 4 else { return }
        var nearest: (Int, Double)?
        for i in pond.koi.indices where minds[i].state == .calm && pond.time >= minds[i].ignoreLureUntil {
            let k = pond.koi[i]
            guard k.mode != .dart else { continue }
            let dist = k.head.distance(to: lure)
            guard dist < lureReach else { continue }
            if nearest == nil || dist < nearest!.1 { nearest = (i, dist) }
            let rate = (0.12 + 0.4 * minds[i].boldness) * (1 - dist / lureReach)
            if rng.chance(rate * dt) { takeLure(i) }
        }
        // Somebody always notices before long.
        if engaged == 0, lureAge > 1.6, let (i, _) = nearest, minds[i].state == .calm { takeLure(i) }
    }

    func takeLure(_ i: Int) {
        minds[i].state = .lured
        minds[i].timer = 30
        let k = pond.koi[i]
        k.interestLeaf = nil
        if k.mode == .pause || k.mode == .drift { k.mode = .cruise; k.modeLeft = 6 }
    }

    func turn(_ k: Koi, toward dir: Vec2, gain: Double, limit: Double, _ dt: Double) {
        guard dir.length > 1e-6 else { return }
        k.heading += clamp(angleDelta(from: k.heading, to: dir.heading) * gain, -limit, limit) * dt
    }

    func pullDepth(_ k: Koi, to target: Double, tau: Double, _ dt: Double) {
        k.depth = clamp(k.depth + (target - k.depth) * approach(dt, tau), 0, 1)
    }

    func hold(_ k: Koi, in mode: Koi.Mode) {
        if k.mode != mode { k.mode = mode }
        k.modeLeft = max(k.modeLeft, 1.5)
    }

    func think(_ i: Int, _ dt: Double) {
        let k = pond.koi[i]
        var m = minds[i]
        defer {
            m.wasGulped = k.gulped
            minds[i] = m
        }
        let L = k.length
        m.timer -= dt
        switch m.state {
        case .calm:
            break

        case .startled:
            guard m.timer <= 0 else { break }
            // The fast start: whip round away from the splash and go.
            var away = k.head - m.focus
            if away.length < 1 { away = k.forward }
            let dir = away.normalized + k.forward * 0.3
            k.mode = .dart
            k.modeLeft = 0.5 + 0.6 * m.closeness + rng.range(0, 0.2)
            k.dartTurn = clamp(angleDelta(from: k.heading, to: dir.heading) / 0.28, -10, 10)
            k.dartTurnLeft = 0.28
            k.interestLeaf = nil
            if k.depth < 0.35 {
                addRipple(Ripple(center: k.spine[Koi.joints - 2], life: 2.4, speed: 9 * unit, strength: 0.6, rings: 2))
            }
            m.state = .fleeing
            m.timer = k.modeLeft

        case .fleeing:
            if k.dartTurnLeft <= 0 { turn(k, toward: k.head - m.focus, gain: 3, limit: 2.4, dt) }
            pullDepth(k, to: 0.62, tau: 0.7, dt)
            if m.timer <= 0 || k.mode != .dart {
                m.state = .wary
                m.timer = 2.2 + 3.5 * (1 - m.boldness) + rng.range(0, 1.5)
                if k.mode == .dart { k.mode = .cruise; k.modeLeft = rng.range(6, 12) }
            }

        case .wary:
            // Keeping its distance, low in the water.
            let away = k.head - m.focus
            if away.length < fleeReach * 0.85 { turn(k, toward: away, gain: 1.5, limit: 1.0, dt) }
            pullDepth(k, to: 0.5, tau: 2.0, dt)
            if k.mode == .pause || k.mode == .rise { k.mode = .cruise; k.modeLeft = 6 }
            if m.timer <= 0 {
                m.state = .curious
                m.timer = rng.range(10, 17)
                let to = m.focus - k.head
                m.orbit = k.forward.x * to.y - k.forward.y * to.x > 0 ? -1 : 1
            }

        case .curious:
            // Back up to the surface to circle the place where it happened.
            let to = m.focus - k.head
            let dist = to.length
            let ring = (0.55 + 0.6 * (1 - m.boldness)) * L + 8 * unit
            if dist > ring * 1.6 {
                turn(k, toward: to, gain: 2, limit: 1.4, dt)
                if k.mode == .pause || k.mode == .drift { hold(k, in: .cruise) }
            } else {
                let tangent = to.perpendicular.normalized * m.orbit
                let pull = to.normalized * clamp((dist - ring) / ring, -1, 1) * 1.2
                turn(k, toward: tangent + pull, gain: 2.2, limit: 1.6, dt)
                if k.mode == .pause || k.mode == .cruise { hold(k, in: .drift) }
            }
            pullDepth(k, to: 0.05, tau: 1.4, dt)
            if m.timer <= 0 {
                m.state = .calm
                if dist < ring * 2, rng.chance(0.45) { k.mode = .rise; k.gulped = false; k.modeLeft = 14 }
            }

        case .lured:
            guard let lure else { m.state = .calm; break }
            let to = lure - k.head
            let dist = to.length
            turn(k, toward: to, gain: 2.2, limit: 1.7, dt)
            pullDepth(k, to: 0.05, tau: 1.0, dt)
            if dist < 0.28 * L + 3 * unit {
                m.state = .nosing
                m.timer = 7 + 9 * m.boldness + rng.range(0, 4)
                m.lunge = rng.range(1.5, 4)
            } else if dist < 0.95 * L {
                hold(k, in: .drift)
            } else {
                hold(k, in: .cruise)
            }
            if m.timer <= 0 { m.state = .calm; m.ignoreLureUntil = pond.time + 20 }

        case .nosing:
            guard let lure else { m.state = .calm; break }
            let to = lure - k.head
            let dist = to.length
            pullDepth(k, to: 0.04, tau: 0.8, dt)
            if k.mode == .rise {
                // Mid-lunge: the gulp. The strider hops out from under it.
                if k.gulped, !m.wasGulped, k.head.distance(to: strider.place) < 0.4 * L {
                    strider.dodge(from: k.head, unit: unit, rng: &rng)
                }
            } else {
                turn(k, toward: to, gain: 2.4, limit: 1.5, dt)
                if dist > 1.1 * L { m.state = .lured; m.timer = 20; break }
                hold(k, in: dist > 0.34 * L ? .drift : .pause)
                m.lunge -= dt
                if m.lunge <= 0, dist < 0.5 * L {
                    m.lunge = rng.range(3, 7)
                    k.mode = .rise
                    k.gulped = false
                    k.modeLeft = 14
                }
            }
            if m.timer <= 0 {
                // Not food after all.
                m.state = .calm
                m.ignoreLureUntil = pond.time + rng.range(25, 50)
                k.mode = .cruise
                k.modeLeft = rng.range(6, 10)
            }
        }
    }

    // MARK: Draw

    public func draw(into canvas: Canvas) {
        pond.water.draw(into: canvas, time: pond.time, unit: unit)
        // Deepest first, as the pond draws them (an insertion sort over a kept index array: no allocation).
        if order.count != pond.koi.count { order = Array(pond.koi.indices) }
        for a in 1..<max(1, order.count) {
            var b = a
            while b > 0, pond.koi[order[b - 1]].depth < pond.koi[order[b]].depth {
                order.swapAt(b - 1, b)
                b -= 1
            }
        }
        for i in order { pond.koi[i].draw(into: canvas) }
        for s in splashes { drawSinkingStone(s, into: canvas) }
        for wave in waves { painter.draw(wave, into: canvas, unit: unit) }
        for r in pond.ripples { r.draw(into: canvas) }
        if pond.padSprites.count != pond.pads.count { pond.padSprites = Array(repeating: nil, count: pond.pads.count) }
        for i in pond.pads.indices {
            let key = PadSprite.key(for: pond.pads[i])
            if pond.padSprites[i]?.key != key { pond.padSprites[i] = PadSprite(pad: pond.pads[i], key: key) }
            pond.padSprites[i]?.blit(into: canvas)
        }
        for l in pond.leaves where l.phase != .falling { l.draw(into: canvas) }
        for s in splashes { drawCrown(s, into: canvas) }
        for d in droplets {
            let high = sin(.pi * d.age / d.life)
            canvas.plot(d.position, 1)
            if high > 0.5 { canvas.plot(d.position + Vec2(1, 0), 1) }
        }
        for l in pond.leaves where l.phase == .falling { l.draw(into: canvas) }
        strider.draw(into: canvas, unit: unit)
    }

    /// The stone going down: a pale spot that shrinks and dims into the dark.
    func drawSinkingStone(_ s: Splash, into canvas: Canvas) {
        let t = s.age / Splash.life
        guard t < 1 else { return }
        let v = Float(0.85 * pow(1 - t, 1.6))
        canvas.fillDisc(center: s.center + s.drift * s.age, radius: (2.4 - 1.2 * t) * unit, v, .lighten)
    }

    /// The splash itself, above the surface: a white burst and a quick crown.
    func drawCrown(_ s: Splash, into canvas: Canvas) {
        if s.age < 0.2 {
            canvas.fillDisc(center: s.center, radius: (3.2 - 9 * s.age) * unit, 1)
        }
        if s.age < 0.3 {
            let r = (3 + 34 * s.age) * unit
            let v = Float(1 - s.age / 0.3)
            canvas.ring(center: s.center, radius: r, v, .lighten)
            canvas.ring(center: s.center, radius: r - 1, v, .lighten)
        }
    }
}
