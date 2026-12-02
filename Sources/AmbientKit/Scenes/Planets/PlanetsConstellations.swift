import Foundation

// Constellations in the drifting sky. Their stars are always there among the others, a little brighter;
// now and then (and whenever the pointer comes near one) a figure draws itself: line by line, star to
// star, each star flaring as the line reaches it, then it holds a while and fades. Some are figures made
// by hand — a koi, a heart, a rocket, a cat, a ringed planet, a crown, a swan, the dipper, the W — and the
// rest are the sky's own, a few stars joined nearest first.
//
// They live in the mid layer's world: one slot every `slotWidth` pixels along the drift, its figure, size
// and place hashed from the slot's number, so the sky has as many as the drift ever brings round.
//
// And one more kind (VX-1100): a figure summoned by the secret clicks (`PlanetsSecret.swift`), one of the
// hand-made ones, placed where she clicked, drawn in the same manner, held longer, and then gone.

struct PlanetsFigure {
    /// Points in a unit box, then stretched to `aspect` (width, height).
    let points: [Vec2]
    /// Edges in the order they draw.
    let edges: [(Int, Int)]
    let aspect: (Double, Double)

    static let library: [PlanetsFigure] = [
        // A koi, turning.
        PlanetsFigure(points: [Vec2(0, 0.5), Vec2(0.14, 0.28), Vec2(0.42, 0.16), Vec2(0.72, 0.45), Vec2(0.98, 0.1),
                               Vec2(0.95, 0.88), Vec2(0.42, 0.74), Vec2(0.14, 0.7), Vec2(0.33, 1.0)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 3), (3, 6), (6, 7), (7, 0), (6, 8)],
                      aspect: (1.0, 0.55)),
        // A heart.
        PlanetsFigure(points: [Vec2(0.5, 0.25), Vec2(0.27, 0.02), Vec2(0.03, 0.2), Vec2(0.08, 0.52), Vec2(0.5, 1.0),
                               Vec2(0.92, 0.52), Vec2(0.97, 0.2), Vec2(0.73, 0.02)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 7), (7, 0)],
                      aspect: (0.8, 0.75)),
        // A rocket, its porthole a lone star.
        PlanetsFigure(points: [Vec2(0.5, 0), Vec2(0.3, 0.24), Vec2(0.7, 0.24), Vec2(0.3, 0.74), Vec2(0.7, 0.74),
                               Vec2(0.02, 0.98), Vec2(0.98, 0.98), Vec2(0.5, 0.42), Vec2(0.5, 1.0)],
                      edges: [(0, 1), (1, 3), (3, 5), (5, 4), (0, 2), (2, 4), (4, 6), (6, 3), (3, 8), (8, 4)],
                      aspect: (0.48, 1.0)),
        // A cat, sitting, its tail curled.
        PlanetsFigure(points: [Vec2(0.16, 0), Vec2(0.1, 0.27), Vec2(0.34, 0.4), Vec2(0.58, 0.27), Vec2(0.52, 0),
                               Vec2(0.34, 0.13), Vec2(0.74, 0.62), Vec2(0.7, 1.0), Vec2(0.12, 1.0), Vec2(1.0, 0.74)],
                      edges: [(1, 0), (0, 5), (5, 4), (4, 3), (3, 2), (2, 1), (3, 6), (6, 7), (7, 8), (8, 1), (7, 9)],
                      aspect: (0.62, 0.9)),
        // The dipper.
        PlanetsFigure(points: [Vec2(0, 0.1), Vec2(0.2, 0.2), Vec2(0.38, 0.32), Vec2(0.55, 0.44), Vec2(0.6, 0.88),
                               Vec2(0.95, 0.92), Vec2(1.0, 0.46)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 3)],
                      aspect: (1.05, 0.55)),
        // The W.
        PlanetsFigure(points: [Vec2(0, 0.1), Vec2(0.26, 0.9), Vec2(0.5, 0.35), Vec2(0.74, 1.0), Vec2(1.0, 0)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4)],
                      aspect: (0.9, 0.42)),
        // The swan.
        PlanetsFigure(points: [Vec2(0.5, 0), Vec2(0.5, 0.38), Vec2(0.5, 0.68), Vec2(0.5, 1.0), Vec2(0.12, 0.27),
                               Vec2(0, 0.52), Vec2(0.88, 0.3), Vec2(1.0, 0.56)],
                      edges: [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5), (1, 6), (6, 7)],
                      aspect: (0.8, 0.9)),
        // A ringed planet.
        PlanetsFigure(points: [Vec2(0.75, 0.5), Vec2(0.62, 0.2), Vec2(0.38, 0.2), Vec2(0.25, 0.5), Vec2(0.38, 0.8),
                               Vec2(0.62, 0.8), Vec2(0, 0.72), Vec2(1.0, 0.3)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 0), (6, 3), (0, 7)],
                      aspect: (1.0, 0.62)),
        // A crown of stars.
        PlanetsFigure(points: [Vec2(0, 0.05), Vec2(0.12, 0.55), Vec2(0.3, 0.9), Vec2(0.5, 1.0), Vec2(0.7, 0.9),
                               Vec2(0.88, 0.55), Vec2(1.0, 0.05)],
                      edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6)],
                      aspect: (0.75, 0.38)),
    ]

    /// The sky's own: four to seven stars in a loose box, joined nearest first from the leftmost, with one
    /// branch.
    static func random(seed: UInt64) -> PlanetsFigure {
        var dice = PlanetsDice(seed: seed)
        let count = dice.int(4, 7)
        var pts: [Vec2] = []
        for _ in 0..<count {
            var p = Vec2(dice.unit(), dice.unit())
            for _ in 0..<6 where pts.contains(where: { $0.distance(to: p) < 0.22 }) { p = Vec2(dice.unit(), dice.unit()) }
            pts.append(p)
        }
        pts.sort { $0.x < $1.x }
        var edges: [(Int, Int)] = []
        var used = [false] + Array(repeating: false, count: count - 1)
        used[0] = true
        var at = 0
        for _ in 1..<count {
            var best = -1, bestD = Double.infinity
            for j in 0..<count where !used[j] {
                let d = pts[at].distance(to: pts[j])
                if d < bestD { bestD = d; best = j }
            }
            guard best >= 0 else { break }
            edges.append((at, best))
            used[best] = true
            at = best
        }
        if count >= 5 { edges.append((1, count - 1)) }
        return PlanetsFigure(points: pts, edges: edges, aspect: (dice.range(0.7, 1.05), dice.range(0.45, 0.75)))
    }
}

final class PlanetsConstellations {
    let width: Int
    let height: Int
    let unit: Double
    let seed: UInt64
    let slotWidth: Double
    /// The scale a summoned figure is sized and drawn at: `unit` on a wide frame; on a tall one measured by
    /// its short side (about 1.5× `unit` on a phone, never less than `unit`).
    let summonUnit: Double

    /// A figure drawing itself.
    struct Drawing {
        let slot: Int
        /// How much of its lines has drawn, in pixels.
        var progress = 0.0
        var phase = 0         // 0 drawing, 1 holding, 2 fading
        var phaseTime = 0.0
        let total: Double
        /// How long it holds and fades: the sky's own figures' unless it was summoned (VX-1100).
        var hold = PlanetsConstellations.holdSeconds
        var fade = PlanetsConstellations.fadeSeconds
    }
    static let drawCap = 3
    static let drawSpeed = 70.0   // pixels a second, × unit
    static let holdSeconds = 9.0
    static let fadeSeconds = 3.5
    var drawings: [Drawing] = []
    /// Slots drawn lately, and when (so a figure is not drawn over and over).
    var recent: [(slot: Int, time: Double)] = []
    /// How many figures have drawn themselves so far, and how many of those the pointer began.
    var drawn = 0
    var drawnByHand = 0

    init(size: PixelSize, unit: Double, seed: UInt64) {
        width = size.width
        height = size.height
        self.unit = max(0.2, unit)
        self.seed = seed ^ 0xC0_57E1
        slotWidth = max(60, 250 * self.unit)
        // A summoned figure's scale (R-U1-2): the frame against the scene's reference (576 × 373) turned
        // the frame's own way up. A wide frame is measured as the scene measures it, so its figure is
        // exactly the one built first; a tall one by its short side against the reference's short side
        // (or its height against 576, on a nearly square one), about one and a half times the scene's
        // own scale on a phone (293 × 633: 0.79 against 0.51).
        let w = Double(size.width), h = Double(size.height)
        summonUnit = size.width >= size.height ? self.unit : max(0.2, min(w / 373, h / 576))
    }

    // MARK: Placing

    /// The slots worked out lately (a handful show at once), so a frame allocates nothing.
    private var cache: [Int: (figure: PlanetsFigure, points: [Vec2])] = [:]

    /// A slot's figure and its stars, in mid-layer world pixels.
    func stars(slot: Int) -> (figure: PlanetsFigure, points: [Vec2]) {
        if let hit = cache[slot] { return hit }
        let made = place(slot: slot)
        if cache.count >= 24 { cache.removeAll(keepingCapacity: true) }
        cache[slot] = made
        return made
    }

    private func place(slot: Int) -> (figure: PlanetsFigure, points: [Vec2]) {
        let h = PlanetsHash.word(slot, 7, seed)
        let figure: PlanetsFigure
        let pick = Int(h % 15)
        if pick < PlanetsFigure.library.count { figure = PlanetsFigure.library[pick] }
        else { figure = PlanetsFigure.random(seed: h) }
        var dice = PlanetsDice(seed: h)
        let w = dice.range(70, 104) * unit * figure.aspect.0
        let hgt = dice.range(70, 104) * unit * figure.aspect.1
        let tilt = dice.range(-0.22, 0.22)
        let top = Double(height) * 0.07, bottom = Double(height) * 0.93 - hgt
        let ox = Double(slot) * slotWidth + dice.range(0, max(1, slotWidth - w))
        let oy = top + dice.unit() * max(0, bottom - top)
        let c = Vec2(ox + w / 2, oy + hgt / 2)
        let pts = figure.points.enumerated().map { i, p in
            var q = Vec2(ox + p.x * w, oy + p.y * hgt)
            q = c + (q - c).rotated(by: tilt)
            // A pixel or two of the sky's own irregularity.
            let j = PlanetsHash.word(slot, 100 + i, seed)
            q.x += (PlanetsHash.unit(j) - 0.5) * 3 * unit
            q.y += (PlanetsHash.unit(j >> 5) - 0.5) * 3 * unit
            return Vec2(q.x.rounded(.down), q.y.rounded(.down))
        }
        return (figure, pts)
    }

    /// The slots whose figures may show at this drift.
    func visibleSlots(pan: Double) -> ClosedRange<Int> {
        let a = Int((pan / slotWidth).rounded(.down)) - 1
        let b = Int(((pan + Double(width)) / slotWidth).rounded(.down)) + 1
        return a...max(a, b)
    }

    /// The bounding box of a slot's figure on screen at this drift.
    func screenBox(slot: Int, pan: Double) -> (min: Vec2, max: Vec2) {
        let pts = stars(slot: slot).points
        let x0 = Double(Int(pan.rounded(.down)))
        var lo = Vec2(Double.infinity, Double.infinity), hi = Vec2(-Double.infinity, -Double.infinity)
        for p in pts {
            lo = Vec2(min(lo.x, p.x - x0), min(lo.y, p.y))
            hi = Vec2(max(hi.x, p.x - x0), max(hi.y, p.y))
        }
        return (lo, hi)
    }

    func isDrawing(_ slot: Int) -> Bool { drawings.contains { $0.slot == slot } }

    func wasRecent(_ slot: Int, now: Double, within: Double) -> Bool {
        recent.contains { $0.slot == slot && now - $0.time < within }
    }

    /// Begin drawing a slot's figure (if it is not already, and there is room).
    @discardableResult
    func begin(slot: Int, now: Double, byHand: Bool) -> Bool {
        guard !isDrawing(slot) else { return false }
        if drawings.count >= Self.drawCap {
            // The oldest still drawing makes way: it fades.
            if let i = drawings.indices.first(where: { drawings[$0].phase < 2 }) {
                drawings[i].phase = 2
                drawings[i].phaseTime = 0
            }
            guard drawings.count < Self.drawCap + 2 else { return false }
        }
        let (figure, pts) = stars(slot: slot)
        let total = figure.edges.reduce(0.0) { $0 + pts[$1.0].distance(to: pts[$1.1]) }
        drawings.append(Drawing(slot: slot, total: max(1, total)))
        recent.append((slot, now))
        if recent.count > 12 { recent.removeFirst() }
        drawn += 1
        if byHand { drawnByHand += 1 }
        return true
    }

    // MARK: Figures she summons (VX-1100)

    /// A figure the secret clicks summoned (`PlanetsSecret.swift`): one of the hand-made figures, its stars
    /// placed where she asked, in mid-layer world pixels like every figure's (so it drifts with the sky).
    struct Summoned {
        /// Its place in `PlanetsFigure.library`.
        let figure: Int
        let points: [Vec2]
        /// Its stars' twinkle (a slot number no slot has).
        let salt: Int
        var drawing: Drawing
    }
    /// At most this many at once (and one more on its way out): a storm of clicks stays bounded.
    static let summonCap = 2
    /// The size of a summoned figure: the sky's largest (× `summonUnit`, × its aspect). It draws itself at
    /// `drawSpeed × summonUnit`, so a larger one on a tall frame takes the time a wide frame's does.
    static let summonSize = 104.0
    /// It holds twice as long as the sky's own, and fades slower.
    static let summonHold = 18.0
    static let summonFade = 5.0
    /// Its stars stay this far inside the frame (a flaring star reaches two pixels).
    static let summonMargin = 3
    var summoned: [Summoned] = []
    var summonedCount = 0
    /// The figure summoned last, −1 before the first: the next one is never the same.
    var lastSummoned = -1

    /// Which hand-made figure comes next: any but the one summoned last.
    func nextSummonedFigure(dice: inout PlanetsDice) -> Int {
        let n = PlanetsFigure.library.count
        guard lastSummoned >= 0, n > 1 else { return dice.int(0, n - 1) }
        let k = dice.int(0, n - 2)
        return k >= lastSummoned ? k + 1 : k
    }

    /// A summoned figure's stars as whole-pixel offsets from the middle of their box, at `scale` × the
    /// summoned size, turned by `tilt`, made smaller if it must be to fit the frame (with the margin and
    /// its drift); and how far it drifts left over its life, in whole pixels. Nil when not even a small
    /// one fits (a frame a few pixels across).
    func summonShape(_ index: Int, scale: Double, tilt: Double) -> (stars: [(x: Int, y: Int)], drift: Int)? {
        let figure = PlanetsFigure.library[index]
        var size = Self.summonSize * summonUnit * scale
        for _ in 0..<4 {
            let w = size * figure.aspect.0, h = size * figure.aspect.1
            let turned = figure.points.map { Vec2($0.x * w - w / 2, $0.y * h - h / 2).rotated(by: tilt) }
            var lo = Vec2(Double.infinity, Double.infinity), hi = Vec2(-Double.infinity, -Double.infinity)
            for q in turned {
                lo = Vec2(min(lo.x, q.x), min(lo.y, q.y))
                hi = Vec2(max(hi.x, q.x), max(hi.y, q.y))
            }
            let mid = (lo + hi) * 0.5
            let stars = turned.map { (x: ifloor($0.x - mid.x), y: ifloor($0.y - mid.y)) }
            let drift = summonDrift(figure, stars)
            let bw = (stars.map(\.x).max() ?? 0) - (stars.map(\.x).min() ?? 0)
            let bh = (stars.map(\.y).max() ?? 0) - (stars.map(\.y).min() ?? 0)
            // The room inside the margins, less the drift on the left.
            let aw = width - 2 * Self.summonMargin - 1 - drift, ah = height - 2 * Self.summonMargin - 1
            if bw <= aw && bh <= ah { return (stars, drift) }
            let k = min(Double(aw) / Double(max(1, bw)), Double(ah) / Double(max(1, bh))) * 0.95
            guard k > 0, size * k >= 8 else { return nil }
            size *= k
        }
        return nil
    }

    /// How far a summoned figure drifts left over its whole life (drawing, holding, fading), whole pixels.
    private func summonDrift(_ figure: PlanetsFigure, _ stars: [(x: Int, y: Int)]) -> Int {
        var total = 0.0
        for e in figure.edges {
            let dx = Double(stars[e.1].x - stars[e.0].x), dy = Double(stars[e.1].y - stars[e.0].y)
            total += (dx * dx + dy * dy).squareRoot()
        }
        let life = total / (Self.drawSpeed * summonUnit) + Self.summonHold + Self.summonFade
        return Int((life * PlanetsSky.midSpeed).rounded(.up)) + 1
    }

    /// A summoned figure begins drawing itself: its stars at these screen pixels at this drift.
    func summon(_ index: Int, stars: [(x: Int, y: Int)], pan: Double) {
        let x0 = Double(Int(pan.rounded(.down)))
        let pts = stars.map { Vec2(Double($0.x) + x0, Double($0.y)) }
        let figure = PlanetsFigure.library[index]
        let total = figure.edges.reduce(0.0) { $0 + pts[$1.0].distance(to: pts[$1.1]) }
        if summoned.count >= Self.summonCap {
            // The oldest still showing makes way (it fades); past one more than the cap, the oldest goes at once.
            if let i = summoned.indices.first(where: { summoned[$0].drawing.phase < 2 }) {
                summoned[i].drawing.phase = 2
                summoned[i].drawing.phaseTime = 0
            }
            if summoned.count > Self.summonCap { summoned.removeFirst() }
        }
        summoned.append(Summoned(figure: index, points: pts, salt: -1 - summonedCount,
                                 drawing: Drawing(slot: -1, total: max(1, total), hold: Self.summonHold, fade: Self.summonFade)))
        lastSummoned = index
        summonedCount += 1
    }

    func update(dt: Double) {
        let speed = Self.drawSpeed * unit
        for i in drawings.indices { Self.advance(&drawings[i], dt: dt, speed: speed) }
        drawings.removeAll { $0.phase == 2 && $0.phaseTime >= $0.fade }
        guard !summoned.isEmpty else { return }
        let summonSpeed = Self.drawSpeed * summonUnit
        for i in summoned.indices { Self.advance(&summoned[i].drawing, dt: dt, speed: summonSpeed) }
        summoned.removeAll { $0.drawing.phase == 2 && $0.drawing.phaseTime >= $0.drawing.fade }
    }

    /// A drawing's time: its lines draw at `speed` pixels a second, then it holds, then it fades.
    private static func advance(_ d: inout Drawing, dt: Double, speed: Double) {
        d.phaseTime += dt
        switch d.phase {
        case 0:
            d.progress += speed * dt
            if d.progress >= d.total {
                d.progress = d.total
                d.phase = 1
                d.phaseTime = 0
            }
        case 1:
            if d.phaseTime >= d.hold { d.phase = 2; d.phaseTime = 0 }
        default:
            break
        }
    }

    // MARK: Drawing

    /// Every visible figure's stars (always), and the lines and flares of the ones drawing.
    func draw(into c: PlanetsCanvas, pan: Double, time: Double) {
        let x0 = Double(Int(pan.rounded(.down)))
        for slot in visibleSlots(pan: pan) {
            let (figure, pts) = stars(slot: slot)
            let d = drawings.first { $0.slot == slot }
            if let d { drawLines(c, figure: figure, pts: pts, shift: x0, drawing: d) }
            for (i, p) in pts.enumerated() {
                let x = Int(p.x - x0), y = Int(p.y)
                guard x >= -3, y >= -3, x < width + 3, y < height + 3 else { continue }
                let h = PlanetsHash.word(slot, 200 + i, seed)
                let tw = PlanetsSky.twinkle(time, h)
                if let d, isLit(i, figure: figure, pts: pts, drawing: d) {
                    let fade = d.phase == 2 ? 1 - d.phaseTime / d.fade : 1
                    if fade > 0.55 {
                        let big = tw > 0.5
                        c.sparkle(x, y, core: PlanetsInk.white, arm: tw > 0.25 ? PlanetsInk.gold : PlanetsInk.cyan,
                                  reach: big ? 2 : 1, tip: PlanetsInk.starDim)
                    } else if fade > 0.2 {
                        c.sparkle(x, y, core: PlanetsInk.gold, arm: PlanetsInk.starDim, reach: 1)
                    } else {
                        c.plot(x, y, PlanetsInk.starMid)
                    }
                } else {
                    c.plot(x, y, tw > 0.7 ? PlanetsInk.white : PlanetsInk.starMid)
                }
            }
        }
        for s in summoned { drawSummoned(c, s, shift: x0, time: time) }
    }

    /// A summoned figure: its lines as the sky's own draw, one step brighter (R-U1-3), each star flaring as
    /// its line reaches it; a star still to come shows faint, as if gathering. Its stars are not the sky's:
    /// as it fades they dim away with it, and when it is gone they are gone.
    private func drawSummoned(_ c: PlanetsCanvas, _ s: Summoned, shift x0: Double, time: Double) {
        let figure = PlanetsFigure.library[s.figure]
        let d = s.drawing
        drawLines(c, figure: figure, pts: s.points, shift: x0, drawing: d, brighter: true)
        let fade = d.phase == 2 ? 1 - d.phaseTime / d.fade : 1
        for (i, p) in s.points.enumerated() {
            let x = Int(p.x - x0), y = Int(p.y)
            let tw = PlanetsSky.twinkle(time, PlanetsHash.word(s.salt, 200 + i, seed))
            if isLit(i, figure: figure, pts: s.points, drawing: d) {
                if fade > 0.55 {
                    c.sparkle(x, y, core: PlanetsInk.white, arm: tw > 0.25 ? PlanetsInk.gold : PlanetsInk.cyan,
                              reach: tw > 0.5 ? 2 : 1, tip: PlanetsInk.starDim)
                } else if fade > 0.2 {
                    c.sparkle(x, y, core: PlanetsInk.gold, arm: PlanetsInk.starDim, reach: 1)
                } else {
                    c.plot(x, y, fade > 0.08 ? PlanetsInk.starMid : PlanetsInk.starDim)
                }
            } else if fade > 0.08 {
                c.plot(x, y, tw > 0.6 ? PlanetsInk.starMid : PlanetsInk.starDim)
            }
        }
    }

    /// Whether star `i` has been reached by its figure's line yet.
    private func isLit(_ i: Int, figure: PlanetsFigure, pts: [Vec2], drawing d: Drawing) -> Bool {
        var acc = 0.0
        for (k, e) in figure.edges.enumerated() {
            let len = pts[e.0].distance(to: pts[e.1])
            if k == 0 && e.0 == i { return true }
            if e.0 == i && acc <= d.progress { return true }
            acc += len
            if e.1 == i && acc <= d.progress + 0.01 { return true }
        }
        return false
    }

    /// A figure's lines, as far as they have drawn. The sky's own are `starDim` while drawing and holding,
    /// and fading go `starMid`, `starDim`, `starFaint`, gone. A summoned figure's (`brighter`, R-U1-3) are
    /// one step up that ramp, `starMid` while drawing and holding, so the reward reads over the bright
    /// nebula; fading, `starMid`, `starMid`, `starDim`, gone — the ramp's top is a line's ceiling, never
    /// `white` (a star's core: white lines would swallow the stars). It fades, so a brighter line never
    /// sits still.
    private func drawLines(_ c: PlanetsCanvas, figure: PlanetsFigure, pts: [Vec2], shift: Double, drawing d: Drawing,
                           brighter: Bool = false) {
        let ink: UInt8
        if d.phase == 2 {
            let f = d.phaseTime / d.fade
            if f > 0.8 { return }
            if brighter {
                ink = f < 0.6 ? PlanetsInk.starMid : PlanetsInk.starDim
            } else {
                ink = f < 0.35 ? PlanetsInk.starMid : f < 0.6 ? PlanetsInk.starDim : PlanetsInk.starFaint
            }
        } else {
            ink = brighter ? PlanetsInk.starMid : PlanetsInk.starDim
        }
        var left = d.progress
        for e in figure.edges {
            guard left > 0 else { break }
            let a = pts[e.0] + Vec2(0.5 - shift, 0.5), b = pts[e.1] + Vec2(0.5 - shift, 0.5)
            let len = a.distance(to: b)
            guard len > 0.5 else { continue }
            let shown = min(len, left)
            left -= len
            // Stop short of each star by two pixels, so the stars stand clear of their lines.
            let dir = (b - a) * (1 / len)
            let from = 2.4, to = min(shown, len - 2.4)
            guard to > from else { continue }
            dashed(c, a + dir * from, a + dir * to, ink)
        }
    }

    /// A line of every pixel (a star chart's thin rule).
    private func dashed(_ c: PlanetsCanvas, _ a: Vec2, _ b: Vec2, _ ink: UInt8) {
        let d = b - a
        let steps = max(1, Int(min(2048, max(abs(d.x), abs(d.y)).rounded(.up))))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            c.plot(ifloor(p.x), ifloor(p.y), ink)
        }
    }
}
