import Foundation

// The starlings' storage: one block of doubles, a pointer per field (structure of arrays), and the grid
// the steering pass reads. Nothing here allocates after `init`.
//
// The grid (cells one separation-radius wide) is a counting sort of the birds aloft, so "who is close
// enough to bump into" is a walk over three short runs of neighbours, never over the whole flock. Each
// sort writes only the stretch of the grid a bird aloft can look at, not the whole canvas's cells.

final class Flock {
    static let aloft: UInt8 = 0
    /// Committed to a perch: flying straight at its place on the wire.
    static let landing: UInt8 = 1
    static let perched: UInt8 = 2
    /// On the wire, startled, about to go (the take-off wave has not reached it yet).
    static let waiting: UInt8 = 3

    let count: Int
    private let block: UnsafeMutablePointer<Double>
    private static let fields = 24

    /// World position: x and y are scene pixels at depth 0; z is depth (positive = farther away).
    let px, py, pz: UnsafeMutablePointer<Double>
    let vx, vy, vz: UnsafeMutablePointer<Double>
    /// The steering acceleration from the last neighbour pass.
    let ax, ay, az: UnsafeMutablePointer<Double>
    /// Where the bird shows on the canvas (perspective applied).
    let sx, sy: UnsafeMutablePointer<Double>
    /// How hard it is turning, 0…1 and a little over: a banking bird shows its wings.
    let bank: UnsafeMutablePointer<Double>
    let phase, rate: UnsafeMutablePointer<Double>
    /// Seconds of fright left; `fleeX/Y` is the way it bolts while frightened.
    let panic, fleeX, fleeY: UnsafeMutablePointer<Double>
    /// Aloft while the flock is settling: seconds until it commits to its perch. Waiting: seconds until
    /// it takes off.
    let timer: UnsafeMutablePointer<Double>
    let slotX: UnsafeMutablePointer<Double>
    /// This bird's own pace, around 1.
    let temper: UnsafeMutablePointer<Double>
    /// The bird's place in the flock's body: how far back along it (0 the head, 1 the tail), and where
    /// in its cross-section (a point of the unit disc).
    let lag, across, thick: UnsafeMutablePointer<Double>

    let state: UnsafeMutablePointer<UInt8>
    let wire: UnsafeMutablePointer<UInt8>
    let facing: UnsafeMutablePointer<UInt8>
    let group: UnsafeMutablePointer<UInt8>

    let originX: Double, originY: Double
    let cell: Double
    let gw: Int, gh: Int
    let cellStart: UnsafeMutablePointer<Int32>
    let order: UnsafeMutablePointer<Int32>
    let cellOf: UnsafeMutablePointer<Int32>
    /// The birds aloft's positions in `order`'s order (`gridX[q]` is `px[order[q]]`), so the steering
    /// pass's walk over a run of cells reads them one after another.
    let gridX, gridY, gridZ: UnsafeMutablePointer<Double>
    /// The steering pass's scratch: one bird's near neighbours (their places in `order`), in the order
    /// the grid walk meets them. Room for the whole flock and one more.
    let near: UnsafeMutablePointer<Int32>
    /// Each bird's four noises (`Murmuration.birdNoise`): the lattice cell each was last asked in, and
    /// its two hashed values there.
    let noiseAt: UnsafeMutablePointer<Int64>
    let noiseLo, noiseHi: UnsafeMutablePointer<Double>

    init(count: Int, width: Double, height: Double, cell: Double) {
        self.count = count
        block = .allocate(capacity: count * Flock.fields)
        block.initialize(repeating: 0, count: count * Flock.fields)
        var next = block
        func field() -> UnsafeMutablePointer<Double> {
            defer { next += count }
            return next
        }
        px = field(); py = field(); pz = field()
        vx = field(); vy = field(); vz = field()
        ax = field(); ay = field(); az = field()
        sx = field(); sy = field()
        bank = field(); phase = field(); rate = field()
        panic = field(); fleeX = field(); fleeY = field()
        timer = field(); slotX = field(); temper = field()
        lag = field(); across = field(); thick = field()

        state = .allocate(capacity: count); state.initialize(repeating: 0, count: count)
        wire = .allocate(capacity: count); wire.initialize(repeating: 0, count: count)
        facing = .allocate(capacity: count); facing.initialize(repeating: 0, count: count)
        group = .allocate(capacity: count); group.initialize(repeating: 0, count: count)

        // The grid covers the canvas and a generous margin; a bird beyond it is clamped into the rim.
        originX = -0.25 * width
        originY = -0.25 * height
        self.cell = cell
        gw = Int((1.5 * width / cell).rounded(.up)) + 1
        gh = Int((1.5 * height / cell).rounded(.up)) + 1
        cellStart = .allocate(capacity: gw * gh + 1); cellStart.initialize(repeating: 0, count: gw * gh + 1)
        order = .allocate(capacity: count); order.initialize(repeating: 0, count: count)
        cellOf = .allocate(capacity: count); cellOf.initialize(repeating: -1, count: count)
        func doubles() -> UnsafeMutablePointer<Double> {
            let p = UnsafeMutablePointer<Double>.allocate(capacity: count)
            p.initialize(repeating: 0, count: count)
            return p
        }
        gridX = doubles(); gridY = doubles(); gridZ = doubles()
        near = .allocate(capacity: count + 1); near.initialize(repeating: 0, count: count + 1)
        noiseAt = .allocate(capacity: 4 * count); noiseAt.initialize(repeating: .min, count: 4 * count)
        noiseLo = .allocate(capacity: 4 * count); noiseLo.initialize(repeating: 0, count: 4 * count)
        noiseHi = .allocate(capacity: 4 * count); noiseHi.initialize(repeating: 0, count: 4 * count)
    }

    deinit {
        block.deallocate()
        state.deallocate(); wire.deallocate(); facing.deallocate(); group.deallocate()
        cellStart.deallocate(); order.deallocate(); cellOf.deallocate()
        gridX.deallocate(); gridY.deallocate(); gridZ.deallocate(); near.deallocate()
        noiseAt.deallocate(); noiseLo.deallocate(); noiseHi.deallocate()
    }

    /// Counting-sorts the birds aloft into the grid: afterwards the birds of cell `c` are
    /// `order[cellStart[c] ..< cellStart[c + 1]]`, in index order, and a row of cells is one contiguous
    /// run. Only the entries a bird aloft can read are written — from one row and one cell before the
    /// first occupied cell to one row and two cells past the last (`steer` reads the 3 × 3 cells round a
    /// bird) — each holding what a sort of the whole grid would: the number of birds in the cells before
    /// it. Entries outside that stretch keep an older sort's values and are never read.
    func buildGrid() {
        let cells = gw * gh
        let inv = 1 / cell
        var lo = cells, hi = -1
        var total: Int32 = 0
        for i in 0..<count {
            guard state[i] == Flock.aloft else { cellOf[i] = -1; continue }
            let cx = min(gw - 1, max(0, Int((px[i] - originX) * inv)))
            let cy = min(gh - 1, max(0, Int((py[i] - originY) * inv)))
            let c = cy * gw + cx
            cellOf[i] = Int32(c)
            if c < lo { lo = c }
            if c > hi { hi = c }
            total += 1
        }
        guard hi >= 0 else { return }
        let from = max(0, lo - gw - 1), to = min(cells, hi + gw + 2)
        // Each occupied cell's count, then the running total through it (none before the first)…
        (cellStart + from).update(repeating: 0, count: hi + 1 - from)
        for i in 0..<count {
            let c = Int(cellOf[i])
            if c >= 0 { cellStart[c] += 1 }
        }
        var run: Int32 = 0
        for c in lo...hi {
            run += cellStart[c]
            cellStart[c] = run
        }
        if to > hi { (cellStart + hi + 1).update(repeating: total, count: to - hi) }
        // …then each bird placed from the end of its cell backward, the last bird first: a cell's birds
        // lie in index order, and its entry ends on its first bird — the number before it.
        var i = count - 1
        while i >= 0 {
            let c = Int(cellOf[i])
            if c >= 0 {
                cellStart[c] -= 1
                order[Int(cellStart[c])] = Int32(i)
            }
            i -= 1
        }
        for q in 0..<Int(total) {
            let j = Int(order[q])
            gridX[q] = px[j]; gridY[q] = py[j]; gridZ[q] = pz[j]
        }
    }
}
