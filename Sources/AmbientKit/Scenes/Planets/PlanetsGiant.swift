import Foundation

// The giant: a banded, ringed planet seen a little from above, turning. Its bands are a map in
// longitude × latitude (tangerine and rose belts, cream and gold zones, plum poles, a great red spot,
// white ovals) that each latitude zone scrolls at its own speed, so the storms slide past one another and
// the face is never the same twice. The rings are a texture in radius × angle that turns faster inside
// than out (Kepler), with dithered translucency for the faint rings and gaps.
//
// Geometry is fixed for the scene's life, so every pixel the planet or its rings cover is found once:
// its map row and column, its ring bin, its surface normal or ring point. Only the light moves (the
// scene swings the sun slowly, so the terminator, the rings' shadow on the bands and the giant's shadow
// on the rings creep over minutes); the shading is re-found a twelfth of the pixels a frame, interleaved,
// so it costs a little every frame and never all at once.
//
// Frames: the "roll frame" is the screen turned by `roll` (the tilt of the rings on screen), X right, Y
// up, Z toward the viewer. The north axis is n = (0, cos B, sin B): we see the planet from B above its
// ring plane. Ring point P(r, θ) = r (cos θ, −sin θ sin B, sin θ cos B); θ in (0, π) is the near half.

struct PlanetsVec3 {
    var x: Double, y: Double, z: Double
    init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
    @inline(__always) func dot(_ o: PlanetsVec3) -> Double { x * o.x + y * o.y + z * o.z }
    @inline(__always) static func + (a: PlanetsVec3, b: PlanetsVec3) -> PlanetsVec3 { PlanetsVec3(a.x + b.x, a.y + b.y, a.z + b.z) }
    @inline(__always) static func - (a: PlanetsVec3, b: PlanetsVec3) -> PlanetsVec3 { PlanetsVec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    @inline(__always) static func * (a: PlanetsVec3, k: Double) -> PlanetsVec3 { PlanetsVec3(a.x * k, a.y * k, a.z * k) }
    var length: Double { (x * x + y * y + z * z).squareRoot() }
}

/// What a planet pixel is.
enum PlanetsPixel {
    static let disc: UInt8 = 1        // the giant's face shows here
    static let ring: UInt8 = 2        // a ring covers here (in front of the face, or over space)
    static let limb: UInt8 = 4        // the face's outermost pixel
    static let veil: UInt8 = 8        // a faint ring: it tints the face behind it, or shows dim over space
    static let anyRing: UInt8 = 10
}

final class PlanetsGiant {
    // MARK: Materials

    /// The band map's materials, each a ramp of five inks: night, dusk, mid, lit, highlight.
    enum Mat {
        static let cream: UInt8 = 0
        static let tangerine: UInt8 = 1
        static let rose: UInt8 = 2
        static let plum: UInt8 = 3
        static let gold: UInt8 = 4
        static let storm: UInt8 = 5
        static let spot: UInt8 = 6
        static let count = 7
    }

    static let ramp: [UInt8] = {
        typealias I = PlanetsInk
        return [
            I.night1, I.duskMauve, I.creamMid, I.creamLit, I.creamHi,     // cream
            I.night0, I.duskPlum, I.tanMid, I.tanLit, I.tanHi,             // tangerine
            I.night0, I.duskPlum, I.roseMid, I.roseLit, I.roseHi,          // rose
            I.night0, I.duskViolet, I.plumMid, I.plumLit, I.plumHi,        // plum
            I.night1, I.duskMauve, I.goldMid, I.goldLit, I.goldHi,         // gold
            I.night1, I.duskMauve, I.stormMid, I.stormLit, I.white,        // storm white
            I.night0, I.duskPlum, I.spotMid, I.spotLit, I.spotHi,          // the red spot
        ]
    }()

    /// The rings' materials, each five inks: in the giant's shadow (a dark violet, not black), dim, mid,
    /// lit, high.
    enum RingMat {
        static let lilac: UInt8 = 0
        static let rose: UInt8 = 1
        static let teal: UInt8 = 2
        static let pale: UInt8 = 3
        static let glint: UInt8 = 4
    }

    static let ringRamp: [UInt8] = {
        typealias I = PlanetsInk
        return [
            I.duskViolet, I.lilacDim, I.lilacMid, I.lilacLit, I.lilacHi,
            I.duskViolet, I.rRoseDim, I.rRoseMid, I.rRoseLit, I.rRoseHi,
            I.night1, I.tealDim, I.tealMid, I.tealLit, I.tealHi,
            I.duskViolet, I.paleDim, I.paleMid, I.paleLit, I.paleHi,
            I.duskViolet, I.paleLit, I.lilacHi, I.white, I.white,
        ]
    }()

    /// The bands, north to south: the latitude each ends at (degrees), its material, its streaks' material,
    /// how far its edge festoons reach (degrees), and its turn speed (× the planet's).
    struct Band {
        let to: Double
        let mat: UInt8
        let streak: UInt8
        let festoon: Double
        let speed: Double
    }

    static let bands: [Band] = [
        Band(to: 64, mat: Mat.plum, streak: Mat.rose, festoon: 2.5, speed: 0.93),
        Band(to: 55, mat: Mat.rose, streak: Mat.plum, festoon: 2.5, speed: 1.02),
        Band(to: 47, mat: Mat.cream, streak: Mat.gold, festoon: 2.5, speed: 0.97),
        Band(to: 35, mat: Mat.tangerine, streak: Mat.rose, festoon: 3, speed: 1.05),
        Band(to: 24, mat: Mat.gold, streak: Mat.cream, festoon: 3, speed: 0.95),
        Band(to: 14, mat: Mat.rose, streak: Mat.tangerine, festoon: 4, speed: 1.08),
        Band(to: -7, mat: Mat.cream, streak: Mat.gold, festoon: 5, speed: 1.16),
        Band(to: -17, mat: Mat.tangerine, streak: Mat.spot, festoon: 4, speed: 1.06),
        Band(to: -33, mat: Mat.gold, streak: Mat.cream, festoon: 2, speed: 0.9),
        Band(to: -41, mat: Mat.rose, streak: Mat.plum, festoon: 2.5, speed: 1.0),
        Band(to: -51, mat: Mat.cream, streak: Mat.gold, festoon: 2.5, speed: 0.96),
        Band(to: -59, mat: Mat.tangerine, streak: Mat.rose, festoon: 2, speed: 1.03),
        Band(to: -91, mat: Mat.plum, streak: Mat.rose, festoon: 2, speed: 0.92),
    ]

    /// The rings, inside to out, in the giant's radii: where each ringlet ends, its material, its
    /// opacity (dithered), and a fine ringlet stripe's material (or the same for none).
    struct Ringlet {
        let to: Double
        let mat: UInt8
        let opacity: Double
        let stripe: UInt8
        var bright = 0.0
    }

    static let ringInner = 1.27
    static let ringlets: [Ringlet] = [
        Ringlet(to: 1.47, mat: RingMat.lilac, opacity: 0.4, stripe: RingMat.lilac, bright: -0.6), // the faint C ring
        Ringlet(to: 1.51, mat: RingMat.pale, opacity: 0.1, stripe: RingMat.pale),
        Ringlet(to: 1.63, mat: RingMat.lilac, opacity: 0.9, stripe: RingMat.pale, bright: 0.2),
        Ringlet(to: 1.77, mat: RingMat.rose, opacity: 1, stripe: RingMat.lilac, bright: 0.45),
        Ringlet(to: 1.90, mat: RingMat.pale, opacity: 1, stripe: RingMat.lilac, bright: 0.3),
        Ringlet(to: 1.97, mat: RingMat.pale, opacity: 0.12, stripe: RingMat.pale),                 // the dark gap
        Ringlet(to: 2.12, mat: RingMat.teal, opacity: 0.85, stripe: RingMat.lilac, bright: 0.1),
        Ringlet(to: 2.145, mat: RingMat.teal, opacity: 0.12, stripe: RingMat.teal),                // a thin gap
        Ringlet(to: 2.21, mat: RingMat.teal, opacity: 0.8, stripe: RingMat.teal, bright: -0.1),
        Ringlet(to: 2.27, mat: RingMat.pale, opacity: 0, stripe: RingMat.pale),
        Ringlet(to: 2.30, mat: RingMat.rose, opacity: 0.6, stripe: RingMat.rose, bright: 0.3),     // a thin outer ring
    ]
    static var ringOuter: Double { ringlets.last!.to }

    // MARK: Geometry

    let width: Int
    let height: Int
    let center: Vec2
    let radius: Double
    /// The rings' tilt on screen (radians, counter-clockwise).
    let roll: Double
    let cosRoll: Double, sinRoll: Double
    /// How far above the ring plane we look (radians).
    let opening: Double
    let sinB: Double, cosB: Double
    /// The north axis, in the roll frame.
    let axis: PlanetsVec3

    // MARK: The band map

    let lonN: Int
    let lonShift: Int
    let lonMask: Int
    let latN: Int
    /// Materials, latN rows (north first) × lonN columns. `map` is what shows; `baseMap` the bands and
    /// the long-lived storms, so a passing storm can be painted in and taken away.
    let baseMap: UnsafeMutablePointer<UInt8>
    let map: UnsafeMutablePointer<UInt8>
    /// Each row's zone (its band, unwarped), and each zone's turn so far, in columns.
    let rowZone: [Int]
    var zoneTurn: [Double]
    /// Each row's scroll this frame, in columns.
    let rowScroll: UnsafeMutablePointer<Int32>
    /// The planet's turn speed, in columns a second.
    let spin: Double

    // MARK: The ring texture

    static let thetaBins = 512
    static let thetaMask = 511
    let ringBins: Int
    let ringOpacity: [Double]
    /// Each bin's brightness step up or down from the rings' light.
    let ringBright: [Double]
    /// Materials, ringBins rows (inside out) × thetaBins columns.
    let ringTex: UnsafeMutablePointer<UInt8>
    var ringTurn: [Double]
    let ringSpin: [Double]
    let ringOff: UnsafeMutablePointer<Int32>

    // MARK: The pixels it covers

    let n: Int
    let pIdx: UnsafeMutablePointer<Int32>
    let pX: UnsafeMutablePointer<Int16>
    let pY: UnsafeMutablePointer<Int16>
    let pFlag: UnsafeMutablePointer<UInt8>
    let pLat: UnsafeMutablePointer<UInt16>
    let pLon: UnsafeMutablePointer<UInt16>
    let pRB: UnsafeMutablePointer<UInt16>
    let pTB: UnsafeMutablePointer<UInt16>
    /// The face's normal (disc pixels), in the roll frame.
    let pN: UnsafeMutablePointer<Float>
    /// The ring point, in giant radii (ring pixels), in the roll frame.
    let pP: UnsafeMutablePointer<Float>
    let pShade: UnsafeMutablePointer<UInt8>
    let pRingShade: UnsafeMutablePointer<UInt8>
    /// How near the north auroral oval a face pixel is, 0 (not at all) … 255.
    let pAur: UnsafeMutablePointer<UInt8>
    /// Every canvas pixel: its planet pixel's index + 1, or 0 for none.
    let lookup: UnsafeMutablePointer<Int32>

    // MARK: Light and the sweep

    /// The direction to the sun, in the roll frame.
    private(set) var light = PlanetsVec3(-0.8, 0.3, 0.5)
    static let slices = 12
    private var sweepNext = 0
    private var primed = false

    // MARK: Per-frame extras the scene hands in

    /// Moon shadows on the face this frame: screen centre and radius.
    var shadowCount = 0
    var shadowX = [Double](repeating: 0, count: 4)
    var shadowY = [Double](repeating: 0, count: 4)
    var shadowR = [Double](repeating: 0, count: 4)
    /// The aurora's strength (0 … 1) and its curtains' drift.
    var aurora = 0.0
    private var auroraA = 0.0
    private var auroraB = 0.0
    let curtainA: [Float]
    let curtainB: [Float]

    /// Light running round a ringlet from a click: the ring bin, where it began, how far it has gone.
    struct Wave {
        var bin: Int
        var start: Double
        var age = 0.0
        static let life = 4.5
        static let speed = 46.0 // bins a second
    }
    static let waveCap = 6
    var waves: [Wave] = []

    // MARK: Storms that come and go

    /// A white storm erupting in a zone: it swells, holds, and is sheared away.
    struct Eruption {
        let col: Int
        let row: Int
        var age = 0.0
        let life: Double
        var drawnSize = -1
    }
    var eruptions: [Eruption] = []

    init(size: PixelSize, center: Vec2, radius: Double, roll: Double, opening: Double, seed: UInt64) {
        width = size.width
        height = size.height
        self.center = center
        self.radius = max(2, radius)
        self.roll = roll
        cosRoll = cos(roll)
        sinRoll = sin(roll)
        self.opening = opening
        sinB = sin(opening)
        cosB = cos(opening)
        axis = PlanetsVec3(0, cos(opening), sin(opening))
        var dice = PlanetsDice(seed: seed ^ 0x9_1A_4E7)

        // The map: about a column a pixel across the middle of the face.
        let r = self.radius
        lonN = r > 150 ? 1024 : r > 70 ? 512 : 256
        lonShift = lonN == 1024 ? 10 : lonN == 512 ? 9 : 8
        lonMask = lonN - 1
        latN = lonN / 2
        baseMap = .allocate(capacity: lonN * latN)
        map = .allocate(capacity: lonN * latN)
        rowScroll = .allocate(capacity: latN)
        rowScroll.initialize(repeating: 0, count: latN)
        var zones = [Int](repeating: 0, count: latN)
        for row in 0..<latN {
            let lat = 90 - (Double(row) + 0.5) / Double(latN) * 180
            zones[row] = Self.bands.firstIndex { lat > $0.to } ?? Self.bands.count - 1
        }
        rowZone = zones
        let columns = lonN
        zoneTurn = Self.bands.map { _ in dice.range(0, Double(columns)) }
        // A full turn in about nine minutes.
        spin = Double(lonN) / 540
        // The rings.
        let span = Self.ringOuter - Self.ringInner
        let bins = max(8, Int((span * r).rounded(.up)) + 1)
        ringBins = bins
        var opacity = [Double](repeating: 0, count: ringBins)
        var ringMats = [UInt8](repeating: 0, count: ringBins)
        var stripes = [UInt8](repeating: 0, count: ringBins)
        var brights = [Double](repeating: 0, count: ringBins)
        for b in 0..<ringBins {
            let rr = Self.ringInner + (Double(b) + 0.5) / Double(ringBins) * span
            let l = Self.ringlets.first { rr < $0.to } ?? Self.ringlets[Self.ringlets.count - 1]
            opacity[b] = l.opacity
            ringMats[b] = l.mat
            stripes[b] = l.stripe
            brights[b] = l.bright
        }
        ringOpacity = opacity
        ringBright = brights
        ringTex = .allocate(capacity: ringBins * Self.thetaBins)
        ringTurn = (0..<bins).map { _ in dice.range(0, Double(Self.thetaBins)) }
        // Kepler: a turn in six minutes at the inner edge, slower outward as r^-1.5.
        ringSpin = (0..<bins).map { b in
            let rr = Self.ringInner + (Double(b) + 0.5) / Double(bins) * span
            return Double(Self.thetaBins) / 360 * pow(Self.ringInner / rr, 1.5)
        }
        ringOff = .allocate(capacity: ringBins)
        ringOff.initialize(repeating: 0, count: ringBins)

        // The aurora's curtains: two rows of noise around the pole, drifting against each other.
        let cs = dice.next()
        curtainA = (0..<columns).map { i in Float(Self.loopNoise(Double(i) / Double(columns), cells: 23, seed: cs)) }
        curtainB = (0..<columns).map { i in Float(Self.loopNoise(Double(i) / Double(columns), cells: 37, seed: cs &+ 1)) }

        // The pixels.
        let pixels = Self.survey(size: size, center: center, radius: r, cosRoll: cos(roll), sinRoll: sin(roll),
                                 sinB: sin(opening), cosB: cos(opening), lonN: lonN, latN: latN,
                                 ringBins: ringBins, opacity: opacity)
        n = pixels.count
        let cap = max(1, n)
        pIdx = .allocate(capacity: cap); pX = .allocate(capacity: cap); pY = .allocate(capacity: cap)
        pFlag = .allocate(capacity: cap); pLat = .allocate(capacity: cap); pLon = .allocate(capacity: cap)
        pRB = .allocate(capacity: cap); pTB = .allocate(capacity: cap)
        pN = .allocate(capacity: cap * 3); pP = .allocate(capacity: cap * 3)
        pShade = .allocate(capacity: cap); pRingShade = .allocate(capacity: cap); pAur = .allocate(capacity: cap)
        lookup = .allocate(capacity: max(1, size.count))
        lookup.initialize(repeating: 0, count: max(1, size.count))
        for (i, p) in pixels.enumerated() {
            pIdx[i] = Int32(p.y * size.width + p.x)
            pX[i] = Int16(clamping: p.x)
            pY[i] = Int16(clamping: p.y)
            pFlag[i] = p.flag
            pLat[i] = p.lat; pLon[i] = p.lon; pRB[i] = p.rb; pTB[i] = p.tb
            pN[i * 3] = p.n.0; pN[i * 3 + 1] = p.n.1; pN[i * 3 + 2] = p.n.2
            pP[i * 3] = p.p.0; pP[i * 3 + 1] = p.p.1; pP[i * 3 + 2] = p.p.2
            pShade[i] = 3
            pRingShade[i] = 2
            pAur[i] = p.aur
            lookup[p.y * size.width + p.x] = Int32(i + 1)
        }
        paintMap(seed: dice.next())
        map.update(from: baseMap, count: lonN * latN)
        paintRings(mats: ringMats, stripes: stripes, seed: dice.next())
    }

    deinit {
        baseMap.deallocate(); map.deallocate(); rowScroll.deallocate()
        ringTex.deallocate(); ringOff.deallocate()
        pIdx.deallocate(); pX.deallocate(); pY.deallocate(); pFlag.deallocate()
        pLat.deallocate(); pLon.deallocate(); pRB.deallocate(); pTB.deallocate()
        pN.deallocate(); pP.deallocate(); pShade.deallocate(); pRingShade.deallocate(); pAur.deallocate()
        lookup.deallocate()
    }

    /// 1-D noise that loops: value noise over `cells` cells round a circle, smoothed, in [0, 1].
    static func loopNoise(_ f: Double, cells: Int, seed: UInt64) -> Double {
        let x = f * Double(cells)
        let i = Int(x.rounded(.down)), t = x - x.rounded(.down)
        let a = PlanetsHash.unit(PlanetsHash.word(((i % cells) + cells) % cells, 0, seed))
        let b = PlanetsHash.unit(PlanetsHash.word((((i + 1) % cells) + cells) % cells, 0, seed))
        let s = t * t * (3 - 2 * t)
        return a + (b - a) * s
    }

    // MARK: Survey

    struct Surveyed {
        var x: Int, y: Int, flag: UInt8
        var lat: UInt16 = 0, lon: UInt16 = 0, rb: UInt16 = 0, tb: UInt16 = 0
        var n: (Float, Float, Float) = (0, 0, 0)
        var p: (Float, Float, Float) = (0, 0, 0)
        var aur: UInt8 = 0
    }

    /// Every canvas pixel the face or a ring covers, and what it is there.
    static func survey(size: PixelSize, center: Vec2, radius r: Double, cosRoll: Double, sinRoll: Double,
                       sinB: Double, cosB: Double, lonN: Int, latN: Int, ringBins: Int,
                       opacity: [Double]) -> [Surveyed] {
        let outer = ringOuter * r, inner = ringInner * r, span = ringOuter - ringInner
        let reach = outer + 2
        let x0 = max(0, ifloor(center.x - reach)), x1 = min(size.width - 1, ifloor(center.x + reach))
        let y0 = max(0, ifloor(center.y - reach)), y1 = min(size.height - 1, ifloor(center.y + reach))
        guard x0 <= x1, y0 <= y1 else { return [] }
        var out: [Surveyed] = []
        out.reserveCapacity((x1 - x0 + 1) * (y1 - y0 + 1) / 2)
        let r2 = r * r, limb2 = max(0, r - 1.1) * max(0, r - 1.1)
        let sinBSafe = max(0.05, sinB)
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = Double(x) + 0.5 - center.x, dy = Double(y) + 0.5 - center.y
                // Into the roll frame (Yd is down).
                let X = dx * cosRoll - dy * sinRoll
                let Yd = dx * sinRoll + dy * cosRoll
                let d2 = X * X + Yd * Yd
                let onDisc = d2 <= r2
                // The ring plane through this pixel.
                let w = Yd / sinBSafe
                let rr = (X * X + w * w).squareRoot()
                var onRing = false, veiled = false
                var bin = 0
                if rr >= inner && rr < outer {
                    bin = min(ringBins - 1, max(0, Int((rr / r - ringInner) / span * Double(ringBins))))
                    // The near half (Yd > 0) covers the face; the far half shows only beside it. A dense
                    // ring is solid; a faint one is a veil (it tints what it lies over); a gap is nothing.
                    let shows = Yd > 0 || !onDisc
                    onRing = shows && opacity[bin] >= 0.55
                    veiled = shows && !onRing && opacity[bin] >= 0.2
                }
                guard onDisc || onRing || veiled else { continue }
                var s = Surveyed(x: x, y: y, flag: 0)
                if onDisc {
                    s.flag |= PlanetsPixel.disc
                    if d2 > limb2 { s.flag |= PlanetsPixel.limb }
                    let nx = X / r, ny = -Yd / r
                    let nz = max(0, 1 - nx * nx - ny * ny).squareRoot()
                    s.n = (Float(nx), Float(ny), Float(nz))
                    let sl = clamp(ny * cosB + nz * sinB, -1, 1)
                    let lat = asin(sl)
                    let lon = atan2(nx, -ny * sinB + nz * cosB)
                    s.lat = UInt16(clamp(Int(((Double.pi / 2 - lat) / Double.pi * Double(latN)).rounded(.down)), 0, latN - 1))
                    var lf = lon / (2 * Double.pi)
                    if lf < 0 { lf += 1 }
                    s.lon = UInt16(clamp(Int((lf * Double(lonN)).rounded(.down)), 0, lonN - 1))
                    // The north auroral oval: a ring about 17° from the pole.
                    let colat = (Double.pi / 2 - lat) * 180 / Double.pi
                    let a = exp(-pow((colat - 17) / 6, 2))
                    s.aur = a > 0.08 ? UInt8(clamp(Int(a * 255), 1, 255)) : 0
                }
                if onRing || veiled {
                    s.flag |= onRing ? PlanetsPixel.ring : PlanetsPixel.veil
                    s.rb = UInt16(bin)
                    var th = atan2(w, X) / (2 * Double.pi)
                    if th < 0 { th += 1 }
                    s.tb = UInt16(clamp(Int((th * Double(thetaBins)).rounded(.down)), 0, thetaBins - 1))
                    // The ring point in giant radii: (r cos θ, −r sin θ sin B, r sin θ cos B).
                    s.p = (Float(X / r), Float(-w * sinB / r), Float(w * cosB / r))
                }
                out.append(s)
            }
        }
        return out
    }

    // MARK: Painting the map

    private func paintMap(seed: UInt64) {
        let big = TileNoise(size: 128, period: 5, seed: seed)
        let fine = TileNoise(size: 128, period: 16, seed: seed &+ 1)
        let streaks = TileNoise(size: 128, period: 11, seed: seed &+ 2)
        let k = 128 / Double(lonN)
        for row in 0..<latN {
            let lat = 90 - (Double(row) + 0.5) / Double(latN) * 180
            let zone = rowZone[row]
            for col in 0..<lonN {
                let x = Double(col) * k, y = Double(row) * k
                let wa = Double(big.sample(x, y)) - 0.5
                let wb = Double(fine.sample(x, y)) - 0.5
                // The festoons of the band this pixel's latitude would be in, and its neighbours'.
                let f = Self.bands[zone].festoon
                let warped = lat + wa * 3.5 + wb * f * 2.2
                let bi = Self.bands.firstIndex { warped > $0.to } ?? Self.bands.count - 1
                var m = Self.bands[bi].mat
                // Long streaks within a band.
                let s = Double(streaks.sample(x, y * 3.2))
                if s > 0.71 { m = Self.bands[bi].streak }
                baseMap[(row << lonShift) | col] = m
            }
        }
        var dice = PlanetsDice(seed: seed &+ 3)
        // The great red spot in the southern gold zone, and a turbulent wake west of it.
        let spotCol = dice.int(0, lonN - 1)
        stampOval(col: spotCol, lat: -24.5, a: 0.036, b: 6.4, seed: seed &+ 4) { e in
            e < 0.38 ? Mat.spot : e < 0.62 ? Mat.tangerine : e < 0.86 ? Mat.spot : e < 1 ? Mat.cream : nil
        }
        // A string of white ovals in the southern cream zone.
        let ovalStart = dice.int(0, lonN - 1)
        for k in 0..<4 {
            let col = (ovalStart + k * lonN / 4 + dice.int(-lonN / 20, lonN / 20)) & lonMask
            stampOval(col: col, lat: -46, a: 0.011, b: 2.4, seed: seed &+ UInt64(10 + k)) { e in
                e < 0.6 ? Mat.storm : e < 1 ? Mat.rose : nil
            }
        }
        // Dark barges in the northern rose belt, and pale ones in the northern cream zone.
        for k in 0..<3 {
            let col = dice.int(0, lonN - 1)
            stampOval(col: col, lat: 19, a: 0.016, b: 1.6, seed: seed &+ UInt64(20 + k)) { e in
                e < 1 ? Mat.plum : nil
            }
        }
        for k in 0..<3 {
            let col = dice.int(0, lonN - 1)
            stampOval(col: col, lat: 51, a: 0.012, b: 1.5, seed: seed &+ UInt64(30 + k)) { e in
                e < 0.7 ? Mat.storm : e < 1 ? Mat.gold : nil
            }
        }
    }

    /// An oval storm painted into the base map: `a` is its half-width as a fraction of the turn, `b` its
    /// half-height in degrees; `paint` picks the material at each normalised distance (nil = leave).
    private func stampOval(col: Int, lat: Double, a: Double, b: Double, seed: UInt64, into target: UnsafeMutablePointer<UInt8>? = nil,
                           _ paint: (Double) -> UInt8?) {
        let dst = target ?? baseMap
        let rowC = (90 - lat) / 180 * Double(latN)
        let ha = max(1, a * Double(lonN)), hb = max(1, b / 180 * Double(latN))
        let r0 = max(0, Int((rowC - hb - 1).rounded(.down))), r1 = min(latN - 1, Int((rowC + hb + 1).rounded(.up)))
        let span = Int(ha.rounded(.up)) + 1
        guard r0 <= r1 else { return }
        for row in r0...r1 {
            let dy = (Double(row) + 0.5 - rowC) / hb
            for dc in -span...span {
                let dx = (Double(dc) + 0.5) / ha
                // A little roughness at the rim, fixed per storm.
                let wob = (PlanetsHash.unit(PlanetsHash.word(dc, row, seed)) - 0.5) * 0.16
                let e = (dx * dx + dy * dy).squareRoot() + wob
                guard let m = paint(e) else { continue }
                dst[(row << lonShift) | ((col + dc) & lonMask)] = m
            }
        }
    }

    private func paintRings(mats: [UInt8], stripes: [UInt8], seed: UInt64) {
        let clumps = TileNoise(size: 64, period: 10, seed: seed)
        for b in 0..<ringBins {
            let rr = Double(b) / Double(max(1, ringBins - 1))
            // Fine ringlets: a stripe every few bins, its spacing drifting with radius.
            let stripeOn = sin(rr * 92 + sin(rr * 17) * 2) > 0.55
            for t in 0..<Self.thetaBins {
                var m = stripeOn ? stripes[b] : mats[b]
                // Now and then a ringlet's stripe wanders a bin in or out.
                let c = clumps.sample(Double(t) / Double(Self.thetaBins) * 64, rr * 6)
                if c > 0.8 { m = stripes[b] }
                let g = PlanetsHash.word(t, b, seed &+ 9)
                if g & 0xFF < 3 && mats[b] != RingMat.pale { m = RingMat.glint }
                ringTex[b * Self.thetaBins + t] = m
            }
        }
    }

    // MARK: Time

    func update(dt: Double, time: Double) {
        for z in zoneTurn.indices {
            zoneTurn[z] += spin * Self.bands[z].speed * dt
            if zoneTurn[z] >= Double(lonN) { zoneTurn[z] -= Double(lonN) }
        }
        for b in ringTurn.indices {
            ringTurn[b] += ringSpin[b] * dt
            if ringTurn[b] >= Double(Self.thetaBins) { ringTurn[b] -= Double(Self.thetaBins) }
        }
        auroraA += dt * 0.9
        auroraB += dt * 0.55
        if auroraA > Double(lonN) { auroraA -= Double(lonN) }
        if auroraB > Double(lonN) { auroraB -= Double(lonN) }
        for i in waves.indices { waves[i].age += dt }
        waves.removeAll { $0.age >= Wave.life }
        updateEruptions(dt: dt)
    }

    func setLight(_ l: PlanetsVec3) {
        let len = max(1e-9, l.length)
        light = l * (1 / len)
    }

    /// Light running both ways round the ring from where it was clicked. Past the cap the oldest goes.
    func pluck(bin: Int, theta: Int) {
        if waves.count >= Self.waveCap { waves.removeFirst() }
        waves.append(Wave(bin: bin, start: Double(theta)))
    }

    // MARK: Eruptions

    func erupt(dice: inout PlanetsDice) {
        guard eruptions.count < 2 else { return }
        // In a zone between belts, somewhere the planet will soon turn into view.
        let lats: [Double] = [41, 29, -4, 3, -47]
        let lat = lats[dice.int(0, lats.count - 1)]
        let row = clamp(Int((90 - lat) / 180 * Double(latN)), 0, latN - 1)
        // Just round the dawn limb: the column now at view longitude −80°.
        let viewCol = Int((Double(lonN) * (1 - 80.0 / 360)).rounded())
        let col = (viewCol - Int(rowScrollValue(row: row))) & lonMask
        eruptions.append(Eruption(col: col, row: row, life: dice.range(240, 420)))
    }

    private func rowScrollValue(row: Int) -> Double { zoneTurn[rowZone[row]] }

    private func updateEruptions(dt: Double) {
        guard !eruptions.isEmpty else { return }
        var changed = false
        for i in eruptions.indices {
            eruptions[i].age += dt
            let s = eruptionSize(eruptions[i])
            if s != eruptions[i].drawnSize { eruptions[i].drawnSize = s; changed = true }
        }
        let before = eruptions.count
        eruptions.removeAll { $0.age >= $0.life }
        if changed || eruptions.count != before { repaintEruptions() }
    }

    /// The eruption's size step now: it swells over a minute, holds, and shrinks in its last minute.
    private func eruptionSize(_ e: Eruption) -> Int {
        let grow = min(1, e.age / 60), fade = min(1, max(0, (e.life - e.age) / 60))
        return Int((min(grow, fade) * 8).rounded())
    }

    private func repaintEruptions() {
        // Back to the base under every eruption's widest reach, then each painted at its size.
        let lonReach = max(2, Int(0.04 * Double(lonN))), latReach = max(2, latN / 20)
        for e in eruptions {
            let r0 = max(0, e.row - latReach), r1 = min(latN - 1, e.row + latReach)
            for row in r0...r1 {
                for dc in -lonReach...lonReach {
                    let i = (row << lonShift) | ((e.col + dc) & lonMask)
                    map[i] = baseMap[i]
                }
            }
        }
        for e in eruptions where e.drawnSize > 0 {
            let s = Double(e.drawnSize) / 8
            let lat = 90 - (Double(e.row) + 0.5) / Double(latN) * 180
            stampOval(col: e.col, lat: lat, a: 0.03 * s, b: 3.6 * s, seed: UInt64(e.col &* 31 &+ e.row), into: map) { d in
                d < 0.55 ? Mat.storm : d < 0.8 ? Mat.cream : d < 1 ? Mat.gold : nil
            }
        }
    }

    // MARK: The sweep

    /// Re-find the shading of a twelfth of the pixels (all of them the first time).
    func sweep() {
        guard n > 0 else { return }
        if !primed {
            primed = true
            for k in 0..<Self.slices { shadeSlice(k) }
            return
        }
        shadeSlice(sweepNext)
        sweepNext = (sweepNext + 1) % Self.slices
    }

    private func shadeSlice(_ k: Int) {
        let L = light
        let lx = Float(L.x), ly = Float(L.y), lz = Float(L.z)
        let ax = Float(axis.x), ay = Float(axis.y), az = Float(axis.z)
        let ln = Float(L.dot(axis))
        let inner = Float(Self.ringInner), outer = Float(Self.ringOuter), span = outer - inner
        let bins = Float(ringBins)
        // The rings are lit by how high the sun stands over them.
        let sinBeta = Double(ln)
        let ringLevel = 1.6 + 2.2 * (sinBeta - 0.2) / 0.36
        var i = k
        while i < n {
            let f = pFlag[i]
            let x = Int(pX[i]), y = Int(pY[i])
            let b = PlanetsDither.at(x, y)
            if f & PlanetsPixel.disc != 0 {
                let nx = pN[i * 3], ny = pN[i * 3 + 1], nz = pN[i * 3 + 2]
                var lam = nx * lx + ny * ly + nz * lz
                lam *= 0.7 + 0.3 * nz
                // The rings' shadow: the southern face, under rings standing between it and the sun.
                let sn = nx * ax + ny * ay + nz * az
                if sn < 0, ln > 0.02 {
                    let t = -sn / ln
                    let hx = nx + t * lx, hy = ny + t * ly, hz = nz + t * lz
                    let h = (hx * hx + hy * hy + hz * hz).squareRoot()
                    if h >= inner, h < outer {
                        let bin = min(ringBins - 1, Int((h - inner) / span * bins))
                        lam *= Float(1 - 0.8 * ringOpacity[bin])
                    }
                }
                pShade[i] = Self.level(Double(lam), dither: b)
            }
            if f & PlanetsPixel.anyRing != 0 {
                let px = pP[i * 3], py = pP[i * 3 + 1], pz = pP[i * 3 + 2]
                let pl = px * lx + py * ly + pz * lz
                let d2 = px * px + py * py + pz * pz - pl * pl
                if pl < 0, d2 < 1 {
                    pRingShade[i] = 0
                } else {
                    let lv = ringLevel + ringBright[Int(pRB[i])] + (b - 0.5) * 0.5
                    pRingShade[i] = UInt8(clamp(Int(lv.rounded(.down)), 1, 4))
                }
            }
            i += Self.slices
        }
    }

    /// A face pixel's ramp step from its light, with a narrow dithered seam between steps. The highlight
    /// is its own narrow test: only light within about 20° of the sun, so the bright cap is small and
    /// moves with the sun (burn-in).
    @inline(__always)
    static func level(_ lam: Double, dither b: Double) -> UInt8 {
        if lam >= 0.62 { return lam + (b - 0.5) * 0.05 >= 0.935 ? 4 : 3 }
        // (light, level) breakpoints: night, dusk, mid, lit — the dusk and mid broad, so the sphere rounds
        // off gently into the terminator.
        let lv: Double
        if lam < -0.14 { lv = 0.2 }
        else if lam < 0.1 { lv = 0.2 + (lam + 0.14) / 0.24 * 1.2 }
        else if lam < 0.42 { lv = 1.4 + (lam - 0.1) / 0.32 }
        else { lv = 2.4 + (lam - 0.42) / 0.2 }
        return UInt8(clamp(Int((lv + (b - 0.5) * 0.6).rounded(.down)), 0, 3))
    }

    // MARK: Drawing

    /// Paint the face and the rings over what the canvas holds (space, and any moon behind).
    func render(into c: PlanetsCanvas) {
        guard n > 0 else { return }
        for row in 0..<latN {
            rowScroll[row] = Int32(Int(zoneTurn[rowZone[row]]) & lonMask)
        }
        for b in 0..<ringBins {
            ringOff[b] = Int32(Int(ringTurn[b]) & Self.thetaMask)
        }
        let px = c.px
        let ramp = Self.ramp, ringRamp = Self.ringRamp
        let shadows = shadowCount
        let aur = aurora > 0.02 ? Float(aurora) : 0
        let shiftA = Int(auroraA), shiftB = Int(auroraB)
        let lonMask = self.lonMask, lonShift = self.lonShift
        let waveList = waves
        ramp.withUnsafeBufferPointer { ramp in
        ringRamp.withUnsafeBufferPointer { ringRamp in
        curtainA.withUnsafeBufferPointer { ca in
        curtainB.withUnsafeBufferPointer { cb in
            for i in 0..<n {
                let f = pFlag[i]
                var ink: UInt8 = 0
                if f & PlanetsPixel.disc != 0 {
                    let row = Int(pLat[i])
                    let lon = Int(pLon[i])
                    let col = (lon &- Int(rowScroll[row])) & lonMask
                    let m = Int(map[(row << lonShift) | col])
                    var s = Int(pShade[i])
                    if shadows > 0 {
                        let x = Double(pX[i]) + 0.5, y = Double(pY[i]) + 0.5
                        for k in 0..<shadows {
                            let dx = x - shadowX[k], dy = y - shadowY[k]
                            if dx * dx + dy * dy < shadowR[k] * shadowR[k] { s = 0 }
                        }
                    }
                    ink = ramp[m * 5 + s]
                    // The atmosphere's thin rim on the dark limb, so the night side keeps its edge.
                    if s == 0, f & PlanetsPixel.limb != 0 { ink = PlanetsInk.duskViolet }
                    if aur > 0, s <= 1, pAur[i] != 0 {
                        let curtain = 0.62 * ca[(lon &+ shiftA) & lonMask] + 0.38 * cb[(lon &- shiftB) & lonMask]
                        let v = Float(pAur[i]) / 255 * aur * (0.5 + curtain)
                        if v > 0.62 { ink = PlanetsInk.auroraGreen } else if v > 0.42 { ink = PlanetsInk.auroraTeal }
                    }
                }
                if f & PlanetsPixel.veil != 0 {
                    if f & PlanetsPixel.disc != 0 {
                        // Over the face: the face, a step darker.
                        let row = Int(pLat[i])
                        let col = (Int(pLon[i]) &- Int(rowScroll[row])) & lonMask
                        let m = Int(map[(row << lonShift) | col])
                        ink = ramp[m * 5 + max(0, Int(pShade[i]) - 1)]
                    } else {
                        let rb = Int(pRB[i])
                        let m = Int(ringTex[rb * Self.thetaBins + ((Int(pTB[i]) &- Int(ringOff[rb])) & Self.thetaMask)])
                        ink = ringRamp[m * 5 + min(1, Int(pRingShade[i]))]
                    }
                } else if f & PlanetsPixel.ring != 0 {
                    let rb = Int(pRB[i])
                    let tb = Int(pTB[i])
                    let m = Int(ringTex[rb * Self.thetaBins + ((tb &- Int(ringOff[rb])) & Self.thetaMask)])
                    ink = ringRamp[m * 5 + Int(pRingShade[i])]
                    if !waveList.isEmpty {
                        for w in waveList where abs(rb - w.bin) <= 2 {
                            let travelled = w.age * Wave.speed
                            let fade = 1 - w.age / Wave.life
                            for side in 0..<2 {
                                let dir = side == 0 ? -1.0 : 1.0
                                var d = Double(tb) - (w.start + dir * travelled)
                                d = d.truncatingRemainder(dividingBy: Double(Self.thetaBins))
                                if d < 0 { d += Double(Self.thetaBins) }
                                d = min(d, Double(Self.thetaBins) - d)
                                let reach = 2 + 5 * fade
                                if d < reach {
                                    ink = d < reach * 0.35 && fade > 0.4 ? PlanetsInk.white
                                        : d < reach * 0.7 ? PlanetsInk.cyan : PlanetsInk.paleHi
                                }
                            }
                        }
                    }
                }
                px[Int(pIdx[i])] = ink
            }
        }
        }
        }
        }
    }

    // MARK: Looking things up

    /// Whether the face shows at this canvas pixel (not covered by a ring).
    @inline(__always)
    func faceShows(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0, y >= 0, x < width, y < height else { return false }
        let k = Int(lookup[y * width + x])
        guard k > 0 else { return false }
        return pFlag[k - 1] & (PlanetsPixel.disc | PlanetsPixel.ring) == PlanetsPixel.disc
    }

    /// The planet pixel at this canvas pixel, if any.
    @inline(__always)
    func pixel(at x: Int, _ y: Int) -> Int? {
        guard x >= 0, y >= 0, x < width, y < height else { return nil }
        let k = Int(lookup[y * width + x])
        return k > 0 ? k - 1 : nil
    }

    /// From the roll frame (X right, Y up) to the canvas.
    @inline(__always)
    func toScreen(_ X: Double, _ Y: Double) -> Vec2 {
        let Yd = -Y
        return Vec2(center.x + X * cosRoll + Yd * sinRoll, center.y - X * sinRoll + Yd * cosRoll)
    }

    /// From the canvas to the roll frame (X right, Y up).
    @inline(__always)
    func toRoll(_ p: Vec2) -> (x: Double, y: Double) {
        let dx = p.x - center.x, dy = p.y - center.y
        return (dx * cosRoll - dy * sinRoll, -(dx * sinRoll + dy * cosRoll))
    }

    /// The direction a vector in the roll frame points on screen.
    func screenDirection(_ X: Double, _ Y: Double) -> Vec2 {
        let Yd = -Y
        return Vec2(X * cosRoll + Yd * sinRoll, -X * sinRoll + Yd * cosRoll)
    }
}
