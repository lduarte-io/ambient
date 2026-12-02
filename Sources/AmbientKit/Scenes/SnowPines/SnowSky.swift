import Foundation

// The weather and the sky. The night goes in spells: a long snowfall under a closed sky, heavier and
// lighter by turns; then the cloud thins and breaks and drifts off, the snow stops, and for a while the
// moon (when it is up) lights the whole stand and the trees throw their shadows across the snow; then the
// cloud closes in and it snows again. The wind wanders, gusts cross the scene from upwind, now and then a
// squall comes through, and between spells it may change its mind about its direction.

extension SnowPines {
    struct Weather {
        enum Spell: Equatable { case snowing, clearing, clear, closing }
        private(set) var spell: Spell
        private(set) var left: Double
        private(set) var length: Double
        /// 0 a closed sky … 1 clear.
        private(set) var clearness = 0.0
        /// 0 … 1, how hard it snows.
        private(set) var snowfall = 0.6
        /// The wind's direction near the ground (+1 toward the right).
        private(set) var windSign: Double
        /// The steady part of the wind (design pixels a second) and how gusty it is.
        private(set) var calm = 3.0
        private(set) var gustiness = 0.7
        /// The squall now crossing, if any: when it began and how long it blows.
        private(set) var squallAt = -1000.0
        private(set) var squallLength = 1.0
        private(set) var nextSquall: Double
        private(set) var spells = 0
        private var from = 0.0
        let seed: UInt64

        init(rng: inout SplitMix64) {
            seed = rng.next()
            windSign = rng.chance(0.5) ? 1 : -1
            nextSquall = rng.range(70, 220)
            if rng.chance(0.3) {
                spell = .clear
                length = rng.range(60, 150)
                clearness = 1
                snowfall = 0.02
            } else {
                spell = .snowing
                length = rng.range(45, 160)
            }
            left = length
        }

        /// Seconds a squall front takes to cross the scene, and the speed gusts travel at (design px/s).
        static let gustSpeed = 75.0

        /// `moonRisesIn`: seconds until the moon is up (0 if it is up now); a clearing waits for it, mostly,
        /// so the cloud thins on a moon.
        mutating func update(dt: Double, time: Double, moonRisesIn: Double, rng: inout SplitMix64) {
            left -= dt
            if left <= 0 { advance(time: time, moonRisesIn: moonRisesIn, rng: &rng) }
            let p = clamp(1 - left / length, 0, 1)
            switch spell {
            case .snowing:
                clearness = 0
                snowfall = 0.38 + 0.62 * Noise.smooth(time / 34, seed: seed)
            case .clearing:
                clearness = smoothstep(0, 1, p)
                snowfall = from * (1 - smoothstep(0, 0.75, p)) + 0.02 * p
            case .clear:
                clearness = 0.78 + 0.22 * Noise.smooth(time / 41 + 5, seed: seed &+ 1)
                snowfall = 0.04 * smoothstep(0.55, 0.9, Noise.smooth(time / 17, seed: seed &+ 2))
            case .closing:
                clearness = from * (1 - smoothstep(0, 1, p))
                snowfall = 0.03 + 0.45 * smoothstep(0.35, 1, p)
            }
            calm = (1.5 + 5.5 * Noise.smooth(time / 63 + 11, seed: seed &+ 3)) * (spell == .clear ? 0.55 : 1)
            gustiness = spell == .clear ? 0.35 : 0.55 + 0.45 * Noise.smooth(time / 90, seed: seed &+ 5)
            nextSquall -= dt
            if nextSquall <= 0 {
                nextSquall = rng.range(160, 420)
                squallAt = time
                squallLength = rng.range(7, 13)
            }
        }

        private mutating func advance(time: Double, moonRisesIn: Double, rng: inout SplitMix64) {
            switch spell {
            case .snowing:
                // Mostly the cloud waits for the moon to be up before it breaks.
                if moonRisesIn > 0, moonRisesIn < 260, rng.chance(0.8) {
                    length = moonRisesIn + rng.range(15, 40)
                    left = length
                    return
                }
                spell = .clearing
                from = snowfall
                length = rng.range(35, 60)
            case .clearing:
                spell = .clear
                length = rng.range(70, 170)
            case .clear:
                spell = .closing
                from = clearness
                length = rng.range(30, 50)
            case .closing:
                spell = .snowing
                length = rng.range(260, 520)
                if rng.chance(0.4) { windSign = -windSign }
            }
            left = length
            spells += 1
        }

        /// How hard the gust crossing canvas column `x` blows now, 0 … about 3.
        @inline(__always)
        func gust(atX x: Double, width: Double, unit: Double, time: Double) -> Double {
            let upwind = windSign > 0 ? x : width - x
            let tau = time - upwind / (Weather.gustSpeed * unit)
            let g = max(0, Noise.wander(tau / 6.5, seed: seed &+ 4))
            let s = tau - squallAt
            let squall = s > 0 && s < squallLength + 4 ? smoothstep(0, 1.5, s) * smoothstep(0, 4, squallLength + 4 - s) : 0
            return gustiness * g * g * 2.2 + 2.4 * squall
        }

        /// The wind at canvas column `x`, scene pixels a second (its sign is its direction).
        @inline(__always)
        func wind(atX x: Double, width: Double, unit: Double, time: Double) -> Double {
            windSign * unit * (calm + 13 * gust(atX: x, width: width, unit: unit, time: time))
        }

        /// Whether a squall is crossing anywhere now.
        func squalling(time: Double, width: Double, unit: Double) -> Bool {
            let s = time - squallAt
            return s > 0 && s < squallLength + 4 + width / (Weather.gustSpeed * unit)
        }
    }

    struct Moon {
        /// 0 new · 0.5 full; kept between the quarters, so it lights the snow.
        var phase: Double
        var isUp = true
        var progress: Double
        var crossing: Double
        var darkLeft = 0.0
        var riseX = 0.0, setX = 0.0, peakY = 0.0
        let baseY: Double
        let radius: Double
        let width: Double, height: Double
        private(set) var position = Vec2.zero
        private(set) var tangent = Vec2(-1, 0)
        /// How much cloud is over it now, 0…1 (the scene sets it).
        var veil = 1.0

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            width = Double(size.width)
            height = Double(size.height)
            radius = max(5, (8.5 * unit).rounded())
            baseY = 0.66 * height + radius
            phase = rng.range(0.34, 0.66)
            progress = rng.range(0.12, 0.55)
            crossing = rng.range(1000, 1400)
            plan(&rng)
            place()
        }

        var illumination: Double { (1 - cos(2 * .pi * phase)) / 2 }
        var altitude: Double { isUp ? clamp((baseY - radius - position.y) / (0.6 * height), 0, 1) : 0 }
        /// The moonlight falling on the land, 0…1.
        var light: Double { isUp ? illumination * smoothstep(0, 0.2, altitude) * (1 - 0.92 * veil) : 0 }
        /// Seconds until it is up (0 while it is).
        var risesIn: Double { isUp ? 0 : darkLeft }

        private mutating func plan(_ rng: inout SplitMix64) {
            let east = rng.chance(0.5)
            riseX = width * (east ? rng.range(0.85, 1.05) : rng.range(-0.05, 0.15))
            setX = width * (east ? rng.range(-0.05, 0.2) : rng.range(0.8, 1.05))
            peakY = height * rng.range(0.13, 0.3)
        }

        private mutating func place() {
            let s = sin(.pi * progress), c = cos(.pi * progress)
            position = Vec2(riseX + (setX - riseX) * progress, baseY - (baseY - peakY) * s)
            tangent = Vec2(setX - riseX, -(baseY - peakY) * .pi * c).normalized
        }

        mutating func update(dt: Double, rng: inout SplitMix64) {
            if isUp {
                progress += dt / crossing
                if progress >= 1 {
                    isUp = false
                    darkLeft = rng.range(120, 280)
                    // A night later: on round its phases, kept between the quarters.
                    phase += rng.range(0.05, 0.09)
                    if phase > 0.7 { phase -= 0.4 }
                } else {
                    place()
                }
            } else {
                darkLeft -= dt
                if darkLeft <= 0 {
                    isUp = true
                    progress = 0
                    crossing = rng.range(1000, 1400)
                    plan(&rng)
                    place()
                }
            }
        }

        /// The moon in hard pixels: a halo in clear air (a wider corona through thin cloud), the face lit
        /// to its phase, all of it dimming to a ghost behind thicker cloud.
        func draw(into canvas: Canvas, thresholds: UnsafeMutableBufferPointer<Float>) {
            guard isUp else { return }
            let r = radius, c = position
            let thr = thresholds.baseAddress!
            let gm = Grain.mask
            let clear = Float(1 - veil)
            let illum = Float(illumination)
            // The halo: a ring of faint dots round the limb, wider through thin cloud.
            let thin = Float(veil > 0.05 && veil < 0.8 ? 1 - abs(veil - 0.4) / 0.4 : 0)
            let haloK = 0.22 * illum * clear + 0.16 * illum * thin
            if haloK > 0.01 {
                let halo = r * (1.6 + 1.4 * Double(thin)), outer = r + halo
                if let ys = canvas.clipped(c.y - outer, c.y + outer, limit: canvas.height),
                   let xs = canvas.clipped(c.x - outer, c.x + outer, limit: canvas.width) {
                    for y in ys {
                        let dy = Double(y) + 0.5 - c.y
                        for x in xs {
                            let dx = Double(x) + 0.5 - c.x
                            let d2 = dx * dx + dy * dy
                            guard d2 < outer * outer, d2 > r * r else { continue }
                            let k = Float(1 - (d2.squareRoot() - r) / halo)
                            if haloK * k * k > thr[((y + 29) & gm) << 6 | ((x + 13) & gm)] { canvas.plot(x, y, 1) }
                        }
                    }
                }
            }
            guard let ys = canvas.clipped(c.y - r, c.y + r, limit: canvas.height),
                  let xs = canvas.clipped(c.x - r, c.x + r, limit: canvas.width) else { return }
            let lead = phase < 0.5 ? tangent : tangent * -1
            let lit = (lead + Vec2(0, 0.25)).normalized
            let across = lit.perpendicular
            let terminator = cos(2 * .pi * phase)
            let ox = ifloor(c.x - r), oy = ifloor(c.y - r)
            for y in ys {
                let dy = Double(y) + 0.5 - c.y
                for x in xs {
                    let dx = Double(x) + 0.5 - c.x
                    let d2 = dx * dx + dy * dy
                    guard d2 <= r * r else { continue }
                    // Thresholds fixed to the face, so its seas never crawl.
                    let t = thr[((y - oy + 41) & gm) << 6 | ((x - ox + 7) & gm)]
                    let d = Vec2(dx, dy)
                    let u = d.dot(lit), v = d.dot(across)
                    let chord = max(1e-6, (r * r - v * v).squareRoot())
                    let across01 = (u / chord - terminator) / max(1e-6, 1 - terminator)
                    var value: Float = 0
                    if across01 > 0 {
                        value = 1
                        let mx = dx / r, my = dy / r
                        for m in Moon.maria {
                            let ex = (mx - m.x) / m.rx, ey = (my - m.y) / m.ry
                            if ex * ex + ey * ey < 1 { value = 0.72; break }
                        }
                        if across01 < 0.2 { value *= Float(0.5 + 2.5 * across01) }
                    }
                    // Behind cloud the face fades to a dim smudge of dots.
                    value *= 0.1 + 0.9 * clear
                    canvas.plot(x, y, value > t ? 1 : 0)
                }
            }
        }

        static let maria: [(x: Double, y: Double, rx: Double, ry: Double)] = [
            (-0.25, -0.42, 0.3, 0.24), (0.24, -0.38, 0.2, 0.2), (0.42, -0.05, 0.24, 0.2),
            (-0.58, -0.02, 0.22, 0.38), (-0.18, 0.4, 0.24, 0.17), (0.6, 0.2, 0.13, 0.17),
        ]
    }

    /// The cloud deck: one drifting field of noise; the clearer the sky, the more of it opens.
    struct CloudField {
        let tile: TileNoise
        let lo: Float, hi: Float
        /// How far the cloud has drifted (scene pixels), and its own wind aloft.
        var drift = 0.0
        let aloft: Double
        let sx: Double, sy: Double

        init(unit: Double, rng: inout SplitMix64) {
            tile = TileNoise(size: 64, period: 4, seed: rng.next())
            var lo: Float = 1, hi: Float = 0
            for y in 0..<64 {
                for x in 0..<64 {
                    let v = tile.sample(Double(x), Double(y))
                    lo = min(lo, v)
                    hi = max(hi, v)
                }
            }
            self.lo = lo
            self.hi = max(lo + 0.01, hi)
            aloft = (rng.chance(0.5) ? 1 : -1) * rng.range(3, 6) * unit
            sx = 16 / (170 * unit)
            sy = 16 / (70 * unit)
        }

        /// How much cloud lies over a point of the sky (0 clear … 1), for this much clearness.
        @inline(__always)
        func cover(_ x: Double, _ y: Double, clearness: Double) -> Double {
            if clearness <= 0.001 { return 1 }
            let c = -0.15 + 1.3 * clearness
            // Sampled a little askew, so the noise's lattice never lays a cloud's edge along a ruled row.
            let u = (x - drift) * sx, v = y * sy
            let n = Double((tile.sample(u + 0.37 * v, v - 0.23 * u) - lo) / (hi - lo))
            return smoothstep(c - 0.11, c + 0.11, n)
        }

        /// The overcast's finer light and shade at a point (0 dull … 1 bright), drifting with the cloud and
        /// askew as `cover` is.
        @inline(__always)
        func texture(_ x: Double, _ y: Double) -> Double {
            let u = (x - drift) * sx * 2.3, v = y * sy * 1.7
            return Double((tile.sample(u + 0.41 * v + 19, v - 0.29 * u + 7) - lo) / (hi - lo))
        }
    }

    struct Star {
        var x: Double, y: Double
        /// 0 faint, 1 plain, 2 bright (a small cross).
        let kind: Int
        let seed: UInt64
    }
}
