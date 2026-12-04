import Foundation

// The sand itself. Every pixel carries what the rake left there: a groove PHASE (how far along the comb
// it sits, in pixels), the direction the grooves run across (`nx`, `ny`), and how deep they still are
// (`amp`: 1 fresh, softening toward a floor, 0 for bare sand). Stones live in the same fields (amp < 0,
// with their surface normal where the groove fields would be), so one pass shades everything.
//
// Shading turns that into hard 1-bit pixels itself, against a blue-noise threshold that slowly cycles.
// Each groove is a fine line of light on the ridge's moonward flank with a soft shadow behind it; how
// much it shows depends on how squarely it faces the moon, so as the moon circles the lit arcs of every
// ring travel round. Bare sand is a sparse stipple whose grains keep changing places, and a soft pool of
// brighter light wanders across it all (so nothing bright sits in one place: the burn-in rule). The
// result is cached; every row is re-shaded about once a second, scattered, plus whatever the rake just
// touched. The once-a-second refresh ages the grooves at once but puts the row's shading off until a
// frame is drawn or something else is shaded in the row: at speed a row is refreshed several times
// between frames, and only its last shading could ever be seen.

extension SandGarden {
    /// What a shading pass needs to know about the moment.
    struct Shading {
        /// The light, as a unit vector toward the moon (xy scaled by the cosine of its height).
        var lx: Float = 0.8, ly: Float = 0, lz: Float = 0.6
        /// 1 / the cosine of the moon's height: turns `n · (lx, ly)` into a facing in -1…1.
        var invFlat: Float = 1.25
        /// The xy direction toward the light, unit length (shadows fall the other way).
        var toward = Vec2(1, 0)
        /// Added to every groove phase: the comb creeps, so no crest sits on one row of pixels.
        var drift: Float = 0
        /// The blue-noise threshold's place in its cycle, 0…1.
        var grain: Float = 0
        /// 256 / the groove period, so `phase * scale` indexes the wave tables.
        var scale: Float = 40
        /// How dark a cloud makes it, 0 (clear) … 1.
        var gloom: Float = 0
        /// Where the wandering pool of light is, in its noise tile's coordinates.
        var poolX: Double = 0, poolY: Double = 0
    }

    /// A blue-noise threshold tile (void-and-cluster), built once: evenly spread stipple at every
    /// density, and still evenly spread when the whole tile's thresholds are rotated through time.
    enum BlueNoise {
        static let side = 64
        static let thresholds: [Float] = make()

        static func make() -> [Float] {
            let n = side, m = n - 1, count = n * n, radius = 5
            var kernel = [Float]()
            for dy in -radius...radius {
                for dx in -radius...radius { kernel.append(Float(exp(-Double(dx * dx + dy * dy) / (2 * 1.6 * 1.6)))) }
            }
            var energy = [Float](repeating: 0, count: count)
            var on = [Bool](repeating: false, count: count)
            func splat(_ i: Int, _ sign: Float) {
                let x = i & m, y = i >> 6
                var k = 0
                for dy in -radius...radius {
                    let row = ((y + dy) & m) << 6
                    for dx in -radius...radius {
                        energy[row | ((x + dx) & m)] += sign * kernel[k]
                        k += 1
                    }
                }
            }
            /// The lit point crowded hardest (`lit`), or the dark point with the most room.
            func extreme(lit: Bool) -> Int {
                var best = -1
                var bestE: Float = lit ? -.infinity : .infinity
                for i in 0..<count where on[i] == lit {
                    if lit ? energy[i] > bestE : energy[i] < bestE { bestE = energy[i]; best = i }
                }
                return best
            }
            var rng = SplitMix64(seed: 0x5A4E_D6A2)
            let initial = count / 10
            var placed = 0
            while placed < initial {
                let i = Int(rng.next() % UInt64(count))
                if !on[i] { on[i] = true; splat(i, 1); placed += 1 }
            }
            for _ in 0..<count { // relax the first scatter until its tightest cluster is its biggest void
                let c = extreme(lit: true)
                on[c] = false; splat(c, -1)
                let v = extreme(lit: false)
                on[v] = true; splat(v, 1)
                if v == c { break }
            }
            var rank = [Int](repeating: 0, count: count)
            let keptOn = on, keptEnergy = energy
            for r in stride(from: initial - 1, through: 0, by: -1) {
                let c = extreme(lit: true)
                on[c] = false; splat(c, -1); rank[c] = r
            }
            on = keptOn; energy = keptEnergy
            for r in initial..<count {
                let v = extreme(lit: false)
                on[v] = true; splat(v, 1); rank[v] = r
            }
            return rank.map { (Float($0) + 0.5) / Float(count) }
        }
    }

    final class Sand {
        /// Bare sand's stipple density.
        static let base: Float = 0.055
        /// Grooves soften toward this and no further (the board takes them the rest of the way).
        static let floor: Float = 0.28
        /// How deep the board leaves the sand: just its faint drag streaks.
        static let smoothed: Float = 0.085
        /// How a groove line shows when the moon looks straight along it (0) … straight across it (1).
        static let glance: Float = 0.24
        /// The pool's noise tile units per scene pixel: one bright patch is a few hundred pixels across.
        static let poolScale = 0.085

        let width: Int
        let height: Int
        /// The comb's pitch in pixels, and the line and shadow profiles across one pitch.
        let period: Double
        let phase: UnsafeMutablePointer<Float>
        let amp: UnsafeMutablePointer<Float>
        let nx: UnsafeMutablePointer<Float>
        let ny: UnsafeMutablePointer<Float>
        /// The cached picture: exact 0 or 1 per pixel — once every row owed a shading is settled.
        let shade: UnsafeMutablePointer<Float>
        /// Per row: whether the slow refresh still owes it its shading (`settle` works it out), and the
        /// moment it was asked for — the light and the time.
        private let owed: UnsafeMutablePointer<Bool>
        private let owedShading: UnsafeMutablePointer<Shading>
        private let owedTime: UnsafeMutablePointer<Double>
        /// Per pixel of an owed row, as that refresh found it: the grooves' depth before it aged them, and
        /// whether a stone's shadow fell there.
        private let owedAmp: UnsafeMutablePointer<Float>
        private let owedShadow: UnsafeMutablePointer<Bool>
        /// One row of scratch: how much light the stones leave each pixel.
        private let shadow: UnsafeMutablePointer<Float>
        /// Across one groove (256 steps): how far (in pixels) the line of light on the flank facing +n
        /// (`linePos`) or −n (`lineNeg`) is, and the shadow behind the ridge on the other side.
        private let linePos: UnsafeMutablePointer<Float>
        private let lineNeg: UnsafeMutablePointer<Float>
        private let shadePos: UnsafeMutablePointer<Float>
        private let shadeNeg: UnsafeMutablePointer<Float>
        private let blue: UnsafeMutablePointer<Float>
        /// Each 64 × 64 tile starts its threshold cycle somewhere else, so grains never flip in a grid.
        private let tile: UnsafeMutablePointer<Float>
        private let tilesX: Int
        private let tileCount: Int
        private let clouds: TileNoise
        private let pool: TileNoise

        init(size: PixelSize, period: Double, seed: UInt64) {
            width = size.width
            height = size.height
            self.period = period
            let n = size.count
            func floats(_ count: Int, _ v: Float = 0) -> UnsafeMutablePointer<Float> {
                let p = UnsafeMutablePointer<Float>.allocate(capacity: count)
                p.initialize(repeating: v, count: count)
                return p
            }
            phase = floats(n); amp = floats(n); nx = floats(n); ny = floats(n); shade = floats(n)
            owedAmp = floats(n)
            owedShadow = .allocate(capacity: n); owedShadow.initialize(repeating: false, count: n)
            owed = .allocate(capacity: height); owed.initialize(repeating: false, count: height)
            owedShading = .allocate(capacity: height); owedShading.initialize(repeating: Shading(), count: height)
            owedTime = .allocate(capacity: height); owedTime.initialize(repeating: 0, count: height)
            shadow = floats(width, 1)
            linePos = floats(256); lineNeg = floats(256); shadePos = floats(256); shadeNeg = floats(256)
            /// The distance from `d` to `c` around one pitch.
            func around(_ d: Double, _ c: Double) -> Double {
                var e = (d - c).truncatingRemainder(dividingBy: period)
                if e < 0 { e += period }
                return min(e, period - e)
            }
            let lineAt = 0.3, shadeAt = 1.9, shadeHalf = 1.7
            for i in 0..<256 {
                let d = Double(i) / 256 * period
                linePos[i] = Float(around(d, lineAt))
                lineNeg[i] = Float(around(d, -lineAt))
                let sp = max(0, 1 - around(d, -shadeAt) / shadeHalf), sn = max(0, 1 - around(d, shadeAt) / shadeHalf)
                shadePos[i] = Float(sp * sp * (3 - 2 * sp)); shadeNeg[i] = Float(sn * sn * (3 - 2 * sn))
            }
            blue = floats(BlueNoise.side * BlueNoise.side)
            for (i, t) in BlueNoise.thresholds.enumerated() { blue[i] = t }
            tilesX = (width + 63) / 64
            tileCount = tilesX * ((height + 63) / 64)
            tile = floats(tileCount)
            for i in 0..<tileCount { tile[i] = Float(Noise.hash(i, 77, seed)) }
            clouds = TileNoise(size: 64, period: 3, seed: seed &+ 5)
            pool = TileNoise(size: 64, period: 2, seed: seed &+ 11)
        }

        deinit {
            for p in [phase, amp, nx, ny, shade, owedAmp, shadow, linePos, lineNeg, shadePos, shadeNeg, blue, tile] { p.deallocate() }
            owedShadow.deallocate(); owed.deallocate(); owedShading.deallocate(); owedTime.deallocate()
        }

        /// How strongly the wandering pool of light falls here, about 0.62 … 1.
        @inline(__always)
        func light(_ x: Int, _ y: Int, _ s: Shading) -> Float {
            let p = pool.sample(Double(x) * Sand.poolScale + s.poolX, Double(y) * Sand.poolScale + s.poolY)
            let t = min(1, max(0, (p - 0.3) * 2.5))
            return 0.62 + 0.38 * t * t * (3 - 2 * t)
        }

        /// The threshold a pixel is lit against right now, in [0, 1).
        @inline(__always)
        func threshold(_ x: Int, _ y: Int, _ grain: Float) -> Float {
            let t = blue[((y & 63) << 6) | (x & 63)] + tile[(y >> 6) * tilesX + (x >> 6)] + grain
            return t - Float(Int(t))
        }

        /// The tile's own, uncycled threshold: for fades that should thin evenly.
        @inline(__always)
        func still(_ x: Int, _ y: Int) -> Float { blue[((y & 63) << 6) | (x & 63)] }

        /// How much a passing cloud dims this spot, 1 (clear) … about 0.4: thin cloud, drifting a couple
        /// of pixels a second, so the once-a-second refresh keeps its edge whole.
        @inline(__always)
        func cloud(_ x: Int, _ y: Int, _ s: Shading, _ time: Double) -> Float {
            guard s.gloom > 0 else { return 1 }
            let c = clouds.sample(Double(x) * 0.07 - time * 0.16, Double(y) * 0.07 + time * 0.05)
            let t = min(1, max(0, (c - 0.64 + 0.24 * s.gloom) * 4.5))
            return 1 - 0.62 * t * t * (3 - 2 * t)
        }

        /// Shade pixels `x0...x1` of row `y` into the cache now. A shading the slow refresh still owes the
        /// row is worked out first, so the rest of the row shows what it would have.
        func shadeRow(_ y: Int, _ x0: Int, _ x1: Int, _ s: Shading, _ stones: [Stone], time: Double) {
            guard y >= 0, y < height, x0 <= x1 else { return }
            settle(y)
            let x0 = max(0, x0), x1 = min(width - 1, x1)
            castShadows(y, x0, x1, s, stones)
            paint(y, x0, x1, s, time: time, amp: amp + y * width)
        }

        /// The slow refresh of row `y`: its grooves age a step now (`soften`; every pixel ages at one
        /// rate), and its shading — the whole row, in this light, from the depths before this step — is
        /// owed until a frame or another shading reads the row (`settle`). Refreshed again first, the row
        /// is never worked out for the earlier refresh: nothing could have shown it. Every write to a
        /// row's fields is followed by a shading of the pixels written (`shadeRect`), which settles the
        /// row first, so an owed shading is worked out from the fields it was asked for.
        func refresh(_ y: Int, _ s: Shading, _ stones: [Stone], time: Double, soften: Float) {
            guard y >= 0, y < height else { return }
            let row = y * width
            castShadows(y, 0, width - 1, s, stones)
            for x in 0..<width { owedShadow[row + x] = shadow[x] != 1 }
            (owedAmp + row).update(from: amp + row, count: width)
            let by = (y & 63) << 6
            let floor = Sand.floor
            for x in 0..<width {
                let i = row + x
                let a = amp[i]
                if a >= 0, soften > 0, a > floor { amp[i] = a - (a - floor) * soften * (0.5 + blue[by | (x & 63)]) }
            }
            owed[y] = true
            owedShading[y] = s
            owedTime[y] = time
        }

        /// Works out the shading row `y` is owed, if any.
        func settle(_ y: Int) {
            guard owed[y] else { return }
            owed[y] = false
            let row = y * width
            for x in 0..<width { shadow[x] = owedShadow[row + x] ? 0.1 : 1 }
            paint(y, 0, width - 1, owedShading[y], time: owedTime[y], amp: owedAmp + row)
        }

        /// Works out every shading owed: the cache is then the picture.
        func settleAll() {
            for y in 0..<height where owed[y] { settle(y) }
        }

        /// The stones' light on pixels `x0...x1` of row `y`, into the scratch row `shadow`: 1, or 0.1
        /// where a shadow falls.
        private func castShadows(_ y: Int, _ x0: Int, _ x1: Int, _ s: Shading, _ stones: [Stone]) {
            for x in x0...x1 { shadow[x] = 1 }
            // The stones' shadows: the silhouette slid away from the light, and its narrower crown slid
            // twice as far.
            for st in stones where st.state == .resting {
                let sp = st.sprite
                let reach = sp.half + Int(st.shadowLength) + 2
                let cx = ifloor(st.center.x), cy = ifloor(st.center.y)
                guard abs(y - cy) <= reach else { continue }
                let ax = Int((s.toward.x * st.shadowLength * 0.5).rounded()), ay = Int((s.toward.y * st.shadowLength * 0.5).rounded())
                let bx = Int((s.toward.x * st.shadowLength).rounded()), by = Int((s.toward.y * st.shadowLength).rounded())
                let xa = max(x0, cx - reach), xb = min(x1, cx + reach)
                guard xa <= xb else { continue }
                for x in xa...xb where sp.covers(x + ax - cx, y + ay - cy) >= 1 || sp.covers(x + bx - cx, y + by - cy) == 2 {
                    shadow[x] = 0.1
                }
            }
        }

        /// Shades pixels `x0...x1` of row `y` from the depths `amp` (the row's own, or as they were when
        /// an owed refresh was asked for) under the stones' light in `shadow`.
        private func paint(_ y: Int, _ x0: Int, _ x1: Int, _ s: Shading, time: Double,
                           amp ampRow: UnsafeMutablePointer<Float>) {
            let row = y * width
            let by = (y & 63) << 6
            let tileRow = (y >> 6) * tilesX
            let base = Sand.base, glance = Sand.glance
            let cloudy = s.gloom > 0
            for x in x0...x1 {
                let i = row + x
                let a = ampRow[x]
                let b = blue[by | (x & 63)]
                var v: Float
                if a >= 0 {
                    let idx = Int((phase[i] + s.drift) * s.scale) & 255
                    let f = (nx[i] * s.lx + ny[i] * s.ly) * s.invFlat
                    let af = min(1, abs(f))
                    // A fine line of light on the moonward flank, and behind the ridge its soft shadow,
                    // which swallows the grains there.
                    // A digital line: half a pixel wide along an axis, half a diagonal across one, so
                    // every slope lights about one pixel a step; feathered so a drifting line glides.
                    let reach = 0.5 * (abs(nx[i]) + abs(ny[i])) + 0.14 - (f >= 0 ? linePos[idx] : lineNeg[idx])
                    let line = min(1, max(0, reach * 3.6))
                    let dark = f >= 0 ? shadePos[idx] : shadeNeg[idx]
                    v = base * (1 - dark * min(1, a * (0.35 + 0.9 * af)))
                        + line * min(1, a * (glance + (1 - glance) * af) * 1.12)
                    v *= shadow[x]
                } else {
                    // A stone: its baked normal (times albedo), lit where it turns toward the moon, and
                    // on its far side only a little sky.
                    v = Sprite.lit(nx[i], ny[i], phase[i], -a - 1, s)
                }
                v *= light(x, y, s)
                if cloudy { v *= cloud(x, y, s, time) }
                var t = b + tile[tileRow + (x >> 6)] + s.grain
                t -= Float(Int(t))
                shade[i] = v > t ? 1 : 0
            }
        }
    }
}
