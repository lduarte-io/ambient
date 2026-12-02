import Foundation

// Where everything stands, in proportions of the canvas (so the garden is right at any size), and the
// BACKDROP: everything that never moves, painted once into a byte layer with what each pixel is, where
// snow settles on it and how far it is from the pond's rim.
//
// THE TALL FRAME (VX-1100 U2, the call C6). The garden was composed for a wide frame (576 × 373 is its
// design, every place a share of the width or the height). On a frame TALLER THAN IT IS WIDE (a phone held
// upright) those shares would squeeze it sideways — the bridge a hairpin, the tea house a sliver — so a tall
// frame gets a composition of its own: every part of the garden drawn at ONE scale both ways (`s`, scene
// pixels per design pixel, the frame showing about 400 design pixels across), so each keeps its own shape,
// and the parts set one above another in depth — sky, the far hills and the pagoda at the top; the wall, the
// trees and the tea house; the pond with its whole bridge; the near ground with the path; the raked gravel
// and its stones at the foot. A wide frame (and a square one) is placed by the shares exactly as built: every
// tall branch below leaves the wide arithmetic as it was, to the bit.

/// The parts of the garden a tall frame places one by one, each the design's own drawing moved whole
/// (`TGGeo.shift`). On a wide frame there are no parts: every place is a share of the frame.
enum TGPart: Int {
    /// The far hills, the distant trees, the pagoda (and the fireworks over them).
    case far
    case maple, plum, pine, cherry
    /// The persimmon behind the wall, and the carp streamers' pole beside it.
    case persimmon
    /// The tea house, its veranda, the lantern and the chime under its eave, the step below it.
    case teahouse
    case bamboo
}

struct TGGeo {
    let W: Int, H: Int
    let Wd: Double, Hd: Double
    /// One "design pixel": 1 at 576×373.
    let u: Double
    /// Taller than wide: the garden is composed for the tall frame (above).
    let tall: Bool
    /// Tall only: scene pixels per design pixel, the same across and down (on a wide frame, `u`).
    let s: Double
    let wallTop: Int, wallRoofBottom: Int, wallBottom: Int, wallRight: Int
    let pondC: Vec2, pondR: Vec2
    let isletC: Vec2, isletR: Vec2
    let mirrorY: Int
    let bridgeX0: Double, bridgeX1: Double, bridgeFootY: Double, bridgeRise: Double
    let gravelC: Vec2, gravelR: Vec2
    let lantern: Vec2
    let spout: Vec2
    let eaveY: Int, verandaY: Int, teaPostX: Int, roofLeft: Int
    /// Where the roof's slope reaches its top (the design's right edge): the frame's right edge when wide.
    let roofRight: Double
    let paperLantern: Vec2, chime: Vec2
    /// The gravel's three stones (centre of the base, half-width, height), the stepping stones (centre),
    /// the clipped mounds (centre of the base, half-width, height), the camellia and the hydrangea (the same),
    /// the frog's stone, the step below the veranda, the pampas grass's root.
    let gravelStones: [(x: Double, y: Double, hw: Double, h: Double)]
    let steps: [Vec2]
    let mounds: [(x: Double, y: Double, rx: Double, ry: Double)]
    let camellia: (x: Double, y: Double, rx: Double, ry: Double)
    let hydrangea: (x: Double, y: Double, rx: Double, ry: Double)
    let frogStone: Vec2, verandaStep: Vec2, pampas: Vec2
    /// Where the wagtail runs on open ground: the band it lands in, in shares of the frame (x of its width, y of
    /// its height; `groundPoint` multiplies them by `Wd` and `Hd`), and the run's limits, in scene pixels.
    let wagLand: (x0: Double, x1: Double, y0: Double, y1: Double)
    let wagRun: (x0: Double, x1: Double, y0: Double, y1: Double)
    /// Tall only: each part's offset from where the design puts it, in design pixels.
    private let shifts: [Vec2]
    let seed: UInt64

    init(size: PixelSize, seed: UInt64) {
        W = size.width; H = size.height
        Wd = Double(W); Hd = Double(H)
        self.seed = seed
        tall = H > W
        guard tall else {
            u = max(0.4, min(Wd / 576, Hd / 373))
            s = u
            shifts = []
            wallTop = Int(0.345 * Hd); wallRoofBottom = Int(0.374 * Hd); wallBottom = Int(0.425 * Hd); wallRight = Int(0.83 * Wd)
            pondC = Vec2(0.44 * Wd, 0.71 * Hd); pondR = Vec2(0.33 * Wd, 0.135 * Hd)
            isletC = Vec2(0.455 * Wd, 0.662 * Hd); isletR = Vec2(0.078 * Wd, 0.027 * Hd)
            mirrorY = Int(0.585 * Hd)
            bridgeX0 = 0.125 * Wd; bridgeX1 = 0.405 * Wd; bridgeFootY = 0.668 * Hd; bridgeRise = 0.062 * Hd
            gravelC = Vec2(0.80 * Wd, 0.985 * Hd); gravelR = Vec2(0.30 * Wd, 0.25 * Hd)
            lantern = Vec2(0.475 * Wd, 0.654 * Hd)
            spout = Vec2(0.785 * Wd, 0.716 * Hd)
            eaveY = Int(0.205 * Hd); verandaY = Int(0.588 * Hd); teaPostX = Int(0.815 * Wd); roofLeft = Int(0.755 * Wd)
            roofRight = Wd
            paperLantern = Vec2(0.782 * Wd, 0.205 * Hd + 1)
            chime = Vec2(0.905 * Wd, 0.205 * Hd + 1)
            let (wd, hd) = (Wd, Hd)
            gravelStones = tgGravelStones.map { ($0.0 * wd, $0.1 * hd, $0.2 * wd, $0.3 * hd) }
            steps = tgSteppingStones.map { Vec2($0.0 * wd, $0.1 * hd) }
            mounds = TGPlants.mounds.map { ($0.0 * wd, $0.1 * hd, $0.2 * wd, $0.3 * hd) }
            let cm = TGPlants.camellia, hy = TGPlants.hydrangea
            camellia = (cm.0 * Wd, cm.1 * Hd, cm.2 * Wd, cm.3 * Hd)
            hydrangea = (hy.0 * Wd, hy.1 * Hd, hy.2 * Wd, hy.3 * Hd)
            frogStone = Vec2(0.262 * Wd, 0.795 * Hd)
            verandaStep = Vec2(0.87 * Wd, 0.668 * Hd)
            pampas = Vec2(0.045 * Wd, 0.885 * Hd)
            wagLand = (0.1, 0.56, 0.865, 0.9)
            wagRun = (0.08 * Wd, 0.57 * Wd, 0.86 * Hd, 0.905 * Hd)
            return
        }
        // The tall composition, in design pixels (`d…`), then scaled by `s`. The frame shows 400 design
        // pixels across (more when it is so nearly square that 500 down would not fit).
        let s = min(Wd / 400, Hd / 500)
        self.s = s
        u = max(0.4, s)
        let wdu = Wd / s, hdu = Hd / s, ex = (wdu - 400) / 2
        // Bottom up: the near ground (the path, the pampas, the gravel), then the pond, then the far bank
        // (what the design has at the pond's back: the maple, the cherry, the tea house), its foot on the
        // pond's top; then, as far again behind it as the frame has height to spare, the wall and what
        // stands at it (the plum, the pine, the persimmon, the hills and the pagoda).
        let front = clamp(0.27 * hdu, 140, 320)
        let pR = Vec2(165, 68)
        let pC = Vec2(186 + ex, hdu - front - pR.y)
        let back = pC.y - pR.y - 0.575 * 373
        let deep = clamp((hdu - 560) * 0.45, 0, 120)
        let wall = back - deep
        // Each part: across, the design's place moved by its own amount (the frame is narrower than the
        // design, so the parts close up on one another); down, its row.
        let teaX = wdu - 125 - 0.755 * 576
        shifts = [Vec2(-76 + ex, wall), Vec2(-34, back), Vec2(-125 + ex, wall), Vec2(-65 + ex, wall), Vec2(-175 + ex, back),
                  Vec2(-10 + ex, wall), Vec2(teaX, back), Vec2(0, back)]
        func d(_ v: Vec2) -> Vec2 { v * s }
        wallTop = Int((0.345 * 373 + wall) * s); wallRoofBottom = Int((0.374 * 373 + wall) * s)
        wallBottom = Int((0.425 * 373 + wall) * s); wallRight = W
        pondC = d(pC); pondR = d(pR)
        // The bridge keeps its own length and rise (161 × 23 design pixels), its near foot on the left bank;
        // the islet and the lantern stand where the design has them beside its far foot.
        let x0 = pC.x - pR.x + 8.6, x1 = x0 + 0.28 * 576, foot = pC.y - 0.31 * pR.y
        bridgeX0 = x0 * s; bridgeX1 = x1 * s; bridgeFootY = foot * s; bridgeRise = 0.062 * 373 * s
        let iC = Vec2(x1 + 28.8, foot - 2.2)
        isletC = d(iC); isletR = d(Vec2(0.078 * 576, 0.027 * 373))
        lantern = d(iC + Vec2(11.5, -3))
        mirrorY = Int((pC.y - pR.y + 3.8) * s)
        spout = d(Vec2(pC.x + pR.x + 8.6, pC.y + 2.2))
        let gC = Vec2(0.80 * wdu, hdu + 10), gR = Vec2(260, 0.9 * front)
        gravelC = d(gC); gravelR = d(gR)
        func td(_ fx: Double, _ fy: Double) -> Vec2 { Vec2(fx * 576 + teaX, fy * 373 + back) }
        eaveY = Int(td(0, 0.205).y * s); verandaY = Int(td(0, 0.588).y * s)
        teaPostX = Int(td(0.815, 0).x * s); roofLeft = Int(td(0.755, 0).x * s)
        roofRight = td(1, 0).x * s
        paperLantern = d(td(0.782, 0.205)) + Vec2(0, 1)
        chime = d(td(0.905, 0.205)) + Vec2(0, 1)
        verandaStep = d(td(0.87, 0.668))
        // The gravel's stones, set up in the bed (clear of the frame's foot, where a phone's bars sit).
        /// A lump at (x, y) in design pixels, its size given as the design's shares: scaled.
        func lump(_ x: Double, _ y: Double, _ fw: Double, _ fh: Double) -> (Double, Double, Double, Double) {
            (x * s, y * s, fw * 576 * s, fh * 373 * s)
        }
        gravelStones = [lump(gC.x - 85, gC.y - 0.70 * gR.y, 0.042, 0.075), lump(gC.x + 15, gC.y - 0.86 * gR.y, 0.045, 0.036),
                        lump(gC.x - 175, gC.y - 0.42 * gR.y, 0.036, 0.024)]
        // The stepping stones: a path up the left from the frame's foot to the pond's near bank.
        let near = pC.y + pR.y
        let rise = hdu - near
        let path: [Vec2] = [Vec2(44, hdu - 0.10 * rise), Vec2(26, hdu - 0.27 * rise), Vec2(48, hdu - 0.44 * rise),
                            Vec2(30, hdu - 0.61 * rise), Vec2(56, hdu - 0.78 * rise), Vec2(92, near + 16)]
        steps = path.map { $0 * s }
        let farBank = back + 0.575 * 373
        mounds = [lump(150 + ex, farBank - 4, 0.042, 0.038), lump(205 + ex, farBank - 22, 0.03, 0.03),
                  lump(132 + ex, near + 24, 0.04, 0.036), lump(186 + ex, near + 16, 0.028, 0.027),
                  lump(iC.x - 13.3, iC.y - 2.2, 0.026, 0.026)]
        camellia = lump(wdu - 140, farBank - 2, 0.034, 0.07)
        hydrangea = lump(wdu - 20, pC.y + 46, 0.045, 0.052)
        frogStone = d(Vec2(pC.x + (0.262 - 0.44) / 0.33 * pR.x, pC.y + (0.795 - 0.71) / 0.135 * pR.y))
        pampas = d(Vec2(12, hdu - 0.5 * rise))
        wagLand = (s * 40 / Wd, s * 200 / Wd, s * (near + 12) / Hd, s * (near + 26) / Hd)
        wagRun = (s * 24, s * 230, s * (near + 8), s * (near + 34))
    }

    @inline(__always) func x(_ f: Double) -> Double { f * Wd }
    @inline(__always) func y(_ f: Double) -> Double { f * Hd }
    @inline(__always) func p(_ fx: Double, _ fy: Double) -> Vec2 { Vec2(fx * Wd, fy * Hd) }

    // The design's places part by part: on a wide frame exactly the shares above; on a tall one the part's
    // own drawing at the one scale, moved by its shift.
    @inline(__always) func x(_ f: Double, _ part: TGPart) -> Double { tall ? s * (f * 576 + shifts[part.rawValue].x) : f * Wd }
    @inline(__always) func y(_ f: Double, _ part: TGPart) -> Double { tall ? s * (f * 373 + shifts[part.rawValue].y) : f * Hd }
    @inline(__always) func p(_ fx: Double, _ fy: Double, _ part: TGPart) -> Vec2 { Vec2(x(fx, part), y(fy, part)) }
    /// A width or a height given as a share of the design: of the frame when wide, at the one scale when tall.
    @inline(__always) func w(_ f: Double) -> Double { tall ? s * f * 576 : f * Wd }
    @inline(__always) func h(_ f: Double) -> Double { tall ? s * f * 373 : f * Hd }
    /// A place given by where it lies against the pond (its share of the design): on a tall frame the same
    /// place against the tall pond, in the pond's own proportions.
    @inline(__always) func pondX(_ f: Double) -> Double { tall ? pondC.x + (f - 0.44) / 0.33 * pondR.x : f * Wd }
    @inline(__always) func pondY(_ f: Double) -> Double { tall ? pondC.y + (f - 0.71) / 0.135 * pondR.y : f * Hd }

    /// The pond's shape: under 1 inside, 1 at the rim (an ellipse whose edge wanders).
    func pondValue(_ px: Double, _ py: Double) -> Double {
        let dx = (px - pondC.x) / pondR.x, dy = (py - pondC.y) / pondR.y
        let a = atan2(dy, dx)
        let s = 1 + 0.06 * sin(3 * a + 1.3) + 0.035 * sin(5 * a + 0.4) + 0.025 * sin(8 * a + Double(seed & 7))
        return (dx * dx + dy * dy) / (s * s)
    }

    func bridgeDeckY(_ px: Double) -> Double {
        let s = (px - bridgeX0) / (bridgeX1 - bridgeX0)
        return bridgeFootY - bridgeRise * 4 * s * (1 - s)
    }
}

/// The gravel bed's three stones (centre of the base, half-width, height), in canvas fractions.
let tgGravelStones: [(Double, Double, Double, Double)] = [
    (0.725, 0.925, 0.042, 0.075), (0.875, 0.895, 0.045, 0.036), (0.635, 0.965, 0.036, 0.024),
]
/// The stepping stones across the near moss (centres), in canvas fractions.
let tgSteppingStones: [(Double, Double)] = [(0.055, 0.935), (0.14, 0.958), (0.225, 0.93), (0.31, 0.955), (0.395, 0.93), (0.465, 0.96)]

final class TGGarden {
    let geo: TGGeo
    let base: TGFrame
    let kind: UnsafeMutablePointer<UInt8>
    /// Snow settles on a pixel once the cover (0…255) passes this; 0 = never.
    let snowAt: UnsafeMutablePointer<UInt8>
    /// The pond: 0 at its middle … 255 at the rim (and everywhere outside).
    let rim: UnsafeMutablePointer<UInt8>
    /// 1 where snow lying on the ground is in blue shade.
    let snowShade: UnsafeMutablePointer<UInt8>
    /// The pond's water, row by row.
    var pondSpans: [(y: Int32, x0: Int32, x1: Int32)] = []
    /// The rake's lines in the gravel: pixel, and a stable random byte.
    var rakeLines: [(i: Int32, h: UInt8)] = []
    /// The shoji's paper, and the stone lantern's little window.
    var panes: [Int32] = []
    var lanternWindow: [Int32] = []
    /// The stone lantern's cap: its centre, the row its eave sits on, its half width, its height.
    var lanternCap = (cx: 0, bottom: 0, halfW: 1, h: 1)
    /// The bridge, painted over the pond every frame: pixel, ink, and whether snow lies there.
    var bridge: [(x: Int16, y: Int16, ink: UInt8, top: UInt8)] = []
    var count: Int { geo.W * geo.H }

    init(geo: TGGeo, plants: TGPlants) {
        self.geo = geo
        let n = geo.W * geo.H
        base = TGFrame(width: geo.W, height: geo.H)
        kind = .allocate(capacity: n); kind.initialize(repeating: TGKind.sky, count: n)
        snowAt = .allocate(capacity: n); snowAt.initialize(repeating: 0, count: n)
        rim = .allocate(capacity: n); rim.initialize(repeating: 255, count: n)
        snowShade = .allocate(capacity: n); snowShade.initialize(repeating: 0, count: n)
        base.kind = kind
        paintSky()
        paintHills()
        base.stamp = TGKind.tree
        plants.paintBehindWall(base, geo)
        paintWall()
        paintGround()
        paintPond()
        paintStones()
        paintTeaHouse()
        base.stamp = TGKind.tree
        plants.paintWood(base, geo)
        paintLantern()
        buildBridge()
        gatherPond()
        settleSnowMap()
        base.kind = nil
    }

    deinit { kind.deallocate(); snowAt.deallocate(); rim.deallocate(); snowShade.deallocate() }

    // MARK: Sky, hills

    private func paintSky() {
        let g = geo
        base.stamp = TGKind.sky
        let bottom = Double(g.wallTop)
        for y in 0..<g.H {
            let f = min(5.999, Double(y) / bottom * 6)
            let k = Int(f), frac = Float(f - Double(k))
            for x in 0..<g.W {
                var band = k
                if frac > 0.6, k < 5, tgBayer(x, y) < (frac - 0.6) / 0.4 { band += 1 }
                base.plot(x, y, UInt8(band))
            }
        }
    }

    private func paintHills() {
        let g = geo
        base.stamp = TGKind.hill
        for x in 0..<g.W {
            let fx = Double(x) / g.u
            // The far range, soft and blue.
            let far = g.y(0.215, .far) + (Noise.smooth(fx / 90, seed: g.seed &+ 11) - 0.5) * g.h(0.12)
                + (Noise.smooth(fx / 23, seed: g.seed &+ 12) - 0.5) * g.h(0.025)
            for y in max(0, Int(far))..<g.wallTop {
                let deep = Float(Double(y) - far) / Float(g.h(0.09))
                base.plot(x, y, deep > 0.35 + tgBayer(x, y) * 0.5 ? TG.hillFarShade : TG.hillFar)
            }
            // The distant trees: a bumpy line of crowns.
            let bump = abs(sin(fx / 7.5 + Noise.smooth(fx / 31, seed: g.seed &+ 13) * 6)) * g.h(0.022)
            let near = g.y(0.305, .far) - bump + (Noise.smooth(fx / 60, seed: g.seed &+ 14) - 0.5) * g.h(0.035)
            for y in max(0, Int(near))..<g.wallTop {
                let deep = Float(Double(y) - near) / Float(g.h(0.03))
                base.plot(x, y, deep > 0.3 + tgBayer(x, y) * 0.6 ? TG.hillNearShade : TG.hillNear)
            }
        }
        // The pagoda among them: three roofs and a spire.
        let cx = g.x(0.392, .far), foot = g.y(0.30, .far)
        let tier = max(4, g.h(0.045))
        for t in 0..<3 {
            let top = foot - Double(t + 1) * tier
            let half = max(3, g.w(0.03) - Double(t) * g.w(0.006))
            let bodyHalf = half * 0.5
            base.fillRect(Int(cx - bodyHalf), Int(top + tier * 0.4), Int(bodyHalf * 2), Int(tier * 0.6) + 1, TG.pagoda)
            for k in 0..<max(2, Int(tier * 0.4)) {
                let w = half * (0.45 + 0.55 * Double(k + 1) / Double(max(2, Int(tier * 0.4))))
                base.fillRect(Int(cx - w), Int(top) + k, Int(w * 2) + 1, 1, TG.pagodaDark)
            }
            base.plot(Int(cx - half) - 1, Int(top + tier * 0.4) - 2, TG.pagodaDark)
            base.plot(Int(cx + half) + 1, Int(top + tier * 0.4) - 2, TG.pagodaDark)
        }
        base.fillRect(Int(cx), Int(foot - 3 * tier - g.h(0.035)), 1, Int(g.h(0.035)) + 1, TG.pagodaDark)
    }

    // MARK: The wall

    private func paintWall() {
        let g = geo
        let step = max(3, Int(4 * g.u))
        for x in 0..<g.wallRight {
            for y in g.wallTop..<g.wallBottom {
                if y < g.wallRoofBottom {
                    base.stamp = TGKind.roofTile
                    let ridge = y == g.wallTop
                    let seam = x % step == 0
                    base.plot(x, y, ridge ? TG.tile1 : (y == g.wallRoofBottom - 1 ? TG.outline : (seam ? TG.outline : (x % step == 1 ? TG.tile1 : TG.tile0))))
                } else if y >= g.wallBottom - max(2, Int(3 * g.u)) {
                    base.stamp = TGKind.wall
                    base.plot(x, y, (x / max(4, Int(7 * g.u)) + y) % 2 == 0 ? TG.wallBase : TG.stone0)
                } else {
                    base.stamp = TGKind.wall
                    let low = Float(y - g.wallRoofBottom) / Float(max(1, g.wallBottom - g.wallRoofBottom))
                    let shade = y <= g.wallRoofBottom + 1 || low > 0.55 + tgBayer(x, y) * 0.5
                    base.plot(x, y, shade ? TG.plasterShade : TG.plaster)
                }
            }
        }
    }

    // MARK: The ground, the gravel

    private func paintGround() {
        let g = geo
        for y in g.wallBottom..<g.H {
            for x in 0..<g.W {
                let fx = Double(x) / g.u, fy = Double(y) / g.u
                let gx = (Double(x) - g.gravelC.x) / g.gravelR.x, gy = (Double(y) - g.gravelC.y) / g.gravelR.y
                let gd = gx * gx + gy * gy
                let nearPond = g.pondValue(Double(x), Double(y)) < 1.2
                if gd < 1, !nearPond {
                    base.stamp = TGKind.gravel
                    let h = tgHash(x, y, g.seed &+ 3)
                    if gd > 0.955 { base.stamp = TGKind.stone; base.plot(x, y, (x / max(3, Int(5 * g.u))) % 2 == 0 ? TG.stone1 : TG.stone0); continue }
                    base.plot(x, y, h < 0.025 ? TG.gravel2 : (h > 0.985 ? TG.gravel0 : TG.gravel1))
                } else {
                    base.stamp = TGKind.ground
                    // Moss in soft cushions: two scales of patch, edges ordered-dithered, never speckle.
                    let patch = Noise.smooth(fx / 26, fy / 11, seed: g.seed &+ 5) * 0.72 + Noise.smooth(fx / 8, fy / 4, seed: g.seed &+ 9) * 0.28
                    let v = patch + Double(tgBayer(x, y)) * 0.1 - 0.05
                    base.plot(x, y, v > 0.63 ? TG.moss2 : (v < 0.37 ? TG.moss0 : TG.moss1))
                }
            }
        }
        // Tufts: a lit tip over a dark root, scattered sparsely over the moss.
        var tufts = SplitMix64(seed: g.seed &+ 7)
        for _ in 0..<Int(260 * g.Wd * g.Hd / (576 * 373)) {
            let x = tufts.int(1, g.W - 2), y = tufts.int(g.wallBottom + 2, g.H - 2)
            guard kind[y * g.W + x] == TGKind.ground, kind[(y + 1) * g.W + x] == TGKind.ground else { continue }
            base.stamp = TGKind.ground
            base.plot(x, y, TG.moss2); base.plot(x, y + 1, TG.moss0)
            if tufts.chance(0.5), kind[y * g.W + x + 1] == TGKind.ground { base.plot(x + 1, y + 1, TG.moss2) }
        }
        // The rake's lines: straight and faintly waved, and rings round each stone.
        let sp = max(3, Int((4.5 * g.u).rounded()))
        for y in g.wallBottom..<g.H {
            for x in 0..<g.W where kind[y * g.W + x] == TGKind.gravel {
                var ringD = Double.infinity
                for s in g.gravelStones {
                    let rx = s.hw + 2, ry = s.h * 0.55 + 2
                    let dx = (Double(x) - s.x) / rx, dy = (Double(y) - (s.y - ry * 0.2)) / ry
                    let d = ((dx * dx + dy * dy).squareRoot() - 1) * min(rx, ry)
                    ringD = min(ringD, d)
                }
                let isLine: Bool
                if ringD < Double(sp) * 3.4 {
                    isLine = ringD > 0 && Int(ringD.rounded()) % sp == sp / 2
                } else {
                    isLine = (y + Int((1.6 * sin(Double(x) / (17 * g.u))).rounded())) % sp == 0
                }
                if isLine { rakeLines.append((Int32(y * g.W + x), UInt8(tgHash(x, y, g.seed &+ 6) * 255))) }
            }
        }
    }

    // MARK: The pond, its islet

    private func paintPond() {
        let g = geo
        for y in g.wallBottom..<g.H {
            for x in 0..<g.W {
                let v = g.pondValue(Double(x), Double(y))
                let ix = (Double(x) - g.isletC.x) / g.isletR.x, iy = (Double(y) - g.isletC.y) / g.isletR.y
                let isl = ix * ix + iy * iy
                if isl < 1.12 {
                    base.stamp = TGKind.ground
                    let h = tgHash(x, y, g.seed &+ 8)
                    let lit = -ix * 0.5 - iy * 0.9 + Double(h) * 0.25
                    base.plot(x, y, isl > 1 ? TG.outline : (iy > 0.45 ? TG.moss0 : (lit > 0.45 ? TG.moss2 : TG.moss1)))
                } else if v < 1 {
                    base.stamp = TGKind.pond
                    rim[y * g.W + x] = UInt8(clamp(v, 0, 1) * 254)
                    let deep = Float(1 - v)
                    base.plot(x, y, deep > 0.5 + tgBayer(x, y) * 0.3 ? TG.water0 : TG.water1)
                } else if v < 1.075 {
                    base.stamp = TGKind.ground
                    base.plot(x, y, v < 1.03 ? TG.outline : TG.moss0)
                }
            }
        }
    }

    /// The water's rows, read off the finished backdrop (so a stone or the lantern standing in the pond
    /// is never painted over by the mirror).
    private func gatherPond() {
        let g = geo
        for y in 0..<g.H {
            var start = -1
            for x in 0..<g.W {
                let water = kind[y * g.W + x] == TGKind.pond
                if water, start < 0 { start = x }
                if !water, start >= 0 { pondSpans.append((Int32(y), Int32(start), Int32(x))); start = -1 }
            }
            if start >= 0 { pondSpans.append((Int32(y), Int32(start), Int32(g.W))) }
        }
    }

    // MARK: Stones

    private func paintStones() {
        let g = geo
        base.stamp = TGKind.stone
        // Stones set round the pond's rim.
        var rng = SplitMix64(seed: g.seed &+ 21)
        let n = 26
        for k in 0..<n {
            let a = (Double(k) + rng.range(-0.3, 0.3)) / Double(n) * 2 * .pi
            let s = 1 + 0.06 * sin(3 * a + 1.3) + 0.035 * sin(5 * a + 0.4) + 0.025 * sin(8 * a + Double(g.seed & 7))
            let c = Vec2(g.pondC.x + cos(a) * g.pondR.x * s * 1.02, g.pondC.y + sin(a) * g.pondR.y * s * 1.03)
            if rng.chance(0.3) { continue }
            let rx = rng.range(2.5, 6.5) * g.u, ry = rng.range(2, 4.5) * g.u
            // Leave the bridge's feet and the spout clear.
            if abs(c.x - g.bridgeX0) < 9 * g.u, c.y < g.pondC.y { continue }
            if c.distance(to: g.spout + Vec2(-16 * g.u, 0)) < 16 * g.u { continue }
            base.blob(c.x, c.y, rx, ry, dark: TG.stone0, mid: TG.stone1, light: rng.chance(0.3) ? TG.stoneMoss : TG.stone2, rim: TG.outline, seed: g.seed &+ UInt64(k), flatBase: true)
        }
        // The bank the bridge's near foot stands on.
        base.stamp = TGKind.ground
        base.blob(g.bridgeX0 - 4 * g.u, g.bridgeFootY + 3 * g.u, 13 * g.u, 6 * g.u, dark: TG.moss0, mid: TG.moss1, light: TG.moss2, rim: TG.outline, seed: g.seed &+ 31)
        base.stamp = TGKind.stone
        // The three stones in the gravel, each on a cuff of moss.
        for (k, s) in g.gravelStones.enumerated() {
            base.stamp = TGKind.ground
            base.blob(s.x, s.y, s.hw * 1.25, max(2, 3.5 * g.u), dark: TG.moss0, mid: TG.moss1, light: TG.moss2, rim: TG.moss0, seed: g.seed &+ 40)
            base.stamp = TGKind.stone
            base.blob(s.x, s.y, s.hw, s.h, dark: TG.stone0, mid: TG.stone1, light: TG.stone2, rim: TG.outline, seed: g.seed &+ 41 &+ UInt64(k), flatBase: true)
        }
        // Stepping stones across the moss.
        for (k, s) in g.steps.enumerated() {
            base.blob(s.x, s.y, g.w(0.034), max(2, g.h(0.018)), dark: TG.stone0, mid: TG.stone1, light: TG.stone2, rim: TG.outline, seed: g.seed &+ 50 &+ UInt64(k))
        }
        // A stone standing in the water (the frog's), and the step below the veranda.
        base.blob(g.frogStone.x, g.frogStone.y, 7 * g.u, 4.5 * g.u, dark: TG.stone0, mid: TG.stone1, light: TG.stone2, rim: TG.outline, seed: g.seed &+ 60, flatBase: true)
        base.blob(g.verandaStep.x, g.verandaStep.y, 14 * g.u, 4 * g.u, dark: TG.stone0, mid: TG.stone1, light: TG.stone2, rim: TG.outline, seed: g.seed &+ 61, flatBase: true)
    }

    // MARK: Snow

    /// Where snow settles: thinly and unevenly across the open ground, and in caps on the top of every
    /// stone, roof, bough and clipped mound.
    private func settleSnowMap() {
        let g = geo
        func depthFor(_ k: UInt8) -> Int {
            let d: Double = k == TGKind.built ? 1.4 : (k == TGKind.roofTile ? 2.2 : 3.4)
            return max(1, Int((d * g.u).rounded()))
        }
        for x in 0..<g.W {
            for y in 1..<g.H {
                let i = y * g.W + x
                let k = kind[i]
                if k == TGKind.ground || k == TGKind.gravel {
                    let patch = Noise.smooth(Double(x) / (30 * g.u), Double(y) / (9 * g.u), seed: g.seed &+ 70)
                    snowAt[i] = UInt8(clamp(40 + patch * 110 + Double(tgHash(x, y, g.seed &+ 71)) * 60, 1, 250))
                    // Blue shade on the snow: under the wall, and in long low drifts.
                    let drift = Noise.smooth(Double(x) / (46 * g.u), Double(y) / (7 * g.u), seed: g.seed &+ 73) + Double(tgBayer(x, y)) * 0.12
                    let underWall = Double(y - g.wallBottom) < 6 * g.u + Double(tgBayer(x, y)) * 3 * g.u
                    if underWall || drift > 0.7 { snowShade[i] = 1 }
                } else if TGKind.caps(k), !TGKind.caps(kind[i - g.W]) {
                    // A one-pixel twig holds no snow: a bough must be thick under and beside the spot.
                    if k == TGKind.tree {
                        guard y + 1 < g.H, x > 0, x < g.W - 1, kind[i + g.W] == k, kind[i - 1] == k || kind[i + 1] == k else { continue }
                    }
                    let b = base.ink[i]
                    let clipped = b == TG.leaf0 || b == TG.leaf1 || b == TG.leaf2 || b == TG.pine0 || b == TG.pine1 || b == TG.pine2
                    let depth = clipped ? max(2, Int((5.5 * g.u).rounded())) : depthFor(k)
                    for d in 0..<depth where y + d < g.H && kind[i + d * g.W] == k {
                        let t = 45 + d * (clipped ? 26 : 48) + Int(tgHash(x, y + d, g.seed &+ 72) * 40)
                        if snowAt[i + d * g.W] == 0 { snowAt[i + d * g.W] = UInt8(clamp(t, 1, 250)) }
                    }
                }
            }
        }
    }
}
