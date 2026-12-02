import Foundation

// The moon: it rises behind the hill, arcs over and sets, a little further through its phases every
// night; near new moon it stays away and the sky is at its darkest. Its light is what washes out the
// faint stars and silvers the grass.

extension NightSky {
    struct Moon {
        /// 0 new · 0.25 first quarter · 0.5 full · 0.75 last quarter.
        var phase: Double
        var isUp = true
        /// 0…1 along tonight's arc.
        var progress: Double
        /// Seconds of dark sky left before the next moonrise.
        var darkLeft = 0.0
        var crossing = 340.0
        var riseX = 0.0, setX = 0.0, peakY = 0.0
        let baseY: Double
        let radius: Double
        let width: Double, height: Double
        private(set) var position = Vec2.zero
        /// The direction it is travelling, unit length.
        private(set) var tangent = Vec2(-1, 0)
        private(set) var nights = 0

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            width = Double(size.width)
            height = Double(size.height)
            radius = (15.5 * unit).rounded()
            baseY = 0.88 * height + radius
            // Start with a moon already up and well lit, somewhere on the early part of its arc.
            phase = rng.chance(0.5) ? rng.range(0.17, 0.44) : rng.range(0.56, 0.83)
            progress = rng.range(0.16, 0.32)
            plan(&rng)
            place()
        }

        /// The fraction of the disc that is lit.
        var illumination: Double { (1 - cos(2 * .pi * phase)) / 2 }
        /// 0 at the horizon, 1 at the top of the highest arc.
        var altitude: Double { isUp ? clamp((baseY - radius - position.y) / (0.72 * height), 0, 1) : 0 }
        /// How much cloud is over it now, 0…1 (the scene sets it).
        var veil = 0.0
        /// How much moonlight falls on the scene, 0…1.
        var light: Double { isUp ? illumination * smoothstep(0.0, 0.22, altitude) * (1 - 0.75 * veil) : 0 }

        private mutating func plan(_ rng: inout SplitMix64) {
            riseX = width * rng.range(0.62, 1.04)
            setX = width * rng.range(-0.04, 0.30)
            peakY = height * rng.range(0.11, 0.30)
            crossing = rng.range(300, 380)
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
                    nights += 1
                    darkLeft = rng.range(130, 300)
                    phase = (phase + rng.range(0.085, 0.125)).truncatingRemainder(dividingBy: 1)
                    // Around new moon it does not rise at all: a long dark night, then a thin crescent.
                    if min(phase, 1 - phase) < 0.075 {
                        darkLeft += rng.range(260, 420)
                        phase = rng.range(0.085, 0.12)
                    }
                } else {
                    place()
                }
            } else {
                darkLeft -= dt
                if darkLeft <= 0 {
                    isUp = true
                    progress = 0
                    plan(&rng)
                    place()
                }
            }
        }

        /// The seas, in a unit disc with north up: enough of them that the face reads as the moon.
        static let maria: [(x: Double, y: Double, rx: Double, ry: Double)] = [
            (-0.28, -0.46, 0.30, 0.23), (0.22, -0.42, 0.19, 0.19), (0.42, -0.10, 0.24, 0.20),
            (0.72, -0.30, 0.11, 0.09), (0.63, 0.14, 0.13, 0.18), (0.40, 0.30, 0.10, 0.10),
            (-0.62, -0.08, 0.23, 0.40), (-0.20, 0.38, 0.23, 0.16), (-0.52, 0.44, 0.11, 0.10),
        ]

        /// Draws the moon in hard pixels of its own: a halo stippled against the land's blue-noise tile
        /// (round, never a grid), and a face whose blue-noise texture is fixed to the moon so it never
        /// crawls.
        func draw(into canvas: Canvas, land: Land) {
            guard isUp else { return }
            let r = radius, c = position
            let light = Float(self.light)

            // The halo: a soft ring of light, densest at the limb.
            if light > 0.04 {
                let halo = r * 2.1, outer = r + halo
                if let ys = canvas.clipped(c.y - outer, c.y + outer, limit: canvas.height),
                   let xs = canvas.clipped(c.x - outer, c.x + outer, limit: canvas.width) {
                    let strength = 0.34 * light
                    for y in ys {
                        let dy = Double(y) + 0.5 - c.y
                        for x in xs {
                            let dx = Double(x) + 0.5 - c.x
                            let d2 = dx * dx + dy * dy
                            guard d2 < outer * outer, d2 > r * r else { continue }
                            let k = Float(1 - (d2.squareRoot() - r) / halo)
                            if strength * k * k > land.threshold(x, y) { canvas.plot(x, y, 1) }
                        }
                    }
                }
            }

            guard let ys = canvas.clipped(c.y - r, c.y + r, limit: canvas.height),
                  let xs = canvas.clipped(c.x - r, c.x + r, limit: canvas.width) else { return }
            // The lit limb leads while it waxes and trails while it wanes, tipped toward the sun below.
            let lead = phase < 0.5 ? tangent : tangent * -1
            let lit = (lead + Vec2(0, 0.3)).normalized
            let across = lit.perpendicular
            let terminator = cos(2 * .pi * phase)
            // The face turns as it crosses, the way the real one seems to between rising and setting.
            let faceX = tangent * -1, faceY = Vec2(tangent.y, -tangent.x)
            // Earthshine: the dark part of a young or old moon faintly there, its limb a ghost of dots.
            let earthshine: Float = illumination < 0.4 ? 0.07 : 0
            let ox = ifloor(c.x - r), oy = ifloor(c.y - r)
            let inner = (r - 1.1) * (r - 1.1)
            for y in ys {
                let dy = Double(y) + 0.5 - c.y
                for x in xs {
                    let dx = Double(x) + 0.5 - c.x
                    let d2 = dx * dx + dy * dy
                    guard d2 <= r * r else { continue }
                    // A threshold fixed to the moon's own face: blue noise, so no grid shows in its dark.
                    let t = land.threshold(x - ox + 37, y - oy + 91)
                    let d = Vec2(dx, dy)
                    let u = d.dot(lit), v = d.dot(across)
                    let chord = max(1e-6, (r * r - v * v).squareRoot())
                    let across01 = (u / chord - terminator) / max(1e-6, 1 - terminator)
                    guard across01 > 0 else {
                        let limb = d2 > inner && ((x + y) & 1) == 0
                        canvas.plot(x, y, earthshine > 0 && (limb || earthshine > t) ? 1 : 0)
                        continue
                    }
                    let mx = d.dot(faceX) / r, my = d.dot(faceY) / r
                    var value: Float = 1
                    for m in Moon.maria {
                        let ex = (mx - m.x) / m.rx, ey = (my - m.y) / m.ry
                        if ex * ex + ey * ey < 1 { value = 0.74; break }
                    }
                    // The light falls off toward the terminator, so the moon reads as a ball.
                    if across01 < 0.22 { value *= Float(0.45 + 0.55 * across01 / 0.22) }
                    canvas.plot(x, y, value > t ? 1 : 0)
                }
            }
        }
    }
}
