import Foundation

// SCENE — Conway's Game of Life, shown plainly (VX-1035 plan §6 row N7).
//
// STATUS (keep current in every commit; a fresh agent adopts the branch from here)
//   ADOPTED 2026-11-22 by an Opus successor: the record is notes/vx-1035/life-clear-handoff.md (the
//   brief verbatim, the design, what was looked at, the successor's log at its end).
//   The design: one open dark field of large square cells (ClearField.swift: B3/S23 on a bounded board
//   with a hidden margin where travellers leave whole and are then retired). Four generations a second
//   on the scene's own clock. Every change is eased and coloured so the rule can be read: a birth
//   blooms from the centre in warm gold; a survivor cools by age through gold → green → teal → blue →
//   violet (ClearPalette.swift); a death shrinks out and leaves an ember that fades over seven seconds,
//   so gliders draw trails (ClearDraw.swift). Acts (ClearActs.swift, ClearStage.swift) set famous
//   patterns down a few at a time with room round them, end when the field settles (or floods), clear
//   it in a wave, and begin the next. At the pointer, the lens shows the 3 × 3 neighbourhood, the
//   count, and the centre cell's fate; left alone, the lens visits a quiet cell by itself now and then
//   (the guide). A click toggles a cell; a slow sweep after a click draws (a fast one is a hand moving
//   on and draws nothing); a click on far empty ground sets down a glider heading for the centre. The
//   clearing wave draws its front as a faint cool band.
//   DONE and LOOKED AT (every act, the wave, the lens up close, 245×160 and 864×559, the scripted hand,
//     twelve frames a minute apart): six acts (gun · clockwork · fleet · methuselah · puffer ·
//     collisions); 37 scene tests green, the fleet, the staged acts' timing, the collisions' ground and
//     the pen pinned; burn-in 15–16%; bench 0.08 ms/frame and 0.012 ms/update at 1×, 0.25 ms/frame at 16×.
//   OPEN: the merge must add life-clear to ambient.json's order and to DirectorOrderTests (places); a
//     true drag wants a button-up from the host (see the handoff's successor log).

public final class LifeClear: AmbientScene {
    public static let name = "life-clear"
    public static let summary = "Conway's Life made plain: big cells coloured by age, embers where they died; point to count neighbours, click to place"
    public static let isColor = true
    public static let group = SceneGroup.places
    public static let title = "Life, plainly"

    let size: PixelSize
    /// One cell and its one-pixel gap, in scene pixels; the cell itself is `pitch - 1` square.
    let pitch: Int
    let cell: Int
    /// Where the visible field's first cell sits.
    let originX: Int
    let originY: Int
    let field: ClearField
    var stage: ClearStage
    let inks = ClearInkTable()
    /// The empty field as pixels: the ground and its barely-visible tiles, copied under every frame.
    let ground: UnsafeMutableBufferPointer<UInt32>

    /// The scene's clock: accumulated `dt`, nothing else.
    private(set) var clock = 0.0
    /// A generation's length, in seconds: four a second.
    static let period = 0.25
    private var nextStepAt = LifeClear.period

    // The hand.
    var pointer: Vec2?
    /// 0 … 1: how present the lens is (it fades in with the pointer and out when it leaves).
    var lensPresence = 0.0
    var lensCell: (x: Int, y: Int)?
    // The guide: while no hand is on the field, the lens visits a quiet cell by itself now and then, so
    // the counting can be seen without touching anything. Decided once a generation, from the seed.
    var guideEnabled = true
    var guideCell: (x: Int, y: Int)?
    var guidePresence = 0.0
    private var guideUntil = 0
    private var guideLeaving = false
    private var guideNextAt = 40
    private var guideRNG: SplitMix64
    static let guideGenerations = 26

    /// A click on far empty ground waits a moment: if the pointer sweeps on, it was the start of a
    /// drawn line; if not, a glider is set down there.
    private var pendingGlider: (x: Int, y: Int, due: Double)?
    private var penCell: (x: Int, y: Int)?
    /// Where the pointer has gone since the scene last looked (once per clock advance): the pen draws to
    /// it only if it got there slowly. The host says when the button goes down but never when it comes
    /// up, so a drag and a click followed by the hand moving on look alike move by move; what tells them
    /// apart is pace — someone drawing goes cell by cell, a hand leaving goes fast.
    private var penAim: (x: Int, y: Int)?
    private var penUntil = 0.0
    private var penLastMove = 0.0
    private var penLeft = 0
    /// The last few clicks, for the ring that answers each: a small fixed ring buffer.
    var rings: [(x: Int, y: Int, at: Double)] = []
    static let ringCap = 8
    static let ringSeconds = 0.6
    /// How far (in cells) from anything alive a click must land to set down a glider.
    static let farFromAnything = 6
    static let penSeconds = 1.0
    static let penCells = 14
    /// Faster than this (cells a second of the scene's clock), the pointer is a hand leaving, not drawing.
    static let penSpeed = 30.0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        // Large crisp cells: five pixels and a gap on the Pro's picture, never under three.
        pitch = clamp(Int((Double(size.width) / 92).rounded()), 4, 10)
        cell = pitch - 1
        let cols = max(8, size.width / pitch), rows = max(8, size.height / pitch)
        field = ClearField(viewCols: cols, viewRows: rows)
        originX = (size.width - (field.viewCols * pitch - 1)) / 2
        originY = (size.height - (field.viewRows * pitch - 1)) / 2
        stage = ClearStage(cols: field.viewCols, rows: field.viewRows, seed: seed)
        guideRNG = SplitMix64(seed: seed ^ 0x6D1D_E1E5)
        ground = .allocate(capacity: size.count)
        ground.initialize(repeating: ClearInk.gap.packed)
        rings.reserveCapacity(LifeClear.ringCap)
        paintGround()
        stage.open(field, at: 0)
    }

    deinit { ground.deallocate() }

    /// Whether the whole visible field fits on the canvas (it does at every size the pane reaches; a
    /// canvas smaller than eight cells does not, and is then left as bare ground).
    var fieldFits: Bool {
        originX >= 0 && originY >= 0
            && originX + field.viewCols * pitch - 1 <= size.width
            && originY + field.viewRows * pitch - 1 <= size.height
    }

    public func update(dt: Double) {
        let h = dt.isFinite ? clamp(dt, 0, 0.5) : 0
        clock += h
        lookAtThePen(since: h)
        if let g = pendingGlider, clock >= g.due { setDownGlider() }
        while clock >= nextStepAt {
            let t = nextStepAt
            field.step(at: t)
            field.retire(at: t)
            stage.tick(field, at: t, period: LifeClear.period)
            tickGuide()
            nextStepAt += LifeClear.period
        }
        lensPresence = clamp(lensPresence + (pointer != nil ? h / 0.25 : -h / 0.7), 0, 1)
        let guiding = guideCell != nil && !guideLeaving && pointer == nil && lensPresence == 0
        guidePresence = clamp(guidePresence + (guiding ? h / 0.6 : -h / 0.5), 0, 1)
        if penCell != nil, clock > penUntil || clock - penLastMove > 0.3 { penCell = nil }
        rings.removeAll { clock - $0.at > LifeClear.ringSeconds }
    }

    /// The guide's turn, once a generation: leave when its visit is over (or the hand has come, or the
    /// act is ending); when it is time for another, look for a quiet cell — one of a still life's own, or
    /// an empty one beside it — where the count holds still long enough to be read.
    private func tickGuide() {
        let g = field.generation
        if guideCell != nil {
            if g >= guideUntil || pointer != nil || stage.phase != .playing { guideLeaving = true }
            if guideLeaving, guidePresence == 0 {
                guideCell = nil
                guideLeaving = false
                guideNextAt = g + 52 + Int(guideRNG.next() % 40)
            }
            return
        }
        guard guideEnabled, guideCell == nil, g >= guideNextAt, pointer == nil, stage.phase == .playing,
              field.viewCols > 12, field.viewRows > 12 else { return }
        // From a random cell, walk the field (a bounded stretch each generation) to the first old one.
        let w = field.viewCols - 8, h = field.viewRows - 8
        var at = Int(guideRNG.next() % UInt64(w * h))
        for _ in 0..<min(w * h, 900) {
            at = (at + 1) % (w * h)
            let x = 4 + at % w, y = 4 + at / w
            guard field.alive[field.index(x, y)] == 1, field.age[field.index(x, y)] >= 12 else { continue }
            // Half the visits read an empty neighbour instead: why nothing is born there.
            var c = (x: x, y: y)
            if guideRNG.next() & 1 == 0 {
                let dx = Int(guideRNG.next() % 3) - 1, dy = Int(guideRNG.next() % 3) - 1
                if !field.isAlive(x + dx, y + dy) { c = (x + dx, y + dy) }
            }
            // Only where nothing young is about: the count must hold still.
            var calm = true
            for yy in (c.y - 2)...(c.y + 2) {
                for xx in (c.x - 2)...(c.x + 2) where field.isAlive(xx, yy) && field.age[field.index(xx, yy)] < 8 {
                    calm = false
                }
            }
            guard calm else { continue }
            guideCell = c
            guideUntil = g + LifeClear.guideGenerations
            return
        }
        guideNextAt = g + 8
    }

    /// Clear the field at once and begin the given act (the tests' door, and a way to look at one act).
    func stageAct(_ kind: ClearActKind) {
        field.emptyView(at: clock)
        field.emptyMargin(at: clock)
        stage.begin(kind)
        stage.open(field, at: clock)
    }

    // MARK: The hand

    /// The visible cell under a point in scene pixels, if there is one.
    func cellAt(_ x: Double, _ y: Double) -> (x: Int, y: Int)? {
        guard x.isFinite, y.isFinite else { return nil }
        let cx = ifloor((x - Double(originX) + 0.5) / Double(pitch))
        let cy = ifloor((y - Double(originY) + 0.5) / Double(pitch))
        return field.inView(cx, cy) ? (cx, cy) : nil
    }

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointer = Vec2(x, y)
        guard let c = cellAt(x, y) else { return }
        lensCell = c
        if penCell != nil || pendingGlider != nil { penAim = c }
    }

    /// The pen's turn, once per clock advance: the pointer went from the pen (or a pending glider's cell)
    /// to `penAim`. Slowly, and the line is drawn — a pending glider becomes the line's first cell
    /// instead. Fast, and it was a hand moving on: the pen lifts, and a pending glider stays pending.
    private func lookAtThePen(since h: Double) {
        guard let aim = penAim else { return }
        penAim = nil
        guard let from = penCell ?? pendingGlider.map({ (x: $0.x, y: $0.y) }), aim.x != from.x || aim.y != from.y
        else { return }
        let step = max(abs(aim.x - from.x), abs(aim.y - from.y))
        guard Double(step) <= LifeClear.penSpeed * max(h, 1.0 / 60) else {
            penCell = nil
            return
        }
        if let g = pendingGlider {
            pendingGlider = nil
            field.set(g.x, g.y, at: clock)
            startPen(at: (g.x, g.y))
        }
        guard let pen = penCell else { return }
        drawLine(from: pen, to: aim)
        penCell = penLeft > 0 ? aim : nil
        penLastMove = clock
    }

    public func pointerLeft() {
        pointer = nil
        penCell = nil
        penAim = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        if pendingGlider != nil { setDownGlider() }
        penCell = nil
        penAim = nil
        guard let c = cellAt(x, y) else { return }
        lensCell = c
        if rings.count >= LifeClear.ringCap { rings.removeFirst() }
        rings.append((c.x, c.y, clock))
        if field.isAlive(c.x, c.y) {
            field.kill(c.x, c.y, at: clock)
        } else if !field.anyAlive(near: c.x, c.y, within: LifeClear.farFromAnything) {
            pendingGlider = (c.x, c.y, clock + 0.16)
        } else {
            field.set(c.x, c.y, at: clock)
            startPen(at: c)
        }
    }

    private func startPen(at c: (x: Int, y: Int)) {
        penCell = c
        penUntil = clock + LifeClear.penSeconds
        penLastMove = clock
        penLeft = LifeClear.penCells
    }

    /// A glider, centred on the clicked cell, heading for the middle of the field.
    private func setDownGlider() {
        guard let g = pendingGlider else { return }
        pendingGlider = nil
        let dx = g.x * 2 < field.viewCols ? 1 : -1
        let dy = g.y * 2 < field.viewRows ? 1 : -1
        let x = clamp(g.x - 1, 0, field.viewCols - 3), y = clamp(g.y - 1, 0, field.viewRows - 3)
        field.place(ClearLibrary.glider(dx: dx, dy: dy), atX: x, y: y, time: clock)
    }

    /// Every cell on the straight line from one cell to another comes alive (the first is already).
    private func drawLine(from a: (x: Int, y: Int), to b: (x: Int, y: Int)) {
        var x = a.x, y = a.y
        let dx = abs(b.x - a.x), dy = abs(b.y - a.y)
        let sx = a.x < b.x ? 1 : -1, sy = a.y < b.y ? 1 : -1
        var err = dx - dy
        while (x != b.x || y != b.y), penLeft > 0 {
            let e2 = 2 * err
            if e2 > -dy { err -= dy; x += sx }
            if e2 < dx { err += dx; y += sy }
            field.set(x, y, at: clock)
            penLeft -= 1
        }
    }
}
