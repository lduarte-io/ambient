import Foundation

// The Life garden's soil: Conway's Life (B3/S23) on a torus, plus the two small memories every cell
// keeps for the garden that grows on it. `step()` is the rule and nothing but the rule; everything the
// gardener does (planting, withering, pruning) goes through `sow` and `kill` between steps.

final class LifeField {
    let cols: Int
    let rows: Int
    let count: Int
    /// 1 = alive. Swapped with a scratch buffer on every step, so never hold this pointer across one.
    private(set) var alive: UnsafeMutableBufferPointer<UInt8>
    private var scratch: UnsafeMutableBufferPointer<UInt8>
    /// How long this spot has been lit, lately: +2 for every generation alive, −1 for every generation
    /// dead. A spot lit more than a third of the time climbs; anything else stays near zero. It is both
    /// the age the garden draws and the burn-in meter the gardener withers by.
    let heat: UnsafeMutableBufferPointer<UInt16>
    /// Generations since this cell was last alive: 0 while alive, 1 the step it died, 255 = long ago
    /// or never.
    let since: UnsafeMutableBufferPointer<UInt8>
    /// What the last step did here: 0 nothing new, 1 a birth, 2 a birth on fresh ground.
    let born: UnsafeMutableBufferPointer<UInt8>

    private(set) var generation = 0
    private(set) var population = 0
    /// The last step's births, deaths, and births onto ground nothing has lived on for `novelAfter`
    /// generations (what tells a garden that is going somewhere from one that only blinks).
    private(set) var births = 0
    private(set) var deaths = 0
    private(set) var novelBirths = 0

    static let novelAfter: UInt8 = 24
    static let heatCeiling: UInt16 = 60_000

    init(cols: Int, rows: Int) {
        self.cols = max(3, cols)
        self.rows = max(3, rows)
        count = self.cols * self.rows
        alive = .allocate(capacity: count)
        alive.initialize(repeating: 0)
        scratch = .allocate(capacity: count)
        scratch.initialize(repeating: 0)
        heat = .allocate(capacity: count)
        heat.initialize(repeating: 0)
        since = .allocate(capacity: count)
        since.initialize(repeating: 255)
        born = .allocate(capacity: count)
        born.initialize(repeating: 0)
    }

    deinit {
        alive.deallocate()
        scratch.deallocate()
        heat.deallocate()
        since.deallocate()
        born.deallocate()
    }

    /// The cell at (x, y), wrapping both ways.
    @inline(__always)
    func index(_ x: Int, _ y: Int) -> Int {
        var cx = x % cols, cy = y % rows
        if cx < 0 { cx += cols }
        if cy < 0 { cy += rows }
        return cy * cols + cx
    }

    @inline(__always)
    func isAlive(_ x: Int, _ y: Int) -> Bool { alive[index(x, y)] == 1 }

    /// Bring a cell to life by hand. True when it was dead.
    @discardableResult
    func sow(_ i: Int) -> Bool {
        guard alive[i] == 0 else { return false }
        alive[i] = 1
        since[i] = 0
        population += 1
        return true
    }

    /// End a cell by hand. True when it was alive.
    @discardableResult
    func kill(_ i: Int) -> Bool {
        guard alive[i] == 1 else { return false }
        alive[i] = 0
        since[i] = 1
        population -= 1
        return true
    }

    func clear() {
        alive.update(repeating: 0)
        heat.update(repeating: 0)
        since.update(repeating: 255)
        born.update(repeating: 0)
        population = 0
        births = 0
        deaths = 0
        novelBirths = 0
    }

    /// The live cells in a `w × h` rectangle whose top-left is (x, y), wrapping.
    func population(x: Int, y: Int, w: Int, h: Int) -> Int {
        var n = 0
        for dy in 0..<h {
            for dx in 0..<w { n += Int(alive[index(x + dx, y + dy)]) }
        }
        return n
    }

    /// One generation of B3/S23: a dead cell with exactly three live neighbours is born; a live cell
    /// with two or three survives; everything else is dead.
    func step() {
        let w = cols, h = rows
        let a = alive, n = scratch
        var pop = 0, born = 0, died = 0, novel = 0
        for y in 0..<h {
            let up = (y == 0 ? h - 1 : y - 1) * w, mid = y * w, down = (y == h - 1 ? 0 : y + 1) * w
            for x in 0..<w {
                let l = x == 0 ? w - 1 : x - 1, r = x == w - 1 ? 0 : x + 1
                let c = Int(a[up + l]) + Int(a[up + x]) + Int(a[up + r])
                    + Int(a[mid + l]) + Int(a[mid + r])
                    + Int(a[down + l]) + Int(a[down + x]) + Int(a[down + r])
                let i = mid + x
                let was = a[i]
                let now: UInt8 = (c == 3 || (c == 2 && was == 1)) ? 1 : 0
                n[i] = now
                var b: UInt8 = 0
                if now == 1 {
                    pop += 1
                    if was == 0 {
                        born += 1
                        b = 1
                        if since[i] >= LifeField.novelAfter { novel += 1; b = 2 }
                    }
                    since[i] = 0
                    if heat[i] < LifeField.heatCeiling { heat[i] += 2 }
                } else {
                    if was == 1 {
                        died += 1
                        since[i] = 1
                    } else if since[i] < 255 {
                        since[i] += 1
                    }
                    if heat[i] > 0 { heat[i] -= 1 }
                }
                self.born[i] = b
            }
        }
        swap(&alive, &scratch)
        generation += 1
        population = pop
        births = born
        deaths = died
        novelBirths = novel
    }
}
