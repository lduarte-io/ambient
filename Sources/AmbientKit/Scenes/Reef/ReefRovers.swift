import Foundation

// The reef's own fish, each with its way: the parrotfish that goes from coral to coral, nibbles and
// leaves a puff of sand; angelfish and butterflyfish that keep in pairs; the pufferfish that blows up
// when anything frightens it; and the two clownfish that never leave their anemone.

struct ReefRover {
    enum Kind: Int { case parrot, angel, butterfly, puffer, clown }
    var kind = Kind.parrot
    var p = Vec2.zero, v = Vec2.zero
    var goal = Vec2.zero
    var right = true
    var wait = 0.0
    var phase = 0.0
    var home: (cx: Double, cy: Double, rx: Double, ry: Double) = (0, 0, 1, 1)
    var speed = 14.0
    /// The rover it keeps beside (its pair's leader), or −1.
    var follows = -1
    /// Parrotfish: seconds left nibbling. Puffer: seconds left blown up. Clownfish: seconds left hiding.
    var busy = 0.0
    var untilPuff = 0.0
}

extension ReefScene {
    func populateRovers() {
        let w = Double(W), h = Double(H)
        let wall = set.flipped ? 0.22 : 0.78
        func add(_ kind: ReefRover.Kind, home: (Double, Double, Double, Double), speed: Double, follows: Int = -1) {
            var r = ReefRover()
            r.kind = kind
            r.home = (home.0, home.1, home.2, home.3)
            r.speed = speed * u
            r.follows = follows
            r.p = Vec2(home.0 + rng.range(-1, 1) * home.2, home.1 + rng.range(-1, 1) * home.3)
            r.goal = r.p
            r.phase = rng.range(0, 6)
            rovers.append(r)
        }
        add(.parrot, home: (w * 0.5, h * 0.6, w * 0.4, h * 0.1), speed: 15)
        add(.angel, home: (w * (1 - wall * 0.9 + 0.05), h * 0.5, w * 0.2, h * 0.14), speed: 11)
        add(.angel, home: (0, 0, 1, 1), speed: 13, follows: rovers.count - 1)
        add(.butterfly, home: (w * wall, h * 0.42, w * 0.16, h * 0.12), speed: 13)
        add(.butterfly, home: (0, 0, 1, 1), speed: 15, follows: rovers.count - 1)
        add(.puffer, home: (w * 0.42, h * 0.66, w * 0.3, h * 0.06), speed: 7)
        // The clownfish: their whole world is the anemone, and they dart all about it.
        if let a = set.anemones.first {
            add(.clown, home: (a.x, a.y - 14 * u - 3, 20 * u + 6, 9 * u + 4), speed: 18)
            add(.clown, home: (a.x, a.y - 12 * u - 3, 18 * u + 6, 8 * u + 4), speed: 20)
        }
    }

    func updateRovers(_ dt: Double) {
        for i in rovers.indices {
            var r = rovers[i]
            r.wait -= dt
            r.phase += dt * (5 + r.v.length * 0.2)
            var speed = r.speed
            var scared = false
            for t in threats where t.p.distance(to: r.p) < t.radius * 1.3 { scared = true }
            switch r.kind {
            case .parrot:
                if r.busy > 0 {
                    // Nibbling: nose to the coral, a puff of sand with every bite.
                    r.busy -= dt
                    if Int((r.busy + dt) * 2.5) != Int(r.busy * 2.5) {
                        let mouth = r.p + Vec2(r.right ? 9 : -9, 1)
                        for _ in 0..<3 {
                            motes.add(mouth, Vec2(rng.range(-9, 9), rng.range(-3, 6)), life: rng.range(0.7, 1.4), kind: .sand)
                        }
                    }
                    speed = 0
                } else if r.wait <= 0 {
                    if !set.nibbles.isEmpty, rng.chance(0.7) {
                        let n = set.nibbles[rng.int(0, set.nibbles.count - 1)]
                        r.goal = Vec2(n.x, n.y - 3 * u)
                        r.wait = 30
                    } else {
                        r.goal = Vec2(r.home.cx + rng.range(-1, 1) * r.home.rx, r.home.cy + rng.range(-1, 1) * r.home.ry)
                        r.wait = rng.range(5, 10)
                    }
                } else if r.wait > 12, r.p.distance(to: r.goal) < 5 {
                    r.busy = rng.range(2.5, 4.5)
                    r.wait = rng.range(1, 3) + r.busy
                }
            case .puffer:
                r.untilPuff -= dt
                if (scared || r.untilPuff <= 0), r.busy <= 0 {
                    r.busy = rng.range(3.5, 6)
                    r.untilPuff = rng.range(40, 90)
                }
                if r.busy > 0 { r.busy -= dt; speed *= 0.3 }
                if r.wait <= 0 {
                    r.goal = Vec2(r.home.cx + rng.range(-1, 1) * r.home.rx, r.home.cy + rng.range(-1, 1) * r.home.ry)
                    r.wait = rng.range(6, 12)
                }
            case .clown:
                var hide = scared
                if let ptr = pointerNow, ptr.distance(to: Vec2(r.home.cx, r.home.cy)) < 30 * u, pointerSpeed > 60 * u { hide = true }
                if hide { r.busy = 2.5 }
                if r.busy > 0 {
                    r.busy -= dt
                    r.goal = Vec2(r.home.cx + (i & 1 == 0 ? -3 : 3), r.home.cy + 7 * u)
                    speed *= 2
                } else if r.wait <= 0 {
                    r.goal = Vec2(r.home.cx + rng.range(-1, 1) * r.home.rx, r.home.cy + rng.range(-1, 1) * r.home.ry)
                    r.wait = rng.range(0.5, 2.2)
                }
            case .angel, .butterfly:
                if r.follows >= 0, r.follows < rovers.count {
                    let lead = rovers[r.follows]
                    r.goal = lead.p + Vec2(lead.right ? -15 * u : 15 * u, 5 * u * sin(time * 0.6))
                } else if r.wait <= 0 {
                    r.goal = Vec2(r.home.cx + rng.range(-1, 1) * r.home.rx, r.home.cy + rng.range(-1, 1) * r.home.ry)
                    r.wait = rng.range(5, 11)
                }
                if scared { speed *= 2.2 }
            }
            var want = Vec2.zero
            let d = r.goal - r.p
            if d.length > 1.5, speed > 0 { want = d.normalized * min(speed, d.length * 1.6) }
            if scared, r.kind != .clown, r.kind != .puffer {
                for t in threats where t.p.distance(to: r.p) < t.radius * 1.3 {
                    want += (r.p - t.p).normalized * (speed * 1.6)
                }
            }
            r.v += (want - r.v) * approach(dt, r.kind == .clown ? 0.18 : 0.7)
            r.p += r.v * dt
            r.p.y = min(r.p.y, topY(r.p.x) - 3)
            if r.v.x > 2 { r.right = true } else if r.v.x < -2 { r.right = false }
            rovers[i] = r
        }
    }

    func drawRover(_ p: ReefPen, _ r: ReefRover) {
        let s: ReefSprite
        switch r.kind {
        case .parrot: s = ReefArt.parrotfish
        case .angel: s = ReefArt.angelfish
        case .butterfly: s = ReefArt.butterfly
        case .puffer: s = r.busy > 0 ? ReefBeasts.puffed : ReefArt.puffer
        case .clown: s = ReefArt.clownfish
        }
        let x = ifloor(r.p.x) - s.w / 2, y = ifloor(r.p.y) - s.h / 2
        if r.kind == .puffer, r.busy > 0 {
            s.draw(p, x: x, y: y + Int(sin(time * 3) * 1.2), flip: !r.right)
        } else {
            let amp = r.kind == .parrot ? 1.6 : 1.1
            s.draw(p, x: x, y: y, flip: !r.right, wave: r.phase, amp: (r.kind == .parrot && r.busy > 0) ? 0.6 : amp, k: 0.5)
        }
    }
}
