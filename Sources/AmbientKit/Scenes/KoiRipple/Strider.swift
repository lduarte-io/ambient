import Foundation

// The pointer's stand-in (the cursor itself is hidden): a water strider. It skates after the pointer in
// strokes, each stroke leaving a pair of tiny rings where its middle legs pushed; when the pointer rests
// it rests, shifting its feet now and then. Koi take a resting strider for food. It dodges when one
// lunges, and after a while it skates off the pond — so nothing bright is left sitting still.

struct Strider {
    var position = Vec2.zero
    var target = Vec2.zero
    var heading = 0.0
    /// Knocked aside (by a splash, by a dodge); decays back to nothing.
    var knock = Vec2.zero
    /// Where it has sidled to around a resting pointer. It never sits on one spot for long.
    var perch = Vec2.zero
    var present = false
    var leaving = false
    /// 0 just after a stroke, rising to 1 as the legs come forward again.
    var stroke = 1.0
    var sinceStroke = 0.0
    var strokeFrom = Vec2.zero
    /// Seconds since the hand last moved it faster than a crawl (its own sidling does not count).
    var calmFor = 0.0
    var lastTarget = Vec2.zero
    /// Seconds since the pointer last moved.
    var stillFor = 0.0
    var dodges = 0
    var nextShift = 2.0
    var speed = 0.0

    var place: Vec2 { position + knock }

    /// Advance; returns the points where a stroke just pushed off (zero or two of them).
    mutating func update(_ dt: Double, unit: Double, rng: inout SplitMix64) -> (Vec2, Vec2)? {
        guard present else { return nil }
        stillFor += dt
        knock = knock * exp(-dt / 0.35)
        let before = position
        if stillFor < 0.3 { perch = perch * exp(-dt / 0.15) }   // the hand is moving: stay under it
        let gap = target + perch - position
        let dist = gap.length
        // An eager follow (the stand-in has to stay under the hand), pulsed by the stroke.
        let pulse = 0.45 + 1.3 * exp(-sinceStroke / 0.07)
        let step = min(1, approach(dt, leaving ? 0.5 : 0.11) * pulse)
        position += gap * step
        if leaving {
            // Off the pond at a steady skate, never an asymptote.
            position += gap.normalized * min(dist, 70 * unit * dt)
        }
        speed = position.distance(to: before) / max(dt, 1e-6)
        if target.distance(to: lastTarget) > 22 * unit * dt { calmFor = 0 } else { calmFor += dt }
        lastTarget = target
        if dist > 0.8, speed > 2 * unit {
            heading += angleDelta(from: heading, to: gap.heading) * approach(dt, 0.09)
        }

        sinceStroke += dt
        stroke = min(1, sinceStroke / 0.2)
        var pushed: (Vec2, Vec2)?
        let period = speed > 60 * unit ? 0.17 : 0.24
        if sinceStroke >= period, position.distance(to: strokeFrom) > 2.2 * unit {
            sinceStroke = 0
            stroke = 0
            strokeFrom = position
            let side = Vec2.angle(heading).perpendicular * (4.2 * unit)
            pushed = (place + side, place - side)
        }

        // At rest it sidles to a new spot beside the pointer every few seconds (one faint ring).
        if !leaving, dist < 1, speed < 2 * unit {
            nextShift -= dt
            if nextShift <= 0 {
                nextShift = rng.range(1.6, 3.6)
                var next = perch
                for _ in 0..<4 where next.distance(to: perch) < 5 * max(1, unit) {
                    next = Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(2.5, 10) * max(1, unit))
                }
                perch = next
                pushed = (place, place)
            }
        }
        return pushed
    }

    /// A hop aside, out from under a koi's mouth.
    mutating func dodge(from threat: Vec2, unit: Double, rng: inout SplitMix64) {
        var away = place - threat
        if away.length < 1e-3 { away = Vec2.angle(rng.range(0, 2 * .pi)) }
        knock += away.normalized.rotated(by: rng.range(-0.6, 0.6)) * (rng.range(9, 13) * unit)
        heading = away.heading + rng.range(-0.4, 0.4)
        sinceStroke = 0
        stroke = 0
        dodges += 1
    }

    func draw(into canvas: Canvas, unit: Double) {
        guard present else { return }
        let c = place
        let fwd = Vec2.angle(heading), side = fwd.perpendicular
        let u = max(1, unit)
        // Body: a slim dash, two pixels thick.
        for s in [-0.5, 0.5] {
            canvas.line(from: c - fwd * (3.6 * u) + side * s, to: c + fwd * (3.0 * u) + side * s, 1)
        }
        canvas.plot(c + fwd * (3.9 * u), 1)
        // Four long legs in a wide X, each foot in a dimple of the surface (a bead of light). The front
        // pair are the oars: reaching forward before a stroke, swept back just after it.
        let reach = 0.95 + 0.75 * (1 - stroke)
        for s in [-1.0, 1.0] {
            let oar = fwd.rotated(by: s * reach)
            let oarRoot = c + fwd * (1.2 * u)
            let oarFoot = oarRoot + oar * (7.6 * u)
            canvas.line(from: oarRoot, to: oarFoot, 1)
            let hind = (fwd * -1).rotated(by: -s * (0.72 - 0.12 * (1 - stroke)))
            let hindRoot = c - fwd * (1.0 * u)
            let hindFoot = hindRoot + hind * (8.2 * u)
            canvas.line(from: hindRoot, to: hindFoot, 1)
            canvas.fillDisc(center: oarFoot, radius: 1.05 * u, 1)
            canvas.fillDisc(center: hindFoot, radius: 1.05 * u, 1)
        }
    }
}
