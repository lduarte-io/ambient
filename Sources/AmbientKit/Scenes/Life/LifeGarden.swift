import Foundation

// STATUS (VX-1035 S2, branch vx-1035/life) — kept current in every commit so a fresh agent can adopt it.
//   DONE: a full pond makes room for the newest ring; every click has its own grace (a bounded list, the
//         oldest making room; a glider's travels with it) that trimming, raking and clearBed/prune respect;
//         a bed click planted wholly inside its bed, the ground cooled, the bed woken; a click shows at
//         once mid-dissolve and cuts the hold to 0.5 s; a click on the fountain ends it; the season and the
//         overrun reseed wait while the hand is planting. Pins in LifeTests' LifeClickTests, green here.
//         Red on old (dc2d56e, clearBed made internal for the run): all seven click pins. Green here, with
//         aClickStormLeavesTheGardenWorking (§5) and twoHoursNeitherStagnatesNorEmpties (seeds 1–3).
//         Readability (LifeGlyphs): a living cell is never thinner than its seed of two or more pixels, so
//         old growth never reads as a dead cell's one-pixel pollen (pin aLivingCellIsNeverASinglePixel).
//         All 29 Life tests green in release; burn-in worst pixel 46% (bar 50%).
//         The glyph pin is red on the old glyphs. Burn-in: the seed floor holds only where the seed has
//         two pixels or more (cells 4+ across): on 3-pixel cells a held ring lit the same pixels too long
//         (seed 7 at 288×187: 52%), so those keep the old speck; nothingBrightStaysStill back to 39%.
//         Release build clean of warnings; the full suite green (395 tests); bench 0.214 ms/frame (0.254
//         with the wander pointer; the old code 0.197).
//         Burn probe, seeds 1–7 at 288 and 490 wide, no pointer: identical to the old code at every seed
//         (37–49%), but seed 7 at 288×187 reads 55% on the old code and here alike (a test-only size
//         below 480 wide; at 490 the worst is 45%) — a pre-existing case, left as it was.
//   DONE (S2 complete): final release build clean, the full suite green (395 tests), report sent.
//   Probe numbers on the old code (576×373): a 400-click storm peaks at 8% alive, ~36 generations in 20 s,
//   no lock-up; 2 h × 6 seeds never stagnant, never empty (min 37 cells); 13% of bed clicks dead in 10 s.

// SCENE 13 — the Life garden. Conway's Life on a torus, a few pixels to the cell, laid out each season as
// a garden (LifeLayout: beds between paths, a pond with its shore), planted bed by bed (LifePlanter) and
// kept by an unseen gardener:
//   • generations pass at a calm, slowly wandering pace, and every birth blooms and every death wilts
//     between them, so the garden flows instead of ticking;
//   • growth stays in its beds: whatever spills onto a path or the shore is trimmed back at the edge,
//     so the beds read as beds. Small travellers (gliders, ships) are free to cross open ground and the
//     pond, ringing the water as they go; anything that settles on a path is raked away, anything that
//     settles in the pond sinks with a ripple;
//   • the beds are ringed by low dotted hedges that rustle (their dots come and go on a slow noise), and
//     the pond is drawn as glints drifting along its rows;
//   • age is drawn as dither density: fresh growth is a solid round blossom; a spot that has been lit a
//     long time thins to fewer pixels (a ring, then a small seed — on cells four pixels across or more
//     never a single pixel, so a living cell never reads as pollen), so old still lifes dim to rings of
//     rings and seeds rather than sitting bright. A bed that has gone quiet is woken (a
//     spark or a glider sent into its oldest growth) or cleared, left fallow a little while and sown
//     afresh, and anything lit too long withers, so nothing bright sits still (rail 8). Where something
//     died, a speck of pollen lingers a few generations, so travellers leave fading trails;
//   • now and then a glider or a ship is set on the water to cross the pond, and once in a while a
//     pufferfish, laying stepping stones that sink behind it ring by ring; a fountain season keeps a
//     glider gun running on the bank, its stream crossing the pond;
//   • a season ends with a new garden dissolving in: when its time is up, when the whole garden has
//     stagnated or died out, or when it runs wild.
// The pointer is a butterfly: while it moves it sows a furrow of living cells into the beds it flies
// over; a click plants a glider flying the way the pointer was travelling or, from rest, an R-pentomino
// in a bed (a glider set across the pond in the water, one sent toward the pond from a path).

public final class LifeGarden: AmbientScene {
    public static let name = "life"
    public static let summary = "A Life garden: beds of Conway's Life between paths, gliders crossing a pond; old growth thins and is woken or cleared"

    // MARK: Tuning

    /// Seconds per generation, before the slow wander of the tempo.
    static let basePeriod = 0.55
    /// Generations a spot may stay lit before it withers (each cell jitters this by a quarter either way).
    static let witherGenerations = 170
    /// Heat (about twice the generations lit) at which something settled on open ground is raked away.
    static let sweepHeat: UInt16 = 26
    /// The most cells a traveller on open ground may have before it counts as growth spilling out.
    static let travellerMax = 14
    /// A free cluster this big on open ground or the water is raked away, however lively.
    static let rakeSize = 24
    /// A season lasts about this many generations (jittered).
    static let seasonGenerations = 1000
    /// Generations of quiet (almost nothing born on fresh ground anywhere) that count as stagnation.
    static let quietLimit = 160
    static let dissolveSeconds = 3.2
    /// Shares of the cells alive at which the busiest bed is cleared, and (straight after a generation,
    /// before any trimming) at which the garden has run wild. A settled garden holds a few percent; even a
    /// boiling random soup comes out of a generation under 30%.
    static let crowded = 0.12
    static let overrun = 0.18

    // MARK: State

    let size: PixelSize
    /// Pixels from one cell to the next; a cell lights `cell − 1` of them, leaving a one-pixel gap.
    let cell: Int
    let originX: Int
    let originY: Int
    let cols: Int
    let rows: Int
    let field: LifeField
    let glyphs: CellGlyphs
    let butterflySprite = ButterflySprite()
    var rng: SplitMix64
    let tempoSeed: UInt64
    var time = 0.0

    /// What is on screen: each cell's presence (0…1) easing toward `shown`, which follows the field at
    /// once, or after `delay` seconds where the gardener staggers a change (a dissolve, a clearing).
    let level: UnsafeMutableBufferPointer<Float>
    let shown: UnsafeMutableBufferPointer<UInt8>
    let delay: UnsafeMutableBufferPointer<Float>
    /// Per cell: the heat at which it withers (the fountain's ground never does), how many generations
    /// its pollen lingers, and which pixel the pollen speck is.
    let baseLimit: [UInt16]
    var limit: [UInt16]
    let pollenSpan: [UInt8]
    let pollenX: [UInt8]
    let pollenY: [UInt8]

    private(set) var layout: GardenLayout
    /// The last season's pond while a dissolve plays out, and each cell's moment in that dissolve.
    private var fadingPond: GardenLayout.Pond?
    private var dissolveStart = -100.0
    let gate: UnsafeMutableBufferPointer<Float>

    var generationClock = 0.0
    /// Seconds left with the generations stopped while a dissolve plays out.
    var hold = 0.0

    /// False stops the gardener (the tests' way to watch the bare rule).
    var tending = true
    /// False stops the bed-by-bed care only, so the whole garden can stagnate (the tests' way to reach
    /// the stagnation re-seed, which the beds' own care otherwise mostly forestalls).
    var tendingBeds = true
    private(set) var plan: GardenPlan
    private(set) var season = 0
    private var seasonStart = 0
    private var seasonLength = LifeGarden.seasonGenerations
    private(set) var quietGenerations = 0
    private var barrenGenerations = 0
    private var pruneCooldown = 0
    /// The generation the next crosser is set on the water.
    var nextCrosser = 0
    private var lastBedAction = -100

    struct BedState {
        var planting: Planting
        var quiet = 0
        var quietLimit: Int
        var empty = 0
        /// The generation a cleared bed is sown again; nil while it grows.
        var sowAt: Int?
        var nudges = 0
        /// Generations the fountain keeps running.
        var fountainLeft = 0
    }
    private(set) var beds: [BedState] = []
    private var bedPopulation = [Int32](repeating: 0, count: 256)
    private var bedNovel = [Int32](repeating: 0, count: 256)

    // Scratch for the ground keeping (no allocation per generation).
    private let visit: UnsafeMutableBufferPointer<UInt32>
    private var visitStamp: UInt32 = 0
    private let stack: UnsafeMutableBufferPointer<Int32>
    private let members: UnsafeMutableBufferPointer<Int32>
    private var floodStack: [Int] = []
    private var sowing: [Int] = []

    struct Ripple {
        var x: Double, y: Double
        var age = 0.0
        var life: Double
        var reach: Double
        var strength: Float
    }
    private(set) var ripples: [Ripple] = []
    static let maxRipples = 48

    /// A pufferfish crossing the pond: where its middle was set down (in cells), the way it heads, and
    /// when. It is far bigger than a traveller, so the gardener leaves alone whatever is round where it
    /// should be now; its stepping stones, left behind, sink one by one.
    struct Puffer {
        var x: Double, y: Double
        var dx: Int, dy: Int
        var start: Int
    }
    private(set) var puffer: Puffer?
    private(set) var puffersSent = 0

    /// The low hedges round the beds: one run of pixels per bed cell side that faces something else,
    /// and the last season's while a dissolve plays (each with the cell whose moment it follows).
    struct Hedge {
        var x: Int32, y: Int32
        var length: Int16
        var horizontal: Bool
        var cellIndex: Int32
    }
    private(set) var hedges: [Hedge] = []
    private var fadingHedges: [Hedge] = []
    /// Which of every two pixels along a hedge are its dots; it alternates season by season, so the
    /// hedges along the screen's edges (where a path always runs) light different pixels each season.
    private var hedgeParity = 0
    private var fadingHedgeParity = 0
    private let hedgeSeed: UInt64

    /// The water's glints: dashes on every fourth row of a tile that drift across the pond.
    private let glintTile: [UInt8]
    private let glintSpeed: [Double]
    private let glintPhase: [Double]
    static let glintW = 128
    static let glintRows = 61

    // What the gardener has done, for the tests.
    private(set) var reseeds = 0
    private(set) var prunings = 0
    private(set) var withered = 0
    private(set) var trimmed = 0
    private(set) var raked = 0
    private(set) var nudged = 0
    private(set) var cleared = 0
    private(set) var sown = 0
    private(set) var crossersSent = 0

    // The pointer and its butterfly.
    enum Flight { case away, near, leaving }
    private(set) var flight = Flight.away
    private(set) var butterfly = Vec2.zero
    private var butterflyVelocity = Vec2.zero
    private var pointer = Vec2.zero
    private var hasPointer = false
    /// Where the pointer has been heading lately, in pixels (fades in under a second).
    private var travel = Vec2.zero
    private var lastMove = -100.0
    private var sowingFrom: (x: Int, y: Int)?
    private var noSowingUntil = 0.0
    /// A click's planting is left alone by the gardener for a while, so it gets to act: no trimming,
    /// raking or clearing within `graceReach` cells of where it is now (a glider's grace travels with it,
    /// a cell every four generations). Every click has its own; the newest `maxGraces` are kept and the
    /// oldest makes room, so no click goes unprotected because another came after it.
    struct Grace {
        var x: Int, y: Int
        var dx: Int, dy: Int
        var start: Int
        var until: Int
    }
    private(set) var graces: [Grace] = []
    static let maxGraces = 24
    static let graceGenerations = 12
    static let graceReach = 5
    private let flutterSeed: UInt64

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        rng = SplitMix64(seed: seed)
        tempoSeed = rng.next()
        flutterSeed = rng.next()
        hedgeSeed = rng.next()
        cell = clamp(Int((Double(size.height) / 75).rounded()), 4, 7)
        cols = max(24, (size.width + cell - 1) / cell)
        rows = max(24, (size.height + cell - 1) / cell)
        originX = -(cols * cell - size.width) / 2
        originY = -(rows * cell - size.height) / 2
        field = LifeField(cols: cols, rows: rows)
        glyphs = CellGlyphs(inner: cell - 1)
        let count = field.count
        level = .allocate(capacity: count)
        level.initialize(repeating: 0)
        shown = .allocate(capacity: count)
        shown.initialize(repeating: 0)
        delay = .allocate(capacity: count)
        delay.initialize(repeating: 0)
        gate = .allocate(capacity: count)
        gate.initialize(repeating: 0)
        visit = .allocate(capacity: count)
        visit.initialize(repeating: 0)
        stack = .allocate(capacity: count)
        stack.initialize(repeating: 0)
        members = .allocate(capacity: count)
        members.initialize(repeating: 0)

        var jitter = SplitMix64(seed: seed ^ 0x6A2D_E11F)
        let inner = cell - 1
        var limit = [UInt16](), span = [UInt8](), px = [UInt8](), py = [UInt8]()
        limit.reserveCapacity(count)
        for _ in 0..<count {
            limit.append(UInt16(Double(2 * LifeGarden.witherGenerations) * jitter.range(0.75, 1.25)))
            span.append(UInt8(jitter.int(4, 10)))
            let lo = (inner - 1) / 2, hi = inner / 2
            px.append(UInt8(jitter.chance(0.5) ? lo : hi))
            py.append(UInt8(jitter.chance(0.5) ? lo : hi))
        }
        baseLimit = limit
        self.limit = limit
        pollenSpan = span
        pollenX = px
        pollenY = py
        floodStack.reserveCapacity(256)
        sowing.reserveCapacity(1024)
        ripples.reserveCapacity(LifeGarden.maxRipples)
        hedges.reserveCapacity(1024)
        fadingHedges.reserveCapacity(1024)

        // The water's glints: one row of dashes for every fourth pixel row, 61 of them before any repeats.
        var g = SplitMix64(seed: seed ^ 0x9A7E_12)
        var tile = [UInt8](repeating: 0, count: LifeGarden.glintW * LifeGarden.glintRows)
        var speed = [Double](), phase = [Double]()
        for r in 0..<LifeGarden.glintRows {
            speed.append(g.range(0.6, 2.2) * (g.chance(0.5) ? 1 : -1))
            phase.append(g.range(0, Double(LifeGarden.glintW)))
            var x = g.int(0, 30)
            while x < LifeGarden.glintW {
                let run = g.int(3, 7)
                for k in 0..<run where x + k < LifeGarden.glintW { tile[r * LifeGarden.glintW + x + k] = 1 }
                x += run + g.int(16, 44)
            }
        }
        glintTile = tile
        glintSpeed = speed
        glintPhase = phase

        plan = GardenPlan.pick(excluding: nil, using: &rng)
        var first = SplitMix64(seed: 0)
        layout = GardenLayout(cols: cols, rows: rows, symmetric: false, using: &first)
        lay(plan, dissolving: false)
    }

    deinit {
        level.deallocate()
        shown.deallocate()
        delay.deallocate()
        gate.deallocate()
        visit.deallocate()
        stack.deallocate()
        members.deallocate()
    }

    var population: Int { field.population }

    /// The tempo breathes: a generation takes between roughly 0.46 and 0.64 s.
    var period: Double { LifeGarden.basePeriod * (1 + 0.16 * Noise.wander(time * 0.013, seed: tempoSeed)) }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        updateButterfly(dt)
        for i in ripples.indices { ripples[i].age += dt }
        ripples.removeAll { $0.age >= $0.life }
        let p = period
        if hold > 0 {
            hold -= dt
        } else {
            generationClock += dt / p
            while generationClock >= 1 {
                generationClock -= 1
                generation()
                if hold > 0 {
                    generationClock = 0
                    break
                }
            }
        }

        // Ease what is shown toward what is alive.
        let rise = Float(dt / (0.8 * p)), fall = Float(dt / (0.9 * p)), step = Float(dt)
        let alive = field.alive
        for i in 0..<field.count {
            var s = shown[i]
            if delay[i] > 0 {
                delay[i] -= step
                if delay[i] <= 0 {
                    s = alive[i]
                    shown[i] = s
                }
            } else if s != alive[i] {
                s = alive[i]
                shown[i] = s
            }
            let l = level[i]
            if s == 1 {
                if l < 1 { level[i] = min(1, l + rise) }
            } else if l > 0 {
                level[i] = max(0, l - fall)
            }
        }
        if fadingPond != nil, time - dissolveStart > LifeGarden.dissolveSeconds + 1 { fadingPond = nil }
    }

    /// One generation: the rule, then the gardener.
    func generation() {
        field.step()
        guard tending else { return }
        let gen = field.generation
        graces.removeAll { gen > $0.until }
        if Double(field.population) > LifeGarden.overrun * Double(field.count) {
            // Run wild by itself: a new garden. Run wild under the hand: the busiest bed is thinned
            // instead, so the season never turns under what she is planting.
            if graces.isEmpty {
                reseed()
                return
            }
            prune()
        }
        keepGround()
        wither()
        if tendingBeds { tendBeds() }
        tendGarden()
    }

    // MARK: The ground

    /// Trim what spills out of the beds, rake or sink what settles outside them, and ring the water
    /// under whatever crosses it. Clusters are cells within two of each other (as far as Life reaches).
    func keepGround() {
        visitStamp &+= 1
        if visitStamp == 0 {
            visit.update(repeating: 0)
            visitStamp = 1
        }
        let alive = field.alive, ground = layout.ground, heat = field.heat
        let anyGrace = !graces.isEmpty
        for start in 0..<field.count where alive[start] == 1 && ground[start] != GardenLayout.bed && visit[start] != visitStamp {
            // Flood the cluster.
            var top = 0, n = 0
            stack[0] = Int32(start)
            top = 1
            visit[start] = visitStamp
            var touchesBed = false, wet = 0, hottest: UInt16 = 0, spared = false
            var sx = 0, sy = 0
            while top > 0 {
                top -= 1
                let j = Int(stack[top])
                members[n] = Int32(j)
                n += 1
                let x = j % cols, y = j / cols
                if ground[j] == GardenLayout.bed { touchesBed = true }
                else {
                    if ground[j] == GardenLayout.water { wet += 1 }
                    if heat[j] > hottest { hottest = heat[j] }
                    if anyGrace, !spared, graced(x, y) { spared = true }
                }
                sx += x
                sy += y
                for dy in -2...2 {
                    let row = ((y + dy) % rows + rows) % rows * cols
                    for dx in -2...2 {
                        let k = row + ((x + dx) % cols + cols) % cols
                        if alive[k] == 1, visit[k] != visitStamp {
                            visit[k] = visitStamp
                            stack[top] = Int32(k)
                            top += 1
                        }
                    }
                }
            }
            if let e = pufferEngine() {
                let cx = Double(sx) / Double(n), cy = Double(sy) / Double(n)
                if abs(cx - e.x) <= 10, abs(cy - e.y) <= 10 { continue }
            }
            if touchesBed {
                // Growth spilling out of a bed is trimmed at its edge, unseen; a small traveller entering
                // or leaving one passes, and so does what a click has just planted.
                guard n > LifeGarden.travellerMax else { continue }
                for m in 0..<n {
                    let j = Int(members[m])
                    guard ground[j] != GardenLayout.bed else { continue }
                    if spared, graced(j % cols, j / cols) { continue }
                    field.kill(j)
                    field.since[j] = 255
                    field.heat[j] = field.heat[j] > 2 ? field.heat[j] - 2 : 0
                    trimmed += 1
                }
            } else if !spared, n > LifeGarden.rakeSize || hottest >= LifeGarden.sweepHeat {
                // Too big to be a traveller, or settled: raked from the path, sunk in the pond.
                raked += 1
                for m in 0..<n {
                    let j = Int(members[m])
                    field.kill(j)
                    delay[j] = Float(rng.range(0.02, 0.7))
                }
                if wet * 2 >= n {
                    let c = pixelCentre(x: Double(sx) / Double(n), y: Double(sy) / Double(n))
                    addRipple(c, reach: Double(cell) * (n > 12 ? 5 : 3.5), life: 3.2, strength: 1)
                }
            } else if wet * 2 >= n, rng.chance(0.3) {
                // A crosser: a small ring under it now and then.
                let c = pixelCentre(x: Double(sx) / Double(n), y: Double(sy) / Double(n))
                addRipple(c, reach: Double(cell) * rng.range(1.8, 2.8), life: 2.2, strength: 0.75)
            }
        }
    }

    /// Is cell (x, y) within reach of a click's planting that is still in its grace?
    func graced(_ x: Int, _ y: Int) -> Bool {
        let gen = field.generation, reach = LifeGarden.graceReach
        for g in graces where gen <= g.until {
            let t = (gen - g.start) / 4
            var ddx = ((x - g.x - g.dx * t) % cols + cols) % cols
            var ddy = ((y - g.y - g.dy * t) % rows + rows) % rows
            ddx = min(ddx, cols - ddx)
            ddy = min(ddy, rows - ddy)
            if ddx <= reach, ddy <= reach { return true }
        }
        return false
    }

    private func pixelCentre(x: Double, y: Double) -> Vec2 {
        Vec2(Double(originX) + (x + 0.5) * Double(cell), Double(originY) + (y + 0.5) * Double(cell))
    }

    /// A new ring on the water. A full pond never drops the newest ring: the most-spent one makes room.
    private func addRipple(_ c: Vec2, reach: Double, life: Double, strength: Float) {
        let ring = Ripple(x: c.x, y: c.y, life: life, reach: reach, strength: strength)
        guard ripples.count >= LifeGarden.maxRipples else {
            ripples.append(ring)
            return
        }
        var spent = 0, most = -1.0
        for (k, r) in ripples.enumerated() where r.age / r.life > most {
            spent = k
            most = r.age / r.life
        }
        ripples[spent] = ring
    }

    /// Whatever has been lit too long goes, and takes the old growth it touches with it, so a still
    /// life leaves whole instead of healing itself one cell at a time.
    func wither() {
        let alive = field.alive, heat = field.heat
        for i in 0..<field.count where alive[i] == 1 && heat[i] >= limit[i] {
            floodStack.removeAll(keepingCapacity: true)
            floodStack.append(i)
            fade(i)
            while let j = floodStack.popLast() {
                let x = j % cols, y = j / cols
                for dy in -1...1 {
                    for dx in -1...1 where dx != 0 || dy != 0 {
                        let k = field.index(x + dx, y + dy)
                        if alive[k] == 1, heat[k] >= limit[k] / 2 {
                            fade(k)
                            floodStack.append(k)
                        }
                    }
                }
            }
        }
    }

    private func fade(_ i: Int) {
        field.kill(i)
        delay[i] = Float(rng.range(0.01, 0.5))
        withered += 1
    }

    // MARK: The beds

    private func tendBeds() {
        let count = layout.beds.count
        for b in 0..<count {
            bedPopulation[b] = 0
            bedNovel[b] = 0
        }
        let bedOf = layout.bedOf, alive = field.alive, born = field.born
        for i in 0..<field.count {
            let b = Int(bedOf[i])
            guard b != Int(GardenLayout.noBed) else { continue }
            if alive[i] == 1 { bedPopulation[b] += 1 }
            if born[i] == 2 { bedNovel[b] += 1 }
        }
        let gen = field.generation
        for b in 0..<count {
            if beds[b].planting == .fountain {
                beds[b].fountainLeft -= 1
                if beds[b].fountainLeft <= 0 {
                    for y in layout.beds[b].y..<(layout.beds[b].y + layout.beds[b].h) {
                        for x in layout.beds[b].x..<(layout.beds[b].x + layout.beds[b].w) {
                            let i = y * cols + x
                            if Int(bedOf[i]) == b { limit[i] = baseLimit[i] }
                        }
                    }
                    clearBed(b)
                    beds[b].planting = plan.planting(using: &rng)
                    beds[b].sowAt = gen + rng.int(15, 40)
                }
                continue
            }
            if let at = beds[b].sowAt {
                if gen >= at {
                    sowBed(b)
                }
                continue
            }
            if bedPopulation[b] == 0 {
                beds[b].empty += 1
                if beds[b].empty >= 4 {
                    beds[b].sowAt = gen + rng.int(8, 30)
                    continue
                }
            } else {
                beds[b].empty = 0
            }
            if bedNovel[b] <= 1 {
                beds[b].quiet += 1
            } else {
                beds[b].quiet = max(0, beds[b].quiet - 3)
            }
            if beds[b].quiet >= beds[b].quietLimit, gen - lastBedAction >= 5 {
                lastBedAction = gen
                // A thin bed is simply sown again; a fuller one is woken once or twice first.
                if beds[b].nudges < 2, bedPopulation[b] >= 16, rng.chance(0.55) {
                    nudge(b)
                    beds[b].nudges += 1
                    beds[b].quiet = beds[b].quietLimit / 3
                } else {
                    clearBed(b)
                    beds[b].sowAt = gen + rng.int(12, 40)
                }
            }
        }
    }

    /// Every living cell of the bed wilts, from a random corner of it outward — all but what a click has
    /// just planted there.
    func clearBed(_ b: Int) {
        let bed = layout.beds[b]
        cleared += 1
        let ox = Double(bed.x) + (rng.chance(0.5) ? 0 : Double(bed.w)), oy = Double(bed.y) + (rng.chance(0.5) ? 0 : Double(bed.h))
        let span = Double(bed.w + bed.h)
        let anyGrace = !graces.isEmpty
        for y in bed.y..<(bed.y + bed.h) {
            for x in bed.x..<(bed.x + bed.w) {
                let i = y * cols + x
                guard Int(layout.bedOf[i]) == b, field.alive[i] == 1 else { continue }
                if anyGrace, graced(x, y) { continue }
                field.kill(i)
                let d = (abs(Double(x) - ox) + abs(Double(y) - oy)) / span
                delay[i] = Float(0.02 + 1.4 * d + rng.range(0, 0.25))
            }
        }
    }

    /// Sow a fallow bed afresh: the cells open over a second or so.
    private func sowBed(_ b: Int) {
        let kind = plan.planting(using: &rng)
        beds[b] = BedState(planting: kind, quietLimit: rng.int(90, 160))
        sowing.removeAll(keepingCapacity: true)
        Planter.plant(kind, bed: b, layout: layout, using: &rng, into: &sowing)
        for i in sowing {
            field.heat[i] = 0
            if field.sow(i) { delay[i] = Float(rng.range(0.01, 0.9)) }
        }
        sown += 1
    }

    /// Wake a quiet bed: find its oldest growth and drop a spark beside it, or send a glider into it.
    private func nudge(_ b: Int) {
        let bed = layout.beds[b], heat = field.heat, alive = field.alive
        var best = -1, bestHeat: UInt16 = 0
        for _ in 0..<80 {
            let x = rng.int(bed.x, bed.x + bed.w - 1), y = rng.int(bed.y, bed.y + bed.h - 1)
            let i = y * cols + x
            if Int(layout.bedOf[i]) == b, alive[i] == 1, heat[i] >= bestHeat {
                best = i
                bestHeat = heat[i]
            }
        }
        guard best >= 0 else { return }
        nudged += 1
        let tx = best % cols, ty = best / cols
        // The old growth there gets young again, so what the nudge sets off can live.
        for dy in -3...3 {
            for dx in -3...3 {
                let i = field.index(tx + dx, ty + dy)
                heat[i] = heat[i] / 3
            }
        }
        let sx = rng.chance(0.5) ? 1 : -1, sy = rng.chance(0.5) ? 1 : -1
        if rng.chance(0.5) {
            // A glider, set a few cells off and flying at it.
            let gx = tx - 6 * sx - 1, gy = ty - 6 * sy - 1
            if layout.fits(x: gx, y: gy, w: 3, h: 3, margin: 0, inBed: b),
               field.population(x: gx - 1, y: gy - 1, w: 5, h: 5) == 0 {
                plantLive(LifeLibrary.glider(dx: sx, dy: sy), x: gx, y: gy, clearing: 0, stagger: 0.4)
                return
            }
        }
        // A spark: two cells two away from it.
        let horizontal = rng.chance(0.5)
        let px = tx + 2 * sx, py = ty + 2 * sy
        for k in 0..<2 {
            let i = field.index(px + (horizontal ? k : 0), py + (horizontal ? 0 : k))
            guard Int(layout.bedOf[i]) == b else { continue }
            field.heat[i] = 0
            if field.sow(i) { delay[i] = Float(rng.range(0.01, 0.3)) }
        }
    }

    // MARK: The garden

    private func tendGarden() {
        let population = field.population
        let gen = field.generation
        let age = gen - seasonStart
        if pruneCooldown > 0 {
            pruneCooldown -= 1
        } else if Double(population) > LifeGarden.crowded * Double(field.count) {
            prune()
            pruneCooldown = 10
        }
        if population <= 6 {
            barrenGenerations += 1
            if barrenGenerations >= 30, graces.isEmpty {
                reseed()
                return
            }
        } else {
            barrenGenerations = 0
        }
        if field.novelBirths <= 2 {
            quietGenerations += 1
        } else {
            quietGenerations = max(0, quietGenerations - 4)
        }
        // The season never turns under the hand: while a click's planting is in its grace, it waits.
        if graces.isEmpty, quietGenerations >= LifeGarden.quietLimit || age >= seasonLength {
            reseed()
            return
        }
        if let e = pufferEngine() {
            // At the far bank it climbs out: gone with a splash.
            let p = layout.pond, f = puffer!
            if p.reach(e.x + Double(f.dx) * 6, e.y + Double(f.dy) * 6) > 0.97 {
                endPuffer(at: e)
            }
        }
        if gen >= nextCrosser {
            nextCrosser = gen + rng.int(40, 110)
            if puffer == nil, rng.chance(plan == .flight ? 0.4 : 0.14), launchPuffer() {
                puffersSent += 1
            } else if pondPopulation() < 30 {
                let c = Planter.crosser(layout: layout, using: &rng)
                plantLive(c.pattern, x: c.x, y: c.y, clearing: 1, stagger: 0.4)
                crossersSent += 1
            }
        }
    }

    /// Where the crossing pufferfish's middle should be now (it goes a cell every two generations).
    func pufferEngine() -> (x: Double, y: Double)? {
        guard let p = puffer else { return nil }
        let t = Double(field.generation - p.start) / 2
        return (p.x + Double(p.dx) * t, p.y + Double(p.dy) * t)
    }

    /// Set a pufferfish in the water by one bank, heading across. False when the pond is too small.
    @discardableResult
    func launchPuffer() -> Bool {
        let pond = layout.pond
        let fish = LifeLibrary.pufferfish
        // Across the pond's height (heading north or south) or its width (east or west); it is 15 cells
        // wide and needs water either side.
        let tall = 2 * pond.ry >= 22, wide = 2 * pond.rx >= 30 && 2 * pond.ry >= 21
        guard tall || wide else { return false }
        let vertical = tall && (!wide || rng.chance(0.5))
        let forward = rng.chance(0.5)
        var p: LifePattern, dx = 0, dy = 0, cx = pond.cx, cy = pond.cy
        if vertical {
            p = forward ? fish : fish.flipped
            dy = forward ? -1 : 1
            cy -= Double(dy) * (pond.ry * 0.68 - 4)
            cx += rng.range(-0.15, 0.15) * pond.rx
        } else {
            p = forward ? fish.turned : fish.turned.turned.turned
            dx = forward ? 1 : -1
            cx -= Double(dx) * (pond.rx * 0.7 - 4)
            cy += rng.range(-0.1, 0.1) * pond.ry
        }
        let x = Int(cx) - p.width / 2, y = Int(cy) - p.height / 2
        plantLive(p, x: x, y: y, clearing: 1, stagger: 0.5)
        puffer = Puffer(x: Double(x) + Double(p.width) / 2, y: Double(y) + Double(p.height) / 2, dx: dx, dy: dy, start: field.generation)
        return true
    }

    private func endPuffer(at e: (x: Double, y: Double)) {
        puffer = nil
        for dy in -10...10 {
            for dx in -10...10 {
                let i = field.index(Int(e.x) + dx, Int(e.y) + dy)
                guard layout.ground[i] != GardenLayout.bed, field.kill(i) else { continue }
                delay[i] = Float(rng.range(0.02, 0.8))
            }
        }
        addRipple(pixelCentre(x: e.x, y: e.y), reach: Double(cell) * 6, life: 3.6, strength: 1)
    }

    private func pondPopulation() -> Int {
        let p = layout.pond
        let x0 = max(0, Int(p.cx - p.rx) - 1), x1 = min(cols, Int(p.cx + p.rx) + 2)
        let y0 = max(0, Int(p.cy - p.ry) - 1), y1 = min(rows, Int(p.cy + p.ry) + 2)
        var n = 0
        for y in y0..<y1 {
            for x in x0..<x1 where layout.ground[y * cols + x] == GardenLayout.water { n += Int(field.alive[y * cols + x]) }
        }
        return n
    }

    /// Lay out a season's garden and plant it. Dissolving, every cell that changes does so at its own
    /// moment (in soft patches), the old garden wilting as the new one blooms and the old pond giving way
    /// to the new, with the generations held until it is done.
    private func lay(_ plan: GardenPlan, dissolving: Bool) {
        let oldPond = layout.pond
        var next = GardenLayout(cols: cols, rows: rows, symmetric: plan == .parterre, using: &rng)
        let opening = Planter.season(plan, layout: &next, seed: rng.next())
        layout = next
        let patch = rng.next()
        for i in 0..<field.count {
            limit[i] = baseLimit[i]
            let n = Noise.smooth(Double(i % cols) / 9, Double(i / cols) / 9, seed: patch)
            gate[i] = Float(LifeGarden.dissolveSeconds * (0.55 * n + 0.45 * rng.unit())) + 0.01
            let now = opening.cells[i]
            if now == 1 { field.heat[i] = 0 }
            if field.alive[i] != now {
                if now == 1 {
                    field.sow(i)
                } else {
                    field.kill(i)
                    field.since[i] = 255
                }
                if dissolving { delay[i] = gate[i] }
            }
            if !dissolving {
                shown[i] = now
                level[i] = Float(now)
                delay[i] = 0
            }
        }
        beds = opening.plantings.map { BedState(planting: $0, quietLimit: rng.int(90, 160)) }
        if let f = opening.fountain {
            beds[f].fountainLeft = rng.int(450, 800)
            for i in 0..<field.count where Int(layout.bedOf[i]) == f { limit[i] = UInt16.max }
        }
        seasonStart = field.generation
        seasonLength = Int(Double(LifeGarden.seasonGenerations) * rng.range(0.85, 1.2))
        quietGenerations = 0
        barrenGenerations = 0
        pruneCooldown = 0
        lastBedAction = field.generation
        nextCrosser = field.generation + rng.int(30, 80)
        ripples.removeAll(keepingCapacity: true)
        graces.removeAll(keepingCapacity: true)
        puffer = nil
        swap(&hedges, &fadingHedges)
        fadingHedgeParity = hedgeParity
        hedgeParity = season & 1
        buildHedges()
        if !dissolving { fadingHedges.removeAll(keepingCapacity: true) }
        if dissolving {
            fadingPond = oldPond
            dissolveStart = time
            hold = LifeGarden.dissolveSeconds + 0.9
        }
    }

    /// The hedge runs: a pixel line one pixel clear of the blossoms along every side of a bed cell that
    /// faces a path, the shore or another bed.
    private func buildHedges() {
        hedges.removeAll(keepingCapacity: true)
        let bedOf = layout.bedOf
        for y in 0..<rows {
            for x in 0..<cols {
                let i = y * cols + x
                let b = bedOf[i]
                guard b != GardenLayout.noBed else { continue }
                let px = originX + x * cell, py = originY + y * cell
                func other(_ xx: Int, _ yy: Int) -> Bool {
                    guard xx >= 0, yy >= 0, xx < cols, yy < rows else { return true }
                    return bedOf[yy * cols + xx] != b
                }
                let left = other(x - 1, y), right = other(x + 1, y), up = other(x, y - 1), down = other(x, y + 1)
                let n = Int16(cell)
                if left { hedges.append(Hedge(x: Int32(px - 2), y: Int32(py - (up ? 2 : 1)), length: n + (up ? 1 : 0), horizontal: false, cellIndex: Int32(i))) }
                if right { hedges.append(Hedge(x: Int32(px + cell), y: Int32(py - (up ? 2 : 1)), length: n + (up ? 1 : 0), horizontal: false, cellIndex: Int32(i))) }
                if up { hedges.append(Hedge(x: Int32(px - 1), y: Int32(py - 2), length: n, horizontal: true, cellIndex: Int32(i))) }
                if down { hedges.append(Hedge(x: Int32(px - 1), y: Int32(py + cell), length: n + (right ? 1 : 0), horizontal: true, cellIndex: Int32(i))) }
            }
        }
    }

    func reseed() {
        reseeds += 1
        season += 1
        plan = GardenPlan.pick(excluding: plan, using: &rng)
        lay(plan, dissolving: true)
    }

    /// Overgrown: the busiest bed is cleared and left fallow a while — one the hand is not planting in,
    /// when there is one.
    private func prune() {
        var best = -1, most: Int32 = -1, bestGraced = true
        for b in layout.beds.indices where beds[b].planting != .fountain {
            let bed = layout.beds[b]
            let planted = graces.contains { g in
                let t = (field.generation - g.start) / 4
                let x = g.x + g.dx * t, y = g.y + g.dy * t
                return x >= bed.x - 2 && x < bed.x + bed.w + 2 && y >= bed.y - 2 && y < bed.y + bed.h + 2
            }
            if (bestGraced && !planted) || (planted == bestGraced && bedPopulation[b] > most) {
                best = b
                most = bedPopulation[b]
                bestGraced = planted
            }
        }
        guard best >= 0 else { return }
        prunings += 1
        clearBed(best)
        beds[best].sowAt = field.generation + rng.int(20, 50)
    }

    /// Plant a pattern into the living field with its top-left at (x, y), clearing `margin` cells
    /// around it first. Its cells open over `stagger` seconds; with none they open at once, whatever a
    /// dissolve or a clearing had pending there.
    func plantLive(_ p: LifePattern, x: Int, y: Int, clearing margin: Int, stagger: Double = 0) {
        for dy in -margin..<(p.height + margin) {
            for dx in -margin..<(p.width + margin) {
                let i = field.index(x + dx, y + dy)
                if dx >= 0, dy >= 0, dx < p.width, dy < p.height, p.at(dx, dy) {
                    field.heat[i] = 0
                    if field.sow(i), stagger > 0 { delay[i] = Float(rng.range(0.01, stagger)) }
                    else if stagger <= 0 { delay[i] = 0 }
                } else {
                    field.kill(i)
                }
            }
        }
    }

    // MARK: The pointer

    private func cellAt(_ p: Vec2) -> (x: Int, y: Int) {
        let x = (ifloor(p.x) - originX) / cell, y = (ifloor(p.y) - originY) / cell
        return (clamp(x, 0, cols - 1), clamp(y, 0, rows - 1))
    }

    private func onCanvas(_ x: Double, _ y: Double) -> Vec2 {
        Vec2(clamp(x.isFinite ? x : 0, 0, Double(size.width - 1)), clamp(y.isFinite ? y : 0, 0, Double(size.height - 1)))
    }

    public func pointerMoved(x: Double, y: Double) {
        let p = onCanvas(x, y)
        if hasPointer {
            let d = p - pointer
            if d.length > 0.5 {
                travel += d
                lastMove = time
            }
        }
        arrive(at: p)
    }

    public func pointerLeft() {
        if flight == .near { flight = .leaving }
        hasPointer = false
        sowingFrom = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        let p = onCanvas(x, y)
        arrive(at: p)
        let at = cellAt(p)
        let i = at.y * cols + at.x
        func sign(_ v: Double) -> Int { abs(v) < 0.5 ? (rng.chance(0.5) ? 1 : -1) : (v > 0 ? 1 : -1) }
        let pond = layout.pond
        var centre = at, heading = (dx: 0, dy: 0)
        if travel.length > 1.5 * Double(cell) {
            // Thrown: a glider flying on the way the pointer was going.
            heading = (sign(travel.x), sign(travel.y))
            plantLive(LifeLibrary.glider(dx: heading.dx, dy: heading.dy), x: at.x - 1, y: at.y - 1, clearing: 2)
        } else if layout.ground[i] == GardenLayout.bed {
            // Set down in a bed: an R-pentomino, which grows for a long time — wholly inside the bed, so
            // none of it starts out on the path to be trimmed; the bed wakes to it.
            let seed = LifeLibrary.rPentomino.oriented(rng.int(0, 7))
            let b = Int(layout.bedOf[i])
            let spot = b == Int(GardenLayout.noBed) ? (x: at.x - 1, y: at.y - 1) : inside(b, near: at, w: seed.width, h: seed.height)
            plantLive(seed, x: spot.x, y: spot.y, clearing: 2)
            centre = (spot.x + 1, spot.y + 1)
            if b != Int(GardenLayout.noBed) { wake(b) }
        } else if layout.ground[i] == GardenLayout.water {
            // Set on the water: a glider heading out across the pond, and a ring where it touched.
            heading = (sign(pond.cx - Double(at.x) + (rng.chance(0.5) ? 0.4 : -0.4)),
                       sign(pond.cy - Double(at.y) + (rng.chance(0.5) ? 0.4 : -0.4)))
            plantLive(LifeLibrary.glider(dx: heading.dx, dy: heading.dy), x: at.x - 1, y: at.y - 1, clearing: 2)
            addRipple(p, reach: Double(cell) * 4, life: 3, strength: 1)
        } else {
            // On a path: a glider sent toward the pond.
            heading = (sign(pond.cx - Double(at.x)), sign(pond.cy - Double(at.y)))
            plantLive(LifeLibrary.glider(dx: heading.dx, dy: heading.dy), x: at.x - 1, y: at.y - 1, clearing: 2)
        }
        // The ground round it is made young, so what was planted does not wither on old soil.
        for dy in -LifeGarden.graceReach...LifeGarden.graceReach {
            for dx in -LifeGarden.graceReach...LifeGarden.graceReach {
                let j = field.index(centre.x + dx, centre.y + dy)
                field.heat[j] /= 4
            }
        }
        // Its own grace (the oldest makes room), and the generations run again soon if a new garden was
        // dissolving in, so it is seen to live.
        if graces.count >= LifeGarden.maxGraces { graces.removeFirst() }
        graces.append(Grace(x: centre.x, y: centre.y, dx: heading.dx, dy: heading.dy,
                            start: field.generation, until: field.generation + LifeGarden.graceGenerations))
        if hold > 0.5 { hold = 0.5 }
        // The butterfly does not sow over what was just planted.
        noSowingUntil = time + 0.7
        sowingFrom = nil
    }

    /// The top-left nearest the click at which a `w × h` seed sits inside bed `b`, with room to spare
    /// if it can.
    private func inside(_ b: Int, near at: (x: Int, y: Int), w: Int, h: Int) -> (x: Int, y: Int) {
        let x0 = at.x - w / 2, y0 = at.y - h / 2
        for margin in [2, 1, 0] {
            var best: (x: Int, y: Int)?, bestD = Int.max
            for oy in -3...3 {
                for ox in -3...3 where abs(ox) + abs(oy) < bestD {
                    if layout.fits(x: x0 + ox, y: y0 + oy, w: w, h: h, margin: margin, inBed: b) {
                        best = (x0 + ox, y0 + oy)
                        bestD = abs(ox) + abs(oy)
                    }
                }
            }
            if let best { return best }
        }
        return (x0, y0)
    }

    /// A bed the hand has planted in is awake: no longer quiet, no longer waiting fallow. A fountain
    /// whose gun a click has broken stops being a fountain (its growth withers again like any bed's).
    private func wake(_ b: Int) {
        if beds[b].planting == .fountain {
            let bed = layout.beds[b]
            for y in bed.y..<(bed.y + bed.h) {
                for x in bed.x..<(bed.x + bed.w) {
                    let j = y * cols + x
                    if Int(layout.bedOf[j]) == b { limit[j] = baseLimit[j] }
                }
            }
            beds[b].planting = .wild
            beds[b].fountainLeft = 0
        }
        beds[b].sowAt = nil
        beds[b].quiet = 0
        beds[b].empty = 0
    }

    private func arrive(at p: Vec2) {
        pointer = p
        hasPointer = true
        if flight == .away {
            butterfly = p
            butterflyVelocity = .zero
            sowingFrom = nil
        }
        flight = .near
    }

    private func updateButterfly(_ dt: Double) {
        travel = travel * exp(-dt / 0.7)
        guard flight != .away else { return }
        let moving = time - lastMove < 0.35
        let flutter = Vec2(Noise.wander(time * 0.9, seed: flutterSeed), Noise.wander(time * 1.1 + 40, seed: flutterSeed))
        if flight == .near {
            let target = pointer + flutter * (Double(cell) * (moving ? 0.5 : 1.6))
            butterflyVelocity += ((target - butterfly) * 70 - butterflyVelocity * 13) * dt
        } else {
            // Up and away, wavering.
            let away = Vec2(flutter.x * 0.9, -1).normalized
            butterflyVelocity += (away * 190 - butterflyVelocity * 1.5) * dt
        }
        butterfly += butterflyVelocity * dt
        if flight == .leaving {
            let m = 12.0
            if butterfly.x < -m || butterfly.y < -m || butterfly.x > Double(size.width) + m || butterfly.y > Double(size.height) + m {
                flight = .away
            }
            return
        }
        // Sow the bed cells it flies over while the pointer is on the move.
        guard moving, time >= noSowingUntil else {
            sowingFrom = nil
            return
        }
        let here = cellAt(butterfly)
        guard let from = sowingFrom else {
            sowingFrom = here
            return
        }
        if from.x == here.x, from.y == here.y { return }
        var x = from.x, y = from.y
        let dx = abs(here.x - x), dy = -abs(here.y - y)
        let sx = x < here.x ? 1 : -1, sy = y < here.y ? 1 : -1
        var err = dx + dy
        while x != here.x || y != here.y {
            let e2 = 2 * err
            if e2 >= dy { err += dy; x += sx }
            if e2 <= dx { err += dx; y += sy }
            let i = field.index(x, y)
            if layout.ground[i] == GardenLayout.bed {
                field.heat[i] = 0
                field.sow(i)
            }
        }
        sowingFrom = here
    }

    // MARK: Draw

    public func draw(into canvas: Canvas) {
        let elapsed = Float(time - dissolveStart)
        if let old = fadingPond { drawWater(old, into: canvas, switched: false, elapsed: elapsed) }
        drawWater(layout.pond, into: canvas, switched: fadingPond != nil ? true : nil, elapsed: elapsed)
        drawRipples(into: canvas)
        if fadingPond != nil { drawHedges(fadingHedges, parity: fadingHedgeParity, into: canvas, switched: false, elapsed: elapsed) }
        drawHedges(hedges, parity: hedgeParity, into: canvas, switched: fadingPond != nil ? true : nil, elapsed: elapsed)

        let heat = field.heat, since = field.since
        let steps = Float(CellGlyphs.steps)
        for y in 0..<rows {
            let py = originY + y * cell
            for x in 0..<cols {
                let i = y * cols + x
                let l = level[i]
                let px = originX + x * cell
                if l > 0 {
                    let eased = l * l * (3 - 2 * l)
                    let step = min(CellGlyphs.steps, Int(eased * steps + 0.999))
                    let age = min(CellGlyphs.ages - 1, Int(heat[i]) * CellGlyphs.ages / Int(max(1, limit[i] == UInt16.max ? 2 * UInt16(LifeGarden.witherGenerations) : limit[i])))
                    var m = glyphs.mask(age: age, step: step)
                    while m != 0 {
                        let b = m.trailingZeroBitCount
                        m &= m &- 1
                        canvas.plot(px + glyphs.bitX[b], py + glyphs.bitY[b], 1)
                    }
                } else {
                    let s = since[i]
                    if s > 0, s <= pollenSpan[i] { canvas.plot(px + Int(pollenX[i]), py + Int(pollenY[i]), 1) }
                }
            }
        }
        if flight != .away {
            let phase = time * 3.2 + Noise.smooth(time * 0.7, seed: flutterSeed) * 0.8
            butterflySprite.draw(position: ButterflySprite.position(phase: phase), center: butterfly, into: canvas)
        }
    }

    /// The pond's glints: dashes drifting along every third row, thinning toward the waterline. While a
    /// dissolve plays, `switched` says which side of each cell's moment this pond shows on (nil: always).
    private func drawWater(_ pond: GardenLayout.Pond, into canvas: Canvas, switched: Bool?, elapsed: Float) {
        let c = Double(cell)
        let x0 = max(0, Int(Double(originX) + (pond.cx - pond.rx) * c) - 1)
        let x1 = min(size.width, Int(Double(originX) + (pond.cx + pond.rx) * c) + 2)
        let y0 = max(0, Int(Double(originY) + (pond.cy - pond.ry) * c) - 1)
        let y1 = min(size.height, Int(Double(originY) + (pond.cy + pond.ry) * c) + 2)
        guard x0 < x1, y0 < y1 else { return }
        let irx = 1 / (pond.rx * c), iry = 1 / (pond.ry * c)
        let ccx = Double(originX) + pond.cx * c, ccy = Double(originY) + pond.cy * c
        let w = LifeGarden.glintW
        for y in y0..<y1 {
            guard y % 4 == 0 else { continue }
            let ty = (y / 4) % LifeGarden.glintRows
            let dy = (Double(y) + 0.5 - ccy) * iry
            let dy2 = dy * dy
            guard dy2 < 1 else { continue }
            let drift = Int((time * glintSpeed[ty] + glintPhase[ty] + 2.5 * sin(time * 0.21 + Double(ty))).rounded(.down))
            let row = ty * w
            let cyCell = (y - originY) / cell
            for x in x0..<x1 {
                guard glintTile[row + ((x + drift) % w + w) % w] == 1 else { continue }
                let dx = (Double(x) + 0.5 - ccx) * irx
                let r2 = dx * dx + dy2
                guard r2 < 1 else { continue }
                // Fewer glints near the bank, and the bank itself drawn by the glints' ends.
                if r2 > 0.55, Noise.hash(x, y, 77) > (1 - r2) / 0.45 { continue }
                if let switched {
                    let cx = (x - originX) / cell
                    guard cx >= 0, cx < cols, cyCell >= 0, cyCell < rows else { continue }
                    if (elapsed >= gate[cyCell * cols + cx]) != switched { continue }
                }
                canvas.plot(x, y, 1)
            }
        }
    }

    /// The hedges rustle: every other pixel of a run, lit where a slow noise along it is high, so the
    /// dots come and go and no pixel holds its light.
    private func drawHedges(_ runs: [Hedge], parity: Int, into canvas: Canvas, switched: Bool?, elapsed: Float) {
        let t = time * 0.07
        for h in runs {
            if let switched, (elapsed >= gate[Int(h.cellIndex)]) != switched { continue }
            let x0 = Int(h.x), y0 = Int(h.y)
            for k in 0..<Int(h.length) {
                let x = h.horizontal ? x0 + k : x0, y = h.horizontal ? y0 : y0 + k
                guard (x + y + parity) & 1 == 0 else { continue }
                let along = h.horizontal ? Double(x) * 0.28 + Double(y) * 0.013 : Double(y) * 0.28 + Double(x) * 0.013 + 300
                if Noise.smooth(along, t, seed: hedgeSeed) > 0.54 { canvas.plot(x, y, 1) }
            }
        }
    }

    /// Rings spreading on the water, thinning as they go (and kept to the pond).
    private func drawRipples(into canvas: Canvas) {
        let pond = layout.pond, c = Double(cell)
        let ccx = Double(originX) + pond.cx * c, ccy = Double(originY) + pond.cy * c
        let irx = 1 / (pond.rx * c), iry = 1 / (pond.ry * c)
        for r in ripples {
            let t = r.age / r.life
            let radius = 1.5 + r.reach * (1 - (1 - t) * (1 - t))
            let v = r.strength * Float(1 - t) * 1.1
            let steps = max(12, Int(2 * .pi * radius * 1.4))
            for k in 0..<steps {
                let a = Double(k) / Double(steps) * 2 * .pi
                let x = r.x + radius * cos(a), y = r.y + radius * sin(a) * 0.8
                let dx = (x - ccx) * irx, dy = (y - ccy) * iry
                guard dx * dx + dy * dy < 1 else { continue }
                canvas.plot(ifloor(x), ifloor(y), min(1, v), .lighten)
            }
        }
    }

    // MARK: For the tests

    /// An empty garden with the clock running and nothing pending.
    func clearGarden() {
        field.clear()
        level.update(repeating: 0)
        shown.update(repeating: 0)
        delay.update(repeating: 0)
        hold = 0
        quietGenerations = 0
        barrenGenerations = 0
        ripples.removeAll()
        graces.removeAll()
        puffer = nil
    }
}
