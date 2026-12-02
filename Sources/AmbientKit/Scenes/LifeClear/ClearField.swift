import Foundation

// life-clear's field: Conway's Life (B3/S23) on one open, bounded board, plus the few memories every cell
// keeps so the picture can show what the rule just did — when it was born, how many generations it has
// lived, when it died. `step(at:)` is the rule and nothing but the rule; the soft border (`retire`), the
// clearing wave and the hand go through `set` and `kill` between steps.
//
// The board is the visible field plus a hidden margin on every side. Beyond the board every cell is dead,
// always. A glider that leaves the visible field keeps going into the margin, whole, and once it is
// wholly out of sight `retire` ends it: nothing bounces back, nothing piles up at the edge.

final class ClearField {
    /// The visible field, in cells.
    let viewCols: Int
    let viewRows: Int
    /// Hidden cells beyond the visible field on every side (the outermost ring is always dead).
    static let margin = 16
    /// The whole board: the view, the margin, the dead ring.
    let cols: Int
    let rows: Int
    let count: Int

    /// 1 = alive. Swapped with a scratch buffer on every step, so never hold this pointer across one.
    private(set) var alive: UnsafeMutableBufferPointer<UInt8>
    private var scratch: UnsafeMutableBufferPointer<UInt8>
    /// Generations this cell has lived since its birth (0 the generation it is born). Kept after it
    /// dies — the age it died at — until it is born again.
    let age: UnsafeMutableBufferPointer<UInt16>
    /// The scene's clock when this cell was last born, and when it last died (`never` = not yet).
    let bornAt: UnsafeMutableBufferPointer<Double>
    let diedAt: UnsafeMutableBufferPointer<Double>
    /// The generation this cell was last alive in (`Int32.min / 2` = never): what tells new ground from
    /// a path walked again and again.
    let lastAlive: UnsafeMutableBufferPointer<Int32>

    /// The soft border's scratch: which cells this pass has looked at, and the group being gathered.
    private let visited: UnsafeMutableBufferPointer<UInt32>
    private let queue: UnsafeMutableBufferPointer<Int32>
    private var stamp: UInt32 = 0

    static let never = -1.0e12
    static let ageCeiling: UInt16 = 60_000
    /// A birth on ground nothing has lived on for this many generations is news.
    static let novelAfter: Int32 = 72

    private(set) var generation = 0
    /// Live cells in the visible field, after the last step or edit.
    private(set) var population = 0
    /// The last step's births, deaths, and births onto new ground (visible field only).
    private(set) var births = 0
    private(set) var deaths = 0
    private(set) var novelBirths = 0

    init(viewCols: Int, viewRows: Int) {
        self.viewCols = max(8, viewCols)
        self.viewRows = max(8, viewRows)
        cols = self.viewCols + 2 * ClearField.margin
        rows = self.viewRows + 2 * ClearField.margin
        count = cols * rows
        alive = .allocate(capacity: count)
        alive.initialize(repeating: 0)
        scratch = .allocate(capacity: count)
        scratch.initialize(repeating: 0)
        age = .allocate(capacity: count)
        age.initialize(repeating: 0)
        bornAt = .allocate(capacity: count)
        bornAt.initialize(repeating: ClearField.never)
        diedAt = .allocate(capacity: count)
        diedAt.initialize(repeating: ClearField.never)
        lastAlive = .allocate(capacity: count)
        lastAlive.initialize(repeating: Int32.min / 2)
        visited = .allocate(capacity: count)
        visited.initialize(repeating: 0)
        queue = .allocate(capacity: count)
        queue.initialize(repeating: 0)
    }

    deinit {
        alive.deallocate()
        scratch.deallocate()
        age.deallocate()
        bornAt.deallocate()
        diedAt.deallocate()
        lastAlive.deallocate()
        visited.deallocate()
        queue.deallocate()
    }

    /// The board index of the visible cell (vx, vy). The caller keeps it inside the board.
    @inline(__always)
    func index(_ vx: Int, _ vy: Int) -> Int { (vy + ClearField.margin) * cols + vx + ClearField.margin }

    @inline(__always)
    func inView(_ vx: Int, _ vy: Int) -> Bool { vx >= 0 && vy >= 0 && vx < viewCols && vy < viewRows }

    /// Whether (vx, vy) is a cell the rule runs on (the view and the margin, not the dead ring).
    @inline(__always)
    func onBoard(_ vx: Int, _ vy: Int) -> Bool {
        let m = ClearField.margin - 1
        return vx >= -m && vy >= -m && vx < viewCols + m && vy < viewRows + m
    }

    @inline(__always)
    func isAlive(_ vx: Int, _ vy: Int) -> Bool { onBoard(vx, vy) && alive[index(vx, vy)] == 1 }

    /// How many of the eight neighbours of (vx, vy) are alive: the whole rule counts only this.
    func neighbours(_ vx: Int, _ vy: Int) -> Int {
        var n = 0
        for dy in -1...1 {
            for dx in -1...1 where !(dx == 0 && dy == 0) {
                if isAlive(vx + dx, vy + dy) { n += 1 }
            }
        }
        return n
    }

    /// Conway's rule as a function: what a cell with `n` live neighbours is next.
    @inline(__always)
    static func lives(alive: Bool, neighbours n: Int) -> Bool { n == 3 || (alive && n == 2) }

    /// One generation of B3/S23 over the whole board, stamped with the scene's clock.
    func step(at time: Double) {
        let w = cols
        let a = alive, s = scratch
        generation += 1
        let gen = Int32(truncatingIfNeeded: generation)
        var born = 0, died = 0, novel = 0, pop = 0
        let m = ClearField.margin
        // The outermost ring is never written: it stays dead and saves every bounds check.
        for y in 1..<(rows - 1) {
            let row = y * w
            let visibleRow = y >= m && y < rows - m
            for x in 1..<(w - 1) {
                let i = row + x
                let n = Int(a[i - w - 1]) + Int(a[i - w]) + Int(a[i - w + 1])
                    + Int(a[i - 1]) + Int(a[i + 1])
                    + Int(a[i + w - 1]) + Int(a[i + w]) + Int(a[i + w + 1])
                let was = a[i] == 1
                let now = n == 3 || (was && n == 2)
                s[i] = now ? 1 : 0
                guard was || now else { continue }
                let visible = visibleRow && x >= m && x < w - m
                if now {
                    if was {
                        if age[i] < ClearField.ageCeiling { age[i] += 1 }
                    } else {
                        age[i] = 0
                        bornAt[i] = time
                        if visible {
                            born += 1
                            if gen &- lastAlive[i] > ClearField.novelAfter { novel += 1 }
                        }
                    }
                    lastAlive[i] = gen
                    if visible { pop += 1 }
                } else {
                    diedAt[i] = time
                    if visible { died += 1 }
                }
            }
        }
        alive = s
        scratch = a
        births = born
        deaths = died
        novelBirths = novel
        population = pop
    }

    /// The soft border. In the hidden margin the rule runs as it does anywhere, so a traveller crossing
    /// the edge of the picture is never cut or bounced: it simply goes on. Once a group of cells is
    /// wholly out of sight — nothing of it within two cells of anything alive in the picture — the whole
    /// group is ended at once. Gliders and ships leave whole and are gone; wreckage out there never
    /// drifts back.
    func retire(at time: Double) {
        stamp &+= 1
        if stamp == 0 {
            visited.update(repeating: 0)
            stamp = 1
        }
        let m = ClearField.margin
        let w = cols, h = rows
        for y in 1..<(h - 1) {
            let hiddenRow = y < m || y >= h - m
            var x = 1
            while x < w - 1 {
                // In a visible row only the two ends are hidden: skip the picture.
                if !hiddenRow, x == m { x = w - m }
                let i = y * w + x
                x += 1
                guard alive[i] == 1, visited[i] != stamp else { continue }
                // Gather the group this hidden cell belongs to (cells within two of one another).
                visited[i] = stamp
                queue[0] = Int32(i)
                var head = 0, tail = 1
                var anchored = false
                while head < tail {
                    let c = Int(queue[head])
                    head += 1
                    let cx = c % w, cy = c / w
                    for yy in max(1, cy - 2)...min(h - 2, cy + 2) {
                        let hiddenY = yy < m || yy >= h - m
                        for xx in max(1, cx - 2)...min(w - 2, cx + 2) {
                            let j = yy * w + xx
                            guard alive[j] == 1 else { continue }
                            if hiddenY || xx < m || xx >= w - m {
                                if visited[j] != stamp {
                                    visited[j] = stamp
                                    queue[tail] = Int32(j)
                                    tail += 1
                                }
                            } else {
                                anchored = true
                            }
                        }
                    }
                }
                guard !anchored else { continue }
                for k in 0..<tail {
                    let j = Int(queue[k])
                    alive[j] = 0
                    diedAt[j] = time
                }
            }
        }
    }

    /// Bring a visible cell to life by hand. True when it was dead.
    @discardableResult
    func set(_ vx: Int, _ vy: Int, at time: Double) -> Bool {
        guard inView(vx, vy) else { return false }
        let i = index(vx, vy)
        guard alive[i] == 0 else { return false }
        alive[i] = 1
        age[i] = 0
        bornAt[i] = time
        lastAlive[i] = Int32(truncatingIfNeeded: generation)
        population += 1
        return true
    }

    /// End a visible cell by hand; it dies at `time` (which may be a moment from now: the clearing wave
    /// staggers its deaths inside one generation). True when it was alive.
    @discardableResult
    func kill(_ vx: Int, _ vy: Int, at time: Double) -> Bool {
        guard inView(vx, vy) else { return false }
        let i = index(vx, vy)
        guard alive[i] == 1 else { return false }
        alive[i] = 0
        diedAt[i] = time
        population -= 1
        return true
    }

    /// End everything in the hidden margin at once (the clearing wave's last act).
    func emptyMargin(at time: Double) {
        let m = ClearField.margin
        for y in 1..<(rows - 1) {
            let visibleRow = y >= m && y < rows - m
            for x in 1..<(cols - 1) where alive[y * cols + x] == 1 {
                if visibleRow && x >= m && x < cols - m { continue }
                alive[y * cols + x] = 0
                diedAt[y * cols + x] = time
            }
        }
    }

    /// End every visible cell at once.
    func emptyView(at time: Double) {
        guard population > 0 else { return }
        for y in 0..<viewRows {
            for x in 0..<viewCols { kill(x, y, at: time) }
        }
    }

    /// Lay a pattern down with its top-left at (vx, vy). Cells off the visible field are left out.
    /// Returns how many cells it brought to life.
    @discardableResult
    func place(_ p: ClearPattern, atX vx: Int, y vy: Int, time: Double) -> Int {
        var n = 0
        for y in 0..<p.height {
            for x in 0..<p.width where p.at(x, y) {
                if set(vx + x, vy + y, at: time) { n += 1 }
            }
        }
        return n
    }

    /// Whether any cell is alive within `r` cells of (vx, vy) (a square neighbourhood).
    func anyAlive(near vx: Int, _ vy: Int, within r: Int) -> Bool {
        for y in (vy - r)...(vy + r) {
            for x in (vx - r)...(vx + r) where isAlive(x, y) { return true }
        }
        return false
    }

    /// Whether the rectangle (in visible cells) and a border of `pad` cells round it hold nothing alive.
    func isClear(x: Int, y: Int, w: Int, h: Int, pad: Int) -> Bool {
        for yy in (y - pad)..<(y + h + pad) {
            for xx in (x - pad)..<(x + w + pad) where isAlive(xx, yy) { return false }
        }
        return true
    }
}
