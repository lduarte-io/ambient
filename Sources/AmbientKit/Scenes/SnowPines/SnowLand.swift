import Foundation

// The land under the snow: a near slope rising to one side, where the stand grows, and beyond it on the
// low side a far ridge with its own small forest and the cabin. Everything is snow, and all of it is
// drawn in hard pixels of its own against the scene's grain: sparse, slowly glittering dots that gather
// on the crests and the drift lines and thin out in the trees' shadows. The grain is fixed to the land,
// and the land drifts a few pixels under a slow camera, so no lit pixel of it stays put (rail 8).

extension SnowPines {
    /// How the land is lit this frame.
    struct GroundLight {
        /// The light the overcast gives everywhere, and the moonlight on top of it (0 when it is hidden).
        var ambient: Float
        var moon: Float
        /// The far ridge's share, dimmed by falling snow.
        var far: Float
        /// The crest lines' extra.
        var rim: Float
        /// How strongly the drift lines show.
        var drift: Float
        /// Where the moon is (canvas), for which slopes face it.
        var moonAt: Vec2
        /// The falling snow's own light between us and the far ridge: through a heavy fall under cloud the
        /// ridge and its forest fade toward the glow behind them, not toward black.
        var farHaze: Float = 0
    }

    final class Land {
        let width: Int, height: Int
        let unit: Double
        /// Extra columns and rows either side, so the land can drift under the camera.
        let mx: Int, my: Int
        let cols: Int, rows: Int
        /// The near slope rises toward the right (else toward the left).
        let rising: Bool
        /// Per land column (index = land x + mx): the near slope's top row; the far ridge's own top row;
        /// the highest row of the far band (its forest's tips included); and the highest land row of all.
        let near: [Int]
        let farRidge: [Int]
        let farTop: [Int]
        let top: [Int]
        let slope: [Float]
        /// The highest land row anywhere (land y).
        let highest: Int
        /// Per land pixel (index = (land y + my) * cols + land x + mx), the far band's light: how much the
        /// far snow gives back (0 in its trees, −1 for the sky between their tips).
        let farBase: UnsafeMutableBufferPointer<Float>
        /// Per land pixel on the near slope: its share of the light (brighter toward the crest, in
        /// wind-packed patches).
        let nearBase: UnsafeMutableBufferPointer<Float>
        /// Per land row: the drift lines' phase (256 a line; the lines crowd toward the crest as the field
        /// recedes) and how strongly they show at that depth.
        let rowPhase: [Int32]
        let rowDrift: [Float]
        /// Tree shadows on the near snow: 0 lit … 255 in shadow (the scene casts them as the moon moves).
        let shade: UnsafeMutableBufferPointer<UInt8>
        /// Where the cabin stands: land x of its middle, and the row its walls stand on.
        let cabinX: Int, cabinY: Int
        /// The row a visitor's path keeps to (land y), and the band it may wander in.
        let laneY: Double
        /// Scratch per column, refilled each frame.
        private var moonCol: [Float]
        private var warpCol: [Int32]
        private var driftCol: [Float]
        /// The drift line's profile: a thin lit crest with a shadowed lee below it.
        private let driftLUT: [Float]
        private let patchSeed: UInt64

        init(size: PixelSize, unit: Double, rng: inout SplitMix64) {
            width = size.width
            height = size.height
            self.unit = unit
            mx = Int((15 * unit).rounded(.up)) + 3
            my = Int((9 * unit).rounded(.up)) + 2
            cols = width + 2 * mx
            rows = height + 2 * my
            rising = rng.chance(0.5)
            let w = Double(width), h = Double(height)
            let s1 = rng.next(), s2 = rng.next(), s3 = rng.next(), s4 = rng.next()
            patchSeed = rng.next()

            var near = [Int](repeating: 0, count: cols)
            var ridge = [Int](repeating: 0, count: cols)
            var exact = [Double](repeating: 0, count: cols)
            for c in 0..<cols {
                let x = Double(c - mx), t = x / w
                let u = rising ? t : 1 - t
                exact[c] = h * (0.835 - 0.4 * smoothstep(0.1, 1.02, u))
                    + 4.5 * unit * Noise.wander(t * 2.6 + 3, seed: s1) + 1.3 * unit * Noise.wander(t * 13 + 1, seed: s2)
                near[c] = Int(exact[c].rounded())
                ridge[c] = Int((h * (0.655 + 0.022 * Noise.wander(t * 2.1 + 7, seed: s3))
                                + 1.4 * unit * Noise.wander(t * 9 + 4, seed: s4)).rounded())
            }

            // The cabin: on the far slope, on the low side, where the most of the far band shows.
            var best = mx, bestOpen = -1
            for c in 0..<cols {
                let x = Double(c - mx) / w
                let u = rising ? x : 1 - x
                guard u > 0.1, u < 0.3 else { continue }
                let open = near[c] - ridge[c]
                if open > bestOpen { bestOpen = open; best = c }
            }
            let band = max(0, near[best] - ridge[best])
            cabinX = best - mx
            cabinY = ridge[best] + min(Int(Double(band) * 0.42), max(0, band - Int(5 * unit)))

            // The far band: the ridge's snow, and a small dark forest standing on it, its tiers' tops snowy.
            farBase = .allocate(capacity: cols * rows)
            farBase.initialize(repeating: -1)
            var farTop = ridge
            let patch = TileNoise(size: 64, period: 4, seed: patchSeed)
            for c in 0..<cols {
                guard ridge[c] < near[c] else { continue }
                for ly in ridge[c]..<min(near[c], height + my) {
                    let r = ly + my
                    guard r >= 0, r < rows else { continue }
                    let d = ly - ridge[c]
                    let n = Float(patch.sample(Double(c) * 0.5 / unit, Double(ly) * 1.4 / unit))
                    farBase[r * cols + c] = d == 0 ? 0.8 : d == 1 ? 0.22 : 0.085 * (0.6 + 0.8 * n)
                }
            }
            let forestSeed = rng.next()
            var x = -Double(mx)
            while x < w + Double(mx) {
                let t = x / w
                let gate = Noise.smooth(t * 7 + 2, seed: forestSeed)
                let c = Int(x.rounded()) + mx
                let clear = abs(Double(c - mx - cabinX)) > 16 * unit
                if clear, gate > 0.42, c >= 0, c < cols, ridge[c] + 2 < near[c] {
                    let tall = (5 + 8 * rng.unit() * (0.4 + gate)) * unit
                    let footY = Double(ridge[c]) + rng.range(0, 0.35) * Double(near[c] - ridge[c])
                    Land.stampFarPine(into: farBase, cols: cols, rows: rows, my: my, centre: c, foot: footY,
                                      tall: tall, half: max(1.6, tall * rng.range(0.26, 0.34)),
                                      near: near, farTop: &farTop)
                    x += max(2, tall * rng.range(0.3, 0.75))
                } else {
                    x += rng.range(3, 8) * unit
                }
            }

            var slope = [Float](repeating: 0, count: cols)
            var top = [Int](repeating: 0, count: cols)
            for c in 0..<cols {
                let a = max(0, c - 4), b = min(cols - 1, c + 4)
                slope[c] = Float(exact[b] - exact[a]) / Float(b - a)
                top[c] = min(near[c], farTop[c])
            }
            self.near = near
            farRidge = ridge
            self.farTop = farTop
            self.top = top
            self.slope = slope
            highest = top.min() ?? 0

            // The near slope's light: brighter toward the crest, in soft wind-packed patches.
            nearBase = .allocate(capacity: cols * rows)
            nearBase.initialize(repeating: 0)
            for c in 0..<cols {
                for ly in near[c]..<(height + my) {
                    let r = ly + my
                    guard r >= 0, r < rows else { continue }
                    let d = Double(ly - near[c])
                    let fall = 0.5 + 0.5 * exp(-d / (30 * unit))
                    let n = Double(patch.sample(Double(c) * 0.35 / unit + 31, Double(ly) * 0.9 / unit + 17))
                    nearBase[r * cols + c] = Float(fall * (0.78 + 0.44 * n))
                }
            }

            // The drift lines lie across the field, evenly spaced on the ground and so crowding toward the
            // crest on screen; they show only in the nearer half, where they are more than a grain apart.
            let horizon = 0.4 * h
            var rowPhase = [Int32](repeating: 0, count: rows)
            var rowDrift = [Float](repeating: 0, count: rows)
            for r in 0..<rows {
                let below = max(1.0, Double(r - my) - horizon)
                rowPhase[r] = Int32((256 * 6.0 * h / below).rounded()) & 0x3FFF_FFFF
                rowDrift[r] = Float(smoothstep(0.24 * h, 0.46 * h, below))
            }
            self.rowPhase = rowPhase
            self.rowDrift = rowDrift
            laneY = h * 0.905

            shade = .allocate(capacity: cols * rows)
            shade.initialize(repeating: 0)
            moonCol = [Float](repeating: 0, count: cols)
            warpCol = [Int32](repeating: 0, count: cols)
            driftCol = [Float](repeating: 0, count: cols)
            driftLUT = (0..<256).map { i in
                let u = Double(i) / 256
                let crest = exp(-pow((u - 0.5) / 0.035, 2))
                let lee = exp(-pow((u - 0.6) / 0.08, 2))
                return Float(crest - 0.7 * lee)
            }
        }

        deinit {
            farBase.deallocate()
            nearBase.deallocate()
            shade.deallocate()
        }

        /// One small far pine stamped into the far band: dark, its tiers' tops picked out in snow.
        private static func stampFarPine(into base: UnsafeMutableBufferPointer<Float>, cols: Int, rows: Int, my: Int,
                                         centre: Int, foot: Double, tall: Double, half: Double, near: [Int],
                                         farTop: inout [Int]) {
            let tip = Int((foot - tall).rounded())
            let tiers = clamp(Int((tall / 3.2).rounded()), 2, 5)
            let reach = Int(half.rounded(.up))
            for h in 0..<Int(tall.rounded()) {
                let ly = tip + h, r = ly + my
                guard r >= 0, r < rows else { continue }
                let f = (Double(h) * Double(tiers) / tall).truncatingRemainder(dividingBy: 1)
                let hw = half * (Double(h) / tall) * (0.4 + 0.6 * f) + 0.45
                let above = h == 0 ? -1.0 : {
                    let fa = (Double(h - 1) * Double(tiers) / tall).truncatingRemainder(dividingBy: 1)
                    return half * (Double(h - 1) / tall) * (0.4 + 0.6 * fa) + 0.45
                }()
                for o in -reach...reach {
                    let c = centre + o
                    guard c >= 0, c < cols, ly < near[c], Double(abs(o)) <= hw else { continue }
                    // The top of a tier (nothing of the tree just above it) holds snow; the rest is dark.
                    let snowy = Double(abs(o)) > above || h == 0
                    base[r * cols + c] = snowy ? 0.95 : 0
                    farTop[c] = min(farTop[c], ly)
                }
            }
        }

        @inline(__always) func column(_ lx: Int) -> Int { clamp(lx + mx, 0, cols - 1) }
        /// The near slope's top under a land column.
        @inline(__always) func nearTop(_ lx: Int) -> Int { near[column(lx)] }

        /// The ground row a flake that falls `deep` (0…1) into the field lands on, under land column `lx`.
        @inline(__always) func landing(lx: Int, deep: Float, far: Bool) -> Int {
            let c = column(lx)
            if far {
                let r = farRidge[c], n = near[c]
                return r < n ? r + Int(deep * Float(n - r)) : n
            }
            return near[c] + Int(deep * Float(height + my - near[c]))
        }

        // MARK: Drawing

        /// The land pass: every land pixel on the canvas is written, lit or dark. `thresholds` is this
        /// frame's slid grain; `cloud` (when given) dims the moonlight in drifting patches (8-pixel cells,
        /// canvas coordinates, `cloudCols` across); `driftShift` slides the drift lines downwind and
        /// `driftDepth` is how deep they have grown.
        func draw(into canvas: Canvas, shift: (x: Int, y: Int), light: GroundLight,
                  thresholds: UnsafeMutableBufferPointer<Float>, cloud: UnsafeMutableBufferPointer<Float>?, cloudCols: Int,
                  driftShift: Double, driftDepth: Float, driftSeed: UInt64) {
            let w = width
            // Per column: how squarely the slope faces the moon, and the drift lines' wobble and depth.
            for c in 0..<cols {
                let x = Double(c - mx + shift.x)
                if light.moon > 0 {
                    let to = Vec2(light.moonAt.x - x, light.moonAt.y - Double(near[c] + shift.y)).normalized
                    let s = slope[c], n = 1 / (1 + s * s).squareRoot()
                    let facing = max(0, (s * Float(to.x) - Float(to.y)) * n)
                    moonCol[c] = light.moon * (0.6 + 0.4 * facing)
                } else {
                    moonCol[c] = 0
                }
                let lx = Double(c - mx) - driftShift
                warpCol[c] = Int32((90 * Noise.wander(lx / (70 * unit), seed: driftSeed)).rounded())
                    + Int32((30 * Noise.wander(lx / (19 * unit) + 7, seed: driftSeed &+ 1)).rounded())
                // The lines come and go along their length, so the field reads as drifts, not ruled lines.
                let amp = (0.35 + 0.65 * Noise.smooth(lx / (120 * unit) + 3, seed: driftSeed &+ 2))
                    * smoothstep(0.25, 0.6, Noise.smooth(lx / (26 * unit) + 9, seed: driftSeed &+ 3))
                driftCol[c] = light.drift * driftDepth * Float(amp)
            }

            let px = canvas.pixels.baseAddress!
            let thr = thresholds.baseAddress!
            let first = max(0, highest + shift.y)
            guard first < height else { return }
            let rim = light.rim, amb = light.ambient, farK = light.far, haze = light.farHaze
            let gm = Grain.mask
            driftLUT.withUnsafeBufferPointer { lut in
                for y in first..<height {
                    let ly = y - shift.y
                    let r = ly + my
                    let row = y * w
                    let base = r * cols
                    let trow = (ly & gm) << 6
                    let phase = rowPhase[r], dRow = rowDrift[r]
                    let cloudRow = cloud.map { $0.baseAddress! + (y >> 3) * cloudCols }
                    for x in 0..<w {
                        let c = x - shift.x + mx
                        guard ly >= top[c] else { continue }
                        let th = thr[trow | ((x - shift.x) & gm)]
                        let i = base + c
                        let nt = near[c]
                        var l: Float
                        if ly < nt {
                            let b = farBase[i]
                            if b < 0 { continue }
                            l = b * farK + haze
                        } else {
                            var moon = moonCol[c]
                            if moon > 0 {
                                let s = shade[i]
                                if s > 0 { moon *= 1 - Float(s) * (0.92 / 255) }
                                if let cloudRow { moon *= cloudRow[x >> 3] }
                            }
                            l = nearBase[i] * (amb + moon)
                            let d = ly - nt
                            if d < 2 { l += d == 0 ? rim : rim * 0.4 }
                            if dRow > 0 {
                                l += dRow * driftCol[c] * lut[Int((phase + warpCol[c]) & 255)]
                            }
                        }
                        px[row + x] = l > th ? 1 : 0
                    }
                }
            }
        }

        // MARK: Tree shadows

        /// Clears the shadows (when the moon has gone).
        func clearShade() {
            shade.update(repeating: 0)
        }

        /// Lays a shadow of a tree's outline along the ground from its foot, `dir` per unit of the tree's
        /// height (land pixels), `across` the ground's sideways unit at that point (land pixels).
        func castShadow(foot: Vec2, height: Double, dir: Vec2, across: Vec2, halfWidth: (Double) -> Double) {
            let length = dir.length * height
            let steps = max(2, Int(length * 1.6))
            for k in 0...steps {
                let s = Double(k) / Double(steps)
                let p = foot + dir * (height * s)
                let hw = halfWidth(height * s)
                guard hw > 0.2 else { continue }
                let a = p - across * hw, b = p + across * hw
                let n = max(1, Int(max(abs(b.x - a.x), abs(b.y - a.y)) * 1.5))
                for j in 0...n {
                    let q = Vec2.lerp(a, b, Double(j) / Double(n))
                    let c = ifloor(q.x) + mx, r = ifloor(q.y) + my
                    guard c >= 0, c < cols, r >= 0, r < rows else { continue }
                    // Soft at the edge of the cross-section, so its outline is a little ragged.
                    let edge = abs(Double(j) / Double(n) * 2 - 1)
                    let v = UInt8(edge > 0.8 ? 150 : 255)
                    if shade[r * cols + c] < v { shade[r * cols + c] = v }
                }
            }
        }
    }
}
