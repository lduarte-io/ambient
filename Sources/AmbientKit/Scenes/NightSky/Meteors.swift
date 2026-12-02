import Foundation

// Things that cross the sky: sporadic meteors, the odd shower from a radiant that turns with the
// stars, a rare fireball that leaves a train, satellites, and the shooting star a click sends.

extension NightSky {
    struct Meteor {
        enum Kind { case sporadic, wish, fireball }
        var origin: Vec2
        var position: Vec2
        var direction: Vec2
        var speed: Double
        var age = 0.0
        var life: Double
        var tail: Double
        var bright: Float
        var kind: Kind
        /// The train's dice and its high wind (a train is all a sporadic lacks).
        var seed: UInt64 = 0
        var wind = Vec2.zero

        var done: Bool { age >= life }
        var travelled: Double { position.distance(to: origin) }
    }

    /// What a bright meteor leaves behind: a line of glowing air that the high wind bends, breaks up into
    /// fragments and fades.
    struct Train {
        var from: Vec2
        var to: Vec2
        var age = 0.0
        var life: Double
        var strength: Float
        /// Its own dice for where it breaks, and which way the high wind carries it.
        var seed: UInt64
        var wind: Vec2

        /// Draws a train `age` seconds old (0 while it is still being laid).
        static func draw(into canvas: Canvas, from: Vec2, to: Vec2, age: Double, life: Double, strength: Float,
                         seed: UInt64, wind: Vec2) {
            let d = to - from
            let n = Int(d.length)
            guard n > 1 else { return }
            let across = d.normalized.perpendicular
            let fade = Float(max(0, 1 - age / life))
            // It shrinks from both ends as it fades, and the wind kinks it more the older it is.
            let ends = 0.04 + 0.42 * (1 - Double(fade))
            let kink = min(age, 4) * 0.9
            for k in 0...n {
                let s = Double(k) / Double(n)
                let fromEnd = min(s, 1 - s)
                guard fromEnd > ends * 0.5 else { continue }
                let lump = Float(Noise.smooth(s * 7 + age * 0.35, seed: seed))
                let density = strength * fade * (0.25 + 0.95 * lump) * Float(smoothstep(ends * 0.5, ends, fromEnd))
                guard Float(Noise.hash(k, 0, seed)) < density else { continue }
                let bend = (Noise.smooth(s * 3.1, seed: seed &+ 1) - 0.5) * 2 * kink
                canvas.plot(from + d * s + across * bend + wind * age, 1, .lighten)
            }
        }
    }

    /// The small burst of light where a wish was made.
    struct Flash {
        var at: Vec2
        var age = 0.0
    }

    struct Satellite {
        var position: Vec2
        var velocity: Vec2
        var age = 0.0
        /// When it slides into the earth's shadow and fades.
        var shadowAt: Double
        var flareAt: Double
    }

    struct Meteors {
        private(set) var meteors: [Meteor] = []
        private(set) var trains: [Train] = []
        private(set) var flashes: [Flash] = []
        private(set) var satellites: [Satellite] = []
        var nextSporadic: Double
        var nextFireball: Double
        var nextSatellite: Double
        var nextShower: Double
        var showerLeft = 0.0
        /// The shower's radiant, as a sky point (pole-relative at sky angle 0).
        var radiant = Vec2.zero
        let unit: Double
        let width: Double, height: Double

        static let radiants: [(ra: Double, dec: Double)] = [(3.2, 58), (7.5, 33), (18.1, 34), (15.3, 49.5)]

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            self.unit = unit
            width = Double(size.width)
            height = Double(size.height)
            nextSporadic = rng.range(6, 20)
            nextFireball = rng.range(200, 600)
            nextSatellite = rng.range(40, 160)
            nextShower = rng.range(420, 1100)
            meteors.reserveCapacity(32)
            trains.reserveCapacity(32)
            flashes.reserveCapacity(16)
            satellites.reserveCapacity(4)
        }

        mutating func update(dt: Double, rng: inout SplitMix64, sky: StarField, angle: Double, shift: (x: Int, y: Int),
                             moonLight: Double, horizon: (Int) -> Int) {
            for i in meteors.indices {
                meteors[i].age += dt
                meteors[i].position += meteors[i].direction * (meteors[i].speed * dt)
                if meteors[i].done, meteors[i].kind != .sporadic, trains.count < 30 {
                    let m = meteors[i]
                    trains.append(Train(from: m.origin, to: m.position - m.direction * min(m.tail, m.travelled),
                                        life: m.kind == .fireball ? 6 : 2.6, strength: m.kind == .fireball ? 0.9 : 0.75,
                                        seed: m.seed, wind: m.wind))
                }
            }
            meteors.removeAll { $0.done }
            for i in trains.indices { trains[i].age += dt }
            trains.removeAll { $0.age >= $0.life }
            for i in flashes.indices { flashes[i].age += dt }
            flashes.removeAll { $0.age >= 0.5 }
            for i in satellites.indices {
                satellites[i].age += dt
                satellites[i].position += satellites[i].velocity * dt
            }
            satellites.removeAll {
                $0.age > $0.shadowAt + 3 || $0.position.x < -4 || $0.position.x > width + 4
                    || $0.position.y < -4 || $0.position.y > height
            }

            // Sporadics: fewer show under a bright moon.
            nextSporadic -= dt * (1 - 0.5 * moonLight)
            if nextSporadic <= 0 {
                nextSporadic = showerLeft > 0 ? rng.range(2.5, 9) : rng.range(14, 50)
                spawnSporadic(&rng, sky: sky, angle: angle, shift: shift, horizon: horizon)
            }
            if showerLeft > 0 {
                showerLeft -= dt
            } else {
                nextShower -= dt
                if nextShower <= 0 {
                    nextShower = rng.range(900, 1900)
                    showerLeft = rng.range(100, 200)
                    let r = Meteors.radiants[rng.int(0, Meteors.radiants.count - 1)]
                    radiant = sky.place(ra: r.ra, dec: r.dec)
                    nextSporadic = min(nextSporadic, 3)
                }
            }
            nextFireball -= dt
            if nextFireball <= 0 {
                nextFireball = rng.range(420, 1000)
                let from = Vec2(rng.range(0.1, 0.9) * width, rng.range(0.05, 0.4) * height)
                let a = rng.chance(0.5) ? rng.range(0.2, 0.75) : rng.range(.pi - 0.75, .pi - 0.2)
                add(Meteor(origin: from, position: from, direction: Vec2.angle(a), speed: rng.range(120, 170) * unit,
                           life: rng.range(1.5, 2.1), tail: 52 * unit, bright: 1, kind: .fireball,
                           seed: rng.next(), wind: Vec2(rng.range(-2.5, 2.5), rng.range(0.5, 2)) * unit))
            }
            nextSatellite -= dt
            if nextSatellite <= 0 {
                nextSatellite = rng.range(140, 420)
                // In from the left or right edge, across and gently up or down.
                let fromLeft = rng.chance(0.5)
                let y = rng.range(0.06, 0.55) * height
                let speed = rng.range(8, 14) * unit
                let a = rng.range(-0.45, 0.3)
                let v = Vec2(cos(a) * (fromLeft ? 1 : -1), sin(a)) * speed
                if satellites.count < 3 {
                    satellites.append(Satellite(position: Vec2(fromLeft ? -2 : width + 2, y), velocity: v,
                                                shadowAt: rng.chance(0.45) ? rng.range(12, 34) : 1e9,
                                                flareAt: rng.chance(0.3) ? rng.range(8, 30) : 1e9))
                }
            }
        }

        private mutating func add(_ m: Meteor) {
            if meteors.count < 30 { meteors.append(m) }
        }

        private mutating func spawnSporadic(_ rng: inout SplitMix64, sky: StarField, angle: Double, shift: (x: Int, y: Int),
                                            horizon: (Int) -> Int) {
            var from = Vec2(rng.range(0.03, 0.97) * width, rng.range(0.02, 0.62) * height)
            var dir: Vec2
            if showerLeft > 0, rng.chance(0.8) {
                // Shower members streak away from the radiant, wherever the turning sky has carried it.
                let r = sky.screen(radiant, angle: angle, shift: shift)
                dir = Vec2.angle(rng.range(0, 2 * .pi))
                from = r + dir * (rng.range(18, 190) * unit)
                if dir.y < -0.5 { dir.y = -dir.y; from = r + dir * (rng.range(18, 190) * unit) }
            } else {
                dir = Vec2.angle(rng.range(0.25, .pi - 0.25))
            }
            guard from.x > 2, from.x < width - 2, from.y > 2,
                  Int(from.y) < horizon(Int(from.x)) - Int(6 * unit) else { return }
            let big = rng.chance(0.18)
            add(Meteor(origin: from, position: from, direction: dir, speed: rng.range(210, 400) * unit,
                       life: big ? rng.range(0.6, 0.95) : rng.range(0.3, 0.6),
                       tail: (big ? rng.range(34, 50) : rng.range(14, 30)) * unit,
                       bright: big ? 1 : Float(rng.range(0.55, 0.9)), kind: .sporadic))
        }

        /// A click: a shooting star from that point, heading `direction`, with a flash where it began.
        /// `seed` is the pointer's dice for its train.
        mutating func wish(from: Vec2, direction: Vec2, speed: Double, seed: UInt64) {
            if flashes.count >= 12 { flashes.removeAll { $0.age > 0.2 } }
            if flashes.count < 14 { flashes.append(Flash(at: from)) }
            if meteors.count >= 30, let i = meteors.firstIndex(where: { $0.kind == .sporadic }) { meteors.remove(at: i) }
            let windAngle = Double(seed % 628) / 100
            add(Meteor(origin: from, position: from, direction: direction, speed: speed, life: 0.85,
                       tail: 46 * unit, bright: 1, kind: .wish, seed: seed,
                       wind: Vec2(cos(windAngle) * 2.2, abs(sin(windAngle)) * 1.6 + 0.4) * unit))
        }

        func draw(into canvas: Canvas) {
            for t in trains {
                Train.draw(into: canvas, from: t.from, to: t.to, age: t.age, life: t.life, strength: t.strength,
                           seed: t.seed, wind: t.wind)
            }
            for m in meteors {
                // In fast, out slow.
                let env = Float(min(1, m.age / 0.07) * min(1, (m.life - m.age) / 0.3))
                let tail = min(m.tail, m.travelled)
                if m.kind != .sporadic, m.travelled > tail {
                    // The train being laid behind the head.
                    Train.draw(into: canvas, from: m.origin, to: m.position - m.direction * tail, age: 0, life: 1,
                               strength: m.kind == .fireball ? 0.9 : 0.75, seed: m.seed, wind: .zero)
                }
                let n = max(1, Int(tail))
                for k in 0...n {
                    let f = 1 - Float(k) / Float(n + 1)
                    canvas.plot(m.position - m.direction * Double(k), m.bright * env * f * f.squareRoot(), .lighten)
                }
                if m.kind == .sporadic {
                    if m.bright >= 1 { canvas.plot(m.position, env > 0.5 ? 1 : env, .lighten) }
                } else {
                    // A head with some body: a small cross, a bigger one as a fireball breaks up.
                    let x = ifloor(m.position.x), y = ifloor(m.position.y)
                    let last = m.kind == .fireball && m.life - m.age < 0.35
                    let arm = last ? 3 : m.kind == .fireball ? 2 : 1
                    canvas.plot(x, y, 1)
                    for d in 1...arm {
                        canvas.plot(x - d, y, 1); canvas.plot(x + d, y, 1)
                        canvas.plot(x, y - d, 1); canvas.plot(x, y + d, 1)
                    }
                    if last {
                        canvas.plot(x - 1, y - 1, 1); canvas.plot(x + 1, y - 1, 1)
                        canvas.plot(x - 1, y + 1, 1); canvas.plot(x + 1, y + 1, 1)
                    }
                }
            }
            for f in flashes {
                // A four-pointed glint that opens fast and closes.
                let k = f.age / 0.5
                let arm = Int((7 * unit * sin(.pi * min(1, k * 1.15)).magnitude).rounded())
                let x = ifloor(f.at.x), y = ifloor(f.at.y)
                canvas.plot(x, y, 1)
                guard arm > 0 else { continue }
                for d in 1...arm {
                    let v: Float = d * 2 <= arm + 1 ? 1 : 0.55
                    canvas.plot(x - d, y, v, .lighten); canvas.plot(x + d, y, v, .lighten)
                    canvas.plot(x, y - d, v, .lighten); canvas.plot(x, y + d, v, .lighten)
                }
                if arm > 3 {
                    canvas.plot(x - 1, y - 1, 1); canvas.plot(x + 1, y - 1, 1)
                    canvas.plot(x - 1, y + 1, 1); canvas.plot(x + 1, y + 1, 1)
                }
            }
            for s in satellites {
                let fade = Float(clamp(1 - (s.age - s.shadowAt) / 2.5, 0, 1))
                let x = ifloor(s.position.x), y = ifloor(s.position.y)
                canvas.plot(x, y, fade, .lighten)
                let flare = abs(s.age - s.flareAt)
                if flare < 1.1, fade >= 1 {
                    canvas.plot(x - 1, y, 1); canvas.plot(x + 1, y, 1); canvas.plot(x, y - 1, 1); canvas.plot(x, y + 1, 1)
                    if flare < 0.4 {
                        canvas.plot(x - 2, y, 1); canvas.plot(x + 2, y, 1); canvas.plot(x, y - 2, 1); canvas.plot(x, y + 2, 1)
                    }
                }
            }
        }
    }
}
