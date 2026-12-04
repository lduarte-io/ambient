import Foundation

// The water and the beach, seen from above at a slant: deep water at the top, the turquoise shallows over
// a sandbar and rippled sand, the swash zone, and wet and dry sand at the bottom.
//
// The picture starts from geography: a bed whose depth below the tide's water level picks each pixel's
// band of the water's ramp (deeper is darker, the shallows show the sand's ripples through them), with a
// gentle swell and a little chop moving over the deep water, caustic light in the shallows, and the sand's
// wetness picking its band (glassy, wet, damp, dry).
//
// Over that run the WAVES, each its own object in SETS of bigger and smaller ones. A wave is a front per
// column: it rolls in at the depth's speed (slower in the shallows), steepens and breaks where the water
// is shallow enough for its height (a bigger wave breaks further out, on the bar), runs in as a white bore,
// and at the waterline becomes a SHEET of swash thrown up the beach — scalloped along its edge, each wave
// to its own height — that slows, stops and slides back. A newer sheet runs over an older one's backwash.
// Foam is a field the fronts write into and that fades: solid at a fresh front, lacy behind it, a line of
// bubbles at a sheet's furthest reach. Where water has been the sand is wet and glassy, and dries back to
// pale over a minute or so. The tide lifts the water level in and out over a long cycle.

final class ShoreWave {
    static let swell: UInt8 = 0, bore: UInt8 = 1, up: UInt8 = 2, back: UInt8 = 3, gone: UInt8 = 4

    let width: Int
    var live = false
    var serial = 0
    /// Its size: 0.2 a ripple … 1 a big set wave … 1.5 the odd one that runs right up the beach.
    var height = 0.5
    var age = 0.0
    /// Per column: the front (rows), its speed (rows a second, + toward the beach), the local height, the
    /// planned run-up (rows past the waterline), the seconds in the current phase, and the phase.
    let s: UnsafeMutablePointer<Float>
    let v: UnsafeMutablePointer<Float>
    let hx: UnsafeMutablePointer<Float>
    let reach: UnsafeMutablePointer<Float>
    let since: UnsafeMutablePointer<Float>
    /// How early this column breaks (a factor on the breaking depth): it runs along the crest from one end
    /// to the other, so the wave peels.
    let brk: UnsafeMutablePointer<Float>
    let phase: UnsafeMutablePointer<UInt8>

    init(width: Int) {
        self.width = width
        func floats() -> UnsafeMutablePointer<Float> {
            let p = UnsafeMutablePointer<Float>.allocate(capacity: width)
            p.initialize(repeating: 0, count: width)
            return p
        }
        s = floats(); v = floats(); hx = floats(); reach = floats(); since = floats(); brk = floats()
        phase = .allocate(capacity: width)
        phase.initialize(repeating: ShoreWave.gone, count: width)
    }

    deinit {
        for p in [s, v, hx, reach, since, brk] { p.deallocate() }
        phase.deallocate()
    }
}

final class ShoreSea {
    let W: Int
    let H: Int
    let unit: Double
    /// The waterline's row per column at mid tide.
    let shoreBase: [Double]
    let meanShore: Double
    let tideAmplitude: Double

    // Per column, this moment.
    let shoreY: UnsafeMutablePointer<Float>
    let shoreF: UnsafeMutablePointer<Int32>
    /// The furthest the water reaches up the beach now (the waterline, or a sheet's edge past it).
    let edge: UnsafeMutablePointer<Float>
    /// How fast that edge is moving (rows a second, + up the beach).
    let edgeVel: UnsafeMutablePointer<Float>
    /// The newest sheet's front (the thick water reaches here; past it, an older sheet's thin film).
    let front1: UnsafeMutablePointer<Float>
    /// 0 while the newest sheet is running up … 1 as it drains away (eased along the beach; `thinRaw` is
    /// each column's own).
    let thin: UnsafeMutablePointer<Float>
    let thinRaw: UnsafeMutablePointer<Float>
    /// `measureEdges`' scratch: each column's furthest water while the waves are walked, and the rows
    /// the water covers in it now (`wetFrom` past `wetTo` where it covers none).
    private let reachNow: UnsafeMutablePointer<Float>
    private let wetFrom: UnsafeMutablePointer<UInt16>
    private let wetTo: UnsafeMutablePointer<UInt16>

    // Per pixel.
    /// The bed's relief (the bar, the ripples), in 1/16 rows of depth.
    let bed: UnsafeMutablePointer<Int16>
    /// The sand's grain: the low five bits nudge how wet it reads (so it dries in patches), bit 7 marks a
    /// dark grain or a wind ripple's shadow on dry sand.
    let grain: UnsafeMutablePointer<UInt8>
    /// Foam, 0 none … 255 fresh and solid; it fades.
    let foam: UnsafeMutablePointer<UInt8>
    /// Wetness, 0 dry … 255 just uncovered; it dries.
    let wet: UnsafeMutablePointer<UInt8>

    // Per row.
    /// How much chop the row's water carries (none in the shallows), in 1/256.
    let rowAmp: UnsafeMutablePointer<Int32>
    /// The least and greatest of the bed's relief along each row (so a row that is all deep water, or all
    /// sand, is painted by a shorter loop).
    let rowBedMin: UnsafeMutablePointer<Int32>
    let rowBedMax: UnsafeMutablePointer<Int32>
    let rowFoamAt: UnsafeMutablePointer<Double>

    // Tables and textures.
    let lut1: UnsafeMutablePointer<UInt8>
    let lut1Max: Int32
    let lut2: UnsafeMutablePointer<UInt8>
    let sandLUT: UnsafeMutablePointer<UInt8>
    let chop: UnsafeMutablePointer<Int32>
    let lace: UnsafeMutablePointer<UInt8>
    /// The foam field's texture: rafts and patches (see init).
    let froth: UnsafeMutablePointer<UInt8>
    let caustA: UnsafeMutablePointer<UInt8>
    let caustB: UnsafeMutablePointer<UInt8>

    // The swell's numbers.
    let c0: Float
    let d0: Float
    let aUp: Float
    let aDown: Float

    // State.
    var time = 0.0
    var tidePhase: Double
    let tidePeriod: Double
    /// Rows the waterline stands above (−) or below (+) mid tide.
    var tide = 0.0
    /// The waterline's highest row now (the least `shoreY`).
    private(set) var shoreMin: Float = 0
    /// Tests may hold the tide.
    var forcedTide: Double?
    let pool: [ShoreWave]
    /// A new wave's crest line, reused.
    private var spawnOffs: [Double]
    /// Live waves, oldest first.
    var order: [ShoreWave] = []
    var serial = 0
    var nextWave: Double
    /// The set now rolling in: how many waves it has, how many are still to come, how big its biggest;
    /// and the small ones of the lull before the next.
    private(set) var setCount = 0
    private(set) var setLeft = 0
    private var setPeak = 1.0
    private var lullLeft = 1
    private(set) var sets = 0
    let setSeed: UInt64
    let bendSeed: UInt64
    let angleSeed: UInt64
    private var foamCarry = 0.0
    private var wetCarry = 0.0
    private var glassCarry = 0.0
    /// The lowest row the water has covered in the last second and a half (nothing below it is still
    /// glassy): the largest of a ring of twentieths of a second.
    private var glassTo = 0
    private var glassRing = [Int](repeating: 0, count: 32)
    private var glassSlot = [Int](repeating: -1, count: 32)
    /// Units of wetness a second the sand loses (the sun sets it).
    var dryRate = 3.0
    var frameCount = 0

    // What the waves did this step, for the scene (deposits, logs).
    struct Peak { var x: Int; var y: Float; var height: Float }
    private(set) var peaks: [Peak] = []
    /// The run-ups at the middle column, most recent last (rows past the waterline), for the tests.
    private(set) var runups: [Float] = []
    private(set) var breaks = 0

    // Spray thrown where a wave breaks.
    struct Drop { var x: Float; var y: Float; var vx: Float; var vy: Float; var age: Float; var life: Float }
    private(set) var drops: [Drop] = []
    static let dropCapacity = 160

    /// Caustic light in the shallows, 0 … 1 (the sun).
    var caustic: Float = 1

    init(width: Int, height: Int, seed: UInt64) {
        W = max(8, width)
        H = max(8, height)
        unit = Double(H) / 373
        var rng = SplitMix64(seed: seed)
        let u = unit
        let Hd = Double(H)

        // The beach's line: a broad curve, a gentle wander, and small cusps the swash has dug.
        let curve = rng.range(-1, 1)
        let lineSeed = rng.next()
        let cuspW = rng.range(48, 70) * u
        let cuspPhase = rng.unit()
        var base = [Double](repeating: 0, count: W)
        for x in 0..<W {
            let fx = Double(x) / Double(W) - 0.5
            let wander = (Self.along(Double(x) / (150 * u), seed: lineSeed) - 0.5) * 2
            let f = (Double(x) / cuspW + cuspPhase)
            let cusp = abs((f - f.rounded(.down)) * 2 - 1)
            base[x] = Hd * 0.585 + curve * fx * fx * Hd * 0.12 + wander * 0.028 * Hd + cusp * 2.2 * u
        }
        shoreBase = base
        meanShore = base.reduce(0, +) / Double(W)
        tideAmplitude = 0.055 * Hd

        func floats(_ n: Int) -> UnsafeMutablePointer<Float> {
            let p = UnsafeMutablePointer<Float>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        func ints(_ n: Int) -> UnsafeMutablePointer<Int32> {
            let p = UnsafeMutablePointer<Int32>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        func bytes(_ n: Int) -> UnsafeMutablePointer<UInt8> {
            let p = UnsafeMutablePointer<UInt8>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        shoreY = floats(W); shoreF = ints(W); edge = floats(W); edgeVel = floats(W); front1 = floats(W)
        thin = floats(W); thinRaw = floats(W); reachNow = floats(W)
        wetFrom = .allocate(capacity: W); wetFrom.initialize(repeating: 0, count: W)
        wetTo = .allocate(capacity: W); wetTo.initialize(repeating: 0, count: W)
        let n = W * H
        bed = .allocate(capacity: n)
        bed.initialize(repeating: 0, count: n)
        grain = bytes(n); foam = bytes(n); wet = bytes(n)
        rowAmp = ints(H); rowBedMin = ints(H); rowBedMax = ints(H)
        rowFoamAt = .allocate(capacity: H)
        rowFoamAt.initialize(repeating: -1e9, count: H)

        c0 = Float(14 * u)
        d0 = Float(0.22 * Hd)
        aUp = Float(13 * u)
        aDown = Float(5.5 * u)

        // The bed: a sandbar offshore (shallower, lighter, where the big waves break), and ripples in the
        // sand under the shallows (they show through the clear water).
        let barSeed = rng.next(), ripSeed = rng.next()
        let lowest = base.min() ?? Hd * 0.5
        // The bar is cut by a gap (where the water the waves bring in finds its way out), and a darker
        // channel lies between the bar and the beach, running out through the gap; further out the bed
        // rolls, so the water's colours meet along wandering lines, never straight across.
        let gapX = rng.range(0.2, 0.8) * Double(W)
        let gapW = rng.range(38, 60) * u
        let roll = TileNoise(size: 128, period: 3, seed: rng.next())
        for x in 0..<W {
            let nb = Self.along(Double(x) / (130 * u) + 3, seed: barSeed)
            let barRow = base[x] - (0.125 + 0.04 * nb) * Hd
            let gx = (Double(x) - gapX) / gapW
            let gap = exp(-gx * gx)
            let barH = (0.03 + 0.026 * Self.along(Double(x) / (90 * u) + 11, seed: barSeed &+ 1)) * Hd * (1 - 0.95 * gap)
            let barW = 0.034 * Hd
            let chanRow = base[x] - (0.055 + 0.02 * nb) * Hd
            let chanW = 0.022 * Hd
            let wob = 2.6 * u * sin(Double(x) / (19 * u) + 6 * Noise.smooth(Double(x) / (60 * u), seed: ripSeed))
            for y in 0..<H {
                let dy = (Double(y) - barRow) / barW
                var relief = barH * exp(-dy * dy)
                let cy = (Double(y) - chanRow) / chanW
                relief -= 0.02 * Hd * exp(-cy * cy) * (1 - gap)
                // The gap's channel, running out to sea and fading.
                let out = barRow - Double(y)
                if out > -barW * 2 { relief -= 0.03 * Hd * gap * exp(-max(0, out) / (0.16 * Hd)) }
                let far = smoothstep(0.05 * Hd, 0.3 * Hd, base[x] - Double(y))
                relief += (Double(roll.sample(Double(x) / (2.2 * u), Double(y) / (1.3 * u))) - 0.5) * 0.11 * Hd * far
                let fade = smoothstep(lowest - tideAmplitude - 2 * u, lowest - tideAmplitude - 14 * u, Double(y))
                relief += 1.5 * u * sin(2 * .pi * (Double(y) + wob) / (6.5 * u)) * fade
                bed[y * W + x] = Int16(clamp(-relief * 16, -30000, 30000))
            }
        }

        for y in 0..<H {
            var lo = Int32.max, hi = Int32.min
            for x in 0..<W {
                let v = Int32(bed[y * W + x])
                if v < lo { lo = v }
                if v > hi { hi = v }
            }
            rowBedMin[y] = lo
            rowBedMax[y] = hi
        }

        // The sand's grain: patches that dry a little sooner or later, dark grains, and wind ripples on the
        // upper beach.
        let grainNoise = TileNoise(size: 64, period: 6, seed: rng.next())
        var grng = SplitMix64(seed: rng.next())
        let windSeed = rng.next()
        for y in 0..<H {
            for x in 0..<W {
                // Patches stretched along the beach, as the swash lays them.
                let patch = Double(grainNoise.sample(Double(x) / (7 * u), Double(y) / (1.8 * u))) - 0.5
                var off = Int((patch * 2.4 * 4.5).rounded()) + Int(grng.next() % 7) - 3
                off = clamp(off + 16, 0, 31)
                var g = UInt8(off)
                // Dark grains, thicker in patches.
                let mottle = Double(grainNoise.sample(Double(x) / (5 * u) + 31, Double(y) / (4 * u) + 17))
                if grng.chance(0.02 + 0.09 * smoothstep(0.55, 0.85, mottle)) { g |= 0x80 }
                // Wind ripples: short wavy dashes in patches across the dry sand, well up the beach.
                let up = (Double(y) - (meanShore + 0.11 * Hd)) / (0.14 * Hd)
                if up > 0 {
                    let phase = (Double(y) + 3 * u * sin(Double(x) / (23 * u) + 4 * Noise.smooth(Double(x) / (70 * u), seed: windSeed))) / (7 * u)
                    let f = phase - phase.rounded(.down)
                    let patchy = Noise.smooth(Double(x) / (60 * u), Double(y) / (30 * u), seed: windSeed &+ 1)
                    if f < 0.13, patchy > 0.55 - 0.1 * min(1, up),
                       Noise.hash(x / max(1, Int(4 * u)), Int(phase.rounded(.down)), windSeed) < 0.6 { g |= 0x80 }
                }
                grain[y * W + x] = g
            }
        }

        // Depth → the water's ramp: bands (rows deep, at the design size) shallowest first; past the last
        // the far water darkens into `deep`.
        let edges: [Double] = [0, 5, 14, 28, 46, 70, 100, 140].map { $0 * u }
        let maxD = Int(Hd * 1.5) * 16
        lut1 = bytes(maxD + 1)
        lut1Max = Int32(maxD)
        for i in 0...maxD {
            let d = Double(i) / 16
            var level: Double
            if let k = (0..<(edges.count - 1)).first(where: { d < edges[$0 + 1] }) {
                level = 8 - Double(k) - (d - edges[k]) / (edges[k + 1] - edges[k])
            } else {
                level = max(0.3, 1 - (d - edges[edges.count - 1]) / (120 * u))
            }
            lut1[i] = UInt8(clamp(Int((min(level, 7.5) * 16).rounded()), 0, 127))
        }
        // Level coordinate × the dither cell → ink, with a narrow dithered seam between bands.
        lut2 = bytes(160 * 16)
        for c in 0..<160 {
            let L = Double(c) / 16
            for b in 0..<16 {
                let k = Self.seamLevel(L, threshold: Double(Dither.bayer4[b]), seam: 0.38)
                lut2[c * 16 + b] = ShoreInk.level(k)
            }
        }
        // Wetness (+ grain) → sand: dry, damp, wet, sheen fading, sheen.
        // Wetness × grain × the dither cell → sand. Just uncovered it is glassy for a moment, then dark
        // and wet for half a minute, then damp, then dry. The grain barely moves the glassy moment (it is
        // short) and moves the drying a lot (so the sand dries in patches); each seam is a few units of
        // wetness wide, so the bands meet in a narrow dither.
        sandLUT = bytes(256 * 32 * 16)
        for w in 0..<256 {
            for g in 0..<32 {
                for b in 0..<16 {
                    // The glassy moment is short (wetness over 238 runs down fast, see `decay`): the sky
                    // in the sand for half a second, dimmer for another, each seam a dither.
                    let glassy = w > 236
                    let s = Double(w) + Double(g - 16) * (glassy ? 0.25 : 1)
                        + (Double(Dither.bayer4[b]) - 0.5) * (glassy ? 7 : 18)
                    let ink: UInt8 = s >= 248 ? ShoreInk.sheen : s >= 239 ? ShoreInk.sheenDim
                        : s >= 196 ? ShoreInk.wet : s >= 96 ? ShoreInk.damp : ShoreInk.dry
                    sandLUT[((w << 5) | g) << 4 | b] = ink
                }
            }
        }
        // The chop: small dashes, stretched along the crests.
        let chopTile = TileNoise(size: 128, period: 13, seed: rng.next())
        chop = ints(128 * 128)
        for y in 0..<128 {
            for x in 0..<128 {
                let v = Double(chopTile.sample(Double(x), Double(y) * 2.5))
                chop[y * 128 + x] = v > 0.76 ? 11 : v < 0.2 ? -6 : 0
            }
        }
        // The foam's lace: fine bubbles, larger cells and blots together, so it thins into an irregular
        // web with holes of every size rather than a net.
        let fine = Self.cells(size: 128, cell: 5, seed: rng.next(), edges: false)
        let coarse = Self.cells(size: 128, cell: 14, seed: rng.next(), edges: false)
        let blot = TileNoise(size: 128, period: 8, seed: rng.next())
        lace = bytes(128 * 128)
        for y in 0..<128 {
            for x in 0..<128 {
                let b = Double(blot.sample(Double(x), Double(y)))
                let v = 0.24 * Double(fine[y * 128 + x]) + 0.34 * Double(coarse[y * 128 + x]) + 0.42 * clamp((b - 0.25) / 0.5, 0, 1) * 255
                lace[y * 128 + x] = UInt8(clamp(Int(v.rounded()), 0, 255))
            }
        }
        // The white water's froth as it fades: mostly blots of two sizes — so it breaks into rafts and
        // patches that shrink and part — with fine bubbles roughening their edges and only a trace of
        // the cells' net (alone, the net read as chicken wire).
        let blotBig = TileNoise(size: 128, period: 5, seed: rng.next())
        froth = bytes(128 * 128)
        for y in 0..<128 {
            for x in 0..<128 {
                let b = 0.62 * Double(blot.sample(Double(x), Double(y))) + 0.38 * Double(blotBig.sample(Double(x), Double(y)))
                let raft = clamp((b - 0.3) / 0.42, 0, 1) * 255
                let v = 0.62 * raft + 0.26 * Double(fine[y * 128 + x]) + 0.12 * Double(coarse[y * 128 + x])
                froth[y * 128 + x] = UInt8(clamp(Int(v.rounded()), 0, 255))
            }
        }
        fine.deallocate()
        coarse.deallocate()
        caustA = Self.cells(size: 128, cell: 13, seed: rng.next(), edges: true)
        caustB = Self.cells(size: 128, cell: 17, seed: rng.next(), edges: true)
        // The chop dies away over the shallows.
        for y in 0..<H {
            let D = max(0, meanShore - Double(y))
            rowAmp[y] = Int32((256 * smoothstep(0.03 * Hd, 0.15 * Hd, D)).rounded())
        }

        let width = W
        pool = (0..<12).map { _ in ShoreWave(width: width) }
        spawnOffs = [Double](repeating: 0, count: width)
        tidePeriod = rng.range(1380, 1740)
        tidePhase = rng.unit()
        nextWave = 0.5
        setSeed = rng.next()
        bendSeed = rng.next()
        angleSeed = rng.next()
        drops.reserveCapacity(Self.dropCapacity)
        peaks.reserveCapacity(64)
        runups.reserveCapacity(64)

        // The beach as it would be after a while: wet near the water, drying up the slope.
        updateTide()
        var wr = SplitMix64(seed: rng.next())
        for x in 0..<W {
            let shore = Double(shoreY[x])
            let reach = (0.1 + 0.08 * Self.along(Double(x) / (60 * u), seed: lineSeed &+ 9)) * Hd
            for y in max(0, Int(shore) - 2)..<H {
                let t = (Double(y) - shore) / reach
                wet[y * W + x] = UInt8(clamp(Int((230 * (1 - t) + wr.range(-6, 6)).rounded()), 0, 230))
            }
            edge[x] = shoreY[x]
            front1[x] = shoreY[x]
        }
    }

    deinit {
        for p in [shoreY, edge, edgeVel, front1, thin, thinRaw, reachNow] { p.deallocate() }
        wetFrom.deallocate(); wetTo.deallocate()
        for p in [shoreF, rowAmp, chop, rowBedMin, rowBedMax] { p.deallocate() }
        for p in [grain, foam, wet, lut1, lut2, sandLUT, lace, froth, caustA, caustB] { p.deallocate() }
        bed.deallocate()
        rowFoamAt.deallocate()
    }

    /// A banded level with a dithered seam at each boundary: the level `L` lies in, except within
    /// `seam` of a boundary, where the dither cell's threshold decides.
    static func seamLevel(_ L: Double, threshold: Double, seam: Double) -> Int {
        let n = Int(L.rounded())
        let t = (L - Double(n)) / seam + 0.5
        return t > threshold ? n : n - 1
    }

    /// The slant: far water (the top) is foreshortened, so waves there are thinner and slower on screen.
    @inline(__always) func rowScale(_ y: Float) -> Float {
        0.55 + 0.45 * min(1, max(0, y / (0.5 * Float(H))))
    }

    /// A tileable cellular texture: with `edges` false, small along the cells' borders and large in their
    /// middles (foam thins to lace along the borders last); with `edges` true, bright thin lines on the
    /// borders (the caustic web).
    static func cells(size: Int, cell: Int, seed: UInt64, edges: Bool) -> UnsafeMutablePointer<UInt8> {
        let n = size / cell
        var rng = SplitMix64(seed: seed)
        var px = [Double](repeating: 0, count: n * n), py = px
        for j in 0..<n { for i in 0..<n {
            px[j * n + i] = (Double(i) + rng.range(0.1, 0.9)) * Double(size) / Double(n)
            py[j * n + i] = (Double(j) + rng.range(0.1, 0.9)) * Double(size) / Double(n)
        } }
        let c = Double(size) / Double(n)
        let out = UnsafeMutablePointer<UInt8>.allocate(capacity: size * size)
        for y in 0..<size {
            for x in 0..<size {
                let ci = Int(Double(x) / c), cj = Int(Double(y) / c)
                var f1 = 1e9, f2 = 1e9
                for dj in -1...1 { for di in -1...1 {
                    let ii = ((ci + di) % n + n) % n, jj = ((cj + dj) % n + n) % n
                    var dx = px[jj * n + ii] - (Double(x) + 0.5), dy = py[jj * n + ii] - (Double(y) + 0.5)
                    let s = Double(size)
                    if dx > s / 2 { dx -= s } else if dx < -s / 2 { dx += s }
                    if dy > s / 2 { dy -= s } else if dy < -s / 2 { dy += s }
                    let d = (dx * dx + dy * dy).squareRoot()
                    if d < f1 { f2 = f1; f1 = d } else if d < f2 { f2 = d }
                } }
                let e = (f2 - f1) / (c * 0.5)
                let v = edges ? 1 - min(1, e / 0.22) : min(1, e * 1.5)
                out[y * size + x] = UInt8(clamp(Int((v * 255).rounded()), 0, 255))
            }
        }
        return out
    }

    // MARK: Update

    func updateTide() {
        tide = forcedTide ?? tideAmplitude * (sin(2 * .pi * (time / tidePeriod + tidePhase))
            + 0.12 * (Noise.smooth(time / 400, seed: setSeed &+ 5) - 0.5))
        var lo = Float.greatestFiniteMagnitude
        for x in 0..<W {
            let s = Float(shoreBase[x] + tide)
            shoreY[x] = s
            shoreF[x] = Int32((s * 16).rounded())
            if s < lo { lo = s }
        }
        shoreMin = lo
    }

    /// The water depth under row `s` of column `x`, rows.
    @inline(__always) func depth(_ x: Int, _ s: Float) -> Float {
        let base = shoreY[x] - s
        let row = Int(s)
        guard s >= 0, row < H else { return base }
        return base + Float(bed[row * W + x]) / 16
    }

    @inline(__always) func breakDepth(_ hx: Float) -> Float { (9 + 28 * hx) * Float(unit) }

    /// How fast an unbroken swell travels over water `D` rows deep at row `s` (rows a second).
    @inline(__always) func swellSpeed(_ D: Float, at s: Float) -> Float {
        c0 * rowScale(s) * sqrtf(max(0.12, min(1, D / d0)))
    }

    /// Smooth 1-D noise in [0, 1] for shapes along the beach: a Catmull-Rom curve through hashed values,
    /// so it rolls on without the flat shelves and steep ramps of faded value noise (which drew the
    /// waterline and the swash's reach as rows of trapezoid "mountains").
    static func along(_ x: Double, seed: UInt64) -> Double {
        let xf = x.rounded(.down)
        let i = Int(xf), t = x - xf
        let p0 = Noise.hash(i - 1, 0, seed), p1 = Noise.hash(i, 0, seed)
        let p2 = Noise.hash(i + 1, 0, seed), p3 = Noise.hash(i + 2, 0, seed)
        let a = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3
        let b = p0 - 2.5 * p1 + 2 * p2 - 0.5 * p3
        let c = -0.5 * p0 + 0.5 * p2
        return clamp(((a * t + b) * t + c) * t + p1, 0, 1)
    }

    /// The seconds a break takes to run one column along a crest (about 3.5 s across the frame): it
    /// spreads from wherever the wave first breaks, never leaving a step beside a column that broke on the
    /// bar while its neighbour, a hair deeper, did not.
    var peelLag: Float { 1 / Float(165 * unit) }

    /// How the size of the swell rises and falls: sets of big waves, lulls between.
    func setLevel(at t: Double) -> Double {
        let n = Noise.smooth(t / 75, seed: setSeed) * 0.72 + Noise.smooth(t / 24 + 5, seed: setSeed &+ 1) * 0.28
        return smoothstep(0.22, 0.8, n)
    }

    func spawn(rng: inout SplitMix64, height forced: Double? = nil) {
        guard let w = pool.first(where: { !$0.live }) else { return }
        serial += 1
        let u = unit
        let h = forced ?? (0.2 + 0.8 * setLevel(at: time) * rng.range(0.7, 1.06))
        w.live = true
        w.serial = serial
        w.height = h
        w.age = 0
        // Every wave comes in at its own angle (round the day's own), and breaks first at one end.
        let slope = (Noise.smooth(time / 300, seed: angleSeed) - 0.5) * 0.12 + rng.range(-0.07, 0.07)
        let peel = rng.range(0.25, 0.6) * (rng.chance(0.5) ? 1 : -1)
        let lobeW = rng.range(34, 80) * u
        let lobeDepth = rng.range(0.05, 0.12)
        let lobePhase = rng.unit()
        let off = rng.range(0, 100)
        var maxOff = -1e9
        for x in 0..<W {
            let bend = 7 * u * (Self.along(Double(x) / (120 * u) + off, seed: bendSeed) - 0.5) * 2
            spawnOffs[x] = slope * (Double(x) - Double(W) / 2) + bend
            maxOff = max(maxOff, spawnOffs[x])
        }
        let Hd = Double(H)
        for x in 0..<W {
            w.s[x] = Float(spawnOffs[x] - maxOff - 3 * u)
            w.v[x] = 0
            w.since[x] = 0
            w.phase[x] = ShoreWave.swell
            let hx = clamp(h * (0.74 + 0.52 * Self.along(Double(x) / (110 * u) + off * 1.7, seed: bendSeed &+ 3)), 0.08, 1.7)
            w.hx[x] = Float(hx)
            w.brk[x] = Float(1 + peel * (Double(x) / Double(W) - 0.5))
            let f = Double(x) / lobeW + lobePhase
            // Scallops: round lobes running furthest at their middles, meeting in sharp cusps that point
            // back out to sea (the swash's own shape, and the horns it digs in the sand).
            let lobe = 1 - lobeDepth * (1 - pow(sin(.pi * (f - f.rounded(.down))), 0.45))
            let along = 0.86 + 0.28 * Self.along(Double(x) / (80 * u) + off * 2.3, seed: bendSeed &+ 4)
            w.reach[x] = Float((0.035 + 0.19 * pow(hx, 1.15)) * Hd * lobe * along)
        }
        order.append(w)
    }

    func update(dt: Double, rng: inout SplitMix64) {
        time += dt
        frameCount &+= 1
        updateTide()
        peaks.removeAll(keepingCapacity: true)
        nextWave -= dt
        if nextWave <= 0 {
            if setLeft > 0 {
                // The set: it builds to its biggest wave and falls away.
                let k = setCount - setLeft
                let t = Double(k) / Double(max(1, setCount - 1))
                var h = setPeak * (0.5 + 0.5 * sin(.pi * (0.18 + 0.68 * t))) * rng.range(0.88, 1.08)
                if rng.chance(0.04) { h = rng.range(1.25, 1.5) } // now and then one runs right up the beach
                spawn(rng: &rng, height: h)
                setLeft -= 1
                nextWave = setLeft > 0 ? rng.range(5.5, 8) : rng.range(8, 13)
            } else if lullLeft > 0 {
                // The lull: small waves lapping in.
                spawn(rng: &rng, height: rng.range(0.16, 0.32))
                lullLeft -= 1
                nextWave = rng.range(4.5, 7)
            } else {
                setCount = rng.int(3, 5)
                setLeft = setCount
                setPeak = 0.55 + 0.6 * setLevel(at: time) * rng.range(0.8, 1.1) + rng.range(0, 0.15)
                lullLeft = rng.int(1, 3)
                sets += 1
                nextWave = 0.05
            }
        }
        let dtf = Float(dt)
        for w in order { step(w, dt: dtf, rng: &rng) }
        absorb(dtf)
        order.removeAll { w in
            if w.age > 90 || (0..<W).allSatisfy({ w.phase[$0] == ShoreWave.gone }) {
                w.live = false
                return true
            }
            return false
        }
        measureEdges(dt: dtf)
        updateDrops(dtf)
        decay(dt)
    }

    private func step(_ w: ShoreWave, dt: Float, rng: inout SplitMix64) {
        w.age += Double(dt)
        let u = Float(unit)
        let mid = W / 2
        for x in 0..<W {
            var ph = w.phase[x]
            guard ph != ShoreWave.gone else { continue }
            var s = w.s[x], v = w.v[x]
            let prev = s
            let shore = shoreY[x]
            let hx = w.hx[x]
            w.since[x] += dt
            switch ph {
            case ShoreWave.swell:
                let D = depth(x, s)
                let speed = swellSpeed(D, at: s)
                s += speed * dt
                v = speed
                let db = breakDepth(hx) * w.brk[x]
                if s >= 0, D <= db || s >= shore {
                    ph = ShoreWave.bore
                    w.since[x] = 0
                    breakAt(x: x, y: s, hx: hx, rng: &rng)
                } else if s >= 0 {
                    // Steepening toward the break: the crest feathers — a lip of white that thickens.
                    let st = 1 - (D - db) / (1.4 * db + 6 * u)
                    if st > 0.5, hx > 0.22 {
                        writeFoam(x, s - 1, s + (st > 0.8 ? 1.5 : 0.5), UInt8(min(255, 70 + (st - 0.5) * 380)), max: true)
                    }
                }
            case ShoreWave.bore:
                let D = max(0, shore - s)
                let db = breakDepth(hx)
                // A bore runs a little ahead of the swell beside it, never far: the broken part of a
                // wave leads the unbroken by a few rows, as the white water spreads along the crest.
                v = max(swellSpeed(depth(x, s), at: s) * (1.08 + 0.14 * hx), 3.2 * u)
                s += v * dt
                // White water: a thick tumbling band that grows as the wave falls over, and thins as it
                // spends itself toward the beach.
                let grow = min(1, 0.3 + w.since[x] * 1.1)
                let thick = (3.5 + 9 * hx) * u * grow * (0.55 + 0.45 * min(1, D / db))
                writeFoam(x, prev - thick, s, 255, max: false)
                if s >= shore {
                    ph = ShoreWave.up
                    w.since[x] = 0
                    v = sqrtf(2 * aUp * w.reach[x])
                }
            case ShoreWave.up:
                v -= aUp * dt
                s += v * dt
                // The front is solid white with a lacy fringe; the water it has just crossed keeps a
                // looser froth that thins to lace.
                let thick = (1.5 + 2.5 * hx) * u * (0.45 + 0.55 * min(1, v / (22 * u)))
                let fringe = Float(lace[(((w.serial &* 29) & 127) << 7) | (x & 127)] >> 6)
                writeFoam(x, min(prev, s) - thick - 4 * u, s - thick, 125, max: true)
                writeFoam(x, s - thick, s + fringe * 0.8, 255, max: false)
                if v <= 0 {
                    ph = ShoreWave.back
                    w.since[x] = 0
                    writeFoam(x, s - 1.2, s + 0.4 + fringe * 0.8, 255, max: true)
                    if x % 6 == 0 { peaks.append(Peak(x: x, y: s, height: hx)) }
                    if x == mid {
                        if runups.count >= 64 { runups.removeFirst() }
                        runups.append(s - shore)
                    }
                }
            default: // backwash
                v -= aDown * dt
                s += v * dt
                // It drains in thin streaks: threads of bubbles the retreating edge leaves on the sand,
                // wandering a little as they run down (never a ruled line).
                if lace[(((w.serial &* 53) & 127) << 7) | (x & 127)] < 30 {
                    let wob = Int((1.6 * sinf(s / (4.5 * u) + Float(x) * 0.9)).rounded())
                    writeFoam(x + wob, s - 0.5, s + 1.5, 150, max: true)
                }
                if s <= shore - 0.5 { ph = ShoreWave.gone }
            }
            w.s[x] = s
            w.v[x] = v
            w.phase[x] = ph
        }
        spreadBreak(w, rng: &rng)
    }

    /// The break runs along the crest: a column beside one that broke `peelLag` ago breaks too, if its
    /// swell is already steepening (never out over deep water), and inherits the time since — so in one
    /// sweep each way the break moves at its own pace whatever the step. Where the water stays deep (the
    /// gap in the bar) the white water ends in a shoulder beside an unbroken swell at much the same row,
    /// because a bore runs only a little ahead of a swell.
    private func spreadBreak(_ w: ShoreWave, rng: inout SplitMix64) {
        let lag = peelLag
        let u = Float(unit)
        for pass in 0..<2 {
            let dx = pass == 0 ? 1 : -1
            var x = pass == 0 ? 1 : W - 2
            while x >= 0, x < W {
                let n = x - dx
                let ph = w.phase[x], pn = w.phase[n]
                if pn == ShoreWave.up, w.since[n] > lag, ph == ShoreWave.swell || ph == ShoreWave.bore,
                   w.s[x] >= shoreY[x] - 5 * u {
                    // The sheet's start spreads too: a column still a few rows short of the sand beside one
                    // already running up starts its own run as if it had begun one lag later — so the
                    // shoulder of a break (the gap in the bar) never opens a step at the waterline.
                    let t = min(w.since[n] - lag, 0.8 * sqrtf(2 * w.reach[x] / aUp))
                    let v0 = sqrtf(2 * aUp * w.reach[x])
                    if ph == ShoreWave.swell { breakAt(x: x, y: w.s[x], hx: w.hx[x], rng: &rng) }
                    w.phase[x] = ShoreWave.up
                    w.since[x] = t
                    w.v[x] = v0 - aUp * t
                    w.s[x] = shoreY[x] + v0 * t - 0.5 * aUp * t * t
                } else if ph == ShoreWave.swell, pn == ShoreWave.bore, w.since[n] > lag, w.s[x] >= 0 {
                    let D = depth(x, w.s[x])
                    let db = breakDepth(w.hx[x]) * w.brk[x]
                    if D <= 2.4 * db + 6 * u {
                        w.phase[x] = ShoreWave.bore
                        w.since[x] = w.since[n] - lag
                        breakAt(x: x, y: w.s[x], hx: w.hx[x], rng: &rng)
                    }
                }
                x += dx
            }
        }
    }

    /// A newer sheet running up over an older one's backwash swallows it where it overtakes it; a sheet
    /// meeting a bore's backwash is slowed.
    private func absorb(_ dt: Float) {
        let n = order.count
        guard n > 1 else { return }
        for j in 1..<n {
            let newer = order[j]
            for i in 0..<j {
                let older = order[i]
                for x in 0..<W {
                    let pn = newer.phase[x], po = older.phase[x]
                    guard pn == ShoreWave.up, po == ShoreWave.up || po == ShoreWave.back else { continue }
                    if newer.s[x] >= older.s[x] - 0.5 {
                        older.phase[x] = ShoreWave.gone
                    } else if po == ShoreWave.back {
                        newer.v[x] -= 0.35 * aUp * dt // the backwash runs against it
                    }
                }
            }
        }
    }

    private func breakAt(x: Int, y: Float, hx: Float, rng: inout SplitMix64) {
        breaks += 1
        guard x % 3 == 0, drops.count < Self.dropCapacity, rng.chance(Double(0.12 + 0.3 * min(1, hx))) else { return }
        let u = Float(unit)
        for _ in 0..<rng.int(1, 2) where drops.count < Self.dropCapacity {
            drops.append(Drop(x: Float(x) + Float(rng.range(-1.5, 1.5)), y: y,
                              vx: Float(rng.range(-6, 6)) * u, vy: Float(rng.range(10, 26)) * u * (0.5 + hx),
                              age: 0, life: Float(rng.range(0.35, 0.8))))
        }
    }

    private func updateDrops(_ dt: Float) {
        for i in drops.indices {
            drops[i].age += dt
            drops[i].x += drops[i].vx * dt
            drops[i].y += drops[i].vy * dt
            drops[i].vy *= expf(-dt / 0.4)
        }
        drops.removeAll { $0.age >= $0.life }
    }

    /// Foam into rows `a … b` of column `x`: solid (with a little bubbling) or, with `max`, only where the
    /// field holds less.
    @inline(__always) func writeFoam(_ x: Int, _ a: Float, _ b: Float, _ value: UInt8, max: Bool) {
        let ya = Swift.max(0, Int(a.rounded(.down))), yb = Swift.min(H - 1, Int(b.rounded(.down)))
        guard ya <= yb, x >= 0, x < W else { return }
        let f = frameCount
        for y in ya...yb {
            let i = y * W + x
            // A fresh front bubbles: a few holes in it, never the same two frames running.
            var h = UInt32(truncatingIfNeeded: x &* 73_856_093 ^ y &* 19_349_663 ^ (f >> 1) &* 83_492_791)
            h = (h ^ (h >> 13)) &* 0x5BD1_E995
            let v = value == 255 ? 255 &- UInt8(truncatingIfNeeded: (h >> 24) & (y == yb ? 127 : 47)) : value
            if !max || foam[i] < v { foam[i] = v }
            rowFoamAt[y] = time
        }
    }

    private func measureEdges(dt: Float) {
        // Each column meets the sheets in the order they came (oldest first): the furthest any has run
        // (`reachNow`), and the newest's front and how far it has drained (`front1`, `thinRaw`). The
        // waves are the outer loop, so each is touched once a step, not once a column.
        for x in 0..<W {
            let shore = shoreY[x]
            reachNow[x] = shore
            front1[x] = shore
            thinRaw[x] = 0
        }
        for w in order {
            let phase = w.phase, ws = w.s, since = w.since
            for x in 0..<W {
                let ph = phase[x]
                guard ph == ShoreWave.up || ph == ShoreWave.back else { continue }
                let s = ws[x]
                if s > reachNow[x] { reachNow[x] = s }
                front1[x] = max(shoreY[x], s)
                thinRaw[x] = ph == ShoreWave.back ? min(1, since[x] / 2.2) : 0
            }
        }
        var lowest = 0
        var top = H, bottom = -1
        for x in 0..<W {
            let shore = shoreY[x]
            var f2 = reachNow[x]
            if f2 < shore { f2 = shore }
            edgeVel[x] = dt > 0 ? (f2 - edge[x]) / dt : 0
            edge[x] = f2
            let y0 = max(0, Int(shore) - 2), y1 = min(H - 1, Int(f2))
            if y0 <= y1 {
                wetFrom[x] = UInt16(y0)
                wetTo[x] = UInt16(y1)
                top = min(top, y0)
                bottom = max(bottom, y1)
            } else {
                wetFrom[x] = .max
                wetTo[x] = 0
            }
            if y1 > lowest { lowest = y1 }
        }
        // Whatever the water covers is wet: row by row, sixteen columns at a time.
        if top <= bottom { Self.wetCovered(wet, width: W, rows: top...bottom, from: wetFrom, to: wetTo) }
        // How far each sheet has drained, eased along the beach (a running box seventeen columns wide), so
        // the film's colours never change at a column's edge.
        let r = 8
        var sum: Float = 0
        for x in 0..<min(W, r) { sum += thinRaw[x] }
        for x in 0..<W {
            if x + r < W { sum += thinRaw[x + r] }
            if x - r - 1 >= 0 { sum -= thinRaw[x - r - 1] }
            let n = min(W - 1, x + r) - max(0, x - r) + 1
            thin[x] = max(0, sum / Float(n))
        }
        let slot = Int(time * 20)
        let k = slot & 31
        if glassSlot[k] != slot { glassSlot[k] = slot; glassRing[k] = lowest } else if lowest > glassRing[k] { glassRing[k] = lowest }
        var to = 0
        for j in 0..<32 where slot - glassSlot[j] < 32 && glassRing[j] > to { to = glassRing[j] }
        glassTo = to
    }

    /// The foam fades and the sand dries.
    private func decay(_ dt: Double) {
        // The foam fades in twelfths of a second (each pass reads every row foam may be in, so at a high
        // speed fewer, larger steps keep `update` light; on screen it is the same fade).
        foamCarry += dt * 24
        let fn = foamCarry >= 2 ? min(4, Int(foamCarry)) : 0
        if fn > 0 {
            foamCarry -= Double(fn)
            let (a, b) = foamRows()
            if a <= b { Self.fadeFoam(foam + a * W, count: (b - a + 1) * W, steps: fn) }
            if foamCarry > 4 { foamCarry = 0 }
        }
        // Just-uncovered sand is glassy for a second (wetness 255 … 238 runs down fast), then dries
        // slowly through wet and damp.
        wetCarry += dt * dryRate
        let wn = Int(wetCarry)
        wetCarry -= Double(wn)
        glassCarry += dt * 15
        let gn = glassCarry >= 2 ? min(17, Int(glassCarry)) : 0
        if gn > 0 { glassCarry -= Double(Int(glassCarry)) }
        // Nothing above the waterline's highest row needs drying: it is under water now, and any of it
        // the tide uncovers is swash first (measureEdges wets it) before it is ever sand.
        let top = max(0, Int(meanShore - tideAmplitude - 0.06 * Double(H)), Int(shoreMin) - 3)
        if wn > 0 {
            Self.drySand(wet + top * W, count: (H - top) * W, by: UInt8(min(200, wn)), glassyBy: UInt8(min(200, wn + gn)))
        } else if gn > 0 {
            let bottom = min(H - 1, glassTo + 1)
            if top <= bottom { Self.dimGlass(wet + top * W, count: (bottom - top + 1) * W, by: UInt8(gn)) }
        }
    }

    // The three byte passes of `decay`, sixteen bytes at a time (the rest one by one, by the same rule):
    // each byte comes out exactly as the plain loop beside it makes it, with no branch on its value. (Every
    // comparison is of two vectors: one against a lone number compiles lane by lane.)

    typealias Bytes = SIMD16<UInt8>

    /// `steps` twenty-fourths of a second of the foam's fade: quickly from solid white into lace, then
    /// slowly away — each step takes `v` to `v − (v >> 6) − 1`, never below 0.
    static func fadeFoam(_ p: UnsafeMutablePointer<UInt8>, count n: Int, steps: Int) {
        let raw = UnsafeMutableRawPointer(p)
        let six = Bytes(repeating: 6), one = Bytes(repeating: 1), zero = Bytes(repeating: 0)
        var i = 0
        while i + 16 <= n {
            var v = raw.loadUnaligned(fromByteOffset: i, as: Bytes.self)
            for _ in 0..<steps {
                let d = (v &>> six) &+ one
                v = (v &- d).replacing(with: zero, where: v .< d)
            }
            raw.storeBytes(of: v, toByteOffset: i, as: Bytes.self)
            i += 16
        }
        while i < n {
            var v = p[i]
            for _ in 0..<steps {
                let d = (v >> 6) + 1
                v = v < d ? 0 : v - d
            }
            p[i] = v
            i += 1
        }
    }

    /// The sand drying: each byte of wetness loses `k`, or `kg` while it is still glassy (over 238),
    /// never below 0.
    static func drySand(_ p: UnsafeMutablePointer<UInt8>, count n: Int, by k: UInt8, glassyBy kg: UInt8) {
        let raw = UnsafeMutableRawPointer(p)
        let glassy = Bytes(repeating: 238), dry = Bytes(repeating: k), wetter = Bytes(repeating: kg)
        let zero = Bytes(repeating: 0)
        var i = 0
        while i + 16 <= n {
            let v = raw.loadUnaligned(fromByteOffset: i, as: Bytes.self)
            let d = dry.replacing(with: wetter, where: v .> glassy)
            raw.storeBytes(of: (v &- d).replacing(with: zero, where: v .<= d), toByteOffset: i, as: Bytes.self)
            i += 16
        }
        while i < n {
            let f = p[i]
            let d = f > 238 ? kg : k
            p[i] = f > d ? f &- d : 0
            i += 1
        }
    }

    /// Only the glassy moment running down: each byte over 238 loses `kg`; the rest stay.
    static func dimGlass(_ p: UnsafeMutablePointer<UInt8>, count n: Int, by kg: UInt8) {
        let raw = UnsafeMutableRawPointer(p)
        let glassy = Bytes(repeating: 238), down = Bytes(repeating: kg), zero = Bytes(repeating: 0)
        var i = 0
        while i + 16 <= n {
            let v = raw.loadUnaligned(fromByteOffset: i, as: Bytes.self)
            raw.storeBytes(of: v &- zero.replacing(with: down, where: v .> glassy), toByteOffset: i, as: Bytes.self)
            i += 16
        }
        while i < n {
            if p[i] > 238 { p[i] &-= kg }
            i += 1
        }
    }

    /// Sets to 255 every byte of `wet` whose row lies in its column's `from[x] ... to[x]`.
    static func wetCovered(_ wet: UnsafeMutablePointer<UInt8>, width W: Int, rows: ClosedRange<Int>,
                           from lo: UnsafeMutablePointer<UInt16>, to hi: UnsafeMutablePointer<UInt16>) {
        typealias Rows = SIMD16<UInt16>
        let all = Rows(repeating: .max), none = Rows(repeating: 0)
        for y in rows {
            let row = wet + y * W
            let y16 = UInt16(y), yv = Rows(repeating: y16)
            var x = 0
            while x + 16 <= W {
                let a = UnsafeRawPointer(lo + x).loadUnaligned(as: Rows.self)
                let b = UnsafeRawPointer(hi + x).loadUnaligned(as: Rows.self)
                let covered = none.replacing(with: all, where: a .<= yv) & none.replacing(with: all, where: yv .<= b)
                let r = UnsafeMutableRawPointer(row + x)
                r.storeBytes(of: r.loadUnaligned(as: Bytes.self) | Bytes(truncatingIfNeeded: covered), as: Bytes.self)
                x += 16
            }
            while x < W {
                if lo[x] <= y16, y16 <= hi[x] { row[x] = 255 }
                x += 1
            }
        }
    }

    /// The rows foam may be in now (written within the time it takes to fade).
    func foamRows() -> (Int, Int) {
        var a = H, b = -1
        let since = time - 6
        for y in 0..<H where rowFoamAt[y] > since {
            if y < a { a = y }
            b = y
        }
        return (a, b)
    }

    /// The beach's line now (its mean row), for the tests.
    var meanWaterline: Double {
        var s = 0.0
        for x in 0..<W { s += Double(shoreY[x]) }
        return s / Double(W)
    }

    // MARK: Draw

    /// The geography: the water's bands with the chop and the caustics on them; the sand by how wet it is.
    /// A row that is all deep water, or all sand, takes a shorter loop.
    func drawBase(into f: ShoreFrame) {
        let W = self.W, H = self.H
        let out = f.ink
        let chopOY = Int(time * 2.6 * unit), chopOX = Int(time * 0.9 * unit)
        let cA = Int(time * 1.7), cB = Int(time * 1.1)
        let causticGain = Int32((caustic * 30).rounded())
        var shoreMin = Int32.max, shoreMax = Int32.min
        for x in 0..<W {
            if shoreF[x] < shoreMin { shoreMin = shoreF[x] }
            if shoreF[x] > shoreMax { shoreMax = shoreF[x] }
        }
        for y in 0..<H {
            let yF = Int32(y) << 4
            let row = y * W
            let amp = rowAmp[y]
            let chopRow = chop + (((y &+ chopOY) & 127) << 7)
            let by = (y & 3) << 2
            if shoreMin &- yF &+ rowBedMin[y] >= 1024 {
                // All deep water: the ramp and the chop, nothing else.
                for x in 0..<W {
                    let i = row &+ x
                    let d = shoreF[x] &- yF &+ Int32(bed[i])
                    let c = Int32(lut1[Int(min(d, lut1Max))]) &+ ((chopRow[(x &+ chopOX) & 127] &* amp) >> 8)
                    out[i] = lut2[Int(min(159, max(0, c))) << 4 | by | (x & 3)]
                }
                continue
            }
            if shoreMax &- yF &+ rowBedMax[y] < 0 {
                // All sand.
                for x in 0..<W {
                    let i = row &+ x
                    let g = grain[i]
                    var ink = sandLUT[((Int(wet[i]) << 5) | Int(g & 31)) << 4 | by | (x & 3)]
                    if g & 0x80 != 0 {
                        if ink == ShoreInk.dry { ink = ShoreInk.dryDark } else if ink == ShoreInk.damp { ink = ShoreInk.wet }
                    }
                    out[i] = ink
                }
                continue
            }
            let caRow = caustA + (((y &+ cA) & 127) << 7)
            let cbRow = caustB + (((y &- cB &+ 64) & 127) << 7)
            for x in 0..<W {
                let i = row &+ x
                let d = shoreF[x] &- yF &+ Int32(bed[i])
                let b = by | (x & 3)
                var ink: UInt8
                if d >= 0 {
                    var c = Int32(lut1[Int(min(d, lut1Max))])
                    if amp > 0 { c &+= (chopRow[(x &+ chopOX) & 127] &* amp) >> 8 }
                    if d < 1024, causticGain > 0 {
                        // Caustic light on the sandy bottom: two webs of bright lines sliding over each
                        // other, strongest in the shallowest water.
                        let l = max(Int32(caRow[(x &+ cB) & 127]), Int32(cbRow[(x &- cA &+ 64) & 127]))
                        if l > 150 { c &+= ((l &- 150) &* causticGain &* (1024 &- d)) >> 16 }
                    }
                    ink = lut2[Int(min(159, max(0, c))) << 4 | b]
                } else {
                    let g = grain[i]
                    ink = sandLUT[((Int(wet[i]) << 5) | Int(g & 31)) << 4 | b]
                    if g & 0x80 != 0 {
                        if ink == ShoreInk.dry { ink = ShoreInk.dryDark } else if ink == ShoreInk.damp { ink = ShoreInk.wet }
                    }
                }
                out[i] = ink
            }
        }
    }

    /// The waves before they reach the beach: a swell's light crest, its darker face, the lip lifting as
    /// it steepens; a bore's dark step in front of its foam.
    func drawWaves(into f: ShoreFrame) {
        let lifted = ShoreTables.lifted, sunk = ShoreTables.sunk
        let u = Float(unit)
        let W = self.W, H = self.H
        let out = f.ink
        for w in order {
            for x in 0..<W {
                let ph = w.phase[x]
                let s = w.s[x]
                guard s > -4, s < Float(H) + 4 else { continue }
                let r = Int(s.rounded(.down))
                if ph == ShoreWave.swell {
                    let hx = w.hx[x]
                    let D = depth(x, s)
                    let db = breakDepth(hx) * w.brk[x]
                    let st = max(0, min(1, 1 - (D - db) / (1.4 * db + 6 * u)))
                    let rs = rowScale(s)
                    let size = min(1.25, hx) * (0.4 + 0.6 * st)
                    let back = max(1, Int(((2.5 + 9 * size) * rs * u).rounded()))
                    let face = Int(((1.6 + 7 * size) * rs * u).rounded())
                    // The back slope: light behind the crest, solid near it, dithering away.
                    for k in 1...back {
                        let y = r - k
                        guard y >= 0, y < H else { continue }
                        if k * 2 <= back || ShoreInk.bayer(x, y) < 1.15 - Float(k) / Float(back) {
                            var c = lifted[Int(out[y * W + x])]
                            if k <= 2, size > 0.26 { c = lifted[Int(c)] }
                            out[y * W + x] = c
                        }
                    }
                    if r >= 0, r < H {
                        var c = lifted[Int(out[r * W + x])]
                        if size > 0.35 || st > 0.4 { c = lifted[Int(c)] }
                        out[r * W + x] = c
                    }
                    // The face, toward the beach: dark, darker and taller as it steepens.
                    if face > 0 {
                        for k in 1...face {
                            let y = r + k
                            guard y >= 0, y < H else { continue }
                            if k == face, face > 1, ShoreInk.bayer(x, y) < 0.5 { continue }
                            var c = sunk[Int(out[y * W + x])]
                            if st > 0.3 || size > 0.26, k * 2 <= face + 1 { c = sunk[Int(c)] }
                            out[y * W + x] = c
                        }
                    }
                } else if ph == ShoreWave.bore {
                    // The step: dark water just in front of the white.
                    let y1 = r + 1, y2 = r + 2 + Int((1 + 1.5 * w.hx[x]) * u)
                    for y in y1...y2 where y >= 0 && y < H {
                        var c = sunk[Int(out[y * W + x])]
                        if y == y1 { c = sunk[Int(c)] }
                        out[y * W + x] = c
                    }
                }
            }
        }
    }

    /// The swash: a sheet of water over the sand, thick and turquoise near the waterline, thinning toward
    /// its edge; past the newest sheet's front, an older sheet's draining film over glassy sand.
    func drawFilm(into f: ShoreFrame) {
        let W = self.W, H = self.H
        let out = f.ink
        // The water's own texture: the froth's blots, stretched down the slope and drifting seaward as
        // it drains, mottle the sheet between two close shades so it is never one flat ink.
        // The swash is coloured as ONE sheet from the waterline to its furthest edge (both smooth along
        // the beach), deepest at the waterline; a newer sheet running up over an older one's film shows by
        // its own white front (the foam field), never by a change of colour at a column's edge.
        let flow = Int(time * 7 * unit)
        for x in 0..<W {
            let shore = shoreY[x], f2 = edge[x]
            guard f2 > shore + 0.3 else { continue }
            let th = thin[x]
            let y0 = max(0, Int(shore.rounded(.up))), y1 = min(H - 1, Int(f2.rounded(.down)))
            guard y0 <= y1 else { continue }
            let span = max(1, f2 - shore)
            let lx = x & 127
            for y in y0...y1 {
                let b = ShoreInk.bayer(x, y)
                let fy = Float(y)
                let mottle = (Float(froth[(((y &+ flow) & 127) << 7) | lx]) - 128) / 900
                let u = (fy - shore) / span
                let deep = (1 - u) * (1 - 0.55 * th) + mottle
                var ink: UInt8
                if deep > 0.66 + 0.2 * (b - 0.5) { ink = ShoreInk.water0 + 6 }
                else if deep > 0.3 + 0.2 * (b - 0.5) { ink = ShoreInk.film1 }
                else { ink = ShoreInk.film0 }
                // Its last rows thin to nothing over glassy sand — more of them as it drains.
                if u > 0.95 - 0.12 * th + 0.12 * (b - 0.5) { ink = ShoreInk.sheen }
                out[y * W + x] = ink
            }
        }
    }

    /// The foam field: solid where fresh, lace as it fades (thinning along the lace texture's cell borders
    /// last), drifting a little as it goes; on bare sand only the freshest bubbles show, briefly.
    func drawFoam(into f: ShoreFrame) {
        let (a, b) = foamRows()
        guard a <= b else { return }
        let W = self.W
        let out = f.ink
        let lx = Int(time * 1.3 * unit) & 127, ly = Int(time * 0.8 * unit) & 127
        for y in a...b {
            let row = y * W
            let laceRow = froth + (((y &+ ly) & 127) << 7)
            let fy = Float(y)
            for x in 0..<W {
                let fv = foam[row &+ x]
                guard fv != 0 else { continue }
                let t = laceRow[(x &+ lx) & 127]
                guard fv > t else { continue }
                let m = Int(fv) - Int(t)
                var ink: UInt8
                if fy > edge[x] + 0.5 {
                    // On bare sand: a line of bubbles where the water stopped, soon gone.
                    guard fv > 120 else { continue }
                    ink = fv > 215 ? ShoreInk.foam : m > 60 ? ShoreInk.foamMid : ShoreInk.lace
                } else {
                    ink = m > 95 ? ShoreInk.foam : m > 34 ? ShoreInk.foamMid : ShoreInk.lace
                }
                out[row &+ x] = ink
            }
        }
    }

    func drawSpray(into f: ShoreFrame) {
        for d in drops {
            let k = d.age / d.life
            f.plot(Int(d.x), Int(d.y), k < 0.55 ? ShoreInk.foam : ShoreInk.foamMid)
        }
    }
}
