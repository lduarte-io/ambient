import Foundation

// life-clear's catalogue: every pattern the acts set down, written out in code (no asset files). Small
// ones are drawn as text ("O" alive, rows split by "/"); the big ones are in the standard run-length form.
// The same well-known shapes as the Life garden's catalogue, kept as this scene's own type so the two
// scenes never depend on each other.

struct ClearPattern: Sendable, Equatable {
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
    var turned: ClearPattern {
        var c = [UInt8](repeating: 0, count: cells.count)
        for y in 0..<height {
            for x in 0..<width { c[x * height + (height - 1 - y)] = cells[y * width + x] }
        }
        return ClearPattern(width: height, height: width, cells: c)
    }

    /// Mirrored left to right.
    var mirrored: ClearPattern {
        var c = [UInt8](repeating: 0, count: cells.count)
        for y in 0..<height {
            for x in 0..<width { c[y * width + (width - 1 - x)] = cells[y * width + x] }
        }
        return ClearPattern(width: width, height: height, cells: c)
    }

    /// Mirrored top to bottom.
    var flipped: ClearPattern { turned.turned.mirrored }
}

enum ClearLibrary {
    // Still lifes: the quiet furniture.
    static let block = ClearPattern("OO/OO")
    static let beehive = ClearPattern(".OO./O..O/.OO.")
    static let loaf = ClearPattern(".OO./O..O/.O.O/..O.")
    static let boat = ClearPattern("OO./O.O/.O.")
    static let tub = ClearPattern(".O./O.O/.O.")
    static let pond = ClearPattern(".OO./O..O/O..O/.OO.")
    static let ship = ClearPattern("OO./O.O/.OO")
    static let furniture = [block, beehive, loaf, boat, tub, pond, ship]

    // Oscillators, with their periods.
    static let blinker = ClearPattern("OOO")
    static let toad = ClearPattern(".OOO/OOO.")
    static let beacon = ClearPattern("OO../OO../..OO/..OO")
    static let clock = ClearPattern("..O./O.O./.O.O/.O..")
    static let figureEight = ClearPattern("OOO.../OOO.../OOO.../...OOO/...OOO/...OOO")
    static let galaxy = ClearPattern("OOOOOO.OO/OOOOOO.OO/.......OO/OO.....OO/OO.....OO/OO.....OO/OO......./OO.OOOOOO/OO.OOOOOO")
    static let pentadecathlon = ClearPattern("..O....O../OO.OOOO.OO/..O....O..")
    static let pulsar = ClearPattern(rle: "2b3o3b3o2b2$o4bobo4bo$o4bobo4bo$o4bobo4bo$2b3o3b3o2b2$2b3o3b3o2b$o4bobo4bo$o4bobo4bo$o4bobo4bo2$2b3o3b3o!")

    // Travellers. The glider as drawn heads down and to the right; the ships as drawn head left.
    static let glider = ClearPattern(".O./..O/OOO")
    static let lightweightShip = ClearPattern(".O..O/O..../O...O/OOOO.")
    static let middleweightShip = ClearPattern("...O../.O...O/O...../O....O/OOOOO.")
    static let heavyweightShip = ClearPattern("...OO../.O....O/O....../O.....O/OOOOOO.")
    static let ships = [lightweightShip, middleweightShip, heavyweightShip]

    /// A glider heading (`dx`, `dy`), each ±1.
    static func glider(dx: Int, dy: Int) -> ClearPattern {
        var g = glider
        if dx < 0 { g = g.mirrored }
        if dy < 0 { g = g.flipped }
        return g
    }

    /// The pufferfish: a clean puffer. As drawn it heads north at half the speed of light, laying two
    /// columns of blocks behind it.
    static let pufferfish = ClearPattern(rle: "3bo7bo3b$2b3o5b3o2b$b2o2bo3bo2b2ob$3b3o3b3o3b2$4bo5bo4b$2bo2bo3bo2bo2b$o5bobo5bo$2o4bobo4b2o$6bobo6b$3bobo3bobo3b$4bo5bo!")

    // Small seeds that grow for a long time before they settle.
    static let rPentomino = ClearPattern(".OO/OO./.O.")
    static let acorn = ClearPattern(".O...../...O.../OO..OOO")
    static let bHeptomino = ClearPattern("O.OO/OOO./.O..")
    static let piHeptomino = ClearPattern("OOO/O.O/O.O")

    /// Gosper's glider gun: a glider every 30 generations, down and to the right as drawn.
    static let gun = ClearPattern(rle: "24bo$22bobo$12b2o6b2o12b2o$11bo3bo4b2o12b2o$2o8bo5bo3b2o$2o8bo3bob2o4bobo$10bo5bo7bo$11bo3bo$12b2o!")

    /// The eater (the fishhook), as it sits to swallow a glider coming down and to the right.
    static let eater = ClearPattern("OO../O.O./..O./..OO")
}
