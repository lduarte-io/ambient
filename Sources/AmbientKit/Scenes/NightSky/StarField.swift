import Foundation

// The sky itself: the real northern constellations placed by right ascension and declination around
// the pole, a scatter of background stars, and the Milky Way as a band of faint ones along the true
// galactic plane. Everything is stored pole-relative at sky angle 0 and rotated once per frame, so the
// whole sky wheels for one sine and one cosine.

extension NightSky {
    struct SkyStar {
        var x: Float
        var y: Float
        /// Faint stars: 0…1, how much light survives the moon. Bright stars: unused.
        var base: Float
        var phase: Float
        var rate: Float
        /// 0 a faint pixel · 1 a hard pixel · 2 a small glint · 3 a big glint.
        var kind: UInt8
    }

    struct StarField {
        let pole: Vec2
        let pxPerDegree: Double
        /// How far from the pole the sky is populated: the farthest corner of the canvas.
        let radius: Double
        private(set) var faint: [SkyStar] = []
        private(set) var bright: [SkyStar] = []
        /// One slow sine, tabled: the faint stars' twinkle, 0.62…1.
        let wave: [Float]
        let seed: UInt64

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            let w = Double(size.width), h = Double(size.height)
            pole = Vec2(0.40 * w, 0.36 * h)
            pxPerDegree = 3.3 * unit
            var far = 0.0
            for c in [Vec2(0, 0), Vec2(w, 0), Vec2(0, h), Vec2(w, h)] { far = max(far, c.distance(to: pole)) }
            radius = far + 4
            wave = (0..<256).map { 0.81 + 0.19 * Float(sin(Double($0) / 256 * 2 * .pi)) }
            seed = rng.next()
            let density = unit * unit

            // The catalogue: the real ones, so the Dippers and Cassiopeia wheel round Polaris.
            for s in Catalogue.stars {
                let p = place(ra: s.ra, dec: s.dec)
                add(x: p.x, y: p.y, kind: s.kind, base: 0.92, rng: &rng)
            }
            // The Pleiades, drawn a little larger than life so the cluster reads as one.
            let seven = place(ra: 3.79, dec: 24.1)
            for (dx, dy, k) in Catalogue.pleiades {
                add(x: seven.x + dx * 2.3 * unit, y: seven.y + dy * 2.3 * unit, kind: k, base: 0.85, rng: &rng)
            }

            // Background stars, uniform over the sky: mostly faint, a few hard pixels, none glinting — the
            // glints are the real bright stars alone, so the constellations stand out as they do outdoors.
            let field = Int(1500 * density)
            for _ in 0..<field {
                let r = radius * rng.unit().squareRoot(), a = rng.range(0, 2 * .pi)
                let roll = rng.unit()
                var kind: UInt8 = roll < 0.9 ? 0 : 1
                // Polaris stands alone: no hard pixel within a few degrees of the pole either.
                if r < 4 * pxPerDegree { kind = 0 }
                let u = rng.unit()
                add(x: r * cos(a), y: r * sin(a), kind: kind, base: Float(0.16 + 0.8 * u * u), rng: &rng)
            }

            // The Milky Way: faint stars accepted by galactic latitude, patchy, with a dark rift.
            let patchSeed = rng.next()
            let wanted = Int(3400 * density)
            var made = 0, tries = 0
            while made < wanted, tries < 400_000 {
                tries += 1
                let r = radius * rng.unit().squareRoot(), a = rng.range(0, 2 * .pi)
                let x = r * cos(a), y = r * sin(a)
                let b = StarField.galacticLatitude(ra: a, dec: (90 - r / pxPerDegree) * .pi / 180) * 180 / .pi
                var p = exp(-(b * b) / (8.5 * 8.5))
                guard p > 0.02 else { continue }
                let k = 1 / (34 * unit)
                let patch = Noise.smooth(x * k + 40, y * k + 40, seed: patchSeed)
                p *= 0.22 + 0.78 * smoothstep(0.25, 0.7, patch)
                let rift = Noise.smooth(x * k * 0.6 + 9, y * k * 0.6 + 9, seed: patchSeed &+ 3)
                if rift > 0.42 { p *= 1 - 0.85 * exp(-pow((b - 1.2) / 1.7, 2)) }
                guard rng.unit() < p else { continue }
                let u = rng.unit()
                add(x: x, y: y, kind: 0, base: Float(0.18 + 0.5 * u * u + 0.16 * p), rng: &rng)
                made += 1
            }
        }

        private mutating func add(x: Double, y: Double, kind: UInt8, base: Float, rng: inout SplitMix64) {
            let s = SkyStar(x: Float(x), y: Float(y), base: base, phase: Float(rng.range(0, 256)),
                            rate: Float(rng.range(60, 300)), kind: kind)
            if kind == 0 { faint.append(s) } else { bright.append(s) }
        }

        /// Sky position → pole-relative pixels at sky angle 0. Seen from the ground looking north, right
        /// ascension runs clockwise round the pole (later stars sit to the east, the right, above it).
        func place(ra hours: Double, dec degrees: Double) -> Vec2 {
            let r = (90 - degrees) * pxPerDegree, a = hours / 24 * 2 * .pi
            return Vec2(r * cos(a), r * sin(a))
        }

        /// Galactic latitude of an equatorial direction (radians in, radians out).
        static func galacticLatitude(ra: Double, dec: Double) -> Double {
            let poleRA = 192.86 * .pi / 180, poleDec = 27.13 * .pi / 180
            return asin(clamp(sin(dec) * sin(poleDec) + cos(dec) * cos(poleDec) * cos(ra - poleRA), -1, 1))
        }

        /// A sky point's place on the canvas at this sky angle, with the camera drifted by `shift`.
        func screen(_ p: Vec2, angle: Double, shift: (x: Int, y: Int) = (0, 0)) -> Vec2 {
            pole + Vec2(Double(shift.x), Double(shift.y)) + p.rotated(by: angle)
        }

        struct Light {
            var moon: Float
            var pointer: Vec2
            var pointerGlow: Float
            var pointerReach: Float
        }

        func draw(into canvas: Canvas, angle: Double, time: Double, light: Light, land: Land, shift: (x: Int, y: Int),
                  unit: Double) {
            let w = canvas.width
            let wf = Float(w), hf = Float(min(canvas.height, land.bottomOfSky + shift.y + 1))
            let c = Float(cos(angle)), s = Float(sin(angle))
            // The sky drifts with the camera as the land does, so even the pole star travels.
            let px0 = Float(pole.x) + Float(shift.x), py0 = Float(pole.y) + Float(shift.y)
            let px = canvas.pixels
            let keep = 1 - 0.5 * light.moon, cut = 0.27 * light.moon
            let haze = Float(1 / (58 * unit))
            let reach2 = light.pointerReach * light.pointerReach
            let glow = light.pointerGlow
            let ptrX = Float(light.pointer.x), ptrY = Float(light.pointer.y)
            let skyline = land.skyline
            let base = land.margin - shift.x

            for st in faint {
                let x = px0 + st.x * c - st.y * s, y = py0 + st.x * s + st.y * c
                guard x >= 0, x < wf, y >= 0, y < hf else { continue }
                let xi = Int(x), yi = Int(y)
                let above = Float(skyline[xi + base] + shift.y) - y
                guard above > 0 else { continue }
                // Thicker air near the horizon; the moon washes the faintest out.
                var v = st.base * min(1, 0.22 + above * haze) * keep - cut
                if glow > 0 {
                    let dx = x - ptrX, dy = y - ptrY, d2 = dx * dx + dy * dy
                    if d2 < reach2 { v += glow * (1 - d2 / reach2) * (0.35 + st.base) }
                }
                guard v > 0.03 else { continue }
                v *= wave[Int(Double(st.phase) + time * Double(st.rate)) & 255]
                let i = yi * w + xi
                if v > px[i] { px[i] = v }
            }

            for (n, st) in bright.enumerated() {
                let x = px0 + st.x * c - st.y * s, y = py0 + st.x * s + st.y * c
                guard x >= -3, x < wf + 3, y >= -3, y < hf + 3 else { continue }
                let xi = Int(x.rounded(.down)), yi = Int(y.rounded(.down))
                canvas.plot(xi, yi, 1)
                guard st.kind > 1 else { continue }
                var tw = Float(Noise.smooth(time * Double(st.rate) / 190 + Double(st.phase), seed: seed &+ UInt64(n)))
                if glow > 0 {
                    let dx = x - ptrX, dy = y - ptrY, d2 = dx * dx + dy * dy
                    if d2 < reach2 { tw += glow * (1 - d2 / reach2) * 0.5 }
                }
                // A second-magnitude star is a steady small cross that now and then dips to a point; a
                // first-magnitude one a larger glint that flares.
                if st.kind == 2 {
                    if tw > 0.2 { StarField.arms(canvas, xi, yi, 1) }
                } else {
                    StarField.arms(canvas, xi, yi, 1)
                    StarField.arms(canvas, xi, yi, 2)
                    if tw > 0.6 {
                        StarField.arms(canvas, xi, yi, 3)
                        canvas.plot(xi - 1, yi - 1, 1); canvas.plot(xi + 1, yi - 1, 1)
                        canvas.plot(xi - 1, yi + 1, 1); canvas.plot(xi + 1, yi + 1, 1)
                    }
                }
            }
        }

        @inline(__always)
        static func arms(_ canvas: Canvas, _ x: Int, _ y: Int, _ d: Int) {
            canvas.plot(x - d, y, 1); canvas.plot(x + d, y, 1)
            canvas.plot(x, y - d, 1); canvas.plot(x, y + d, 1)
        }
    }

    /// Right ascension in hours, declination in degrees, and how bright to draw it (1 a hard pixel,
    /// 2 a small glint, 3 a big one; 0 a faint star the moon can hide).
    enum Catalogue {
        static let stars: [(ra: Double, dec: Double, kind: UInt8)] = [
            // Ursa Minor — Polaris sits three-quarters of a degree off the pole, so even it turns. It is a
            // second-magnitude star, as bright as the Dipper's, no brighter.
            (2.530, 89.26, 2), (17.537, 86.59, 0), (16.766, 82.04, 0), (15.734, 77.79, 0),
            (14.845, 74.16, 2), (15.345, 71.83, 1), (16.292, 75.76, 0),
            // Ursa Major — the Dipper, then the bear's legs and nose.
            (11.062, 61.75, 2), (11.031, 56.38, 2), (11.897, 53.69, 2), (12.257, 57.03, 1),
            (12.900, 55.96, 2), (13.399, 54.93, 2), (13.792, 49.31, 2),
            (8.505, 60.72, 1), (8.987, 48.04, 1), (10.285, 42.91, 1), (10.372, 41.50, 1),
            (11.308, 33.09, 1), (11.161, 44.50, 1), (9.548, 51.68, 1), (9.525, 63.06, 0), (9.850, 59.04, 0),
            // Cassiopeia.
            (0.153, 59.15, 2), (0.675, 56.54, 2), (0.945, 60.72, 2), (1.430, 60.24, 2), (1.907, 63.67, 1),
            // Cepheus.
            (21.310, 62.59, 2), (21.478, 70.56, 1), (23.656, 77.63, 1), (22.828, 66.20, 1), (22.181, 58.20, 1),
            (22.486, 58.42, 0),
            // Draco.
            (17.943, 51.49, 2), (17.507, 52.30, 1), (17.892, 56.87, 0), (17.537, 55.18, 0), (19.209, 67.66, 1),
            (19.803, 70.27, 0), (18.351, 72.73, 0), (17.146, 65.71, 1), (16.400, 61.51, 1), (16.031, 58.57, 0),
            (15.415, 58.97, 1), (14.073, 64.38, 0), (12.558, 69.79, 0), (11.523, 69.33, 0),
            // Cygnus and Lyra.
            (20.690, 45.28, 3), (20.370, 40.26, 2), (20.770, 33.97, 2), (19.750, 45.13, 1), (19.512, 27.96, 1),
            (21.216, 30.23, 1), (19.938, 35.08, 0),
            (18.616, 38.78, 3), (18.835, 33.36, 1), (18.982, 32.69, 1), (18.908, 36.90, 0), (18.746, 37.61, 0),
            // Auriga, with Elnath.
            (5.278, 46.00, 3), (5.992, 44.95, 2), (5.995, 37.21, 1), (4.950, 33.17, 1), (5.033, 43.82, 1),
            (5.438, 28.61, 2),
            // Perseus.
            (3.405, 49.86, 2), (3.136, 40.96, 2), (3.080, 53.51, 1), (3.715, 47.79, 1), (3.964, 40.01, 1),
            (3.902, 31.88, 1), (2.845, 55.90, 0),
            // Andromeda (and its galaxy, a faint smudge), Triangulum, Aries, the Great Square.
            (0.140, 29.09, 2), (1.162, 35.62, 2), (2.065, 42.33, 2), (0.655, 30.86, 1),
            (0.712, 41.27, 0), (0.730, 41.50, 0), (0.694, 41.05, 0),
            (2.159, 34.99, 1), (1.885, 29.58, 1), (2.289, 33.85, 0),
            (2.120, 23.46, 2), (1.911, 20.81, 1), (23.063, 28.08, 2), (23.079, 15.21, 2), (0.221, 15.18, 1),
            // Gemini, Taurus, Orion, the Dog Stars.
            (7.577, 31.89, 2), (7.755, 28.03, 3), (6.629, 16.40, 2), (6.383, 22.51, 1), (6.732, 25.13, 1),
            (4.599, 16.51, 3), (4.477, 15.87, 0), (4.330, 15.63, 0), (4.478, 19.18, 0),
            (5.919, 7.41, 3), (5.419, 6.35, 2), (5.242, -8.20, 3), (5.796, -9.67, 2),
            (5.533, -0.30, 2), (5.604, -1.20, 2), (5.679, -1.94, 2), (5.585, 9.93, 1), (5.590, -5.40, 0),
            (7.655, 5.22, 3), (6.752, -16.72, 3),
            // Boötes, the Northern Crown, Hercules' keystone, Cor Caroli.
            (14.261, 19.18, 3), (14.750, 27.07, 2), (14.535, 38.31, 1), (15.032, 40.39, 1), (15.258, 33.31, 1),
            (13.911, 18.40, 1),
            (15.578, 26.71, 2), (15.464, 29.11, 0), (15.712, 26.30, 0), (15.549, 31.36, 0), (15.826, 26.07, 0),
            (15.960, 26.88, 0),
            (16.688, 31.60, 1), (16.715, 38.92, 1), (17.251, 36.81, 1), (17.005, 30.93, 0), (16.504, 21.49, 1),
            (12.934, 38.32, 1),
            // Leo.
            (10.140, 11.97, 3), (10.333, 19.84, 2), (11.818, 14.57, 2), (11.235, 20.52, 1), (11.237, 15.43, 1),
            (10.278, 23.42, 1), (9.764, 23.77, 1), (9.879, 26.01, 0),
            // Altair and Rasalhague, to close the Summer Triangle.
            (19.846, 8.87, 3), (19.771, 10.61, 1), (17.582, 12.56, 2),
        ]

        /// Offsets in degrees-ish from the cluster's middle.
        static let pleiades: [(Double, Double, UInt8)] = [
            (0, 0, 1), (0.9, 0.2, 0), (-1.1, -0.1, 0), (-0.7, -0.8, 0), (-0.4, 0.5, 0), (-0.9, -1.2, 0), (1.0, -0.3, 0),
        ]
    }
}
