import Foundation

// SCENE — the murmuration. Several hundred starlings (about eleven hundred at 576×373) over a dusk
// horizon. They fly as one body that is never one shape: it pours out across the sky in a long ribbon
// that twists as it goes, folds over itself where it turns, winds into a ball when it circles, thins to
// a veil and knots up again. After a few minutes it comes down — onto the power lines, and the tail of it
// pouring into the copse — and sits; then something sets them off and the lines empty in a wave.
//
// THE POINTER IS A HAWK. While it moves, a hawk is drawn where it is; the flock opens around it and closes
// behind it; a bird on the wire that it comes near takes off. A click startles everything off the lines
// (and, in the air, bursts the flock apart from that point). With no pointer about, a wild hawk comes
// through every several minutes.
//
// How it works: the flock is a long body following an unseen front (Guide.swift), in a 3-D box (x, y on
// the canvas, z into it) so it can fold in front of itself. Every bird flies toward its own place in
// that body with a bird's limited acceleration, keeps its elbow room, and takes fright. How it stays
// cheap: neighbours come from a grid (Flock.swift), never from all pairs; the neighbour pass runs once a
// frame and the motion is integrated from its result.

public final class Murmuration: AmbientScene {
    public static let name = "murmuration"
    public static let summary = "Starlings at dusk: the flock folds and pours, settles on the wires, lifts; the pointer is a hawk"

    enum Mood {
        /// Flying as a flock.
        case aloft
        /// Coming down onto the lines, a stream at a time.
        case settling
        /// Sitting.
        case perched
    }

    /// A fright travelling through the flock as a ring from one point: a burst (everyone bolts away from
    /// the point) or a turn (everyone swerves the same way as the ring reaches them).
    struct Pulse {
        enum Kind { case burst, turn }
        var kind: Kind
        var origin: Vec2
        var direction: Vec2
        var speed: Double
        var reach: Double
        var front = 0.0
        var previous = 0.0
    }

    let size: PixelSize
    let w: Double, h: Double
    /// Scene pixels per design pixel (designed at 280 rows).
    let unit: Double
    var rng: SplitMix64
    var time = 0.0

    let sky: DuskSky
    /// The scene time the sky was last worked out for. Its state is a pure function of the time and only
    /// drawing reads it, so it is worked out when a frame is drawn, not at every step.
    var skyAt = 0.0
    var wires: Wires
    let flock: Flock
    var hawk = Hawk()
    var pulses: [Pulse] = []

    var mood = Mood.aloft
    /// Aloft / perched: seconds until the flock changes its mind.
    var moodLeft = 0.0
    var moodTime = 0.0
    var falseAlarmAt = Double.infinity
    var settleOrigin = 0.0
    var slots: ContiguousArray<Int32>
    /// The copse the flock roosts in when the wires are full: its middle, and how wide it is.
    let roostX: Double
    let roostSpread: Double
    /// How many sit hidden in the copse.
    var roosted = 0

    // Tunables, in scene pixels.
    let cruise: Double
    let maxAccel: Double
    let separation: Double
    /// Half the depth of the box.
    let depth: Double
    let focal: Double
    let fearRadius: Double

    let seedFocus: UInt64
    let seedWander: UInt64

    let guide: Guide
    /// Now and then the flock is drawn into two bodies, the second trailing the first; 0…1.
    var split = 0.0
    var splitWanted = 0.0
    var splitLeft = 0.0
    var nextSplit: Double
    var nextWave: Double
    var nextHunt: Double
    /// Where the front of the flock is flying to (across the picture and into it), and how long it may
    /// try; while `circleLeft` runs it circles instead, at `circleTurn`.
    var waypointX = 0.0, waypointZ = 0.0, waypointLeft = 0.0
    var circleLeft = 0.0, circleTurn = 0.0
    /// Sitting: seconds until some bird on the wire turns round, or flutters up and comes back.
    var nextFidget = 2.0

    /// Where the birds aloft are, on the canvas, and how many (from the last neighbour pass).
    var centre = Vec2.zero
    var aloftCount = 0
    var sinceSteer = 1.0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        w = Double(size.width)
        h = Double(size.height)
        unit = h / 280
        var r = SplitMix64(seed: seed)
        sky = DuskSky(size: size, unit: unit, seed: r.next())
        wires = Wires(width: size.width, height: h, unit: unit, seed: r.next())

        cruise = 46 * unit
        maxAccel = 90 * unit
        separation = max(3, 4.2 * unit)
        depth = 0.2 * w
        focal = 4.5 * depth
        fearRadius = 50 * unit
        seedFocus = r.next()
        seedWander = r.next()

        // A perch every three pixels on each line: a bird is two wide. The rest of the flock roosts in
        // the copse: the tallest trees on the skyline, away from the edges.
        let perLine = max(1, (size.width - 6) / 3)
        let slotCount = perLine * Wires.count
        slots = ContiguousArray((0..<slotCount).map { Int32($0) })
        let n = clamp(Int(w * h / 200), 400, 1150)
        let lo = Int(0.18 * w), hi = max(lo, Int(0.82 * w))
        var best = lo
        for x in lo...hi where sky.landTop[x] < sky.landTop[best] { best = x }
        roostX = Double(best)
        roostSpread = 9 * unit
        flock = Flock(count: n, width: w, height: h, cell: separation)
        guide = Guide(speed: cruise)
        pulses.reserveCapacity(8)

        nextSplit = r.range(40, 110)
        nextWave = r.range(6, 16)
        nextHunt = r.range(200, 420)
        rng = r

        for i in 0..<n {
            flock.temper[i] = rng.range(0.93, 1.07)
            flock.rate[i] = rng.range(30, 52)
            flock.phase[i] = rng.range(0, 6.28)
            flock.group[i] = UInt8(i & 1)
            flock.facing[i] = rng.chance(0.5) ? 1 : 0
            flock.lag[i] = rng.unit()
            let a = rng.range(0, 2 * .pi), d = rng.unit().squareRoot()
            flock.across[i] = cos(a) * d
            flock.thick[i] = sin(a) * d
        }
        // The guide has been flying a while before the picture opens.
        guide.place(x: w * rng.range(0.35, 0.65), y: h * 0.3, z: 0, yaw: rng.range(-.pi, .pi))
        for k in 0..<Guide.capacity { flyGuide(Guide.step, at: Double(k - Guide.capacity) * Guide.step) }
        assignPerches(from: w / 2)
        if rng.chance(0.35) {
            // Open on the wire; they go after a few seconds.
            for i in 0..<n {
                flock.state[i] = Flock.perched
                sat(i)
            }
            mood = .perched
            moodLeft = rng.range(5, 12)
        } else {
            mood = .aloft
            moodLeft = rng.range(80, 140)
            let shape = bodyShape()
            for i in 0..<n {
                let place = target(for: i, shape: shape)
                flock.px[i] = place.x; flock.py[i] = place.y; flock.pz[i] = place.z
                flock.vx[i] = place.vx; flock.vy[i] = place.vy; flock.vz[i] = place.vz
            }
        }
        integrate(0)
    }

    // MARK: Pointer (the engine contract's three methods)

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, w), clamp(y, 0, h))
        if hawk.mode == .away {
            hawk.position = p
            hawk.velocity = .zero
        }
        if hawk.mode != .pointer {
            hawk.mode = .pointer
            hawk.orbit = hawk.heading + .pi / 2
        }
        hawk.pointer = p
        hawk.still = 0
    }

    public func pointerLeft() {
        if hawk.mode == .pointer { hawk.mode = .leaving }
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerMoved(x: x, y: y)
        let p = Vec2(clamp(x, 0, w), clamp(y, 0, h))
        if mood != .aloft || perchedCount > 0 {
            startle(originX: p.x, waveSpeed: 420 * unit)
            moodLeft = max(moodLeft, rng.range(50, 110))
        }
        addPulse(Pulse(kind: .burst, origin: p, direction: .zero, speed: 260 * unit, reach: 130 * unit))
    }

    // MARK: Update

    public func update(dt: Double) {
        guard dt > 0, dt.isFinite else { return }
        time += dt
        moodTime += dt
        wires.update(dt: dt, time: time)
        updateMood(dt)
        flyGuide(dt, at: time)
        hawk.update(dt: dt, unit: unit, bounds: Vec2(w, h), quarry: centre)
        // The neighbour pass runs about once a frame; a short remainder step only integrates.
        sinceSteer += dt
        if sinceSteer >= 0.04 {
            steer(min(sinceSteer, 0.2))
            sinceSteer = 0
        }
        integrate(dt)
    }

    /// Birds sitting: on the wires and in the copse.
    var perchedCount: Int {
        var n = roosted
        for i in 0..<Wires.count { n += wires.perched[i] }
        return n
    }

    /// Where bird `i` sits: on its wire, or down in the copse, out of sight.
    @inline(__always)
    func perchPoint(_ i: Int) -> (x: Double, y: Double) {
        let x = flock.slotX[i] + 1
        let wire = Int(flock.wire[i])
        if wire < Wires.count { return (x, wires.y(wire, at: x) - 1.5) }
        return (x, Double(sky.landTop[clamp(Int(x), 0, size.width - 1)]) + 5)
    }

    /// Bird `i` has come down on its perch.
    func sat(_ i: Int) {
        let wire = Int(flock.wire[i])
        if wire < Wires.count {
            wires.perched[wire] += 1
            wires.kick(wire, 1)
        } else {
            roosted += 1
        }
    }

    /// Bird `i` has left its perch.
    func rose(_ i: Int) {
        let wire = Int(flock.wire[i])
        if wire < Wires.count {
            wires.perched[wire] = max(0, wires.perched[wire] - 1)
            wires.kick(wire, -1)
        } else {
            roosted = max(0, roosted - 1)
        }
    }

    func addPulse(_ p: Pulse) {
        if pulses.count >= 8 { pulses.removeFirst() }
        pulses.append(p)
    }

    // MARK: Moods

    func updateMood(_ dt: Double) {
        switch mood {
        case .aloft:
            moodLeft -= dt
            aloftEvents(dt)
            if moodLeft <= 0 {
                if hawk.isAbout { moodLeft = 6 } else { beginSettling() }
            }
        case .settling:
            if moodTime >= falseAlarmAt {
                // Nearly down, and something spooks them: up again, and they try once more before long.
                startle(originX: rng.range(0.2, 0.8) * w, waveSpeed: 380 * unit)
                moodLeft = rng.range(35, 80)
            } else if perchedCount >= flock.count - 2 || moodTime > 55 {
                mood = .perched
                moodTime = 0
                moodLeft = rng.range(24, 62)
            }
        case .perched:
            moodLeft -= dt
            fidget(dt)
            if moodLeft <= 0 {
                // They go of their own accord, from one end of the line to the other.
                startle(originX: rng.chance(0.5) ? -0.05 * w : 1.05 * w, waveSpeed: rng.range(120, 230) * unit)
                moodLeft = rng.range(150, 320)
            }
        }
        split += (splitWanted - split) * approach(dt, 2.5)
    }

    func aloftEvents(_ dt: Double) {
        // A swerve runs through the flock from one bird.
        nextWave -= dt
        if nextWave <= 0, aloftCount > 0 {
            nextWave = rng.range(7, 24)
            let i = rng.int(0, flock.count - 1)
            let origin = flock.state[i] == Flock.aloft ? Vec2(flock.sx[i], flock.sy[i]) : centre
            let a = rng.chance(0.7) ? (rng.chance(0.5) ? -.pi / 2 : .pi / 2) + rng.range(-0.5, 0.5) : rng.range(0, 2 * .pi)
            addPulse(Pulse(kind: .turn, origin: origin, direction: Vec2.angle(a), speed: rng.range(120, 200) * unit,
                           reach: 260 * unit))
        }
        // Now and then the flock is drawn into two bodies, which find each other again.
        if splitWanted > 0 {
            splitLeft -= dt
            if splitLeft <= 0 { splitWanted = 0 }
        } else {
            nextSplit -= dt
            if nextSplit <= 0 {
                nextSplit = rng.range(70, 200)
                splitWanted = 1
                splitLeft = rng.range(8, 17)
            }
        }
        // A wild hawk, when the pointer is not one already and the flock is not about to come down.
        nextHunt -= dt
        if nextHunt <= 0 {
            nextHunt = rng.range(240, 520)
            if hawk.mode == .away, moodLeft > 30 {
                let fromLeft = rng.chance(0.5)
                hawk.mode = .hunting
                hawk.position = Vec2(fromLeft ? -10 * unit : w + 10 * unit, rng.range(0.12, 0.45) * h)
                hawk.velocity = Vec2(fromLeft ? 1 : -1, 0) * (64 * unit)
                hawk.heading = fromLeft ? 0 : .pi
                hawk.huntLeft = rng.range(8, 13)
            }
        }
    }

    /// Life on the wire while the flock sits: a bird turns round, or now and then flutters up for a look
    /// about and comes back to its place.
    func fidget(_ dt: Double) {
        nextFidget -= dt
        guard nextFidget <= 0 else { return }
        nextFidget = rng.range(0.4, 1.6)
        let f = flock
        let i = rng.int(0, f.count - 1)
        guard f.state[i] == Flock.perched, Int(f.wire[i]) < Wires.count else { return }
        if rng.chance(0.85) {
            f.facing[i] ^= 1
        } else {
            launch(i, awayFrom: f.px[i] + (rng.chance(0.5) ? 1 : -1))
            f.panic[i] = rng.range(0.2, 0.45)
            f.timer[i] = rng.range(1.5, 4)
        }
    }

    /// Hands every bird a place to come down: the tail of the flock pours into the copse, the rest take
    /// places on the lines — those nearest `origin` first — until the lines are full.
    func assignPerches(from origin: Double) {
        for k in stride(from: slots.count - 1, to: 0, by: -1) {
            slots.swapAt(k, rng.int(0, k))
        }
        let f = flock
        let span = max(origin, w - origin, 1)
        let copse = rng.range(0.25, 0.6)
        var used = 0
        for i in 0..<f.count {
            f.facing[i] = rng.chance(0.5) ? 1 : 0
            let pour = (f.lag[i] - (1 - copse)) / copse
            if pour < 0, used < slots.count {
                let s = Int(slots[used])
                used += 1
                f.wire[i] = UInt8(s % Wires.count)
                f.slotX[i] = Double(3 + (s / Wires.count) * 3)
                f.timer[i] = 2 + abs(f.slotX[i] - origin) / span * 13 + rng.range(0, 5)
            } else {
                // A stream down into the trees, head of the tail first.
                f.wire[i] = UInt8(Wires.count)
                let g = (rng.unit() + rng.unit() + rng.unit() - 1.5) * 1.4
                f.slotX[i] = clamp(roostX + g * roostSpread, 2, w - 4)
                f.timer[i] = 3 + max(0, pour) * 16 + rng.range(0, 1.2)
            }
        }
    }

    func beginSettling() {
        mood = .settling
        moodTime = 0
        splitWanted = 0
        falseAlarmAt = rng.chance(0.22) ? rng.range(8, 14) : .infinity
        settleOrigin = clamp(centre.x, 0.1 * w, 0.9 * w)
        assignPerches(from: settleOrigin)
    }

    /// Everything on (or heading for) the lines goes up, the nearest to `originX` first.
    func startle(originX: Double, waveSpeed: Double) {
        let f = flock
        for i in 0..<f.count {
            switch f.state[i] {
            case Flock.perched:
                f.state[i] = Flock.waiting
                f.timer[i] = abs(f.px[i] - originX) / waveSpeed + rng.range(0, 0.22)
            case Flock.landing:
                f.state[i] = Flock.aloft
                f.panic[i] = rng.range(0.5, 1.0)
                f.fleeX[i] = f.px[i] >= originX ? 0.45 : -0.45
                f.fleeY[i] = -0.9
            default:
                break
            }
        }
        // The body they will gather into starts low over the lines, flying away from the fright.
        if perchedCount * 2 > f.count {
            guide.place(x: clamp(originX, 0.3 * w, 0.7 * w), y: wires.top - 30 * unit, z: 0,
                        yaw: originX < 0.5 * w ? 0 : .pi)
        }
        settleOrigin = originX
        mood = .aloft
        moodTime = 0
        falseAlarmAt = .infinity
    }

    /// A bird on the wire takes off, away from `originX`.
    func launch(_ i: Int, awayFrom originX: Double) {
        let f = flock
        if f.state[i] == Flock.perched || f.state[i] == Flock.waiting { rose(i) }
        f.state[i] = Flock.aloft
        var dir: Double = f.px[i] >= originX ? 1 : -1
        if rng.chance(0.18) { dir = -dir }
        f.vx[i] = dir * rng.range(5, 30) * unit
        f.vy[i] = -rng.range(30, 58) * unit
        f.vz[i] = rng.range(-24, 24) * unit
        f.ax[i] = 0; f.ay[i] = 0; f.az[i] = 0
        f.panic[i] = rng.range(0.6, 1.2)
        f.fleeX[i] = dir * 0.45
        f.fleeY[i] = -0.9
        // Should the flock still be sitting, this one comes back down after a look around.
        f.timer[i] = rng.range(5, 10)
    }

    /// Steers the guide. It flies runs: toward a point on the far side of the sky (now and then back to
    /// this side, a hook), turning no harder than a flock can, so each turn at the end of a run is wide
    /// and the long body folds through it; now and then it circles for a spell instead, and the body
    /// winds into a ball. It swoops up and down through the flock's height as it goes. When the flock is
    /// coming down it makes shorter runs low over the lines.
    func flyGuide(_ dt: Double, at t: Double) {
        let g = guide
        let aloft = mood == .aloft
        var fy: Double, swoop: Double
        if aloft {
            fy = h * (0.33 + 0.09 * Noise.wander(t * 0.06 + 50, seed: seedFocus &+ 1))
            // Dives and climbs, a few seconds each: the long body follows them, so it curls on the sky.
            swoop = cruise * 0.85 * Noise.wander(t * 0.17 + 7, seed: seedFocus &+ 4)
        } else {
            let low = wires.top - 26 * unit
            fy = g.y + (low - g.y) * smoothstep(0, 5, moodTime)
            swoop = cruise * 0.25 * Noise.wander(t * 0.2 + 7, seed: seedFocus &+ 4)
        }
        fy = clamp(fy, 0.22 * h, wires.top - 24 * unit)

        let meander = 0.3 * Noise.wander(t * 0.13 + 30, seed: seedFocus &+ 3)
        var turn: Double
        let astray = g.x < 0.07 * w || g.x > 0.93 * w || abs(g.z) > 1.25 * depth
        if astray { circleLeft = 0 }
        if circleLeft > 0, aloft {
            circleLeft -= dt
            turn = circleTurn + meander
        } else {
            waypointLeft -= dt
            let dx = waypointX - g.x, dz = waypointZ - g.z
            if waypointLeft <= 0 || dx * dx + dz * dz < 45 * 45 * unit * unit || (astray && waypointLeft < 6) {
                chooseWaypoint(aloft: aloft, astray: astray)
            }
            let want = atan2(waypointZ - g.z, waypointX - g.x)
            turn = clamp(angleDelta(from: g.yaw, to: want) * 1.3, -0.95, 0.95) + meander
        }
        // The sheet rolls over every few seconds, about a body's length of flight: the ribbon twists
        // along its length — thin where it shows its edge, broad where it shows its face — and the twist
        // runs back down it as the body follows its front.
        let roll = aloft ? 1.25 * Noise.wander(t * 0.22 + 77, seed: seedFocus &+ 6) : 0
        // Height: a soft spring about the flock's height, with the swoops on top; hard near the top of the
        // sky and the lines. A hard turn is flown as a wingover — up and over, or down and round, as the
        // mood takes it — so the turn shows on the sky as a hook and the body folds over itself.
        let over: Double = Noise.wander(t * 0.05 + 5, seed: seedFocus &+ 9) > 0 ? -1 : 1
        let wingover = aloft ? over * min(1, abs(g.turn) / 1.2) * cruise * 0.6 : 0
        var climb = (fy - g.y) * 0.7 + swoop + wingover
        let ceiling = 0.2 * h
        if g.y < ceiling { climb = max(climb, (ceiling - g.y) * 2.5) }
        let floor = wires.top - 20 * unit
        if g.y > floor { climb = min(climb, (floor - g.y) * 2) }
        g.advance(dt: dt, wantTurn: turn, wantClimb: climb, roll: roll)
    }

    /// The next point for the front of the flock to fly to (or a spell of circling).
    func chooseWaypoint(aloft: Bool, astray: Bool) {
        let g = guide
        if aloft, !astray, rng.chance(0.2) {
            circleLeft = rng.range(5, 11)
            circleTurn = (rng.chance(0.5) ? 1 : -1) * rng.range(0.9, 1.3)
        }
        // Usually across to the far side; now and then back to this side.
        var goLeft = g.x > 0.5 * w
        if !astray, rng.chance(0.2) { goLeft.toggle() }
        let reach = aloft ? 0.34 : 0.26
        waypointX = w * (0.5 + (goLeft ? -1 : 1) * rng.range(0.4, 1) * reach)
        // Into the picture on the other side of the middle from here, so the turn swings back through it.
        waypointZ = astray ? 0 : (g.z > 0 ? -1 : 1) * depth * rng.range(0, 0.4)
        waypointLeft = rng.range(8, 15)
    }

    /// The flock's body just now: how long it is (seconds of flight from head to tail), its half-width
    /// and half-thickness. It breathes over a minute or so between a short knot and a long ribbon.
    struct BodyShape {
        var length: Double
        var halfWidth: Double
        var halfThick: Double
        var splitLag: Double
    }

    func bodyShape() -> BodyShape {
        let long = Noise.smooth(time * 0.021, seed: seedFocus &+ 7)
        let fat = Noise.smooth(time * 0.033 + 40, seed: seedFocus &+ 8)
        let length = 1.8 + 4.4 * long
        return BodyShape(length: length,
                         halfWidth: (46 - 16 * long) * (0.75 + 0.5 * fat) * unit,
                         halfThick: (2.5 + 2.5 * fat) * unit,
                         splitLag: split * (1.2 + 0.4 * length))
    }

    /// `Noise.smooth(x, seed:)` for one of a bird's own noises (`slot`: four a bird), the same value: the
    /// lattice's two hashed values are kept from the last call and hashed again only when `x` has moved
    /// into another lattice cell (each of these drifts slowly, so that is seldom). The cache is keyed by the
    /// slot and the cell alone, so a slot is bound to one seed for the flock's life: each call site passes
    /// the same seed for its slots every time (`seedWander` or an offset of it, a `let`), slots 4i and
    /// 4i+1 here and 4i+2 and 4i+3 in Flight.swift. A call that reused a slot with another seed would read
    /// the first seed's values.
    @inline(__always)
    func birdNoise(_ x: Double, seed: UInt64, _ slot: Int) -> Double {
        let f = flock
        let xf = x.rounded(.down)
        let i = Int64(xf)
        if f.noiseAt[slot] != i {
            f.noiseAt[slot] = i
            f.noiseLo[slot] = Noise.hash(i, 0, seed)
            f.noiseHi[slot] = Noise.hash(i + 1, 0, seed)
        }
        let a = f.noiseLo[slot], b = f.noiseHi[slot]
        return a + (b - a) * Noise.fade(x - xf)
    }

    /// Bird `i`'s place in the body, and how fast the body is moving there.
    @inline(__always)
    func target(for i: Int, shape: BodyShape) -> (x: Double, y: Double, z: Double, vx: Double, vy: Double, vz: Double) {
        let f = flock
        // Birds drift slowly up and down the body and across it, so the flock is always re-shuffling.
        let ph = Double(i) * 1.618
        let lam = clamp(f.lag[i] + 0.16 * (birdNoise(time * 0.09 + ph, seed: seedWander &+ 1, 4 * i) - 0.5), 0, 1)
        let u = f.across[i] + 0.5 * (birdNoise(time * 0.13 + ph + 300, seed: seedWander &+ 2, 4 * i + 1) - 0.5)
        // A blunt head, a full middle, a tail that tapers.
        let profile = pow(sin(.pi * (0.1 + 0.86 * pow(lam, 0.8))), 0.6)
        let s = guide.sample(lag: lam * shape.length + (f.group[i] == 1 ? shape.splitLag : 0))
        let a = s.a, b = s.b, k = s.t, k1 = 1 - s.t
        let ua = u * shape.halfWidth * profile, ut = f.thick[i] * shape.halfThick * profile.squareRoot()
        return (a[0] * k1 + b[0] * k + a[3] * ua + a[6] * ut,
                a[1] * k1 + b[1] * k + a[4] * ua + a[7] * ut,
                a[2] * k1 + b[2] * k + a[5] * ua + a[8] * ut,
                a[9], a[10], a[11])
    }
}
