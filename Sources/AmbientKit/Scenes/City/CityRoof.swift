import Foundation

// The rooftop's residents. A cat lives on the low roof beside the billboard: it sits and swishes its
// tail, washes, walks the ledge, curls up asleep, watches the birds (and the little moth that is the
// pointer), and — when clicked — turns to look at you and blinks. Pigeons visit by day: they fly in,
// land on the billboard, the ledges and the lamps, peck about, and leave when the cat comes near, when
// the pointer's moth does, or when they feel like it.

struct CityCat {
    enum Pose { case sit, wash, walk, watch, sleep, look, sun }
    var pose = Pose.sit
    var x: Double
    var facingRight = true
    var left = 6.0
    var targetX = 0.0
    /// The tail or paw beat, the walk's step, a blink.
    var beat = 0.0
    var frameB = false
    var blink = 0.0
    var nextBlink = 2.0
    /// What it is watching, if anything (scene pixels).
    var watching: Vec2?
    /// On its way to the warm vent, to curl up there when it arrives.
    var napNext = false

    /// The sprite it shows now and where its top-left goes, standing on `ledge`.
    func sprite(ledge: Int) -> (CitySprite, Int, Int) {
        let s: CitySprite
        switch pose {
        case .sit: s = frameB ? CityArt.catSitB : CityArt.catSitA
        case .wash: s = frameB ? CityArt.catWashB : CityArt.catWashA
        case .walk: s = frameB ? CityArt.catWalkB : CityArt.catWalkA
        case .watch: s = frameB ? CityArt.catWatchB : CityArt.catWatchA
        case .sleep: s = CityArt.catSleep
        case .sun: s = CityArt.catSprawl
        case .look: s = blink > 0 ? CityArt.catFrontBlink : CityArt.catFront
        }
        return (s, Int(x.rounded()) - s.w / 2, ledge - s.h + 1)
    }
}

struct CityBird {
    enum State { case flying, perched, leaving }
    var state = State.flying
    var p: Vec2
    var v: Vec2
    var perch: Vec2
    var flap = 0.0
    var left = 0.0
    var peck = 0.0
    var facingRight = true
    var seed: UInt32
}

struct CityRoof {
    var cat: CityCat
    var birds: [CityBird] = []
    var nextFlock: Double

    init(layout L: CityLayout, rng: inout SplitMix64) {
        cat = CityCat(x: Double(L.ledgeMin + L.ledgeMax) / 2 + rng.range(-10, 10))
        cat.facingRight = rng.chance(0.5)
        cat.left = rng.range(4, 12)
        nextFlock = rng.range(20, 70)
    }

    /// The perches a pigeon may pick: along the billboard's top, the cat's ledge, the lamp heads, the
    /// water towers' cones. A billboard raised to the picture's top to clear a box (`boardAtTheTop`, R-RV-1)
    /// is one only where a pigeon perched on it (`CityArt.birdPerched`, its feet on the row above the board)
    /// stands whole in the picture; where it would not, the board's share of the visits goes to the ledge.
    static func perch(_ L: CityLayout, rng: inout SplitMix64) -> Vec2 {
        let r = rng.unit()
        let board = !L.boardAtTheTop || L.billboard.y >= CityArt.birdPerched.h
        if r < 0.45, board {
            return Vec2(Double(L.billboard.x + 4) + rng.range(0, Double(L.billboard.w - 8)), Double(L.billboard.y - 1))
        } else if r < 0.70 {
            return Vec2(Double(L.ledgeMin) + rng.range(0, Double(max(1, L.ledgeMax - L.ledgeMin + 14))), Double(L.ledgeY))
        } else if r < 0.90, !L.lamps.isEmpty {
            let l = L.lamps[rng.int(0, L.lamps.count - 1)]
            return Vec2(Double(l + rng.int(-3, 4)), Double(L.lampHeadY - 1))
        } else if let t = L.waterTowers.first {
            return Vec2(Double(t.x + t.w / 2) + rng.range(-2, 2), Double(t.y + 1))
        }
        guard board else { return Vec2(Double(L.ledgeMin + L.ledgeMax) / 2, Double(L.ledgeY)) }
        return Vec2(Double(L.billboard.x + L.billboard.w / 2), Double(L.billboard.y - 1))
    }

    /// `hot`: a summer's day with the sun out, when the cat stretches out in it; `cold`: the cold half of
    /// the year, when it naps curled up by the warm vent.
    mutating func update(_ dt: Double, layout L: CityLayout, daylight: Bool, moth: Vec2?, hot: Bool = false,
                         cold: Bool = false, rng: inout SplitMix64) {
        updateBirds(dt, L, daylight: daylight, moth: moth, rng: &rng)
        updateCat(dt, L, moth: moth, hot: hot, cold: cold, rng: &rng)
    }

    /// Where the cat curls up beside the vent.
    static func ventSpot(_ L: CityLayout) -> Double {
        let mid = Double(L.ledgeMin + L.ledgeMax) / 2
        return clamp(Double(L.vent.x) + (Double(L.vent.x) > mid ? -7 : 9), Double(L.ledgeMin), Double(L.ledgeMax))
    }

    /// A click on the cat: it turns to look at you for a few seconds.
    mutating func lookAtYou(_ rng: inout SplitMix64) {
        cat.pose = .look
        cat.left = rng.range(4, 7)
        cat.blink = 0
        cat.nextBlink = rng.range(0.8, 1.6)
        cat.watching = nil
        cat.napNext = false
    }

    private mutating func updateCat(_ dt: Double, _ L: CityLayout, moth: Vec2?, hot: Bool, cold: Bool, rng: inout SplitMix64) {
        var c = cat
        c.left -= dt
        c.beat -= dt
        // Something to watch: the nearest perched or flying bird, or the moth, within reach.
        var seen: Vec2?
        var seenD = 150.0
        let eye = Vec2(c.x, Double(L.ledgeY - 8))
        for b in birds where b.state != .leaving {
            let d = b.p.distance(to: eye)
            if d < seenD { seenD = d; seen = b.p }
        }
        if let m = moth, m.y < Double(L.groundY - 20) {
            let d = m.distance(to: eye)
            if d < 150, d < seenD + 30 { seenD = d; seen = m }
        }
        switch c.pose {
        case .look:
            c.blink -= dt
            c.nextBlink -= dt
            if c.nextBlink <= 0 { c.blink = 0.18; c.nextBlink = rng.range(1.6, 3.2) }
            if c.left <= 0 { c.pose = .sit; c.left = rng.range(5, 12) }
        case .watch:
            if let s = seen {
                c.watching = s
                c.facingRight = s.x > c.x
                if c.beat <= 0 { c.frameB.toggle(); c.beat = rng.range(0.25, 0.9) }
                // Now and then it stalks along the ledge towards a perched bird.
                if s.y > Double(L.ledgeY - 30), abs(s.x - c.x) > 18, rng.chance(dt * 0.25) {
                    c.pose = .walk
                    c.targetX = clamp(s.x - (s.x > c.x ? 14 : -14), Double(L.ledgeMin), Double(L.ledgeMax))
                    c.left = 12
                }
            } else if c.left <= 0 || c.watching != nil {
                c.watching = nil
                c.pose = .sit
                c.left = rng.range(4, 10)
            }
            if c.left <= -20 { c.pose = .sit; c.left = rng.range(4, 10) }
        case .walk:
            let d = c.targetX - c.x
            c.facingRight = d > 0
            let step = min(abs(d), 7 * dt)
            c.x += d > 0 ? step : -step
            if c.beat <= 0 { c.frameB.toggle(); c.beat = 0.22 }
            if abs(d) < 0.5 || c.left <= 0 {
                if c.napNext {
                    c.napNext = false
                    c.pose = .sleep
                    c.left = rng.range(40, 90)
                } else {
                    c.pose = seen != nil ? .watch : .sit
                    c.left = rng.range(5, 14)
                }
            }
        case .sleep, .sun:
            // The sun goes in or the day cools: it gets up out of it.
            if c.pose == .sun, !hot { c.left = min(c.left, 1) }
            if c.left <= 0 || (seen != nil && seenD < 40) { c.pose = .sit; c.left = rng.range(4, 9) }
        case .sit, .wash:
            if c.beat <= 0 {
                c.frameB.toggle()
                c.beat = c.pose == .wash ? 0.35 : rng.range(0.4, 1.4)
            }
            if seen != nil, seenD < 120, c.pose == .sit, rng.chance(dt * 0.8) {
                c.pose = .watch
                c.left = rng.range(6, 14)
            } else if c.left <= 0 {
                let r = rng.unit()
                if r < 0.40 {
                    // Off along the ledge, somewhere it is not already.
                    c.pose = .walk
                    let span = Double(L.ledgeMax - L.ledgeMin)
                    var to = rng.range(Double(L.ledgeMin), Double(L.ledgeMax))
                    if abs(to - c.x) < span * 0.3 { to = c.x < Double(L.ledgeMin) + span / 2 ? to + span * 0.4 : to - span * 0.4 }
                    c.targetX = clamp(to, Double(L.ledgeMin), Double(L.ledgeMax))
                    c.left = 30
                } else if r < 0.58 {
                    c.pose = .wash; c.left = rng.range(4, 9)
                } else if r < 0.76 {
                    let spot = CityRoof.ventSpot(L)
                    if cold, abs(c.x - spot) > 2 {
                        // Off to the warm vent first.
                        c.pose = .walk; c.targetX = spot; c.left = 40; c.napNext = true
                    } else if hot {
                        c.pose = .sun; c.left = rng.range(40, 90)
                    } else {
                        c.pose = .sleep; c.left = rng.range(25, 70) * (cold ? 1.4 : 1)
                    }
                } else if r < 0.80 {
                    c.pose = .look; c.left = rng.range(3, 5); c.nextBlink = 1
                } else {
                    c.pose = .sit; c.left = rng.range(6, 16)
                }
            }
        }
        c.x = clamp(c.x, Double(L.ledgeMin), Double(L.ledgeMax))
        cat = c
    }

    private mutating func updateBirds(_ dt: Double, _ L: CityLayout, daylight: Bool, moth: Vec2?, rng: inout SplitMix64) {
        let W = Double(L.W)
        nextFlock -= dt
        if nextFlock <= 0 {
            nextFlock = rng.range(70, 220)
            if daylight, birds.count < 6 {
                let n = rng.int(1, 4)
                let fromLeft = rng.chance(0.5)
                for _ in 0..<n {
                    let start = Vec2(fromLeft ? -8 - rng.range(0, 30) : W + 8 + rng.range(0, 30),
                                     rng.range(20, Double(L.trackY - 30)))
                    let perch = CityRoof.perch(L, rng: &rng)
                    birds.append(CityBird(p: start, v: Vec2(fromLeft ? 30 : -30, 0), perch: perch,
                                          flap: rng.range(0, 1), facingRight: fromLeft,
                                          seed: UInt32(truncatingIfNeeded: rng.next())))
                }
            }
        }
        let catPos = Vec2(cat.x, Double(L.ledgeY - 4))
        for i in birds.indices {
            var b = birds[i]
            b.flap += dt
            switch b.state {
            case .flying:
                let to = b.perch - b.p
                let d = to.length
                let want = d > 1 ? to * (min(42, d * 1.6 + 6) / d) : .zero
                b.v += (want - b.v) * approach(dt, 0.4)
                b.p += b.v * dt
                if abs(b.v.x) > 2 { b.facingRight = b.v.x > 0 }
                if d < 1.2 {
                    b.state = .perched
                    b.p = b.perch
                    b.left = rng.range(25, 110)
                    b.peck = rng.range(1, 4)
                }
            case .perched:
                b.left -= dt
                b.peck -= dt
                if b.peck <= -0.3 { b.peck = rng.range(1.2, 5); if rng.chance(0.3) { b.facingRight.toggle() } }
                var startled = b.left <= 0 || !daylight
                if b.p.distance(to: catPos) < 24, cat.pose == .walk || cat.pose == .watch { startled = true }
                if let m = moth, m.distance(to: b.p) < 26 { startled = true }
                if startled {
                    b.state = .leaving
                    let away = rng.chance(0.5) ? -1.0 : 1.0
                    b.v = Vec2(away * rng.range(30, 46), -rng.range(18, 30))
                    b.facingRight = away > 0
                }
            case .leaving:
                b.v.y -= 6 * dt
                b.p += b.v * dt
            }
            birds[i] = b
        }
        birds.removeAll { $0.state == .leaving && ($0.p.x < -20 || $0.p.x > W + 20 || $0.p.y < -20) }
    }
}
