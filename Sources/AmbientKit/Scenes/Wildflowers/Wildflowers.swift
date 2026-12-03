import Foundation

// SCENE `wildflowers` — a Colorado wildflower bed grown from characters, through a year of twenty minutes.
//
// STATUS (kept current in every commit, so a fresh agent can adopt the branch cold)
//   DESIGN  A 6×8 character grid (the bonsai's 5×7 font). A strip of soil along the bottom — a surface
//           row of . , : ; ~ _ and pebbles over strata of this scene's own Swift, creeping — and above it
//           the air where plants grow, before a Colorado range (peaks, snowfields down to a snow line
//           that moves with the year, a band of spruce). Every plant is a row in `plants`: a seed, then a
//           sprout (, then '), a stem that climbs a glyph at a time (| / \ ( ) and Y at a fork), leaves,
//           a bud (o), a bloom written as rows of characters in `WildflowersSpecies`, a seed head (% then
//           :), a dry stalk that stands through the snow and crumbles in spring. Seeds let go in autumn,
//           drift, and sow next year's bed where they land. The year, the day, the snow, the rain and the
//           storms are pure functions of the accumulated `dt` (`readClock`, `WildflowersWeather.swift`).
//   STATE   Adopted from the first implementer (`notes/vx-1035/wildflowers-handoff.md` is the record).
//           Every season looked at, at noon and at night, at 245×160, 576×373 and 864×559; the tests
//           green; bench about 0.13 ms a frame (0.2 at 16×), 0.006 ms an update; burn-in 30% worst.
//   NEXT    See the handoff's last section: what is left is polish, not function.
//
// The files: `Wildflowers.swift` (state, the clock, the pointer), `WildflowersSpecies.swift` (the
// flowers), `WildflowersPlants.swift` (a plant's life, sowing, making room), `WildflowersMotes.swift`
// (seeds, petals and leaves in the air), `WildflowersWeather.swift` (the year's weather and the day),
// `WildflowersVisitors.swift` (bees, a butterfly, a hummingbird, a ladybird, a goldfinch, a rabbit, a
// worm, a web) and `WildflowersVisitorsDraw.swift` (how they look), `WildflowersGeese.swift` (the
// skeins of spring and autumn), `WildflowersDraw.swift` (the bed), `WildflowersSky.swift` (the sky, the
// range and what falls from the sky), `WildflowersInk.swift` (the palette), `WildflowersFont.swift` (the
// font), `WildflowersSource.swift` (the lines of Swift in the soil).

public final class Wildflowers: AmbientScene {
    public static let name = "wildflowers"
    public static let summary = "A wildflower bed grown from characters through a Colorado year; a click plants a seed"
    public static let isColor = true
    public static let group = SceneGroup.seasons
    public static let title = "Wildflowers"

    typealias Ink = WildflowersInk
    typealias Plant = WildflowersPlant
    typealias Mote = WildflowersMote

    /// One year and one day, in seconds of the scene's own time.
    static let yearSeconds = 1200.0
    static let daySeconds = 150.0
    static let cw = 6, ch = 8
    static let maxMotes = 384
    static let species = WildflowersSpecies.all

    let size: PixelSize
    let W: Double, H: Double
    /// Scene pixels per design pixel (designed at 373 rows).
    let u: Double
    // The grid: `cols` × `rows` cells of 6 × 8 pixels, the first at (ox, oy).
    let cols: Int, rows: Int, ox: Int, oy: Int
    /// The soil's rows, and the first of them (its surface).
    let soilRows: Int, groundRow: Int
    /// The top of the soil, in pixels.
    let groundY: Double
    /// Rows of stem per row of a species' stated height: plants are shorter on a smaller grid.
    let unit: Double
    /// How many plants the bed likes to carry, and the most it ever holds (seeds included).
    let wantPlants: Int, capPlants: Int
    var rng: SplitMix64
    let noiseSeed: UInt64
    let font: UnsafeMutablePointer<UInt8>
    /// This frame's inks: the near table, then the far one.
    let inks: UnsafeMutablePointer<UInt32>
    static let inkCount = WildflowersInk.allCases.count

    // MARK: The clock — everything below follows from `clock` alone

    /// The scene's own seconds: the sum of every `dt`.
    var clock = 0.0
    let yearStart: Double
    var dayStart: Double
    /// The year's phase, 0 ..< 1: spring from 0, summer from 0.25, autumn from 0.5, winter from 0.75.
    var year = 0.0
    var yearIndex = 0
    var lastYearIndex = 0
    /// The day's phase, 0 ..< 1: 0.5 is noon.
    var day = 0.0

    // The weather now (read from the clock in `readWeather`).
    var light = 1.0, snowCover = 0.0, snowing = 0.0, rain = 0.0, storm = 0.0, overcast = 0.0, frost = 0.0
    var rainbow = 0.0
    /// How wet the soil is (it soaks while it rains and dries after), and the lightning's light.
    var wet = 0.0, flash = 0.0
    var boltTimer = 3.0
    var bolt = [Int16](repeating: 0, count: 64)
    var boltCount = 0
    var strikes = 0

    var gust = 0.0, windBase = 0.0, windAmp = 0.0, windT = 0.0

    // MARK: The bed

    var plants: [Plant]
    var motes: [Mote]
    var moteCount = 0
    /// How much the bed favours each species: every bed has its own.
    var favour: [Double]
    /// Counted: seeds sown by clicks, blooms picked, plants that withered to make room.
    var sownCount = 0, pickedCount = 0, witheredCount = 0
    var fastForward = false
    /// Stem offsets for the plant being drawn.
    var offs = [Int](repeating: 0, count: 72)
    /// The far ridge, and the forested foothills in front of it: their heights in rows at each column.
    var ridge: [Int8]
    var hills: [Int8]
    var visitors = WildflowersVisitors()

    var pointer: Vec2?
    var pointerWas = Vec2.zero
    var pointerSpeed = 0.0, pointerDir = 1.0

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `year`: where in the year the scene opens, and `day` where in its day (0.5 noon); nil: the seed's own
    /// choice. The bed is grown up to that moment by the same rules it lives by afterwards. `SeasonalScene`'s
    /// door.
    init(size: PixelSize, seed: UInt64, year startYear: Double?, day startDay: Double? = nil) {
        self.size = size
        W = Double(size.width)
        H = Double(size.height)
        u = max(0.2, Double(size.height) / 373)
        rng = SplitMix64(seed: seed)
        noiseSeed = rng.next()
        font = WildflowersFont.makeRows()
        inks = .allocate(capacity: Wildflowers.inkCount * 2)
        inks.initialize(repeating: 0xFF00_0000, count: Wildflowers.inkCount * 2)

        cols = max(1, size.width / Wildflowers.cw)
        rows = max(1, size.height / Wildflowers.ch)
        ox = (size.width - cols * Wildflowers.cw) / 2
        oy = max(0, size.height - rows * Wildflowers.ch)
        soilRows = clamp(Int((Double(rows) * 0.12).rounded()), 1, 10)
        groundRow = max(0, rows - soilRows)
        groundY = Double(oy + groundRow * Wildflowers.ch)
        unit = max(0.12, Double(groundRow) / 26)
        wantPlants = clamp(Int(Double(cols) * 0.44), 3, 64)
        capPlants = clamp(cols * 3 / 2, 12, 160)

        let chosen = rng.unit()
        yearStart = startYear.map { $0 - $0.rounded(.down) } ?? chosen
        let drawnDay = rng.unit() // the seed's own, drawn whether or not a day is placed
        dayStart = startDay.map { $0 - $0.rounded(.down) } ?? drawnDay
        plants = [Plant](repeating: Plant(), count: capPlants)
        motes = [Mote](repeating: Mote(), count: Wildflowers.maxMotes)
        favour = Wildflowers.species.map { $0.share }
        for i in favour.indices { favour[i] *= rng.range(0.45, 1.7) }
        ridge = [Int8](repeating: 0, count: cols)
        hills = [Int8](repeating: 0, count: cols)
        visitors.rng = SplitMix64(seed: rng.next() ^ 0x5EED_B105)

        raiseRidge()
        // The bed as last autumn left it, then the year so far, lived quickly.
        clock = -yearStart * Wildflowers.yearSeconds
        readClock()
        seedBed()
        fastForward = true
        while clock < 0 {
            let step = min(0.5, -clock)
            clock += step
            if clock > -1e-9 { clock = 0 }
            readClock()
            readWeather(0)
            stepPlants(step)
        }
        fastForward = false
        clock = 0
        readClock()
        lastYearIndex = yearIndex
        readWeather(0)
        wet = rain > 0.2 ? 0.6 : 0
        updateWind()
    }

    deinit {
        font.deallocate()
        inks.deallocate()
    }

    /// The year and the day, from the accumulated time alone.
    func readClock() {
        let t = yearStart + clock / Wildflowers.yearSeconds
        let whole = t.rounded(.down)
        yearIndex = Int(whole)
        year = t - whole
        let d = dayStart + clock / Wildflowers.daySeconds
        day = d - d.rounded(.down)
    }

    public func update(dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        clock += dt
        readClock()
        if yearIndex != lastYearIndex {
            lastYearIndex = yearIndex
            topUpBed()
        }
        readWeather(dt)
        updateWind()
        stepPointer(dt)
        stepPlants(dt)
        stepMotes(dt)
        stepVisitors(dt)
    }

    // MARK: Wind — waves that cross the bed from the left

    func updateWind() {
        gust = pow(Noise.smooth(clock * 0.05, seed: noiseSeed &+ 3), 2.0)
        windT = clock * 0.45
        windAmp = (2.2 + 9.0 * gust + 7.0 * storm) * u
        windBase = Noise.wander(clock * 0.02, seed: noiseSeed &+ 4) * 3.0 * (gust + storm) * u
    }

    /// How far the wind pushes the top of a tall stem at `x`, in pixels.
    @inline(__always)
    func wind(_ x: Double) -> Double {
        windBase + Noise.wander(windT - x * 0.012, seed: noiseSeed) * windAmp
    }

    // MARK: The pointer — a breeze through the stems; a click plants a seed or picks a bloom

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(x, y)
        if pointer == nil { pointerWas = p }
        pointer = p
    }

    public func pointerLeft() {
        pointer = nil
        pointerSpeed = 0
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, W - 1), clamp(y, 0, H - 1))
        pointer = p
        if let i = bloomUnder(p) {
            pick(i)
        } else {
            plantSeed(at: p)
        }
    }

    /// The breeze: stems near the pointer lean away from it, harder the faster it passes, and spring back.
    func stepPointer(_ dt: Double) {
        if let p = pointer {
            let v = (p - pointerWas) * (1 / max(dt, 1e-3))
            pointerSpeed += (min(400, v.length) - pointerSpeed) * approach(dt, 0.25)
            if abs(v.x) > 4 { pointerDir = v.x > 0 ? 1 : -1 }
            pointerWas = p
        } else {
            pointerSpeed *= 1 - approach(dt, 0.4)
        }
        let reach = 46 * u
        let strength = (5 + 9 * min(1, pointerSpeed / 120)) * u
        for i in 0..<capPlants where plants[i].live && plants[i].sprouted {
            var want = 0.0
            if let p = pointer, p.y < groundY + 8 {
                let dx = plants[i].x - p.x
                let top = groundY - Double(plants[i].tall + 2) * Double(Wildflowers.ch)
                if abs(dx) < reach, p.y > top - 14 * u {
                    want = (dx >= 0 ? 1 : -1) * (1 - abs(dx) / reach) * strength
                }
            }
            // A damped spring: it leans away, and when the breeze has passed it swings back.
            let a = (want - plants[i].push) * 42 - plants[i].pushV * 5.5
            plants[i].pushV += a * dt
            plants[i].push = clamp(plants[i].push + plants[i].pushV * dt, -24 * u, 24 * u)
        }
    }
}

@inline(__always)
func wildflowersHash(_ a: Int, _ b: Int) -> UInt32 {
    var h = UInt32(truncatingIfNeeded: a) &* 0x9E37_79B1
    h ^= UInt32(truncatingIfNeeded: b) &* 0x85EB_CA6B
    h ^= h >> 15
    h = h &* 0x2C1B_3C6D
    h ^= h >> 13
    return h
}

@inline(__always)
func wildflowersMod(_ a: Int, _ n: Int) -> Int {
    let r = a % n
    return r < 0 ? r + n : r
}

/// Its year and its day, as the rebuild reads them (SceneYear.swift).
extension Wildflowers: SeasonalScene {
    var sceneYear: Double { year }
    var sceneDay: Double? { day }
}
