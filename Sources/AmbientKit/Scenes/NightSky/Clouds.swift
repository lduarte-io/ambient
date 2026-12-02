import Foundation

// Thin cloud. The weather comes in spells: most of the night is clear, then for a while wisps drift
// through on the wind, now and then thick enough to shut the observatory. A wisp hides the stars behind
// it, catches the moonlight (and glows round the moon when it crosses it), and dims the moonlight on the
// land, so light moves across the hill. Its stipple is fixed to the cloud and travels with it.

extension NightSky {
    struct Cloud {
        var centre: Vec2
        /// Half-width and half-height of the wisp's envelope.
        var rx: Double, ry: Double
        /// How thick it is at its heart, 0…1.
        var thickness: Double
        var speed: Double
        var age = 0.0
        /// Where in the noise tile its shape comes from.
        var ox: Double, oy: Double
        /// Its own stipple offset, so its dots travel with it.
        var dotX: Int, dotY: Int
    }

    struct Clouds {
        private(set) var clouds: [Cloud] = []
        /// 0 clear … 1 a cloudy spell, wandering slowly.
        private(set) var weather = 0.0
        /// The wind aloft, scene pixels a second (its sign is its direction); it turns between spells.
        private(set) var wind: Double
        private var nextWisp: Double
        private let weatherSeed: UInt64
        private let tile: TileNoise
        let unit: Double
        let width: Double, height: Double

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            self.unit = unit
            width = Double(size.width)
            height = Double(size.height)
            weatherSeed = rng.next()
            tile = TileNoise(size: 64, period: 4, seed: rng.next())
            wind = (rng.chance(0.5) ? 1 : -1) * rng.range(3.5, 7) * unit
            nextWisp = rng.range(60, 240)
            clouds.reserveCapacity(10)
        }

        /// How much cloud is over the sky now (0…1), for the observatory's shutter.
        var overcast: Double {
            var c = 0.0
            for k in clouds where k.centre.x > -k.rx * 0.5 && k.centre.x < width + k.rx * 0.5 {
                c += k.thickness * k.rx * k.ry / (width * height * 0.06)
            }
            return min(1, c) * smoothstep(0.35, 0.8, weather)
        }

        mutating func update(dt: Double, time: Double, rng: inout SplitMix64) {
            let was = weather
            weather = smoothstep(0.52, 0.82, Noise.smooth(time / 380 + 3.7, seed: weatherSeed))
            // Between spells the wind aloft may change its mind.
            if was > 0.02, weather <= 0.02, clouds.isEmpty, rng.chance(0.5) {
                wind = (rng.chance(0.5) ? 1 : -1) * rng.range(3.5, 7) * unit
            }
            for i in clouds.indices {
                clouds[i].centre.x += clouds[i].speed * dt
                clouds[i].age += dt
            }
            clouds.removeAll { $0.centre.x - $0.rx > width + 2 || $0.centre.x + $0.rx < -2 }

            // Wisps come often in a spell and only now and then out of one.
            nextWisp -= dt * (0.08 + 2.4 * weather)
            if nextWisp <= 0 {
                nextWisp = rng.range(14, 40)
                if clouds.count < 9 {
                    let rx = rng.range(45, 140) * unit
                    let ry = rng.range(7, 18) * unit * (0.8 + 0.6 * weather)
                    let y = rng.range(0.06, 0.58) * height
                    let thick = rng.range(0.35, 0.65) + 0.35 * weather * rng.unit()
                    let speed = wind * rng.range(0.8, 1.2)
                    clouds.append(Cloud(centre: Vec2(speed > 0 ? -rx : width + rx, y), rx: rx, ry: ry,
                                        thickness: min(1, thick), speed: speed,
                                        ox: rng.range(0, 64), oy: rng.range(0, 64),
                                        dotX: rng.int(0, 127), dotY: rng.int(0, 127)))
                }
            }
        }

        /// The cloud's density at a pixel, 0…1.
        @inline(__always)
        private func density(_ k: Cloud, _ x: Double, _ y: Double) -> Double {
            let ex = (x - k.centre.x) / k.rx, ey = (y - k.centre.y) / k.ry
            let e = ex * ex + ey * ey
            guard e < 1 else { return 0 }
            let env = (1 - e) * (1 - e)
            guard env * k.thickness > 0.012 else { return 0 }
            // Streaked along the wind, slowly changing shape as it goes.
            let n = Double(tile.sample((x - k.centre.x) * 0.16 / unit + k.ox + k.age * 0.05,
                                       y * 0.42 / unit + k.oy))
            return k.thickness * env * smoothstep(0.32, 0.72, n)
        }

        /// How much cloud lies over a disc (the moon, for its light on the land): the most at its middle
        /// or any of four points on its rim.
        func cover(at p: Vec2, radius r: Double) -> Double {
            var d = 0.0
            for k in clouds {
                d = max(d, density(k, p.x, p.y), density(k, p.x - r, p.y), density(k, p.x + r, p.y),
                        density(k, p.x, p.y - r), density(k, p.x, p.y + r))
            }
            return d
        }

        /// Veils what is drawn behind and lights the wisps with the moon. `glow` is the moonlight, `moon`
        /// where it is and its radius; the land's stipple tile gives the dots.
        func draw(into canvas: Canvas, glow: Float, moon: Vec2?, moonRadius: Double, land: Land) {
            let px = canvas.pixels
            let w = canvas.width
            // Past this the moon's glow on a cloud is too faint to light a dot.
            let reach2 = (moonRadius * 14) * (moonRadius * 14)
            for k in clouds {
                guard let ys = canvas.clipped(k.centre.y - k.ry, k.centre.y + k.ry, limit: canvas.height),
                      let xs = canvas.clipped(k.centre.x - k.rx, k.centre.x + k.rx, limit: canvas.width) else { continue }
                let shiftX = Int(k.centre.x.rounded(.down))
                for y in ys {
                    let fy = Double(y) + 0.5
                    let row = y * w
                    for x in xs {
                        let fx = Double(x) + 0.5
                        let d = density(k, fx, fy)
                        guard d > 0.01 else { continue }
                        // Moonlit: a little everywhere under a bright moon, a lot close round it.
                        var light: Float = 0.02
                        if glow > 0 {
                            var near = 0.0
                            if let moon {
                                let dx = fx - moon.x, dy = fy - moon.y, d2 = dx * dx + dy * dy
                                if d2 < reach2 {
                                    near = exp(-max(0, d2.squareRoot() - moonRadius) / (moonRadius * 2.6))
                                }
                            }
                            light += glow * Float(0.07 + 0.6 * near)
                        }
                        let i = row + x
                        let lx = x - shiftX + k.dotX
                        if Float(d) * light > land.threshold(lx, y + k.dotY) * 0.55 {
                            px[i] = 1
                        } else if px[i] >= 1 {
                            // A hard pixel behind it (the moon, a bright star) thins out in the cloud's own
                            // dots rather than the dither's stripes.
                            px[i] = land.threshold(lx + 64, y + k.dotY + 64) > Float(0.92 * d) ? 1 : 0
                        } else {
                            px[i] *= Float(1 - 0.92 * d)
                        }
                    }
                }
            }
        }
    }
}
