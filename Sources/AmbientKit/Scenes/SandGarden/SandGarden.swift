import Foundation

// SCENE 9 — the zen sand garden, overhead, by moonlight. Three stones in combed sand. An unseen rake
// smooths the sand, combs it in long lines (straight or waved), walks a set of rings around each stone,
// and rests while the grooves soften; then it begins again, at another angle. The rake is never drawn,
// only the sand it shoves: a crescent ahead of each cutting tine, a ragged berm ahead of the board. A
// maple leaf lands now and then and the rake combs around it. The pointer carries a pale pebble over the
// sand (the cursor's stand-in, its shadow beneath it); a click sets it down, and the rake rings it on its
// next pass; old pebbles are lifted away, and the rake combs over the place where one lay. Now and then a
// big stone is lifted and set down elsewhere.
//
// However fast the hand (VX-1035): a click that cannot be set down at once (a few pebbles are already in
// the air) waits its turn and lands as soon as it can, the newest waiting clicks winning; no more than
// four pebbles ever rest at once, the oldest lifting to make room; and where the rings of near stones
// meet, the rake walks them as one field, so rings round neighbours merge into shared outer rings and
// never run through another stone.
//
// It is mostly dark: fine lines of moonlight on the grooves, soft shadows behind them, sparse grain.
// Raked sand is nearly still, so the stillness is made of slow movement (the burn-in rule): the comb
// creeps a groove's width every minute and a half, the low moon circles (so the lit arcs of every ring,
// each stone's lit side and its shadow all turn), a soft pool of brighter light wanders, the grains
// keep changing places, the grooves soften grain by grain, clouds cross, and the whole garden is raked
// afresh every six minutes or so.

public final class SandGarden: AmbientScene {
    public static let name = "sand-garden"
    public static let summary = "A zen sand garden: an unseen rake combs the sand, rings the stones, smooths it all and begins again"

    enum Stage { case smoothing, lines, rings, rest }

    /// The board's drag streaks run this many groove-phase pixels per pixel across its travel: a
    /// streak every few grooves' width.
    static let streak = 0.55
    /// At most this many pebbles lie on the sand; the next one set down lifts the oldest away.
    static let maxPebbles = 4
    /// At most this many pebbles are in the air at once (a flurry of clicks is one hand)…
    static let maxDescending = 4
    /// …and at most this many clicks wait to be set down: past it, the oldest waiting gives way.
    static let maxWaiting = 4
    /// At most this many lifted pebbles' places wait for the rake to comb over them.
    static let maxMends = 8

    let size: PixelSize
    let bounds: Vec2
    /// Scene pixels per design pixel (designed at 373 rows).
    let unit: Double
    var rng: SplitMix64
    var pebbleRNG: SplitMix64
    let noiseSeed: UInt64
    var time = 0.0

    let sand: Sand
    var shading = Shading()
    var lightAngle: Double
    let lightTurn: Double
    let poolOrigin: Vec2
    var drift = 0.0
    var gloom = 0.0
    var cloudsLeft = 0.0
    var nextCloud: Double
    var rowsOwed = 0.0
    var rowCursor = 0
    let rowStride: Int

    /// The comb's pitch: one groove every `period` pixels.
    let period: Double
    let rakeWidth: Double

    var stones: [Stone] = []
    var stoneIDs = 0
    /// Clicks waiting to be set down, oldest first.
    var waiting: [Vec2] = []
    /// Lifted pebbles whose places the rake has still to comb over.
    var mends: [Stone] = []
    /// When a pebble last came to rest.
    var lastLanding = -1e9
    var incoming: Stone?
    var incomingAt = 0.0

    var stage = Stage.lines
    var cycle = 1
    var stroke: Stroke?
    var pause = 0.0
    var restLeft = 0.0
    /// When the rings began this cycle.
    var ringsFrom = 0.0
    var band = 0
    var bandCount = 0
    var bandV0 = 0.0
    var pattern = LinePattern()
    var nextAngle = 0.0
    var boardCos = 1.0
    var boardSin = 0.0
    /// Where the rake's head last was.
    var head: Vec2

    var leaves: [FallenLeaf] = []
    let leafTile = LeafTile()
    var nextLeaf: Double
    var nextGust: Double
    var gustLeft = 0.0
    let prevailing: Double
    var wind: Vec2
    var specks: [Speck]
    var speckCursor = 0

    var pointerActive = false
    var pointerTarget = Vec2.zero
    /// The carried pebble's place: it trails the pointer a little.
    var hover = Vec2.zero
    var hoverPresence = 0.0
    var held: Stone?
    var heldDelay = 0.0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        bounds = Vec2(Double(size.width), Double(size.height))
        unit = Double(size.height) / 373
        rng = SplitMix64(seed: seed)
        pebbleRNG = SplitMix64(seed: seed ^ 0x9EB1_E5)
        noiseSeed = rng.next()
        period = max(3, 7.5 * unit)
        sand = Sand(size: size, period: period, seed: rng.next())
        rakeWidth = period * 7
        lightAngle = rng.range(0, 2 * .pi)
        lightTurn = (rng.chance(0.5) ? 1 : -1) * 2 * .pi / rng.range(560, 720)
        poolOrigin = Vec2(rng.range(0, 64), rng.range(0, 64))
        nextCloud = rng.range(120, 600)
        var stride = Int(Double(size.height) * 0.618) | 1
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        while gcd(stride, size.height) != 1 { stride += 2 }
        rowStride = stride
        head = Vec2(0, bounds.y / 2)
        nextLeaf = rng.range(60, 200)
        nextGust = rng.range(20, 60)
        prevailing = rng.range(0, 2 * .pi)
        wind = Vec2.angle(prevailing)
        specks = Array(repeating: Speck(), count: 64)
        refreshShading()

        // The sand as the board last left it.
        let a = rng.range(0, .pi), c = cos(a), s = sin(a)
        for y in 0..<size.height {
            for x in 0..<size.width {
                let i = y * size.width + x
                sand.amp[i] = Sand.smoothed
                sand.phase[i] = streakPhase(-(Double(x) + 0.5) * s + (Double(y) + 0.5) * c)
                sand.nx[i] = Float(-s); sand.ny[i] = Float(c)
            }
        }

        // Three stones, composed off-centre: large, middling, small.
        let flip = rng.chance(0.5)
        let places: [(ClosedRange<Double>, ClosedRange<Double>, ClosedRange<Double>)] = [
            (0.22...0.34, 0.42...0.60, 27...33), (0.64...0.76, 0.56...0.70, 19...23), (0.52...0.62, 0.20...0.30, 13...16),
        ]
        for (fx, fy, r) in places {
            let x = rng.range(fx.lowerBound, fx.upperBound), y = rng.range(fy.lowerBound, fy.upperBound)
            var st = makeStone(radius: rng.range(r.lowerBound, r.upperBound) * unit, pebble: false,
                               at: Vec2((flip ? 1 - x : x) * bounds.x, y * bounds.y))
            st.state = .resting
            st.altitude = 0
            bake(st)
            stones.append(st)
        }
        if rng.chance(0.55) { leaves.append(makeLeaf(resting: true)) }

        // The rake is already at work: some of the first comb is drawn.
        nextAngle = chooseAngle()
        beginLines()
        pause = 0.5
        let done = rng.int(1, max(1, bandCount / 2))
        for k in 0..<done {
            if let sw = makeSweep(k, board: false) { stamp(sw, from: sw.start, to: sw.end) }
        }
        band = done
        shadeRect(0, 0, size.width - 1, size.height - 1)
    }

    // MARK: Helpers

    /// `lo...hi` clipped to `0..<limit`; empty when nothing is left.
    @inline(__always)
    func span(_ lo: Int, _ hi: Int, _ limit: Int) -> Range<Int> {
        let a = max(0, lo), b = min(limit - 1, hi)
        return a <= b ? a..<(b + 1) : 0..<0
    }

    func refreshShading() {
        // The moon circles low, and slowly climbs and sinks between about 21° and 35°.
        let height = 0.36 + 0.22 * Noise.smooth(time / 400, seed: noiseSeed &+ 21)
        let dir = Vec2.angle(lightAngle)
        let flat = (1 - height * height).squareRoot()
        shading.toward = dir
        shading.lx = Float(dir.x * flat); shading.ly = Float(dir.y * flat); shading.lz = Float(height)
        shading.invFlat = Float(1 / flat)
        shading.drift = Float(drift)
        shading.grain = Float((time / 150).truncatingRemainder(dividingBy: 1))
        shading.scale = Float(256 / period)
        shading.gloom = Float(gloom)
        // The pool of light wanders on a slow, never-repeating course (about a pixel a second).
        shading.poolX = poolOrigin.x + time * 0.06 + 9 * Noise.smooth(time / 300, seed: noiseSeed &+ 31)
        shading.poolY = poolOrigin.y + time * 0.025 + 9 * Noise.smooth(time / 300, seed: noiseSeed &+ 32)
    }

    /// Re-shade a rectangle of the cached picture now (something there just changed).
    func shadeRect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        for y in span(y0, y1, sand.height) { sand.shadeRow(y, x0, x1, shading, stones, time: time) }
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        lightAngle = (lightAngle + lightTurn * dt).truncatingRemainder(dividingBy: 2 * .pi)
        drift = (drift + period / 95 * (0.75 + 0.5 * Noise.smooth(time * 0.013, seed: noiseSeed &+ 3)) * dt)
            .truncatingRemainder(dividingBy: period)
        if cloudsLeft > 0 {
            cloudsLeft -= dt
        } else {
            nextCloud -= dt
            if nextCloud <= 0 {
                cloudsLeft = rng.range(60, 140)
                nextCloud = rng.range(240, 720)
            }
        }
        gloom += ((cloudsLeft > 0 ? 1 : 0) - gloom) * approach(dt, 14)
        if gloom < 0.002, cloudsLeft <= 0 { gloom = 0 }
        refreshShading()

        updateStones(dt)
        updateRake(dt)
        updateLitter(dt)
        updatePointer(dt)

        // The slow refresh: a scattered share of the rows each step, every row about once a second. It
        // carries the creeping comb, the turning light and the changing grains, and ages the grooves (at
        // once; the shading waits for the next frame, `Sand.refresh`).
        rowsOwed += dt * Double(sand.height)
        let rows = min(Int(rowsOwed), sand.height)
        rowsOwed -= rowsOwed.rounded(.down)
        guard rows > 0 else { return }
        let moment = Sand.Moment(shading: shading, stones: stones, time: time)
        for _ in 0..<rows {
            sand.refresh(rowCursor, at: moment, soften: 1.0 / 170)
            rowCursor = (rowCursor + rowStride) % sand.height
        }
    }

    func updateStones(_ dt: Double) {
        if let inc = incoming, time >= incomingAt {
            stones.append(inc)
            incoming = nil
        }
        // A waiting click is set down as soon as there is room in the air.
        while !waiting.isEmpty, descendingPebbles < SandGarden.maxDescending {
            setDown(makePebble(at: .zero), at: waiting.removeFirst())
        }
        var landed = false
        for i in stones.indices {
            switch stones[i].state {
            case .descending:
                stones[i].altitude -= (stones[i].altitude > 1.05 ? 1.1 : 3.4) * dt
                if stones[i].altitude <= 0 {
                    stones[i].altitude = 0
                    stones[i].state = .resting
                    stones[i].landedAt = time
                    bake(stones[i])
                    landed = true
                    if stones[i].isPebble { lastLanding = time }
                    let r = stones[i].radius
                    for _ in 0..<(stones[i].isPebble ? 5 : 10) {
                        let d = Vec2.angle(rng.range(0, 2 * .pi))
                        spawnSpeck(at: stones[i].center + d * r, velocity: d * (rng.range(8, 20) * unit), life: rng.range(0.25, 0.5))
                    }
                }
            case .rising:
                stones[i].altitude += 1.3 * dt
            case .resting:
                if stones[i].isPebble, time - stones[i].landedAt > 540 { stones[i].leaving = true }
            }
        }
        stones.removeAll { $0.state == .rising && $0.altitude > 2.6 }
        if landed {
            // More than four pebbles on the sand: the oldest are lifted away at once (however many
            // landed together).
            while true {
                let pebbles = stones.indices.filter { stones[$0].isPebble && stones[$0].state == .resting }
                guard pebbles.count > SandGarden.maxPebbles,
                      let oldest = pebbles.min(by: { stones[$0].landedAt < stones[$1].landedAt }) else { break }
                lift(oldest)
            }
        }
    }

    var descendingPebbles: Int { stones.reduce(0) { $0 + ($1.isPebble && $1.state == .descending ? 1 : 0) } }

    /// A hand is still setting pebbles down: the rake waits for the flurry to end before it rings any
    /// (so it never starts rings round a pebble about to be lifted for a newer one).
    var handBusy: Bool { !waiting.isEmpty || descendingPebbles > 0 || time - lastLanding < 1.5 }

    func updatePointer(_ dt: Double) {
        if heldDelay > 0 { heldDelay -= dt }
        if pointerActive {
            hover += (pointerTarget - hover) * approach(dt, 0.07)
            if held == nil, heldDelay <= 0 { held = makePebble(at: hover) }
        }
        let want = pointerActive && held != nil ? 1.0 : 0.0
        hoverPresence += (want - hoverPresence) * approach(dt, want > 0 ? 0.15 : 0.45)
    }

    // MARK: The pointer (§3.1: the protocol's witnesses)

    /// The pointer carries a pebble over the garden, its shadow on the sand beneath it.
    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerTarget = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        if !pointerActive, hoverPresence < 0.05 { hover = pointerTarget }
        pointerActive = true
    }

    public func pointerLeft() {
        pointerActive = false
    }

    /// A click sets the pebble down. The rake rings it on its next pass. A flurry of clicks is one hand:
    /// no more than a few pebbles are in the air at once, and a click past that waits its turn.
    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        guard waiting.isEmpty, descendingPebbles < SandGarden.maxDescending else {
            waiting.append(p)
            if waiting.count > SandGarden.maxWaiting { waiting.removeFirst(waiting.count - SandGarden.maxWaiting) }
            return
        }
        setDown(held ?? makePebble(at: .zero), at: p, fromHand: hoverPresence > 0.3)
        held = nil
        heldDelay = 0.6
        hoverPresence = 0
    }

    /// A pebble starts down toward `p` — never onto another stone: it slides off to the nearest clear sand.
    func setDown(_ pebble: Stone, at p0: Vec2, fromHand: Bool = false) {
        var stone = pebble
        let m = stone.shape.maxRadius + 2
        stone.center = snapped(clearSpot(near: p0, radius: stone.shape.maxRadius, margin: m))
        stone.state = .descending
        stone.altitude = fromHand ? 1 : 1.8
        stones.append(stone)
    }

    /// The clear sand nearest `p0` for a stone of `radius`: slid off whatever it would land on, and if
    /// the stones crowd too close for that, the nearest clear place on widening circles.
    func clearSpot(near p0: Vec2, radius: Double, margin m: Double) -> Vec2 {
        func inside(_ p: Vec2) -> Vec2 { Vec2(clamp(p.x, m, bounds.x - m), clamp(p.y, m, bounds.y - m)) }
        func clear(_ p: Vec2) -> Bool {
            stones.allSatisfy { $0.state == .rising || $0.center.distance(to: p) >= $0.shape.maxRadius + radius + 0.99 }
        }
        var p = inside(p0)
        for _ in 0..<6 {
            for s in stones where s.state != .rising {
                let d = p - s.center
                let need = s.shape.maxRadius + radius + 1
                if d.length < need { p = s.center + (d.length > 1e-6 ? d.normalized : Vec2(1, 0)) * need }
            }
            p = inside(p)
            if clear(p) { return p }
        }
        let step = max(2, radius * 0.5)
        for ring in 1...60 {
            let r = Double(ring) * step
            let n = max(8, Int(2 * .pi * r / step))
            for k in 0..<n {
                let q = inside(p0 + Vec2.angle(Double(k) / Double(n) * 2 * .pi) * r)
                if clear(q) { return q }
            }
        }
        return p
    }

    // MARK: Draw

    public func draw(into canvas: Canvas) {
        guard canvas.width == sand.width, canvas.height == sand.height, let px = canvas.pixels.baseAddress else { return }
        sand.settleAll()
        px.update(from: sand.shade, count: size.count)
        for l in leaves where l.state != .falling { draw(l, into: canvas) }
        drawHead(into: canvas)
        drawSpecks(into: canvas)
        let away = shading.toward * -1
        for s in stones where s.state != .resting {
            let alt = s.altitude
            drawAloft(s, at: s.center, scale: 1 + 0.2 * min(alt, 1.6), coverage: Float(clamp(2.6 - alt, 0, 1)),
                      shadowOffset: away * (9 * unit * alt), into: canvas)
        }
        for l in leaves where l.state == .falling { draw(l, into: canvas) }
        if hoverPresence > 0.03, let held {
            drawAloft(held, at: hover + Vec2(0, sin(time * 1.7) * 0.7), scale: 1.2, coverage: Float(hoverPresence),
                      shadowOffset: away * (9 * unit), into: canvas)
        }
    }
}
