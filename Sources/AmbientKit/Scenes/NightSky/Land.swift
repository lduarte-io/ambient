import Foundation

// The land under the sky: a far ridge, the near hill the observatory stands on, and a few conifers on
// its shoulder. All of it is drawn as stipple — grass catching moonlight, in flowing gusts — in hard
// 1-bit pixels of its own, never the Director's dither: the stipple pattern is fixed to the LAND, and
// the land drifts a few pixels under a slow camera, so no lit pixel of it stays put (rail 8).

extension NightSky {
    final class Land {
        static let tile = 128
        let width: Int, height: Int
        /// Extra columns either side, so the land can drift under the camera.
        let margin: Int
        let count: Int
        let unit: Double
        /// Per land column (index = land x + margin): the near hill's ground, the top of whatever
        /// stands on it (trees), the far ridge, and the highest of them all.
        private(set) var ground: [Int]
        private(set) var canopy: [Int]
        private(set) var far: [Int]
        private(set) var skyline: [Int]
        private var slope: [Float]
        private var farSlope: [Float]
        /// The tree standing in each column (the nearest, where two overlap); nil where none does.
        private var trees: [Tree?]
        /// The tips of the taller pines (land x, the tip's row): where an owl may sit.
        let perches: [(x: Int, y: Int)]
        /// Thresholds in [0, 1), tiled: a pixel is lit where its light beats its threshold.
        let stipple: [Float]
        let top: Int
        /// The lowest row any sky shows in (land coordinates).
        let bottomOfSky: Int
        /// Where the observatory stands: land x, and the ground row under it.
        let domeX: Int
        let domeY: Int
        private let gustSeed: UInt64
        private var nearLight: [Float]
        private var rimLight: [Float]
        private var farLight: [Float]
        private var gust: [Float]
        private var lean: [Int]
        private let nearFall: [Float]
        private let farFall: [Float]
        private let starFall: [Float]

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            width = size.width
            height = size.height
            self.unit = unit
            margin = Int((14 * unit).rounded(.up)) + 4
            count = width + 2 * margin
            let w = Double(width), h = Double(height)
            let s1 = rng.next(), s2 = rng.next(), s3 = rng.next(), s4 = rng.next()
            gustSeed = rng.next()

            let summit = rng.range(0.66, 0.74)
            func hill(_ x: Double) -> Double {
                let t = x / w
                let rise = exp(-pow((t - summit) / 0.36, 2) * 1.3)
                return 0.935 * h - 0.225 * h * rise
                    + 5.5 * unit * Noise.wander(t * 4.3 + 3, seed: s1) + 1.6 * unit * Noise.wander(t * 15 + 9, seed: s2)
            }
            let dx = Int((summit * w).rounded())
            domeX = dx
            let pad = hill(Double(dx))
            domeY = Int(pad.rounded())

            var ground = [Int](repeating: 0, count: count)
            var far = [Int](repeating: 0, count: count)
            var exact = [Double](repeating: 0, count: count)
            for i in 0..<count {
                let x = Double(i - margin), t = x / w
                // A level pad under the dome, eased back into the hill either side.
                let away = abs(x - Double(dx))
                let k = smoothstep(15 * unit, 30 * unit, away)
                exact[i] = pad + (hill(x) - pad) * k
                ground[i] = Int(exact[i].rounded())
                let ridge = 0.805 * h + 0.030 * h * Noise.wander(t * 2.1 + 11, seed: s3)
                    + 0.010 * h * Noise.wander(t * 6.7, seed: s4) - 0.05 * h * exp(-pow((t - 0.2) / 0.2, 2))
                far[i] = Int(ridge.rounded())
            }

            // Conifers on the hill's shoulders, in stands; none near the dome. Each is a spire of tiered
            // boughs: narrow under each tier, widest at its drooping tips.
            var canopy = ground
            var trees = [Tree?](repeating: nil, count: count)
            var x = -Double(margin)
            let standSeed = rng.next()
            while x < w + Double(margin) {
                let t = x / w
                let gate = Noise.smooth(t * 5.5, seed: standSeed)
                let clear = abs(x - Double(dx)) > 46 * unit
                if clear, gate > 0.44 {
                    let tall = (11 + 19 * rng.unit() * (0.5 + gate)) * unit
                    let half = max(2.5, tall * rng.range(0.26, 0.36))
                    let tiers = clamp(Int((tall / (6.5 * unit)).rounded()) + 1, 2, 6)
                    let base = Int(x.rounded()) + margin
                    let foot = Double(ground[clamp(base, 0, count - 1)])
                    let tree = Tree(tip: Int((foot - tall).rounded()), tall: Float(tall), half: Float(half),
                                    tiers: Float(tiers), centre: base)
                    for o in -Int(half.rounded())...Int(half.rounded()) {
                        let i = base + o
                        guard i >= 0, i < count else { continue }
                        // The column's top: the first row down from the tip whose boughs reach it.
                        var h = 0
                        while h < Int(tall), tree.halfWidth(Float(h)) < Float(abs(o)) { h += 1 }
                        let y = tree.tip + h
                        if h < Int(tall), y < canopy[i] {
                            canopy[i] = y
                            trees[i] = tree
                        }
                    }
                    x += half * rng.range(1.5, 3.2)
                } else {
                    x += rng.range(3, 9) * unit
                }
            }

            // Where an owl may sit: the tips of the taller pines that stand against open sky (nothing of the
            // land above the tip for a few columns either side), wholly on the canvas.
            var perches: [(x: Int, y: Int)] = []
            for i in 0..<count {
                guard let tree = trees[i], tree.centre == i, canopy[i] == tree.tip,
                      tree.tall >= Float(12 * unit), i - margin >= 12, i - margin < width - 12 else { continue }
                if ((i - 5)...(i + 5)).allSatisfy({ min(canopy[$0], far[$0]) >= tree.tip }) {
                    perches.append((i - margin, tree.tip))
                }
            }
            self.perches = perches

            var skyline = [Int](repeating: 0, count: count)
            var slope = [Float](repeating: 0, count: count)
            var farSlope = [Float](repeating: 0, count: count)
            for i in 0..<count {
                skyline[i] = min(canopy[i], far[i])
                let a = max(0, i - 4), b = min(count - 1, i + 4)
                slope[i] = Float(exact[b] - exact[a]) / Float(b - a)
                farSlope[i] = Float(far[b] - far[a]) / Float(b - a)
            }
            self.ground = ground
            self.canopy = canopy
            self.far = far
            self.skyline = skyline
            self.slope = slope
            self.farSlope = farSlope
            self.trees = trees
            top = skyline.min() ?? 0
            bottomOfSky = skyline.max() ?? height

            stipple = Land.sharedStipple
            nearLight = [Float](repeating: 0, count: count)
            rimLight = [Float](repeating: 0, count: count)
            farLight = [Float](repeating: 0, count: count)
            gust = [Float](repeating: 1, count: count)
            lean = [Int](repeating: 0, count: count)
            nearFall = (0..<height).map { 0.22 + 0.78 * Float(exp(-Double($0) / (20 * unit))) }
            farFall = (0..<height).map { 0.55 + 0.45 * Float(exp(-Double($0) / (9 * unit))) }
            starFall = (0..<height).map { 0.014 * Float(exp(-Double($0) / (11 * unit))) + 0.0012 }
        }

        /// One conifer: its tip's row (land coordinates), height, half-width at the base, how many tiers of
        /// boughs, and the land column it stands on.
        struct Tree {
            let tip: Int
            let tall: Float
            let half: Float
            let tiers: Float
            let centre: Int

            /// How far the boughs reach either side `h` rows below the tip.
            @inline(__always)
            func halfWidth(_ h: Float) -> Float {
                guard h >= 0 else { return -1 }
                let down = min(1, h / tall)
                let f = (h * tiers / tall).truncatingRemainder(dividingBy: 1)
                return half * down * (0.36 + 0.64 * f) + 0.35
            }
        }

        /// One tile for every night: it is generic blue noise, and building it is the costly part of a
        /// night (so a process builds it once).
        static let sharedStipple: [Float] = {
            var rng = SplitMix64(seed: 0x5717_1E5D)
            return makeStipple(&rng)
        }()

        /// The threshold tile, built so that whatever fraction is lit is evenly spread (best-candidate
        /// sampling, wrapped at the tile's edges): the first pixels to light are far apart, later ones
        /// fill between. Only the lower 40% is ranked; nothing on the land is ever brighter than that.
        static func makeStipple(_ rng: inout SplitMix64) -> [Float] {
            let n = tile, total = n * n, ranked = total * 2 / 5
            var t = [Float](repeating: -1, count: total)
            let cell = 8, cells = n / cell
            var grid = [[Int32]](repeating: [], count: cells * cells)
            for k in 0..<ranked {
                var best = 0, bestD = -1
                for _ in 0..<(5 + k / 900) {
                    var p = Int(rng.next() % UInt64(total))
                    while t[p] >= 0 { p = (p + 1) % total }
                    let x = p % n, y = p / n
                    var nearest = 4 * cell * cell
                    let cx = x / cell, cy = y / cell
                    for gy in -1...1 {
                        for gx in -1...1 {
                            for q in grid[((cy + gy + cells) % cells) * cells + (cx + gx + cells) % cells] {
                                var dx = abs(Int(q) % n - x), dy = abs(Int(q) / n - y)
                                if dx > n / 2 { dx = n - dx }
                                if dy > n / 2 { dy = n - dy }
                                nearest = min(nearest, dx * dx + dy * dy)
                            }
                        }
                    }
                    if nearest > bestD { bestD = nearest; best = p }
                }
                t[best] = Float(k) / Float(total)
                grid[(best / n / cell) * cells + (best % n) / cell].append(Int32(best))
            }
            let floor = Float(ranked) / Float(total)
            for i in 0..<total where t[i] < 0 { t[i] = floor + (1 - floor) * Float(rng.unit()) }
            return t
        }

        /// The stipple threshold of a land pixel.
        @inline(__always)
        func threshold(_ lx: Int, _ ly: Int) -> Float {
            stipple[((ly & (Land.tile - 1)) << 7) | (lx & (Land.tile - 1))]
        }

        /// The row of the skyline under a canvas column, with the land drifted by `shift`.
        @inline(__always)
        func horizon(atCanvasX x: Int, shift: (x: Int, y: Int)) -> Int {
            skyline[clamp(x - shift.x + margin, 0, count - 1)] + shift.y
        }

        /// `lamp` is the observatory's open door, if it is open: the lamplight falls on the grass below it.
        func draw(into canvas: Canvas, shift: (x: Int, y: Int), moon: Moon, time: Double,
                  lamp: (x: Int, y: Int, strength: Float)? = nil) {
            let m = Float(moon.light)
            let lampReach = Int(26 * unit)
            let lampX = lamp?.x ?? -10_000, lampY = lamp?.y ?? -10_000, lampK = lamp?.strength ?? 0
            // Light per column: how squarely the slope faces the moon, and the gust crossing it.
            for i in 0..<count {
                let x = Double(i - margin + shift.x)
                var facing: Float = 0, farFacing: Float = 0
                if m > 0 {
                    let to = Vec2(moon.position.x - x, moon.position.y - Double(ground[i] + shift.y)).normalized
                    let s = slope[i], n = 1 / (1 + s * s).squareRoot()
                    facing = max(0, (s * Float(to.x) - Float(to.y)) * n)
                    let f = farSlope[i], fn = 1 / (1 + f * f).squareRoot()
                    farFacing = max(0, (f * Float(to.x) - Float(to.y)) * fn)
                }
                let wind = Float(Noise.smooth(Double(i) * 0.03 / unit - time * 0.21, time * 0.027, seed: gustSeed))
                gust[i] = 0.5 + 1.0 * wind
                // Blades lean over while a gust is on them.
                lean[i] = wind > 0.62 ? 1 : wind < 0.3 ? -1 : 0
                nearLight[i] = m * (0.02 + 0.115 * facing)
                rimLight[i] = 0.12 + m * 0.26 * facing
                farLight[i] = m * (0.05 + 0.13 * farFacing)
            }

            let w = width
            let px = canvas.pixels
            let first = max(0, top + shift.y)
            guard first < height else { return }
            let mask = Land.tile - 1
            let moonSide: Float = moon.position.x > Double(domeX + shift.x) ? 1 : -1
            for y in first..<height {
                let ly = y - shift.y
                let row = y * w
                let tileRow = (ly & mask) << 7, below = ((ly + 1) & mask) << 7
                for x in 0..<w {
                    let i = x - shift.x + margin
                    guard ly >= skyline[i] else { continue }
                    var lit = false
                    let g = ground[i]
                    if ly >= g {
                        // Grass: a lit pixel is a blade's foot, and a well-lit blade stands two pixels tall,
                        // its tip leaning with the gust (read a little upwind with depth, so gusts cross
                        // the slope at a slant).
                        let depth = ly - g
                        var light = (nearLight[i] * nearFall[min(depth, height - 1)] + starFall[min(depth, height - 1)])
                            * gust[min(count - 1, i + depth / 2)]
                        // The crest catches the light too, and the gusts run along it.
                        if depth < 2 { light += rimLight[i] * (depth == 0 ? 1 : 0.4) * (0.4 + 0.6 * gust[i]) }
                        // The lamplight from an open door: a wedge on the grass, widening down the hill.
                        let down = y - lampY
                        if down >= 0, down < lampReach, abs(x - lampX) <= 1 + down {
                            let f = 1 - Float(down) / Float(lampReach)
                            light += lampK * 0.5 * f * f * (1 - Float(abs(x - lampX)) / Float(2 + down))
                        }
                        // The crest itself is one chance; below it a lit blade may stand two pixels tall.
                        // Blades lean with the gusts, so which ones catch the light changes as they pass.
                        lit = light > stipple[tileRow | ((i + lean[i]) & mask)]
                            || (depth > 0 && light * 0.9 > stipple[below | ((i - lean[i]) & mask)])
                    } else if ly >= canopy[i], let tree = trees[i] {
                        // A conifer: tiered boughs, the outline sparse in shadow and picked out moonward,
                        // the drooping tips of the boughs catching the light.
                        let o = i - tree.centre, ao = Float(abs(o))
                        let h = Float(ly - tree.tip)
                        let hw = tree.halfWidth(h)
                        if ao <= hw {
                            let edge = ao + 1 > hw || ao > tree.halfWidth(h - 1)
                            // The underside of a tier: the boughs' drooping tips, a little lit.
                            let eave = !edge && ao > tree.halfWidth(h + 1) && ly + 1 < g
                            let side = Float(o) / max(1, tree.half)
                            let toward = max(0, 0.45 + 0.55 * side * moonSide)
                            let tierEnd = (h * tree.tiers / tree.tall).truncatingRemainder(dividingBy: 1) > 0.66
                            let light: Float
                            if h < 2 {
                                light = 0.75
                            } else if edge {
                                // The outline is dotted in shadow and drawn whole where the moon catches it.
                                light = m > 0.08 && side * moonSide > -0.2 ? 0.4 + 0.42 * min(1, m * 2.5) : 0.3
                            } else if eave {
                                light = 0.22 + 0.4 * m * toward
                            } else {
                                light = (0.012 + 0.34 * m * toward * toward) * (tierEnd ? 1.6 : 0.4)
                            }
                            lit = light > stipple[tileRow | (i & mask)]
                        }
                    } else {
                        let depth = max(0, ly - far[i])
                        var light = farLight[i] * farFall[min(depth, height - 1)] + starFall[min(depth, height - 1)] * 1.5
                        // The far crest: a dotted line that the gusts run along as they do the near one.
                        if depth == 0 { light += (0.17 + 0.2 * m) * (0.4 + 0.6 * gust[i]) }
                        lit = light > stipple[tileRow | (i & mask)]
                    }
                    px[row + x] = lit ? 1 : 0
                }
            }
        }
    }
}
