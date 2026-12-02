import Foundation

// An owl. Now and then one glides in to the top of a pine (or the observatory's dome), sits a while —
// blinking, turning its head — and flies off; sometimes one only passes, and if the moon is up it may
// cross it. Against the moon or a lit cloud it is a black silhouette; against the dark, a moonlit rim
// and two eyes. It watches the reticle when it comes near, and goes if it comes too close or a click
// lands by it. It has its own dice, so scaring it never changes the rest of the night.

extension NightSky {
    struct Owl {
        enum State: Equatable { case away, flying, perched }
        /// One pixel of a sprite: its offset and what it is (b body, o outline, e eye).
        struct Px {
            let dx: Int, dy: Int
            let kind: UInt8
        }

        private(set) var state = State.away
        /// Flying: where it is (the sprite's middle), canvas pixels.
        private(set) var position = Vec2.zero
        private var velocity = Vec2.zero
        /// Where it is going: a perch (index), or off the canvas.
        private var perchIndex: Int?
        private var exit = Vec2.zero
        private(set) var facing = 1.0
        private var stateLeft = 0.0
        private(set) var nextVisit: Double
        private var flapping = true
        private var flapLeft = 1.0
        private var flapPhase = 0.0
        private var blinkLeft = 0.0
        private var nextBlink = 3.0
        /// -1 left, 0 at us, 1 right, 2 away.
        private(set) var look = 0
        private var nextLook = 4.0
        private var rng: SplitMix64
        /// Where it may sit, in land coordinates (the pixel its feet stand on).
        let perches: [(x: Int, y: Int)]
        let width: Double, height: Double
        let unit: Double

        init(size: PixelSize, unit: Double, perches: [(x: Int, y: Int)], seed: UInt64) {
            rng = SplitMix64(seed: seed)
            self.perches = perches
            width = Double(size.width)
            height = Double(size.height)
            self.unit = unit
            nextVisit = rng.range(90, 300)
        }

        func perchPoint(_ i: Int, shift: (x: Int, y: Int)) -> Vec2 {
            Vec2(Double(perches[i].x + shift.x), Double(perches[i].y + shift.y))
        }

        /// Where it sits on the canvas, while it does.
        func perched(shift: (x: Int, y: Int)) -> Vec2? {
            guard state == .perched, let p = perchIndex else { return nil }
            return perchPoint(p, shift: shift)
        }

        mutating func update(dt: Double, time: Double, shift: (x: Int, y: Int), moon: Vec2?, pointer: Vec2?) {
            switch state {
            case .away:
                nextVisit -= dt
                if nextVisit <= 0 { arrive(shift: shift, moon: moon) }
            case .flying:
                fly(dt: dt, shift: shift)
            case .perched:
                sit(dt: dt, shift: shift, pointer: pointer)
            }
        }

        private mutating func arrive(shift: (x: Int, y: Int), moon: Vec2?) {
            state = .flying
            flapping = true
            flapLeft = rng.range(0.8, 1.6)
            let fromLeft = rng.chance(0.5)
            position = Vec2(fromLeft ? -8 : width + 8, rng.range(0.12, 0.45) * height)
            facing = fromLeft ? 1 : -1
            velocity = Vec2(facing * 30 * unit, 0)
            if !perches.isEmpty, rng.chance(0.7) {
                perchIndex = rng.int(0, perches.count - 1)
            } else {
                // Passing over: straight across, through the moon if it is up and on the way.
                perchIndex = nil
                var y = rng.range(0.1, 0.5) * height
                if let moon, rng.chance(0.6), moon.y < 0.6 * height { y = moon.y + (moon.y - position.y) }
                exit = Vec2(fromLeft ? width + 12 : -12, clamp(y, 4, 0.7 * height))
            }
        }

        private mutating func leave(awayFrom: Double? = nil) {
            state = .flying
            flapping = true
            flapLeft = rng.range(1.0, 1.8)
            let right = awayFrom.map { position.x > $0 } ?? rng.chance(0.5)
            facing = right ? 1 : -1
            exit = Vec2(right ? width + 12 : -12, rng.range(0.08, 0.4) * height)
            perchIndex = nil
            velocity = Vec2(facing * 12 * unit, -14 * unit)
        }

        private mutating func fly(dt: Double, shift: (x: Int, y: Int)) {
            let target = perchIndex.map { perchPoint($0, shift: shift) - Vec2(0, 3) } ?? exit
            let to = target - position
            let dist = to.length
            let cruise = 34 * unit
            let slow = perchIndex != nil ? clamp(dist / (40 * unit), 0.2, 1) : 1
            let want = to.normalized * (cruise * slow)
            velocity = Vec2.lerp(velocity, want, approach(dt, 0.7))
            // Slow deep wingbeats, then a glide, rising a little on each beat.
            flapLeft -= dt
            if flapLeft <= 0 {
                flapping.toggle()
                flapLeft = flapping ? rng.range(0.7, 1.5) : rng.range(1.0, 2.4)
            }
            if flapping || perchIndex != nil && dist < 20 * unit { flapPhase += dt * 2.2 }
            position += velocity * dt
            position.y += (flapping ? -sin(flapPhase * 2 * .pi) * 3 : 0.6) * dt * unit
            if abs(velocity.x) > 2 { facing = velocity.x > 0 ? 1 : -1 }
            if let p = perchIndex, dist < 1.5 + 3 {
                state = .perched
                perchIndex = p
                stateLeft = rng.range(70, 220)
                look = 0
                nextLook = rng.range(2, 5)
            } else if perchIndex == nil,
                      position.x < -14 || position.x > width + 14 || position.y < -14 {
                state = .away
                nextVisit = rng.range(220, 620)
            }
        }

        private mutating func sit(dt: Double, shift: (x: Int, y: Int), pointer: Vec2?) {
            let here = perched(shift: shift) ?? position
            position = here - Vec2(0, 3)
            stateLeft -= dt
            if blinkLeft > 0 {
                blinkLeft -= dt
            } else {
                nextBlink -= dt
                if nextBlink <= 0 {
                    blinkLeft = 0.2
                    nextBlink = rng.range(2.5, 9)
                }
            }
            if let pointer, pointer.distance(to: position) < 60 * unit {
                // It watches the reticle; too close and it goes.
                look = pointer.distance(to: position) < 6 ? 0 : (pointer.x < position.x ? -1 : 1)
                if pointer.distance(to: position) < 16 * unit { leave(awayFrom: pointer.x) }
                return
            }
            nextLook -= dt
            if nextLook <= 0 {
                let r = rng.unit()
                look = r < 0.45 ? 0 : r < 0.65 ? -1 : r < 0.85 ? 1 : 2
                nextLook = rng.range(2, 7)
            }
            if stateLeft <= 0 { leave() }
        }

        /// A click: if it lands by the owl, it goes.
        mutating func startle(at p: Vec2) {
            guard state == .perched, p.distance(to: position) < 26 * unit else { return }
            leave(awayFrom: p.x)
        }

        // MARK: Drawing

        static func parse(_ rows: [String]) -> [Px] {
            var out: [Px] = []
            let h = rows.count
            for (y, row) in rows.enumerated() {
                let w = row.count
                for (x, ch) in row.enumerated() {
                    let kind: UInt8
                    switch ch {
                    case "b": kind = 0
                    case "o": kind = 1
                    case "e": kind = 2
                    default: continue
                    }
                    // Anchored at the bottom middle.
                    out.append(Px(dx: x - w / 2, dy: y - (h - 1), kind: kind))
                }
            }
            return out
        }

        /// Sitting, seen from the front: ear tufts, a round head, the body, its feet on the twig.
        static let sitting = parse([
            ".o...o.",
            ".ooooo.",
            "obbbbbo",
            "obbbbbo",
            "obbbbbo",
            ".obbbo.",
            ".obbbo.",
            "..obo..",
            "...o...",
        ])
        /// The eyes' row, counted up from the feet.
        static let eyeRow = 5
        /// Flying, wings up, level and down: broad wings either side of a round body. Anchored at the
        /// bottom middle.
        static let wings: [[Px]] = [
            parse([
                "oo...........oo",
                ".ooo.......ooo.",
                "...ooo.b.ooo...",
                "......bbb......",
                ".......b.......",
            ]),
            parse([
                "...............",
                "..ooooobooooo..",
                "ooo...bbb...ooo",
                "......bbb......",
                ".......b.......",
            ]),
            parse([
                "......bbb......",
                "...ooobbbooo...",
                ".ooo...b...ooo.",
                "oo...........oo",
                "...............",
            ]),
        ]

        func draw(into canvas: Canvas, shift: (x: Int, y: Int), moonLight: Float, moonX: Double?) {
            switch state {
            case .away: return
            case .perched:
                guard let at = perched(shift: shift) else { return }
                let ax = ifloor(at.x), ay = ifloor(at.y) - 1
                let side = moonX.map { $0 > at.x ? 1 : -1 } ?? 0
                for p in Owl.sitting {
                    put(canvas, ax + p.dx, ay + p.dy, p.kind, p.dx, side, moonLight)
                }
                // The eyes, unless it blinks or looks away.
                guard blinkLeft <= 0, look != 2 else { return }
                let ey = ay - Owl.eyeRow
                let (l, r) = look == 0 ? (-1, 1) : look < 0 ? (-2, 0) : (0, 2)
                canvas.plot(ax + l, ey, 1)
                canvas.plot(ax + r, ey, 1)
            case .flying:
                let frame = flapping || perchIndex != nil ? Int((flapPhase * 4).rounded(.down)) % 4 : 1
                let sprite = Owl.wings[frame == 3 ? 1 : frame]
                let ax = ifloor(position.x), ay = ifloor(position.y) + 2
                let side = moonX.map { $0 > position.x ? 1 : -1 } ?? 0
                for p in sprite {
                    let dx = facing > 0 ? p.dx : -p.dx
                    put(canvas, ax + dx, ay + p.dy, p.kind, dx, side, moonLight)
                }
            }
        }

        /// A sprite pixel: dark against anything lit behind it (a silhouette), and against the dark a rim
        /// the moon catches on its side — sparse on the other.
        @inline(__always)
        private func put(_ canvas: Canvas, _ x: Int, _ y: Int, _ kind: UInt8, _ dx: Int, _ side: Int, _ m: Float) {
            guard kind != 2 else { canvas.plot(x, y, 1); return }
            if kind == 0 || canvas.value(x, y) >= 0.45 { canvas.plot(x, y, 0); return }
            // The rim: whole on the moon's side, every other pixel elsewhere; a few dots with no moon.
            let moonward = m > 0.08 && (side == 0 || dx * side >= 0)
            let dotted = (x + y) & 1 == 0
            canvas.plot(x, y, moonward || (m > 0.08 && dotted) || (x * 7 + y * 3) % 5 < 2 ? 1 : 0)
        }
    }
}
