import Foundation

// The seed catalogue: every pattern the garden plants, written out in code (no asset files). Small ones
// are drawn as text ("O" alive, rows split by "/"); the two big ones are in the standard run-length form.

struct LifePattern: Sendable, Equatable {
    let width: Int
    let height: Int
    /// Row-major, 1 = alive.
    let cells: [UInt8]

    init(width: Int, height: Int, cells: [UInt8]) {
        precondition(cells.count == width * height)
        self.width = width
        self.height = height
        self.cells = cells
    }

    /// Rows separated by "/"; "O" is alive, anything else dead. Short rows are padded.
    init(_ art: String) {
        let rows = art.split(separator: "/", omittingEmptySubsequences: false).map { Array($0) }
        let w = rows.map(\.count).max() ?? 0
        var c = [UInt8](repeating: 0, count: w * rows.count)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "O" { c[y * w + x] = 1 }
        }
        self.init(width: w, height: rows.count, cells: c)
    }

    /// The usual run-length form: `3o2b$…!` ("o" alive, "b" dead, "$" ends a row, a number repeats).
    init(rle: String) {
        var rows: [[UInt8]] = [[]]
        var run = 0
        for ch in rle {
            if let d = ch.wholeNumberValue { run = run * 10 + d; continue }
            let n = max(1, run)
            run = 0
            switch ch {
            case "o": rows[rows.count - 1].append(contentsOf: repeatElement(1, count: n))
            case "b": rows[rows.count - 1].append(contentsOf: repeatElement(0, count: n))
            case "$": for _ in 0..<n { rows.append([]) }
            default: break
            }
        }
        let w = rows.map(\.count).max() ?? 0
        var c = [UInt8](repeating: 0, count: w * rows.count)
        for (y, row) in rows.enumerated() {
            for (x, v) in row.enumerated() { c[y * w + x] = v }
        }
        self.init(width: w, height: rows.count, cells: c)
    }

    var population: Int { cells.reduce(0) { $0 + Int($1) } }

    @inline(__always)
    func at(_ x: Int, _ y: Int) -> Bool { cells[y * width + x] == 1 }

    /// A quarter turn clockwise.
    var turned: LifePattern {
        var c = [UInt8](repeating: 0, count: cells.count)
        for y in 0..<height {
            for x in 0..<width { c[x * height + (height - 1 - y)] = cells[y * width + x] }
        }
        return LifePattern(width: height, height: width, cells: c)
    }

    /// Mirrored left to right.
    var mirrored: LifePattern {
        var c = [UInt8](repeating: 0, count: cells.count)
        for y in 0..<height {
            for x in 0..<width { c[y * width + (width - 1 - x)] = cells[y * width + x] }
        }
        return LifePattern(width: width, height: height, cells: c)
    }

    /// Mirrored top to bottom.
    var flipped: LifePattern { turned.turned.mirrored }

    /// One of the eight ways to lay a pattern down (four turns, each mirrored or not).
    func oriented(_ k: Int) -> LifePattern {
        var p = (k & 4) != 0 ? mirrored : self
        for _ in 0..<(k & 3) { p = p.turned }
        return p
    }
}

enum LifeLibrary {
    // Still lifes: the garden's stones.
    static let block = LifePattern("OO/OO")
    static let beehive = LifePattern(".OO./O..O/.OO.")
    static let loaf = LifePattern(".OO./O..O/.O.O/..O.")
    static let boat = LifePattern("OO./O.O/.O.")
    static let tub = LifePattern(".O./O.O/.O.")
    static let pond = LifePattern(".OO./O..O/O..O/.OO.")
    static let ship = LifePattern("OO./O.O/.OO")
    static let stones = [block, beehive, loaf, boat, tub, pond, ship]

    // Oscillators, with their periods.
    static let blinker = LifePattern("OOO")
    static let toad = LifePattern(".OOO/OOO.")
    static let beacon = LifePattern("OO../OO../..OO/..OO")
    static let clock = LifePattern("..O./O.O./.O.O/.O..")
    static let figureEight = LifePattern("OOO.../OOO.../OOO.../...OOO/...OOO/...OOO")
    static let galaxy = LifePattern("OOOOOO.OO/OOOOOO.OO/.......OO/OO.....OO/OO.....OO/OO.....OO/OO......./OO.OOOOOO/OO.OOOOOO")
    static let pentadecathlon = LifePattern("..O....O../OO.OOOO.OO/..O....O..")
    static let pulsar = LifePattern(rle: "2b3o3b3o2b2$o4bobo4bo$o4bobo4bo$o4bobo4bo$2b3o3b3o2b2$2b3o3b3o2b$o4bobo4bo$o4bobo4bo$o4bobo4bo2$2b3o3b3o!")
    static let oscillators: [(pattern: LifePattern, period: Int)] = [
        (blinker, 2), (toad, 2), (beacon, 2), (clock, 2), (figureEight, 8), (galaxy, 8),
        (pentadecathlon, 15), (pulsar, 3),
    ]
    static let groundCover = [blinker, toad, beacon, clock, blinker, toad]

    // Travellers. The glider as drawn heads down and to the right; the ships as drawn head left.
    static let glider = LifePattern(".O./..O/OOO")
    static let lightweightShip = LifePattern(".O..O/O..../O...O/OOOO.")
    static let middleweightShip = LifePattern("...O../.O...O/O...../O....O/OOOOO.")
    static let heavyweightShip = LifePattern("...OO../.O....O/O....../O.....O/OOOOOO.")
    static let ships = [lightweightShip, middleweightShip, heavyweightShip]

    /// The pufferfish: a clean puffer. As drawn it heads north at half the speed of light, laying two
    /// columns of blocks behind it, a pair every six rows (stepping stones).
    static let pufferfish = LifePattern(rle: "3bo7bo3b$2b3o5b3o2b$b2o2bo3bo2b2ob$3b3o3b3o3b2$4bo5bo4b$2bo2bo3bo2bo2b$o5bobo5bo$2o4bobo4b2o$6bobo6b$3bobo3bobo3b$4bo5bo!")

    /// A glider heading (`dx`, `dy`), each ±1.
    static func glider(dx: Int, dy: Int) -> LifePattern {
        var g = glider
        if dx < 0 { g = g.mirrored }
        if dy < 0 { g = g.flipped }
        return g
    }

    // Small seeds that grow for a long time before they settle.
    static let rPentomino = LifePattern(".OO/OO./.O.")
    static let acorn = LifePattern(".O...../...O.../OO..OOO")
    static let diehard = LifePattern("......O./OO....../.O...OOO")
    static let bHeptomino = LifePattern("O.OO/OOO./.O..")
    static let piHeptomino = LifePattern("OOO/O.O/O.O")
    static let thunderbird = LifePattern("OOO/.../.O./.O./.O.")
    static let wildSeeds = [rPentomino, rPentomino, acorn, bHeptomino, piHeptomino, thunderbird, diehard]

    /// Gosper's glider gun: a glider every 30 generations, down and to the right as drawn.
    static let gun = LifePattern(rle: "24bo$22bobo$12b2o6b2o12b2o$11bo3bo4b2o12b2o$2o8bo5bo3b2o$2o8bo3bob2o4bobo$10bo5bo7bo$11bo3bo$12b2o!")

    /// Where the gun's stream runs, for the gun laid down as `oriented(k)`: a cell on the lane (the middle
    /// of a glider just clear of the gun), relative to the gun's top-left, and the way the gliders go.
    static func gunLane(oriented k: Int) -> (x: Int, y: Int, dx: Int, dy: Int) {
        var x = 26, y = 13, dx = 1, dy = 1, w = gun.width, h = gun.height
        if (k & 4) != 0 { x = w - 1 - x; dx = -dx }
        for _ in 0..<(k & 3) {
            (x, y) = (h - 1 - y, x)
            (dx, dy) = (-dy, dx)
            (w, h) = (h, w)
        }
        return (x, y, dx, dy)
    }
}
