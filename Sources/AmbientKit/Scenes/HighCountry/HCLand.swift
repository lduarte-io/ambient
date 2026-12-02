import Foundation

// The place, laid out in proportions of the canvas: a range of sharp peaks (rock faces, couloirs that
// hold snow, a treeline of fir under bare rock), a forested ridge with aspen stands, foothills, and the
// meadow with its creek, its beaver pond, the boulder, the far cabin and the fence line.
//
// THE TALL FRAME (VX-1100 U2, the call C6). The place was composed for a wide frame (576 × 373 is its
// design; every size is a share of the height, every place a share of the width or the height). On a frame
// TALLER THAN IT IS WIDE (a phone held upright) the height set the size, so the great tree's crown filled the
// middle and hid the range, the mountain was pushed into a corner and the grove squeezed against the edge.
// A tall frame now gets a composition of its own: everything at ONE scale set by the frame's WIDTH (`unit`,
// the frame showing about 330 design pixels across), so each thing keeps its own shape, and MORE of the
// place from top to bottom — a deeper sky over the range (the range set down by `drop`), the range itself
// whole with its great summit in the frame, and a longer meadow under it, the creek running down it toward
// her; the tree at one side, framing the view. Everything that lives stays above the frame's bottom fifth
// (`living`), where a phone's bars sit. A wide frame (and a square one) is laid out exactly as built: every
// tall branch leaves the wide arithmetic as it was, to the bit.

final class HCGeometry {
    let width: Int
    let height: Int
    /// One "unit" is a pixel at the Pro's 373 rows: everything scales by it. (Tall: a design pixel at the
    /// one scale the frame's width sets.)
    let unit: Double
    let seed: UInt64
    /// Taller than wide: the place is composed for the tall frame (above).
    let tall: Bool
    /// The design's 373 rows at this frame's scale: the frame's height when wide.
    let rows: Double
    /// Tall only: how far the range, the ridge and the hills are set down to give the sky its depth (0 wide).
    let drop: Double
    /// Tall only: the lowest row anything that lives comes to (the top of the frame's bottom fifth, a
    /// margin above it); the frame's height when wide.
    let living: Double
    struct Peak { var x: Double; var y: Double; var sl: Double; var sr: Double }
    var peaks: [Peak] = []
    var peakTop: [Int]
    var peakOwner: [Int]
    var ridgeTop: [Int]
    var hillTop: [Int]
    var meadowTop: [Int]
    let meadowLine: Double
    let pondCenter: Vec2
    let pondRX: Double
    let pondRY: Double
    let treeBase: Vec2
    let treeHeight: Double
    let rock: Vec2
    let cabin: Vec2
    let creekPhase: Double

    init(size: PixelSize, seed: UInt64) {
        width = size.width; height = size.height
        tall = size.height > size.width
        let W = Double(width), H = Double(height)
        // Tall: one scale from the width, the frame about 330 design pixels across — and at least 600 down,
        // the least that holds the whole stack (a sky an eighth of the frame over the summit, the range,
        // the cottonwood's crown under the ridge, the fence above the bottom fifth), so a frame only a
        // little taller than wide shows more of the design's breadth at a smaller scale.
        let s = min(W / 330, H / 600)
        unit = tall ? s : Double(size.height) / 373
        rows = tall ? 373 * s : H
        // The sky's depth: a quarter of the rows the frame has beyond the design's 373.
        drop = tall ? s * clamp(0.25 * (H / s - 373), 0, 130) : 0
        living = tall ? H * 0.8 - 3 * s : H
        self.seed = seed
        var rng = SplitMix64(seed: seed)
        let u = unit
        meadowLine = tall ? drop + rows * 0.615 : H * 0.615
        creekPhase = rng.range(0, 6.28)
        // The range: six summits, one of them the great one. (Tall: the design's own spacing, the frame
        // centred a little left of the great one, so it stands whole with a neighbour cut by each edge.)
        let spots = [0.05, 0.22, 0.41, 0.60, 0.79, 0.96]
        let great = rng.int(2, 3)
        for (k, f) in spots.enumerated() {
            let y = k == great ? rng.range(0.075, 0.095) : rng.range(0.13, 0.25)
            if tall {
                let x = s * (576 * (f + rng.range(-0.045, 0.045) - spots[great]) + 0.44 * W / s)
                peaks.append(Peak(x: x, y: drop + rows * y, sl: rng.range(0.62, 1.15), sr: rng.range(0.62, 1.15)))
                continue
            }
            peaks.append(Peak(x: W * (f + rng.range(-0.045, 0.045)), y: H * y, sl: rng.range(0.62, 1.15), sr: rng.range(0.62, 1.15)))
        }
        peakTop = [Int](repeating: 0, count: width)
        peakOwner = [Int](repeating: 0, count: width)
        ridgeTop = [Int](repeating: 0, count: width)
        hillTop = [Int](repeating: 0, count: width)
        meadowTop = [Int](repeating: 0, count: width)
        // (`rows` is the frame's height when wide: the shares below are the design's, as built.)
        let R = rows
        for x in 0..<width {
            let xd = Double(x)
            var top = tall ? drop + R * 0.40 : H * 0.40, own = 0
            for (k, p) in peaks.enumerated() {
                let d = abs(xd - p.x) / u
                let y = p.y + (xd < p.x ? p.sl : p.sr) * pow(d, 0.94) * u
                if y < top { top = y; own = k }
            }
            top += (Noise.smooth(xd * 0.085 / u, seed: seed &+ 1) - 0.5) * 9 * u + (Noise.smooth(xd * 0.33 / u, seed: seed &+ 2) - 0.5) * 3.5 * u
            peakTop[x] = Int(top); peakOwner[x] = own
            // The forested ridge, its top a saw of fir tips.
            let r = (tall ? drop + R * 0.47 : H * 0.47) + (Noise.smooth(xd * 0.011 / u, seed: seed &+ 3) - 0.5) * R * 0.07 + (Noise.smooth(xd * 0.05 / u, seed: seed &+ 4) - 0.5) * R * 0.02
            let saw = abs((xd / u).truncatingRemainder(dividingBy: 5) - 2.5) * 0.9 * u * Double(Noise.hash(Int(xd / u / 5), 3, seed))
            ridgeTop[x] = max(peakTop[x] + 2, Int(r - saw))
            let hl = (tall ? drop + R * 0.555 : H * 0.555) + (Noise.smooth(xd * 0.007 / u + 3, seed: seed &+ 5) - 0.5) * R * 0.075 + (Noise.smooth(xd * 0.03 / u, seed: seed &+ 6) - 0.5) * R * 0.012
            hillTop[x] = max(ridgeTop[x] + 2, Int(hl))
            let m = meadowLine + (Noise.smooth(xd * 0.012 / u, seed: seed &+ 7) - 0.5) * R * 0.014
            meadowTop[x] = max(hillTop[x] + 2, Int(m))
        }
        guard tall else {
            pondRX = W * 0.105; pondRY = H * 0.03
            let pt = 0.30
            pondCenter = Vec2(W * 0.635, meadowLine + pt * (H - meadowLine))
            treeBase = Vec2(W * 0.80, H * 0.845)
            treeHeight = H * 0.44
            rock = Vec2(W * 0.40, H * 0.79)
            cabin = Vec2(W * 0.345, meadowLine + 3 * u)
            return
        }
        // The tall meadow, far to near (`band`: 0 its far edge … 1 the lowest row anything lives on): the
        // cabin under the hills; the grove's crowns at the left and the cottonwood's at the right fill the
        // middle rows, so the pond lies where no crown stands — in the near meadow, in front of the grove
        // and just behind the fence, rounder (seen more from above), the range standing in it; the boulder
        // at the grove's foot; the cottonwood at the right edge, its crown cut by it as a framing tree's is,
        // its foot just behind the fence as the design has it (ten design pixels behind it at its column).
        let M = meadowLine, L = living
        func band(_ f: Double) -> Double { M + f * (L - M) }
        pondRX = 0.105 * 576 * s; pondRY = 0.03 * 373 * s * 1.5
        pondCenter = Vec2(W * 0.38, band(0.82))
        treeBase = Vec2(W * 0.86, L - 6.5 * u - 0.04 * R * 0.86 - 10 * u)
        treeHeight = R * 0.44
        rock = Vec2(W * 0.13, band(0.6))
        cabin = Vec2(W * 0.66, M + 3 * u)
    }

    /// Tall only: a row of the living meadow, 0 its far edge … 1 the lowest row anything lives on.
    @inline(__always) func band(_ f: Double) -> Double { meadowLine + f * (living - meadowLine) }

    /// A row of the sky or the range given as the design's share of its height: set down by the sky's
    /// depth when tall.
    @inline(__always) func far(_ f: Double) -> Double { tall ? drop + rows * f : Double(height) * f }

    /// 0 at the meadow's far edge … 1 at her feet.
    @inline(__always) func meadowDepth(_ y: Double) -> Double { clamp((y - meadowLine) / (Double(height) - meadowLine), 0, 1) }

    /// The creek's centre and half-width at a depth: it comes down from the hills, swings out past the
    /// cottonwood and leaves by the near left corner. (Tall: down from the hills between the grove and the
    /// cottonwood, a gentle meander, into the pond in the near meadow, and out of it in a wide S down the
    /// frame toward her.)
    func creekX(_ t: Double) -> Double {
        if tall {
            let swing = 0.07 + 0.09 * smoothstep(0.5, 0.75, t)
            return Double(width) * (0.42 + swing * sin(2 * .pi * (1.6 * t + 0.05)) + 0.018 * sin(t * 11 + creekPhase))
        }
        return Double(width) * (0.50 + 0.17 * sin(.pi * t * 1.25) - 0.10 * t * t + 0.018 * sin(t * 11 + creekPhase))
    }
    func creekHalf(_ t: Double) -> Double { (1.3 + 15 * t * t + 5 * t) * unit }

    func fenceY(_ x: Double) -> Double {
        if tall { return living - 6.5 * unit - 0.04 * rows * x / Double(width) + sin(x / Double(width) * 9) * 1.2 * unit }
        return Double(height) * (0.905 - 0.04 * x / Double(width)) + sin(x / Double(width) * 9) * 1.2 * unit
    }

    func inPond(_ x: Double, _ y: Double) -> Bool {
        let dx = (x - pondCenter.x) / pondRX, dy = (y - pondCenter.y) / pondRY
        return dx * dx + dy * dy < 1
    }

    func inCreek(_ x: Double, _ y: Double) -> Bool {
        guard y > meadowLine else { return false }
        let t = meadowDepth(y)
        return abs(x - creekX(t)) < creekHalf(t) + 1
    }
}

/// A cell of running water: where it is, how far down the creek, how far from the middle (0 … 1.35).
struct HCCreekCell { var index: Int32; var along: Float; var across: Float; var seed: UInt8 }
/// A cell of the pond: how far out from its middle (0 … 1), the row for the reflection.
struct HCPondCell { var index: Int32; var out: Float; var seed: UInt8 }

final class HCLand {
    let geo: HCGeometry
    let seed: UInt64
    let count: Int
    /// The land with no snow and no leaves; what each pixel is; when snow covers it and as what; the
    /// drift shading; the leaf over it and when.
    let base: UnsafeMutablePointer<UInt8>
    let kind: UnsafeMutablePointer<UInt8>
    let snowAt: UnsafeMutablePointer<UInt8>
    let snowInk: UnsafeMutablePointer<UInt8>
    let drift: UnsafeMutablePointer<UInt8>
    let overAt: UnsafeMutablePointer<UInt8>
    let overInk: UnsafeMutablePointer<UInt8>
    let overGroup: UnsafeMutablePointer<UInt8>
    /// The settled land as it stands now.
    let layer: UnsafeMutablePointer<UInt8>
    var key: UInt64 = .max
    /// The snow level per layer, reused by `settle` (no allocation a frame).
    var settleLevels = [UInt8](repeating: 0, count: 8)
    var creekCells: [HCCreekCell] = []
    var pondCells: [HCPondCell] = []
    /// Places in the trees: crown pixels (leaves fall from them, they shimmer), perches.
    var crownSpots: [(x: Int32, y: Int32, group: UInt8)] = []
    var perches: [Vec2] = []
    var crownMin = Vec2(0, 0)
    var crownMax = Vec2(0, 0)
    var spruceTiers: [(x: Double, y: Double, half: Double)] = []
    var fencePosts: [Vec2] = []
    var rng: SplitMix64

    init(geo: HCGeometry, seed: UInt64) {
        self.geo = geo
        self.seed = seed
        rng = SplitMix64(seed: seed)
        let n = geo.width * geo.height
        count = n
        func buf(_ v: UInt8) -> UnsafeMutablePointer<UInt8> {
            let p = UnsafeMutablePointer<UInt8>.allocate(capacity: n); p.initialize(repeating: v, count: n); return p
        }
        base = buf(0); kind = buf(0); snowAt = buf(255); snowInk = buf(HInk.snow); drift = buf(0)
        overAt = buf(255); overInk = buf(0); overGroup = buf(0); layer = buf(0)
        buildTerrain()
        buildThings()
    }

    deinit {
        for p in [base, kind, snowAt, snowInk, drift, overAt, overInk, overGroup, layer] { p.deallocate() }
    }

    @inline(__always) func put(_ x: Int, _ y: Int, _ ink: UInt8, snowAt s: UInt8 = 255, snowInk si: UInt8 = HInk.snow) {
        guard x >= 0, y >= 0, x < geo.width, y < geo.height else { return }
        let i = y * geo.width + x
        base[i] = ink; kind[i] = HLayer.thing; snowAt[i] = s; snowInk[i] = si; overAt[i] = 255
    }

    @inline(__always) func leaf(_ x: Int, _ y: Int, _ ink: UInt8, at: UInt8, group: UInt8) {
        guard x >= 0, y >= 0, x < geo.width, y < geo.height else { return }
        let i = y * geo.width + x
        overInk[i] = ink; overAt[i] = at; overGroup[i] = group
    }

    private func buildTerrain() {
        let W = geo.width, H = geo.height, u = geo.unit
        let Hd = Double(H), R = geo.rows
        let skyBottom = Double(geo.ridgeTop.max() ?? H / 2)
        let peakBase = geo.tall ? geo.far(0.52) : Hd * 0.52
        for x in 0..<W {
            let xd = Double(x)
            let pTop = geo.peakTop[x], rTop = geo.ridgeTop[x], hTop = geo.hillTop[x], mTop = geo.meadowTop[x]
            let pk = geo.peaks[geo.peakOwner[x]]
            let treeY = Double(rTop) - R * 0.05 - (Noise.smooth(xd * 0.03 / u, seed: seed &+ 40) - 0.5) * R * 0.04
                - Double(hcHash(x / max(1, Int(2 * u)), 0, seed)) * 3 * u
            for y in 0..<H {
                let i = y * W + x
                let yd = Double(y)
                if y < pTop {
                    let f = min(7.999, yd / skyBottom * 8)
                    let b = Int(f)
                    let t = smoothstep(0.25, 0.75, f - Double(b))
                    base[i] = UInt8(min(7, Float(t) > hcBayer(x, y) ? b + 1 : b)); kind[i] = HLayer.sky
                } else if y < rTop {
                    kind[i] = HLayer.peak
                    let e = (yd - Double(pTop)) / u
                    let h = (yd - Double(pTop)) / max(1, peakBase - Double(pTop))
                    if yd > treeY {
                        let lit = hcHash(x / max(1, Int(u * 1.5)), y / max(1, Int(u * 2.5)), seed &+ 41) > 0.55
                        base[i] = lit ? HInk.fir : HInk.firShade
                        snowAt[i] = UInt8(clamp(120 + Noise.smooth(xd * 0.05 / u, yd * 0.08 / u, seed: seed &+ 42) * 110
                            + Double(hcHash(x / max(1, Int(u * 1.5)), y / max(1, Int(u * 2.5)), seed &+ 41)) * 40, 1, 254)); snowInk[i] = HInk.ridgeSnow
                        continue
                    }
                    let owner = Double(geo.peakOwner[x])
                    let arete = pk.x + (Noise.smooth(yd * 0.05 / u, owner * 7.3, seed: seed &+ 43) - 0.5) * 30 * u + e * 0.22 * u
                    let lit = xd < arete
                    // Couloirs run down the fall line from the summit, so they fan out from it rather than
                    // stand in vertical stripes; each wanders a little as it falls.
                    let fall = atan2(xd - pk.x, max(2 * u, yd - pk.y))
                    let gq = Noise.smooth(fall * 8 + owner * 5.1, e * 0.018, seed: seed &+ 44)
                    let gully = gq > 0.67
                    let rib = gq < 0.3
                    let crag = Noise.smooth(xd * 0.16 / u, yd * 0.22 / u, seed: seed &+ 45)
                    // Bedding: ledges that tilt across each face.
                    let tilt = (lit ? -0.32 : 0.32)
                    let ledgeN = Noise.smooth(xd * 0.03 / u, (yd + xd * tilt) * 0.12 / u, seed: seed &+ 47)
                    var ink: UInt8 = lit ? (crag > 0.62 ? HInk.rock : HInk.rockLit) : (crag > 0.6 ? HInk.rockDark : HInk.rockShade)
                    if gully { ink = lit ? HInk.rockShade : HInk.rockDark }
                    else if rib, lit { ink = HInk.rockLit }
                    else if ledgeN > 0.64 { ink = HInk.shaded[Int(ink)] }
                    base[i] = ink
                    // Snow keeps to the couloirs and the ledges, in broad fields, last on the gentle
                    // upper slopes; never a speckle.
                    // The snow line by the calendar (`level` 255 deep winter … ~40 high summer): the
                    // couloirs keep their snow all summer, the shaded side keeps it longer, broad fields
                    // go and come back as a whole; the steepest crags never hold it at all.
                    let field = Noise.smooth(xd * 0.018 / u, yd * 0.03 / u, seed: seed &+ 48)
                    let cliff = rib && crag > 0.56 && h > 0.12 && h < 0.75
                    let v = 76 + 168 * pow(h, 0.9) - (gully ? 108 : 0) + (field - 0.5) * 56 + (ledgeN - 0.5) * 36
                        + (crag - 0.5) * 10 + (lit ? 8 : -16)
                    snowAt[i] = cliff ? 255 : UInt8(clamp(v, 1, 250))
                    // Lit snow faces the light, or turns from it across a rib or under a ledge (a softer
                    // shade); the far side of the arête is in blue shade.
                    let turned = Noise.smooth((fall + 0.035) * 8 + owner * 5.1, e * 0.018, seed: seed &+ 44) - gq
                    let underLedge = ledgeN > 0.56 && ledgeN < 0.62
                    snowInk[i] = !lit ? HInk.peakSnowShade : (gully || turned > 0.012 || underLedge ? HInk.snowShade : HInk.peakSnow)
                    drift[i] = 255
                } else if y < hTop {
                    kind[i] = HLayer.ridge
                    let an = Noise.smooth(xd * 0.013 / u, yd * 0.034 / u, seed: seed &+ 46)
                    let hsh = hcHash(x / max(1, Int(u * 1.4)), y / max(1, Int(u * 2.2)), seed &+ 47)
                    if an > 0.63 {
                        let g = min(3, Int(Noise.smooth(xd * 0.008 / u, yd * 0.01 / u, seed: seed &+ 48) * 4.6))
                        base[i] = HInk.aspen0 + UInt8(2 * g) + (hsh > 0.5 ? 1 : 0)
                    } else {
                        base[i] = hsh > 0.6 ? HInk.ridge : HInk.ridgeShade
                    }
                    snowAt[i] = UInt8(clamp(110 + Noise.smooth(xd * 0.04 / u, yd * 0.07 / u, seed: seed &+ 49) * 120
                        + Double(hcHash(x / max(1, Int(u * 1.4)), y / max(1, Int(u * 2.2)), seed &+ 47)) * 40, 1, 254)); snowInk[i] = HInk.ridgeSnow
                } else if y < mTop {
                    kind[i] = HLayer.hill
                    let n = Noise.smooth(xd * 0.02 / u, yd * 0.07 / u, seed: seed &+ 50)
                    let an = Noise.smooth(xd * 0.016 / u + 9, yd * 0.05 / u, seed: seed &+ 51)
                    let hsh = hcHash(x / max(1, Int(u * 1.6)), y / max(1, Int(u * 1.6)), seed &+ 52)
                    if an > 0.55 {
                        let g = min(3, Int(Noise.smooth(xd * 0.009 / u + 4, 2.2, seed: seed &+ 53) * 4.6))
                        base[i] = HInk.aspen0 + UInt8(2 * g) + (hsh > 0.45 ? 1 : 0)
                        snowAt[i] = UInt8(clamp(140 + Double(hcHash(x, y, seed &+ 54)) * 110, 1, 254)); snowInk[i] = HInk.snowShade
                    } else {
                        base[i] = n > 0.62 ? HInk.hillLight : (n > 0.38 ? HInk.hill : HInk.hillShade)
                        snowAt[i] = UInt8(clamp(70 + n * 120 + Double(hsh) * 30, 1, 254)); snowInk[i] = n > 0.5 ? HInk.snow : HInk.snowShade
                    }
                } else {
                    kind[i] = HLayer.meadow
                    let d = geo.meadowDepth(yd)
                    let n = Noise.smooth(xd * 0.03 / u, yd * 0.1 / u, seed: seed &+ 55) * 0.72 + Double(hcHash(x, y, seed &+ 56)) * 0.28
                    let v = n * 2.3 + (1 - d) * 1.25
                    base[i] = v > 2.5 ? HInk.grass3 : (v > 1.75 ? HInk.grass2 : (v > 1.05 ? HInk.grass1 : HInk.grass0))
                    // Thin snow lies first in the hollows and between the tufts: broad patches with ragged,
                    // grassy edges, so a first snow or the last of the melt is a mottle, never a few blobs.
                    let sn = Noise.smooth(xd * 0.012 / u, yd * 0.05 / u, seed: seed &+ 57) * 0.6
                        + Noise.smooth(xd * 0.06 / u, yd * 0.2 / u, seed: seed &+ 65) * 0.28 + Double(hcHash(x, y, seed &+ 66)) * 0.12
                    snowAt[i] = UInt8(clamp(-20 + 290 * sn, 1, 236))
                    // Drifts: wind-sculpted ridges lying across the meadow; the lee below each crest is
                    // in blue shade (the field's fall from one row to the next), the crests bright.
                    let bend = sin(xd * 0.03 / u + yd * 0.012 / u) * 0.8
                    func ridgeField(_ yy: Double) -> Double { Noise.smooth(xd * 0.024 / u + bend, yy * 0.06 / u, seed: seed &+ 58) }
                    let fall = (ridgeField(yd) - ridgeField(yd + 2 * u)) * (1.2 + d)
                    let swell = Noise.smooth(xd * 0.008 / u, yd * 0.028 / u, seed: seed &+ 67)
                    drift[i] = UInt8(clamp(165 - max(0, fall) * 700 + (swell - 0.5) * 170 + Double(hcHash(x, y, seed &+ 64)) * 12, 0, 255))
                    // The creek and its banks.
                    let cx = geo.creekX(d), hw = geo.creekHalf(d)
                    let a = abs(xd - cx) / hw
                    if a < 1.35 {
                        kind[i] = HLayer.creek
                        base[i] = a < 0.45 ? HInk.waterDeep : (a < 1 ? HInk.water : HInk.mud)
                        snowAt[i] = a < 1 ? 255 : 60
                        creekCells.append(HCCreekCell(index: Int32(i), along: Float(d), across: Float(a), seed: UInt8(hcHash(x, y, seed &+ 59) * 255)))
                    } else if a < 1.35 + 1.6 * n {
                        base[i] = HInk.mud
                    }
                    // The beaver pond.
                    let dx = (xd - geo.pondCenter.x) / geo.pondRX, dy = (yd - geo.pondCenter.y) / geo.pondRY
                    let wob = 1 + 0.13 * (Noise.smooth(atan2(dy, dx) * 1.6 + 9, seed: seed &+ 60) - 0.5)
                    let o = (dx * dx + dy * dy).squareRoot() / wob
                    if o < 1 {
                        if kind[i] == HLayer.creek { creekCells.removeLast() }
                        kind[i] = HLayer.pond; base[i] = HInk.pond; snowAt[i] = 255
                        // A smooth value, so snow on the ice lies in wind-scoured patches, not a stipple.
                        let patch = Noise.smooth(xd * 0.05 / u, yd * 0.16 / u, seed: seed &+ 61) * 0.85 + Double(hcHash(x, y, seed &+ 63)) * 0.15
                        pondCells.append(HCPondCell(index: Int32(i), out: Float(o), seed: UInt8(clamp(patch * 255, 0, 255))))
                    } else if o < 1.12, kind[i] != HLayer.creek {
                        base[i] = dy > 0.2 ? HInk.bark : HInk.mud   // the dam on the near rim
                        if dy > 0.2, hcHash(x, y, seed &+ 62) > 0.6 { base[i] = HInk.barkLight }
                    }
                }
            }
        }
    }

    /// The land as it stands: snow up to its levels (the peaks keep their own line), the drifts' shading
    /// at this phase, the leaves that are out. Rebuilt only when one of those has moved a step.
    func settle(land: Double, peaks: Double, phase: UInt8, leaves: [UInt8]) {
        let L = UInt8(clamp(Int(land * 255), 0, 255)), P = UInt8(clamp(Int(peaks * 255), 0, 255))
        var k = UInt64(L) | UInt64(P) << 8 | UInt64(phase) << 16
        for (n, l) in leaves.enumerated() where n < 5 { k |= UInt64(l) << UInt64(24 + 8 * n) }
        guard k != key else { return }
        key = k
        settleLevels[Int(HLayer.peak)] = P
        settleLevels[Int(HLayer.ridge)] = max(L, UInt8(Double(P) * 0.82))
        settleLevels[Int(HLayer.hill)] = max(L, UInt8(Double(P) * 0.5))
        settleLevels[Int(HLayer.meadow)] = L; settleLevels[Int(HLayer.creek)] = L; settleLevels[Int(HLayer.thing)] = L
        let meadow = HLayer.meadow
        // The drifts' shadows lengthen and shorten as the wind works them (a slow triangle, never a jump).
        let ph = Int(phase)
        let sway = (ph < 128 ? ph : 255 - ph) - 64
        settleLevels.withUnsafeBufferPointer { lv in
            leaves.withUnsafeBufferPointer { lf in
                for i in 0..<count {
                    let kd = kind[i]
                    var ink = base[i]
                    if snowAt[i] < lv[Int(kd)] {
                        if kd == meadow {
                            let v = Int(drift[i]) + sway
                            ink = v < 14 ? HInk.snowBlue : (v < 94 ? HInk.snowShade : HInk.snow)
                        } else { ink = snowInk[i] }
                    }
                    if overAt[i] < 255, overAt[i] < lf[Int(overGroup[i])] { ink = overInk[i] }
                    layer[i] = ink
                }
            }
        }
    }
}
