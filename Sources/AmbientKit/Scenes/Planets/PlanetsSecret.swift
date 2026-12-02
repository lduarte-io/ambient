import Foundation

// The secret clicks (VX-1100), hers: "clicking 5 times in the same place makes a constellation form there,
// clicking 10 times in one place makes a rocketship appear".
//
// A RUN is clicks within `radius` scene pixels of the run's first click, each within `spell` seconds of the
// scene's own time of the one before. A click outside the radius starts a new run there; a quiet spell ends
// the run. At the fifth click of a run one of the hand-made figures draws itself centred on the place (the
// middle of the run's clicks), or in the nearest clear sky when the giant or its rings would hide it; at the
// tenth a rocket lifts off from the place, and the count starts over. Every click still does exactly what it
// did before (a shooting star, lightning, light round a ringlet): the secret is on top, and nothing gives it
// away before the fifth.
//
// NO RUN OF FIVE, NO CHANGE: following a run draws no random number and touches nothing the rest of the
// scene reads; what the secret makes, it makes with its own dice (`PlanetsScene.secretDice`, seeded from
// the scene's seed without drawing from the scene's dice). So with no pointer, or with clicks that never
// make five in one place, every frame is the frame the scene painted before the secret existed.
//
// The radius: 10 scene pixels. On a phone the page shows about 293 × 633 scene pixels, a scene pixel about
// 1.33 CSS pixels (0.22 mm): a finger tapping one spot wanders a millimetre or two, and the first tap may be
// the one off to the side, so 10 (about 2.2 mm, 13 CSS pixels) holds a finger's run. A mouse does not
// wander at all; on the Mac 10 scene pixels is about 6 mm, still "one place" beside a giant 115 across.
//
// The spell: 2.5 seconds of the scene's own time, so slow deliberate clicks (one a second, counting) make a
// run and a pause to look away ends it. It is the scene's time, as everything in the scene is (the ripple,
// a figure's hold): under the speed keys the window shrinks with it, 2.5 s / speed of real time — 1.25 s at
// 2×, 0.6 s at 4× (still a quick hand's), 0.3 s at 8×, and at 16× or 32× (0.16 s, 0.08 s) out of a hand's
// reach. That is all of a piece: at 32× a summoned figure would draw, hold and fade in under a second, and
// the rocket cross in a fifth of one, so the secret belongs to the speeds at which it can be watched.

/// Clicks in one place: where the run began, how many, and how long since the last.
struct PlanetsClickRun {
    static let radius = 10.0
    static let spell = 2.5
    static let figureAt = 5
    static let rocketAt = 10

    private(set) var first: Vec2?
    private(set) var count = 0
    private var sum = Vec2.zero
    private var quiet = 0.0

    enum Answer: Equatable {
        case nothing
        /// A figure forms here (the middle of the run's clicks).
        case figure(Vec2)
        /// A rocket lifts off here; the count starts over.
        case rocket(Vec2)
    }

    /// The scene's time passes: a quiet spell ends the run.
    mutating func pass(_ dt: Double) {
        guard count > 0 else { return }
        quiet += dt
        if quiet > Self.spell { self = PlanetsClickRun() }
    }

    /// A click at `p` (already inside the frame).
    mutating func click(at p: Vec2) -> Answer {
        if let first, p.distance(to: first) <= Self.radius {
            count += 1
            sum += p
        } else {
            first = p
            count = 1
            sum = p
        }
        quiet = 0
        let place = sum * (1 / Double(count))
        if count >= Self.rocketAt {
            self = PlanetsClickRun()
            return .rocket(place)
        }
        return count == Self.figureAt ? .figure(place) : .nothing
    }
}

extension PlanetsScene {
    /// The secret's own dice, seeded from the scene's seed (never drawn from the scene's dice).
    static func secretSeed(_ seed: UInt64) -> UInt64 { seed ^ 0x5EC2_E7C1_1C45 }

    /// A figure forms where she clicked five times: a hand-made one (never the one summoned last), centred
    /// on the place, or in the nearest clear sky when the giant or its rings would hide any of it; whole
    /// and inside the frame for its whole life. It drifts with the sky as every figure does (a figure
    /// standing still while the stars round it drift would slide against them); over its life that is a
    /// few pixels, which the placement allows for. Where no clear sky holds it at its size, a smaller one
    /// is tried, and where none at all (a frame the giant fills), it forms nearest the place regardless.
    func summonFigure(at place: Vec2) {
        let index = figures.nextSummonedFigure(dice: &secretDice)
        let tilt = secretDice.range(-0.2, 0.2)
        let step = max(1, Int(unit.rounded(.down)))
        var fallback: [(x: Int, y: Int)]?
        for scale in [1.0, 0.75, 0.55] {
            guard let shape = figures.summonShape(index, scale: scale, tilt: tilt) else { break }
            if let c = nearestCentre(shape.stars, index, drift: shape.drift, near: place, step: step, clear: true) {
                figures.summon(index, stars: shape.stars.map { (x: c.x + $0.x, y: c.y + $0.y) }, pan: sky.panMid)
                return
            }
            if fallback == nil,
               let c = nearestCentre(shape.stars, index, drift: shape.drift, near: place, step: step, clear: false) {
                fallback = shape.stars.map { (x: c.x + $0.x, y: c.y + $0.y) }
            }
        }
        if let fallback { figures.summon(index, stars: fallback, pan: sky.panMid) }
    }

    /// A rocket lifts off where she clicked ten times.
    func summonRocket(at place: Vec2) {
        visitors.summonRocket(at: place, dice: &secretDice)
    }

    /// The whole-pixel centre nearest `place` (searched on a grid of `step` pixels, ring by ring, nearest
    /// first) at which the figure sits inside the frame for its whole drift, and, when `clear`, where no
    /// star (with its flare) and no line falls on the giant or its rings, at its start, half-way and at
    /// the end of its drift.
    func nearestCentre(_ stars: [(x: Int, y: Int)], _ index: Int, drift: Int, near place: Vec2, step g: Int,
                       clear: Bool) -> (x: Int, y: Int)? {
        let px = ifloor(place.x), py = ifloor(place.y)
        let edges = PlanetsFigure.library[index].edges
        let reach = max(size.width, size.height) / g + 2
        var best: (d2: Int, x: Int, y: Int)?
        func consider(_ i: Int, _ j: Int) {
            let d2 = i * g * i * g + j * g * j * g
            if let best, d2 >= best.d2 { return }
            let cx = px + i * g, cy = py + j * g
            if figureFits(stars, edges, drift: drift, x: cx, y: cy, clear: clear) { best = (d2, cx, cy) }
        }
        for r in 0...reach {
            // Every point of ring r is at least r steps away.
            if let best, r * g * r * g >= best.d2 { break }
            if r == 0 { consider(0, 0); continue }
            for i in -r...r { consider(i, -r); consider(i, r) }
            for j in (-r + 1)...(r - 1) { consider(-r, j); consider(r, j) }
        }
        return best.map { (x: $0.x, y: $0.y) }
    }

    private func figureFits(_ stars: [(x: Int, y: Int)], _ edges: [(Int, Int)], drift: Int, x cx: Int, y cy: Int,
                            clear: Bool) -> Bool {
        let m = PlanetsConstellations.summonMargin
        for s in stars {
            let x = cx + s.x, y = cy + s.y
            guard x - drift >= m, x <= size.width - 1 - m, y >= m, y <= size.height - 1 - m else { return false }
        }
        guard clear else { return true }
        let shifts = [0, drift / 2, drift]
        for s in stars {
            let x = cx + s.x, y = cy + s.y
            for d in shifts {
                for k in -2...2 where giant.pixel(at: x - d + k, y) != nil || giant.pixel(at: x - d, y + k) != nil {
                    return false
                }
            }
        }
        for e in edges {
            let a = Vec2(Double(cx + stars[e.0].x) + 0.5, Double(cy + stars[e.0].y) + 0.5)
            let b = Vec2(Double(cx + stars[e.1].x) + 0.5, Double(cy + stars[e.1].y) + 0.5)
            let v = b - a
            let steps = max(1, Int(max(abs(v.x), abs(v.y)).rounded(.up)))
            for k in 0...steps {
                let p = a + v * (Double(k) / Double(steps))
                let x = ifloor(p.x), y = ifloor(p.y)
                for d in shifts where giant.pixel(at: x - d, y) != nil { return false }
            }
        }
        return true
    }
}
