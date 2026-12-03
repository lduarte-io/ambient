import Foundation

// SCENE `bonsai` — hers. A bonsai grown from characters, in colour, on a character grid (a 5×7 font
// drawn in code, one glyph to a 6×8 cell). The trunk and branches are runs of / \ | _ ~ in bark browns,
// lit from the upper left; inside the thick wood the bark is lines of this package's own Swift, creeping
// up the trunk (and out along the big branches) like sap. Leaves are pads of & * @ % that shimmer, sway in
// the wind and turn with a slow year: blossom pinks in spring, greens through summer, reds and golds in
// autumn as they fall, a bare winter with snow. The tree grows by a real branching process (tips extend,
// side shoots break, the wood thickens under the foliage it carries); now and then unseen shears prune a
// branch, its glyphs fall and scatter on the soil, and the stub grows back another way. A small bird
// visits now and then. A glazed pot on a stand, on a dark ground. The pointer is a pair of shears: it
// shows the branch it would take, and a click cuts it. Nothing loops.
//
// The files: `Bonsai.swift` (state, the clock, the pointer), `BonsaiTree.swift` (growth, wood, pruning),
// `BonsaiFoliage.swift` (pads, leaves, the year, everything that falls), `BonsaiBird.swift` (the
// visitor), `BonsaiDraw.swift` (the picture), `BonsaiFont.swift` (the font), `BonsaiSource.swift` (the
// lines of Swift).

struct BonsaiLimb {
    var alive = false
    var parent = -1
    /// The node of the parent this limb grows from.
    var parentNode = 0
    /// 0 the trunk, 1 a primary branch, 2 a secondary, 3 a twig.
    var depth = 0
    /// +1 grows out to the right, -1 to the left.
    var side = 1.0
    /// A back branch: its pad hangs behind the wood, in shade.
    var back = false
    /// The limb's centre line at rest (no wind), one node every `Bonsai.ds` pixels.
    var nodes: [Vec2] = []
    /// The wood's radius at each node, in pixels. It only ever thickens.
    var rad: [Float] = []
    /// Growth not yet spent on a whole node.
    var carry = 0.0
    /// The node count this limb is growing toward.
    var target = 0
    var growing = false
    /// The node count at which the next side shoot breaks, and which way it goes (+1 up, -1 forward).
    var nextShoot = Int.max
    var shootFlip = 1.0
    var shootGap = 6
    /// Where on the stream of Swift this limb's sap starts.
    var lineBase = 0
    /// When a cut limb starts growing again; negative = not waiting.
    var regrowAt = -1.0
    /// The cut end shows until it grows again.
    var scar = false
    /// The curve, in the limb's own frame (0 = straight out, negative = up): the heading runs
    /// a0 → a1 → a2 over `curveLen` nodes from `curveStart`, with a wobble.
    var a0 = 0.0, a1 = 0.0, a2 = 0.0, wobble = 0.0, wobbleSeed = 0.0
    var curveStart = 0, curveLen = 1
    /// The leaf pad at the tip: how grown (0…1), its half-width and half-height in pixels.
    var padGrow = 0.0
    var padRX = 0.0, padRY = 0.0
    var leafCount = 0

    mutating func reset() {
        let n = nodes, r = rad
        self = BonsaiLimb()
        nodes = n; rad = r
        nodes.removeAll(keepingCapacity: true)
        rad.removeAll(keepingCapacity: true)
    }
}

struct BonsaiLeaf {
    /// The cell, relative to the pad's heart.
    var dx: Int8 = 0
    var dy: Int8 = 0
    /// 0 at the pad's heart … 1 at its rim: a pad fills from the inside out.
    var order: Float = 0
    /// The leaf hangs on while the year's density is above this.
    var keep: Float = 0
    var hash: UInt32 = 0
    var on = false
    var born: Float = -100
}

/// Something small in the air or on the ground: a shed leaf, a glyph of pruned wood, a snowflake, a petal.
struct BonsaiMote {
    enum Kind: UInt8 { case leaf, bark, snow, petal }
    var x: Float = 0, y: Float = 0, vx: Float = 0, vy: Float = 0
    var glyph: UInt8 = 0
    var kind = Kind.leaf
    var resting = false
    var color: UInt32 = 0
    /// Falling: a delay before it lets go. Resting: seconds left before it is gone.
    var life: Float = 0
    var phase: Float = 0
    /// Its own pace: how fast this leaf falls and how wide it flutters.
    var pace: Float = 1
}

/// The glint of the shears where a cut was made.
struct BonsaiGlint {
    var x = 0.0, y = 0.0
    var age = 10.0
}

public final class Bonsai: AmbientScene {
    public static let name = "bonsai"
    public static let summary = "A bonsai grown from characters: Swift for sap, seasons, unseen shears, regrowth"
    public static let isColor = true
    public static let group = SceneGroup.seasons

    static let maxLimbs = 72
    static let leavesPerPad = 56
    static let maxMotes = 760
    /// Pixels between a limb's nodes.
    static let ds = 3.0
    /// One year, in seconds.
    static let yearSeconds = 600.0
    /// Rows of code a second up the trunk; characters a second out along a branch.
    static let sapRate = 0.33
    static let flowRate = 0.9
    static let cw = 6, ch = 8

    let size: PixelSize
    let W: Double, H: Double
    /// Scene pixels per design pixel (designed at 373 rows).
    let u: Double
    var rng: SplitMix64
    let noiseSeed: UInt64
    let font: UnsafeMutablePointer<UInt8>

    // The grid: `cols` × `rows` cells of 6 × 8 pixels, the first at (ox, oy).
    let cols: Int, rows: Int, ox: Int, oy: Int

    var time = 0.0
    /// The year's phase, 0 ..< 1: 0 late winter, 0.1 blossom, 0.35 high summer, 0.6 the turn, 0.85 winter.
    var year: Double
    var sap = 0.0
    var flow = 0.0
    var gust = 0.0
    var windBase = 0.0, windAmp = 0.0, windT = 0.0
    /// Settled snow, 0…1: it builds while it snows in winter and melts in spring.
    var snowCover = 0.0
    var snowing = 0.0
    /// This tree's autumn: mostly reds (a maple) or mostly golds.
    var autumnRed: Double

    // The composition.
    let soilRow: Int
    /// The soil's surface, and where the trunk is planted (a little under it).
    let soilY: Double, trunkBaseY: Double
    /// The pot's rim, in cells (inclusive), and its body rows below the soil.
    let potL: Int, potR: Int
    let slabL: Int, slabR: Int, slabRow: Int, tableRow: Int
    let glaze: Int
    let baseX: Double
    let treeH: Double
    let trunkNodes: Int
    let wantPrimaries: Int
    /// How many limbs this tree likes to carry.
    let wantLimbs: Int

    // The trunk's line (see `trunkX`): re-drawn whenever the leader is cut and grows again.
    var trunkCurl = 1.0, trunkA = 0.0, trunkF = 1.0, trunkPhase = 0.0, trunkLean = 0.0, trunkOffX = 0.0
    var trunkSeed: UInt64 = 0
    /// Where the trunk's primary branches break, in order.
    var plan: [(node: Int, side: Double, back: Bool)] = []
    var planNext = 0

    var limbs: [BonsaiLimb]
    var leaves: [BonsaiLeaf]
    var motes: [BonsaiMote]
    var moteCount = 0
    var mass: [Double]
    var scratch: [Double]
    var doomed: [Bool]
    var glints = [BonsaiGlint](repeating: BonsaiGlint(), count: 6)
    /// The limbs a click would take with it (for the draw pass).
    var aimMark = [Bool](repeating: false, count: Bonsai.maxLimbs)
    var aimMarked = false

    // The wood, rasterized to the grid (rebuilt when the tree changes).
    var cellLimb: [Int16]
    var cellNode: [Int16]
    var cellR: [Float]
    /// How far inside its wood a cell's centre lies, in pixels.
    var cellIn: [Float]
    var cellGlyph: [UInt8]
    var cellShade: [UInt8]
    var woodCells: [Int32] = []
    /// The leftmost code column of the trunk in each row (-1: none).
    var rowAnchor: [Int16]
    /// The trunk's foot on the soil (its first and last cell just above it), and how far its surface roots
    /// run out each way, in cells.
    var footL = -1, footR = -1
    let rootL: Int, rootR: Int
    var woodDirty = true
    // Per frame: which leaf shows in each cell (-1 none), front and back.
    var leafFront: [Int32]
    var leafBack: [Int32]
    var swayCol: [Double]
    var swayRow: [Double]
    /// The still part of the picture (the wall, the table, the stand, the pot).
    var backdrop: [UInt32]
    var backdropBuilt = false

    var radiiTimer = 0.0, leafTimer = 0.0, budTimer = 4.0
    var nextPrune: Double
    var nextHardPrune: Double
    var cutsQueued = 0
    var cutTimer = 0.0
    var skyCarry = 0.0
    var pregrowing = false
    /// How many cuts have been made (automatic and clicked).
    var pruneCount = 0

    /// The visiting bird (its own dice).
    var bird: BonsaiBird

    var pointer: Vec2?
    var snip = 0.0
    /// What a click would cut now: the limb and the node it is cut at.
    var aim: (limb: Int, node: Int)?

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `SeasonalScene`'s door: the tree its seed grows, opening at `year` of its own year (0 late winter; nil:
    /// the seed's own). The bonsai keeps no day, so `day` is not read.
    convenience init(size: PixelSize, seed: UInt64, year: Double?, day: Double?) {
        self.init(size: size, seed: seed, growAhead: nil, year: year)
    }

    /// `growAhead`: how many seconds of growth the tree has behind it when it opens (nil: a few minutes,
    /// the scene's own choice; 0: a bare young trunk, for the tests that watch it grow). `year`: where in its
    /// year it opens (nil: the seed's own), placed before the tree is grown, since its leaves follow the year.
    init(size: PixelSize, seed: UInt64, growAhead: Double?, year placed: Double? = nil) {
        self.size = size
        W = Double(size.width)
        H = Double(size.height)
        u = Double(size.height) / 373
        rng = SplitMix64(seed: seed)
        noiseSeed = rng.next()
        font = BonsaiFont.makeRows()

        cols = size.width / Bonsai.cw
        rows = size.height / Bonsai.ch
        ox = (size.width - cols * Bonsai.cw) / 2
        oy = (size.height - rows * Bonsai.ch) / 2

        soilRow = Int((Double(rows) * 0.775).rounded())
        soilY = Double(oy + soilRow * Bonsai.ch) + 3
        trunkBaseY = soilY + 5
        let potX = (W * (0.5 + rng.range(-0.025, 0.025)))
        let potHalfCells = max(9, Int((W * rng.range(0.18, 0.21) / Double(Bonsai.cw)).rounded()))
        let potC = Int(((potX - Double(ox)) / Double(Bonsai.cw)).rounded(.down))
        potL = potC - potHalfCells
        potR = potC + potHalfCells
        slabRow = soilRow + 4
        slabL = potL - 3
        slabR = potR + 3
        tableRow = slabRow + 1
        glaze = rng.int(0, 3)
        let curl = rng.chance(0.5) ? 1.0 : -1.0
        baseX = potX - curl * rng.range(0.12, 0.3) * Double(potHalfCells * Bonsai.cw)
        treeH = soilY - H * rng.range(0.17, 0.21)
        trunkNodes = Int(treeH / (Bonsai.ds * 0.92))
        wantPrimaries = rng.int(5, 7)
        wantLimbs = rng.int(38, 52)
        rootL = rng.int(2, 5)
        rootR = rng.int(2, 5)
        let drawn = rng.unit() // the seed's own point, drawn whether or not one is placed
        year = placed.map { $0 - $0.rounded(.down) } ?? drawn
        autumnRed = rng.range(0.2, 0.85)
        nextPrune = rng.range(55, 95)
        nextHardPrune = rng.range(14, 22) * 60

        limbs = (0..<Bonsai.maxLimbs).map { _ in
            var l = BonsaiLimb()
            l.nodes.reserveCapacity(128)
            l.rad.reserveCapacity(128)
            return l
        }
        leaves = [BonsaiLeaf](repeating: BonsaiLeaf(), count: Bonsai.maxLimbs * Bonsai.leavesPerPad)
        motes = [BonsaiMote](repeating: BonsaiMote(), count: Bonsai.maxMotes)
        mass = [Double](repeating: 0, count: Bonsai.maxLimbs)
        scratch = [Double](repeating: 0, count: 512)
        doomed = [Bool](repeating: false, count: Bonsai.maxLimbs)
        let cells = cols * rows
        cellLimb = [Int16](repeating: -1, count: cells)
        cellNode = [Int16](repeating: 0, count: cells)
        cellR = [Float](repeating: 0, count: cells)
        cellIn = [Float](repeating: 0, count: cells)
        cellGlyph = [UInt8](repeating: 0, count: cells)
        cellShade = [UInt8](repeating: 0, count: cells)
        woodCells.reserveCapacity(cells)
        rowAnchor = [Int16](repeating: -1, count: rows + 2)
        leafFront = [Int32](repeating: -1, count: cells)
        leafBack = [Int32](repeating: -1, count: cells)
        swayCol = [Double](repeating: 0, count: cols)
        swayRow = [Double](repeating: 0, count: rows)
        backdrop = [UInt32](repeating: 0xFF00_0000, count: size.count)
        plan.reserveCapacity(16)
        bird = BonsaiBird(rng: SplitMix64(seed: rng.next() ^ 0xB12D_5EED))
        bird.timer = bird.rng.range(20, 90)

        plantTrunk(curl: curl)
        // It opens as a tree already some years in the pot: the same growth, run ahead.
        pregrowing = true
        let chosen = rng.range(170, 300)
        let ahead = growAhead ?? chosen
        let wantOpen = growAhead == nil ? 3 : 0
        var grown = 0.0
        var tick = 0
        while grown < ahead || primaryCount() < wantOpen {
            growTree(0.25, vigor: 1)
            tick += 1
            if tick % 4 == 0 { thicken(1.0) }
            tickLeaves()
            grown += 0.25
            if grown > 600 { break }
        }
        thicken(1.0)
        pregrowing = false
        snowCover = Bonsai.density(year) < 0.01 && year > 0.8 ? 0.4 : 0
        updateWind()
    }

    deinit {
        font.deallocate()
    }

    // MARK: The clock

    public func update(dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        time += dt
        year += dt / Bonsai.yearSeconds
        if year >= 1 { year -= 1 }
        sap += dt * Bonsai.sapRate
        flow += dt * Bonsai.flowRate
        updateWind()

        growTree(dt, vigor: seasonVigor)
        radiiTimer += dt
        if radiiTimer >= 0.3 {
            thicken(radiiTimer)
            radiiTimer = 0
        }
        leafTimer += dt
        if leafTimer >= 0.25 {
            leafTimer = 0
            tickLeaves()
        }
        budTimer -= dt
        if budTimer <= 0 {
            budTimer = rng.range(5, 11)
            bud()
        }

        // The unseen shears: a light trim now and then, and a hard pruning every quarter of an hour or so.
        if time >= nextPrune {
            nextPrune = time + rng.range(50, 110)
            autoPrune(hard: false, allowTrunk: false)
        }
        if time >= nextHardPrune {
            nextHardPrune = time + rng.range(14, 22) * 60
            cutsQueued = rng.int(3, 5)
            cutTimer = 0
        }
        if cutsQueued > 0 {
            cutTimer -= dt
            if cutTimer <= 0 {
                cutTimer = rng.range(0.6, 1.3)
                autoPrune(hard: true, allowTrunk: cutsQueued == 1 && rng.chance(0.6))
                cutsQueued -= 1
            }
        }

        updateSky(dt)
        updateMotes(dt)
        updateBird(dt)
        for i in glints.indices { glints[i].age += dt }
        snip = max(0, snip - dt)
        if let p = pointer { aim = nearestCut(to: p) }
    }

    func updateWind() {
        gust = pow(Noise.smooth(time * 0.045, seed: noiseSeed &+ 3), 2.2)
        windT = time * 0.33
        windAmp = (0.9 + 3.0 * gust) * u
        windBase = Noise.wander(time * 0.021, seed: noiseSeed &+ 4) * 2.0 * gust * u
    }

    /// How far the wind pushes a point sideways, in pixels: nothing at the soil, most at the crown.
    @inline(__always)
    func sway(_ x: Double, _ y: Double) -> Double {
        let h = (soilY - y) / treeH
        if h <= 0 { return 0 }
        let w = Noise.wander(windT - x * 0.006, seed: noiseSeed)
        return (windBase + w * windAmp) * h * h.squareRoot()
    }

    // MARK: The pointer (a pair of shears: it shows where it would cut, and a click cuts)

    public func pointerMoved(x: Double, y: Double) {
        pointer = Vec2(x, y)
        aim = nearestCut(to: Vec2(x, y))
    }

    public func pointerLeft() {
        pointer = nil
        aim = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        let p = Vec2(x, y)
        pointer = p
        snip = 0.35
        startleBird(at: p)
        guard let cut = nearestCut(to: p) else { return }
        prune(limb: cut.limb, node: cut.node)
        aim = nil
    }
}

@inline(__always)
func bonsaiMod(_ a: Int, _ n: Int) -> Int {
    let r = a % n
    return r < 0 ? r + n : r
}

@inline(__always)
func bonsaiHash(_ a: Int, _ b: Int) -> UInt32 {
    var h = UInt32(truncatingIfNeeded: a) &* 0x9E37_79B1
    h ^= UInt32(truncatingIfNeeded: b) &* 0x85EB_CA6B
    h ^= h >> 15
    h = h &* 0x2C1B_3C6D
    h ^= h >> 13
    return h
}

/// Its year, as the rebuild and the web read it (SceneYear.swift); it keeps no day.
extension Bonsai: SeasonalScene {
    var sceneYear: Double { year }
    var sceneDay: Double? { nil }
}
