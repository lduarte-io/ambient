import Foundation

// life-clear's acts: what is set down on the field, where, and when. An act is a short list of exhibits —
// well-known patterns, each with room round it — set down a few at a time; the composer builds one for
// the field's size from the seed, mirrored or flipped at random so the same act never sits on the same
// pixels twice running. Everything here is counted in GENERATIONS, never seconds or frames, so the show
// is the same show at any speed.

struct ClearRect: Equatable {
    var x: Int, y: Int, w: Int, h: Int
    func grown(_ p: Int) -> ClearRect { ClearRect(x: x - p, y: y - p, w: w + 2 * p, h: h + 2 * p) }
    func intersects(_ o: ClearRect) -> Bool {
        x < o.x + o.w && o.x < x + w && y < o.y + o.h && o.y < y + h
    }
    func union(_ o: ClearRect) -> ClearRect {
        let x0 = min(x, o.x), y0 = min(y, o.y)
        return ClearRect(x: x0, y: y0, w: max(x + w, o.x + o.w) - x0, h: max(y + h, o.y + o.h) - y0)
    }
    func contains(_ px: Int, _ py: Int) -> Bool { px >= x && py >= y && px < x + w && py < y + h }
}

struct ClearExhibit: Equatable {
    var pattern: ClearPattern
    /// Top-left, in visible cells.
    var x: Int
    var y: Int
    /// Generations after the act began.
    var at: Int
    var rect: ClearRect { ClearRect(x: x, y: y, w: pattern.width, h: pattern.height) }
}

enum ClearActKind: Int, CaseIterable, Sendable {
    /// Gosper's gun streaming gliders across the field into an eater, with a pulsar and a
    /// pentadecathlon beating beside the stream and still lifes as furniture.
    case gun
    /// Oscillators of many periods, each keeping its own time.
    case clockwork
    /// The three spaceships crossing in lanes, both ways, between rows of still lifes.
    case fleet
    /// One tiny seed (the R-pentomino, or the acorn) left alone to grow into its long chaos.
    case methuselah
    /// The pufferfish crossing, laying its trail of blocks.
    case puffer
    /// Pairs of gliders set to collide, each pair making something different.
    case collisions
}

struct ClearAct: Equatable {
    var kind: ClearActKind
    var exhibits: [ClearExhibit]
    /// Shown at least this many generations, and at most `limit`.
    var hold: Int
    var limit: Int
}

struct ClearComposer {
    let cols: Int
    let rows: Int
    private var reserved: [ClearRect] = []
    private var exhibits: [ClearExhibit] = []

    init(cols: Int, rows: Int) {
        self.cols = cols
        self.rows = rows
    }

    /// The acts this field is big enough to stage.
    var repertoire: [ClearActKind] {
        var kinds: [ClearActKind] = [.clockwork, .methuselah, .collisions]
        if cols >= 52, rows >= 34 { kinds.append(.gun) }
        if cols >= 40, rows >= 30 { kinds.append(.fleet) }
        if cols >= 40, rows >= 26 { kinds.append(.puffer) }
        return kinds
    }

    mutating func compose(_ kind: ClearActKind, rng: inout SplitMix64) -> ClearAct {
        reserved.removeAll(keepingCapacity: true)
        exhibits.removeAll(keepingCapacity: true)
        var hold = 240, limit = 720
        switch kind {
        case .gun: (hold, limit) = gun(&rng)
        case .clockwork: (hold, limit) = clockwork(&rng)
        case .fleet: (hold, limit) = fleet(&rng)
        case .methuselah: (hold, limit) = methuselah(&rng)
        case .puffer: (hold, limit) = puffer(&rng)
        case .collisions: (hold, limit) = collisions(&rng)
        }
        // The same composition four ways.
        if rng.chance(0.5) { mirror() }
        if rng.chance(0.5) { flip() }
        exhibits.sort { $0.at < $1.at }
        return ClearAct(kind: kind, exhibits: exhibits, hold: hold, limit: limit)
    }

    // MARK: Laying out

    /// A whole number in `lo ... hi`; `lo` when the range is empty (a tiny field must never trap).
    private func pick(_ lo: Int, _ hi: Int, _ rng: inout SplitMix64) -> Int {
        hi > lo ? rng.int(lo, hi) : lo
    }

    private func fits(_ r: ClearRect, pad: Int) -> Bool {
        let g = r.grown(pad)
        guard r.x >= 2, r.y >= 2, r.x + r.w <= cols - 2, r.y + r.h <= rows - 2 else { return false }
        return !reserved.contains { $0.intersects(g) }
    }

    /// Set `p` down at exactly (x, y) if it fits there with `pad` clear cells round it.
    @discardableResult
    private mutating func put(_ p: ClearPattern, x: Int, y: Int, at: Int, pad: Int = 3) -> Bool {
        let r = ClearRect(x: x, y: y, w: p.width, h: p.height)
        guard fits(r, pad: pad) else { return false }
        reserved.append(r.grown(pad))
        exhibits.append(ClearExhibit(pattern: p, x: x, y: y, at: at))
        return true
    }

    /// Set `p` down somewhere inside `region`, wherever it fits (a few tries); false if nowhere did.
    @discardableResult
    private mutating func scatter(_ p: ClearPattern, in region: ClearRect, at: Int, pad: Int = 3,
                                  _ rng: inout SplitMix64) -> Bool {
        for _ in 0..<24 {
            let x = pick(region.x, region.x + region.w - p.width, &rng)
            let y = pick(region.y, region.y + region.h - p.height, &rng)
            if put(p, x: x, y: y, at: at, pad: pad) { return true }
        }
        return false
    }

    private mutating func mirror() {
        for i in exhibits.indices {
            exhibits[i].x = cols - exhibits[i].x - exhibits[i].pattern.width
            exhibits[i].pattern = exhibits[i].pattern.mirrored
        }
    }

    private mutating func flip() {
        for i in exhibits.indices {
            exhibits[i].y = rows - exhibits[i].y - exhibits[i].pattern.height
            exhibits[i].pattern = exhibits[i].pattern.flipped
        }
    }

    private var whole: ClearRect { ClearRect(x: 2, y: 2, w: cols - 4, h: rows - 4) }

    // MARK: The acts

    /// Where the eater sits to swallow the gun's stream, relative to the gun's top-left, at its nearest;
    /// any whole number of cells further down the diagonal works as well (the stream is the same stream
    /// four generations later). Found by trying every placement; `theGunFeedsTheEaterForever` pins it.
    static let eaterNearGun = (x: 34, y: 20)

    private mutating func gun(_ rng: inout SplitMix64) -> (Int, Int) {
        let g = ClearLibrary.gun
        let gx = pick(3, 5, &rng), gy = pick(3, 5, &rng)
        put(g, x: gx, y: gy, at: 0, pad: 2)
        // The eater as far down the lane as the field allows.
        let e = ClearLibrary.eater
        let near = ClearComposer.eaterNearGun
        let k = max(0, min(cols - 5 - e.width - (gx + near.x), rows - 4 - e.height - (gy + near.y)))
        let ex = gx + near.x + k, ey = gy + near.y + k
        put(e, x: ex, y: ey, at: 0, pad: 2)
        // Keep the lane clear: the stream leaves the gun about (24, 10) and runs down the diagonal.
        var j = 0
        while gx + 22 + j < ex + 6 {
            reserved.append(ClearRect(x: gx + 20 + j, y: gy + 7 + j, w: 9, h: 9))
            j += 4
        }
        // Below the stream, the pulsar; above it, the pentadecathlon; still lifes in what is left.
        let below = ClearRect(x: 3, y: gy + 16, w: max(0, ex - 26), h: rows - gy - 19)
        let above = ClearRect(x: gx + 42, y: 3, w: cols - gx - 45, h: max(0, ey - 14))
        scatter(ClearLibrary.pulsar, in: below, at: 14, pad: 3, &rng)
        if !scatter(ClearLibrary.pentadecathlon.turned, in: above, at: 28, pad: 5, &rng) {
            scatter(ClearLibrary.pentadecathlon, in: above, at: 28, pad: 5, &rng)
        }
        var t = 42
        for p in [ClearLibrary.beehive, ClearLibrary.loaf, ClearLibrary.block, ClearLibrary.boat] {
            scatter(p, in: rng.chance(0.5) ? below : above, at: t, pad: 3, &rng)
            t += 10
        }
        return (hold: 560, limit: 760)
    }

    private mutating func clockwork(_ rng: inout SplitMix64) -> (Int, Int) {
        var t = 0
        let big: [(ClearPattern, Int)] = [
            (ClearLibrary.pulsar, 3), (ClearLibrary.pentadecathlon, 5), (ClearLibrary.galaxy, 4),
            (ClearLibrary.figureEight, 3), (ClearLibrary.pentadecathlon.turned, 5),
        ]
        for (p, pad) in big {
            if scatter(p, in: whole, at: t, pad: pad, &rng) { t += 12 }
        }
        let small = [ClearLibrary.toad, ClearLibrary.beacon, ClearLibrary.clock, ClearLibrary.blinker,
                     ClearLibrary.blinker.turned, ClearLibrary.beacon, ClearLibrary.toad.turned]
        for p in small {
            if scatter(p, in: whole, at: t, pad: 3, &rng) { t += 8 }
        }
        return (hold: t + 260, limit: t + 420)
    }

    private mutating func fleet(_ rng: inout SplitMix64) -> (Int, Int) {
        // Lanes fourteen rows apart. A ship flips over every two generations and its other phase sits two
        // rows lower, so it sweeps seven rows (+1 … +7 of its lane), not its drawn five; then two clear
        // rows, three of furniture (+10 … +12), two clear, and the next lane's ship. Two clear rows each
        // side, because a cell in a single gap row counts the ship and the furniture both — that is what
        // wrecked the fleet at thirteen (`theFleetPassesWithoutTouchingTheFurniture`). Ships as drawn head
        // left, so they set off from the right-hand edge.
        let spacing = 14
        let lanes = max(1, (rows + 2) / spacing)
        let top = max(2, (rows - (lanes * spacing - 6)) / 2)
        var t = 0
        // Furniture between the lanes, set down first (three rows tall at most).
        let low = [ClearLibrary.block, ClearLibrary.beehive, ClearLibrary.boat, ClearLibrary.tub, ClearLibrary.ship]
        for lane in 0..<max(0, lanes - 1) {
            let y = top + lane * spacing + 10
            for _ in 0..<3 {
                let p = low[pick(0, low.count - 1, &rng)]
                if scatter(p, in: ClearRect(x: 4, y: y, w: cols - 8, h: 3), at: t, pad: 2, &rng) { t += 5 }
            }
        }
        // Then the ships, lane after lane, lightest first; alternate lanes run the other way.
        let ships = ClearLibrary.ships
        let crossing = 2 * cols + 30
        var launch = 0
        for wave in 0..<3 {
            for lane in 0..<lanes {
                var ship = ships[(lane + wave) % ships.count]
                let westward = lane % 2 == 0
                if !westward { ship = ship.mirrored }
                let x = westward ? cols - 2 - ship.width : 2
                let y = top + lane * spacing + 1
                exhibits.append(ClearExhibit(pattern: ship, x: x, y: y, at: t + 6 + launch * 26))
                launch += 1
            }
        }
        let last = t + 6 + launch * 26
        return (hold: last + crossing, limit: last + crossing + 80)
    }

    private mutating func methuselah(_ rng: inout SplitMix64) -> (Int, Int) {
        let seeds = [ClearLibrary.rPentomino, ClearLibrary.rPentomino, ClearLibrary.acorn,
                     ClearLibrary.rPentomino, ClearLibrary.bHeptomino, ClearLibrary.piHeptomino]
        let p = seeds[pick(0, seeds.count - 1, &rng)]
        let x = cols / 2 - p.width / 2 + pick(-cols / 10, cols / 10, &rng)
        let y = rows / 2 - p.height / 2 + pick(-rows / 10, rows / 10, &rng)
        put(p, x: x, y: y, at: 0, pad: 1)
        return (hold: 220, limit: 1360)
    }

    private mutating func puffer(_ rng: inout SplitMix64) -> (Int, Int) {
        // As drawn it heads up the field; a quarter turn sends it to the right.
        let p = ClearLibrary.pufferfish.turned
        let y = rows / 2 - p.height / 2 + pick(-rows / 8, rows / 8, &rng)
        put(p, x: 2, y: y, at: 0, pad: 1)
        // It needs its whole road.
        reserved.append(ClearRect(x: 0, y: y - 6, w: cols, h: p.height + 12))
        var t = 30
        for p in [ClearLibrary.beehive, ClearLibrary.loaf, ClearLibrary.pond, ClearLibrary.boat] {
            scatter(p, in: whole, at: t, pad: 3, &rng)
            t += 16
        }
        // It crosses at two generations a cell; the act ends soon after it has gone.
        return (hold: 2 * cols + 30, limit: 2 * cols + 44)
    }

    /// Two gliders set to collide. The first heads down and to the right; the second comes to meet it
    /// head-on (heading up and to the left) or from the side (heading down and to the left). `dx`, `dy`
    /// is where the second would sit relative to the first at the moment they meet; each is set down
    /// `collisionApproach` cells back along its own road, so the two are seen coming. `settles` is the
    /// population of what the pair leaves; `reach` holds every cell the pair and its wreck touch from
    /// the moment they meet, relative to the meeting point. `everyStagedCollisionMakesWhatItSays` pins
    /// both.
    struct Collision: Sendable, Equatable {
        let headOn: Bool
        let dx: Int
        let dy: Int
        let settles: Int
        let reach: ClearRect
    }

    /// Cells back along its road each glider is set down: eight seconds of flight before they meet.
    static let collisionApproach = 8
    static let collisionTable: [Collision] = [
        Collision(headOn: true, dx: 3, dy: 3, settles: 4, reach: ClearRect(x: -1, y: 0, w: 8, h: 6)),      // a block
        Collision(headOn: true, dx: 5, dy: 0, settles: 16, reach: ClearRect(x: -1, y: -5, w: 10, h: 13)),  // four blocks
        Collision(headOn: true, dx: 3, dy: 0, settles: 0, reach: ClearRect(x: -1, y: 0, w: 8, h: 3)),      // nothing at all
        Collision(headOn: false, dx: 4, dy: -3, settles: 6, reach: ClearRect(x: -1, y: -3, w: 9, h: 8)),   // a beehive
        Collision(headOn: false, dx: 4, dy: 0, settles: 8, reach: ClearRect(x: -1, y: 0, w: 9, h: 4)),     // two blocks side by side
        Collision(headOn: false, dx: 4, dy: -4, settles: 12, reach: ClearRect(x: -1, y: -4, w: 9, h: 12)), // a traffic light: four blinkers
        Collision(headOn: false, dx: 5, dy: 0, settles: 18, reach: ClearRect(x: -4, y: -2, w: 16, h: 9)),  // six blinkers
        Collision(headOn: false, dx: 5, dy: -2, settles: 18, reach: ClearRect(x: -11, y: -7, w: 20, h: 15)), // a tub, a block, a loaf and a blinker
    ]

    /// The two gliders of a collision that meets at (x, y), in visible cells.
    static func gliders(of c: Collision, meetingAtX x: Int, y: Int) -> [ClearExhibit] {
        let k = collisionApproach
        let a = ClearLibrary.glider(dx: 1, dy: 1)
        let b = ClearLibrary.glider(dx: -1, dy: c.headOn ? -1 : 1)
        return [
            ClearExhibit(pattern: a, x: x - k, y: y - k, at: 0),
            ClearExhibit(pattern: b, x: x + c.dx + k, y: y + c.dy + (c.headOn ? k : -k), at: 0),
        ]
    }

    /// Everything a collision meeting at (x, y) ever touches: both gliders' roads in, and the wreck.
    static func envelope(of c: Collision, meetingAtX x: Int, y: Int) -> ClearRect {
        var r = ClearRect(x: x + c.reach.x, y: y + c.reach.y, w: c.reach.w, h: c.reach.h)
        for g in gliders(of: c, meetingAtX: x, y: y) { r = r.union(g.rect) }
        return r
    }

    /// A new pair sets off this many generations after the last, so two or three are always on their way.
    static let collisionEvery = 14
    /// Clear cells between two pairs' envelopes: two, so no cell ever counts both (pinned:
    /// `theCollisionsKeepToTheirOwnGround`).
    static let collisionGap = 2

    private mutating func collisions(_ rng: inout SplitMix64) -> (Int, Int) {
        let table = ClearComposer.collisionTable
        let gap = ClearComposer.collisionGap
        var kinds = Array(table.indices)
        for i in kinds.indices.reversed() where i > 0 { kinds.swapAt(i, pick(0, i, &rng)) }
        // Pack the pairs' envelopes in rows, left to right, row under row, as many as the field holds (a
        // kind may come round twice on a big field). Meeting points are relative to the packing's corner.
        let roomW = cols - 4, roomH = rows - 4
        var placed: [(c: Collision, x: Int, y: Int)] = []
        var x = 0, y = 0, rowH = 0, usedW = 0, usedH = 0
        for n in 0..<(2 * kinds.count) where placed.count < 12 {
            let c = table[kinds[n % kinds.count]]
            let e = ClearComposer.envelope(of: c, meetingAtX: 0, y: 0)
            guard e.w <= roomW else { continue }
            if x + e.w > roomW { x = 0; y += rowH + gap; rowH = 0 }
            guard y + e.h <= roomH else { continue }
            placed.append((c, x - e.x, y - e.y))
            x += e.w + gap
            rowH = max(rowH, e.h)
            usedW = max(usedW, x - gap)
            usedH = max(usedH, y + e.h)
        }
        // Centred on the field; set off in a dealt order, so they pop up all over it.
        let ox = 2 + (roomW - usedW) / 2, oy = 2 + (roomH - usedH) / 2
        var order = Array(placed.indices)
        for i in order.indices.reversed() where i > 0 { order.swapAt(i, pick(0, i, &rng)) }
        var t = 0
        for i in order {
            let p = placed[i]
            for var e in ClearComposer.gliders(of: p.c, meetingAtX: ox + p.x, y: oy + p.y) {
                e.at = t
                exhibits.append(e)
            }
            t += ClearComposer.collisionEvery
        }
        // The last pair meets and settles; then the gallery of what they made stands a while.
        let last = max(0, t - ClearComposer.collisionEvery)
        let meet = 4 * ClearComposer.collisionApproach
        return (hold: last + meet + 60, limit: last + meet + 300)
    }
}
