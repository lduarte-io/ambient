import Foundation

// The sea: two trains of swell rolling in from the horizon — the long swell, in SETS (a group of big
// waves travels at half their speed, so waves rise at its back, pass through it and die at its front),
// and a shorter cross-sea from the wind — summed into one height field in metres and drawn in true
// perspective by marching each column from the viewer's feet out to the horizon (a nearer crest hides the
// trough behind it). Front faces are dark, back slopes catch the horizon's light, crests show a pale lip,
// whitecaps break on the steep ones; the moon lays a broken path. Where a crest reaches the rocks' foot it
// breaks: the white water surges up the face and drains, and spray is thrown (Lighthouse.swift spends it).

final class CoastSea {
    struct Train {
        var lambda: Double
        var k: Double
        var omega: Double
        var cosA: Double
        var sinA: Double
        /// ω·t, kept in turns so it never grows large.
        var turns = 0.0
        init(lambda: Double, angle: Double) {
            self.lambda = lambda
            k = 2 * .pi / lambda
            // Deep water, a little slowed for calm.
            omega = (9.81 * k).squareRoot() * 0.82
            cosA = cos(angle)
            sinA = sin(angle)
        }
    }

    static let phases = 1024
    static let steepLevels = 6
    /// The Gerstner profile at each steepness, crest at phase 0, mean zero: height and d(height)/d(phase).
    static let profiles: (eta: [Float], slope: [Float]) = {
        var eta = [Float](repeating: 0, count: steepLevels * phases)
        var slope = eta
        for level in 0..<steepLevels {
            let q = Double(level) / Double(steepLevels - 1) * 0.8
            var h = [Double](repeating: 0, count: phases)
            for j in 0..<phases {
                let phi = 2 * Double.pi * Double(j) / Double(phases)
                var th = phi
                for _ in 0..<12 { th -= (th - q * sin(th) - phi) / (1 - q * cos(th)) }
                h[j] = cos(th)
                slope[level * phases + j] = Float(-sin(th) / (1 - q * cos(th)))
            }
            let mean = h.reduce(0, +) / Double(phases)
            for j in 0..<phases { eta[level * phases + j] = Float(h[j] - mean) }
        }
        return (eta, slope)
    }()
    nonisolated(unsafe) static let etaP: UnsafeMutablePointer<Float> = {
        let p = UnsafeMutablePointer<Float>.allocate(capacity: steepLevels * phases)
        p.initialize(from: profiles.eta, count: steepLevels * phases)
        return p
    }()
    nonisolated(unsafe) static let slopeP: UnsafeMutablePointer<Float> = {
        let p = UnsafeMutablePointer<Float>.allocate(capacity: steepLevels * phases)
        p.initialize(from: profiles.slope, count: steepLevels * phases)
        return p
    }()
    nonisolated(unsafe) static let bayerP: UnsafeMutablePointer<Float> = {
        let p = UnsafeMutablePointer<Float>.allocate(capacity: 16)
        p.initialize(from: Dither.bayer4, count: 16)
        return p
    }()

    /// A shade (levels, offset by 8) to its ink: the water's ramp, then the crest's pale, then glint.
    nonisolated(unsafe) static let inkTabP: UnsafeMutablePointer<UInt8> = {
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: 24)
        for i in 0..<24 {
            let q = i - 8
            p[i] = q >= 7 ? CoastInk.glint : q >= 6 ? CoastInk.crest : CoastInk.sea0 &+ UInt8(max(0, q))
        }
        return p
    }()

    static func floats(_ n: Int) -> UnsafeMutablePointer<Float> {
        let p = UnsafeMutablePointer<Float>.allocate(capacity: max(1, n))
        p.initialize(repeating: 0, count: max(1, n))
        return p
    }
    static func ints(_ n: Int) -> UnsafeMutablePointer<Int32> {
        let p = UnsafeMutablePointer<Int32>.allocate(capacity: max(1, n))
        p.initialize(repeating: 0, count: max(1, n))
        return p
    }

    let cam: CoastCamera
    /// Sample rows: one per screen row from just under the horizon to a little past the bottom edge (the
    /// nearest crests rise into view from below it). Index 0 is the farthest.
    let n: Int
    let zRow: [Double]
    /// Each train fades out where one row spans too much of a wave to show it (no shimmering far rows).
    let atten1: [Float]
    let atten2: [Float]
    var train1: Train
    var train2: Train
    let wobble: UnsafeMutablePointer<Float>
    let chop: UnsafeMutablePointer<Float>
    let caps: UnsafeMutablePointer<Float>
    let setSeed: UInt64
    let setLength: Double
    var setTravel = 0.0
    var time = 0.0

    // Per sample row: constants (where it is) and this frame's swell, as raw arrays for the march.
    let rowY0: UnsafeMutablePointer<Float>
    let rowPxm: UnsafeMutablePointer<Float>
    let rowMpp: UnsafeMutablePointer<Float>
    let rowA1: UnsafeMutablePointer<Float>
    let rowA2: UnsafeMutablePointer<Float>
    let rowB1: UnsafeMutablePointer<Float>
    let rowB2: UnsafeMutablePointer<Float>
    let rowD1: UnsafeMutablePointer<Float>
    let rowD2: UnsafeMutablePointer<Float>
    let rowWob: UnsafeMutablePointer<Float>
    let rowSteep: UnsafeMutablePointer<Float>
    let rowOff1: UnsafeMutablePointer<Int32>
    let rowCrest: UnsafeMutablePointer<Int32>
    /// Per sample row, in phase units: how wide the long swell's pale lip and its lit shoulder are, and
    /// the wind sea's crest line, so each is a couple of rows thick on screen however near it is (a fixed
    /// width in metres would be a thick slab at the viewer's feet and nothing far out).
    let rowLip1: UnsafeMutablePointer<Int32>
    let rowShoulder1: UnsafeMutablePointer<Int32>
    let rowLip2: UnsafeMutablePointer<Int32>
    /// Per sample row: whether the march samples it. Near the viewer neighbouring screen rows are a few
    /// centimetres of water apart, so it samples every second, third or fourth row there — at most about
    /// 1.6 m of water apart — and every row farther out (a span simply runs down to the nearer sample).
    let rowKeep: UnsafeMutablePointer<UInt8>
    /// Per screen row: the water's light before slopes (lighter far out, where it mirrors the horizon),
    /// the chop's drift, and the moon's path.
    let shadeBase: UnsafeMutablePointer<Float>
    let chopOff: UnsafeMutablePointer<Int32>
    let moonLo: UnsafeMutablePointer<Int32>
    let moonHi: UnsafeMutablePointer<Int32>
    let moonInv: UnsafeMutablePointer<Float>
    /// Per screen row: the far swells, drawn as banded lines that creep toward the viewer (where a row
    /// spans too much water for the march to show a wave at all).
    let rowBand: UnsafeMutablePointer<Float>
    private var footR: UnsafeMutablePointer<Int32>?
    /// Scratch for the march's per-pixel path: a whitecap's reach and patch margin per column of a group.
    private let slowFoam = UnsafeMutablePointer<UInt8>.allocate(capacity: 4)
    private let slowMargin = UnsafeMutablePointer<Float>.allocate(capacity: 4)

    /// The swell's size (metres of amplitude) and the wind sea's, set by the weather.
    var swell = 0.45
    var windSea = 0.12
    /// Whitecap cover, 0 … 1.
    var whitecaps = 0.05
    /// The moon's path on the water: its column, how wide, how bright (0 = no moon).
    var moonX = 0.0
    var moonGlow = 0.0
    var moonWidth = 0.0

    /// After `draw`: per column, the highest row the sea in front of the land reached (where the land is
    /// painted down to, and where the white water starts).
    let seaTop: UnsafeMutablePointer<Int>

    // The breakers.
    struct Surge {
        var energy = 0.0
        var age = 1e9
        var peak = 0.0
    }
    var surges: [Surge]
    var lastCrest: [Int]
    var impactSeed: UInt64
    /// Impacts this step, for the spray: column, energy.
    private(set) var impacts: [(x: Int, energy: Double)] = []

    init(cam: CoastCamera, seed: UInt64) {
        self.cam = cam
        var rng = SplitMix64(seed: seed)
        let hz = cam.horizon, H = cam.height
        let extra = Int(Double(H - hz) * 0.24) + 4
        n = H + extra - (hz + 1)
        var z = [Double](), at1 = [Float](), at2 = [Float]()
        rowY0 = Self.floats(n); rowPxm = Self.floats(n); rowMpp = Self.floats(n)
        train1 = Train(lambda: rng.range(34, 46), angle: rng.range(-0.12, 0.12))
        train2 = Train(lambda: rng.range(13, 18), angle: (rng.chance(0.5) ? 1 : -1) * rng.range(0.42, 0.7))
        for r in 0..<n {
            let y = Double(hz + 1 + r)
            let zz = cam.z(atRow: y)
            z.append(zz)
            rowY0[r] = Float(y); rowPxm[r] = Float(cam.f / zz); rowMpp[r] = Float(zz / cam.f)
            let dz = cam.K / ((y - Double(hz)) * (y + 1 - Double(hz)))
            at1.append(Float(1 - smoothstep(0.22, 0.5, dz / train1.lambda)))
            at2.append(Float(1 - smoothstep(0.22, 0.5, dz / train2.lambda)))
        }
        zRow = z; atten1 = at1; atten2 = at2
        // Crests bend a little, in a pattern fixed on the water (as refraction over the bottom would).
        let ws = rng.next()
        wobble = Self.floats(4096)
        for i in 0..<4096 {
            let x = Double(i) * 0.25
            wobble[i] = Float((Noise.smooth(x / 34, seed: ws) - 0.5) * 2 + (Noise.smooth(x / 11, seed: ws &+ 1) - 0.5) * 0.6)
        }
        // Small chop, stretched long: dashes, not blobs.
        let tile = TileNoise(size: 64, period: 8, seed: rng.next())
        chop = Self.floats(32 * 64)
        for yy in 0..<32 {
            for xx in 0..<64 {
                let v = tile.sample(Double(xx), Double(yy) * 2)
                chop[yy * 64 + xx] = (v - 0.5) * 2.2
            }
        }
        setSeed = rng.next()
        setLength = rng.range(110, 150)
        impactSeed = rng.next()
        // Where whitecaps break along a crest: smooth noise, tabled (the march asks thousands of times).
        caps = Self.floats(4096)
        for i in 0..<4096 { caps[i] = Float(Noise.smooth(Double(i) / 8, seed: impactSeed &+ 41)) }
        rowA1 = Self.floats(n); rowA2 = Self.floats(n); rowB1 = Self.floats(n); rowB2 = Self.floats(n)
        rowD1 = Self.floats(n); rowD2 = Self.floats(n); rowWob = Self.floats(n); rowSteep = Self.floats(n)
        rowOff1 = Self.ints(n); rowCrest = Self.ints(n)
        rowLip1 = Self.ints(n); rowShoulder1 = Self.ints(n); rowLip2 = Self.ints(n)
        rowKeep = .allocate(capacity: max(1, n))
        rowKeep.initialize(repeating: 1, count: max(1, n))
        var strideAt = [Int](repeating: 1, count: n)
        var rr = n - 1
        while rr >= 0 {
            let below = Double(rr + 1) // rows below the horizon
            let s = clamp(Int(1.6 / (cam.K / (below * (below + 1)))), 1, 4)
            for k in 0..<s where rr - k >= 0 {
                rowKeep[rr - k] = k == 0 ? 1 : 0
                strideAt[rr - k] = s
            }
            rr -= s
        }
        for r in 0..<n {
            // Screen rows per phase unit: rows per metre out (K / z²) times metres per unit. A lip is
            // at least half a stride thick, so no crest slips between two samples.
            let rowsPerMetre = cam.K / (z[r] * z[r])
            let rpp1 = rowsPerMetre * train1.lambda / (Double(Self.phases) * max(0.3, abs(train1.cosA)))
            let rpp2 = rowsPerMetre * train2.lambda / (Double(Self.phases) * max(0.3, abs(train2.cosA)))
            let half = 0.6 * Double(strideAt[r])
            rowLip1[r] = Int32(clamp(Int(max(2.2, half) / rpp1), 3, 26))
            rowShoulder1[r] = Int32(clamp(Int(7.5 / rpp1), 10, 90))
            rowLip2[r] = Int32(clamp(Int(max(2.0, half) / rpp2), 4, 64))
        }
        shadeBase = Self.floats(H)
        for y in 0..<H {
            // Dark water with a clear horizon: mid blue far out, deepening toward the viewer's feet.
            let d = Double(max(0, y - hz)) / Double(H - hz)
            shadeBase[y] = Float(2.7 - 1.0 * pow(d, 0.6))
        }
        chopOff = Self.ints(H); moonLo = Self.ints(H); moonHi = Self.ints(H); moonInv = Self.floats(H)
        rowBand = Self.floats(H)
        seaTop = .allocate(capacity: cam.width)
        seaTop.initialize(repeating: H, count: cam.width)
        surges = .init(repeating: Surge(), count: cam.width)
        lastCrest = .init(repeating: Int.min, count: cam.width)
        impacts.reserveCapacity(cam.width)
        train1.turns = rng.unit()
        train2.turns = rng.unit()
    }

    deinit {
        seaTop.deallocate()
        for p in [rowY0, rowPxm, rowMpp, rowA1, rowA2, rowB1, rowB2, rowD1, rowD2, rowWob, rowSteep, wobble, chop,
                  shadeBase, moonInv, rowBand, caps] { p.deallocate() }
        for p in [rowOff1, rowCrest, chopOff, moonLo, moonHi, rowLip1, rowShoulder1, rowLip2] { p.deallocate() }
        footR?.deallocate()
        slowFoam.deallocate()
        slowMargin.deallocate()
        rowKeep.deallocate()
        baked?.deallocate()
    }

    /// How big the swell is here and now, 0 … 1 (the sets).
    @inline(__always)
    func setEnvelope(z: Double) -> Double {
        let n = Noise.smooth((z + setTravel) / setLength, seed: setSeed) * 0.8
            + Noise.smooth((z + setTravel) / (setLength * 0.37) + 31, seed: setSeed &+ 1) * 0.2
        return 0.36 + 0.64 * smoothstep(0.28, 0.78, n)
    }

    /// Coming in over the shoaling bottom toward the shore, the swell grows a little taller and a lot
    /// peakier: `shoal` scales its height, `steepen` its sharpness.
    @inline(__always) func shoal(_ z: Double) -> Double { 0.86 + 0.3 * (1 - smoothstep(30, 140, z)) }
    @inline(__always) func steepen(_ z: Double) -> Double { 1 + 1.3 * (1 - smoothstep(26, 120, z)) }

    @inline(__always)
    func wobbleAt(X: Double, z: Double) -> Double {
        let wt = (time * 0.35).truncatingRemainder(dividingBy: 1024)
        let i = Int((X * 4 + (Double(Float((z * 0.61).truncatingRemainder(dividingBy: 1024) + wt)) * 4 + 65536)).rounded(.down)) & 4095
        return Double(wobble[i])
    }

    // MARK: Update

    func update(dt: Double, land: CoastLand) {
        time += dt
        train1.turns = (train1.turns + dt * train1.omega / (2 * .pi)).truncatingRemainder(dividingBy: 1_048_576.0)
        train2.turns = (train2.turns + dt * train2.omega / (2 * .pi)).truncatingRemainder(dividingBy: 1_048_576.0)
        setTravel += dt * train1.omega / train1.k * 0.5
        for i in surges.indices where surges[i].age < 1e8 { surges[i].age += dt }
        detectImpacts(land: land)
    }

    /// The long swell's phase at a point, in turns (crests at whole turns).
    @inline(__always)
    func phase1(X: Double, z: Double) -> Double {
        let t = train1
        return (t.k * (z * t.cosA + X * t.sinA)) / (2 * .pi) + t.turns + wobbleAt(X: X, z: z) * 0.11
    }

    /// The water's height at a point, metres, and its slope toward the viewer (d height / d distance).
    func surface(X: Double, z: Double) -> (height: Double, tilt: Double, roll: Double) {
        let env = setEnvelope(z: z)
        let r = clamp(Int(cam.row(atZ: z)) - cam.horizon - 1, 0, n - 1)
        let A1 = swell * env * Double(atten1[r]) * shoal(z), A2 = windSea * Double(atten2[r])
        let s1 = steepLevel(A1 * steepen(z))
        let p1 = phase1(X: X, z: z)
        let t2 = train2
        let p2 = (t2.k * (z * t2.cosA + X * t2.sinA)) / (2 * .pi) + t2.turns
        func idx(_ p: Double) -> Int { Int(((p - p.rounded(.down)) * Double(Self.phases)).rounded(.down)) & (Self.phases - 1) }
        let i1 = s1 * Self.phases + idx(p1), i2 = idx(p2)
        let eta = Self.profiles.eta, sl = Self.profiles.slope
        let h = A1 * Double(eta[i1]) + A2 * Double(eta[i2])
        let tilt = A1 * train1.k * train1.cosA * Double(sl[i1]) + A2 * t2.k * t2.cosA * Double(sl[i2])
        let roll = A1 * train1.k * train1.sinA * Double(sl[i1]) + A2 * t2.k * t2.sinA * Double(sl[i2])
        return (h, tilt, roll)
    }

    @inline(__always)
    func steepLevel(_ A: Double) -> Int {
        clamp(Int(A * train1.k / 0.026), 0, Self.steepLevels - 1)
    }

    func detectImpacts(land: CoastLand) {
        impacts.removeAll(keepingCapacity: true)
        let W = cam.width
        for x in land.landLeft..<W where land.footY[x] >= 0 {
            let z = land.zFoot[x]
            let X = cam.worldX(Double(x) + 0.5, z: z)
            let p = phase1(X: X, z: z)
            let crest = Int(p.rounded(.down))
            defer { lastCrest[x] = crest }
            guard lastCrest[x] != Int.min, crest > lastCrest[x] else { continue }
            let env = setEnvelope(z: z)
            let jitter = Noise.hash(x / 3, crest, impactSeed)
            let e = swell * env * (0.7 + 0.6 * jitter) + windSea * 0.5
            var s = surges[x]
            if s.age > 1.2 || e > s.energy {
                s.energy = e
                s.age = 0
                s.peak = e * (0.7 + 0.9 * Noise.hash(x, crest &+ 7, impactSeed))
                surges[x] = s
            }
            impacts.append((x, e))
        }
    }

    // MARK: Draw

    /// Per-row arrays for this frame.
    func prepare() {
        let P = Float(Self.phases)
        let t1 = train1, t2 = train2
        let wt = (time * 0.35).truncatingRemainder(dividingBy: 1024)
        for r in 0..<n {
            let z = zRow[r]
            let env = setEnvelope(z: z)
            let A1 = swell * env * Double(atten1[r]) * shoal(z)
            rowA1[r] = Float(A1)
            rowA2[r] = Float(windSea * Double(atten2[r]))
            rowOff1[r] = Int32(steepLevel(A1 * steepen(z)) * Self.phases)
            rowSteep[r] = Float(A1 * t1.k)
            let p1 = t1.k * z * t1.cosA / (2 * .pi) + t1.turns
            let whole1 = p1.rounded(.down)
            rowCrest[r] = Int32(truncatingIfNeeded: Int(whole1))
            rowB1[r] = Float((p1 - whole1) * Double(P))
            rowD1[r] = Float(t1.k * t1.sinA * Double(rowMpp[r]) / (2 * .pi)) * P
            let p2 = t2.k * z * t2.cosA / (2 * .pi) + t2.turns
            rowB2[r] = Float((p2 - p2.rounded(.down)) * Double(P))
            rowD2[r] = Float(t2.k * t2.sinA * Double(rowMpp[r]) / (2 * .pi)) * P
            rowWob[r] = Float((z * 0.61).truncatingRemainder(dividingBy: 1024) + wt) * 4 + 65536
        }
        let hz = cam.horizon
        let mOn = moonGlow > 0.02
        let creep = time * 0.22
        for y in 0..<cam.height {
            let near = Double(max(0, y - hz)) / Double(cam.height - hz)
            // Far swells: lines whose spacing opens with nearness, creeping down the frame; they hand
            // over to the marched swell as it comes into its own.
            let far = 1 - smoothstep(0.1, 0.3, near)
            if far > 0, y > hz {
                let p = 2.1 * (Double(y - hz) / cam.unit).squareRoot() - creep
                let fr = p - p.rounded(.down)
                rowBand[y] = Float(far * (fr < 0.22 ? 1.7 : fr > 0.62 ? -0.9 : 0)) * Float(0.6 + 0.8 * min(1, swell * 1.6))
            } else {
                rowBand[y] = 0
            }
            chopOff[y] = Int32(Int((time * (2 + 14 * near) + Double(y) * 7.3).rounded(.down)) & 60)
            if mOn, y > hz {
                let w = moonWidth * (0.3 + Double(y - hz) * 0.022)
                moonLo[y] = Int32(clamp(Int((moonX - w).rounded(.up)), -1, cam.width))
                moonHi[y] = Int32(clamp(Int((moonX + w).rounded(.down)), -1, cam.width))
                moonInv[y] = Float(1 / max(0.5, w))
            } else {
                moonLo[y] = 1; moonHi[y] = 0
            }
        }
    }

    /// Per column, the sample at or beyond the land's waterline (−1: no land); the land never changes.
    private func footRows(_ land: CoastLand) -> UnsafeMutablePointer<Int32> {
        if let f = footR { return f }
        let f = UnsafeMutablePointer<Int32>.allocate(capacity: cam.width)
        for x in 0..<cam.width {
            var rf = -1
            let z = land.zFoot[x]
            if z.isFinite { for r in 0..<n where zRow[r] >= z { rf = r } }
            f[x] = Int32(rf)
        }
        footR = f
        return f
    }

    /// The march's state per group of four columns: the highest row filled so far (0 once it is done);
    /// the groups still marching, in order.
    private var groupTop: [Int32] = []
    /// The light of the last sample each group showed (the bottom of the next span up).
    private var groupLift: [Float] = []
    /// …and its swell phase (signed, crest at 0).
    private var groupPhase: [Int32] = []
    private var groupList: [Int32] = []
    /// The land's waterline columns by sample row: `footBucket[footBucketStart[r] ..< footBucketStart[r + 1]]`,
    /// each `x | leaves << 16` (leaves: its group's sea is wholly hidden from here on).
    private var footBucketStart: [Int32] = []
    private var footBucket: [Int32] = []
    /// The shade's fixed part per screen row and chop column: the water's base light, the chop, the
    /// ordered dither (the chop scrolls in steps of four, so the dither stays put on screen).
    private var baked: UnsafeMutablePointer<Float>?

    private func buildFootBuckets(_ land: CoastLand, footR: UnsafeMutablePointer<Int32>) {
        let W = cam.width
        var lists = [[Int32]](repeating: [], count: n + 1)
        let groups = (W + 3) / 4
        for g in 0..<groups {
            let cols = (g * 4)..<min(W, g * 4 + 4)
            let feet = cols.map { Int(footR[$0]) }
            let hides = cols.allSatisfy { land.hidesBeyond[$0] } && feet.allSatisfy { $0 >= 0 }
            let last = feet.min() ?? -1
            var marked = false
            for (k, x) in cols.enumerated() where feet[k] >= 0 {
                let leaves = hides && !marked && feet[k] == last
                if leaves { marked = true }
                lists[feet[k]].append(Int32(x | (leaves ? 1 << 16 : 0)))
            }
        }
        footBucketStart = [Int32](repeating: 0, count: n + 2)
        footBucket = []
        for r in 0...n {
            footBucketStart[r] = Int32(footBucket.count)
            // Waterlines first, then the leaving (so a group records all its columns before it goes).
            footBucket += lists[r].filter { $0 >> 16 == 0 } + lists[r].filter { $0 >> 16 != 0 }
        }
        footBucketStart[n + 1] = Int32(footBucket.count)
    }

    private func bake() -> UnsafeMutablePointer<Float> {
        if let b = baked { return b }
        let H = cam.height
        let b = UnsafeMutablePointer<Float>.allocate(capacity: H * 64)
        for y in 0..<H {
            for u in 0..<64 {
                // The chop: strong far out (it breaks the far swells' lines into dashes), slight near, so
                // near water is flat bands with the dither only where two bands meet.
                let near = Float(max(0, y - cam.horizon)) / Float(H - cam.horizon)
                let cw: Float = 0.24 + 0.8 * max(0, 1 - near * 4)
                b[y * 64 + u] = shadeBase[y] + 8.2 + chop[((y & 31) << 6) | u] * cw + Self.bayerP[((y & 3) << 2) | (u & 3)] * 0.6
            }
        }
        baked = b
        return b
    }

    func draw(into f: CoastFrame, land: CoastLand) {
        prepare()
        let footR = footRows(land)
        let baked = bake()
        let W = cam.width, H = cam.height, hz = cam.horizon
        let cxF = Float(cam.cx)
        let dst = f.ink
        let k1 = Float(train1.k * train1.cosA), k2 = Float(train2.k * train2.cosA)
        let wc = Float(whitecaps)
        let tiltGain: Float = 38, slopeCap: Float = 3.2
        let mask = Self.phases - 1
        let mg = Float(moonGlow), mx = Float(moonX)
        let eta = Self.etaP, slope = Self.slopeP
        let wob = wobble, chop = self.chop
        let co = chopOff, mlo = moonLo, mhi = moonHi, minv = moonInv, band = rowBand
        let wobAmp: Float = 0.11 * Float(Self.phases)
        let inkTab = Self.inkTabP
        let sFoam = slowFoam, sMargin = slowMargin
        let capTab = caps
        let lipW = 26, faceW = 64
        let groups = (W + 3) / 4
        if groupTop.count != groups {
            groupTop = [Int32](repeating: 0, count: groups)
            groupLift = [Float](repeating: 0, count: groups)
            groupPhase = [Int32](repeating: 0, count: groups)
            groupList = [Int32](repeating: 0, count: groups)
            buildFootBuckets(land, footR: footR)
        }
        // Near the horizon a sample serves eight columns, nearer four: the swell changes over metres,
        // and four pixels near the viewer are a few centimetres (every pixel is still shaded on its own).
        let wideBelow = hz + Int(Double(H - hz) * 0.55)
        // The march, row-major: from the nearest sample row out to the horizon, each group of columns
        // keeps the highest row it has filled, and a sample shows only where it rises above that (a nearer
        // crest hides the trough behind it). Groups leave the march once filled to the horizon, or once past
        // the waterline of land that hides all the sea beyond it.
        groupTop.withUnsafeMutableBufferPointer { top in
        groupLift.withUnsafeMutableBufferPointer { gLift in
        groupPhase.withUnsafeMutableBufferPointer { gPhase in
        groupList.withUnsafeMutableBufferPointer { list in
        footBucketStart.withUnsafeBufferPointer { bStart in
        footBucket.withUnsafeBufferPointer { bucket in
            for g in 0..<groups { top[g] = Int32(H); list[g] = Int32(g); gLift[g] = -1e9; gPhase[g] = Int32.min }
            var active = groups
            var compact = false
            var r = n - 1
            while r >= 0, active > 0 {
                // The land's waterlines at this row: the sea in front of them ends here.
                var k = Int(bStart[r])
                let kEnd = Int(bStart[r + 1])
                while k < kEnd {
                    let c = Int(bucket[k])
                    let x = c & 0xFFFF
                    seaTop[x] = Int(top[x >> 2])
                    if c >> 16 != 0 { top[x >> 2] = 0; compact = true }
                    k &+= 1
                }
                if compact {
                    var w = 0
                    for j in 0..<active where top[Int(list[j])] > Int32(hz + 1) {
                        list[w] = list[j]
                        w &+= 1
                    }
                    active = w
                    compact = false
                }
                // Near the viewer only some sample rows are marched (`rowKeep`): a span simply runs down
                // to the nearer sample.
                if rowKeep[r] == 0 {
                    r -= 1
                    continue
                }
                let A1 = rowA1[r], A2 = rowA2[r], B1 = rowB1[r] + 8192, D1 = rowD1[r]
                let B2 = rowB2[r] + 8192, D2 = rowD2[r], WO = rowWob[r], M4 = rowMpp[r] * 4
                let O1 = Int(rowOff1[r]), Y0 = rowY0[r], PXM = rowPxm[r]
                let st = rowSteep[r], mpp = rowMpp[r], crestR = Int(rowCrest[r])
                let lip1 = Int(rowLip1[r]), shoulder1 = Int(rowShoulder1[r]), lip2 = Int(rowLip2[r])
                let wide = Int(Y0) < wideBelow
                let shift = wide ? 3 : 2
                let span = 1 << shift
                var cached = -1
                var ys = 0, i1 = 0, o1 = 0, i2 = 0
                var p1: Float = 0, xcS: Float = 0
                var shaded = false
                var foamCrest = 0
                var sTop = 0, turn = 0
                var lift: Float = 0
                var j = 0
                while j < active {
                    let g = Int(list[j])
                    j &+= 1
                    let t = Int(top[g])
                    let x0 = g &<< 2
                    let sg = x0 >> shift
                    if sg != cached {
                        cached = sg
                        xcS = Float(sg &<< shift) + Float(span) * 0.5 - cxF
                        let wi = Int(xcS * M4 + WO) & 4095
                        p1 = B1 + D1 * xcS + wob[wi] * wobAmp
                        i1 = Int(p1) & mask
                        i2 = Int(B2 + D2 * xcS) & mask
                        o1 = O1 &+ i1
                        let h = A1 * eta[o1] + A2 * eta[i2]
                        ys = Int(Y0 - h * PXM)
                        shaded = false
                    }
                    guard ys < t else { continue }
                    if !shaded {
                        shaded = true
                        let tilt = A1 * k1 * slope[o1] + A2 * k2 * slope[i2]
                        // The crest's lip: just round phase 0.
                        let dc = min(i1, Self.phases &- i1)
                        // A slope facing the light lifts the water at most to its lightest blue; only
                        // the crest's lip (and the moon) reach the pale inks, so a steep near swell is
                        // never a slab of glint.
                        lift = min(slopeCap, -tilt * tiltGain)
                        // A pale lip right on the crest, a paler shoulder round it.
                        if dc < shoulder1 { lift += 1.5 * min(1, A1 * 2.5) * Float(shoulder1 &- dc) / Float(shoulder1) }
                        if dc < lip1 { lift += 2.0 * min(1, A1 * 2.2) }
                        // The wind sea's crests too: thinner lines between the swells.
                        let dc2 = min(i2, Self.phases &- i2)
                        if dc2 < lip2 { lift += 1.5 * min(1, A2 * 5) * Float(lip2 &- dc2) / Float(lip2) }
                        sTop = i1 < 512 ? i1 : i1 &- Self.phases
                        turn = crestR &+ (Int(p1) >> 10) &- 8
                    }
                    let y0v = max(ys, hz + 1)
                    guard y0v < t else { continue }
                    let x1 = min(W, x0 &+ 4)
                    let lo = Int(mlo[y0v]), hi = Int(mhi[y0v])
                    // A span is the stretch of water this sample shows down to the nearer one below it:
                    // its light runs from this sample's down to that one's (a crest's pale lip into the dark
                    // face under it), and a whitecap's foam keeps to its top rows.
                    let below = gLift[g]
                    let rows = t &- ys
                    let dLift = rows > 1 && below > -1e8 ? (below - lift) / Float(rows) : 0
                    var liftY = lift + dLift * Float(y0v &- ys)
                    // The swell's phase runs down the span too (signed, crest at 0, the front face
                    // negative): a whitecap is white at the crest and lacy down its front face, wherever
                    // that falls on screen.
                    let sBelow = Int(gPhase[g])
                    var delta = 0
                    if sBelow != Int(Int32.min) { delta = ((sBelow &- sTop &+ 1536) & mask) &- 512 }
                    let sBot = sTop &+ delta
                    var foamRows = 0
                    if st > 0.03, wc > 0, max(sTop, sBot) > -faceW, min(sTop, sBot) < lipW {
                        let crest = turn &+ (sTop < 0 ? 1 : 0)
                        let along = Double(xcS * mpp) / 3.2 + Double(crest) * 17.31
                        if capTab[Int(along * 8) & 4095] < wc * min(1, (st - 0.03) * 22) * 1.35 {
                            foamRows = 1
                            foamCrest = crest
                        }
                    }
                    if foamRows == 0 && (x1 <= lo || x0 > hi) {
                        // The common case, kept lean: four pixels a row, the shade's fixed part baked.
                        var y = y0v
                        while y < t {
                            let b = y &* 64 &+ ((x0 &+ Int(co[y])) & 63)
                            var i = y &* W &+ x0
                            let ly = liftY + band[y]
                            for c in 0..<(x1 &- x0) {
                                dst[i] = inkTab[min(Int(max(0, baked[b &+ c] + ly)), 23)]
                                i &+= 1
                            }
                            liftY += dLift
                            y &+= 1
                        }
                    } else {
                        // Foam or the moon: row by row, the per-pixel work only on the rows that need it.
                        let dS = rows > 0 ? Float(delta) / Float(rows) : 0
                        let cnt = x1 &- x0
                        // Per column: whether the whitecap reaches it and how far inside its patch it lies
                        // (the patch's own edge, per column, so a whitecap is never a block).
                        var anyFoam = false
                        for c in 0..<cnt {
                            var pxFoam = foamRows > 0
                            var margin: Float = 0
                            if pxFoam {
                                let along = Double((Float(x0 &+ c) + 0.5 - cxF) * mpp) / 3.2 + Double(foamCrest) * 17.31
                                margin = wc * min(1, (st - 0.03) * 22) - capTab[Int(along * 8) & 4095]
                                pxFoam = margin > -0.07
                            }
                            sMargin[c] = margin
                            sFoam[c] = pxFoam ? 1 : 0
                            anyFoam = anyFoam || pxFoam
                        }
                        let moonAny = x1 > lo && x0 <= hi
                        let fLo = Float(-faceW), fHi = Float(lipW)
                        var y = y0v
                        var ly = lift + dLift * Float(y0v &- ys)
                        var sy = Float(sTop) + dS * Float(y0v &- ys)
                        while y < t {
                            let ph = sy
                            sy += dS
                            let rowLy = ly
                            ly += dLift
                            let cy = Int(co[y]), bandY = band[y]
                            let bRow = baked + (y &* 64)
                            let i0 = y &* W &+ x0
                            if !moonAny && !(anyFoam && ph > fLo && ph < fHi) {
                                // No foam on this row and no moon: the lean body.
                                for c in 0..<cnt {
                                    dst[i0 &+ c] = inkTab[min(Int(max(0, bRow[(x0 &+ c &+ cy) & 63] + rowLy + bandY)), 23)]
                                }
                                y &+= 1
                                continue
                            }
                            for c in 0..<cnt {
                                let px = x0 &+ c
                                let u = (px &+ cy) & 63
                                var v = bRow[u] + rowLy + bandY
                                var ink: UInt8 = 0
                                var wet = true
                                if sFoam[c] != 0, ph > fLo, ph < fHi {
                                    var hh = UInt64(bitPattern: Int64(px &* 7919 &+ y &* 104_729 &+ foamCrest &* 31))
                                    hh = (hh ^ (hh >> 29)) &* 0xBF58_476D_1CE4_E5B9
                                    let roll = Float((hh >> 40) & 0xFF) / 256
                                    let a = abs(ph)
                                    // Solid right at the crest, lace round it, thinning down the face, and
                                    // fraying out at the patch's ends.
                                    let edge = min(1, max(0, sMargin[c] * 14 + 0.5 + (roll - 0.5) * 0.9))
                                    let p: Float = (a < 7 ? 0.9 : ph >= 0 ? 0.55 * (1 - ph / Float(lipW))
                                        : 0.55 * (1 - a / Float(faceW))) * edge
                                    if roll < p {
                                        ink = a < 7 && roll < 0.7 ? CoastInk.foam : roll < p * 0.45 ? CoastInk.foamDim : CoastInk.crest
                                        wet = false
                                    }
                                }
                                if wet {
                                    if px >= lo && px <= hi {
                                        let ch = chop[((y & 31) << 6) | u]
                                        let dx = abs(Float(px) - mx)
                                        // A sheen, and glitter where the chop's facets catch it.
                                        v += mg * max(0, 1 - dx * minv[y]) * (1.5 + max(0, ch - 0.1) * 9)
                                    }
                                    ink = inkTab[min(Int(max(0, v)), 23)]
                                }
                                dst[i0 &+ c] = ink
                            }
                            y &+= 1
                        }
                    }
                    gLift[g] = lift
                    gPhase[g] = Int32(sTop)
                    top[g] = Int32(y0v)
                    if y0v <= hz + 1 { compact = true }
                }
                r -= 1
            }
            // Columns whose land's waterline the march never reached (it filled to the horizon first).
            for x in 0..<W where Int(footR[x]) <= r { seaTop[x] = Int(top[x >> 2]) }
        }
        }
        }
        }
        }
        }
    }

    /// The white water on the rocks: surging up the face from the waterline, then draining in streaks;
    /// and the lace it leaves on the water at the foot.
    func drawSurf(into f: CoastFrame, land: CoastLand) {
        let W = cam.width, H = cam.height, u = cam.unit
        let dst = f.ink
        for x in land.landLeft..<W where land.footY[x] >= 0 {
            let s = surges[x]
            guard s.age < 7 else { continue }
            let water = seaTop[x]
            guard water > 0, water <= H else { continue }
            let pm = cam.pxPerMeter(atZ: land.zFoot[x])
            let rise = 0.55, drain = 2.6
            let hNow: Double
            if s.age < rise { hNow = s.peak * sin(.pi / 2 * s.age / rise) }
            else { hNow = s.peak * pow(max(0, 1 - (s.age - rise) / drain), 1.6) }
            let hashX = Noise.hash(x, 11, impactSeed)
            // A ragged top that wanders smoothly along the rock, not column by column.
            let rag = 0.6 + 0.8 * Noise.smooth(Double(x) / (3.5 * u) + s.peak * 37, seed: impactSeed &+ 1)
            let peakPx = Int(s.peak * pm * rag), nowPx = Int(hNow * pm * rag)
            let age = s.age
            // The surge itself: bright while it climbs, greying and opening into lace as it falls.
            if nowPx > 0 {
                for dy in 0..<min(nowPx, water) {
                    let y = water - 1 - dy
                    let i = y * W + x
                    guard land.ink[i] != CoastLand.empty else { continue }
                    let lace = Noise.hash(x, y, impactSeed &+ 3)
                    let open = age < rise ? 0.0 : min(0.85, (age - rise) / drain)
                    if lace < open * 0.9 { continue }
                    let fromTop = nowPx - dy
                    if age < rise + 0.35 || fromTop <= max(1, Int(u)) { dst[i] = lace > 0.3 ? CoastInk.foam : CoastInk.foamDim }
                    else { dst[i] = lace > 0.75 ? CoastInk.foam : CoastInk.foamDim }
                }
            }
            // A few runnels draining back down the rock above it.
            if age >= rise, peakPx > nowPx, hashX > 0.86 {
                let keep = 1 - (age - rise) / 3.5
                guard keep > 0 else { continue }
                for dy in nowPx..<min(peakPx, water) {
                    let y = water - 1 - dy
                    guard y >= 0 else { continue }
                    let i = y * W + x
                    guard land.ink[i] != CoastLand.empty else { continue }
                    if Noise.hash(x, y / max(1, Int(2 * u)), impactSeed &+ 5) < keep * 0.8 { dst[i] = CoastInk.foamDim }
                }
            }
            // Lace on the water at the foot.
            if s.age > 0.3 {
                let fade = 1 - (s.age - 0.3) / 6.5
                let rows = Int((0.35 + 1.2 * (s.age - 0.3)) * pm * 0.5 * min(1, s.energy * 2))
                for dy in 0..<min(rows, H - water) {
                    let y = water + dy
                    let i = y * W + x
                    let c = dst[i]
                    guard c >= CoastInk.sea0, c <= CoastInk.crest else { continue }
                    let lace = Noise.hash(x / max(1, Int(2 * u)), Int(Double(y) / max(1, u)) &+ Int(s.age * 3), impactSeed &+ 9)
                    if lace < fade * 0.42 * (1 - Double(dy) / Double(max(1, rows))) {
                        dst[i] = lace < fade * 0.12 ? CoastInk.foamDim : CoastInk.crest
                    }
                }
            }
        }
    }
}
