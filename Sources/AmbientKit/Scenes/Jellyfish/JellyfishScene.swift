import Foundation

// STATUS (VX-1035 S6, branch vx-1035/jellyfish) — kept current in every commit so a fresh agent can adopt:
//   DONE: jellies only (comb jellies, the fish school and the whale's shadow are gone); three depth layers
//         (some 28 small dim far ones, about 13 in the middle, 4–5 big bright near ones crossing slowly),
//         each resident keeping to its own patch of a 3 × 3 grid so every part of the picture has company;
//         blooms of one kind (18–28) drifting through together; thimble swarms; strokes falling in and out
//         of step (a common beat with a pull that comes and goes); banded currents; a ragged amber lion's
//         mane with eight clusters of tangled tentacles; a sand floor with one or two upside-down jellies
//         that shuffle about and light when a pulse passes; pulses capped by fading the oldest; the
//         click-storm pin (aClickStormLeavesItWorking); bench 0.58–0.88 ms/frame under a load average
//         over 100 (about 0.45× the fireflies scene beside it, so about 0.4 ms quiet); burn-in 10–14%;
//         frames looked at a minute apart (seeds 1, 3, 7): none empty.
//   NEXT: nothing owed. Ideas if reopened: a sprite cache for the far crowd's bells; a seed-chosen
//         second floor kind; the mane's tangle could catch on itself.
//
// SCENE 12 — deep water, jellyfish only. A column of dark water, banded from near-black below to a deep
// blue under faint wandering shafts of light from far above. In it hang jellies at three depths: far off
// a crowd of small dim ones, a few pixels each with a faint glow; in the middle a company of moon
// jellies, nettles, crystal jellies and mauves; and close, a few big bright ones crossing slowly with
// long trailing tentacles and oral arms — now and then the lion's mane with its great tangle. Each rows
// itself along on its bell's squeeze and glide, its tentacles trailing as chains that lag and sway.
// Marine snow sinks through it all; now and then a swarm of tiny thimbles rises through, or a bloom of
// one kind drifts across together, its strokes in step; and on the sand at the foot of the water one or
// two upside-down jellies lie bell-down with their frilly arms held up to the light.
//
// The hand: the jellies drift gently away from the pointer, and a moving pointer stirs the water's own
// light into a wake of sparks (it stands in for the hidden cursor); a click sends a pulse of
// bioluminescence outward, and every jelly and fleck of snow it passes answers by lighting up.
//
// Files: JellyfishWater.swift (the water, the sand and the palette), JellyfishJelly.swift (a jelly),
// JellyfishLife.swift (the upside-down jelly, snow and sparks).

public final class JellyfishScene: AmbientScene {
    public static let name = "jellyfish"
    public static let summary = "Deep water, jellyfish only: moon jellies, nettles, crystal jellies, a lion's mane, thimble swarms at three depths; they shy from the pointer, a click sends a pulse of light"
    public static let isColor = true
    public static let group = SceneGroup.water

    /// The depths each layer swims at (0 near … 1 far).
    static let layerDepths: [ClosedRange<Double>] = [0.02...0.24, 0.38...0.64, 0.7...1.0]
    /// Live pulses at most; past it the oldest fade out fast to make room (a click is never refused).
    static let pulseCap = 6
    /// Jellies in the water at most, swarms and blooms included.
    static let jellyCap = 96

    let size: PixelSize
    let bounds: Vec2
    /// Scene pixels per design pixel (designed at 280 rows), so a bigger canvas keeps the composition.
    let unit: Double
    var rng: SplitMix64
    var time = 0.0
    let water: JellyWater
    /// Far first, so drawing in order lays the near ones over the far.
    var jellies: [Jelly] = []
    /// The upside-down jellies on the sand.
    var floorJellies: [FloorJelly] = []
    /// Scratch for the spacing pass, sized once for the most jellies there can be.
    var spaceX = [Double](repeating: 0, count: JellyfishScene.jellyCap + 8)
    var spaceY = [Double](repeating: 0, count: JellyfishScene.jellyCap + 8)
    var spaceD = [Double](repeating: 0, count: JellyfishScene.jellyCap + 8)
    var spaceR = [Double](repeating: 0, count: JellyfishScene.jellyCap + 8)
    var snow: MarineSnow
    var sparks = Sparks()
    let swimSeed: UInt64
    /// The slow sideways current, px/s.
    var current = 0.0
    /// Residents wanted in each layer: near, middle, far.
    let wanted: [Int]
    /// Residents that have swum in to replace one that left.
    var arrivals = 0

    // The hand.
    var hand: Vec2?
    var sinceMove = 1e6
    var handGlow = 0.0
    /// Distance moved not yet spent on wake sparks, in sparks.
    var wakeCarry = 0.0

    /// A pulse of bioluminescence on its way out from a click.
    struct Pulse {
        let id: Int
        let center: Vec2
        var age = 0.0
        let speed: Double
        let life: Double
        /// 1, or falling to 0 once newer pulses have pushed it out.
        var strength = 1.0
        var hurried = false
        var radius: Double { speed * age }
        var fade: Double { strength * pow(max(0, 1 - age / life), 0.8) }
    }
    var pulses: [Pulse] = []
    var pulseIDs = 0

    /// The common beat jellies fall into step with (0 … 1), and how strongly they are pulled to it now.
    var beat = 0.0
    var syncPull = 0.0
    /// The current's banded part: neighbouring depths of water slide at different speeds, so groups at
    /// one height are carried together.
    var bandAmp = 0.0
    var bandPhase = 0.0

    /// A bloom: a crowd of one kind drifting through together, the water fuller while it passes.
    struct Bloom {
        var centre: Vec2
        let dir: Double
        let speed: Double
        let kind: JellyKind
        var left: Int
        var spawnIn = 0.0
        var age = 0.0
    }
    var bloom: Bloom?
    var nextBloom: Double
    var blooms = 0

    // Visitors.
    var nextSwarm: Double
    var swarmLeft = 0
    var swarmIn = 0.0
    var swarmX = 0.0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        bounds = Vec2(Double(size.width), Double(size.height))
        unit = Double(size.height) / 280
        rng = SplitMix64(seed: seed)
        water = JellyWater(size: size, unit: unit, rng: &rng)
        swimSeed = rng.next()
        snow = MarineSnow(width: size.width, height: size.height, unit: unit, rng: &rng)
        nextSwarm = rng.range(90, 300)
        nextBloom = rng.range(120, 300)
        // A wider picture holds a bigger crowd.
        let room = Double(size.width) / 576
        wanted = [4 + rng.int(0, 1), Int((12 * room).rounded()) + rng.int(0, 2), Int((24 * room).rounded()) + rng.int(0, 4)]

        // The first company: a lion's mane close by, moon jellies in every layer, the rest by chance;
        // each in the emptiest patch of its layer, already there.
        for layer in [2, 1, 0] {
            for i in 0..<wanted[layer] {
                let kind: JellyKind
                if layer == 0, i == 0 { kind = .mane }
                else if i % 3 == 0 { kind = .moon }
                else { kind = JellyKind.pick(&rng, layer: layer) }
                let j = makeJelly(kind, layer: layer, at: .zero, heading: rng.range(-0.5, 0.5), visitor: false)
                j.home = emptiestHome(layer: layer)
                if layer == 0 { startCrossing(j, dir: rng.chance(0.5) ? 1 : -1) }
                let t = target(for: j)
                j.pos = Vec2(clamp(t.x + rng.range(-0.08, 0.08) * bounds.x, 0, bounds.x),
                             clamp(t.y + rng.range(-0.05, 0.12) * bounds.y, j.radius, bounds.y))
                j.hang()
                add(j)
            }
        }
        // One or two upside-down jellies on the sand, apart.
        let floorCount = 1 + rng.int(0, 1)
        for i in 0..<floorCount {
            let x = (floorCount == 1 ? rng.range(0.2, 0.8) : (Double(i) + rng.range(0.25, 0.75)) / 2) * bounds.x
            floorJellies.append(FloorJelly(x: x, floorY: floorY(at: x), unit: unit, rng: &rng))
        }
        // Half a minute of water before the first frame, so the tentacles hang as they would.
        for _ in 0..<(15 * 30) { update(dt: 1.0 / 15) }
    }

    // MARK: Who is in the water

    /// The sand's top at a column.
    func floorY(at x: Double) -> Double {
        Double(water.floorTop[clamp(ifloor(x), 0, size.width - 1)])
    }

    func makeJelly(_ kind: JellyKind, layer: Int, at p: Vec2, heading: Double, visitor: Bool) -> Jelly {
        let r = Self.layerDepths[layer]
        var depth = rng.range(r.lowerBound, r.upperBound)
        if kind == .mane { depth = max(depth, 0.16) }
        let j = Jelly(kind: kind, at: p, heading: heading, depth: depth, unit: unit, visitor: visitor, rng: &rng)
        j.stayLeft = visitor ? 1e9 : rng.range(300, 900)
        return j
    }

    /// Into the water, keeping far-first order.
    func add(_ j: Jelly) {
        let at = jellies.firstIndex { $0.depth < j.depth } ?? jellies.count
        jellies.insert(j, at: at)
    }

    /// The patch of a 3 × 3 grid that has the fewest residents of this layer, as its centre (fractions).
    /// The near layer's few keep to the upper two rows (their tentacles hang below them).
    func emptiestHome(layer: Int) -> Vec2 {
        var counts = (0, 0, 0, 0, 0, 0, 0, 0, 0)
        func bump(_ k: Int) {
            switch k {
            case 0: counts.0 += 1
            case 1: counts.1 += 1
            case 2: counts.2 += 1
            case 3: counts.3 += 1
            case 4: counts.4 += 1
            case 5: counts.5 += 1
            case 6: counts.6 += 1
            case 7: counts.7 += 1
            default: counts.8 += 1
            }
        }
        for j in jellies where !j.visitor && !j.leaving && j.layer == layer {
            let cx = min(2, max(0, Int(j.home.x * 3))), cy = min(2, max(0, Int(j.home.y * 3)))
            bump(cy * 3 + cx)
        }
        let all = [counts.0, counts.1, counts.2, counts.3, counts.4, counts.5, counts.6, counts.7, counts.8]
        let rows = layer == 0 ? 2 : 3
        var best = Int.max
        var pick = 4
        // Start the search at a random cell so ties do not always fall the same way.
        let start = rng.int(0, rows * 3 - 1)
        for k in 0..<(rows * 3) {
            let c = (start + k) % (rows * 3)
            if all[c] < best { best = all[c]; pick = c }
        }
        let cx = pick % 3, cy = pick / 3
        return Vec2((Double(cx) + rng.range(0.3, 0.7)) / 3, (Double(cy) + rng.range(0.3, 0.7)) / 3)
    }

    /// A near one crosses: its patch slides across the picture over a few minutes, and once it reaches
    /// the far side it swims on out.
    func startCrossing(_ j: Jelly, dir: Double) {
        j.crossDir = dir
        j.crossRate = rng.range(0.0035, 0.0065) * (j.kind == .mane ? 0.75 : 1)
        j.stayLeft = 1e9
    }

    /// A newcomer swims in from below or from a side.
    func enteringJelly(layer: Int) -> Jelly {
        let hasMane = jellies.contains { $0.kind == .mane }
        let kind: JellyKind = layer == 0 && !hasMane && rng.chance(0.35) ? .mane : JellyKind.pick(&rng, layer: layer)
        let j = makeJelly(kind, layer: layer, at: .zero, heading: 0, visitor: false)
        j.home = emptiestHome(layer: layer)
        let r = j.radius
        if layer == 0 {
            // A near one comes in at one side and crosses to the other.
            let dir: Double = rng.chance(0.5) ? 1 : -1
            startCrossing(j, dir: dir)
            j.home.x = dir > 0 ? 0.06 : 0.94
            if rng.chance(0.35) {
                j.pos = Vec2((dir > 0 ? rng.range(0.05, 0.3) : rng.range(0.7, 0.95)) * bounds.x, bounds.y + r)
                j.heading = dir * rng.range(0.1, 0.4)
            } else {
                j.pos = Vec2(dir > 0 ? -r : bounds.x + r, rng.range(0.2, 0.55) * bounds.y)
                j.heading = dir * rng.range(0.6, 0.9)
            }
        } else if rng.chance(0.55) {
            j.pos = Vec2(clamp(j.home.x + rng.range(-0.15, 0.15), 0.08, 0.92) * bounds.x, bounds.y + r)
            j.heading = rng.range(-0.35, 0.35)
        } else {
            let left = j.home.x < 0.5
            j.pos = Vec2(left ? -r : bounds.x + r, rng.range(0.3, 0.75) * bounds.y)
            j.heading = (left ? 1 : -1) * rng.range(0.7, 1.1)
        }
        j.hang()
        return j
    }

    func isGone(_ j: Jelly) -> Bool {
        let m = j.radius + j.reach + 6
        return j.pos.y + m < 0 || j.pos.y - j.radius > bounds.y + 6 || j.pos.x + m < 0 || j.pos.x - m > bounds.x
    }

    /// Where a jelly is making for: a spot in its own patch that wanders over minutes, or out of the water.
    func target(for j: Jelly) -> Vec2 {
        if j.leaving, j.crossDir != 0 {
            // Out the far side at about its own height (never up and over the top).
            return Vec2(j.crossDir > 0 ? 4 * bounds.x : -3 * bounds.x, max(j.pos.y, 0.32 * bounds.y))
        }
        if let off = j.bloomOffset, let b = bloom {
            return b.centre + off
        }
        if j.leaving {
            if j.visitor || j.pos.y < bounds.y * 0.45 { return Vec2(j.pos.x + (j.visitor ? 0 : 40 * unit), -4 * bounds.y) }
            return Vec2(j.pos.x < bounds.x / 2 ? -3 * bounds.x : 4 * bounds.x, j.pos.y - 0.2 * bounds.y)
        }
        let o = j.noiseOffset
        let edge = (j.radius * 1.2 + 6) / bounds.x
        let roam = j.crossDir != 0 ? 0.12 : 0.42
        let tx = clamp(j.home.x + roam * (Noise.smooth(time * 0.0042 + o, seed: swimSeed) - 0.5), edge, 1 - edge)
        let n = Noise.smooth(time * 0.0058 + o + 50, seed: swimSeed &+ 1) - 0.5
        let ty: Double
        if j.kind == .mane {
            ty = 0.16 + 0.2 * (n + 0.5)
        } else {
            let top = (j.radius * j.aspect + 4) / bounds.y
            ty = clamp(j.home.y + 0.36 * n, max(0.08, top), 0.9)
        }
        return Vec2(tx * bounds.x, ty * bounds.y)
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        if let h = hand, sinceMove < 1 {
            // The water's own light, stirred: a wake of sparks along the way.
            wakeCarry = min(8, wakeCarry + p.distance(to: h) / (2.4 * unit))
            let n = Int(wakeCarry)
            wakeCarry -= Double(n)
            for k in 0..<n {
                let q = Vec2.lerp(h, p, (Double(k) + rng.unit()) / Double(n))
                    + Vec2(rng.range(-2.5, 2.5), rng.range(-2.5, 2.5)) * unit
                sparks.spawn(q, Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(1.5, 6.5) * unit), life: rng.range(0.6, 1.5))
            }
        }
        hand = p
        sinceMove = 0
    }

    public func pointerLeft() {
        hand = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerMoved(x: x, y: y)
        guard let c = hand else { return }
        pulseIDs += 1
        let far = max(max(c.x, bounds.x - c.x), 0) + max(max(c.y, bounds.y - c.y), 0)
        let speed = 64 * unit
        pulses.append(Pulse(id: pulseIDs, center: c, speed: speed, life: min(far, bounds.x + bounds.y) / speed + 0.5))
        // Old pulses make room: past the cap the oldest fade out quickly; never is a new click refused.
        let live = pulses.reduce(0) { $0 + ($1.hurried ? 0 : 1) }
        if live > Self.pulseCap {
            var over = live - Self.pulseCap
            for i in pulses.indices where !pulses[i].hurried && over > 0 {
                pulses[i].hurried = true
                over -= 1
            }
        }
        // However fast the clicks come, the list stays short: the faded-out go first.
        while pulses.count > Self.pulseCap * 2 { pulses.removeFirst() }
        for _ in 0..<16 {
            sparks.spawn(c, Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(8, 26) * unit), life: rng.range(0.5, 1.2))
        }
        handGlow = 1
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        sinceMove += dt
        water.update(time: time)
        current = 1.2 * unit * Noise.wander(time * 0.011, seed: swimSeed &+ 5)
        bandAmp = 1.6 * unit * Noise.wander(time * 0.007 + 40, seed: swimSeed &+ 6)
        bandPhase = time * 0.013
        let period = 3.3 + 0.5 * Noise.wander(time * 0.004 + 9, seed: swimSeed &+ 10)
        beat += dt / period
        beat -= beat.rounded(.down)
        // Minutes in step, minutes out of it.
        syncPull = smoothstep(0.45, 0.75, Noise.smooth(time * 0.0055 + 300, seed: swimSeed &+ 11))
        handGlow = max(0, handGlow - dt / 1.2)
        if hand != nil, sinceMove < 0.4 { handGlow = max(handGlow, 0.55) }

        updatePulses(dt)
        updateBloom(dt)
        updateJellies(dt)
        for i in floorJellies.indices {
            floorJellies[i].update(dt: dt, time: time, hand: hand, unit: unit, width: bounds.x)
            floorJellies[i].y = floorY(at: floorJellies[i].x)
        }
        snow.update(dt: dt, time: time, width: size.width, height: size.height, current: current,
                    hand: hand, unit: unit, rng: &rng)
        sparks.update(dt: dt)
        updateVisitors(dt)
    }

    func updatePulses(_ dt: Double) {
        for i in pulses.indices {
            pulses[i].age += dt
            if pulses[i].hurried { pulses[i].strength = max(0, pulses[i].strength - dt / 0.6) }
        }
        pulses.removeAll { $0.age >= $0.life || $0.strength <= 0 }
        for p in pulses where p.strength > 0.5 {
            let r = p.radius
            // Everything the front has reached lights once.
            for j in jellies where j.litBy < p.id && j.pos.distance(to: p.center) <= r {
                j.flash = 1
                j.litBy = p.id
                j.wake()
            }
            for i in floorJellies.indices where floorJellies[i].litBy < p.id && floorJellies[i].centre.distance(to: p.center) <= r {
                floorJellies[i].flash = 1
                floorJellies[i].litBy = p.id
            }
            let band = 5 * unit
            for i in 0..<snow.count {
                let dx = snow.x[i] - p.center.x, dy = snow.y[i] - p.center.y
                let d = (dx * dx + dy * dy).squareRoot()
                if abs(d - r) < band { snow.lit[i] = 1 }
            }
            // The front throws a few sparks of its own while it is strong.
            if p.fade > 0.3 {
                for _ in 0..<3 {
                    let a = rng.range(0, 2 * .pi)
                    let q = p.center + Vec2.angle(a) * (r - rng.range(0, 6) * unit)
                    guard q.x >= 0, q.y >= 0, q.x < bounds.x, q.y < bounds.y else { continue }
                    sparks.spawn(q, Vec2.angle(a) * (rng.range(2, 8) * unit), life: rng.range(0.4, 0.9))
                }
            }
        }
    }

    /// The current at a height: the whole column's drift plus its band.
    @inline(__always)
    func currentAt(_ y: Double) -> Double {
        current + bandAmp * sin(y / bounds.y * 5.2 + bandPhase)
    }

    func updateJellies(_ dt: Double) {
        let push = 82 * unit
        // Everyone's place, depth and size, read once (the spacing pass below reads them n² times).
        let n = jellies.count
        for (i, j) in jellies.enumerated() {
            spaceX[i] = j.pos.x; spaceY[i] = j.pos.y; spaceD[i] = j.depth; spaceR[i] = j.radius
        }
        for (ji, j) in jellies.enumerated() {
            if !j.visitor, !j.leaving {
                j.stayLeft -= dt
                if j.stayLeft <= 0 { j.leaving = true }
            }
            if j.crossDir != 0, !j.leaving {
                j.home.x += j.crossDir * j.crossRate * dt
                if j.home.x < 0.03 || j.home.x > 0.97 { j.leaving = true }
            }
            let goal = target(for: j)
            let to = goal - j.pos
            var want: Double
            if j.leaving {
                want = atan2(to.x, -to.y)
                j.wake()
            } else {
                // Height as a moon jelly keeps it: it rows up to its spot, then hangs, sinking, until it
                // is a little below and rows again (and it always hangs at the top of the water). Sideways
                // it leans while it rows, and the water carries it a little while it hangs.
                let dist = to.length
                let near = smoothstep(0.03 * bounds.y, 0.14 * bounds.y, dist)
                want = (dist > 1e-6 ? atan2(to.x, -to.y) : 0) * near
                    + 0.3 * Noise.wander(time * 0.05 + j.noiseOffset, seed: swimSeed &+ 3)
                let top = j.radius * j.aspect + 4
                if j.mode == .swim, to.y > 0.06 * bounds.y || j.pos.y < top { j.rest(for: rng.range(5, 12)) }
                let margin = j.radius * 0.5
                if j.mode == .rest, j.pos.y > top,
                   to.y < -0.04 * bounds.y || j.pos.x < margin || j.pos.x > bounds.x - margin || j.pos.y > bounds.y - margin {
                    j.wake()
                }
            }
            let flow = currentAt(j.pos.y)
            var drift = Vec2(flow * (1 - 0.5 * j.depth), 0)
            if j.mode == .rest, !j.leaving { drift.x += clamp(to.x * 0.03, -1.6 * unit, 1.6 * unit) }
            // A bloom rides its own current: the crowd is carried along together.
            if j.bloomOffset != nil, let b = bloom { drift.x += b.dir * b.speed * 0.85 }
            if let hand {
                // The pointer: a gentle push away, and a turn away from it.
                let d = j.pos - hand
                let reach = push * (1 - 0.3 * j.depth) + j.radius
                let dist = d.length
                if dist < reach, dist > 1e-6 {
                    let k = 1 - dist / reach
                    drift += d * (14 * unit * k * k / dist)
                    want = atan2(d.x, -d.y)
                    if k > 0.3 { j.wake() }
                }
            }
            // A little room from any jelly at about its own depth (at other depths they pass in parallax).
            let jd = j.depth, jr = j.radius
            for o in 0..<n where o != ji && abs(spaceD[o] - jd) < 0.12 {
                let d = Vec2(j.pos.x - spaceX[o], j.pos.y - spaceY[o])
                let room = (jr + spaceR[o]) * 1.25
                if abs(d.x) >= room || abs(d.y) >= room { continue }
                let dist = d.length
                if dist < room, dist > 1e-6 {
                    let k = 1 - dist / room
                    drift += d * (6 * unit * k / dist)
                }
            }
            // A jelly is prettiest near upright: it leans into a turn but never rows on its side (the
            // big mane least of all); height it loses by hanging, not by diving.
            let lean = j.kind == .mane ? 0.6 : 0.85
            want = clamp(angleDelta(from: 0, to: want), -lean, lean)
            let pull = j.bloomOffset != nil ? 1 : syncPull
            j.swim(dt: dt, want: want, drift: drift, beat: beat, pull: pull)
            j.updateTentacles(dt: dt, time: time, current: flow)
        }
        // Whoever has gone is gone (a leaver out of any side, anyone sunk out of the bottom); a newcomer
        // only once it has been in view, or if it never makes it in. A resident is replaced.
        var i = 0
        while i < jellies.count {
            let j = jellies[i]
            if !j.arrived, j.pos.x > 0, j.pos.x < bounds.x, j.pos.y > 0, j.pos.y < bounds.y { j.arrived = true }
            let gone = j.arrived
                ? isGone(j) && (j.leaving || j.visitor || j.pos.y - j.radius > bounds.y + 6)
                : j.age > 150
            if gone { jellies.remove(at: i) } else { i += 1 }
        }
        for layer in 0..<3 {
            let residents = jellies.reduce(0) { $0 + (!$1.visitor && $1.layer == layer ? 1 : 0) }
            if residents < wanted[layer], jellies.count < Self.jellyCap {
                add(enteringJelly(layer: layer))
                arrivals += 1
            }
        }
    }

    func updateBloom(_ dt: Double) {
        guard var b = bloom else {
            nextBloom -= dt
            if nextBloom <= 0 { startBloom() }
            return
        }
        b.age += dt
        b.centre.x += b.dir * b.speed * dt
        b.centre.y += 0.6 * unit * Noise.wander(time * 0.02, seed: swimSeed &+ 12) * dt
        b.spawnIn -= dt
        if b.left > 0, b.spawnIn <= 0, jellies.count < Self.jellyCap {
            b.spawnIn = rng.range(0.8, 2.6)
            b.left -= 1
            let roll = rng.unit()
            let layer = roll < 0.12 ? 0 : roll < 0.68 ? 1 : 2
            let kind = rng.chance(0.85) ? b.kind : JellyKind.pick(&rng, layer: layer)
            let j = makeJelly(kind == .mane ? .moon : kind, layer: layer, at: .zero, heading: 0, visitor: true)
            let a = rng.range(0, 2 * .pi), r = rng.unit().squareRoot()
            j.bloomOffset = Vec2(cos(a) * r * 0.3 * bounds.x, sin(a) * r * 0.26 * bounds.y)
            let y = clamp(b.centre.y + j.bloomOffset!.y, 0.1 * bounds.y, 0.9 * bounds.y)
            j.pos = Vec2(b.dir > 0 ? -j.radius - rng.range(0, 30) * unit : bounds.x + j.radius + rng.range(0, 30) * unit, y)
            j.heading = b.dir * rng.range(0.5, 0.9)
            j.hang()
            add(j)
        }
        if b.dir > 0 ? b.centre.x > 1.3 * bounds.x : b.centre.x < -0.3 * bounds.x {
            // Through: the crowd swims on out the far side.
            for j in jellies where j.bloomOffset != nil {
                j.bloomOffset = nil
                j.crossDir = b.dir
                j.leaving = true
            }
            bloom = nil
            nextBloom = rng.range(360, 720)
            return
        }
        bloom = b
    }

    func startBloom() {
        let dir: Double = rng.chance(0.5) ? 1 : -1
        let roll = rng.unit()
        let kind: JellyKind = roll < 0.45 ? .moon : roll < 0.65 ? .mauve : roll < 0.85 ? .crystal : .nettle
        bloom = Bloom(centre: Vec2(dir > 0 ? -0.2 * bounds.x : 1.2 * bounds.x, rng.range(0.3, 0.6) * bounds.y),
                      dir: dir, speed: rng.range(3.2, 4.6) * unit, kind: kind, left: rng.int(18, 28))
        blooms += 1
    }

    func updateVisitors(_ dt: Double) {
        // A swarm of thimbles rising through, a few at a time.
        nextSwarm -= dt
        if nextSwarm <= 0, swarmLeft == 0 {
            nextSwarm = rng.range(300, 700)
            swarmLeft = rng.int(14, 24)
            swarmX = rng.range(0.2, 0.8) * bounds.x
            swarmIn = 0
        }
        if swarmLeft > 0 {
            swarmIn -= dt
            if swarmIn <= 0 {
                swarmIn = rng.range(0.4, 1.6)
                swarmLeft -= 1
                if jellies.count < Self.jellyCap {
                    let p = Vec2(swarmX + rng.range(-60, 60) * unit, bounds.y + 8 * unit)
                    let j = makeJelly(.thimble, layer: rng.int(0, 1), at: p, heading: rng.range(-0.3, 0.3), visitor: true)
                    j.leaving = true
                    j.hang()
                    add(j)
                }
            }
        }
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let px = canvas.pixels, w = size.width, h = size.height
        water.paint(into: px, time: time)

        // Light into the water first (it is the water's own palette): every jelly's halo, the pulses, the
        // pointer's glow.
        for j in jellies {
            let centre = j.pos + j.axis * (j.bellH * 0.35)
            let amount = (1.15 - 0.85 * j.depth) * (j.mode == .rest ? 0.75 : 1) + 3.2 * j.flash
            let reach = j.layer == 2 ? 2.6 : j.layer == 1 ? 1.9 : 1.55
            water.addGlow(px, cx: centre.x, cy: centre.y, radius: j.radius * (reach + 0.7 * j.flash), amount: amount)
        }
        for f in floorJellies {
            let c = f.centre
            water.addGlow(px, cx: c.x, cy: c.y - f.radius * 0.4, radius: f.radius * (2.1 + 0.7 * f.flash), amount: 1.1 + 3 * f.flash)
        }
        for p in pulses {
            let r = p.radius
            water.addRing(px, cx: p.center.x, cy: p.center.y, inner: r - 14 * unit, outer: r + 2 * unit, amount: 2.4 * p.fade)
        }
        if let hand, handGlow > 0.02 {
            water.addGlow(px, cx: hand.x, cy: hand.y, radius: 11 * unit, amount: 2.2 * handGlow)
        }

        // Far to near, the snow between the far crowd and the rest.
        var k = 0
        while k < jellies.count, jellies[k].layer == 2 { jellies[k].draw(px, width: w, height: h, time: time); k += 1 }
        snow.draw(px, width: w, height: h)
        for f in floorJellies { f.draw(px, width: w, height: h, time: time, floor: f.y) }
        while k < jellies.count { jellies[k].draw(px, width: w, height: h, time: time); k += 1 }
        sparks.draw(px, width: w, height: h)

        // The pointer's stand-in while it moves: a bright mote of the water's light.
        if let hand, sinceMove < 1.6 {
            let x = ifloor(hand.x), y = ifloor(hand.y)
            let ramp = JellyPalette.teal
            let core = sinceMove < 0.8 ? ramp.rim : ramp.mid
            let arm = sinceMove < 0.8 ? ramp.mid : ramp.body
            Jelly.plot(px, w, h, x, y, core)
            Jelly.plot(px, w, h, x - 1, y, arm); Jelly.plot(px, w, h, x + 1, y, arm)
            Jelly.plot(px, w, h, x, y - 1, arm); Jelly.plot(px, w, h, x, y + 1, arm)
        }
    }
}
