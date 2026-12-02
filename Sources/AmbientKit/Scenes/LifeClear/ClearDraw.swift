import Foundation

// life-clear's picture. The ground is painted once (dark, with tiles a shade lighter than the gaps
// between them: the barely-visible grid) and copied under every frame. Then every visible cell that is
// alive, dying or lately dead is painted as a square inside its tile — the bloom of a birth, the ink of
// its age, the shrinking of a death, the ember after — and last the lens and the click rings.

extension LifeClear {
    /// How long a birth takes to bloom from its centre, and a death to shrink into it.
    static let bloomSeconds = 0.21
    static let shrinkSeconds = 0.21
    /// A cell this old (generations) has reached the last ink and breathes.
    static let breathingAge = 64

    /// How strongly the cell (vx, vy) paints: dimmer in the two outermost rings (the soft border).
    @inline(__always)
    func borderLevel(_ vx: Int, _ vy: Int) -> Int {
        min(2, min(min(vx, vy), min(field.viewCols - 1 - vx, field.viewRows - 1 - vy)))
    }

    /// The ground: gaps, and a tile for every cell.
    func paintGround() {
        ground.update(repeating: ClearInk.gap.packed)
        guard fieldFits else { return }
        let w = size.width
        for vy in 0..<field.viewRows {
            for vx in 0..<field.viewCols {
                let strength = ClearInk.borderStrength[borderLevel(vx, vy)]
                let c = ClearInk.gap.mixed(ClearInk.tile, strength).packed
                let x0 = originX + vx * pitch, y0 = originY + vy * pitch
                for yy in 0..<cell {
                    let row = (y0 + yy) * w + x0
                    for xx in 0..<cell { ground[row + xx] = c }
                }
            }
        }
    }

    public func draw(into canvas: ColorCanvas) {
        guard canvas.width == size.width, canvas.height == size.height, fieldFits,
              let dst = canvas.pixels.baseAddress, let src = ground.baseAddress else {
            canvas.clear(ClearInk.gap)
            return
        }
        dst.update(from: src, count: size.count)
        let px = canvas.pixels
        let w = size.width
        let t = clock
        let s = cell
        // The sizes a square passes through as it blooms: 1, 3, 5 for a five-pixel cell.
        let steps = (s + 1) / 2
        let stride = ClearInkTable.stride
        let breath = t * 0.4
        let emberSeconds = ClearInk.emberSeconds
        let emberTotal = emberSeconds.reduce(0, +)
        paintWaveFront(px, w)
        inks.packed.withUnsafeBufferPointer { ink in
            ClearInk.inkForAge.withUnsafeBufferPointer { inkForAge in
                for vy in 0..<field.viewRows {
                    let y0 = originY + vy * pitch
                    for vx in 0..<field.viewCols {
                        let i = field.index(vx, vy)
                        let living = field.alive[i] == 1
                        let sinceDeath = t - field.diedAt[i]
                        guard living || sinceDeath < LifeClear.shrinkSeconds + emberTotal else { continue }
                        let x0 = originX + vx * pitch
                        let base = borderLevel(vx, vy) * stride
                        let age = Int(field.age[i])
                        var ageInk = age < 64 ? Int(inkForAge[age]) : ClearInk.oldest
                        if age >= LifeClear.breathingAge, Int(breath + Double(vx + vy) * 0.11) & 1 == 1 {
                            ageInk = ClearInk.oldest + 1
                        }
                        // A death the clearing wave has set for a moment from now still stands.
                        if living || sinceDeath < 0 {
                            let bloom = (t - field.bornAt[i]) / LifeClear.bloomSeconds
                            var inset = 0
                            if living, bloom < 1 {
                                let k = min(steps - 1, Int(max(0, bloom) * Double(steps)))
                                inset = steps - 1 - k
                                if age == 0, bloom < 0.55 { ageInk = ClearInk.flash }
                            }
                            fill(px, w, x0 + inset, y0 + inset, s - 2 * inset, ink[base + ageInk])
                            continue
                        }
                        // Dead: the ember on the tile, and for a moment the cell shrinking into it.
                        var e = 0
                        if sinceDeath >= LifeClear.shrinkSeconds {
                            var left = sinceDeath - LifeClear.shrinkSeconds
                            while e < emberSeconds.count - 1, left >= emberSeconds[e] {
                                left -= emberSeconds[e]
                                e += 1
                            }
                        }
                        fill(px, w, x0, y0, s, ink[base + ClearInkTable.emberBase + e])
                        if sinceDeath < LifeClear.shrinkSeconds {
                            // Already a size smaller on the first frame: a death never reads as a pause.
                            let k = 1 + min(max(0, steps - 2), Int(sinceDeath / LifeClear.shrinkSeconds * Double(steps - 1)))
                            let side = s - 2 * k
                            if side > 0 { fill(px, w, x0 + k, y0 + k, side, ink[base + ClearInkTable.dying]) }
                        }
                    }
                }
            }
        }
        drawRings(canvas)
        if lensPresence > 0.02, let c = lensCell {
            drawLens(canvas, at: c, presence: Float(lensPresence))
        } else if guidePresence > 0.02, let c = guideCell {
            drawLens(canvas, at: c, presence: Float(guidePresence * 0.85))
        }
    }

    /// The clearing wave's front: a band of lit tiles about two and a half cells deep, travelling exactly
    /// where the wave is ending cells, so a newcomer sees the field being wiped for a new arrangement
    /// rather than things dying at random. The two outermost rings keep their dim border.
    private func paintWaveFront(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int) {
        guard let front = stage.waveFront(at: clock, period: LifeClear.period) else { return }
        let band = 2.5 / max(1, stage.waveReach)
        guard front >= 0, front < 1 + band else { return }
        let bright = ClearInk.sheen[0].packed, dim = ClearInk.sheen[1].packed
        for vy in 2..<(field.viewRows - 2) {
            let y0 = originY + vy * pitch
            for vx in 2..<(field.viewCols - 2) {
                let behind = front - stage.waveDistance(vx, vy)
                guard behind >= 0, behind < band else { continue }
                fill(px, w, originX + vx * pitch, y0, cell, behind < band * 0.4 ? bright : dim)
            }
        }
    }

    @inline(__always)
    private func fill(_ px: UnsafeMutableBufferPointer<UInt32>, _ w: Int, _ x0: Int, _ y0: Int, _ side: Int, _ c: UInt32) {
        for yy in 0..<side {
            let row = (y0 + yy) * w + x0
            for xx in 0..<side { px[row + xx] = c }
        }
    }

    /// The outline one pixel outside the cells (cx0 … cx1) × (cy0 … cy1): it runs in the gaps.
    private func frame(_ canvas: ColorCanvas, cx0: Int, cy0: Int, cx1: Int, cy1: Int, _ c: RGB, _ alpha: Float) {
        let x0 = originX + cx0 * pitch - 1, y0 = originY + cy0 * pitch - 1
        let x1 = originX + (cx1 + 1) * pitch - 1, y1 = originY + (cy1 + 1) * pitch - 1
        for x in x0...x1 {
            canvas.blend(x, y0, c, alpha)
            canvas.blend(x, y1, c, alpha)
        }
        for y in (y0 + 1)..<y1 {
            canvas.blend(x0, y, c, alpha)
            canvas.blend(x1, y, c, alpha)
        }
    }

    /// Each click answers with a small square ring that opens from the cell and is gone.
    private func drawRings(_ canvas: ColorCanvas) {
        for r in rings {
            let u = (clock - r.at) / LifeClear.ringSeconds
            guard u >= 0, u < 1 else { continue }
            let reach = Int(u * 3)
            frame(canvas, cx0: r.x - reach, cy0: r.y - reach, cx1: r.x + reach, cy1: r.y + reach,
                  ClearInk.ring, Float(0.8 * (1 - u)))
        }
    }

    /// The rule made visible at the pointer: the 3 × 3 neighbourhood outlined, each live neighbour
    /// (the ones being counted) ringed, the count as a small digit, and the centre cell marked with what
    /// the count means for it — to be born, to survive, to die.
    private func drawLens(_ canvas: ColorCanvas, at c: (x: Int, y: Int), presence a: Float) {
        let n = field.neighbours(c.x, c.y)
        let living = field.isAlive(c.x, c.y)
        let next = ClearField.lives(alive: living, neighbours: n)
        let fate: RGB = next ? (living ? ClearInk.fateSurvives : ClearInk.fateBorn)
            : (living ? ClearInk.fateDies : ClearInk.fateNothing)
        frame(canvas, cx0: c.x - 1, cy0: c.y - 1, cx1: c.x + 1, cy1: c.y + 1, ClearInk.lensFrame, 0.55 * a)
        for dy in -1...1 {
            for dx in -1...1 where !(dx == 0 && dy == 0) && field.isAlive(c.x + dx, c.y + dy) {
                frame(canvas, cx0: c.x + dx, cy0: c.y + dy, cx1: c.x + dx, cy1: c.y + dy, ClearInk.lensCounted, 0.85 * a)
            }
        }
        frame(canvas, cx0: c.x, cy0: c.y, cx1: c.x, cy1: c.y, fate, a)
        // The centre's mark: a gold seed where a cell is about to be born, a dark heart in one about to die.
        let x0 = originX + c.x * pitch, y0 = originY + c.y * pitch
        let dot = cell >= 6 ? 2 : 1
        let inset = (cell - dot) / 2
        if next != living {
            let mark = living ? ClearInk.gap : ClearInk.fateBorn
            for yy in 0..<dot {
                for xx in 0..<dot { canvas.blend(x0 + inset + xx, y0 + inset + yy, mark, a) }
            }
        }
        // The count, beside the neighbourhood's top-right corner (or its left, at the field's edge).
        let k = max(1, pitch / 3)
        let right = originX + (c.x + 2) * pitch + 1
        let dx0 = right + 3 * k + 1 < size.width ? right : originX + (c.x - 1) * pitch - 3 - 3 * k
        let dy0 = max(1, originY + (c.y - 1) * pitch - 1)
        for yy in -1...(5 * k) {
            for xx in -1...(3 * k) { canvas.blend(dx0 + xx, dy0 + yy, ClearInk.gap, 0.85 * a) }
        }
        let glyph = ClearDigits.rows[clamp(n, 0, 8)]
        for (gy, bits) in glyph.enumerated() {
            for gx in 0..<3 where bits & (0b100 >> UInt8(gx)) != 0 {
                for yy in 0..<k {
                    for xx in 0..<k { canvas.blend(dx0 + gx * k + xx, dy0 + gy * k + yy, fate, a) }
                }
            }
        }
    }
}
