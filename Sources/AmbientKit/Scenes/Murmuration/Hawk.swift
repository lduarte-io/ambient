import Foundation

// The hawk. While the pointer moves it IS the pointer (the cursor is hidden; this is its stand-in): it
// flies where the pointer goes, circles when the pointer rests, and peels away off the canvas once the
// pointer has gone. Now and then, with no pointer about, one comes hunting on its own. Either way the
// starlings want nothing to do with it.

struct Hawk {
    enum Mode {
        case away
        /// Following the pointer.
        case pointer
        /// The pointer has gone: climbing out of the picture.
        case leaving
        /// A wild one, after the flock.
        case hunting
    }

    var mode = Mode.away
    var position = Vec2.zero
    var velocity = Vec2.zero
    var heading = 0.0
    var pointer = Vec2.zero
    /// Seconds since the pointer last moved.
    var still = 0.0
    var orbit = 0.0
    var flap = 0.0
    var huntLeft = 0.0

    var isAbout: Bool { mode != .away }

    mutating func update(dt: Double, unit: Double, bounds: Vec2, quarry: Vec2) {
        guard dt > 0 else { return }
        switch mode {
        case .away:
            return
        case .pointer:
            still += dt
            orbit += dt * 1.7
            // A hawk cannot stand in the air: when the pointer rests, it wheels around it.
            let wheel = smoothstep(0.25, 1.2, still)
            let target = pointer + Vec2.angle(orbit) * (9 * unit * wheel)
            let next = position + (target - position) * approach(dt, 0.13)
            velocity = Vec2.lerp(velocity, (next - position) * (1 / dt), approach(dt, 0.12))
            position = next
        case .leaving:
            // Out by the nearer side, climbing.
            let side: Double = velocity.x >= 0 ? 1 : -1
            let want = Vec2(side * 0.8, -0.6).normalized * (78 * unit)
            velocity = Vec2.lerp(velocity, want, approach(dt, 0.9))
            position += velocity * dt
            let m = 14 * unit
            if position.x < -m || position.x > bounds.x + m || position.y < -m || position.y > bounds.y + m {
                mode = .away
            }
        case .hunting:
            huntLeft -= dt
            let speed = 64 * unit
            let want = (quarry - position).heading
            let h = velocity.length > 1e-6 ? velocity.heading : want
            let turn = clamp(angleDelta(from: h, to: want), -1.5 * dt, 1.5 * dt)
            velocity = Vec2.angle(h + turn) * speed
            position += velocity * dt
            if huntLeft <= 0 { mode = .leaving }
        }
        let s = velocity.length
        if s > 2 * unit {
            heading += angleDelta(from: heading, to: velocity.heading) * approach(dt, 0.1)
        }
        flap += dt * (4 + min(9, s / (9 * unit)))
    }

    /// A broad-winged raptor seen from below, solid: a body with a head, a fanned tail, and two long
    /// wings, wide at the wrist and tapering to the tip, that beat (seen from below a beat foreshortens
    /// them). In light (`rim` false), or the dark rim around where that light will go.
    func draw(into canvas: Canvas, unit: Double, rim: Bool) {
        guard isAbout else { return }
        let s = max(1.2, unit * 1.15)
        let f = Vec2.angle(heading), r = f.perpendicular
        let beat = 0.5 + 0.5 * cos(flap)
        let span = 9.5 * (0.62 + 0.38 * beat)
        let sweep = 0.9 * (1 - beat)
        let ink: Float = rim ? 0 : 1
        let passes = rim ? 4 : 1
        for o in 0..<passes {
            let shift = rim ? Vec2(o == 0 ? -1 : o == 1 ? 1 : 0, o == 2 ? -1 : o == 3 ? 1 : 0) : .zero
            let base = position + shift
            @inline(__always) func at(_ along: Double, _ across: Double) -> Vec2 {
                base + f * (along * s) + r * (across * s)
            }
            // Body and head.
            canvas.line(from: at(-3.0, -0.45), to: at(3.0, -0.45), ink)
            canvas.line(from: at(-3.0, 0.45), to: at(3.0, 0.45), ink)
            canvas.line(from: at(3.0, 0), to: at(4.0, 0), ink)
            // The tail, fanned.
            var a = -1.7
            while a <= 1.71 {
                canvas.line(from: at(-2.6, a * 0.25), to: at(-5.6, a), ink)
                a += 0.55
            }
            // The wings: lines from leading edge to trailing edge, root to tip.
            var side = -1.0
            while side <= 1 {
                let steps = max(4, Int(span * s * 1.2))
                for k in 0...steps {
                    let u = Double(k) / Double(steps)
                    let across = side * (0.5 + (span - 0.5) * u)
                    // Leading edge: straight out to the wrist, then swept back to the tip.
                    let lead = u < 0.5 ? 1.5 - 0.2 * u : 1.4 - (2.0 + sweep) * (u - 0.5) * 2
                    // Trailing edge: the broad inner wing, narrowing to the tip.
                    let trail = u < 0.55 ? -1.6 - 0.4 * u : -1.82 + (1.82 - 0.4 - sweep) * (u - 0.55) / 0.45
                    canvas.line(from: at(lead, across), to: at(min(lead, trail), across), ink)
                }
                side += 2
            }
        }
    }
}
