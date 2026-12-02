import Foundation

// The garden's creatures, each with its own season and its own fear of the hand: an egret that wades
// and strikes in summer, a frog on its stone through the rainy season, dragonflies (blue in summer, red
// in autumn), the crow that comes for the persimmons, a wagtail running on the winter snow and leaving
// tracks, a bush warbler on the plum at the year's turn. Each is a small state machine driven by `dt`
// alone; nothing here grows (the tracks are a ring).

final class TGCreatures {
    let geo: TGGeo
    let garden: TGGarden
    let plants: TGPlants
    let water: TGWater
    var rng: SplitMix64
    /// The scale the sprites are stamped at.
    let sc: Double
    var hand: Vec2?

    // The egret: 0 away, 1 flying in, 2 wading, 3 flying off.
    var egret = 0
    var egretT = 0.0, egretWait = 25.0, egretNext = 6.0, egretStrike = -1.0, egretFish = 0.0
    var egretFrom = Vec2.zero, egretTo = Vec2.zero, egretFace = -1.0
    var egretFlushed = false
    var catches = 0
    let egretSpot: Vec2

    // The frog: 0 under the water, 1 on its stone, 2 jumping in, 3 climbing out.
    var frog = 0
    var frogT = 0.0, frogWait = 4.0
    let frogSpot: Vec2, frogWater: Vec2

    // The crow: 0 away, 1 flying in, 2 at the persimmon, 3 flying off.
    var crow = 0
    var crowT = 0.0, crowWait = 30.0, crowFrom = Vec2.zero, crowTo = Vec2.zero, crowFace = -1.0
    var crowCarry = false
    var crowFruit = 0
    var taken = 0

    // The wagtail: 0 away, 1 on the ground, 2 flying off, 3 flying in.
    var wag = 0
    var wagP = Vec2.zero, wagFrom = Vec2.zero, wagTo = Vec2.zero
    var wagT = 0.0, wagWait = 15.0, wagRun = 0.0, wagPause = 1.0, wagFace = -1.0, wagDir = -1.0, wagStep = 0.0
    var tracks: [(x: Int16, y: Int16, born: Float)] = []
    private var trackNext = 0
    static let trackCap = 48

    // The warbler: 0 away, 1 perched, 2 hopping, 3 flying off, 4 flying in.
    var warb = 0
    var warbT = 0.0, warbWait = 12.0, warbFrom = Vec2.zero, warbTo = Vec2.zero, warbFace = -1.0, warbSing = 0.0
    var warbPerch = 0
    let perches: [Vec2]

    // The dragonflies.
    struct Fly { var p: Vec2; var to: Vec2; var hover: Double; var active: Bool; var leaving: Bool }
    var flies: [Fly] = []
    static let flyCount = 3

    // The fireflies come to the hand's light.
    var gather = 0.0
    var windDir = 1.0
    /// The festival lanterns' lanes: where each is set on the water, and how far it drifts.
    var lanes: [(x: Double, y: Double, reach: Double)] = []
    static let laneRows = [0.735, 0.82, 0.755, 0.83, 0.745, 0.765, 0.825, 0.74, 0.76]

    init(geo: TGGeo, garden: TGGarden, plants: TGPlants, water: TGWater, seed: UInt64) {
        self.geo = geo
        self.garden = garden
        self.plants = plants
        self.water = water
        rng = SplitMix64(seed: seed)
        sc = TGSprite.scale(geo.u)
        let g = geo
        // The egret wades in the near shallows on the right.
        let aim = Vec2(g.pondX(0.655), g.pondY(0.79))
        var best = aim, bestD = Double.infinity
        for y in stride(from: max(0, Int(g.pondY(0.72))), to: min(g.H, Int(g.pondY(0.86))), by: 1) {
            for x in stride(from: max(0, Int(g.pondX(0.58))), to: min(g.W, Int(g.pondX(0.72))), by: 1) {
                let i = y * g.W + x
                guard garden.kind[i] == TGKind.pond, garden.rim[i] > 190, garden.rim[i] < 232 else { continue }
                let d = Vec2(Double(x), Double(y)).distance(to: aim)
                if d < bestD { bestD = d; best = Vec2(Double(x), Double(y)) }
            }
        }
        egretSpot = best
        frogSpot = Vec2(g.frogStone.x, g.frogStone.y - 4.5 * g.u)
        frogWater = frogSpot + Vec2(-11 * g.u, 7 * g.u)
        perches = TGPlants.plumTips.map { g.p($0.0, $0.1, .plum) } + [Vec2(g.x(0.452, .plum), Double(g.wallTop)), Vec2(g.x(0.335, .plum), Double(g.wallTop))]
        for _ in 0..<Self.flyCount { flies.append(Fly(p: .zero, to: .zero, hover: 0, active: false, leaving: false)) }
        for k in 0..<Self.lanternCount {
            let y = g.pondY(Self.laneRows[k % Self.laneRows.count]), yi = Int(y)
            var x = g.pondX(0.15 + 0.05 * tgUnit(k, 412))
            while x < (g.tall ? g.pondC.x : g.Wd * 0.5), !water.inPond(Int(x), yi) { x += 1 }
            var end = g.Wd - 1
            while end > x, !water.inPond(Int(end), yi) { end -= 1 }
            lanes.append((x + 3 * g.u, y, max(0, end - x - (9 + 12 * tgUnit(k, 413)) * g.u)))
        }
        tracks.reserveCapacity(Self.trackCap)
    }

    // MARK: The seasons

    static func egretSeason(_ yp: Double) -> Bool { yp > 0.29 && yp < 0.58 }
    static func frogSeason(_ yp: Double) -> Bool { yp > 0.22 && yp < 0.48 }
    static func crowSeason(_ yp: Double) -> Bool { yp > 0.57 && yp < 0.87 }
    static func wagtailSeason(_ yp: Double) -> Bool { yp > 0.765 && yp < 0.955 }
    static func warblerSeason(_ yp: Double) -> Bool { yp < 0.2 || yp > 0.94 }
    /// How many dragonflies are about (0…1): blue ones in high summer, red ones in early autumn.
    static func dragonflies(_ yp: Double) -> Double { tgRamp(yp, 0.30, 0.34) * (1 - tgRamp(yp, 0.62, 0.66)) }

    /// The opening: whoever's season it is is already there.
    func begin(yp: Double, day: Bool) {
        if Self.frogSeason(yp), frog == 0 { frog = 1 }
        guard day else { return }
        if Self.egretSeason(yp), egret == 0 { egret = 2; egretWait = rng.range(50, 140); egretNext = rng.range(2, 6) }
        if Self.wagtailSeason(yp), wag == 0 { wag = 1; wagP = groundPoint() }
        if Self.warblerSeason(yp), warb == 0 { warb = 1; warbPerch = rng.int(0, perches.count - 1); warbWait = rng.range(3, 8) }
    }

    private func near(_ p: Vec2, _ r: Double) -> Bool { hand.map { $0.distance(to: p) < r * geo.u } ?? false }

    /// A click near a creature startles it as the hand would.
    func startle(at p: Vec2) {
        let was = hand
        hand = p
        update(dt: 0, time: 0, yp: lastYear, day: lastDay, snow: 0, wind: 0)
        hand = was
    }
    private var lastYear = 0.0, lastDay = true

    private func groundPoint() -> Vec2 {
        let land = geo.wagLand
        for _ in 0..<40 {
            let p = Vec2(rng.range(land.x0, land.x1) * geo.Wd, rng.range(land.y0, land.y1) * geo.Hd)
            let i = Int(p.y) * geo.W + Int(p.x)
            if garden.kind[i] == TGKind.ground, garden.kind[i - 3] == TGKind.ground, garden.kind[i + 3] == TGKind.ground { return p }
        }
        return geo.tall ? Vec2((land.x0 + land.x1) / 2 * geo.Wd, (land.y0 + land.y1) / 2 * geo.Hd) : geo.p(0.3, 0.93)
    }
    private func offscreen(_ right: Bool, _ fy: Double) -> Vec2 { Vec2(right ? geo.Wd + 24 * geo.u : -24 * geo.u, geo.y(fy)) }

    // MARK: Update

    func update(dt: Double, time: Double, yp: Double, day: Bool, snow: Double, wind: Double) {
        lastYear = yp; lastDay = day
        let u = geo.u
        windDir += ((wind >= 0 ? 1 : -1) - windDir) * approach(dt, 4)
        gather += ((hand != nil && !day ? 1.0 : 0.0) - gather) * approach(dt, 1.2)

        // The egret.
        switch egret {
        case 0:
            if Self.egretSeason(yp), day, !near(egretSpot, 90) {
                egretWait -= dt
                if egretWait <= 0 {
                    egret = 1; egretT = 0
                    egretFrom = offscreen(rng.chance(0.6), 0.1); egretTo = egretSpot
                    egretFace = egretTo.x > egretFrom.x ? 1 : -1
                }
            }
        case 1:
            egretT += dt
            if egretT >= 4.5 { egret = 2; egretT = 0; egretWait = rng.range(70, 160); egretNext = rng.range(3, 8); egretStrike = -1 }
        case 2:
            egretT += dt; egretWait -= dt
            egretFish = max(0, egretFish - dt)
            let flushed = near(egretSpot + Vec2(0, -12 * u * sc), 46)
            if flushed || !Self.egretSeason(yp) || !day || egretWait <= 0 {
                egret = 3; egretT = 0; egretFlushed = flushed
                egretFrom = egretSpot
                let right = (hand?.x ?? 0) < egretSpot.x
                egretTo = offscreen(right, 0.04)
                egretFace = right ? 1 : -1
            } else if egretStrike >= 0 {
                let before = egretStrike
                egretStrike += dt
                if before < 0.55, egretStrike >= 0.55 {
                    let bill = egretSpot + Vec2(-13 * sc, 0)
                    water.ring(at: bill, size: 9 * u, life: 1.3)
                    if rng.chance(0.4) { catches += 1; egretFish = 2.6 }
                }
                if egretStrike > 1.5 { egretStrike = -1; egretNext = rng.range(5, 13) }
            } else {
                egretNext -= dt
                if egretNext <= 0 { egretStrike = 0 }
                if rng.chance(dt / 5) { water.ring(at: egretSpot + Vec2(rng.range(-2, 2) * u, 1), size: 5 * u, life: 1.2) }
            }
        default:
            egretT += dt
            if egretT >= 4 { egret = 0; egretWait = egretFlushed ? rng.range(25, 50) : rng.range(40, 110) }
        }

        // The frog.
        switch frog {
        case 0:
            if Self.frogSeason(yp), !near(frogSpot, 60) {
                frogWait -= dt
                if frogWait <= 0 { frog = 3; frogT = 0 }
            }
        case 1:
            frogT += dt
            if near(frogSpot, 34) || !Self.frogSeason(yp) || rng.chance(dt / 55) { frog = 2; frogT = 0 }
        case 2:
            frogT += dt
            if frogT >= 0.45 { frog = 0; frogWait = rng.range(5, 13); water.ring(at: frogWater, size: 10 * u, life: 1.5) }
        default:
            frogT += dt
            if frogT >= 0.55 { frog = 1; frogT = 0 }
        }

        // The crow and the persimmons.
        if yp > 0.3, yp < 0.52 { plants.fruitLeft = plants.fruit.count }
        switch crow {
        case 0:
            if Self.crowSeason(yp), day, plants.fruitLeft > 0 {
                crowWait -= dt
                if crowWait <= 0 {
                    crow = 1; crowT = 0; crowCarry = false
                    crowFrom = offscreen(true, 0.03)
                    crowFruit = openestFruit()
                    crowTo = plants.fruit[crowFruit] + Vec2(0, -2 * u)
                    crowFace = -1
                }
            }
        case 1:
            crowT += dt
            if crowT >= 4 { crow = 2; crowT = 0; crowWait = rng.range(4, 8) }
        case 2:
            crowT += dt; crowWait -= dt
            let flushed = near(crowTo, 44)
            if flushed || crowWait <= 0 || !day {
                if !flushed, plants.fruitLeft > 0, crowFruit < plants.fruitLeft {
                    // Takes the fruit it sat by: it swaps to the end of the hanging ones and is gone.
                    plants.fruit.swapAt(crowFruit, plants.fruitLeft - 1)
                    plants.fruitLeft -= 1; crowCarry = true; taken += 1
                }
                crow = 3; crowT = 0; crowFrom = crowTo
                crowTo = offscreen(false, 0.02); crowFace = -1
            }
        default:
            crowT += dt
            if crowT >= 4 { crow = 0; crowCarry = false; crowWait = rng.range(50, 110) }
        }

        // The wagtail.
        switch wag {
        case 0:
            if Self.wagtailSeason(yp), day {
                wagWait -= dt
                if wagWait <= 0 {
                    wag = 3; wagT = 0
                    wagTo = groundPoint()
                    if near(wagTo, 80) { wagWait = 5; wag = 0 }
                    wagFrom = offscreen(rng.chance(0.5), 0.55)
                    wagFace = wagTo.x > wagFrom.x ? 1 : -1
                }
            }
        case 1:
            if near(wagP, 40) || !Self.wagtailSeason(yp) || !day {
                wag = 2; wagT = 0; wagFrom = wagP
                let right = (hand?.x ?? 0) < wagP.x
                wagTo = offscreen(right, 0.6); wagFace = right ? 1 : -1
            } else if wagRun > 0 {
                wagRun -= dt
                let step = 30 * u * dt * wagDir
                var nx = wagP.x + step
                let ahead = Int(wagP.y) * geo.W + Int(clamp(nx + wagDir * 4 * u, 0, geo.Wd - 1))
                if nx < geo.wagRun.x0 || nx > geo.wagRun.x1 || garden.kind[ahead] != TGKind.ground { wagDir = -wagDir; nx = wagP.x; wagRun = 0 }
                wagP.x = nx
                wagFace = wagDir
                wagStep += abs(step)
                if wagStep > 3 * u {
                    wagStep = 0
                    let t = (x: Int16(clamp(wagP.x, 0, geo.Wd - 2)), y: Int16(clamp(wagP.y, 0, geo.Hd - 1)), born: Float(time))
                    if tracks.count < Self.trackCap { tracks.append(t) } else { tracks[trackNext] = t; trackNext = (trackNext + 1) % Self.trackCap }
                }
            } else {
                wagPause -= dt
                if wagPause <= 0 {
                    wagRun = rng.range(0.3, 0.9); wagPause = rng.range(0.4, 1.6)
                    if rng.chance(0.45) { wagDir = -wagDir }
                    let y = clamp(wagP.y + rng.range(-2, 2) * u, geo.wagRun.y0, geo.wagRun.y1)
                    if garden.kind[Int(y) * geo.W + Int(wagP.x)] == TGKind.ground { wagP.y = y }
                }
            }
        case 2:
            wagT += dt
            if wagT >= 3 { wag = 0; wagWait = rng.range(18, 40) }
        default:
            wagT += dt
            if wagT >= 2.6 { wag = 1; wagP = wagTo; wagPause = 1 }
        }

        // The warbler.
        switch warb {
        case 0:
            if Self.warblerSeason(yp), day {
                warbWait -= dt
                if warbWait <= 0 {
                    warb = 4; warbT = 0
                    warbPerch = rng.int(0, perches.count - 1)
                    warbFrom = offscreen(true, 0.05); warbTo = perches[warbPerch]
                    warbFace = -1
                }
            }
        case 1:
            warbWait -= dt
            warbSing = max(0, warbSing - dt)
            if rng.chance(dt / 6) { warbSing = rng.range(1.2, 2.6) }
            if near(perches[warbPerch], 38) || !Self.warblerSeason(yp) || !day {
                warb = 3; warbT = 0; warbFrom = perches[warbPerch]
                warbTo = offscreen(true, 0.02); warbFace = 1
            } else if warbWait <= 0 {
                warb = 2; warbT = 0; warbFrom = perches[warbPerch]
                var next = rng.int(0, perches.count - 1)
                if next == warbPerch { next = (next + 1) % perches.count }
                warbPerch = next; warbTo = perches[next]
                warbFace = warbTo.x > warbFrom.x ? 1 : -1
            }
        case 2:
            warbT += dt
            if warbT >= 0.7 { warb = 1; warbWait = rng.range(3, 9) }
        case 3:
            warbT += dt
            if warbT >= 2.5 { warb = 0; warbWait = rng.range(15, 40) }
        default:
            warbT += dt
            if warbT >= 2.5 { warb = 1; warbWait = rng.range(3, 8) }
        }

        // The dragonflies.
        let about = Self.dragonflies(yp) * (day ? 1 : 0)
        for k in flies.indices {
            var f = flies[k]
            let want = about > 0.08 + Double(k) * 0.3
            if want, !f.active {
                f.active = true; f.leaving = false
                f.p = offscreen(rng.chance(0.5), rng.range(0.55, 0.75)); f.to = flyTarget(); f.hover = 0
            } else if !want, f.active, !f.leaving {
                f.leaving = true; f.to = offscreen(f.p.x > geo.pondC.x, 0.5); f.hover = 0
            }
            if f.active {
                if let h = hand, h.distance(to: f.p) < 40 * u, !f.leaving {
                    let away = (f.p - h).normalized
                    f.to = Vec2(clamp(f.p.x + away.x * 70 * u, 0, geo.Wd), clamp(f.p.y + away.y * 40 * u, geo.pondY(0.45), geo.pondY(0.9)))
                    f.hover = 0
                }
                if f.hover > 0 {
                    f.hover -= dt
                    if f.hover <= 0 { f.to = flyTarget() }
                } else {
                    let d = f.to - f.p, l = d.length, step = 80 * u * dt
                    if l <= step {
                        f.p = f.to
                        if f.leaving { f.active = false } else { f.hover = rng.range(0.8, 3.4) }
                    } else { f.p += d * (step / l) }
                }
            }
            flies[k] = f
        }
    }

    /// The hanging fruit the crow can be seen at best: the most open sky round it.
    private func openestFruit() -> Int {
        var best = 0, bestScore = -1
        for k in 0..<plants.fruitLeft {
            let q = plants.fruit[k]
            var score = 0
            for dy in stride(from: -10, through: 0, by: 2) {
                for dx in stride(from: -6, through: 6, by: 2) {
                    let x = Int(q.x) + Int(Double(dx) * sc), y = Int(q.y) + Int(Double(dy) * sc)
                    if x >= 0, y >= 0, x < geo.W, y < geo.H, garden.kind[y * geo.W + x] <= TGKind.hill { score += 1 }
                }
            }
            if score > bestScore { bestScore = score; best = k }
        }
        return best
    }

    private func flyTarget() -> Vec2 {
        let p = water.randomPondPoint(maxRim: 235)
        return p + Vec2(0, -rng.range(4, 30) * geo.u)
    }

    // MARK: Draw

    /// A point on a flight from `a` to `b` at `t` (0…1): an arc, easing in to land when `landing`.
    private func flight(_ a: Vec2, _ b: Vec2, _ t: Double, landing: Bool, lift: Double) -> Vec2 {
        let s = landing ? 1 - (1 - t) * (1 - t) : t * t
        return Vec2.lerp(a, b, s) + Vec2(0, -sin(.pi * t) * lift * geo.u)
    }

    /// The crow at the persimmon and the carp streamers: behind the wall and the trees.
    func drawBehind(_ f: TGFrame) {
        if crow == 2 {
            let bob = Int(crowT * 3) % 3 == 0 ? 1 : 0
            f.stamp(TGSprite.crow, Int(crowTo.x), Int(crowTo.y) + bob, scale: sc, flip: false, behind: garden.kind)
        }
    }

    /// The warbler on the plum (in front of it).
    func drawPerched(_ f: TGFrame, time: Double) {
        guard warb == 1 else { return }
        let p = perches[warbPerch]
        let sing = warbSing > 0 && Int(time * 6) & 1 == 0
        f.stamp(sing ? TGSprite.warblerSing : TGSprite.warbler, Int(p.x), Int(p.y), scale: sc, flip: warbFace > 0)
    }

    /// The egret and the frog, at the water.
    func drawWaterside(_ f: TGFrame, time: Double) {
        let u = geo.u
        // The frog.
        switch frog {
        case 1:
            let call = Int(time * 4) % 5 < 2 && sin(time * 0.6) > 0.2
            f.stamp(call ? TGSprite.frogCall : TGSprite.frog, Int(frogSpot.x), Int(frogSpot.y), scale: sc, flip: false)
        case 2, 3:
            let t = clamp(frog == 2 ? frogT / 0.45 : 1 - frogT / 0.55, 0, 1)
            let p = Vec2.lerp(frogSpot, frogWater, t) + Vec2(0, -sin(.pi * t) * 7 * u)
            if t < 0.9 { f.stamp(TGSprite.frog, Int(p.x), Int(p.y), scale: sc, flip: false) }
        default:
            // Its eyes just above the water before it climbs out.
            if Self.frogSeason(0.3), frogWait < 3, frogWait > 0 {
                let x = Int(frogWater.x), y = Int(frogWater.y)
                if water.inPond(x, y) { f.plot(x - 1, y, TG.frog); f.plot(x + 1, y, TG.frog); f.plot(x - 1, y - 1, TG.yellow); f.plot(x + 1, y - 1, TG.yellow) }
            }
        }
        // The egret.
        if egret == 2 {
            let s: TGSprite
            if egretStrike >= 0 {
                s = egretStrike < 0.25 || (egretStrike > 0.85 && egretStrike < 1.2) ? TGSprite.egretLean : (egretStrike <= 0.85 ? TGSprite.egretStrike : TGSprite.egretStand)
            } else { s = TGSprite.egretStand }
            let x = Int(egretSpot.x), y = Int(egretSpot.y)
            f.reflect(s, x, y, scale: sc, flip: false, garden: garden)
            f.stamp(s, x, y, scale: sc, flip: false)
            if egretFish > 0, s === TGSprite.egretStand {
                let bx = x - Int(13 * sc), by = y - Int(20 * sc)
                f.plot(bx, by + 1, TG.water2); f.plot(bx - 1, by + 1, TG.snow1); f.plot(bx + 1, by + 2, TG.water2)
            }
        }
    }

    /// The wagtail and its tracks in the snow.
    func drawGround(_ f: TGFrame, time: Double, snow: Double) {
        if snow > 0.3 {
            for t in tracks where Float(time) - t.born < 90 {
                let i = Int(t.y) * geo.W + Int(t.x)
                // A pair of prints, left foot and right.
                press(f, i - geo.W)
                press(f, i + 1 + geo.W)
            }
        }
        if wag == 1 {
            let up = wagRun <= 0 && Int(time * 5) & 1 == 0 && sin(time * 1.7) > -0.2
            f.stamp(up ? TGSprite.wagtailUp : TGSprite.wagtail, Int(wagP.x), Int(wagP.y), scale: sc, flip: wagFace > 0)
        }
    }

    /// A footprint pressed into the snow: a shade deeper than what it is pressed into.
    @inline(__always) private func press(_ f: TGFrame, _ j: Int) {
        guard j >= 0, j < f.count else { return }
        if f.ink[j] == TG.snow1 || f.ink[j] == TG.snow0 { f.ink[j] = TG.ice0 }
    }

    /// Everything on the wing, in front of the garden.
    func drawFlying(_ f: TGFrame, time: Double, autumn: Bool) {
        let u = geo.u, s = max(0.5, sc)
        if egret == 1 || egret == 3 {
            let t = clamp(egretT / (egret == 1 ? 4.5 : 4), 0, 1)
            let p = flight(egretFrom, egretTo, t, landing: egret == 1, lift: 18)
            let gliding = egret == 1 && t > 0.75
            f.flyer(p, face: egretFace, flap: gliding ? 0.5 : time * 8, size: s * 1.3, body: TG.birdWhite, shade: TG.snow0, bill: TG.yellow, legs: true)
        }
        if crow == 1 || crow == 3 {
            let t = clamp(crowT / 4, 0, 1)
            let p = flight(crowFrom, crowTo, t, landing: crow == 1, lift: 10)
            f.flyer(p, face: crowFace, flap: crow == 1 && t > 0.8 ? 0.6 : time * 10, size: s, body: TG.bird0, shade: TG.outline, bill: TG.outline, legs: false, carry: crowCarry ? TG.persimmon : nil)
        }
        if wag == 2 || wag == 3 {
            let t = clamp(wagT / (wag == 2 ? 3 : 2.6), 0, 1)
            var p = flight(wagFrom, wagTo, t, landing: wag == 3, lift: 6)
            p.y += sin(t * 18) * 3 * u
            f.flyer(p, face: wagFace, flap: Int(time * 7) & 1 == 0 ? time * 14 : -0.6, size: s * 0.6, body: TG.birdWhite, shade: TG.bird0, bill: TG.outline, legs: false)
        }
        if warb == 2 || warb >= 3 {
            let t = clamp(warbT / (warb == 2 ? 0.7 : 2.5), 0, 1)
            let p = flight(warbFrom, warbTo, t, landing: warb != 3, lift: warb == 2 ? 6 : 12)
            f.flyer(p, face: warbFace, flap: time * 16, size: s * 0.55, body: TG.bird1, shade: TG.leaf0, bill: TG.outline, legs: false)
        }
        // The dragonflies: a jointed body, wings that blur while it darts and lie still as it hovers.
        let body = autumn ? TG.dragon : TG.streamBlue
        for fl in flies where fl.active {
            let x = Int(fl.p.x), y = Int(fl.p.y + sin(time * 3 + fl.p.x) * (fl.hover > 0 ? 1 : 0))
            let face = fl.to.x >= fl.p.x || fl.hover > 0 ? 1 : -1
            for k in 0..<max(4, Int(6 * s)) { f.plot(x - face * k, y, k == 0 ? TG.outline : body) }
            let blur = fl.hover <= 0 || Int(time * 12) & 1 == 0
            let wing: UInt8 = blur ? TG.mist : TG.water2
            f.plot(x - face, y - 1, wing); f.plot(x - face * 2, y - 1, wing); f.plot(x - face * 2, y - 2, wing)
            f.plot(x - face, y + 1, wing); f.plot(x - face * 2, y + 1, wing)
        }
    }
}
