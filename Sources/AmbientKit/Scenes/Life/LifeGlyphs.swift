import Foundation

// How one cell is drawn. A cell is a small round blossom of hard pixels (its square with the corners
// left out) with a one-pixel gap to its neighbours, so growth reads as clusters of flowers rather than
// tiles. Its glyph depends on two things:
//   • presence (0…1): how far through its bloom or its wilt it is. A cell opens from its centre
//     outward and closes back to it, so births and deaths are eased between generations;
//   • age: how long the spot has been lit. A young blossom is solid; an old one thins in steps of
//     fewer pixels (the blossom hollowed to a ring, then a small seed — of at least two pixels wherever
//     the cell is big enough to have one), each a symmetric figure, so old growth reads as dimmer, never
//     as broken, and never as pollen.
// The figures are the cell's own (the same age is the same glyph everywhere), so the canvas only ever
// receives exact black and white. Everything is a bit mask built once per cell size.

struct CellGlyphs {
    static let ages = 16
    static let steps = 16

    /// Pixels across a cell's square.
    let inner: Int
    /// `masks[age * (steps + 1) + step]`: bit `y * inner + x` is lit.
    private let masks: [UInt64]
    /// The x and y of each mask bit.
    let bitX: [Int]
    let bitY: [Int]
    /// Pixels in a full blossom.
    let fullCount: Int

    init(inner n: Int) {
        precondition(n >= 1 && n <= 8)
        inner = n
        let count = n * n
        let mid = Double(n - 1) / 2
        func radius2(_ i: Int) -> Double {
            let dx = Double(i % n) - mid, dy = Double(i / n) - mid
            return dx * dx + dy * dy
        }
        // The blossom: the square with its corners left out (a plus at 3 pixels, a round dot above).
        let reach = n <= 2 ? Double.infinity : Double(n * n) / 4 - 0.3
        let petals = (0..<count).filter { radius2($0) <= reach }
        fullCount = petals.count

        // The age stages, each a symmetric figure with fewer pixels than the last: the blossom, the
        // blossom hollowed out to a ring, and a small seed at its heart for the oldest growth. Where the
        // seed has two pixels or more, a living cell is never thinner than it, so old growth never reads
        // as a dead cell's one-pixel speck of pollen (and no pixel is lit longer for it: the old last
        // speck was one of the seed's own pixels). On the smallest cells (three pixels across) the seed
        // is the one middle pixel already; there the old way stands, since letting the ring stay instead
        // would keep the same four pixels lit far longer (burn-in).
        let core = n <= 3 ? 0.3 : n == 4 ? 0.6 : Double(n * n) / 16 + 0.2
        let ring = petals.filter { radius2($0) > core }
        let seed = petals.filter { radius2($0) <= (n == 5 ? 2.1 : core) }
        let speck = [petals.min { radius2($0) < radius2($1) || (radius2($0) == radius2($1) && $0 < $1) }!]
        let last = seed.count >= 2 ? seed : speck
        let stages: [[Int]] = [petals, ring.isEmpty ? petals : ring, seed, last]

        // The bloom order: rings out from the centre, so a cell opens a pixel at a time from its heart.
        let byBloom = petals.sorted {
            let a = Int(radius2($0) * 4 + 0.5), b = Int(radius2($1) * 4 + 0.5)
            return a != b ? a < b : $0 < $1
        }
        var bloom = [Float](repeating: 2, count: count)
        for (rank, i) in byBloom.enumerated() { bloom[i] = Float(rank) / Float(petals.count) }

        var m = [UInt64](repeating: 0, count: CellGlyphs.ages * (CellGlyphs.steps + 1))
        for age in 0..<CellGlyphs.ages {
            let lit = stages[CellGlyphs.stage(age: age)]
            for step in 0...CellGlyphs.steps {
                let presence = Float(step) / Float(CellGlyphs.steps)
                var bits: UInt64 = 0
                // Opening, the figure's pixels come in as the bloom reaches them; a figure with no pixel
                // reached yet shows its first, so a cell is never blank once it has begun to open.
                for i in lit where bloom[i] < presence { bits |= 1 << UInt64(i) }
                if bits == 0, step > 0 { bits = 1 << UInt64(lit.min { bloom[$0] < bloom[$1] }!) }
                m[age * (CellGlyphs.steps + 1) + step] = bits
            }
        }
        masks = m
        bitX = (0..<64).map { $0 < count ? $0 % n : 0 }
        bitY = (0..<64).map { $0 < count ? $0 / n : 0 }
    }

    /// Which figure an age shows: 0 the full blossom, 1 the ring, 2 the seed, 3 the seed again (or, on
    /// the smallest cells, a last speck).
    static func stage(age: Int) -> Int {
        let life = Float(age) / Float(ages)
        return life < 0.13 ? 0 : life < 0.38 ? 1 : life < 0.69 ? 2 : 3
    }

    @inline(__always)
    func mask(age: Int, step: Int) -> UInt64 { masks[age * (CellGlyphs.steps + 1) + step] }
}

/// The pointer's stand-in: a butterfly seen from above, drawn with its wings spread; the beat squeezes
/// the wings in toward the body and out again. A dark rim keeps it readable over lit growth.
struct ButterflySprite {
    static let open = [
        "....O...O....",
        "OOO..O.O..OOO",
        "OOOO..O..OOOO",
        "OOOOO.O.OOOOO",
        ".OOOO.O.OOOO.",
        "..OOO.O.OOO..",
        ".OOOO.O.OOOO.",
        ".OOO.....OOO.",
        "..O.......O..",
    ]
    static let width = 13
    static let height = 9
    /// One lit mask per wing position, 0 = spread to 5 = nearly edge-on.
    static let positions = 6
    private let frames: [[UInt8]]

    init() {
        let w = ButterflySprite.width, h = ButterflySprite.height, mid = w / 2
        let source = ButterflySprite.open.map { Array($0).map { $0 == "O" ? UInt8(1) : 0 } }
        var f: [[UInt8]] = []
        for k in 0..<ButterflySprite.positions {
            let span = 1 - 0.82 * Double(k) / Double(ButterflySprite.positions - 1)
            var px = [UInt8](repeating: 0, count: w * h)
            for y in 0..<h {
                for x in 0..<w {
                    let d = abs(x - mid)
                    var sx = x
                    if d >= 2 {
                        // The wing pixel this one shows, squeezed toward the body.
                        let back = 2 + Int((Double(d - 2) / span).rounded())
                        guard back <= mid else { continue }
                        sx = x < mid ? mid - back : mid + back
                    }
                    px[y * w + x] = source[y][sx]
                }
            }
            f.append(px)
        }
        frames = f
    }

    /// The wing position for a beat phase (0…1): a quick downstroke, a slower lift.
    static func position(phase: Double) -> Int {
        let p = phase - phase.rounded(.down)
        let open = p < 0.4 ? p / 0.4 : 1 - (p - 0.4) / 0.6
        return min(positions - 1, Int((1 - open) * Double(positions)))
    }

    func draw(position k: Int, center: Vec2, into canvas: Canvas) {
        let sprite = frames[clamp(k, 0, ButterflySprite.positions - 1)]
        let w = ButterflySprite.width, h = ButterflySprite.height
        let x0 = ifloor(center.x) - w / 2, y0 = ifloor(center.y) - h / 2
        for y in 0..<h {
            for x in 0..<w where sprite[y * w + x] == 1 {
                for dy in -1...1 {
                    for dx in -1...1 { canvas.plot(x0 + x + dx, y0 + y + dy, 0) }
                }
            }
        }
        for y in 0..<h {
            for x in 0..<w where sprite[y * w + x] == 1 { canvas.plot(x0 + x, y0 + y, 1) }
        }
    }
}
