import Foundation

// The bed's visitors, each a few characters. Summer days bring bees (`8>` under a blur of wings) that
// buzz from open bloom to open bloom and steer round the pointer, a butterfly (`}{`) whose wings open
// and close, a hummingbird (`(o-`) that darts in, hovers and sips at the flowers it likes, and a
// ladybird climbing a stem. Autumn brings a goldfinch (`(o>`) to the seed heads. Winter brings a rabbit
// (`(\_/)`) that hops across the snow leaving tracks that fill in. They have their own dice, so none of
// them ever changes what grows. (How they are drawn: `WildflowersVisitorsDraw.swift`.)

struct WildflowersVisitors {
    struct Bee {
        var x = -30.0, y = 40.0
        var target = -1
        var hover = 0.0
        var facing = 1.0
        var seed = 0.0
    }

    struct Butterfly {
        var x = -30.0, y = 60.0
        var goal = Vec2(-30, 60)
        var plant = -1
        var rest = 0.0
        var away = 6.0
        var out = true
    }

    struct Hummingbird {
        enum State { case away, darting, sipping, leaving }
        var state = State.away
        var x = 0.0, y = 0.0
        var plant = -1
        var sips = 0
        var timer = 20.0
        var facing = 1.0
    }

    struct Ladybird {
        enum State { case away, climbing, sitting, flying }
        var state = State.away
        var plant = -1
        var row = 0.0
        var x = 0.0, y = 0.0
        var timer = 15.0
    }

    struct Goldfinch {
        enum State { case away, arriving, perched, leaving }
        var state = State.away
        var x = 0.0, y = 0.0
        var from = Vec2.zero, to = Vec2.zero
        var t = 0.0
        var plant = -1
        var timer = 12.0
        var facing = 1.0
    }

    struct Rabbit {
        enum State { case away, hopping, sitting }
        var state = State.away
        var x = 0.0
        var dir = 1.0
        var hop = 0.0
        var timer = 10.0
        var hopsLeft = 0
    }

    static let trackCount = 40

    var rng = SplitMix64(seed: 1)
    var bees = [Bee](repeating: Bee(), count: 4)
    var butterfly = Butterfly()
    var hummingbird = Hummingbird()
    var ladybird = Ladybird()
    var goldfinch = Goldfinch()
    var rabbit = Rabbit()
    /// The rabbit's tracks: where each was pressed, and how long ago (negative: none).
    var trackX = [Float](repeating: 0, count: WildflowersVisitors.trackCount)
    var trackAge = [Float](repeating: -1, count: WildflowersVisitors.trackCount)
    var trackNext = 0
    /// The two stems a spider has strung its web between (-1: none), and the day it was spun.
    var webA = -1, webB = -1
    var webDay = -1
    var skein = WildflowersSkein()
}

extension Wildflowers {
    /// Fine weather for flying: daylight and no rain to speak of.
    var fair: Bool { light > 0.55 && rain < 0.12 && snowing < 0.05 }

    /// A plant chosen by the visitors' dice that passes a test: the bed is walked from a random row, so
    /// any plant that passes can be the one, and nil means none does.
    func visitorPick(_ ok: (Plant) -> Bool) -> Int? {
        let start = visitors.rng.int(0, capPlants - 1)
        for k in 0..<capPlants {
            let i = (start + k) % capPlants
            if plants[i].live, ok(plants[i]) { return i }
        }
        return nil
    }

    func stepVisitors(_ dt: Double) {
        stepBees(dt)
        stepButterfly(dt)
        stepHummingbird(dt)
        stepLadybird(dt)
        stepGoldfinch(dt)
        stepRabbit(dt)
        stepGeese(dt)
        stepWeb()
    }

    // MARK: Bees

    func stepBees(_ dt: Double) {
        let working = fair && year > 0.14 && year < 0.62
        for b in visitors.bees.indices {
            var bee = visitors.bees[b]
            bee.seed += dt
            var goal = Vec2(b & 1 == 0 ? -40 : W + 40, groundY * 0.3)
            if working {
                if bee.target < 0 || !plants[bee.target].live || plants[bee.target].stage != .bloom {
                    // A bloom no other bee is working, if there is one.
                    bee.target = -1
                    for _ in 0..<3 {
                        guard let i = visitorPick({ $0.stage == .bloom }) else { break }
                        bee.target = i
                        var taken = false
                        for o in visitors.bees.indices where o != b && visitors.bees[o].target == i { taken = true }
                        if !taken { break }
                    }
                    bee.hover = visitors.rng.range(2, 5)
                }
                if bee.target >= 0 {
                    let head = headPoint(plants[bee.target])
                    goal = Vec2(head.x + (Double(b) - 1.5) * 6, head.y - 7 - Double(b & 1) * 4)
                }
            } else {
                bee.target = -1
            }
            // A buzzing line: straight at the bloom, shaken sideways all the way.
            var to = goal - Vec2(bee.x, bee.y)
            let far = to.length
            if far < 5, bee.target >= 0 {
                bee.hover -= dt
                if bee.hover <= 0 { bee.target = -1 }
            }
            to = to.normalized * min(46 * u, far * 3)
            let buzz = Double(b) * 13.7
            to.x += Noise.wander(bee.seed * 2.9 + buzz, seed: noiseSeed &+ 91) * 20 * u
            to.y += Noise.wander(bee.seed * 3.3 + buzz, seed: noiseSeed &+ 92) * 16 * u
            // It gives the breeze a wide berth.
            if let p = pointer {
                let off = Vec2(bee.x, bee.y) - p
                let d = off.length
                if d < 42 * u { to += off.normalized * ((42 * u - d) * 5) }
            }
            if abs(to.x) > 6 { bee.facing = to.x > 0 ? 1 : -1 }
            bee.x += to.x * dt
            bee.y = min(bee.y + to.y * dt, groundY - 10)
            visitors.bees[b] = bee
        }
    }

    // MARK: The butterfly

    func stepButterfly(_ dt: Double) {
        var f = visitors.butterfly
        defer { visitors.butterfly = f }
        let season = fair && year > 0.2 && year < 0.6
        if f.out {
            f.away -= dt
            guard season, f.away <= 0 else { return }
            f.out = false
            f.x = visitors.rng.chance(0.5) ? -10 : W + 10
            f.y = groundY * visitors.rng.range(0.3, 0.6)
            f.goal = Vec2(W * visitors.rng.range(0.2, 0.8), groundY * visitors.rng.range(0.35, 0.75))
            return
        }
        if f.rest > 0 {
            // Settled on a bloom, wings slowly opening and closing.
            f.rest -= dt
            if f.plant >= 0, plants[f.plant].live, plants[f.plant].stage == .bloom {
                let h = headPoint(plants[f.plant])
                f.x = h.x
                f.y = h.y - 8
            } else {
                f.rest = 0
            }
            if let p = pointer, Vec2(f.x, f.y).distance(to: p) < 30 * u { f.rest = 0 }
            if f.rest <= 0 {
                f.plant = -1
                f.goal = Vec2(W * visitors.rng.range(0.1, 0.9), groundY * visitors.rng.range(0.3, 0.7))
            }
            return
        }
        var to = f.goal - Vec2(f.x, f.y)
        if to.length < 8 {
            if !season {
                f.out = true
                f.away = visitors.rng.range(20, 50)
                return
            }
            if f.plant >= 0 {
                f.rest = visitors.rng.range(4, 9)
                return
            }
            if visitors.rng.chance(0.55), let i = visitorPick({ $0.stage == .bloom }) {
                f.plant = i
                let h = headPoint(plants[i])
                f.goal = Vec2(h.x, h.y - 8)
            } else {
                f.goal = Vec2(W * visitors.rng.range(0.08, 0.92), groundY * visitors.rng.range(0.3, 0.75))
            }
        }
        if !season { f.goal = Vec2(f.x < W / 2 ? -20 : W + 20, groundY * 0.3) }
        to = to.normalized * (22 * u)
        // A fluttering line: it bobs and sideslips as it goes.
        f.x += (to.x + sin(clock * 3.1) * 9 * u) * dt
        f.y += (to.y + sin(clock * 7.3) * 22 * u) * dt
        f.y = min(f.y, groundY - 12)
    }

    // MARK: The hummingbird

    func stepHummingbird(_ dt: Double) {
        var h = visitors.hummingbird
        defer { visitors.hummingbird = h }
        switch h.state {
        case .away:
            h.timer -= dt
            guard h.timer <= 0 else { return }
            h.timer = visitors.rng.range(25, 60)
            guard fair, year > 0.2, year < 0.56,
                  let i = visitorPick({ $0.stage == .bloom && Wildflowers.species[$0.species].nectar }) else { return }
            h.plant = i
            h.sips = visitors.rng.int(2, 4)
            h.x = visitors.rng.chance(0.5) ? -12 : W + 12
            h.y = groundY * visitors.rng.range(0.2, 0.5)
            h.state = .darting
        case .darting:
            guard h.plant >= 0, plants[h.plant].live, plants[h.plant].stage == .bloom else { h.state = .leaving; return }
            let head = headPoint(plants[h.plant])
            // It hangs a little to one side of the bloom, bill toward it.
            let side = h.x < head.x ? -1.0 : 1.0
            let to = Vec2(head.x + side * 13, head.y - 1) - Vec2(h.x, h.y)
            h.facing = -side
            let d = to.length
            if d < 3 {
                h.state = .sipping
                h.timer = visitors.rng.range(2, 3.5)
            } else {
                let v = to.normalized * min(150 * u, d * 6 + 20)
                h.x += v.x * dt
                h.y += v.y * dt
            }
        case .sipping:
            guard h.plant >= 0, plants[h.plant].live, plants[h.plant].stage == .bloom else { h.state = .leaving; return }
            let head = headPoint(plants[h.plant])
            h.x = head.x - h.facing * 13
            h.y = head.y - 1 + sin(clock * 9) * 1.2
            h.timer -= dt
            if let p = pointer, Vec2(h.x, h.y).distance(to: p) < 36 * u {
                h.timer = 0
                h.sips = 0
            }
            if h.timer <= 0 {
                h.sips -= 1
                let next = h.sips > 0 ? visitorPick({ $0.stage == .bloom && Wildflowers.species[$0.species].nectar }) : nil
                if let next, next != h.plant {
                    h.plant = next
                    h.state = .darting
                } else {
                    h.state = .leaving
                }
            }
        case .leaving:
            h.x += h.facing * -170 * u * dt
            h.y -= 50 * u * dt
            if h.x < -20 || h.x > W + 20 || h.y < -12 {
                h.state = .away
                h.timer = visitors.rng.range(30, 80)
            }
        }
    }

    // MARK: The ladybird

    func stepLadybird(_ dt: Double) {
        var l = visitors.ladybird
        defer { visitors.ladybird = l }
        switch l.state {
        case .away:
            l.timer -= dt
            guard l.timer <= 0 else { return }
            l.timer = visitors.rng.range(15, 40)
            guard light > 0.4, rain < 0.3, year > 0.15, year < 0.6,
                  let i = visitorPick({ $0.sprouted && $0.fall == 0 && $0.grow >= 5 }) else { return }
            l.plant = i
            l.row = 0
            l.state = .climbing
        case .climbing, .sitting:
            guard l.plant >= 0, plants[l.plant].live, plants[l.plant].fall == 0 else { l.state = .flying; return }
            let p = plants[l.plant]
            let top = min(p.grow, Double(p.tall)) - 0.3
            if l.state == .climbing {
                l.row += dt * 0.42
                if l.row >= top {
                    l.row = top
                    l.state = .sitting
                    l.timer = visitors.rng.range(3, 7)
                }
            } else {
                l.timer -= dt
                if l.timer <= 0 { l.state = .flying }
            }
            let k = Int(l.row)
            let a = cellPoint(p, k), b = cellPoint(p, k + 1)
            let f = l.row - Double(k)
            l.x = a.x + (b.x - a.x) * f + 1
            l.y = a.y + (b.y - a.y) * f
        case .flying:
            l.x += 26 * u * dt
            l.y -= 34 * u * dt
            if l.y < -10 || l.x > W + 10 {
                l.state = .away
                l.timer = visitors.rng.range(20, 60)
            }
        }
    }

    // MARK: The goldfinch

    func stepGoldfinch(_ dt: Double) {
        var g = visitors.goldfinch
        defer { visitors.goldfinch = g }
        switch g.state {
        case .away:
            g.timer -= dt
            guard g.timer <= 0 else { return }
            g.timer = visitors.rng.range(14, 30)
            // It likes a sunflower gone to seed best, and takes any seed head otherwise.
            guard light > 0.4, rain < 0.3, year > 0.5, year < 0.78 else { return }
            let sunflower = visitorPick { $0.stage == .seedHead && $0.species == WildflowersSpecies.sunflowerIndex }
            guard let i = sunflower ?? visitorPick({ $0.stage >= .seedHead && $0.fall == 0 && $0.tall >= 4 }) else { return }
            g.plant = i
            let left = visitors.rng.chance(0.5)
            g.from = Vec2(left ? -12 : W + 12, groundY * visitors.rng.range(0.1, 0.4))
            g.x = g.from.x
            g.y = g.from.y
            g.facing = left ? 1 : -1
            g.t = 0
            g.state = .arriving
        case .arriving:
            guard g.plant >= 0, plants[g.plant].live else { g.state = .away; return }
            let perch = perchPoint(plants[g.plant])
            g.t = min(1, g.t + dt / 3)
            let e = smoothstep(0, 1, g.t)
            let p = Vec2.lerp(g.from, perch, e)
            g.x = p.x
            g.y = p.y + sin(g.t * .pi) * 22 * u
            if g.t >= 1 {
                g.state = .perched
                g.timer = visitors.rng.range(14, 30)
            }
        case .perched:
            guard g.plant >= 0, plants[g.plant].live, plants[g.plant].fall == 0 else { fly(&g); return }
            let perch = perchPoint(plants[g.plant])
            g.x = perch.x
            g.y = perch.y
            g.timer -= dt
            if visitors.rng.chance(dt * 0.25) { g.facing = -g.facing }
            if let p = pointer, Vec2(g.x, g.y).distance(to: p) < 40 * u { fly(&g) } else if g.timer <= 0 { fly(&g) }
        case .leaving:
            g.t = min(1, g.t + dt / 2.4)
            let p = Vec2.lerp(g.from, g.to, g.t * g.t)
            g.x = p.x
            g.y = p.y
            if g.t >= 1 {
                g.state = .away
                g.timer = visitors.rng.range(25, 60)
            }
        }
    }

    func fly(_ g: inout WildflowersVisitors.Goldfinch) {
        g.state = .leaving
        g.from = Vec2(g.x, g.y)
        let right = visitors.rng.chance(g.x < W / 2 ? 0.3 : 0.7)
        g.to = Vec2(right ? W + 16 : -16, groundY * visitors.rng.range(0, 0.25))
        g.facing = right ? 1 : -1
        g.t = 0
    }

    /// Where a bird's feet go: the top of the plant's head.
    func perchPoint(_ p: Plant) -> Vec2 {
        let sp = Wildflowers.species[p.species]
        let c = cellPoint(p, p.tall + sp.crown)
        return Vec2(c.x + 2, c.y + 8)
    }

    // MARK: The rabbit

    func stepRabbit(_ dt: Double) {
        for k in 0..<WildflowersVisitors.trackCount where visitors.trackAge[k] >= 0 {
            visitors.trackAge[k] += Float(dt)
            if visitors.trackAge[k] > 45 || snowCover < 0.2 { visitors.trackAge[k] = -1 }
        }
        var r = visitors.rabbit
        defer { visitors.rabbit = r }
        switch r.state {
        case .away:
            r.timer -= dt
            guard r.timer <= 0 else { return }
            r.timer = visitors.rng.range(12, 28)
            guard snowCover > 0.45 else { return }
            r.dir = visitors.rng.chance(0.5) ? 1 : -1
            r.x = r.dir > 0 ? -20 : W + 20
            r.hop = 0
            r.hopsLeft = visitors.rng.int(3, 7)
            r.state = .hopping
        case .hopping:
            r.hop += dt / 0.55
            r.x += r.dir * 30 * u * dt
            if r.hop >= 1 {
                // It lands: a print in the snow.
                r.hop = 0
                visitors.trackX[visitors.trackNext] = Float(r.x)
                visitors.trackAge[visitors.trackNext] = 0
                visitors.trackNext = (visitors.trackNext + 1) % WildflowersVisitors.trackCount
                r.hopsLeft -= 1
                if r.hopsLeft <= 0, r.x > 20, r.x < W - 20 {
                    r.state = .sitting
                    r.timer = visitors.rng.range(2, 5)
                }
            }
            // The breeze at its back sends it on its way.
            if let p = pointer, abs(p.x - r.x) < 40 * u, p.y > groundY - 60 * u { r.hopsLeft = 9 }
            if r.x < -24 || r.x > W + 24 {
                r.state = .away
                r.timer = visitors.rng.range(25, 60)
            }
        case .sitting:
            r.timer -= dt
            if let p = pointer, abs(p.x - r.x) < 40 * u, p.y > groundY - 60 * u { r.timer = 0 }
            if r.timer <= 0 {
                r.state = .hopping
                r.hopsLeft = visitors.rng.int(3, 8)
            }
        }
    }

    // MARK: The web

    /// Once a day, late in the season, a spider strings a web between two stems that stand close.
    func stepWeb() {
        let days = Int((dayStart + clock / Wildflowers.daySeconds).rounded(.down))
        if visitors.webA >= 0 {
            let a = plants[visitors.webA], b = plants[visitors.webB]
            if !a.live || !b.live || a.fall > 0 || b.fall > 0 || snowCover > 0.3 || year < 0.38 {
                visitors.webA = -1
                visitors.webB = -1
            }
        }
        guard days != visitors.webDay else { return }
        visitors.webDay = days
        visitors.webA = -1
        visitors.webB = -1
        guard year > 0.4, year < 0.76 else { return }
        for _ in 0..<12 {
            guard let i = visitorPick({ $0.sprouted && $0.fall == 0 && $0.grow >= 6 }) else { continue }
            for j in 0..<capPlants where j != i && plants[j].live && plants[j].sprouted && plants[j].fall == 0 && plants[j].grow >= 6 {
                let gap = plants[j].x - plants[i].x
                if gap > 20, gap < 44 {
                    visitors.webA = i
                    visitors.webB = j
                    return
                }
            }
        }
    }
}
