import Foundation
import Testing
@testable import AmbientKit

/// A garden's frame as the Director would show it: drawn, then ordered-dithered to 0 / 255.
private func rendered(_ g: LifeGarden, _ canvas: Canvas, _ frame: UnsafeMutableBufferPointer<UInt8>) {
    canvas.clear()
    g.draw(into: canvas)
    canvas.dither(into: frame)
}

/// The live cells of a field, as (x, y) pairs in a set.
private func cells(_ f: LifeField) -> Set<[Int]> {
    var s = Set<[Int]>()
    for i in 0..<f.count where f.alive[i] == 1 { s.insert([i % f.cols, i / f.cols]) }
    return s
}

private func field(_ p: LifePattern, at x: Int, _ y: Int, cols: Int = 40, rows: Int = 40) -> LifeField {
    let f = LifeField(cols: cols, rows: rows)
    for py in 0..<p.height { for px in 0..<p.width where p.at(px, py) { f.sow(f.index(x + px, y + py)) } }
    return f
}

private func shifted(_ s: Set<[Int]>, _ dx: Int, _ dy: Int) -> Set<[Int]> { Set(s.map { [$0[0] + dx, $0[1] + dy] }) }

@Suite struct LifeRuleTests {
    @Test func aBlinkerBlinks() {
        let f = field(LifeLibrary.blinker, at: 4, 5, cols: 12, rows: 12)
        let flat = cells(f)
        f.step()
        #expect(cells(f) == [[5, 4], [5, 5], [5, 6]])
        f.step()
        #expect(cells(f) == flat)
        #expect(f.population == 3)
    }

    @Test func aBlockStaysPut() {
        let f = field(LifeLibrary.block, at: 3, 3, cols: 10, rows: 10)
        let start = cells(f)
        for _ in 0..<10 {
            f.step()
            #expect(cells(f) == start)
        }
        #expect(f.births == 0 && f.deaths == 0)
    }

    @Test func aGliderGlides() {
        let f = field(LifeLibrary.glider, at: 2, 2, cols: 20, rows: 20)
        let start = cells(f)
        for _ in 0..<4 { f.step() }
        #expect(cells(f) == shifted(start, 1, 1))
        // And across the torus's seam it comes back whole.
        for _ in 0..<(4 * 19) { f.step() }
        #expect(cells(f) == start)
    }

    /// B3/S23 on a random soup, against a plain reference written out here.
    @Test func theRuleIsB3S23() {
        let cols = 37, rows = 23
        let f = LifeField(cols: cols, rows: rows)
        var ref = [UInt8](repeating: 0, count: cols * rows)
        var r = SplitMix64(seed: 11)
        for i in 0..<ref.count where r.chance(0.35) {
            ref[i] = 1
            f.sow(i)
        }
        for _ in 0..<16 {
            var next = ref
            for y in 0..<rows {
                for x in 0..<cols {
                    var n = 0
                    for dy in -1...1 {
                        for dx in -1...1 where dx != 0 || dy != 0 {
                            n += Int(ref[((y + dy + rows) % rows) * cols + (x + dx + cols) % cols])
                        }
                    }
                    let alive = ref[y * cols + x] == 1
                    next[y * cols + x] = (n == 3 || (alive && n == 2)) ? 1 : 0
                }
            }
            ref = next
            f.step()
            #expect(Array(f.alive) == ref)
            #expect(f.population == ref.reduce(0) { $0 + Int($1) })
        }
    }

    /// Every pattern the garden plants is what it is called: stones are still, oscillators come back
    /// after their period, ships and gliders travel, the gun fires down the lane `gunLane` names.
    @Test func theSeedCatalogueIsTrue() {
        for p in LifeLibrary.stones {
            let f = field(p, at: 5, 5, cols: 16, rows: 16)
            let start = cells(f)
            f.step()
            #expect(cells(f) == start)
        }
        for (p, period) in LifeLibrary.oscillators {
            let f = field(p, at: 8, 8, cols: 36, rows: 36)
            let start = cells(f)
            f.step()
            #expect(cells(f) != start)
            for _ in 1..<period { f.step() }
            #expect(cells(f) == start)
        }
        // A lightweight ship as drawn heads west, two cells every four generations.
        let ship = field(LifeLibrary.lightweightShip, at: 20, 10, cols: 40, rows: 24)
        let s0 = cells(ship)
        for _ in 0..<4 { ship.step() }
        #expect(cells(ship) == shifted(s0, -2, 0))
        for dx in [-1, 1] {
            for dy in [-1, 1] {
                let f = field(LifeLibrary.glider(dx: dx, dy: dy), at: 10, 10, cols: 30, rows: 30)
                let g0 = cells(f)
                for _ in 0..<4 { f.step() }
                #expect(cells(f) == shifted(g0, dx, dy))
            }
        }
        // The pufferfish heads north at half the speed of light, and what it leaves behind is still.
        let fish = field(LifeLibrary.pufferfish, at: 20, 70, cols: 56, rows: 100)
        for _ in 0..<80 { fish.step() }
        let top = cells(fish).map { $0[1] }.min() ?? 0
        #expect(top == 70 - 40)
        let trail = cells(fish).filter { $0[1] > top + 16 }
        #expect(trail.count >= 16)
        for _ in 0..<4 { fish.step() }
        #expect(cells(fish).filter { $0[1] > top + 16 } == trail)
        for k in 0..<8 {
            let gun = LifeLibrary.gun.oriented(k)
            let f = field(gun, at: 40, 40, cols: 120, rows: 120)
            for _ in 0..<64 { f.step() }
            let lane = LifeLibrary.gunLane(oriented: k)
            // The cells clear of the gun are its gliders, and they lie on the lane (the newest just behind
            // its mark, the one before well past it).
            var out: [[Int]] = []
            for c in cells(f) where c[0] < 39 || c[1] < 39 || c[0] > 40 + gun.width || c[1] > 40 + gun.height { out.append(c) }
            #expect(out.count >= 5, "orientation \(k) fired nothing")
            #expect(out.contains { ($0[0] - 40 - lane.x) * lane.dx + ($0[1] - 40 - lane.y) * lane.dy >= 10 }, "orientation \(k): nothing far down the lane")
            for c in out {
                let rx = c[0] - (40 + lane.x), ry = c[1] - (40 + lane.y)
                #expect(abs(rx * lane.dy - ry * lane.dx) <= 2, "orientation \(k): a glider cell off the lane")
                #expect(rx * lane.dx + ry * lane.dy >= -6, "orientation \(k): a glider behind the lane's mark")
            }
        }
    }
}

@Suite struct LifeGardenTests {
    let size = PixelSize(width: 576, height: 373)

    @Test func itIsRegisteredAndOneBit() {
        #expect(SceneRegistry.type(named: "life") == LifeGarden.self)
        #expect(LifeGarden.isColor == false)
        let d = Director(size: PixelSize(width: 240, height: 156), config: AmbientConfig(), seed: 7, start: "life", stay: true)
        #expect(d.currentName == "life")
        var pointer = WanderPointer(size: d.size, seed: 7)
        for _ in 0..<(12 * 15) {
            pointer.drive(d, dt: 1.0 / 12)
            d.step(dt: 1.0 / 12)
        }
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
        #expect(d.frame32.contains(0xFFFF_FFFF))
    }

    /// The garden paints hard black and white itself, the water's ripples aside.
    @Test func cellsAndHedgesAreHardPixels() {
        let g = LifeGarden(size: size, seed: 2)
        for _ in 0..<(12 * 10) { g.update(dt: 1.0 / 12) }
        let canvas = Canvas(size: size)
        canvas.clear()
        g.draw(into: canvas)
        let soft = canvas.pixels.filter { $0 != 0 && $0 != 1 }.count
        #expect(soft <= g.ripples.count * 400)
        #expect(canvas.pixels.contains(1))
    }

    @Test func theSameSeedAndHandGrowTheSameGarden() {
        let a = LifeGarden(size: size, seed: 42), b = LifeGarden(size: size, seed: 42), other = LifeGarden(size: size, seed: 43)
        let canvas = Canvas(size: size)
        let fa = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        let fb = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { fa.deallocate(); fb.deallocate() }
        for step in 0..<(12 * 40) {
            for g in [a, b, other] { g.update(dt: 1.0 / 12) }
            if step == 60 {
                // The hand is part of the determinism: the same flight and clicks, the same garden.
                for g in [a, b] {
                    g.pointerMoved(x: 100, y: 120)
                    g.pointerMoved(x: 160, y: 150)
                    g.pointerClicked(x: 200, y: 160)
                    g.pointerClicked(x: 420, y: 90)
                }
            }
            guard step % 96 == 95 else { continue }
            rendered(a, canvas, fa)
            rendered(b, canvas, fb)
            #expect(Array(fa) == Array(fb))
        }
        #expect(a.population == b.population)
        rendered(other, canvas, fb)
        #expect(Array(fa) != Array(fb))
    }

    /// Rail 8: sampled every 5 s for 20 minutes, no pixel is lit in most samples.
    @Test func nothingBrightStaysStill() {
        let size = PixelSize(width: 288, height: 187)
        let g = LifeGarden(size: size, seed: 3)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<10 { g.update(dt: 0.5) }
            rendered(g, canvas, frame)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("life nothingBrightStaysStill: worst pixel lit in \(Int(worst * 100))% of samples; \(g.reseeds) new gardens")
        if SoakLength.provesBars {
            #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples")
            #expect(g.reseeds >= 1)
        }
    }

    /// Growth stays in its bed: what spills onto a path is trimmed at the edge, unseen.
    @Test func growthIsKeptInItsBeds() {
        let g = LifeGarden(size: size, seed: 8)
        g.clearGarden()
        g.nextCrosser = Int.max
        // A thicket of random growth filling one bed to its edges.
        let bed = g.layout.beds.max { $0.cells < $1.cells }!
        var r = SplitMix64(seed: 5)
        for y in bed.y..<(bed.y + bed.h) {
            for x in bed.x..<(bed.x + bed.w) where r.chance(0.4) && g.layout.isBed(y * g.cols + x) { g.field.sow(y * g.cols + x) }
        }
        for _ in 0..<60 {
            g.generation()
            for i in 0..<g.field.count where g.field.alive[i] == 1 && !g.layout.isBed(i) {
                // Anything alive off the beds is small and free: a traveller, never the bed's growth.
                let x = i % g.cols, y = i / g.cols
                var near = 0
                for dy in -2...2 { for dx in -2...2 { near += Int(g.field.alive[g.field.index(x + dx, y + dy)]) } }
                #expect(near <= LifeGarden.travellerMax)
            }
        }
        #expect(g.trimmed > 0)
    }

    /// Whatever settles in the pond sinks, with a ring; whatever settles on a path is raked away.
    @Test func stillThingsOffTheBedsAreClearedAway() {
        let g = LifeGarden(size: size, seed: 9)
        g.clearGarden()
        g.tendingBeds = false
        g.nextCrosser = Int.max
        let pond = g.layout.pond
        g.plantLive(LifeLibrary.block, x: Int(pond.cx) - 1, y: Int(pond.cy) - 1, clearing: 0)
        // On the path along the seam (it covers the two columns either side of it).
        g.plantLive(LifeLibrary.beehive.turned, x: g.layout.colPaths[0] - 1, y: g.rows / 3, clearing: 0)
        #expect(g.population == 10)
        var gens = 0
        while g.population > 0, gens < 40 {
            g.generation()
            gens += 1
        }
        #expect(g.population == 0, "still things outlived the gardener")
        #expect(gens <= 20)
        #expect(g.raked >= 2)
        #expect(!g.ripples.isEmpty)
    }

    /// A pufferfish set on the pond crosses it whole (it is far bigger than a traveller, yet never raked
    /// on the way), its stepping stones sink behind it with rings, and it is gone at the far bank.
    @Test func aPufferfishCrossesThePond() {
        var seed: UInt64 = 1
        var g = LifeGarden(size: size, seed: seed)
        while 2 * g.layout.pond.ry < 22 && 2 * g.layout.pond.rx < 30 {
            seed += 1
            g = LifeGarden(size: size, seed: seed)
        }
        g.clearGarden()
        g.tendingBeds = false
        g.nextCrosser = Int.max
        #expect(g.launchPuffer())
        var gens = 0, sunk = 0
        while g.puffer != nil, gens < 200 {
            let raked = g.raked
            g.generation()
            gens += 1
            sunk += g.raked - raked
            if g.puffer != nil, let e = g.pufferEngine() {
                // The fish itself is there, whole.
                var near = 0
                for dy in -8...8 { for dx in -8...8 { near += Int(g.field.alive[g.field.index(Int(e.x) + dx, Int(e.y) + dy)]) } }
                #expect(near >= 25, "the pufferfish was broken up at generation \(gens)")
            }
        }
        #expect(g.puffer == nil, "the pufferfish never reached the far bank")
        #expect(gens >= 20)
        #expect(sunk >= 2, "no stepping stone sank")
        #expect(!g.ripples.isEmpty)
        // Within twenty generations (before the bare garden is re-seeded) nothing of it is left.
        let reseeds = g.reseeds
        for _ in 0..<20 { g.generation() }
        #expect(g.reseeds == reseeds)
        #expect(g.population == 0, "something of the crossing outlived the gardener")
    }

    @Test func aClickPlantsCellsWhereItLands() {
        let g = LifeGarden(size: size, seed: 5)
        g.clearGarden()
        g.tending = false
        func pixel(_ x: Int, _ y: Int) -> (Double, Double) {
            (Double(g.originX) + (Double(x) + 0.5) * Double(g.cell), Double(g.originY) + (Double(y) + 0.5) * Double(g.cell))
        }
        // From rest, in a bed: an R-pentomino around the spot.
        let bed = g.layout.beds.max { $0.cells < $1.cells }!
        var cx = bed.x + bed.w / 2, cy = bed.y + bed.h / 2
        while !g.layout.isBed(cy * g.cols + cx) { cx += 1 }
        let p = pixel(cx, cy)
        g.pointerClicked(x: p.0, y: p.1)
        #expect(g.population == 5)
        for i in 0..<g.field.count where g.field.alive[i] == 1 {
            #expect(abs(i % g.cols - cx) <= 2 && abs(i / g.cols - cy) <= 2)
        }
        // On the water: a glider, and a ring where it touched.
        g.clearGarden()
        let w = pixel(Int(g.layout.pond.cx), Int(g.layout.pond.cy))
        g.pointerClicked(x: w.0, y: w.1)
        #expect(g.population == 5)
        #expect(!g.ripples.isEmpty)
        // Thrown: a glider that flies on the way the pointer was going.
        g.clearGarden()
        g.pointerLeft()
        g.pointerMoved(x: p.0 - 60, y: p.1 + 40)
        g.pointerMoved(x: p.0 - 30, y: p.1 + 20)
        g.pointerClicked(x: p.0, y: p.1)
        #expect(g.population == 5)
        func centre() -> (Double, Double) {
            var sx = 0, sy = 0
            for i in 0..<g.field.count where g.field.alive[i] == 1 { sx += i % g.cols; sy += i / g.cols }
            return (Double(sx) / 5, Double(sy) / 5)
        }
        let before = centre()
        for _ in 0..<8 { g.generation() }
        let after = centre()
        #expect(after.0 - before.0 > 1.5 && after.1 - before.1 < -1.5)
    }

    @Test func theButterflyFliesWithThePointerSowsTheBedsAndLeaves() {
        let g = LifeGarden(size: size, seed: 6)
        g.clearGarden()
        g.tending = false
        let canvas = Canvas(size: size)
        // Across a bed's middle, left to right, in small steps.
        let bed = g.layout.beds.max { $0.cells < $1.cells }!
        let y = Double(g.originY) + (Double(bed.y) + Double(bed.h) / 2) * Double(g.cell)
        let x0 = Double(g.originX) + Double(bed.x + 1) * Double(g.cell), x1 = Double(g.originX) + Double(bed.x + bed.w - 1) * Double(g.cell)
        var x = x0
        while x < x1 {
            g.pointerMoved(x: x, y: y)
            g.update(dt: 1.0 / 12)
            x += 4
        }
        #expect(g.flight == .near)
        #expect(g.butterfly.distance(to: Vec2(x1, y)) < 20)
        #expect(g.population > 5, "the flight sowed nothing")
        for i in 0..<g.field.count where g.field.alive[i] == 1 { #expect(g.layout.isBed(i)) }
        canvas.clear()
        g.draw(into: canvas)
        var lit = 0
        for yy in Int(y) - 6...Int(y) + 6 { for xx in Int(g.butterfly.x) - 7...Int(g.butterfly.x) + 7 where canvas.value(xx, yy) == 1 { lit += 1 } }
        #expect(lit >= 20, "no butterfly at the pointer")
        g.pointerLeft()
        for _ in 0..<(12 * 4) { g.update(dt: 1.0 / 12) }
        #expect(g.flight == .away)
    }

    /// A garden that has stopped going anywhere is replaced: a new one dissolves in, cell by cell, with
    /// the generations held until it has.
    @Test func aStagnantGardenIsReseededWithADissolve() {
        let g = LifeGarden(size: size, seed: 4)
        g.clearGarden()
        g.tendingBeds = false
        g.nextCrosser = Int.max
        for i in g.limit.indices { g.limit[i] = .max }
        for b in g.layout.beds {
            g.plantLive(LifeLibrary.block, x: b.x + 2, y: b.y + 2, clearing: 0)
            g.plantLive(LifeLibrary.blinker, x: b.x + 6, y: b.y + 3, clearing: 0)
        }
        let before = g.reseeds, plan = g.plan
        var gens = 0
        while g.reseeds == before, gens < 400 {
            g.generation()
            gens += 1
        }
        #expect(g.reseeds == before + 1)
        #expect(gens >= LifeGarden.quietLimit - 2 && gens <= LifeGarden.quietLimit + 2)
        #expect(g.plan != plan)
        #expect(g.hold > 0)
        let pending = (0..<g.field.count).filter { g.delay[$0] > 0 }.map { g.delay[$0] }
        #expect(pending.count > 100)
        #expect((pending.max() ?? 0) - (pending.min() ?? 0) > 1.5, "the change lands all at once")
    }

    /// A garden that runs wild is replaced at once.
    @Test func aGardenRunningWildIsReseeded() {
        let g = LifeGarden(size: size, seed: 12)
        var r = SplitMix64(seed: 1)
        for i in 0..<g.field.count where r.chance(0.5) { g.field.sow(i) }
        let before = g.reseeds
        g.generation()
        #expect(g.reseeds == before + 1)
        #expect(g.hold > 0)
    }

    /// Left alone for half an hour it keeps changing: seasons turn, beds are cleared and sown, crossers
    /// are sent across the pond.
    @Test func halfAnHourKeepsChanging() {
        let g = LifeGarden(size: PixelSize(width: 288, height: 187), seed: 21)
        var plans = Set<Int>()
        for _ in 0..<SoakLength.count(1200) {
            g.update(dt: 1.5)
            plans.insert(g.plan.rawValue)
        }
        if SoakLength.provesBars {
            #expect(g.reseeds >= 2)
            #expect(plans.count >= 2)
            #expect(g.sown > 5 && g.cleared > 2 && g.crossersSent > 5)
        }
        #expect(g.population > 0)
    }

    /// Two simulated hours, left alone: it never stagnates into still lifes for long (no stretch of more
    /// than 40 running generations with three births or fewer), never empties (never under a dozen cells
    /// for more than 30 s), the seasons keep turning, and the tenth minute differs from the first.
    @Test(arguments: SoakLength.some([UInt64(1), 2, 3]))
    func twoHoursNeitherStagnatesNorEmpties(seed: UInt64) {
        let size = PixelSize(width: 576, height: 373)
        let g = LifeGarden(size: size, seed: seed)
        let canvas = Canvas(size: size)
        let first = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        let tenth = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { first.deallocate(); tenth.deallocate() }
        first.initialize(repeating: 0); tenth.initialize(repeating: 0) // a short debug run may not reach minute ten
        var lastGen = g.field.generation, quiet = 0, worstQuiet = 0, thin = 0, worstThin = 0
        for step in 1...SoakLength.count(2 * 3600 * 4) {
            g.update(dt: 0.25)
            if g.field.generation != lastGen {
                lastGen = g.field.generation
                if g.hold <= 0 {
                    quiet = g.field.births <= 3 ? quiet + 1 : 0
                    worstQuiet = max(worstQuiet, quiet)
                }
            }
            if step % 4 == 0 {
                thin = g.population < 12 ? thin + 1 : 0
                worstThin = max(worstThin, thin)
            }
            if step == 60 * 4 { rendered(g, canvas, first) }
            if step == 600 * 4 { rendered(g, canvas, tenth) }
        }
        var lit = 0, changed = 0
        for i in 0..<size.count where first[i] == 255 || tenth[i] == 255 {
            lit += 1
            if first[i] != tenth[i] { changed += 1 }
        }
        print("life twoHours seed \(seed): \(g.reseeds) gardens, worst quiet stretch \(worstQuiet) generations, worst thin stretch \(worstThin) s, minute 10 vs 1: \(changed * 100 / max(1, lit))% of lit pixels changed")
        guard SoakLength.provesBars else { return }
        #expect(worstQuiet <= 40)
        #expect(worstThin <= 30)
        #expect(g.reseeds >= 8)
        #expect(changed * 2 > lit, "the tenth minute looks like the first")
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319), PixelSize(width: 600, height: 400)])
    func everySizeIsAGarden(size: PixelSize) {
        let g = LifeGarden(size: size, seed: 7)
        #expect(g.layout.beds.count >= 6)
        let pond = g.layout.pond
        #expect(pond.cx - pond.rx > 0 && pond.cx + pond.rx < Double(g.cols) && pond.cy - pond.ry > 0 && pond.cy + pond.ry < Double(g.rows))
        g.pointerMoved(x: 10, y: 10)
        g.pointerClicked(x: Double(size.width) / 2, y: Double(size.height) / 2)
        for _ in 0..<(12 * 30) { g.update(dt: 1.0 / 12) }
        let canvas = Canvas(size: size)
        canvas.clear()
        g.draw(into: canvas)
        #expect(canvas.pixels.contains(1))
        #expect(g.population > 0)
    }

    /// Readability: a living cell, however old, is drawn with at least two pixels wherever the cell is
    /// four pixels across or more (the Pro's 576 × 373 and up), so it never reads as the one-pixel speck
    /// of pollen a dead cell leaves (the oldest growth used to thin to one pixel). The smallest cells keep
    /// their last speck: a ring held instead lit the same pixels too long (burn-in).
    @Test(arguments: [4, 5, 6])
    func aLivingCellIsNeverASinglePixel(inner: Int) {
        let glyphs = CellGlyphs(inner: inner)
        for age in 0..<CellGlyphs.ages {
            #expect(glyphs.mask(age: age, step: CellGlyphs.steps).nonzeroBitCount >= 2, "inner \(inner), age \(age)")
        }
    }

    @Test func nonsenseFromThePointerIsHarmless() {
        let g = LifeGarden(size: size, seed: 1)
        for v in [Double.nan, .infinity, -.infinity, -1e12, 1e12] {
            g.pointerMoved(x: v, y: v)
            g.pointerClicked(x: v, y: -v)
            g.update(dt: 1.0 / 12)
        }
        g.pointerLeft()
        g.pointerLeft()
        let canvas = Canvas(size: size)
        g.draw(into: canvas)
        #expect(g.butterfly.isFinite)
    }
}

/// The hand: every click plants something that visibly lives, however many come (VX-1035 S2).
@Suite struct LifeClickTests {
    let size = PixelSize(width: 576, height: 373)

    private func pixel(_ g: LifeGarden, _ x: Int, _ y: Int) -> (Double, Double) {
        (Double(g.originX) + (Double(x) + 0.5) * Double(g.cell), Double(g.originY) + (Double(y) + 0.5) * Double(g.cell))
    }

    /// A pond already full of rings still rings where the newest click lands: the most-spent ring
    /// makes room (it used to be the new ring that was dropped).
    @Test func aFullPondMakesRoomForTheNewestRing() {
        let g = LifeGarden(size: size, seed: 5)
        g.clearGarden()
        g.tending = false
        let pond = g.layout.pond
        let c = pixel(g, Int(pond.cx), Int(pond.cy))
        for _ in 0..<(LifeGarden.maxRipples + 12) {
            g.pointerClicked(x: c.0, y: c.1)
            g.update(dt: 1.0 / 60)
        }
        #expect(g.ripples.count == LifeGarden.maxRipples)
        let d = pixel(g, Int(pond.cx) + 2, Int(pond.cy))
        g.pointerClicked(x: d.0, y: d.1)
        #expect(g.ripples.count == LifeGarden.maxRipples)
        #expect(g.ripples.contains { abs($0.x - d.0) < 0.01 && abs($0.y - d.1) < 0.01 && $0.age == 0 }, "the newest ring was dropped")
    }

    /// A click on a bed's very edge plants its seed wholly inside the bed, so none of it starts out on
    /// the path to be trimmed (it used to straddle the edge).
    @Test func aClickAtABedsEdgePlantsInsideTheBed() {
        let g = LifeGarden(size: size, seed: 5)
        g.tending = false
        let k = g.layout.beds.indices.max { g.layout.beds[$0].cells < g.layout.beds[$1].cells }!
        let bed = g.layout.beds[k]
        var edges: [(Int, Int)] = []
        for x in bed.x..<(bed.x + bed.w) { edges.append((x, bed.y)); edges.append((x, bed.y + bed.h - 1)) }
        for y in bed.y..<(bed.y + bed.h) { edges.append((bed.x, y)); edges.append((bed.x + bed.w - 1, y)) }
        var tried = 0
        for (x, y) in edges where Int(g.layout.bedOf[y * g.cols + x]) == k {
            g.clearGarden()
            let p = pixel(g, x, y)
            g.pointerClicked(x: p.0, y: p.1)
            tried += 1
            #expect(g.population == 5)
            for i in 0..<g.field.count where g.field.alive[i] == 1 {
                #expect(Int(g.layout.bedOf[i]) == k, "a seed clicked at (\(x), \(y)) started out off its bed")
            }
        }
        #expect(tried > 20)
    }

    /// When the gardener clears a bed (it has gone quiet, or the garden is crowded), what a click has
    /// just planted there is spared, and goes on growing.
    @Test func aClickSurvivesItsBedBeingCleared() {
        let g = LifeGarden(size: size, seed: 8)
        g.clearGarden()
        g.nextCrosser = Int.max
        let k = g.layout.beds.indices.max { g.layout.beds[$0].cells < g.layout.beds[$1].cells }!
        let bed = g.layout.beds[k]
        var r = SplitMix64(seed: 5)
        for y in bed.y..<(bed.y + bed.h) {
            for x in bed.x..<(bed.x + bed.w) where r.chance(0.35) && Int(g.layout.bedOf[y * g.cols + x]) == k { g.field.sow(y * g.cols + x) }
        }
        var cx = bed.x + bed.w / 2, cy = bed.y + bed.h / 2
        while Int(g.layout.bedOf[cy * g.cols + cx]) != k { cx += 1 }
        let p = pixel(g, cx, cy)
        g.pointerClicked(x: p.0, y: p.1)
        g.clearBed(k)
        func near() -> Int {
            var n = 0
            for dy in -6...6 { for dx in -6...6 { n += Int(g.field.alive[g.field.index(cx + dx, cy + dy)]) } }
            return n
        }
        #expect(near() >= 5, "the clearing took the click's seed")
        for _ in 0..<8 { g.generation() }
        #expect(near() >= 5, "the click's seed did not go on growing")
    }

    /// A click while a new garden is dissolving in shows at once (it used to wait for that cell's moment
    /// in the dissolve), and the generations run again within a second so it is seen to live (they used
    /// to stay held for four).
    @Test func aClickMidDissolveShowsAtOnceAndLives() {
        let g = LifeGarden(size: size, seed: 11)
        for _ in 0..<(12 * 5) { g.update(dt: 1.0 / 12) }
        g.reseed()
        #expect(g.hold > 3)
        // A bed cell whose moment in the dissolve is still well ahead.
        var spot: (Int, Int)?
        for y in 3..<(g.rows - 3) where spot == nil {
            for x in 3..<(g.cols - 3) where g.layout.isBed(y * g.cols + x) && g.gate[y * g.cols + x] > 2.5 {
                var ok = true
                for dy in -2...2 { for dx in -2...2 where !g.layout.isBed((y + dy) * g.cols + x + dx) { ok = false } }
                if ok { spot = (x, y); break }
            }
        }
        let (x, y) = spot!
        g.pointerMoved(x: pixel(g, x, y).0, y: pixel(g, x, y).1)
        let p = pixel(g, x, y)
        g.pointerClicked(x: p.0, y: p.1)
        let gen = g.field.generation
        for _ in 0..<3 { g.update(dt: 1.0 / 12) }
        var shown = 0
        for i in 0..<g.field.count where g.field.alive[i] == 1 && g.level[i] > 0 && abs(i % g.cols - x) <= 3 && abs(i / g.cols - y) <= 3 { shown += 1 }
        #expect(shown >= 4, "the click's seed waited on the dissolve")
        for _ in 0..<12 { g.update(dt: 1.0 / 12) }
        #expect(g.field.generation > gen, "the generations stayed held under the click")
    }

    /// A click on the fountain's bed (whose gun it breaks) ends the fountain gently: the bed becomes an
    /// ordinary bed whose growth withers again, rather than wreckage that never does.
    @Test func aClickOnTheFountainEndsIt() {
        var found: (LifeGarden, Int)?
        for seed: UInt64 in 1...200 where found == nil {
            let g = LifeGarden(size: size, seed: seed)
            if let f = g.beds.firstIndex(where: { $0.planting == .fountain }) { found = (g, f) }
        }
        let (g, f) = found!
        let bed = g.layout.beds[f]
        var spot: (Int, Int)?
        for y in bed.y..<(bed.y + bed.h) where spot == nil {
            for x in bed.x..<(bed.x + bed.w) where Int(g.layout.bedOf[y * g.cols + x]) == f { spot = (x, y); break }
        }
        let p = pixel(g, spot!.0, spot!.1)
        g.pointerClicked(x: p.0, y: p.1)
        #expect(g.beds[f].planting != .fountain)
        for y in bed.y..<(bed.y + bed.h) {
            for x in bed.x..<(bed.x + bed.w) where Int(g.layout.bedOf[y * g.cols + x]) == f {
                #expect(g.limit[y * g.cols + x] != .max)
            }
        }
    }

    /// §5's click storm: 400 clicks at scattered points over 20 simulated seconds — from rest and thrown,
    /// and through a new garden dissolving in — then, after a settle, one more click still answers (the
    /// frames after it differ from a twin's that had no click, and its planting is growing ten seconds
    /// on), the garden neither floods nor locks up, and every list stays bounded: `ripples` ≤
    /// `maxRipples` (48), `graces` ≤ `maxGraces` (24).
    @Test func aClickStormLeavesTheGardenWorking() {
        let a = LifeGarden(size: size, seed: 2), b = LifeGarden(size: size, seed: 2)
        let canvas = Canvas(size: size)
        let fa = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        let fb = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { fa.deallocate(); fb.deallocate() }
        for g in [a, b] {
            for _ in 0..<(12 * 30) { g.update(dt: 1.0 / 12) }
            var r = SplitMix64(seed: 17)
            let gen0 = g.field.generation
            var clicks = 0, worstShare = 0.0
            for f in 0..<240 {
                if f == 120 { g.reseed() }   // the storm goes on through a new garden dissolving in
                for _ in 0..<(f % 3 == 0 ? 1 : 2) {
                    let x = r.range(0, Double(size.width)), y = r.range(0, Double(size.height))
                    if r.chance(0.3) { g.pointerMoved(x: x - 24, y: y - 12) }
                    g.pointerClicked(x: x, y: y)
                    clicks += 1
                }
                g.update(dt: 1.0 / 12)
                worstShare = max(worstShare, Double(g.population) / Double(g.field.count))
                #expect(g.ripples.count <= LifeGarden.maxRipples)
                #expect(g.graces.count <= LifeGarden.maxGraces)
            }
            #expect(clicks == 400)
            #expect(worstShare < LifeGarden.overrun, "the storm flooded the garden (\(Int(worstShare * 100))% alive)")
            #expect(g.field.generation - gen0 >= 25, "the storm locked the generations up")
            // The settle: within a minute the gardener has the beds in hand again.
            for _ in 0..<(12 * 60) { g.update(dt: 1.0 / 12) }
            #expect(Double(g.population) / Double(g.field.count) < LifeGarden.crowded)
        }
        // One more click, in a bed, on one of the twins.
        let k = a.layout.beds.indices.max { a.layout.beds[$0].cells < a.layout.beds[$1].cells }!
        let bed = a.layout.beds[k]
        var cx = bed.x + bed.w / 2, cy = bed.y + bed.h / 2
        while Int(a.layout.bedOf[cy * a.cols + cx]) != k { cx += 1 }
        let p = pixel(a, cx, cy)
        for g in [a, b] { g.pointerMoved(x: p.0, y: p.1) }
        a.pointerClicked(x: p.0, y: p.1)
        for _ in 0..<12 { a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12) }
        rendered(a, canvas, fa)
        rendered(b, canvas, fb)
        #expect(Array(fa) != Array(fb), "the last click did not answer")
        for _ in 0..<(12 * 9) { a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12) }
        var diff = 0
        for dy in -9...9 { for dx in -9...9 {
            let j = a.field.index(cx + dx, cy + dy)
            if a.field.alive[j] == 1 && b.field.alive[j] == 0 { diff += 1 }
        } }
        #expect(diff >= 5, "the last click's planting was gone ten seconds later")
    }

    /// A burst of clicks along the paths beside thick growth: every one of them is spared the trimming,
    /// not just the last (one grace used to be all there was, so each click took the one before's).
    @Test func everyClickOfABurstIsSpared() {
        let g = LifeGarden(size: size, seed: 8)
        g.clearGarden()
        g.tendingBeds = false
        g.nextCrosser = Int.max
        var r = SplitMix64(seed: 3)
        for i in 0..<g.field.count where g.layout.isBed(i) && r.chance(0.45) { g.field.sow(i) }
        // Path cells with a bed two cells off, well apart from each other.
        var spots: [(Int, Int)] = []
        for y in stride(from: 4, to: g.rows - 4, by: 3) {
            for x in stride(from: 4, to: g.cols - 4, by: 3) where g.layout.ground[y * g.cols + x] == GardenLayout.open {
                var bedNear = false
                for dy in -3...3 { for dx in -3...3 where g.layout.isBed((y + dy) * g.cols + x + dx) { bedNear = true } }
                guard bedNear, spots.allSatisfy({ abs($0.0 - x) + abs($0.1 - y) > 16 }) else { continue }
                spots.append((x, y))
            }
        }
        spots = Array(spots.prefix(8))
        #expect(spots.count == 8)
        for (x, y) in spots {
            let p = pixel(g, x, y)
            g.pointerClicked(x: p.0, y: p.1)
        }
        for _ in 0..<2 { g.generation() }
        var lost = 0
        for (x, y) in spots {
            var off = 0
            for dy in -3...3 { for dx in -3...3 {
                let i = g.field.index(x + dx, y + dy)
                if g.field.alive[i] == 1, !g.layout.isBed(i) { off += 1 }
            } }
            if off < 3 { lost += 1 }
        }
        #expect(lost == 0, "\(lost) of the burst's \(spots.count) clicks were trimmed away")
    }

    /// Clicks anywhere in a living garden, from rest and thrown: each one's planting is still there,
    /// visibly, seconds later (beds: ten seconds; travellers: three). Measured against a twin garden that
    /// had no click.
    @Test func clicksVisiblyLive() {
        var r = SplitMix64(seed: 5)
        var dead = 0, bedDead = 0, beds = 0, total = 0
        for trial in 0..<SoakLength.count(96) {
            let seed = UInt64(trial / 6 + 1)
            let a = LifeGarden(size: size, seed: seed), b = LifeGarden(size: size, seed: seed)
            for _ in 0..<(12 * (20 + (trial % 6) * 30)) { a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12) }
            let x = r.range(4, Double(size.width) - 4), y = r.range(4, Double(size.height) - 4)
            let thrown = r.chance(0.25)
            for g in [a, b] {
                if thrown { g.pointerMoved(x: x - 30, y: y - 20); g.pointerMoved(x: x - 15, y: y - 10) } else { g.pointerMoved(x: x, y: y) }
            }
            let cx = (Int(x) - a.originX) / a.cell, cy = (Int(y) - a.originY) / a.cell
            let inBed = !thrown && a.layout.isBed(cy * a.cols + cx)
            a.pointerClicked(x: x, y: y)
            total += 1
            if inBed { beds += 1 }
            let secs = inBed ? 10.0 : 3.0
            for _ in 0..<Int(secs * 12) { a.update(dt: 1.0 / 12); b.update(dt: 1.0 / 12) }
            var diff = 0
            let reach = 3 + Int(secs * 0.6)
            for dy in -reach...reach { for dx in -reach...reach {
                let j = a.field.index(cx + dx, cy + dy)
                if a.field.alive[j] == 1 && b.field.alive[j] == 0 { diff += 1 }
            } }
            if diff < 3 {
                dead += 1
                if inBed { bedDead += 1 }
            }
        }
        print("life clicksVisiblyLive: \(dead) of \(total) clicks gone (\(bedDead) of \(beds) in beds)")
        guard SoakLength.provesBars else { return } // the bars are counts out of 96
        #expect(bedDead <= 1, "\(bedDead) of \(beds) bed clicks were gone ten seconds later")
        #expect(dead <= 3, "\(dead) of \(total) clicks were gone")
    }
}
