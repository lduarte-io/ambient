import Foundation

// The schools: each follows one unseen leader that roams its home water, every fish keeping a place in
// the formation, so the school turns together — and each fish flashes its lit side for a moment as it
// flips. Anything frightening (the shark, a fast pointer) makes a school bunch as it nears and part
// around it; a slow pointer draws the nearest schools along behind it; food draws every fish that can
// see it, and they squabble over each crumb.

struct ReefFish {
    var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
    /// Its place in the formation, about the leader.
    var ox = 0.0, oy = 0.0
    var phase = 0.0
    var flash = 0.0
    var right = true
    var feeding = false
}

/// Something the small fish flee: where, how near it frightens, how hard.
struct ReefThreat {
    var p: Vec2
    var radius: Double
    var force: Double
}

struct ReefFood {
    var p: Vec2
    var v: Vec2
    /// What is left of it, 1 … 0.
    var left = 1.0
    var age = 0.0
}

final class ReefSchool {
    let kind: Int
    var fish: [ReefFish]
    var lead: Vec2
    var goal: Vec2
    var vel = Vec2.zero
    var home: (cx: Double, cy: Double, rx: Double, ry: Double)
    let speed: Double
    var bunch = 1.0
    var untilGoal = 0.0
    var heading = true
    /// Drawn through the far table: a school off in the blue.
    var far = false
    /// A visiting school crossing the picture: it keeps to its course and is gone when it has left.
    var passing = false
    var curious = 0.0
    /// How far each fish drifts about its place in the formation, so the school breathes.
    let wander: Double

    init(kind: Int, count: Int, home: (cx: Double, cy: Double, rx: Double, ry: Double), spread: Vec2, speed: Double,
         rng: inout SplitMix64) {
        self.kind = kind
        self.home = home
        self.speed = speed
        wander = spread.x * 0.2
        lead = Vec2(home.cx + rng.range(-1, 1) * home.rx, home.cy + rng.range(-1, 1) * home.ry)
        goal = lead
        fish = []
        fish.reserveCapacity(count)
        for _ in 0..<count {
            var f = ReefFish()
            // A lens-shaped cloud, denser at its heart.
            let a = rng.range(0, 2 * .pi), r = rng.unit().squareRoot()
            f.ox = cos(a) * r * spread.x
            f.oy = sin(a) * r * spread.y
            f.x = lead.x + f.ox; f.y = lead.y + f.oy
            f.phase = rng.range(0, 8)
            fish.append(f)
        }
    }

    func update(dt: Double, time: Double, threats: [ReefThreat], food: inout [ReefFood], lure: Vec2?, bounds: Vec2,
                floor: Double, rng: inout SplitMix64) {
        // The leader.
        untilGoal -= dt
        if !passing {
            if let lure, lure.distance(to: lead) < 190 {
                curious = min(1, curious + dt * 0.6)
                goal = lure
            } else {
                curious = max(0, curious - dt)
                if untilGoal <= 0 || lead.distance(to: goal) < 10 {
                    goal = Vec2(home.cx + rng.range(-1, 1) * home.rx, home.cy + rng.range(-1, 1) * home.ry)
                    untilGoal = rng.range(5, 13)
                }
            }
        }
        var want = (goal - lead).normalized * speed
        var scare = 0.0
        for t in threats {
            let d = lead - t.p
            let far = d.length
            if far < t.radius * 2.6 {
                scare = max(scare, 1 - far / (t.radius * 2.6))
                want += d.normalized * (t.force * 0.25 * (1 - far / (t.radius * 2.6)))
            }
        }
        vel += (want - vel) * approach(dt, passing ? 0.5 : 1.1)
        lead += vel * dt
        if !passing {
            lead.x = clamp(lead.x, 6, bounds.x - 6)
            lead.y = clamp(lead.y, 8, floor - 6)
        }
        if vel.x > 3 { heading = true } else if vel.x < -3 { heading = false }
        bunch += ((scare > 0.05 ? 0.5 : 1) - bunch) * approach(dt, 0.6)
        let side = heading ? 1.0 : -1.0
        let k = 5.5, drag = 3.4

        for i in fish.indices {
            var f = fish[i]
            let wx = wander * sin(time * 0.37 + f.ox * 0.21), wy = wander * 0.45 * cos(time * 0.29 + f.oy * 0.33 + f.ox * 0.1)
            var tx = lead.x + (f.ox + wx) * side * bunch
            var ty = lead.y + (f.oy + wy) * bunch + 1.5 * sin(time * 1.3 + f.phase)
            var pull = k
            f.feeding = false
            if !food.isEmpty, !far {
                var best = -1, bestD = 85.0 * 85.0
                for j in food.indices {
                    let dx = food[j].p.x - f.x, dy = food[j].p.y - f.y
                    let d2 = dx * dx + dy * dy
                    if d2 < bestD { bestD = d2; best = j }
                }
                if best >= 0 {
                    // Dart at it, never quite straight: the squabble.
                    let j = sin(time * 9 + f.phase * 5), jj = cos(time * 7.3 + f.phase * 3)
                    tx = food[best].p.x + j * 5
                    ty = food[best].p.y + jj * 4
                    pull = 16
                    f.feeding = true
                    if bestD < 16 { food[best].left -= dt * 0.55 }
                }
            }
            var ax = (tx - f.x) * pull - f.vx * drag
            var ay = (ty - f.y) * pull - f.vy * drag
            var fleeing = false
            for t in threats {
                let dx = f.x - t.p.x, dy = f.y - t.p.y
                let d2 = dx * dx + dy * dy
                if d2 < t.radius * t.radius {
                    let d = max(1, d2.squareRoot())
                    let push = t.force * (1 - d / t.radius)
                    fleeing = true
                    // Away, and to its own side: the school parts.
                    ax += dx / d * push
                    ay += (dy / d + (f.oy >= 0 ? 0.6 : -0.6)) * push
                }
            }
            f.vx += ax * dt; f.vy += ay * dt
            let sp = (f.vx * f.vx + f.vy * f.vy).squareRoot()
            // A fish in a fright bursts away faster than it ever swims.
            let top = fleeing ? 260.0 : (f.feeding ? 150.0 : 120.0)
            if sp > top { f.vx *= top / sp; f.vy *= top / sp }
            f.x += f.vx * dt; f.y += f.vy * dt
            if f.y > floor - 2 { f.y = floor - 2; f.vy = min(0, f.vy) }
            if f.y < 5 { f.y = 5; f.vy = max(0, f.vy) }
            let was = f.right
            if f.vx > 7 { f.right = true } else if f.vx < -7 { f.right = false } else if !f.feeding { f.right = heading }
            if f.right != was { f.flash = 0.28 }
            f.flash = max(0, f.flash - dt)
            f.phase += dt * (3.5 + sp * 0.12)
            fish[i] = f
        }
    }

    /// Is the whole visiting school out of the picture?
    func hasLeft(_ bounds: Vec2) -> Bool {
        guard passing else { return false }
        let margin = 160.0
        return lead.x < -margin || lead.x > bounds.x + margin
    }

    func draw(_ p: ReefPen, base: UnsafePointer<UInt32>, lit: UnsafePointer<UInt32>, far farInk: UnsafePointer<UInt32>) {
        let frames = ReefArt.schools[kind]
        var pen = p
        for f in fish {
            let s = frames[Int(f.phase) & 1]
            pen.ink = far ? farInk : (f.flash > 0 ? lit : base)
            s.draw(pen, x: ifloor(f.x) - s.w / 2, y: ifloor(f.y) - s.h / 2, flip: !f.right)
        }
    }
}
