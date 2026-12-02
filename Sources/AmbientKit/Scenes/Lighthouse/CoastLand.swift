import Foundation

// Where things are. The viewer stands a few metres above the water looking out to sea; a rocky headland
// runs in from the right edge (the frame is mirrored for half the seeds) out to a point, with the
// lighthouse on its knoll near the tip and the keeper's cottage behind it. Every screen row below the
// horizon is a distance out to sea, so the swells, the beam's light on the water and the spray all live
// in one small world, in metres.

struct CoastCamera {
    let width: Int
    let height: Int
    /// Scene pixels per design pixel (designed at 373 rows, the Pro).
    let unit: Double
    let horizon: Int
    /// The eye's height above the water, metres.
    let camH = 5.0
    /// `f · camH`: a row `d` below the horizon is `K / d` metres out.
    let K: Double
    /// The focal length, pixels.
    let f: Double
    let cx: Double

    init(size: PixelSize) {
        width = max(1, size.width)
        height = max(4, size.height)
        unit = max(0.12, Double(height) / 373)
        horizon = max(2, min(height - 3, Int((Double(height) * 0.43).rounded())))
        // The bottom row is this far out.
        K = 24 * Double(height - horizon)
        f = K / camH
        cx = Double(width) * 0.5
    }

    @inline(__always) func z(atRow y: Double) -> Double { K / max(0.25, y - Double(horizon)) }
    @inline(__always) func row(atZ z: Double) -> Double { Double(horizon) + K / max(1e-3, z) }
    @inline(__always) func pxPerMeter(atZ z: Double) -> Double { f / max(1e-3, z) }
    @inline(__always) func worldX(_ x: Double, z: Double) -> Double { (x - cx) * z / f }
    @inline(__always) func screenX(_ X: Double, z: Double) -> Double { cx + f * X / max(1e-3, z) }
    /// The screen row of something `Y` metres above the water, `z` metres out.
    @inline(__always) func screenY(height Y: Double, z: Double) -> Double { Double(horizon) + f * (camH - Y) / max(1e-3, z) }
}

/// The headland, its rocks and skerries, the lighthouse and the cottage: painted once into an ink sprite,
/// with per column the waterline the swells break on.
final class CoastLand {
    static let empty: UInt8 = 255

    let cam: CoastCamera
    /// The sprite: an ink per pixel, `empty` where there is no land.
    let ink: UnsafeMutablePointer<UInt8>
    /// Per column: the first row of land (the height when none).
    private(set) var spriteTop: [Int]
    /// Per column: the waterline row (−1: no land in this column) and its distance out, metres.
    private(set) var footY: [Int]
    private(set) var zFoot: [Double]
    /// Per column: whether the land stands above the horizon there, hiding all the sea beyond its foot.
    private(set) var hidesBeyond: [Bool]
    /// Per sea row: the first column the land covers (the width when none).
    private(set) var seaLimitX: [Int]
    let xTip: Int
    let landLeft: Int

    // The lighthouse.
    let towerX: Double
    let towerBaseY: Int
    let galleryY: Int
    let lanternTop: Int
    let lanternHalf: Int
    let lampX: Int
    let lampY: Int
    /// The tower's wall: each pixel's index, its place round the cylinder (−1 left … 1 right), and whether
    /// it lies in a red band. The wall is part of the sprite, repainted only when the light changes side.
    struct WallPixel { var index: Int; var u: Float; var red: Bool }
    private(set) var towerPixels: [WallPixel] = []
    private(set) var cottagePixels: [WallPixel] = []
    private var paintedSide = 0
    /// Where a seal hauls out: the top of the biggest skerry off the point.
    private(set) var sealRock = Vec2.zero
    /// Where the lighthouse stands out at sea, and its lamp's height, metres.
    let lighthouseZ: Double
    let lighthouseX: Double
    let lampHeight: Double

    // The cottage.
    private(set) var windowPixels: [Int] = []
    private(set) var chimney = Vec2.zero

    /// Where gulls sit: the cliff top, the boulders by the point, the gallery rail, the cottage ridge.
    private(set) var perches: [Vec2] = []

    init(cam: CoastCamera, seed: UInt64) {
        self.cam = cam
        let W = cam.width, H = cam.height, hz = cam.horizon, u = cam.unit
        var rng = SplitMix64(seed: seed)
        let ink = UnsafeMutablePointer<UInt8>.allocate(capacity: W * H)
        ink.initialize(repeating: Self.empty, count: W * H)
        self.ink = ink
        spriteTop = [Int](repeating: H, count: W)
        footY = [Int](repeating: -1, count: W)
        zFoot = [Double](repeating: .infinity, count: W)
        hidesBeyond = [Bool](repeating: false, count: W)
        seaLimitX = [Int](repeating: W, count: H)

        let seaH = Double(H - hz)
        let tip = Int((Double(W) * rng.range(0.57, 0.62)).rounded())
        xTip = tip
        let span = Double(W - tip)
        let yTipFoot = Double(hz) + seaH * rng.range(0.19, 0.23)
        let yEdgeFoot = Double(hz) + seaH * rng.range(0.56, 0.64)
        let s1 = rng.next(), s2 = rng.next(), s3 = rng.next(), s4 = rng.next()
        let sL = rng.range(0.17, 0.22)
        let sC = sL + rng.range(0.2, 0.26)

        // The profile: the waterline and the cliff top, per column.
        var foot = [Double](repeating: 0, count: W)
        var top = [Double](repeating: 0, count: W)
        for x in tip..<W {
            let s = Double(x - tip) / span
            let fx = Double(x) / u
            foot[x] = yTipFoot + (yEdgeFoot - yTipFoot) * pow(s, 0.85)
                + (Noise.smooth(fx / 13, seed: s1) - 0.5) * 4 * u + (Noise.smooth(fx / 3, seed: s2) - 0.5) * 1.6 * u
            let knoll = exp(-pow((s - sL) / 0.11, 2))
            // The land rises behind the point, in a gentle swell of turf with a few knuckles of rock.
            var cliff = Double(hz) - (9 + 7 * knoll + 6 * Noise.smooth(fx / 37 + 3, seed: s3) + 14 * smoothstep(0.32, 1.05, s)) * u
                - (Noise.smooth(fx / 5, seed: s4) - 0.5) * 2.2 * u
            // Flat where the tower and the cottage stand.
            if abs(s - sL) < 0.05 { cliff = Double(hz) - (16 + 5 * Noise.smooth(sL * span / u / 37 + 3, seed: s3) + 3 * sL) * u }
            let tipZone = 0.13
            if s < tipZone {
                // The point: the rock falls away to the water in broken steps.
                let t = s / tipZone
                let step = (Noise.smooth(fx / 4, seed: s2 &+ 9) - 0.5) * 4 * u
                cliff = foot[x] - 2 * u + (cliff - foot[x] + 2 * u) * pow(smoothstep(0, 1, t), 0.6) + step * (1 - t)
            }
            top[x] = min(cliff, foot[x] - 2 * u)
        }
        let xL = tip + Int(sL * span)
        let flatTop = top[xL]
        for x in max(tip, xL - Int(16 * u))...min(W - 1, xL + Int(16 * u)) { top[x] = min(top[x], flatTop) }
        let xC0 = tip + Int(sC * span), cottageW = Int(32 * u)
        let cottageBase = (xC0..<min(W, xC0 + cottageW)).map { top[$0] }.min() ?? flatTop
        for x in xC0..<min(W, xC0 + cottageW) { top[x] = cottageBase }

        // Rock: flat-shaded facets in slanting beds (cells of a jittered grid, sheared along the bedding),
        // each lit by its own tilt, lighter at a ledge's top, dark in the joints between them; a lit rim
        // on the seaward edge; wet and dark at the waterline and below it.
        let wetBelow = Int(28 * u)
        let cellW = 13 * u, cellH = 7.5 * u, shear = 0.38
        let facetSeed = rng.next()
        func seedPoint(_ i: Int, _ j: Int) -> Vec2 {
            Vec2((Double(i) + Noise.hash(i, j, facetSeed)) * cellW,
                 (Double(j) + Noise.hash(i, j, facetSeed &+ 1)) * cellH)
        }
        for x in tip..<W {
            let ty = Int(top[x].rounded()), fy = Int(foot[x].rounded())
            for y in max(0, ty)..<min(H, fy + wetBelow) {
                // Sheared coordinates, so the facets lie in beds that dip toward the point.
                let q = Vec2(Double(x) + Double(y) * shear, Double(y))
                let ci = Int((q.x / cellW).rounded(.down)), cj = Int((q.y / cellH).rounded(.down))
                var d1 = Double.infinity, d2 = Double.infinity
                var best = (0, 0), second = (0, 0)
                var bestP = Vec2.zero
                for dj in -1...1 {
                    for di in -1...1 {
                        let sp = seedPoint(ci + di, cj + dj)
                        let dx = (q.x - sp.x) / cellW, dy = (q.y - sp.y) / cellH
                        let d = dx * dx + dy * dy
                        if d < d1 { d2 = d1; second = best; d1 = d; best = (ci + di, cj + dj); bestP = sp }
                        else if d < d2 { d2 = d; second = (ci + di, cj + dj) }
                    }
                }
                var light = 0.36 + 0.4 * (Noise.hash(best.0, best.1, facetSeed &+ 2) - 0.5)
                // A facet's top catches the light; its underside is in shadow.
                light += 0.2 * clamp((bestP.y - q.y) / cellH, -1, 1)
                // Some boundaries are open joints (dark), the rest only a change of plane.
                let gap = d2.squareRoot() - d1.squareRoot()
                let lo = (min(best.0, second.0), min(best.1, second.1)), hi = (max(best.0, second.0), max(best.1, second.1))
                let open = Noise.hash(lo.0 &* 7 &+ hi.0, lo.1 &* 13 &+ hi.1, facetSeed &+ 3) < 0.55
                if open, gap < 0.1 { light = min(light, 0.14) }
                // The face is lit from the sea side: its seaward edge brightest, darker deep in.
                let rim = x == tip || top[max(tip, x - 1)] > Double(y) || x - tip < Int(2 * u)
                if rim { light += 0.32 }
                if y < ty + Int(2 * u) { light += 0.16 }
                if y > fy - Int(4 * u) { light -= 0.24 }
                if y >= fy { light = 0.1 + 0.2 * Noise.hash(x / max(1, Int(2 * u)), y / max(1, Int(u)), s2 &+ 5) }
                let v = light + (Double(CoastInk.bayer(x, y)) - 0.5) * 0.08
                let i: UInt8 = v < 0.19 ? CoastInk.rock0 : v < 0.4 ? CoastInk.rock1 : v < 0.62 ? CoastInk.rock2 : CoastInk.rock3
                ink[y * W + x] = i
            }
            // Turf along the cliff top (not on the bare point).
            if Double(x - tip) / span > 0.11 {
                let tuft = Noise.hash(x, 7, s4) < 0.3 ? 1 : 0
                for y in max(0, ty - tuft)..<min(H, ty + max(1, Int(1.6 * u))) { ink[y * W + x] = CoastInk.turf }
            }
        }

        // Boulders along the waterline and a few skerries off the point.
        func boulder(_ c: Vec2, _ rx: Double, _ ry: Double) {
            let lx = -0.62, ly = -0.78
            for y in max(0, Int(c.y - ry))...min(H - 1, Int(c.y + ry) + 1) {
                for x in max(0, Int(c.x - rx))...min(W - 1, Int(c.x + rx) + 1) {
                    let nx = (Double(x) + 0.5 - c.x) / rx, ny = (Double(y) + 0.5 - c.y) / ry
                    let d2 = nx * nx + ny * ny
                    guard d2 <= 1 else { continue }
                    let nz = (1 - d2).squareRoot()
                    let lit = nx * lx + ny * ly + nz * 0.5
                    let v = 0.3 + 0.42 * lit + (Double(CoastInk.bayer(x, y)) - 0.5) * 0.25
                    let i: UInt8 = v < 0.2 ? CoastInk.rock0 : v < 0.42 ? CoastInk.rock1 : v < 0.62 ? CoastInk.rock2 : CoastInk.rock3
                    ink[y * W + x] = i
                    top[x] = min(top[x], Double(y))
                }
            }
        }
        var bx = Double(tip) - 2 * u
        while bx < Double(W) {
            let xi = min(W - 1, max(tip, Int(bx)))
            let rx = rng.range(2.5, 7) * u * (0.7 + 0.6 * Double(xi - tip) / span)
            boulder(Vec2(bx, foot[xi] - rng.range(0.2, 0.7) * rx), rx, rx * rng.range(0.6, 0.85))
            bx += rx * rng.range(1.1, 2.2)
        }
        var skerries: [(x0: Int, x1: Int, foot: Double, top: Double)] = []
        let skerryCount = rng.int(2, 4)
        var bestSkerry = 0.0
        var sealAt = Vec2(Double(tip) + 3 * u, yTipFoot - 4 * u)
        var sx = Double(tip) - rng.range(8, 14) * u
        for _ in 0..<skerryCount {
            let rx = rng.range(2, 5.5) * u
            let fy = yTipFoot + rng.range(-1.5, 3.5) * u
            let ry = rx * rng.range(0.5, 0.8)
            let c = Vec2(sx, fy - ry * 0.45)
            let x0 = max(0, Int(c.x - rx)), x1 = min(W - 1, Int(c.x + rx) + 1)
            guard x0 < x1 else { break }
            skerries.append((x0, x1, fy, c.y - ry))
            if rx > bestSkerry { bestSkerry = rx; sealAt = Vec2(c.x, c.y - ry) }
            for x in x0...x1 { top[x] = Double(H); foot[x] = fy }
            boulder(c, rx, ry)
            // The dark wet rock under the waterline (the swell's trough bares it).
            for x in x0...x1 {
                let nx = (Double(x) + 0.5 - c.x) / rx
                guard abs(nx) <= 1 else { continue }
                for y in Int(fy)..<min(H, Int(fy + 10 * u)) where ink[y * W + x] == Self.empty {
                    ink[y * W + x] = abs(nx) < 0.85 ? CoastInk.rock0 : CoastInk.rock1
                }
            }
            sx -= rx * 2 + rng.range(5, 16) * u
        }
        landLeft = max(0, Int(sx))
        sealRock = sealAt

        // The lighthouse: a tapering tower, the gallery and its rail, the lantern, the dome.
        towerX = Double(xL) + 0.5
        towerBaseY = Int(flatTop.rounded())
        lampY = Int((Double(H) * 0.135).rounded())
        lanternHalf = max(2, Int((4.6 * u).rounded()))
        let lanternH = max(4, Int((8.5 * u).rounded()))
        lanternTop = lampY - lanternH / 2
        galleryY = lanternTop + lanternH
        lampX = xL
        let baseHalf = 9.2 * u, topHalf = 6.2 * u
        let windows = [0.3, 0.55, 0.78]
        for y in galleryY..<towerBaseY {
            let f = Double(y - galleryY) / Double(max(1, towerBaseY - galleryY))
            let half = topHalf + (baseHalf - topHalf) * f
            for x in Int(towerX - half)..<Int((towerX + half).rounded(.up)) {
                guard x >= 0, x < W else { continue }
                let uu = Float((Double(x) + 0.5 - towerX) / half)
                let i = y * W + x
                // The door at the foot; small windows up the tower, alternating sides.
                let fromBase = towerBaseY - y
                let door = fromBase < Int(7 * u) && abs(Double(x) + 0.5 - towerX) < 2.2 * u
                    && !(fromBase >= Int(6 * u) && abs(Double(x) + 0.5 - towerX) > 1.4 * u)
                var window = false
                for (k, wf) in windows.enumerated() {
                    let wy = galleryY + Int(wf * Double(towerBaseY - galleryY))
                    let wx = towerX + (k.isMultiple(of: 2) ? -1 : 1) * 1.6 * u
                    if y >= wy, y < wy + max(2, Int(3 * u)), abs(Double(x) + 0.5 - wx) < 0.9 * u { window = true }
                }
                // A dark outline down both sides: the tower is crisp against any sky.
                let outline = x == Int(towerX - half) || x == Int((towerX + half).rounded(.up)) - 1
                if door || window || outline {
                    ink[i] = CoastInk.iron
                } else if fromBase < Int(2.2 * u) {
                    ink[i] = CoastInk.rock2 // the plinth
                } else {
                    // Five bands, white and red, white at the top and the foot.
                    ink[i] = CoastInk.tower
                    towerPixels.append(WallPixel(index: i, u: uu, red: Int(f * 5) % 2 == 1))
                }
            }
        }
        // The gallery: a deck wider than the tower top, a rail of posts above it.
        let deckHalf = Int(topHalf + 3 * u)
        for y in galleryY..<galleryY + max(1, Int(1.6 * u)) {
            for x in (xL - deckHalf)...(xL + deckHalf) where x >= 0 && x < W { ink[y * W + x] = CoastInk.iron }
        }
        let railTop = max(lampY + 2, galleryY - max(2, Int(3 * u)))
        for x in (xL - deckHalf)...(xL + deckHalf) where x >= 0 && x < W {
            ink[railTop * W + x] = CoastInk.iron
            if (x - xL).isMultiple(of: 2) || abs(x - xL) == deckHalf {
                for y in railTop..<galleryY { ink[y * W + x] = CoastInk.iron }
            }
        }
        // The lantern: glass between iron mullions (the glass itself is painted each frame).
        for y in lanternTop..<galleryY {
            for x in (xL - lanternHalf)...(xL + lanternHalf) where x >= 0 && x < W {
                let edge = abs(x - xL) == lanternHalf || y == lanternTop
                if edge { ink[y * W + x] = CoastInk.iron }
            }
        }
        // The dome and its vent ball.
        let domeH = max(3, Int(4.8 * u)), domeHalf = Double(lanternHalf) + 1
        for dy in 1...domeH {
            let y = lanternTop - dy
            let half = domeHalf * (1 - pow(Double(dy) / Double(domeH + 1), 2)).squareRoot()
            for x in Int(Double(xL) - half)...Int(Double(xL) + half) where x >= 0 && x < W && y >= 0 {
                let rim = x == Int(Double(xL) - half) || x == Int(Double(xL) + half) || dy == domeH
                ink[y * W + x] = rim ? CoastInk.iron : (x < xL ? CoastInk.redLit : CoastInk.redDark)
            }
        }
        for dy in 0..<max(2, Int(3 * u)) where lanternTop - domeH - 1 - dy >= 0 {
            ink[(lanternTop - domeH - 1 - dy) * W + xL] = CoastInk.iron
        }

        // The keeper's cottage: whitewashed walls, a dark roof, a chimney, a window.
        let wallH = Int(11 * u), roofH = Int(8 * u)
        let cBase = Int(cottageBase.rounded())
        let xC1 = min(W - 1, xC0 + cottageW)
        for y in (cBase - wallH)..<cBase where y >= 0 {
            for x in xC0..<xC1 {
                if x == xC0 || x == xC1 - 1 { ink[y * W + x] = CoastInk.iron; continue }
                ink[y * W + x] = CoastInk.tower
                cottagePixels.append(WallPixel(index: y * W + x, u: Float(x - xC0) / Float(max(1, cottageW)) * 2 - 1, red: false))
            }
        }
        for dy in 0..<roofH {
            let y = cBase - wallH - 1 - dy
            guard y >= 0 else { continue }
            let inset = Int(Double(dy) * 0.55)
            for x in (xC0 - Int(u) + inset)..<(xC1 + Int(u) - inset) where x >= 0 && x < W {
                let rim = dy == roofH - 1 || dy == 0 || x == xC0 - Int(u) + inset || x == xC1 + Int(u) - inset - 1
                ink[y * W + x] = rim ? CoastInk.iron : ((x + dy * 2).isMultiple(of: 6) ? CoastInk.redLit : CoastInk.redDark)
            }
        }
        let chX = xC0 + Int(5 * u)
        for y in (cBase - wallH - roofH - Int(3 * u))..<(cBase - wallH - roofH / 2) where y >= 0 {
            for x in chX..<(chX + max(2, Int(2.4 * u))) where x < W { ink[y * W + x] = CoastInk.rock1 }
        }
        chimney = Vec2(Double(chX) + 1.2 * u, Double(cBase - wallH - roofH - Int(3 * u)))
        let winX = xC0 + Int(8 * u), winY = cBase - wallH + Int(3 * u)
        for y in winY..<(winY + max(2, Int(4 * u))) {
            for x in winX..<(winX + max(3, Int(5 * u))) where x < W {
                ink[y * W + x] = CoastInk.iron
                windowPixels.append(y * W + x)
            }
        }
        let doorX = xC0 + Int(20 * u)
        for y in (cBase - Int(6 * u))..<cBase {
            for x in doorX..<(doorX + max(2, Int(3 * u))) where x < W { ink[y * W + x] = CoastInk.iron }
        }

        // Per column: the sprite's top, the waterline and its distance.
        for x in 0..<W {
            var first = H
            for y in 0..<H where ink[y * W + x] != Self.empty { first = y; break }
            spriteTop[x] = first
        }
        for x in tip..<W {
            footY[x] = Int(foot[x].rounded())
            hidesBeyond[x] = top[x] < Double(hz) - 1
        }
        for s in skerries {
            for x in s.x0...s.x1 where x < tip {
                footY[x] = Int(s.foot.rounded())
                hidesBeyond[x] = false
            }
        }
        for x in 0..<W where footY[x] >= 0 { zFoot[x] = cam.z(atRow: Double(footY[x]) + 0.5) }
        // The first column the land covers, per sea row (where a boat cannot be).
        for y in (hz + 1)..<H {
            for x in tip..<W where ink[y * W + x] != Self.empty && y < footY[x] + 2 {
                seaLimitX[y] = x
                break
            }
        }

        lighthouseZ = zFoot[xL]
        lighthouseX = cam.worldX(towerX, z: lighthouseZ)
        lampHeight = cam.camH + (Double(hz) - Double(lampY)) * lighthouseZ / cam.f

        // Perches.
        for k in 0..<7 {
            let x = min(W - 1, xL + Int(Double(k + 2) * 0.09 * span))
            if x >= xC0 - Int(2 * u) && x < xC1 + Int(2 * u) { continue }
            perches.append(Vec2(Double(x) + 0.5, top[x] - 0.5))
        }
        for k in 0..<3 {
            let x = min(W - 1, tip + Int(Double(k) * 0.035 * span + 2 * u))
            perches.append(Vec2(Double(x) + 0.5, top[x] - 0.5))
        }
        perches.append(Vec2(towerX - Double(deckHalf) + 1, Double(railTop) - 0.5))
        perches.append(Vec2(towerX + Double(deckHalf) - 1, Double(railTop) - 0.5))
        perches.append(Vec2(Double(xC0 + cottageW / 2), Double(cBase - wallH - roofH) - 0.5))
    }

    deinit { ink.deallocate() }

    /// Paint the tower's and the cottage's walls for light from one side (−1 the left, 1 the right): flat
    /// pixel-art shading — a lit face and a shade face, no ramp — white and red. Cheap, and done only when
    /// the side changes.
    func paintWalls(litSide: Int) {
        guard litSide != paintedSide else { return }
        paintedSide = litSide
        let s = Float(litSide)
        for p in towerPixels {
            let lit = p.u * s > -0.3
            ink[p.index] = p.red ? (lit ? CoastInk.redLit : CoastInk.redDark) : (lit ? CoastInk.towerLit : CoastInk.tower)
        }
        for p in cottagePixels {
            ink[p.index] = p.u * s > 0.35 ? CoastInk.towerLit : CoastInk.tower
        }
    }

    /// Per row: the run of columns the sprite covers (empty rows: lo ≥ hi).
    private var rowLo: [Int32] = []
    private var rowHi: [Int32] = []

    private func buildRows() {
        let W = cam.width, H = cam.height
        rowLo = [Int32](repeating: Int32(W), count: H)
        rowHi = [Int32](repeating: 0, count: H)
        for y in 0..<H {
            for x in 0..<W where ink[y * W + x] != Self.empty {
                if rowLo[y] == Int32(W) { rowLo[y] = Int32(x) }
                rowHi[y] = Int32(x + 1)
            }
        }
    }

    /// Paint the land over the sea: down to where the sea in front of it reaches (`seaTop`, per column).
    /// Row by row over each row's own run, so the reads and writes are in order.
    func blit(into f: CoastFrame, seaTop: UnsafePointer<Int>) {
        if rowLo.isEmpty { buildRows() }
        let W = cam.width, H = cam.height
        let dst = f.ink
        let src = ink
        for y in 0..<H {
            let lo = Int(rowLo[y]), hi = Int(rowHi[y])
            guard lo < hi else { continue }
            let row = y * W
            for x in lo..<hi {
                let c = src[row + x]
                if c != Self.empty, y < seaTop[x] { dst[row + x] = c }
            }
        }
    }
}
