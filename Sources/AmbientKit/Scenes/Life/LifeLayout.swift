import Foundation

// The ground a season's garden is laid out on. The torus is cut by paths into a loose grid of beds, and
// a pond lies somewhere in it with a ring of open shore. Each cell is one of three grounds:
//   • a BED: where things are planted and grow (growth is kept inside its bed);
//   • OPEN ground: paths and shore, which only travellers cross (the gardener rakes away anything
//     that settles there or spills onto it);
//   • WATER: the pond, which travellers cross with ripples and where anything still sinks.
// A path always runs along the torus's seams, so the screen's edges are paths and no bed is cut in two.

struct GardenLayout {
    static let open: UInt8 = 0
    static let bed: UInt8 = 1
    static let water: UInt8 = 2
    static let noBed: UInt8 = 255

    struct Bed: Equatable {
        /// The bed's rectangle in cells (it never wraps). Cells of it may be shore or water.
        var x: Int, y: Int, w: Int, h: Int
        /// Cells of the rectangle that really are bed.
        var cells: Int
    }

    /// The pond: an ellipse in cell coordinates (centres of cells are at +0.5).
    struct Pond: Equatable {
        var cx: Double, cy: Double, rx: Double, ry: Double
        /// 0 at the centre, 1 on the waterline.
        @inline(__always)
        func reach(_ x: Double, _ y: Double) -> Double {
            let dx = (x - cx) / rx, dy = (y - cy) / ry
            return (dx * dx + dy * dy).squareRoot()
        }
    }

    let cols: Int
    let rows: Int
    /// One ground per cell.
    private(set) var ground: [UInt8]
    /// The bed each bed cell belongs to; `noBed` elsewhere.
    private(set) var bedOf: [UInt8]
    private(set) var beds: [Bed]
    let pond: Pond
    /// The middle row of each horizontal path and the middle column of each vertical one.
    let rowPaths: [Int]
    let colPaths: [Int]
    let pathWidth: Int
    let symmetric: Bool

    init(cols: Int, rows: Int, symmetric: Bool, using rng: inout SplitMix64) {
        self.cols = cols
        self.rows = rows
        let pw = rows >= 64 ? 4 : 3
        pathWidth = pw
        // A mirror-symmetric garden needs paths that mirror onto paths: an even width.
        let symmetric = symmetric && pw % 2 == 0
        self.symmetric = symmetric

        // The paths: one along each seam, the rest spread across with a little wander.
        func splits(_ length: Int, _ n: Int) -> [Int] {
            var c = [0]
            if symmetric {
                // Mirror-symmetric about the middle (x ↦ length − x on the ring).
                var half: [Int] = []
                for i in 1..<((n + 1) / 2) {
                    half.append(i * length / n + rng.int(-length / (n * 7), length / (n * 7)))
                }
                c += half
                if n % 2 == 0 { c.append(length / 2) }
                c += half.reversed().map { length - $0 }
            } else {
                for i in 1..<n { c.append(i * length / n + rng.int(-length / (n * 6), length / (n * 6))) }
            }
            return c
        }
        let nx = cols >= 100 ? rng.int(4, 5) : 4
        let ny = rows >= 60 ? (rng.chance(0.65) ? 3 : 2) : 2
        colPaths = splits(cols, nx)
        rowPaths = splits(rows, ny)

        // The pond: centred on a crossing of paths or in the middle of a bed, never on a seam.
        var cx: Double, cy: Double
        if symmetric {
            cx = Double(cols) / 2
            cy = rng.chance(0.5) ? Double(rows) / 2 : Double(rowPaths[rng.int(1, rowPaths.count - 1)])
        } else if rng.chance(0.5) {
            cx = Double(colPaths[rng.int(1, colPaths.count - 1)])
            cy = Double(rowPaths[rng.int(1, rowPaths.count - 1)])
        } else {
            let i = rng.int(0, colPaths.count - 1), j = rng.int(0, rowPaths.count - 1)
            let x1 = i + 1 < colPaths.count ? colPaths[i + 1] : cols
            let y1 = j + 1 < rowPaths.count ? rowPaths[j + 1] : rows
            cx = Double(colPaths[i] + x1) / 2
            cy = Double(rowPaths[j] + y1) / 2
        }
        let rx = Double(cols) * rng.range(0.11, 0.16)
        let ry = min(Double(rows) * rng.range(0.15, 0.22), rx * 0.9)
        // Keep the whole pond and its shore on screen.
        cx = clamp(cx, rx + 4, Double(cols) - rx - 4)
        cy = clamp(cy, ry + 4, Double(rows) - ry - 4)
        pond = Pond(cx: cx, cy: cy, rx: rx, ry: ry)

        // Ground, cell by cell.
        let shore = 1 + 3.0 / min(rx, ry)
        var g = [UInt8](repeating: GardenLayout.bed, count: cols * rows)
        let lo = pw / 2, hi = pw - pw / 2   // a path at c covers c − lo ..< c + hi
        func onPath(_ v: Int, _ centres: [Int], _ length: Int) -> Bool {
            for c in centres {
                let d = ((v - c) % length + length) % length
                if d < hi || length - d <= lo { return true }
            }
            return false
        }
        for y in 0..<rows {
            let rowOnPath = onPath(y, rowPaths, rows)
            for x in 0..<cols {
                let i = y * cols + x
                let r = pond.reach(Double(x) + 0.5, Double(y) + 0.5)
                if r <= 1 { g[i] = GardenLayout.water }
                else if r <= shore || rowOnPath || onPath(x, colPaths, cols) { g[i] = GardenLayout.open }
            }
        }

        // Beds: the rectangles between the paths.
        var bedOf = [UInt8](repeating: GardenLayout.noBed, count: cols * rows)
        var beds: [Bed] = []
        let xs = colPaths + [cols], ys = rowPaths + [rows]
        for j in 0..<rowPaths.count {
            for i in 0..<colPaths.count {
                let x0 = xs[i] + hi, x1 = xs[i + 1] - lo
                let y0 = ys[j] + hi, y1 = ys[j + 1] - lo
                guard x1 - x0 >= 6, y1 - y0 >= 6, beds.count < 250 else { continue }
                var n = 0
                for y in y0..<y1 {
                    for x in x0..<x1 where g[y * cols + x] == GardenLayout.bed { n += 1 }
                }
                // A sliver the pond has eaten is left as open ground.
                if n < 48 {
                    for y in y0..<y1 {
                        for x in x0..<x1 where g[y * cols + x] == GardenLayout.bed { g[y * cols + x] = GardenLayout.open }
                    }
                    continue
                }
                let k = UInt8(beds.count)
                for y in y0..<y1 {
                    for x in x0..<x1 where g[y * cols + x] == GardenLayout.bed { bedOf[y * cols + x] = k }
                }
                beds.append(Bed(x: x0, y: y0, w: x1 - x0, h: y1 - y0, cells: n))
            }
        }
        ground = g
        self.bedOf = bedOf
        self.beds = beds
    }

    @inline(__always)
    func isBed(_ i: Int) -> Bool { ground[i] == GardenLayout.bed }

    /// Is every cell of this rectangle (grown by `margin`, never wrapping) a cell of bed `k`?
    func fits(x: Int, y: Int, w: Int, h: Int, margin: Int, inBed k: Int) -> Bool {
        let x0 = x - margin, y0 = y - margin, x1 = x + w + margin, y1 = y + h + margin
        guard x0 >= 0, y0 >= 0, x1 <= cols, y1 <= rows else { return false }
        for yy in y0..<y1 {
            for xx in x0..<x1 where Int(bedOf[yy * cols + xx]) != k { return false }
        }
        return true
    }

    /// Make a new bed of a rectangle (clipped to the screen; water stays water): the fountain's own
    /// ground. Cells it takes from other beds leave them. Nil when there is no room for another bed.
    mutating func carveBed(x: Int, y: Int, w: Int, h: Int) -> Int? {
        guard beds.count < 250 else { return nil }
        let x0 = max(0, x), y0 = max(0, y), x1 = min(cols, x + w), y1 = min(rows, y + h)
        guard x0 < x1, y0 < y1 else { return nil }
        let k = beds.count
        var n = 0
        for yy in y0..<y1 {
            for xx in x0..<x1 {
                let i = yy * cols + xx
                guard ground[i] != GardenLayout.water else { continue }
                let old = bedOf[i]
                if old != GardenLayout.noBed { beds[Int(old)].cells -= 1 }
                ground[i] = GardenLayout.bed
                bedOf[i] = UInt8(k)
                n += 1
            }
        }
        beds.append(Bed(x: x0, y: y0, w: x1 - x0, h: y1 - y0, cells: n))
        return k
    }
}
