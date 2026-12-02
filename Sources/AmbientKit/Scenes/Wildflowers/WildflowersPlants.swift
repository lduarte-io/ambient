import Foundation

// A plant's life. Every plant in the bed is one row here, from the day its seed lands: it waits in the
// soil for its moment of the year, sprouts, climbs a row of stem at a time at its own rate, sets a bud,
// opens when its species flowers, fades to a seed head, lets its seeds go on the wind, dries, stands
// through the winter, and crumbles in spring as the seeds it dropped come up. The bed holds `capPlants`
// rows and no more: when a new seed needs a row and none is free, the oldest and weakest thing in the
// bed withers to make room — the new seed is never the one that is lost.

struct WildflowersPlant {
    enum Stage: Int, Comparable {
        case seed, sprout, stem, bud, bloom, seedHead, dry
        static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }

    var live = false
    var species = 0
    /// The stem's foot, in pixels.
    var x = 0.0
    /// The far row: drawn first, in dimmer ink.
    var far = false
    var vigor = 1.0
    /// Rows of stem when full grown.
    var tall = 1
    /// The year and the phase of it at which the seed sprouts; then a few seconds more.
    var wakeYear = 0
    var wake = 0.0
    var delay = 0.0
    var sprouted = false
    var sproutYear = 0
    var flowerAt = 0.0, fadeAt = 0.0
    /// Rows of stem a second.
    var rate = 0.0
    /// Rows grown; how far the bloom has opened, faded to seed, dried; how far the dead stalk has crumbled.
    var grow = 0.0, open = 0.0, fade = 0.0, dry = 0.0, fall = 0.0
    /// Seconds before a picked bloom buds again.
    var rebud = 0.0
    var seeds = 0
    var seedTimer = 0.0
    /// The leaf rows that have fallen.
    var shed: UInt32 = 0
    /// Its own curve, the bend it takes as it dries, and the breeze's push (a spring), in pixels at the top.
    var lean = 0.0, droop = 0.0, push = 0.0, pushV = 0.0
    var hash: UInt32 = 0
    /// Sown by a click.
    var planted = false
    var born = 0.0
    /// Seconds its name still shows in the soil, and when it began to be typed there.
    var word = 0.0
    var wordAt = 0.0

    var stage: Stage {
        if !sprouted { return .seed }
        if dry >= 1 { return .dry }
        if fade >= 0.3 { return .seedHead }
        if grow < 1 { return .sprout }
        if grow < Double(tall) { return .stem }
        if open < 0.15 { return .bud }
        return .bloom
    }
}

extension Wildflowers {
    enum Sowing { case now, thisSpring, nextSpring }

    // MARK: Sowing

    /// A species drawn by this bed's favour.
    func drawSpecies() -> Int {
        var total = 0.0
        for f in favour { total += f }
        var r = rng.unit() * total
        for (i, f) in favour.enumerated() {
            r -= f
            if r <= 0 { return i }
        }
        return favour.count - 1
    }

    /// The bed as last autumn left it: a seed every little way along the soil.
    func seedBed() {
        for k in 0..<wantPlants {
            let x = 8 + (Double(k) + rng.range(0.1, 0.9)) / Double(wantPlants) * max(1, W - 16)
            sow(drawSpecies(), x: x, vigor: rng.range(0.6, 1.25), when: .thisSpring, planted: false)
        }
    }

    /// A new year: where a stretch of soil holds too few seeds, more blow in from beyond the bed, so
    /// no part of it comes up bare.
    func topUpBed() {
        let stretches = max(1, wantPlants / 3)
        let wide = max(1, W - 16) / Double(stretches)
        for s in 0..<stretches {
            let from = 8 + Double(s) * wide
            var waiting = 0
            for p in plants where p.live && !p.sprouted && p.x >= from && p.x < from + wide { waiting += 1 }
            while waiting < 2, freeSlot() != nil {
                waiting += 1
                sow(drawSpecies(), x: from + rng.range(0, wide), vigor: rng.range(0.6, 1.25), when: .thisSpring, planted: false)
            }
        }
    }

    func freeSlot() -> Int? {
        for i in 0..<capPlants where !plants[i].live { return i }
        return nil
    }

    /// A seed goes into the soil at `x`. It always gets a row (see `makeRoom`).
    @discardableResult
    func sow(_ s: Int, x: Double, vigor: Double, when: Sowing, planted: Bool) -> Int {
        let i = freeSlot() ?? makeRoom()
        let sp = Wildflowers.species[s]
        var p = Plant()
        p.live = true
        p.species = s
        p.x = clamp(x, 5, max(5, W - 6))
        p.vigor = vigor
        p.hash = UInt32(truncatingIfNeeded: rng.next())
        p.far = (p.hash >> 7) % 3 == 0
        let span = sp.height.upperBound - sp.height.lowerBound
        let rowsTall = sp.height.lowerBound + span * clamp((vigor - 0.6) / 0.65, 0, 1)
        p.tall = clamp(Int((rowsTall * unit).rounded()), 1, 48)
        let own = sp.sprout + rng.range(-0.008, 0.03)
        p.flowerAt = sp.flower + rng.range(-0.012, 0.02)
        p.fadeAt = sp.fade + rng.range(-0.015, 0.02)
        var quick = false
        switch when {
        case .now where year < 0.54:
            // A seed set down in the growing season comes up in a few seconds, and grows fast.
            p.wakeYear = yearIndex
            p.wake = year
            p.delay = rng.range(2.5, 5)
            p.flowerAt = max(p.flowerAt, year + 0.05)
            p.fadeAt = max(p.fadeAt, p.flowerAt + 0.05)
            quick = true
        case .thisSpring:
            p.wakeYear = yearIndex
            p.wake = max(0.004, own)
        default:
            p.wakeYear = yearIndex + 1
            p.wake = max(0.004, own)
        }
        let leisure = clamp((p.flowerAt - p.wake - 0.03) * Wildflowers.yearSeconds, 45, 400)
        p.rate = Double(p.tall) / (quick ? 55 : leisure)
        p.lean = rng.range(-5, 5) * u
        p.droop = (rng.chance(0.5) ? 1 : -1) * rng.range(4, 14) * u
        p.seeds = rng.int(1, 3)
        p.seedTimer = rng.range(1, 10)
        p.planted = planted
        p.born = clock
        if planted, !fastForward {
            p.word = 12
            p.wordAt = clock
        }
        plants[i] = p
        return i
    }

    /// No row is free: the oldest, weakest thing in the bed withers to make room for the new seed.
    /// Seeds the wind brought go first; then — while plenty still stand — the oldest dry stalks and the
    /// oldest, weakest grown plants; after that an earlier planted seed, then a young sprout, and the
    /// last stalks and grown plants last of all, so a storm of seeds never clears the bed.
    func makeRoom() -> Int {
        var grown = 0, stalks = 0
        for p in plants where p.live && p.sprouted {
            if p.dry >= 1 || p.fall > 0 { stalks += 1 } else if p.grow >= Double(p.tall) * 0.5 { grown += 1 }
        }
        var best = 0
        var worst = -Double.infinity
        for i in 0..<capPlants {
            let p = plants[i]
            let age = clock - p.born
            let score: Double
            if !p.sprouted {
                score = (p.planted ? 1000 : 3000) + age
            } else if p.dry >= 1 || p.fall > 0 {
                score = (stalks > wantPlants / 2 ? 2500 : 300) + age / 10 + p.fall * 100
            } else if p.grow >= Double(p.tall) * 0.5 {
                score = (grown > wantPlants / 2 ? 2000 : 0) + age / 10 + (1.3 - p.vigor) * 40
            } else {
                score = 500 + age
            }
            if score > worst {
                worst = score
                best = i
            }
        }
        wither(best)
        return best
    }

    /// A plant gives up its row: what it carried falls.
    func wither(_ i: Int) {
        let p = plants[i]
        guard p.live else { return }
        if p.sprouted, p.dry < 1, !fastForward {
            witheredCount += 1
            scatterBloom(i, speed: 14)
        }
        plants[i].live = false
    }

    // MARK: A step of every plant's life

    func stepPlants(_ dt: Double) {
        let y = year
        for i in 0..<capPlants where plants[i].live {
            var p = plants[i]
            let sp = Wildflowers.species[p.species]
            if p.word > 0 { p.word -= dt }
            if !p.sprouted {
                if yearIndex > p.wakeYear || (yearIndex == p.wakeYear && y >= p.wake) {
                    if y >= 0.56 {
                        // Too late in the year: it lies in the soil till spring.
                        p.wakeYear = yearIndex + 1
                        p.wake = sp.sprout + Double(p.hash & 0xFF) / 255 * 0.03
                    } else if snowCover < 0.3 {
                        p.delay -= dt
                        if p.delay <= 0 {
                            p.sprouted = true
                            p.sproutYear = yearIndex
                            if !fastForward, p.word <= 0 {
                                p.word = 8
                                p.wordAt = clock
                            }
                        }
                    }
                }
                plants[i] = p
                continue
            }
            // Last year's stalk crumbles as spring comes.
            if yearIndex > p.sproutYear {
                if y >= 0.012 + Double((p.hash >> 8) & 0xFF) / 255 * 0.07 {
                    p.fall += dt / 28
                    if p.fall >= 1 { p.live = false }
                }
                plants[i] = p
                continue
            }
            let full = Double(p.tall)
            if p.grow < full {
                if y < 0.6 {
                    p.grow = min(full, p.grow + p.rate * dt)
                } else {
                    // Caught by autumn half grown: this is as tall as it gets.
                    p.tall = max(1, Int(p.grow.rounded(.up)))
                    p.grow = Double(p.tall)
                }
            } else if p.rebud > 0 {
                p.rebud -= dt
            } else if y >= p.flowerAt, y < p.fadeAt, p.open < 1 {
                if p.open == 0 { p.fadeAt = max(p.fadeAt, min(0.66, y + 0.04)) }
                p.open = min(1, p.open + dt / 20)
            }
            if y >= p.fadeAt || y >= 0.67 {
                p.fade = min(1, p.fade + dt / 50)
            }
            if p.fade > 0.55, p.seeds > 0 {
                p.seedTimer -= dt
                if p.seedTimer <= 0 {
                    p.seedTimer = rng.range(4, 14)
                    p.seeds -= 1
                    plants[i] = p
                    letSeedGo(from: i)
                    p = plants[i]
                }
            }
            let dryFrom = 0.585 + Double((p.hash >> 16) & 0xFF) / 255 * 0.07
            if y >= dryFrom || (p.fade >= 1 && sp.fade < 0.3) {
                p.dry = min(1, p.dry + dt / 90)
                shedLeaves(i, &p)
            }
            plants[i] = p
        }
    }

    /// A seed leaves the head: it drifts on the wind and sows itself where it lands.
    func letSeedGo(from i: Int) {
        let p = plants[i]
        // Nearly always its parent's kind; now and then a stranger's.
        let s = rng.chance(0.93) ? p.species : drawSpecies()
        let vigor = clamp(p.vigor + rng.range(-0.2, 0.2), 0.6, 1.25)
        if fastForward {
            sowNatural(s, x: p.x + rng.range(-70, 70) * u, vigor: vigor)
            return
        }
        let top = headPoint(p)
        spawnMote(kind: .seed, x: top.x, y: top.y, glyph: rng.chance(0.5) ? 39 : 46, ink: .seedStraw,
                  species: s, vigor: vigor)
    }

    /// A drifting seed has landed. It lies there for next spring unless the bed already holds its fill.
    func sowNatural(_ s: Int, x: Double, vigor: Double) {
        guard x > 2, x < W - 2 else { return }
        var waiting = 0, sameKind = 0
        for p in plants where p.live && !p.sprouted {
            waiting += 1
            if p.species == s { sameKind += 1 }
        }
        guard waiting < wantPlants, sameKind < max(2, wantPlants / 4), freeSlot() != nil else { return }
        sow(s, x: x, vigor: vigor, when: .nextSpring, planted: false)
    }

    func shedLeaves(_ i: Int, _ p: inout Plant) {
        let sp = Wildflowers.species[p.species]
        guard sp.leafEvery < 50 else { return }
        for k in 0..<min(32, p.tall) where leafSide(p, sp, k) != 0 && p.shed & (UInt32(1) << UInt32(k)) == 0 {
            let hold = 0.12 + Double(wildflowersHash(Int(p.hash), k) & 0xFF) / 255 * 0.7
            guard p.dry > hold else { continue }
            p.shed |= UInt32(1) << UInt32(k)
            guard !fastForward else { continue }
            let side = leafSide(p, sp, k)
            let c = cellPoint(p, k)
            spawnMote(kind: .leaf, x: c.x + Double(side * Wildflowers.cw), y: c.y, glyph: side < 0 ? sp.leafL : sp.leafR,
                      ink: rng.chance(0.5) ? .leafYellow : .leafBrown, species: p.species, vigor: 1)
        }
    }

    // MARK: A plant's shape

    /// Which side of the stem carries a leaf at row `k`: -1 left, +1 right, 0 none.
    @inline(__always)
    func leafSide(_ p: Plant, _ sp: WildflowersSpecies, _ k: Int) -> Int {
        guard sp.leafEvery < 50, k >= 1 || p.tall <= 3 else { return 0 }
        let f = Double(k) / Double(max(1, p.tall))
        guard f >= sp.leafSpan.lowerBound, f <= sp.leafSpan.upperBound else { return 0 }
        let n = k + Int(p.hash & 3)
        guard n % sp.leafEvery == 0 else { return 0 }
        return (n / sp.leafEvery + Int((p.hash >> 2) & 1)) & 1 == 0 ? -1 : 1
    }

    /// Fork `j` of a plant: the row it leaves the stem at, the side it takes, and its length in cells.
    @inline(__always)
    func fork(_ p: Plant, _ sp: WildflowersSpecies, _ j: Int) -> (row: Int, side: Int, len: Int) {
        let h = wildflowersHash(Int(p.hash), 77 + j)
        if sp.habit == .grass {
            // A tuft: a blade to each side from the foot.
            return (0, j & 1 == 0 ? -1 : 1, max(1, Int(Double(p.tall) * (0.35 + Double(h & 0xFF) / 255 * 0.35))))
        }
        let at = j == 0 ? 0.55 : j == 1 ? 0.36 : 0.72
        let row = clamp(Int(Double(p.tall) * at), 1, max(1, p.tall - 2))
        return (row, (Int(h >> 8) + j) & 1 == 0 ? -1 : 1, 1 + Int(h & 1))
    }

    /// How far the stem stands off its foot at row `k`, in pixels, in wind `w`: its own curve, the wind,
    /// the breeze's push and the bend of a drying stalk, all growing toward the top.
    @inline(__always)
    func lean(_ p: Plant, _ k: Int, wind w: Double) -> Double {
        let f = Double(k + 1) / max(Double(p.tall), 8 * unit)
        return w * f * f.squareRoot() + (p.lean + p.push + p.droop * p.dry) * f * f
    }

    /// The top-left pixel of the stem's cell at row `k` (0 = the row on the soil), as the wind has it now.
    func cellPoint(_ p: Plant, _ k: Int) -> Vec2 {
        Vec2(p.x - 2 + lean(p, k, wind: wind(p.x)).rounded(), groundY - Double((k + 1) * Wildflowers.ch))
    }

    /// The middle of the bloom, in pixels.
    func headPoint(_ p: Plant) -> Vec2 {
        let sp = Wildflowers.species[p.species]
        let c = cellPoint(p, p.tall + sp.crown / 2)
        return Vec2(c.x + 2, c.y + 4)
    }

    // MARK: Clicks

    /// The open bloom under a point, if there is one.
    func bloomUnder(_ at: Vec2) -> Int? {
        var best: Int?
        var nearest = Double.infinity
        for i in 0..<capPlants where plants[i].live && plants[i].stage == .bloom && plants[i].open >= 0.7 {
            let sp = Wildflowers.species[plants[i].species]
            let d = headPoint(plants[i]).distance(to: at)
            if d < Double(sp.crown * 4 + 8), d < nearest {
                nearest = d
                best = i
            }
        }
        return best
    }

    /// A bloom is picked: its petals scatter, the stem springs, and it sets a new bud.
    func pick(_ i: Int) {
        pickedCount += 1
        scatterBloom(i, speed: 46)
        plants[i].open = 0
        plants[i].rebud = 5
        plants[i].pushV += (rng.chance(0.5) ? 1 : -1) * 60 * u
    }

    /// Every character of a plant's bloom comes away as a petal.
    func scatterBloom(_ i: Int, speed: Double) {
        let p = plants[i]
        guard p.sprouted, p.grow >= Double(p.tall), p.open > 0.12 else { return }
        let sp = Wildflowers.species[p.species]
        for cell in sp.cells where cell.at <= p.open {
            let c = cellPoint(p, p.tall + cell.up)
            let ink: Ink = p.fade >= 0.3 ? .seedTan : cell.ink
            spawnMote(kind: .petal, x: c.x + Double(cell.dx * Wildflowers.cw), y: c.y, glyph: cell.glyph, ink: ink,
                      species: p.species, vigor: 1, kick: speed)
        }
    }

    /// A click on open ground: a seed falls from there, settles into the soil, and grows in its season.
    func plantSeed(at p: Vec2) {
        sownCount += 1
        let s = drawSpecies()
        spawnMote(kind: .sown, x: p.x - 2, y: min(p.y - 4, groundY - 9), glyph: 111, ink: .seedStraw,
                  species: s, vigor: rng.range(0.75, 1.2))
    }
}
