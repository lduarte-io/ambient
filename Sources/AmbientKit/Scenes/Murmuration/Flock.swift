import Foundation

// The starlings' storage: one block of doubles, a pointer per field (structure of arrays), and the grid
// the steering pass reads. Nothing here allocates after `init`.
//
// The grid (cells one separation-radius wide) is a counting sort of the birds aloft, so "who is close
// enough to bump into" is a walk over three short runs of neighbours, never over the whole flock.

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
    private let cursor: UnsafeMutablePointer<Int32>
    let order: UnsafeMutablePointer<Int32>
    let cellOf: UnsafeMutablePointer<Int32>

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
        cursor = .allocate(capacity: gw * gh); cursor.initialize(repeating: 0, count: gw * gh)
        order = .allocate(capacity: count); order.initialize(repeating: 0, count: count)
        cellOf = .allocate(capacity: count); cellOf.initialize(repeating: -1, count: count)

    }

    deinit {
        block.deallocate()
        state.deallocate(); wire.deallocate(); facing.deallocate(); group.deallocate()
        cellStart.deallocate(); cursor.deallocate(); order.deallocate(); cellOf.deallocate()
    }

    /// Counting-sorts the birds aloft into the grid: afterwards the birds of cell `c` are
    /// `order[cellStart[c] ..< cellStart[c + 1]]`, and a row of cells is one contiguous run.
    func buildGrid() {
        let cells = gw * gh
        cellStart.update(repeating: 0, count: cells + 1)
        let inv = 1 / cell
        for i in 0..<count {
            guard state[i] == Flock.aloft else { cellOf[i] = -1; continue }
            let cx = min(gw - 1, max(0, Int((px[i] - originX) * inv)))
            let cy = min(gh - 1, max(0, Int((py[i] - originY) * inv)))
            let c = cy * gw + cx
            cellOf[i] = Int32(c)
            cellStart[c + 1] += 1
        }
        for c in 0..<cells {
            cursor[c] = cellStart[c]
            cellStart[c + 1] += cellStart[c]
        }
        for i in 0..<count {
            let c = Int(cellOf[i])
            guard c >= 0 else { continue }
            order[Int(cursor[c])] = Int32(i)
            cursor[c] += 1
        }
    }
}
