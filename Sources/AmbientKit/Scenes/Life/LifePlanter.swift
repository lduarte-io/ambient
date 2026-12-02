import Foundation

// What a season is planted as, bed by bed. Each plan lays its beds out differently, so one season after
// another looks different: flower beds (small mirror-symmetric seeds that open into mandalas), a formal
// parterre (the whole garden mirrored about its middle, growing in step until something breaks it), an
// orchard of oscillators, a fountain (a glider gun on the bank whose stream crosses the pond), a wild
// meadow of long-lived seeds, and a flight of gliders and ships out on the water.

enum GardenPlan: Int, CaseIterable, Sendable {
    case beds, parterre, orchard, fountain, meadow, flight

    var weight: Double {
        switch self {
        case .beds: 1.0
        case .parterre: 1.1
        case .orchard: 0.9
        case .fountain: 1.0
        case .meadow: 1.0
        case .flight: 0.8
        }
    }

    /// A weighted pick, never the plan just grown.
    static func pick(excluding last: GardenPlan?, using rng: inout SplitMix64) -> GardenPlan {
        let pool = allCases.filter { $0 != last }
        var r = rng.unit() * pool.reduce(0) { $0 + $1.weight }
        for p in pool {
            r -= p.weight
            if r < 0 { return p }
        }
        return pool[pool.count - 1]
    }

    /// What a bed is planted with this season, and again when the gardener replants it.
    func planting(using rng: inout SplitMix64) -> Planting {
        let r = rng.unit()
        switch self {
        case .beds, .parterre: return r < 0.72 ? .mandala : r < 0.86 ? .flowers : .wild
        case .orchard: return r < 0.7 ? .orchard : r < 0.85 ? .mandala : .flowers
        case .fountain: return r < 0.45 ? .mandala : r < 0.7 ? .orchard : .wild
        case .meadow: return r < 0.5 ? .wild : r < 0.75 ? .thicket : .mandala
        case .flight: return r < 0.45 ? .mandala : r < 0.7 ? .wild : r < 0.85 ? .flowers : .thicket
        }
    }
}

/// What one bed holds.
enum Planting: Sendable, Equatable {
    /// A small random seed mirrored both ways, which opens into a symmetric figure.
    case mandala
    /// Oscillators set out in rows.
    case orchard
    /// Small oscillators dotted about.
    case flowers
    /// One or two long-lived seeds (R-pentomino, acorn, …).
    case wild
    /// A round patch of random growth.
    case thicket
    /// The glider gun: kept running for a while, never tidied.
    case fountain
}

/// A season's opening: the cells, and what each bed was planted with.
struct Season {
    var cells: [UInt8]
    var plantings: [Planting]
    var fountain: Int?
}

struct Planter {
    // MARK: A whole season

    static func season(_ plan: GardenPlan, layout: inout GardenLayout, seed: UInt64) -> Season {
        var rng = SplitMix64(seed: seed)
        var grid = [UInt8](repeating: 0, count: layout.cols * layout.rows)
        var fountain: Int?
        if plan == .fountain { fountain = placeFountain(&layout, into: &grid, using: &rng) }
        var plantings = [Planting](repeating: .mandala, count: layout.beds.count)
        var cells: [Int] = []
        var done = [Bool](repeating: false, count: layout.beds.count)
        for k in layout.beds.indices where !done[k] {
            if k == fountain { plantings[k] = .fountain; done[k] = true; continue }
            var kind = plan.planting(using: &rng)
            // A parterre plants each bed and its mirror image alike.
            if plan == .parterre, layout.symmetric, let m = mirror(of: k, in: layout), m != k {
                kind = rng.chance(0.85) ? .mandala : kind
                cells.removeAll(keepingCapacity: true)
                plant(kind, bed: k, layout: layout, using: &rng, into: &cells)
                for i in cells {
                    grid[i] = 1
                    let x = i % layout.cols, y = i / layout.cols
                    let j = y * layout.cols + (layout.cols - 1 - x)
                    if Int(layout.bedOf[j]) == m { grid[j] = 1 }
                }
                plantings[k] = kind
                plantings[m] = kind
                done[k] = true
                done[m] = true
                continue
            }
            cells.removeAll(keepingCapacity: true)
            plant(kind, bed: k, layout: layout, using: &rng, into: &cells)
            for i in cells { grid[i] = 1 }
            plantings[k] = kind
            done[k] = true
        }
        // Something is always out on the water.
        let crossers = plan == .flight ? rng.int(3, 5) : rng.int(1, 2)
        for _ in 0..<crossers {
            let c = crosser(layout: layout, using: &rng)
            stamp(c.pattern, x: c.x, y: c.y, cols: layout.cols, rows: layout.rows, into: &grid)
        }
        return Season(cells: grid, plantings: plantings, fountain: fountain)
    }

    /// The bed whose rectangle mirrors this one's about the garden's middle.
    static func mirror(of k: Int, in layout: GardenLayout) -> Int? {
        let b = layout.beds[k]
        return layout.beds.firstIndex { $0.y == b.y && $0.h == b.h && $0.w == b.w && $0.x == layout.cols - b.x - b.w }
    }

    static func stamp(_ p: LifePattern, x: Int, y: Int, cols: Int, rows: Int, into grid: inout [UInt8]) {
        for py in 0..<p.height {
            let gy = (((y + py) % rows) + rows) % rows
            for px in 0..<p.width where p.at(px, py) {
                grid[gy * cols + (((x + px) % cols) + cols) % cols] = 1
            }
        }
    }

    // MARK: One bed

    /// The cells (indices) to sow for a bed planted as `kind`. Everything lands inside the bed.
    static func plant(_ kind: Planting, bed k: Int, layout: GardenLayout, using rng: inout SplitMix64, into out: inout [Int]) {
        let b = layout.beds[k]
        func put(_ p: LifePattern, _ x: Int, _ y: Int) {
            for py in 0..<p.height {
                for px in 0..<p.width where p.at(px, py) {
                    let xx = x + px, yy = y + py
                    guard xx >= 0, yy >= 0, xx < layout.cols, yy < layout.rows else { continue }
                    let i = yy * layout.cols + xx
                    if Int(layout.bedOf[i]) == k { out.append(i) }
                }
            }
        }
        /// Somewhere the pattern fits inside the bed with `margin` to spare: the middle if it can, else
        /// a few random tries.
        func spot(_ p: LifePattern, margin: Int, middle: Bool) -> (x: Int, y: Int)? {
            if middle {
                let x = b.x + (b.w - p.width) / 2, y = b.y + (b.h - p.height) / 2
                if layout.fits(x: x, y: y, w: p.width, h: p.height, margin: margin, inBed: k) { return (x, y) }
            }
            for _ in 0..<24 {
                let x = rng.int(b.x, max(b.x, b.x + b.w - p.width)), y = rng.int(b.y, max(b.y, b.y + b.h - p.height))
                if layout.fits(x: x, y: y, w: p.width, h: p.height, margin: margin, inBed: k) { return (x, y) }
            }
            return nil
        }

        switch kind {
        case .mandala:
            // Where the bed is long enough, a mirrored pair.
            let long = max(b.w, b.h), short = min(b.w, b.h)
            if long >= 2 * short - 2, short >= 13, rng.chance(0.8) {
                let s = min(16, short - 5), wide = b.w >= b.h
                let p = bed(width: s, height: s, using: &rng), q = wide ? p.mirrored : p.flipped
                let gap = (long - 2 * s) / 3
                let ax = wide ? b.x + gap : b.x + (b.w - s) / 2, ay = wide ? b.y + (b.h - s) / 2 : b.y + gap
                let bx = wide ? b.x + b.w - gap - s : ax, by = wide ? ay : b.y + b.h - gap - s
                if layout.fits(x: ax, y: ay, w: s, h: s, margin: 1, inBed: k),
                   layout.fits(x: bx, y: by, w: s, h: s, margin: 1, inBed: k) {
                    put(p, ax, ay)
                    put(q, bx, by)
                    return
                }
            }
            var s = min(18, short - 4)
            while s >= 7 {
                let w = s, h = rng.chance(0.7) ? s : max(7, s - rng.int(0, 4))
                let p = bed(width: w, height: h, using: &rng)
                if let at = spot(p, margin: 2, middle: true) { put(p, at.x, at.y); return }
                s -= 3
            }
            plant(.flowers, bed: k, layout: layout, using: &rng, into: &out)

        case .orchard:
            let kinds: [LifePattern] = [LifeLibrary.pulsar, LifeLibrary.galaxy, LifeLibrary.pentadecathlon,
                                        LifeLibrary.figureEight, LifeLibrary.clock]
            let tree = kinds[rng.int(0, kinds.count - 1)]
            let pitchX = tree.width + rng.int(4, 7), pitchY = tree.height + rng.int(4, 7)
            let nx = max(1, (b.w - 2) / pitchX), ny = max(1, (b.h - 2) / pitchY)
            let ox = b.x + (b.w - nx * pitchX) / 2 + (pitchX - tree.width) / 2
            let oy = b.y + (b.h - ny * pitchY) / 2 + (pitchY - tree.height) / 2
            var planted = 0
            for j in 0..<ny {
                for i in 0..<nx where rng.chance(0.85) {
                    let p = (i + j) % 2 == 0 ? tree : tree.oriented(rng.int(0, 7))
                    let x = ox + i * pitchX, y = oy + j * pitchY
                    if layout.fits(x: x, y: y, w: p.width, h: p.height, margin: 1, inBed: k) {
                        put(p, x, y)
                        planted += 1
                    }
                }
            }
            if planted == 0 { plant(.flowers, bed: k, layout: layout, using: &rng, into: &out) }

        case .flowers:
            let n = max(2, b.cells / 90)
            for _ in 0..<n {
                let p = LifeLibrary.groundCover[rng.int(0, LifeLibrary.groundCover.count - 1)].oriented(rng.int(0, 7))
                if let at = spot(p, margin: 2, middle: false) { put(p, at.x, at.y) }
            }
            if rng.chance(0.5), let at = spot(LifeLibrary.pulsar, margin: 1, middle: true) { put(LifeLibrary.pulsar, at.x, at.y) }

        case .wild:
            let n = b.cells > 700 && rng.chance(0.5) ? 2 : 1
            for _ in 0..<n {
                let p = LifeLibrary.wildSeeds[rng.int(0, LifeLibrary.wildSeeds.count - 1)].oriented(rng.int(0, 7))
                if let at = spot(p, margin: 5, middle: n == 1) { put(p, at.x, at.y) }
            }

        case .thicket:
            let r = min(Double(min(b.w, b.h)) / 2 - 2, rng.range(5, 9))
            let cx = Double(b.x) + Double(b.w) / 2 + rng.range(-2, 2), cy = Double(b.y) + Double(b.h) / 2 + rng.range(-2, 2)
            let reach = Int(r) + 1
            for dy in -reach...reach {
                for dx in -reach...reach {
                    let d2 = Double(dx * dx + dy * dy) / (r * r)
                    guard d2 < 1, rng.chance(0.45 * (1 - d2)) else { continue }
                    let x = Int(cx) + dx, y = Int(cy) + dy
                    guard x >= 0, y >= 0, x < layout.cols, y < layout.rows else { continue }
                    let i = y * layout.cols + x
                    if Int(layout.bedOf[i]) == k { out.append(i) }
                }
            }

        case .fountain:
            break
        }
    }

    /// A flower bed: a small random seed mirrored left-right and top-bottom (and, when square, often
    /// across its diagonals too). Seeds like this open into symmetric figures.
    static func bed(width w: Int, height h: Int, using rng: inout SplitMix64) -> LifePattern {
        let qw = (w + 1) / 2, qh = (h + 1) / 2
        for _ in 0..<8 {
            var q = [UInt8](repeating: 0, count: qw * qh)
            let fill = rng.range(0.36, 0.5)
            for i in q.indices where rng.chance(fill) { q[i] = 1 }
            if qw == qh, rng.chance(0.5) {
                for y in 0..<qh {
                    for x in 0..<y { q[y * qw + x] = q[x * qw + y] }
                }
            }
            var c = [UInt8](repeating: 0, count: w * h)
            for y in 0..<h {
                for x in 0..<w {
                    c[y * w + x] = q[(y < qh ? y : h - 1 - y) * qw + (x < qw ? x : w - 1 - x)]
                }
            }
            let p = LifePattern(width: w, height: h, cells: c)
            if p.population >= 10 { return p }
        }
        return LifeLibrary.pulsar
    }

    // MARK: The water

    /// Something to cross the pond: a glider on a diagonal, or a ship along or across it, set down in
    /// the water by one bank and heading for the other.
    static func crosser(layout: GardenLayout, using rng: inout SplitMix64) -> (pattern: LifePattern, x: Int, y: Int) {
        let pond = layout.pond
        if rng.chance(0.62) {
            let sx = rng.chance(0.5) ? 1.0 : -1.0, sy = rng.chance(0.5) ? 1.0 : -1.0
            // Along the diagonal, from 0.7 of the way to the waterline on the near side.
            let a = 0.7 / (1 / (pond.rx * pond.rx) + 1 / (pond.ry * pond.ry)).squareRoot()
            let side = rng.range(-0.35, 0.35) * min(pond.rx, pond.ry)
            let x = pond.cx - sx * a + sx * side * 0.7, y = pond.cy - sy * a - sy * side * 0.7
            let g = LifeLibrary.glider(dx: Int(sx), dy: Int(sy))
            return (g, Int(x) - 1, Int(y) - 1)
        }
        let ship = rng.chance(0.7) ? LifeLibrary.lightweightShip : LifeLibrary.middleweightShip
        if rng.chance(0.7) {
            // Along the pond (it is wider than tall): heading east or west.
            let east = rng.chance(0.5)
            let p = east ? ship.mirrored : ship
            let x = east ? pond.cx - pond.rx * 0.78 : pond.cx + pond.rx * 0.78 - Double(p.width)
            let y = pond.cy + rng.range(-0.3, 0.3) * pond.ry - Double(p.height) / 2
            return (p, Int(x), Int(y))
        }
        let south = rng.chance(0.5)
        let p = south ? ship.turned.turned.turned : ship.turned
        let x = pond.cx + rng.range(-0.3, 0.3) * pond.rx - Double(p.width) / 2
        let y = south ? pond.cy - pond.ry * 0.72 : pond.cy + pond.ry * 0.72 - Double(p.height)
        return (p, Int(x), Int(y))
    }

    // MARK: The fountain

    /// A glider gun on the bank, aimed so its stream crosses the pond. The gun's ground (and the start of
    /// its stream) becomes a bed of its own. Nil when no bank has room.
    static func placeFountain(_ layout: inout GardenLayout, into grid: inout [UInt8], using rng: inout SplitMix64) -> Int? {
        let pond = layout.pond
        let first = rng.int(0, 7)
        for t in 0..<8 {
            let k = (first + t) % 8
            let gun = LifeLibrary.gun.oriented(k)
            let lane = LifeLibrary.gunLane(oriented: k)
            // Back along the lane from the pond's middle until the gun stands clear of the water.
            for step in stride(from: 0.0, through: 30, by: 1) {
                let along = (1 / ((Double(lane.dx) / pond.rx) * (Double(lane.dx) / pond.rx)
                                  + (Double(lane.dy) / pond.ry) * (Double(lane.dy) / pond.ry))).squareRoot() + 2 + step
                let ex = pond.cx - Double(lane.dx) * along, ey = pond.cy - Double(lane.dy) * along
                let gx = Int(ex.rounded()) - lane.x, gy = Int(ey.rounded()) - lane.y
                guard gx >= 1, gy >= 1, gx + gun.width <= layout.cols - 1, gy + gun.height <= layout.rows - 1 else { continue }
                var wet = false
                for y in (gy - 1)..<(gy + gun.height + 1) where !wet {
                    for x in (gx - 1)..<(gx + gun.width + 1) {
                        let i = y * layout.cols + x
                        if layout.ground[i] == GardenLayout.water || pond.reach(Double(x) + 0.5, Double(y) + 0.5) < 1.12 {
                            wet = true
                            break
                        }
                    }
                }
                if wet { continue }
                // Its ground: the gun and the first stretch of the stream, so a glider is clear of the gun
                // before it reaches open ground.
                let sx = gx + lane.x + lane.dx * 7, sy = gy + lane.y + lane.dy * 7
                let x0 = min(gx, sx - 2) - 1, x1 = max(gx + gun.width, sx + 3) + 1
                let y0 = min(gy, sy - 2) - 1, y1 = max(gy + gun.height, sy + 3) + 1
                guard let bed = layout.carveBed(x: x0, y: y0, w: x1 - x0, h: y1 - y0) else { return nil }
                stamp(gun, x: gx, y: gy, cols: layout.cols, rows: layout.rows, into: &grid)
                return bed
            }
        }
        return nil
    }
}
