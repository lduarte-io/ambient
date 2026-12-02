import Foundation

// Who lives on the shore and what the sea leaves there.
//
// Sandpipers keep to the water's edge in a loose flock: they chase each draining sheet down the slope to
// probe the sand it leaves and run up ahead of each new one, legs a blur; now and then the flock lifts,
// flies along the beach with its white wing bars showing, and lands elsewhere; once in a long while it
// leaves altogether and comes back. A gull's shadow, or the pointer (itself a gull's shadow), scatters
// them. A crab sidles about the upper beach, waves its claws, digs in and is gone, and comes up somewhere
// else. Gulls cross over their own small shadows, and now and then one lands at the water's edge. Waves
// leave shells, pebbles and weed at the top of their run and take them back; the highest water's weed lies
// in a wrack line, carried up by any sheet that reaches it; once in a while a jellyfish or a starfish is
// stranded and, later, reclaimed. Under the water: beds of weed and a shoal of small fish. A click on the
// sand leaves a footprint the next water to reach it washes away (somebody else builds the sandcastles);
// a click on the water is a splash and a spreading ring.

struct ShoreItem {
    enum Kind: Int, CaseIterable { case shell, cockle, pebble, weed, jelly, star }
    var kind: Kind
    var p: Vec2
    var angle: Double
    var variant: Int
    var age = 0.0
    /// Seconds it has been rolling in the water (it settles when the water leaves it).
    var tumbling = 0.0
}

struct ShoreFootprint {
    var p: Vec2
    var angle: Double
    var left: Bool
    /// 1 crisp … 0 washed away.
    var depth = 1.0
}

struct ShoreCastle {
    var p: Vec2
    /// 1 as built … 0 washed flat.
    var height = 1.0
    var seed: UInt64
    /// Still being built (it grows until it stands, or the water finds it).
    var rising = false
}

struct Sandpiper {
    enum Mode { case foraging, flying, away }
    var p: Vec2
    var v = Vec2.zero
    var heading = 0.0
    var mode = Mode.foraging
    /// 0 on the sand … 1 in the air.
    var alt = 0.0
    var gait = 0.0
    /// How far up the sand from the water's edge it likes to probe, and its place across the flock.
    var gap: Double
    var slot: Double
    var peck = 0.0
    var nextPeck: Double
    var flightLeft = 0.0
    var land = Vec2.zero
    var flap = 0.0
    /// +1 facing right, −1 left (it turns to face the way it runs).
    var facing = 1.0
    let seed: UInt64
}

/// A gull: `p` is the place on the ground under it (where its shadow falls with the sun overhead); the
/// bird itself is drawn lifted by its height. Most cross and are gone; some come down to stand at the
/// water's edge a while.
struct ShoreGull {
    enum Mode { case crossing, landing, standing, leaving }
    var p: Vec2
    var v: Vec2
    var flap = 0.0
    /// 0 gliding … 1 flapping.
    var flapping = 0.0
    var span: Double
    var turnSeed: UInt64
    var age = 0.0
    var mode = Mode.crossing
    /// 0 on the sand … 1 at its cruising height.
    var alt = 1.0
    var target = Vec2.zero
    var timer = 0.0
    var facing = 1.0
    var step = 0.0
}

/// A ring a splash leaves on the water.
struct ShoreRing {
    var p: Vec2
    var age = 0.0
}

/// A fish of the shoal: its place in it, and the beat of its tail.
struct ShoreFish {
    var off: Vec2
    var phase: Double
}

/// A frond of weed: rooted at a fixed place in a bed, swaying with the water.
struct ShoreKelp {
    var x: Double
    var y: Double
    var length: Int
    var phase: Double
}

/// A bed of weed on the bottom, seen from above through the water: an irregular dark blot (its shape made
/// once: 2 inside, 1 the dithered rim, 0 outside) that the fronds sway over.
struct ShoreKelpBed {
    var x0: Int
    var y0: Int
    var w: Int
    var h: Int
    var mask: [UInt8]
}

struct ShoreCrab {
    enum Mode { case hidden, emerging, walking, pausing, digging }
    var mode = Mode.hidden
    var p = Vec2.zero
    var dir = 1.0
    var target = Vec2.zero
    var timer = 0.0
    var gait = 0.0
    /// 0 up on the sand … 1 buried.
    var sink = 1.0
    var claw = 0.0
    var walked = 0.0
}

final class ShoreLife {
    let W: Int
    let H: Int
    let unit: Double
    var rng: SplitMix64

    var birds: [Sandpiper] = []
    var flockX: Double
    var flockAway = 0.0
    var nextLeave: Double
    private(set) var flights = 0
    private(set) var leavings = 0

    var gulls: [ShoreGull] = []
    static let gullCapacity = 6
    var nextGull: Double
    private(set) var gullsPassed = 0
    private(set) var gullsLanded = 0
    /// The pointer's gull: where it is, how present (0 … 1), and its own little state.
    var handGull: ShoreGull
    var handGullFade = 0.0
    var handGullDive = 0.0

    // Under the water: a shoal of small fish (a moving shadow over the sandy bottom), weed on the bed.
    var shoal: [ShoreFish] = []
    var shoalP: Vec2
    var shoalHeading: Double
    var shoalFright = 0.0
    let shoalSeed: UInt64
    private(set) var shoalDarts = 0
    var kelp: [ShoreKelp] = []
    var beds: [ShoreKelpBed] = []

    // Rings on the water where something splashed.
    var rings: [ShoreRing] = []
    static let ringCapacity = 14
    static let ringLife = 1.4
    static let printCapacity = 40
    static let castleCapacity = 3
    var nextCastle: Double
    private(set) var castlesBuilt = 0

    var crab = ShoreCrab()
    var holes: [Vec2] = []
    private(set) var crabDigs = 0

    var items: [ShoreItem] = []
    static let itemCapacity = 48
    var nextRare: Double
    private(set) var deposited = 0
    private(set) var taken = 0
    private(set) var stranded = 0
    private(set) var reclaimed = 0

    /// The wrack line: per column, the row the weed lies along (the highest the water has carried it)
    /// and how much lies there (0 … 255); and each column's small fixed wobble off the line.
    var wrackY: [Float]
    var wrack: [Float]
    let wrackWob: [Int8]
    let wrackSeed: UInt64
    private(set) var wrackCarried = 0

    var prints: [ShoreFootprint] = []
    var castles: [ShoreCastle] = []
    private(set) var washedPrints = 0
    private(set) var washedCastles = 0

    init(width: Int, height: Int, unit: Double, seed: UInt64, sea: ShoreSea) {
        W = width
        H = height
        self.unit = unit
        rng = SplitMix64(seed: seed)
        flockX = Double(width) * rng.range(0.25, 0.75)
        nextLeave = rng.range(500, 1100)
        nextGull = rng.range(8, 30)
        nextRare = rng.range(120, 300)
        handGull = ShoreGull(p: .zero, v: .zero, span: 1, turnSeed: rng.next())
        nextCastle = rng.range(40, 120)
        shoalSeed = rng.next()
        // The last high water's wrack line: weed in clumps and gaps along the top of the wet sand.
        wrackSeed = rng.next()
        var wy = [Float](repeating: 0, count: width), wd = wy
        var wob = [Int8](repeating: 0, count: width)
        for x in 0..<width {
            let a = ShoreSea.along(Double(x) / (55 * unit), seed: wrackSeed)
            let y = sea.shoreBase[x] + sea.tideAmplitude + (0.085 + 0.035 * a) * Double(height)
            wy[x] = Float(min(Double(height) - 6 * unit, y))
            wd[x] = Float(255 * smoothstep(0.3, 0.72, ShoreSea.along(Double(x) / (28 * unit) + 7, seed: wrackSeed &+ 1)))
            wob[x] = Int8(clamp(Int((2.4 * (ShoreSea.along(Double(x) / 6 + 3, seed: wrackSeed &+ 2) - 0.5)).rounded()), -2, 2))
        }
        wrackY = wy
        wrack = wd
        wrackWob = wob
        shoalHeading = rng.range(0, 2 * .pi)
        shoalP = Vec2(Double(width) * rng.range(0.25, 0.75), sea.meanShore - 0.16 * Double(height))
        for _ in 0..<rng.int(22, 30) {
            let a = rng.range(0, 2 * .pi), r = rng.unit().squareRoot()
            shoal.append(ShoreFish(off: Vec2(cos(a) * r * 17 * unit, sin(a) * r * 8 * unit), phase: rng.range(0, 6)))
        }
        // Beds of weed on the bottom, below the lowest water: dark blots with ragged edges (flattened by
        // the slant), fronds swaying over them.
        let bedSeed = rng.next()
        for k in 0..<rng.int(3, 5) {
            let cx = (Double(k) + rng.range(0.15, 0.85)) / 5 * Double(width) + rng.range(-0.05, 0.05) * Double(width)
            let base = sea.shoreBase[clamp(Int(cx), 0, width - 1)] - sea.tideAmplitude
            let cy = base - rng.range(0.1, 0.32) * Double(height)
            let rx = rng.range(14, 30) * unit, ry = rng.range(5, 10) * unit
            let x0 = Int((cx - rx * 1.3).rounded(.down)), y0 = Int((cy - ry * 1.3).rounded(.down))
            let w = Int(rx * 2.6) + 2, h = Int(ry * 2.6) + 2
            var mask = [UInt8](repeating: 0, count: w * h)
            let s = bedSeed &+ UInt64(k) &* 977
            for j in 0..<h {
                for i in 0..<w {
                    let px = Double(x0 + i) + 0.5, py = Double(y0 + j) + 0.5
                    let dx = (px - cx) / rx, dy = (py - cy) / ry
                    let ragged = Noise.smooth(px / (6 * unit), py / (3 * unit), seed: s) - 0.5
                    let e = dx * dx + dy * dy + 0.9 * ragged
                    mask[j * w + i] = e < 0.62 ? 2 : e < 0.95 ? 1 : 0
                }
            }
            beds.append(ShoreKelpBed(x0: x0, y0: y0, w: w, h: h, mask: mask))
            for _ in 0..<rng.int(7, 13) {
                let a = rng.range(0, 2 * .pi), r = rng.unit().squareRoot() * 0.75
                kelp.append(ShoreKelp(x: cx + cos(a) * r * rx, y: cy + sin(a) * r * ry,
                                      length: max(2, Int((Double(rng.int(3, 6)) * min(1, unit)).rounded())),
                                      phase: rng.range(0, 6)))
            }
        }
        let n = rng.int(4, 7)
        for k in 0..<n {
            let x = flockX + (Double(k) - Double(n) / 2) * rng.range(7, 14) * unit
            let ex = Int(clamp(x, 0, Double(W - 1)))
            let gap = rng.range(3, 8) * unit
            birds.append(Sandpiper(p: Vec2(x, Double(sea.edge[ex]) + gap), heading: rng.chance(0.5) ? 0 : .pi,
                                   gap: gap, slot: x - flockX, nextPeck: rng.range(0.3, 2), seed: rng.next()))
        }
        // The crab starts out about its business on the upper beach.
        crab.mode = .walking
        crab.sink = 0
        crab.p = upperBeachSpot(sea)
        crab.target = upperBeachSpot(sea)
        crab.timer = rng.range(20, 50)
        // The last high tide's wrack line: weed, shells and pebbles strewn along where it reached.
        let wrackSeed = rng.next()
        let line = Double(H) * rng.range(0.83, 0.88)
        for _ in 0..<rng.int(10, 15) {
            let x = rng.range(0.03, 0.97) * Double(W)
            let y = line + (Noise.smooth(x / (60 * unit), seed: wrackSeed) - 0.5) * 16 * unit + rng.range(-2, 2) * unit
            guard y < Double(H) - 4 * unit, y > Double(sea.edge[clamp(Int(x), 0, W - 1)]) + 6 * unit else { continue }
            let kind: ShoreItem.Kind = [.weed, .weed, .shell, .cockle, .pebble, .weed, .shell][rng.int(0, 6)]
            items.append(ShoreItem(kind: kind, p: Vec2(x, y), angle: rng.range(0, 2 * .pi), variant: rng.int(0, 3)))
        }
        // And a few nearer the water from the falling tide.
        for _ in 0..<rng.int(2, 4) {
            let x = rng.range(0.05, 0.95) * Double(W)
            let y = Double(sea.shoreY[clamp(Int(x), 0, W - 1)]) + rng.range(0.08, 0.22) * Double(H)
            guard y < Double(H) - 4 * unit else { continue }
            let kind: ShoreItem.Kind = [.shell, .cockle, .pebble, .weed][rng.int(0, 3)]
            items.append(ShoreItem(kind: kind, p: Vec2(x, y), angle: rng.range(0, 2 * .pi), variant: rng.int(0, 3)))
        }
    }

    func upperBeachSpot(_ sea: ShoreSea) -> Vec2 {
        let x = rng.range(0.08, 0.92) * Double(W)
        let ex = clamp(Int(x), 0, W - 1)
        let lo = Double(sea.edge[ex]) + 0.12 * Double(H)
        let y = rng.range(min(lo, Double(H) - 12 * unit), Double(H) - 8 * unit)
        return Vec2(x, y)
    }

    @inline(__always) func edgeAt(_ sea: ShoreSea, _ x: Double) -> Double {
        Double(sea.edge[clamp(Int(x), 0, W - 1)])
    }

    @inline(__always) func edgeVelAt(_ sea: ShoreSea, _ x: Double) -> Double {
        Double(sea.edgeVel[clamp(Int(x), 0, W - 1)])
    }

    // MARK: The hand

    /// A scare at `p` (the pointer, a click, a gull's shadow): the sandpipers near it run, the nearest fly.
    func scare(at p: Vec2, reach: Double, fly: Bool, sea: ShoreSea) {
        let u = unit
        var anyFlew = false
        for i in birds.indices where birds[i].mode == .foraging {
            let d = birds[i].p.distance(to: p)
            guard d < reach else { continue }
            if fly || d < reach * 0.4 {
                takeOff(i, from: p)
                anyFlew = true
            } else {
                let away = (birds[i].p - p).normalized
                birds[i].v = birds[i].v + away * (60 * u)
            }
        }
        if anyFlew {
            flights += 1
            // The rest of the flock goes with them.
            for i in birds.indices where birds[i].mode == .foraging && birds[i].p.distance(to: p) < reach * 2.2 {
                takeOff(i, from: p)
            }
            // They land well away along the beach.
            let side: Double = p.x < Double(W) / 2 ? 1 : -1
            var to = p.x + side * rng.range(0.3, 0.55) * Double(W)
            if to < 0.08 * Double(W) || to > 0.92 * Double(W) { to = p.x - side * rng.range(0.3, 0.5) * Double(W) }
            flockX = clamp(to, 0.08 * Double(W), 0.92 * Double(W))
            for i in birds.indices where birds[i].mode == .flying {
                let lx = clamp(flockX + birds[i].slot + rng.range(-6, 6) * u, 4, Double(W) - 4)
                birds[i].land = Vec2(lx, edgeAt(sea, lx) + birds[i].gap)
            }
        }
    }

    private func takeOff(_ i: Int, from p: Vec2) {
        var b = birds[i]
        b.mode = .flying
        b.flightLeft = rng.range(2.2, 4.5)
        let away = (b.p - p).normalized
        b.v = Vec2(away.x * 30 + (away.x >= 0 ? 40 : -40), away.y * 18 - 10) * unit
        birds[i] = b
    }

    // MARK: Update

    func update(dt: Double, sea: ShoreSea, hand: Vec2?, handMoving: Bool, daylight: Double, time: Double) {
        updateBirds(dt, sea: sea, hand: hand, time: time)
        updateGulls(dt, sea: sea, hand: hand, daylight: daylight, time: time)
        updateHandGull(dt, hand: hand, moving: handMoving, time: time)
        updateShoal(dt, sea: sea, hand: hand, time: time)
        for i in rings.indices { rings[i].age += dt }
        rings.removeAll { $0.age >= Self.ringLife }
        updateCrab(dt, sea: sea, hand: hand)
        updateItems(dt, sea: sea)
        updateMarks(dt, sea: sea)
    }

    private func updateBirds(_ dt: Double, sea: ShoreSea, hand: Vec2?, time: Double) {
        let u = unit
        // The flock drifts along the beach, and now and then leaves altogether.
        if flockAway > 0 {
            flockAway -= dt
            if flockAway <= 0 {
                // Back, in over a side, landing near the middle.
                let from: Double = rng.chance(0.5) ? -20 * u : Double(W) + 20 * u
                flockX = Double(W) * rng.range(0.3, 0.7)
                for i in birds.indices {
                    let lx = clamp(flockX + birds[i].slot, 4, Double(W) - 4)
                    birds[i].p = Vec2(from + rng.range(-8, 8) * u, edgeAt(sea, lx) + rng.range(10, 30) * u)
                    birds[i].mode = .flying
                    birds[i].alt = 1
                    birds[i].flightLeft = 3.5
                    birds[i].land = Vec2(lx, edgeAt(sea, lx) + birds[i].gap)
                    birds[i].v = (birds[i].land - birds[i].p).normalized * (70 * u)
                }
            }
        } else {
            nextLeave -= dt
            if nextLeave <= 0, birds.allSatisfy({ $0.mode == .foraging }) {
                nextLeave = rng.range(700, 1500)
                flockAway = rng.range(60, 180)
                leavings += 1
                let side: Double = rng.chance(0.5) ? -1 : 1
                for i in birds.indices {
                    birds[i].mode = .away
                    birds[i].flightLeft = 6
                    birds[i].v = Vec2(side * rng.range(70, 95), rng.range(-12, 6)) * u
                }
            }
        }
        let drift = Noise.wander(time / 70, seed: birds.first?.seed ?? 1) * 6 * u
        flockX = clamp(flockX + drift * dt, 0.06 * Double(W), 0.94 * Double(W))

        if let h = hand {
            // The pointer is a gull's shadow: the birds near it run, and from close, fly.
            for i in birds.indices where birds[i].mode == .foraging && birds[i].p.distance(to: h) < 16 * u {
                scare(at: h, reach: 40 * u, fly: true, sea: sea)
                break
            }
        }
        for g in gulls where g.mode != .standing && birds.contains(where: { $0.mode == .foraging && $0.p.distance(to: g.p) < 10 * u }) {
            scare(at: g.p, reach: 26 * u, fly: false, sea: sea)
        }

        for i in birds.indices {
            var b = birds[i]
            switch b.mode {
            case .away:
                b.alt = min(1, b.alt + dt / 0.5)
                b.p += b.v * dt
                b.flap += dt * 2 * .pi * 7
            case .flying:
                b.alt = b.flightLeft > 0.8 ? min(1, b.alt + dt / 0.45) : max(0, b.alt - dt / 0.8)
                b.flightLeft -= dt
                let to = b.land - b.p
                let want = b.flightLeft > 1.2 ? b.v.normalized * (75 * u) : to * (1 / max(0.3, b.flightLeft))
                b.v = b.v + (want - b.v) * approach(dt, 0.5)
                if b.flightLeft > 1.2, to.length > 30 * u {
                    b.v = b.v + (to.normalized * (80 * u) - b.v) * approach(dt, 1.2)
                }
                b.p += b.v * dt
                b.flap += dt * 2 * .pi * 7.5
                if b.flightLeft <= 0 {
                    b.mode = .foraging
                    b.alt = 0
                    b.v = .zero
                }
            case .foraging:
                let ey = edgeAt(sea, b.p.x)
                let ev = edgeVelAt(sea, b.p.x)
                var want = Vec2(flockX + b.slot + Noise.wander(time / 9, seed: b.seed) * 8 * u, ey + b.gap)
                var top = 32 * u
                let ahead = b.p.y - ey
                if ev > 6 * u, ahead < b.gap + 14 * u {
                    // A sheet coming up: run ahead of it.
                    want.y = ey + b.gap + 4 * u + Double(ev) * 0.3
                    top = 85 * u
                } else if ev < -2 * u {
                    // It is draining: follow it down to probe what it left.
                    want.y = ey + b.gap * 0.6
                    top = 55 * u
                }
                // Keep a little apart.
                for j in birds.indices where j != i && birds[j].mode == .foraging {
                    let d = b.p - birds[j].p
                    let dist = d.length
                    if dist < 4.5 * u, dist > 1e-6 { want = want + d.normalized * ((4.5 * u - dist) * 1.5) }
                }
                want.y = min(want.y, Double(H) - 3 * u)
                let to = want - b.p
                let dist = to.length
                let wantV = dist > 1.2 * u ? to.normalized * min(top, dist * 5) : .zero
                b.v = b.v + (wantV - b.v) * approach(dt, dist > 1.2 * u ? 0.08 : 0.15)
                b.p += b.v * dt
                // Never in the water (where it now stands).
                let here = edgeAt(sea, b.p.x)
                if b.p.y < here + 1 { b.p.y = here + 1 }
                let speed = b.v.length
                b.gait += dt * (6 + speed / u * 0.9)
                if abs(b.v.x) > 2.5 * u { b.facing = b.v.x > 0 ? 1 : -1 }
                if speed > 3 * u { b.heading = b.v.heading; b.peck = 0 } else {
                    b.nextPeck -= dt
                    if b.nextPeck <= 0 {
                        b.peck = rng.range(0.25, 0.5)
                        b.nextPeck = rng.range(0.4, 2.2)
                        if rng.chance(0.2) { b.facing = -b.facing }
                    }
                    b.peck = max(0, b.peck - dt)
                }
            }
            b.p.x = clamp(b.p.x, -60 * u, Double(W) + 60 * u)
            b.p.y = clamp(b.p.y, -40 * u, Double(H) + 20 * u)
            birds[i] = b
        }
    }

    private func updateGulls(_ dt: Double, sea: ShoreSea, hand: Vec2?, daylight: Double, time: Double) {
        let u = unit
        nextGull -= dt
        if nextGull <= 0 {
            nextGull = rng.range(22, 80)
            if daylight > 0.15, gulls.count < Self.gullCapacity {
                // In across an edge, out across another.
                let left = rng.chance(0.5)
                let y0 = rng.range(0.1, 0.9) * Double(H)
                let p = Vec2(left ? -24 * u : Double(W) + 24 * u, y0)
                let dir = Vec2(left ? 1 : -1, rng.range(-0.3, 0.3)).normalized
                var g = ShoreGull(p: p, v: dir * (rng.range(32, 58) * u), span: rng.range(0.9, 1.1), turnSeed: rng.next())
                if rng.chance(0.4), !gulls.contains(where: { $0.mode != .crossing }) {
                    // This one comes down to stand at the water's edge a while.
                    g.mode = .landing
                    let tx = rng.range(0.15, 0.85) * Double(W)
                    g.target = Vec2(tx, edgeAt(sea, tx) + 7 * u)
                }
                gulls.append(g)
                gullsPassed += 1
            }
        }
        for i in gulls.indices {
            var g = gulls[i]
            g.age += dt
            switch g.mode {
            case .crossing, .leaving:
                g.alt = min(1, g.alt + dt / 1.2)
                let turn = Noise.wander(g.age / 6, seed: g.turnSeed) * 0.35
                g.v = g.v.rotated(by: turn * dt)
                if g.v.length < 42 * u { g.v = g.v + g.v.normalized * (30 * u * dt) }
                g.p += g.v * dt
                let beat: Double = g.alt < 1 || Noise.smooth(g.age / 3, seed: g.turnSeed &+ 1) > 0.55 ? 1 : 0
                g.flapping += (beat - g.flapping) * approach(dt, 0.5)
            case .landing:
                g.target.y = min(Double(H) - 5 * u, max(g.target.y, edgeAt(sea, g.target.x) + 5 * u))
                let to = g.target - g.p
                let dist = to.length
                let speed = clamp(dist * 0.9, 14 * u, 55 * u)
                g.v = g.v + (to.normalized * speed - g.v) * approach(dt, 0.4)
                g.p += g.v * dt
                g.alt = clamp(dist / (60 * u), 0, 1)
                g.flapping += ((dist < 45 * u ? 1 : 0) - g.flapping) * approach(dt, 0.3)
                if dist < 2.5 * u {
                    g.mode = .standing
                    g.alt = 0
                    g.v = .zero
                    g.timer = rng.range(18, 45)
                    gullsLanded += 1
                }
            case .standing:
                g.timer -= dt
                // It steps back from the water that reaches for its feet, and follows it down again.
                let ey = edgeAt(sea, g.p.x)
                if ey > g.p.y - 4 * u {
                    g.p.y += 24 * u * dt
                    g.step += dt * 9
                } else if ey < g.p.y - 18 * u, edgeVelAt(sea, g.p.x) <= 0 {
                    g.p.y -= 5 * u * dt
                    g.step += dt * 5
                }
                // A sheet that outruns its walk: a flutter and a hop, never standing in the water.
                if g.p.y < ey + 2 * u { g.p.y = ey + 2 * u }
                g.p.y = min(g.p.y, Double(H) - 4 * u)
                let startled = hand.map { $0.distance(to: g.p) < 20 * u } ?? false
                if g.timer <= 0 || startled {
                    g.mode = .leaving
                    g.v = Vec2(g.facing * 34 * u, -9 * u)
                    g.flapping = 1
                }
            }
            if abs(g.v.x) > 2 * u { g.facing = g.v.x > 0 ? 1 : -1 }
            g.flap += dt * 2 * .pi * 2.6 * g.flapping
            gulls[i] = g
        }
        gulls.removeAll { g in
            g.p.x < -60 * u || g.p.x > Double(W) + 60 * u || g.p.y < -60 * u || g.p.y > Double(H) + 60 * u || g.age > 240
        }
    }

    /// The shoal keeps to the shallows between the bar and the beach, turning as one; the pointer (a
    /// gull over them) or a splash sends it darting away.
    private func updateShoal(_ dt: Double, sea: ShoreSea, hand: Vec2?, time: Double) {
        let u = unit
        shoalFright = max(0, shoalFright - dt / 1.6)
        if let h = hand, h.distance(to: shoalP) < 24 * u, shoalFright < 0.35 { dartShoal(from: h) }
        shoalHeading += Noise.wander(time / 7, seed: shoalSeed) * 0.9 * dt
        let shore = Double(sea.shoreY[clamp(Int(shoalP.x), 0, W - 1)])
        let lo = shore - 0.3 * Double(H), hi = shore - 16 * u
        var want = Vec2.zero
        if shoalP.x < 0.08 * Double(W) { want.x = 1 } else if shoalP.x > 0.92 * Double(W) { want.x = -1 }
        if shoalP.y < lo { want.y = 1 } else if shoalP.y > hi { want.y = -1 }
        if want.length > 0 {
            let d = want.heading - shoalHeading
            shoalHeading += clamp(atan2(sin(d), cos(d)), -1, 1) * 2.6 * dt
        }
        shoalP += Vec2.angle(shoalHeading) * ((9 + 62 * shoalFright) * u * dt)
        shoalP.x = clamp(shoalP.x, 2, Double(W) - 3)
        shoalP.y = clamp(shoalP.y, 4 * u, hi + 6 * u)
    }

    func dartShoal(from p: Vec2) {
        shoalFright = 1
        shoalHeading = (shoalP - p).heading + rng.range(-0.5, 0.5)
        shoalDarts += 1
    }

    /// A splash on the water: a ring that spreads. The oldest makes room.
    func splash(at p: Vec2) {
        if rings.count >= Self.ringCapacity { rings.removeFirst() }
        rings.append(ShoreRing(p: p))
    }

    private func updateHandGull(_ dt: Double, hand: Vec2?, moving: Bool, time: Double) {
        let u = unit
        var g = handGull
        g.age += dt
        if let h = hand {
            if handGullFade <= 0.01 { g.p = h; g.v = .zero }
            handGullFade = min(1, handGullFade + dt / 0.25)
            // It glides after the pointer; over a still one it circles.
            let target = moving ? h : h + Vec2.angle(time * 0.9) * (9 * u)
            let want = (target - g.p) * (1 / 0.3)
            g.v = g.v + (want - g.v) * approach(dt, 0.25)
            g.p += g.v * dt
        } else {
            // Gone: it flies on and fades.
            handGullFade = max(0, handGullFade - dt / 1.6)
            if g.v.length < 20 * u { g.v = (g.v.length > 1e-3 ? g.v.normalized : Vec2(1, 0)) * (30 * u) }
            g.p += g.v * dt
        }
        let speed = g.v.length
        g.flapping += ((speed > 45 * u ? 1 : 0) - g.flapping) * approach(dt, 0.4)
        g.flap += dt * 2 * .pi * 2.6 * g.flapping
        if abs(g.v.x) > 3 * u { g.facing = g.v.x > 0 ? 1 : -1 }
        handGullDive = max(0, handGullDive - dt)
        // A dive: down to the water and up again.
        g.alt = 1 - min(1, handGullDive * 2.4)
        handGull = g
    }

    private func updateCrab(_ dt: Double, sea: ShoreSea, hand: Vec2?) {
        let u = unit
        var c = crab
        c.timer -= dt
        let ey = edgeAt(sea, c.p.x)
        switch c.mode {
        case .hidden:
            if c.timer <= 0 {
                // Up somewhere new on the upper beach, out of a fresh hole.
                c.p = upperBeachSpot(sea)
                if c.p.y - edgeAt(sea, c.p.x) > 20 * u {
                    c.mode = .emerging
                    c.timer = 1.4
                    holes.append(c.p)
                    if holes.count > 4 { holes.removeFirst() }
                } else { c.timer = 5 }
            }
        case .emerging:
            c.sink = max(0, c.timer / 1.4)
            if c.timer <= 0 { c.mode = .pausing; c.timer = rng.range(1, 3); c.target = upperBeachSpot(sea); c.walked = 0 }
        case .walking, .pausing:
            var flee = false
            if let h = hand, h.distance(to: c.p) < 28 * u {
                // Startled: a quick scuttle away and down it goes.
                c.target = c.p + (c.p - h).normalized * (18 * u)
                flee = true
                if h.distance(to: c.p) < 14 * u { c.mode = .digging; c.timer = 0.6; crabDigs += 1; break }
            }
            if ey > c.p.y - 9 * u {
                // The water is coming: up the beach, sideways and quick.
                c.target = Vec2(c.p.x + c.dir * 6 * u, ey + 30 * u)
                flee = true
            }
            if c.mode == .pausing, !flee {
                c.claw = 0.5 + 0.5 * sin(c.timer * 5)
                if c.timer <= 0 { c.mode = .walking; c.timer = rng.range(3, 9) }
                break
            }
            c.mode = .walking
            let to = c.target - c.p
            let speed = (flee ? 42 : 12) * u
            if to.length > 1.5 * u {
                let step = to.normalized * min(speed * dt, to.length)
                c.p += step
                c.walked += step.length
                c.dir = step.x >= 0 ? 1 : -1
                c.gait += dt * (flee ? 26 : 13)
            } else {
                c.target = upperBeachSpot(sea)
            }
            c.p.x = clamp(c.p.x, 6 * u, Double(W) - 6 * u)
            c.p.y = clamp(c.p.y, ey + 3 * u, Double(H) - 5 * u)
            if c.timer <= 0, !flee {
                if c.walked > 0.5 * Double(W) || rng.chance(0.18) {
                    c.mode = .digging
                    c.timer = 2.4
                    crabDigs += 1
                } else {
                    c.mode = .pausing
                    c.timer = rng.range(1.5, 4)
                }
            }
        case .digging:
            let total = c.sink < 0.5 && c.timer < 0.7 ? 0.6 : 2.4
            c.sink = clamp(1 - c.timer / total, c.sink, 1)
            if c.timer <= 0 {
                c.mode = .hidden
                c.sink = 1
                c.timer = rng.range(30, 120)
                holes.append(c.p)
                if holes.count > 4 { holes.removeFirst() }
            }
        }
        crab = c
        // Holes on the sand the water reaches fill in.
        holes.removeAll { $0.y <= edgeAt(sea, $0.x) }
    }

    /// What an ordinary wave leaves, by its odds.
    static let washedUp: [ShoreItem.Kind] = [.shell, .cockle, .weed, .pebble, .shell, .weed]

    /// The sea's peaks this step: some leave something behind.
    func deposit(_ sea: ShoreSea) {
        let u = unit
        for pk in sea.peaks {
            // A wave that tops out at the wrack line leaves weed on it (the line fills in again).
            if abs(pk.y - wrackY[pk.x]) < Float(7 * u) {
                let add = Float(30 + 60 * min(1, pk.height))
                for x in max(0, pk.x - 4)...min(W - 1, pk.x + 4) { wrack[x] = min(255, wrack[x] + add) }
            }
            guard items.count < Self.itemCapacity else { continue }
            let rare = nextRare <= 0 && pk.height > 0.55
            guard rare || rng.chance(0.011 * Double(0.5 + pk.height)) else { continue }
            let kind: ShoreItem.Kind
            if rare {
                kind = rng.chance(0.5) ? .jelly : .star
                nextRare = rng.range(200, 480)
                stranded += 1
            } else {
                kind = Self.washedUp[rng.int(0, Self.washedUp.count - 1)]
            }
            let p = Vec2(Double(pk.x) + rng.range(-3, 3) * u, Double(pk.y) - rng.range(0, 2) * u)
            guard p.y < Double(H) - 3 * u, p.x > 3, p.x < Double(W) - 3 else { continue }
            items.append(ShoreItem(kind: kind, p: p, angle: rng.range(0, 2 * .pi), variant: rng.int(0, 3)))
            deposited += 1
        }
    }

    private func updateItems(_ dt: Double, sea: ShoreSea) {
        let u = unit
        nextRare -= dt
        for i in items.indices {
            var it = items[i]
            it.age += dt
            let x = clamp(Int(it.p.x), 0, W - 1)
            let ey = Double(sea.edge[x]), ev = Double(sea.edgeVel[x])
            if it.p.y <= ey {
                // Under the water: lighter things go with it.
                let pull: Double
                switch it.kind {
                case .weed: pull = 0.9
                case .jelly: pull = 0.75
                case .shell, .cockle: pull = 0.5
                case .star: pull = 0.45
                case .pebble: pull = 0.12
                }
                if ev > 4 * u, ey - it.p.y < 9 * u { it.p.y += ev * pull * 0.75 * dt; it.tumbling += dt }
                else if ev < -2 * u { it.p.y += ev * pull * 0.55 * dt; it.tumbling += dt }
                if it.tumbling > 0 { it.angle += dt * 1.5 * pull }
            } else {
                it.tumbling = 0
            }
            items[i] = it
        }
        items.removeAll { it in
            let x = clamp(Int(it.p.x), 0, W - 1)
            if it.p.y < Double(sea.shoreY[x]) - 1.5 * u {
                taken += 1
                if it.kind == .jelly || it.kind == .star { reclaimed += 1 }
                return true
            }
            return false
        }
    }

    private func updateMarks(_ dt: Double, sea: ShoreSea) {
        // The wrack line: a sheet that reaches it carries the weed on up to where it stops (so the line
        // is always the highest water's), and takes some of it back while it covers it.
        let top = Float(Double(H) - 6 * unit)
        let take = Float(dt * 26)
        for x in 0..<W {
            let e = sea.edge[x]
            guard e >= wrackY[x] - 0.5 else { continue }
            if e + 0.5 > wrackY[x] {
                if wrackY[x] < top, wrack[x] > 40 { wrackCarried += 1 }
                wrackY[x] = min(top, e + 0.5)
            }
            wrack[x] = max(0, wrack[x] - take)
        }
        for i in prints.indices {
            // The water takes a print at once; the wind fills one it never reaches, slowly.
            prints[i].depth -= prints[i].p.y <= edgeAt(sea, prints[i].p.x) + 0.5 ? dt / 0.9 : dt / 150
        }
        let before = prints.count
        prints.removeAll { $0.depth <= 0.15 }
        washedPrints += before - prints.count
        for i in castles.indices {
            if castles[i].p.y - 3 * unit <= edgeAt(sea, castles[i].p.x) {
                // Each wave that reaches it takes a little more.
                castles[i].height -= dt / 6
                castles[i].rising = false
            } else if castles[i].rising {
                castles[i].height = min(1, castles[i].height + dt / 22)
                if castles[i].height >= 1 { castles[i].rising = false }
            }
        }
        let cb = castles.count
        castles.removeAll { $0.height <= 0.05 }
        washedCastles += cb - castles.count
        // Now and then somebody builds one near the high-water line, for the tide to take.
        nextCastle -= dt
        if nextCastle <= 0 {
            nextCastle = rng.range(240, 600)
            let x = rng.range(0.1, 0.9) * Double(W)
            let ex = clamp(Int(x), 0, W - 1)
            let y = min(Double(H) - 9 * unit, sea.shoreBase[ex] + sea.tideAmplitude * rng.range(0.1, 0.9) + 0.13 * Double(H))
            if castles.count < Self.castleCapacity, y > Double(sea.edge[ex]) + 14 * unit {
                castle(at: Vec2(x, y), rising: true)
                castlesBuilt += 1
            }
        }
    }

    // MARK: The hand's marks

    private var lastPrint: (p: Vec2, at: Double, left: Bool)?

    func footprint(at p: Vec2, time: Double) {
        let u = unit
        var angle = -Double.pi / 2
        var left = true
        if let last = lastPrint, time - last.at < 8, last.p.distance(to: p) < 70 * u, last.p.distance(to: p) > 1 {
            angle = (p - last.p).heading
            left = !last.left
        }
        let side = Vec2.angle(angle).perpendicular * ((left ? -1.0 : 1.0) * 1.7 * u)
        prints.append(ShoreFootprint(p: p + side, angle: angle, left: left))
        if prints.count > Self.printCapacity { prints.removeFirst() }
        lastPrint = (p, time, left)
    }

    func castle(at p: Vec2, rising: Bool = false) {
        if castles.count >= Self.castleCapacity { castles.removeFirst() }
        castles.append(ShoreCastle(p: p, height: rising ? 0.1 : 1, seed: rng.next(), rising: rising))
    }

    // MARK: Draw

    /// What lies on the sand: the wrack line, holes, footprints, castles and the things the sea left, each
    /// over its shadow. `shadow` is the sun's shadow per pixel of height (nil: no sun to cast one).
    func drawGround(into f: ShoreFrame, sea: ShoreSea, shadow: Vec2?) {
        let u = unit
        drawWrack(f, sea: sea)
        let shaded = ShoreTables.shaded
        for h in holes {
            let x = Int(h.x), y = Int(h.y)
            f.plot(x, y, ShoreInk.wetShade); f.plot(x + 1, y, ShoreInk.wetShade)
            if u > 1.1 { f.plot(x, y + 1, ShoreInk.wetShade) }
            f.map(x - 1, y + 1, shaded); f.map(x + 2, y + 1, shaded)
        }
        for fp in prints { drawPrint(fp, f, sea: sea) }
        for c in castles { drawCastle(c, f, shadow: shadow) }
        for it in items { drawItem(it, f, shadow: shadow) }
    }

    /// The wrack line: dark weed in specks and short strands along the high-water mark, thick in its clumps
    /// and gone in its gaps, a pale bit of shell now and then; not where the water is now.
    private func drawWrack(_ f: ShoreFrame, sea: ShoreSea) {
        let s = wrackSeed
        // Along the line eased over eleven columns (each column's own high mark is spiky at the swash's
        // cusps), chunky in its clumps, a scatter of specks thinning to nothing in its gaps.
        let r = 5
        var sum: Float = 0
        for x in 0..<min(W, r) { sum += wrackY[x] }
        for x in 0..<W {
            if x + r < W { sum += wrackY[x + r] }
            if x - r - 1 >= 0 { sum -= wrackY[x - r - 1] }
            let d = Double(wrack[x]) / 255
            guard d > 0.03 else { continue }
            let n = Float(min(W - 1, x + r) - max(0, x - r) + 1)
            let y = Int((sum / n).rounded(.down)) + Int(wrackWob[x])
            guard Float(y) > sea.edge[x] + 1.5 else { continue }
            if Noise.hash(x, 1, s) < d * 0.75 { f.plot(x, y, ShoreInk.weed) }
            if Noise.hash(x, 2, s) < d * d * 0.85 { f.plot(x, y - 1, Noise.hash(x, 5, s) < 0.4 ? ShoreInk.weedLight : ShoreInk.weed) }
            if Noise.hash(x, 3, s) < d * d * 0.55 { f.plot(x, y + 1, ShoreInk.weed) }
            if Noise.hash(x, 6, s) < d * d * 0.2 { f.plot(x, y - 2, ShoreInk.weed) }
            if Noise.hash(x, 4, s) < d * 0.035 { f.plot(x, y - 1, ShoreInk.shell); f.plot(x + 1, y - 1, ShoreInk.shellDark) }
        }
    }

    private func drawPrint(_ fp: ShoreFootprint, _ f: ShoreFrame, sea: ShoreSea) {
        let u = unit
        let shaded = ShoreTables.shaded
        let ax = Vec2.angle(fp.angle), across = ax.perpendicular
        let len = 5.6 * u, wid = 2.4 * u
        // In wet sand a print fills with a little water and shines.
        let ci = clamp(Int(fp.p.y), 0, H - 1) * W + clamp(Int(fp.p.x), 0, W - 1)
        let pooled = sea.wet[ci] > 150
        let r = Int(len) + 2
        let cx = Int(fp.p.x), cy = Int(fp.p.y)
        for dy in -r...r {
            for dx in -r...r {
                let v = Vec2(Double(dx) + 0.5, Double(dy) + 0.5) + Vec2(Double(cx), Double(cy)) - fp.p
                let t = v.dot(ax) / (len * 0.5), a = v.dot(across) / (wid * 0.5)
                // A sole, narrower at the arch, and toes ahead of it.
                let arch = t > -0.2 && t < 0.25 ? (fp.left ? a < -0.35 : a > 0.35) : false
                let sole = t * t + a * a * (t > 0 ? 0.8 : 1.1) <= 1 && !arch
                let toe = t > 1.05 && t < 1.45 && abs(a) < 0.9 && Noise.hash(dx + 40, dy + 40, 7) < 0.7
                guard sole || toe else { continue }
                let x = cx + dx, y = cy + dy
                if Double(ShoreInk.bayer(x, y)) > fp.depth { continue }
                let inner = t * t + a * a < 0.35 || (toe && t < 1.3)
                if pooled, inner, fp.depth > 0.6 { f.plot(x, y, ShoreInk.sheen) } else { f.map(x, y, shaded) }
            }
        }
    }

    private func drawCastle(_ c: ShoreCastle, _ f: ShoreFrame, shadow: Vec2?) {
        let u = unit
        let shaded = ShoreTables.shaded
        let h = c.height
        let cx = c.p.x, cy = c.p.y
        // The moat: a ring of wet sand round it.
        let ringR = 7 * u
        let steps = Int(2 * .pi * ringR * 1.3)
        for k in 0..<steps {
            let a = Double(k) / Double(steps) * 2 * .pi
            f.plot(Int(cx + cos(a) * ringR), Int(cy + sin(a) * ringR * 0.5), ShoreInk.wet)
        }
        if h < 0.35 {
            // Slumped to a mound.
            let r = (2.5 + 4 * h) * u
            f.fillEllipse(center: Vec2(cx, cy - h * 2 * u), rx: r, ry: r * 0.5, ink: ShoreInk.damp)
            return
        }
        // A round bucket tower, seen at the slant: its top an ellipse, its wall below.
        let r = 3.6 * u, ry = r * 0.45
        let th = (2 + 5 * h) * u
        let top = cy - th
        let lit = (shadow?.x ?? 0.3) <= 0 ? 1.0 : -1.0 // the side toward the sun
        if let s = shadow {
            // Its shadow: the tower laid along the sun's shadow.
            let off = s * (th * 0.9)
            let n = max(2, Int(off.length))
            let xa = Int(min(cx, cx + off.x) - r - 1), xb = Int(max(cx, cx + off.x) + r + 1)
            let ya = Int(min(cy, cy + off.y) - ry - 1), yb = Int(max(cy, cy + off.y) + ry + 1)
            for y in ya...yb {
                for x in xa...xb {
                    var inside = false
                    for k in 0...n where !inside {
                        let t = Double(k) / Double(n)
                        let dx = (Double(x) + 0.5 - (cx + off.x * t)) / r, dy = (Double(y) + 0.5 - (cy + off.y * t)) / ry
                        inside = dx * dx + dy * dy <= 1
                    }
                    if inside { f.map(x, y, shaded) }
                }
            }
        }
        // The wall: lit toward the sun, darker round the far side.
        for x in Int((cx - r).rounded(.down))...Int((cx + r).rounded(.down)) {
            let fx = (Double(x) + 0.5 - cx) / r
            guard abs(fx) <= 1 else { continue }
            let bottom = cy + ry * (1 - fx * fx).squareRoot()
            let face = fx * lit
            let ink: UInt8 = face > 0.25 ? ShoreInk.dry : face > -0.45 ? ShoreInk.dryDark : ShoreInk.sandShade
            for y in Int(top.rounded(.down))...Int(bottom.rounded(.down)) {
                f.plot(x, y, ink)
                if Noise.hash(x, y, c.seed) < 0.1 { f.plot(x, y, ShoreInk.sandShade) }
            }
        }
        // The top, and its crenellations round the rim.
        f.fillEllipse(center: Vec2(cx, top), rx: r, ry: ry, ink: ShoreInk.dry)
        let rim = Int(2 * .pi * r)
        for k in 0..<max(8, rim) where k % 2 == 0 {
            let a = Double(k) / Double(max(8, rim)) * 2 * .pi
            f.plot(Int(cx + cos(a) * (r - 0.6)), Int(top + sin(a) * (ry - 0.3)), ShoreInk.dryDark)
        }
        // A shell on top, the builder's flourish.
        f.plot(Int(cx), Int(top), ShoreInk.shell)
        f.plot(Int(cx) + 1, Int(top), ShoreInk.shellDark)
    }

    private func drawItem(_ it: ShoreItem, _ f: ShoreFrame, shadow: Vec2?) {
        let u = unit
        let shaded = ShoreTables.shaded
        let x = Int(it.p.x), y = Int(it.p.y)
        let s = shadow.map { $0 * (1.6 * u) } ?? Vec2(0.6, 0.6)
        let sx = Int(s.x.rounded()), sy = Int(s.y.rounded())
        switch it.kind {
        case .shell:
            // A spiral shell: a small cone, darker at its tip.
            let ax = Vec2.angle(it.angle)
            f.map(x + sx, y + sy, shaded); f.map(x + sx + 1, y + sy, shaded)
            f.plot(x, y, ShoreInk.shell)
            f.plot(Int(it.p.x + ax.x * 1.2), Int(it.p.y + ax.y * 1.2), ShoreInk.shell)
            f.plot(Int(it.p.x + ax.x * 2.4), Int(it.p.y + ax.y * 2.4), ShoreInk.shellDark)
        case .cockle:
            // A cockle: a little fan with ribs.
            f.map(x + sx, y + sy + 1, shaded); f.map(x + sx + 1, y + sy + 1, shaded)
            f.plot(x - 1, y, ShoreInk.shell); f.plot(x, y, ShoreInk.shellDark); f.plot(x + 1, y, ShoreInk.shell)
            f.plot(x - 1, y - 1, ShoreInk.shellDark); f.plot(x, y - 1, ShoreInk.shell); f.plot(x + 1, y - 1, ShoreInk.shellDark)
            if it.variant & 1 == 0 { f.plot(x, y - 2, ShoreInk.shell) }
        case .pebble:
            f.map(x + sx, y + sy, shaded); f.map(x + sx + 1, y + sy, shaded)
            f.plot(x, y, ShoreInk.pebble); f.plot(x + 1, y, ShoreInk.pebbleDark)
            if it.variant > 1 { f.plot(x, y - 1, ShoreInk.pebble); f.plot(x + 1, y - 1, ShoreInk.pebble) }
        case .weed:
            // A tangle of weed: a dark knot, a few strands curling off it along the beach.
            f.map(x + sx, y + sy, shaded); f.map(x + sx + 1, y + sy, shaded)
            f.plot(x, y, ShoreInk.weed); f.plot(x + 1, y, ShoreInk.weed); f.plot(x, y - 1, ShoreInk.weedLight)
            let n = 2 + it.variant
            for k in 0..<n {
                let a = it.angle + Double(k) * 2.4
                let len = (2.5 + Double((k * 7 + it.variant) % 3)) * u
                var px = it.p.x, py = it.p.y
                for j in 0..<Int(len) {
                    let turn = a + Double(j) * 0.55 * (k % 2 == 0 ? 1 : -1)
                    px += cos(turn); py += sin(turn) * 0.5
                    f.plot(Int(px), Int(py), j % 3 == 2 ? ShoreInk.weedLight : ShoreInk.weed)
                }
            }
        case .jelly:
            // A moon jelly: a clear bell with a darker rim and its four pink rings round the middle.
            let r = 3.8 * u
            f.fillEllipse(center: it.p + s * 0.3, rx: r, ry: r * 0.7, ink: nil)
            f.fillEllipse(center: it.p, rx: r, ry: r * 0.7, ink: ShoreInk.water0 + 1)
            f.fillEllipse(center: it.p, rx: r - 1, ry: r * 0.7 - 1, ink: ShoreInk.jelly)
            for k in 0..<4 {
                let a = it.angle + Double(k) * .pi / 2
                for j in -1...1 {
                    let b = a + Double(j) * 0.45
                    f.plot(Int((it.p.x + cos(b) * r * 0.5).rounded(.down)), Int((it.p.y + sin(b) * r * 0.36).rounded(.down)), ShoreInk.jellyRing)
                }
            }
        case .star:
            // A starfish: five tapering arms round a darker middle, a little ridge down each arm.
            let len = 4.4 * u
            let r = Int(len) + 1
            for dy in -r...r {
                for dx in -r...r {
                    let v = Vec2(Double(dx) + 0.5, (Double(dy) + 0.5) / 0.8) + Vec2(Double(x), Double(y)) - it.p
                    let d = v.length
                    guard d <= len else { continue }
                    var a = (v.heading - it.angle) / (2 * .pi / 5)
                    a -= a.rounded()
                    let across = abs(a) * (2 * .pi / 5) * d
                    let width = 1.5 * u * (1 - d / len) + 0.45
                    guard across <= width || d < 1.4 * u else { continue }
                    let ink = d < 1.1 * u || (across < 0.5 && Int(d) % 2 == 1) ? ShoreInk.starDark : ShoreInk.star
                    f.map(x + dx + sx, y + dy + sy, shaded)
                    f.plot(x + dx, y + dy, ink)
                }
            }
        }
    }

    /// The crab and the sandpipers, each over its shadow.
    func drawCreatures(into f: ShoreFrame, shadow: Vec2?) {
        drawCrab(f, shadow: shadow)
        // Those on the sand first, then those in the air over them (two passes, no sorted copy a frame).
        for b in birds where b.alt <= 0.05 { drawBird(b, f, shadow: shadow) }
        for b in birds where b.alt > 0.05 { drawBird(b, f, shadow: shadow) }
    }

    /// The crab from above at the slant, centred on its body: C shell, c its darker rim and claw tips, d
    /// legs, e eyes on stalks. Two steps of its legs, each with the claws down and raised.
    static let crabSprites: [[(Int, Int, UInt8)]] = {
        func parse(_ rows: [String]) -> [(Int, Int, UInt8)] {
            var out: [(Int, Int, UInt8)] = []
            for (r, row) in rows.enumerated() {
                for (c, ch) in row.enumerated() {
                    let ink: UInt8
                    switch ch {
                    case "C": ink = ShoreInk.crab
                    case "c", "d": ink = ShoreInk.crabDark
                    case "e": ink = ShoreInk.birdDark
                    default: continue
                    }
                    out.append((c - 5, r - 4, ink))
                }
            }
            return out
        }
        return [
            parse(["...........", ".cC.....Cc.", "..CCe.eCC..", "...CCCCC...", "d.CCCCCCC.d", ".dCCCCCCCd.", "d.dcCCCcd.d", "....ccc...."]),
            parse(["...........", ".cC.....Cc.", "..CCe.eCC..", "d..CCCCC..d", ".dCCCCCCCd.", "d.CCCCCCC.d", ".d.cCCCc.d.", "....ccc...."]),
            parse([".c.......c.", "CC.......CC", ".CC.e.e.CC.", "...CCCCC...", "d.CCCCCCC.d", ".dCCCCCCCd.", "d.dcCCCcd.d", "....ccc...."]),
            parse([".c.......c.", "CC.......CC", ".CC.e.e.CC.", "d..CCCCC..d", ".dCCCCCCCd.", "d.CCCCCCC.d", ".d.cCCCc.d.", "....ccc...."]),
        ]
    }()

    private func drawCrab(_ f: ShoreFrame, shadow: Vec2?) {
        let c = crab
        guard c.mode != .hidden else { return }
        let shaded = ShoreTables.shaded
        let up = 1 - c.sink
        guard up > 0.05 else { return }
        let x0 = Int(c.p.x.rounded(.down)), y0 = Int(c.p.y.rounded(.down))
        let step = sin(c.gait) > 0 ? 1 : 0
        let raised = c.mode == .pausing && c.claw > 0.5 ? 2 : 0
        let sprite = Self.crabSprites[raised + step]
        // Its shadow, then the crab; half sunk in the sand only its back shows, dithered away.
        if let s = shadow, up > 0.5 {
            let sx = Int((s.x * 1.4).rounded()), sy = Int((s.y * 0.8).rounded()) + 1
            for (dx, dy, _) in sprite where dy >= -1 { f.map(x0 + dx + sx, y0 + dy + sy, shaded) }
        }
        for (dx, dy, ink) in sprite {
            let X = x0 + dx, Y = y0 + dy
            if up < 1, Double(ShoreInk.bayer(X, Y)) > up * (dy <= 0 ? 1.4 : 0.8) { continue }
            f.plot(X, Y, ink)
        }
        if c.mode == .digging || c.mode == .emerging {
            // Sand flicked up round it.
            for k in 0..<5 {
                let a = Double(k) * 1.3 + c.timer * 9
                f.map(Int(c.p.x + cos(a) * 7), Int(c.p.y + sin(a) * 4), shaded)
            }
        }
    }

    /// The sandpiper's sprites, seen from the side at the slant (facing right; mirrored for left): legs
    /// on the sand at the bottom row. B back, D dark (bill, legs, eye, wingtips), W belly.
    static let sprites: [[(Int, Int, UInt8)]] = {
        func parse(_ rows: [String]) -> [(Int, Int, UInt8)] {
            var out: [(Int, Int, UInt8)] = []
            for (r, row) in rows.enumerated() {
                for (c, ch) in row.enumerated() {
                    switch ch {
                    case "B": out.append((c - 3, r - rows.count + 1, ShoreInk.birdBack))
                    case "D": out.append((c - 3, r - rows.count + 1, ShoreInk.birdDark))
                    case "W": out.append((c - 3, r - rows.count + 1, ShoreInk.birdBelly))
                    default: break
                    }
                }
            }
            return out
        }
        return [
            parse([".....BB..", ".BBBBBBDD", "DBBBWW...", "..WWWW...", "...D.D...", "...D.D..."]),   // standing
            parse([".........", ".BBBB....", "DBBBBBB..", "..WWWBBD.", "...D.D.D.", "...D.D..D"]),   // probing
            parse([".....BB..", ".BBBBBBDD", "DBBBWW...", "..WWWW...", "..D...D..", ".D.....D."]),   // running
            parse([".....BB..", ".BBBBBBDD", "DBBBWW...", "..WWWW...", "...DD....", "...D.D..."]),
        ]
    }()

    private func drawBird(_ b: Sandpiper, _ f: ShoreFrame, shadow: Vec2?) {
        let u = unit
        guard b.p.x > -10, b.p.x < Double(W) + 10, b.p.y > -10, b.p.y < Double(H) + 10 else { return }
        let shaded = ShoreTables.shaded
        let s = shadow ?? Vec2(0.25, 0.5)
        if b.alt > 0.05 {
            // In the air: lifted on screen (seen at a slant), wings beating, its shadow further off.
            let body = b.p - Vec2(0, b.alt * 9 * u)
            let sh = b.p + s * ((1.5 + b.alt * 12) * u)
            // The wings across its heading, foreshortened up and down the screen by the slant (else a bird
            // flying along the beach is a tall stick).
            let fx = Vec2.angle(b.v.heading), across = fx.perpendicular
            let fa = Vec2(across.x, across.y * 0.5)
            let spread = (0.45 + 0.55 * abs(sin(b.flap))) * 4.4 * u
            for k in -Int(spread)...Int(spread) {
                f.map(Int(sh.x + fa.x * Double(k)), Int(sh.y + fa.y * Double(k)), shaded)
            }
            for k in -Int(spread)...Int(spread) {
                let t = Double(k)
                let back = abs(t) * 0.3
                let px = body.x + fa.x * t - fx.x * back, py = body.y + fa.y * t - fx.y * back
                let tip = abs(k) >= Int(spread) - 1
                f.plot(Int(px), Int(py), tip ? ShoreInk.birdDark : ShoreInk.birdBack)
                // The white bar along each wing.
                if abs(k) > 1, !tip { f.plot(Int(px - fx.x), Int(py - fx.y), ShoreInk.birdBelly) }
            }
            for k in -1...2 { f.plot(Int(body.x + fx.x * Double(k)), Int(body.y + fx.y * Double(k)), ShoreInk.birdBack) }
            f.plot(Int(body.x + fx.x * 3), Int(body.y + fx.y * 3), ShoreInk.birdDark)
            return
        }
        // On the sand: its shadow, then the bird, facing the way it last ran.
        let x0 = Int(b.p.x.rounded(.down)), y0 = Int(b.p.y.rounded(.down))
        // The shadow: a small pool at its feet, drawn out along the sun's shadow (long in the evening).
        let dir = s.length > 0.05 ? s.normalized : Vec2(0, 1)
        let len = (1.5 + min(5, s.length) * 1.7) * u
        var last = (Int.min, Int.min)
        for k in 0...Int(len * 2) {
            let t = Double(k) * 0.5
            let q = (Int((b.p.x + dir.x * t).rounded(.down)), y0 + 1 + Int((dir.y * t * 0.45).rounded(.down)))
            guard q != last else { continue }
            last = q
            f.map(q.0, q.1, shaded)
            if t < len * 0.6 { f.map(q.0 + 1, q.1, shaded) }
        }
        f.map(x0 - 2, y0 + 1, shaded); f.map(x0 - 1, y0 + 1, shaded)
        let running = b.v.length > 3 * u
        let frame: Int
        if b.peck > 0 { frame = 1 } else if running { frame = sin(b.gait * 2.2) > 0 ? 2 : 3 } else { frame = 0 }
        let mirror = b.facing < 0
        for (dx, dy, ink) in Self.sprites[frame] {
            f.plot(x0 + (mirror ? -dx : dx), y0 + dy, ink)
        }
    }

    /// A gull from above, flying right (mirrored for left), at three moments of its wingbeat: wings
    /// spread, half drawn in, and at the bottom of the beat. W white, G grey, K the black tips, Y the bill.
    static let gullFlight: [[(Int, Int, UInt8)]] = [
        gullSprite(["...K.....", "...GK....", "....GG...", "....GGG..", ".....GG..", ".WWWWWWWY",
                    ".....GG..", "....GGG..", "....GG...", "...GK....", "...K....."], ox: 5, oy: 5),
        gullSprite(["....K....", "....GG...", "....GGG..", ".....GG..", ".WWWWWWWY", ".....GG..", "....GGG..",
                    "....GG...", "....K...."], ox: 5, oy: 4),
        gullSprite(["....GK...", ".....GG..", ".WWWWWWWY", ".....GG..", "....GK..."], ox: 5, oy: 2),
    ]

    /// A gull standing on the sand, from the side (facing right), feet at the bottom row; and mid-step.
    static let gullStand: [[(Int, Int, UInt8)]] = [
        gullSprite([".....WW.", ".....WWY", "....WW..", "KGGGGW..", ".KGGGWW.", "..WWWW..", "...Y....", "...Y...."], ox: 3, oy: 7),
        gullSprite([".....WW.", ".....WWY", "....WW..", "KGGGGW..", ".KGGGWW.", "..WWWW..", "...YY...", "..Y....."], ox: 3, oy: 7),
    ]

    static func gullSprite(_ rows: [String], ox: Int, oy: Int) -> [(Int, Int, UInt8)] {
        var out: [(Int, Int, UInt8)] = []
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() {
                let ink: UInt8
                switch ch {
                case "W": ink = ShoreInk.birdBelly
                case "G": ink = ShoreInk.gullGrey
                case "K": ink = ShoreInk.birdDark
                case "Y": ink = ShoreInk.beak
                default: continue
                }
                out.append((c - ox, r - oy, ink))
            }
        }
        return out
    }

    /// The gulls (and the pointer's), over everything below them: each a small crisp bird above its own
    /// small crisp shadow, wings beating.
    func drawGulls(into f: ShoreFrame, shadow: Vec2?) {
        for g in gulls { drawGull(g, f, shadow: shadow, strength: 1) }
        if handGullFade > 0.02 { drawGull(handGull, f, shadow: shadow, strength: handGullFade) }
    }

    private func drawGull(_ g: ShoreGull, _ f: ShoreFrame, shadow: Vec2?, strength: Double) {
        let u = unit
        let shaded = ShoreTables.shaded
        let mirror = g.facing < 0
        if g.mode == .standing {
            let x0 = Int(g.p.x.rounded(.down)), y0 = Int(g.p.y.rounded(.down))
            let s = shadow ?? Vec2(0.25, 0.4)
            let dir = s.length > 0.05 ? s.normalized : Vec2(0, 1)
            let len = Int((2 + min(5, s.length) * 1.6) * u)
            for k in 0...len {
                f.map(x0 + Int((dir.x * Double(k)).rounded()), y0 + 1 + Int((dir.y * Double(k) * 0.45).rounded()), shaded)
                f.map(x0 + 1 + Int((dir.x * Double(k)).rounded()), y0 + 1 + Int((dir.y * Double(k) * 0.45).rounded()), shaded)
            }
            let frame = Int(g.step) & 1
            for (dx, dy, ink) in Self.gullStand[frame] { f.plot(x0 + (mirror ? -dx : dx), y0 + dy, ink) }
            return
        }
        let beat = sin(g.flap)
        let frame = g.flapping < 0.3 ? 0 : beat > 0.35 ? 0 : beat > -0.35 ? 1 : 2
        let sprite = Self.gullFlight[frame]
        // The shadow on the ground, away from the sun, further off the higher the bird; then the bird.
        let s = shadow ?? Vec2(0.3, 0.5)
        let sx = Int((g.p.x + s.x * g.alt * 2.4 * u).rounded(.down))
        let sy = Int((g.p.y + (2 + s.y * 2.4) * g.alt * u).rounded(.down))
        for (dx, dy, _) in sprite {
            let X = sx + (mirror ? -dx : dx), Y = sy + dy
            if strength < 1, Double(ShoreInk.bayer(X, Y)) > strength { continue }
            f.map(X, Y, shaded)
        }
        let bx = Int(g.p.x.rounded(.down)), by = Int((g.p.y - g.alt * 13 * u).rounded(.down))
        for (dx, dy, ink) in sprite {
            let X = bx + (mirror ? -dx : dx), Y = by + dy
            if strength < 1, Double(ShoreInk.bayer(X, Y)) > strength { continue }
            f.plot(X, Y, ink)
        }
    }

    /// Under the water, before the waves are drawn over it: the weed on the bed, swaying, and the shoal.
    func drawUnderwater(into f: ShoreFrame, time: Double) {
        let u = unit
        // The beds: dark under the water, the rim dithered into it.
        for bed in beds {
            bed.mask.withUnsafeBufferPointer { m in
                for j in 0..<bed.h {
                    let y = bed.y0 + j
                    guard y >= 0, y < H else { continue }
                    for i in 0..<bed.w {
                        let v = m[j * bed.w + i]
                        guard v != 0 else { continue }
                        let x = bed.x0 + i
                        guard x >= 0, x < W else { continue }
                        let p = y * W + x
                        guard f.ink[p] < ShoreInk.water0 + 6 else { continue }
                        // Seen through the water: never solid, thinner at the rim.
                        if ShoreInk.bayer(x, y) > (v == 1 ? 0.3 : 0.75) { continue }
                        f.ink[p] = ShoreInk.kelp
                    }
                }
            }
        }
        // The fronds over them, swaying with the water.
        for k in kelp {
            let x0 = k.x, y0 = Int(k.y)
            for j in 0..<k.length {
                let sway = sin(time * 1.3 + k.phase + Double(j) * 0.6) * Double(j) * 0.38
                let x = Int((x0 + sway).rounded(.down)), y = y0 - j
                guard x >= 0, y >= 0, x < W, y < H else { continue }
                let i = y * W + x
                // Only where the water is deep enough to hide its foot.
                guard f.ink[i] < ShoreInk.water0 + 6 || f.ink[i] == ShoreInk.kelp else { continue }
                f.ink[i] = ShoreInk.kelpLight
            }
        }
        let dir = Vec2.angle(shoalHeading)
        let side = dir.perpendicular
        let spread = 1 + 0.7 * shoalFright
        let flash = Int(time * 6)
        for (n, fish) in shoal.enumerated() {
            let wob = Vec2(sin(time * 2.1 + fish.phase) * 1.3 * u, cos(time * 1.7 + fish.phase * 1.3) * 0.9 * u)
            let p = shoalP + dir * (fish.off.x * spread) + side * (fish.off.y * spread) + wob
            let x = Int(p.x.rounded(.down)), y = Int(p.y.rounded(.down))
            let tx = Int((p.x - dir.x * 1.6).rounded(.down)), ty = Int((p.y - dir.y * 1.6).rounded(.down))
            guard x >= 1, y >= 1, x < W - 1, y < H - 1, tx >= 0, ty >= 0, tx < W, ty < H else { continue }
            guard ShoreInk.isSea(f.ink[y * W + x]), ShoreInk.isSea(f.ink[ty * W + tx]) else { continue }
            // Dark from above; now and then one turns and its side flashes.
            f.ink[y * W + x] = (flash + n * 7) % 41 == 0 ? ShoreInk.glintDim : ShoreInk.fish
            f.ink[ty * W + tx] = ShoreInk.fish
        }
    }

    /// The rings splashes leave: each spreads, breaks into dashes and is gone.
    func drawRings(into f: ShoreFrame) {
        let u = unit
        for ring in rings {
            let t = ring.age / Self.ringLife
            for k in 0..<2 {
                if k == 1, t < 0.3 { continue }
                let scale = k == 0 ? 1.0 : 0.5
                let r = (2 + ring.age * 13 * u) * scale
                let ry = r * 0.55
                let steps = max(8, Int(2 * .pi * r * 1.3))
                let ink: UInt8 = t < 0.3 ? ShoreInk.foam : t < 0.65 ? ShoreInk.foamMid : ShoreInk.lace
                for sidx in 0..<steps {
                    if t > 0.5, (sidx / 2 + k) % 3 == 0 { continue }
                    let a = Double(sidx) / Double(steps) * 2 * .pi
                    let x = Int((ring.p.x + cos(a) * r).rounded(.down)), y = Int((ring.p.y + sin(a) * ry).rounded(.down))
                    guard x >= 0, y >= 0, x < W, y < H else { continue }
                    let i = y * W + x
                    // On the water (and its foam and films), never on the sand.
                    if f.ink[i] <= ShoreInk.film1 { f.ink[i] = ink }
                }
            }
            if t < 0.25 {
                // The drop thrown up at its middle.
                f.plot(Int(ring.p.x), Int(ring.p.y - 1 - ring.age * 14 * u), ShoreInk.foam)
                f.plot(Int(ring.p.x), Int(ring.p.y), ShoreInk.foam)
            }
        }
    }
}

extension ShoreFrame {
    /// An axis-aligned ellipse of ink, or (with nil) of shadow over what is there.
    func fillEllipse(center c: Vec2, rx: Double, ry: Double, ink: UInt8?) {
        guard rx > 0, ry > 0, c.isFinite else { return }
        let ya = max(0, ifloor(c.y - ry)), yb = min(height - 1, ifloor(c.y + ry))
        let xa = max(0, ifloor(c.x - rx)), xb = min(width - 1, ifloor(c.x + rx))
        guard ya <= yb, xa <= xb else { return }
        let shaded = ShoreTables.shaded
        for y in ya...yb {
            let dy = (Double(y) + 0.5 - c.y) / ry
            for x in xa...xb {
                let dx = (Double(x) + 0.5 - c.x) / rx
                guard dx * dx + dy * dy <= 1 else { continue }
                let i = y * width + x
                ink.map { self.ink[i] = $0 } ?? { self.ink[i] = shaded[Int(self.ink[i])] }()
            }
        }
    }
}
