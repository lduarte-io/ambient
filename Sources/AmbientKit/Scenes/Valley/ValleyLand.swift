import Foundation

// The valley's land, painted once per seed: a banded sky, a range of far mountains in blue haze with lit
// and shaded faces, rolling far hills, the middle hills cut by hedgerows into a patchwork of fields, and
// the meadow — a knoll on the left where the lone tree stands, and a pond in the hollow. Beside the inks
// it keeps the maps the year needs: which layer every pixel is, where snow settles first and melts last
// (drifts in the hollows and in the lee of the knoll, the hedgerows standing dark the longest), where the
// pond's ice takes hold first, and where mist lies in the low ground.

struct ValleyGeometry {
    let width: Int
    let height: Int
    /// Scene pixels per design pixel (designed at 373 rows, the Pro).
    let unit: Double
    /// Eye level: the true horizon, the line the sky mirrors about in the pond.
    let eye: Int
    var mountainTop: [Int]
    var farTop: [Int]
    var midTop: [Int]
    var meadowTop: [Int]
    /// The knoll's own top (the meadow's line where the knoll is not).
    var riseTop: [Int]
    /// How far the rises lift the meadow at each column, in pixels (smooth: no wobble).
    var riseLift: [Double]
    /// The pond per column: first and last water row, or -1.
    var pondTop: [Int]
    var pondBottom: [Int]
    let pondCenter: Vec2
    let pondRadius: Vec2
    let riseCenterX: Double
    let treeBase: Vec2

    init(size: PixelSize, seed: UInt64) {
        let W = max(8, size.width), H = max(8, size.height)
        width = W
        height = H
        let u = Double(H) / 373
        unit = u
        let h = Double(H), w = Double(W)
        eye = Int((h * 0.47).rounded())
        var rng = SplitMix64(seed: seed)
        let s1 = rng.next(), s2 = rng.next(), s3 = rng.next(), s4 = rng.next(), s5 = rng.next(), s6 = rng.next()
        let off = rng.range(0, 50)

        mountainTop = [Int](repeating: 0, count: W)
        farTop = mountainTop; midTop = mountainTop; meadowTop = mountainTop; riseTop = mountainTop
        pondTop = [Int](repeating: -1, count: W); pondBottom = pondTop
        riseLift = [Double](repeating: 0, count: W)
        let eyeD = Double(eye)
        for x in 0..<W {
            let fx = Double(x) / u + off * 40
            // A range that swells and dips: a big envelope, ridged peaks, a little crag.
            let env = Noise.smooth(fx / 250, seed: s1)
            let ridge = 1 - abs(2 * Noise.smooth(fx / 92, seed: s2) - 1)
            let ridge2 = 1 - abs(2 * Noise.smooth(fx / 31, seed: s2 &+ 2) - 1)
            let crag = Noise.smooth(fx / 7, seed: s2 &+ 1)
            let mh = 0.03 + 0.135 * pow(env, 1.1) * (0.42 + 0.43 * ridge + 0.15 * ridge2) + 0.003 * crag
            mountainTop[x] = Int(eyeD - h * mh)
            farTop[x] = Int(eyeD - h * (0.012 + 0.032 * Noise.smooth(fx / 115, seed: s3) + 0.007 * Noise.smooth(fx / 27, seed: s3 &+ 1)))
            midTop[x] = Int(eyeD + h * (0.036 - 0.046 * Noise.smooth(fx / 150, seed: s4) - 0.01 * Noise.smooth(fx / 41, seed: s4 &+ 1)))
            meadowTop[x] = Int(eyeD + h * (0.078 - 0.024 * Noise.smooth(fx / 170, seed: s5)))
        }
        // The knoll: a broad smooth bump on the left, its crest standing above the middle hills.
        riseCenterX = w * rng.range(0.2, 0.27)
        let riseHalf = w * 0.30, riseH = h * rng.range(0.07, 0.085)
        // A lower, gentler rise on the right, so the pond lies in a hollow between the two.
        let rightX = w * rng.range(0.84, 0.95), rightHalf = w * 0.22, rightH = h * rng.range(0.028, 0.04)
        for x in 0..<W {
            let t = (Double(x) - riseCenterX) / riseHalf
            let bump = abs(t) < 1 ? pow(1 - t * t, 2) : 0
            let lean = 1 + 0.12 * t // a touch steeper on the far side
            let t2 = (Double(x) - rightX) / rightHalf
            let bump2 = abs(t2) < 1 ? pow(1 - t2 * t2, 2) : 0
            riseLift[x] = max(riseH * bump * lean, rightH * bump2)
            riseTop[x] = min(meadowTop[x], Int(Double(meadowTop[x]) - riseLift[x]
                + 1.4 * u * (Noise.smooth(Double(x) / (9 * u), seed: s6) - 0.5) * min(1, riseLift[x] / (3 * u))))
        }
        let tx = Int(riseCenterX + w * 0.012)
        treeBase = Vec2(Double(tx), Double(riseTop[max(0, min(W - 1, tx))]) + 1)

        // The pond, in the hollow to the right of the knoll.
        pondCenter = Vec2(w * 0.565, h * 0.738)
        pondRadius = Vec2(w * 0.295, h * 0.084)
        for x in 0..<W {
            let dx = (Double(x) + 0.5 - pondCenter.x) / pondRadius.x
            guard abs(dx) < 1 else { continue }
            let wob = 1 + 0.07 * (Noise.smooth(Double(x) / (23 * u), seed: s6 &+ 3) - 0.5)
            let half = pondRadius.y * (1 - dx * dx).squareRoot() * wob
            guard half >= 1 else { continue }
            pondTop[x] = Int((pondCenter.y - half * 0.86).rounded())
            pondBottom[x] = Int((pondCenter.y + half).rounded())
        }
    }

    @inline(__always) func inPond(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0, x < width else { return false }
        return y >= pondTop[x] && y <= pondBottom[x] && pondTop[x] >= 0
    }

    /// The meadow's depth at a row, 0 at its far edge … 1 at the bottom of the picture.
    @inline(__always) func meadowDepth(_ y: Double) -> Double {
        let top = Double(eye) + 0.06 * Double(height)
        return clamp((y - top) / (Double(height) - top), 0, 1)
    }
}

final class ValleyLand {
    let geo: ValleyGeometry
    /// The backdrop's inks (the snow-free, weather-free land and sky).
    let backdrop: UnsafeMutablePointer<UInt8>
    /// The backdrop with the snow as it lies now: what a frame starts from.
    let layer: UnsafeMutablePointer<UInt8>
    /// What every pixel is (`VLayer`).
    let kind: UnsafeMutablePointer<UInt8>
    /// Where snow settles: lower settles first (0…254); 255 never.
    let snowAt: UnsafeMutablePointer<UInt8>
    /// The ink settled snow takes at a pixel (lit or shaded).
    let snowInk: UnsafeMutablePointer<UInt8>
    /// Where the pond's ice takes hold: lower first.
    let iceAt: UnsafeMutablePointer<UInt8>
    /// Pixels where mist may lie, and how deep (profile 1…255).
    var mistCells: [(index: Int32, depth: UInt8)] = []
    private var layerKey = (-1, -1)

    init(geo: ValleyGeometry, seed: UInt64) {
        self.geo = geo
        let n = geo.width * geo.height
        backdrop = .allocate(capacity: n); backdrop.initialize(repeating: 0, count: n)
        layer = .allocate(capacity: n); layer.initialize(repeating: 0, count: n)
        kind = .allocate(capacity: n); kind.initialize(repeating: VLayer.sky, count: n)
        snowAt = .allocate(capacity: n); snowAt.initialize(repeating: 255, count: n)
        snowInk = .allocate(capacity: n); snowInk.initialize(repeating: VInk.snow, count: n)
        iceAt = .allocate(capacity: n); iceAt.initialize(repeating: 255, count: n)
        paint(seed: seed)
        layer.update(from: backdrop, count: n)
    }

    deinit {
        backdrop.deallocate(); layer.deallocate(); kind.deallocate()
        snowAt.deallocate(); snowInk.deallocate(); iceAt.deallocate()
    }

    @inline(__always) private func put(_ x: Int, _ y: Int, _ ink: UInt8, _ k: UInt8) {
        guard x >= 0, y >= 0, x < geo.width, y < geo.height else { return }
        let i = y * geo.width + x
        backdrop[i] = ink
        kind[i] = k
    }

    @inline(__always) private func setSnow(_ x: Int, _ y: Int, _ at: Double, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < geo.width, y < geo.height else { return }
        let i = y * geo.width + x
        snowAt[i] = UInt8(clamp(Int(at * 254), 0, 254))
        snowInk[i] = ink
    }

    // MARK: Painting the backdrop

    private func paint(seed: UInt64) {
        let W = geo.width, H = geo.height, u = geo.unit, eye = geo.eye
        var rng = SplitMix64(seed: seed)
        let drift = TileNoise(size: 64, period: 4, seed: rng.next())
        let fine = TileNoise(size: 32, period: 8, seed: rng.next())

        // The sky: seven bands, zenith to horizon, with a narrow dithered seam between each.
        for y in 0..<H {
            let pos = pow(Double(y) / Double(max(1, eye)), 1.35) * 7
            let i = min(6, Int(pos))
            let t = Float(clamp((pos - Double(i) - 0.3) / 0.4, 0, 1))
            for x in 0..<W {
                let ink = i >= 6 ? VInk.sky6 : (valleyBayer(x, y) < t ? VInk.sky(i + 1) : VInk.sky(i))
                put(x, y, ink, VLayer.sky)
            }
        }

        // The mountains: faces turned to the light (the left) lit, the others shaded, the line between
        // running down from each crest; snow takes the peaks first.
        let mtnMin = geo.mountainTop.min() ?? 0
        // The faces follow the range's big shapes, not every crag: a smoothed profile decides them.
        let reach = max(3, Int(9 * u))
        var smooth = [Double](repeating: 0, count: W)
        for x in 0..<W {
            var sum = 0.0, n = 0.0
            for k in -reach...reach { sum += Double(geo.mountainTop[clamp(x + k, 0, W - 1)]); n += 1 }
            smooth[x] = sum / n
        }
        for x in 0..<W {
            for y in max(0, geo.mountainTop[x])..<min(H, eye + 1) {
                let below = Double(y - geo.mountainTop[x])
                let sx = clamp(Int(Double(x) - below * 0.7), 2, W - 3)
                let slope = (smooth[sx + 2] - smooth[sx - 2]) / 4
                let lit = slope + Double(valleyBayer(x, y) - 0.5) * 0.25 < 0.12
                put(x, y, lit ? VInk.mtn : VInk.mtnShade, VLayer.mountain)
                let height = Double(eye - y) / Double(max(1, eye - mtnMin))
                let at = 1.02 - height * 1.05 + Double(fine.sample(Double(x) * 0.3, Double(y) * 0.3)) * 0.22
                    + below / (60 * u) * 0.2 + Double(valleyBayer(x, y)) * 0.05
                setSnow(x, y, at, lit ? VInk.snow : VInk.snowShade)
            }
        }

        // The far hills: low and rolling, a grain of copses along their crests.
        // (Each layer is painted only down to where the next nearer one takes over.)
        for x in 0..<W {
            for y in max(0, geo.farTop[x])..<min(H, max(geo.farTop[x] + 1, geo.midTop[x] + 2)) {
                let d = Double(y - geo.farTop[x]) / u
                let shade = d > 7 && valleyBayer(x, y) < 0.25
                put(x, y, shade ? VInk.farShade : VInk.far, VLayer.farHills)
                setSnow(x, y, 0.18 + Double(drift.sample(Double(x) * 0.08, Double(y) * 0.2)) * 0.25, VInk.snowFar)
            }
        }
        var cx = rng.range(0, 10 * u)
        while cx < Double(W) {
            let x0 = Int(cx), n = rng.int(2, 5)
            for k in 0..<n {
                let x = x0 + k * 2
                guard x >= 0, x < W else { continue }
                let top = geo.farTop[x] - (k == 0 || k == n - 1 ? 1 : 2)
                for y in top..<geo.farTop[x] + 1 {
                    put(x, y, VInk.farShade, VLayer.farHills); put(x + 1, y, VInk.farShade, VLayer.farHills)
                    setSnow(x, y, 0.9, VInk.snowFar); setSnow(x + 1, y, 0.9, VInk.snowFar)
                }
            }
            cx += rng.range(14, 60) * u
        }

        // The middle hills: a patchwork of fields between hedgerows, dark copses along them.
        let hedgeRows = [0.3, 0.62].map { $0 + rng.range(-0.06, 0.06) }
        var hedgeCols: [Double] = []
        var hx = rng.range(0, 40) * u
        while hx < Double(W) { hedgeCols.append(hx); hx += rng.range(38, 90) * u }
        let fieldSeed = rng.next()
        for x in 0..<W {
            let top = geo.midTop[x], bottom = max(top + 1, geo.meadowTop[x] + 3)
            for y in max(0, top)..<min(H, max(top + 1, geo.meadowTop[x] + 2)) {
                let v = Double(y - top) / Double(bottom - top)
                let wobble = 0.05 * (Noise.smooth(Double(x) / (37 * u), seed: fieldSeed) - 0.5)
                var row = 0
                for r in hedgeRows where v > r + wobble { row += 1 }
                // Hedges across the slope lean with it, like field boundaries seen from a little above.
                let lean = Double(y - top) * 0.8
                var col = 0, onHedge = false
                for (k, c) in hedgeCols.enumerated() {
                    let hcx = c + lean * (k % 2 == 0 ? 1 : -1) * 0.5
                    if Double(x) > hcx { col = k + 1 }
                    if abs(Double(x) - hcx) < 0.6 { onHedge = true }
                }
                for r in hedgeRows where abs(v - (r + wobble)) < 0.55 / Double(bottom - top) { onHedge = true }
                let field = Int(Noise.hash(row, col, fieldSeed) * 4)
                let b = valleyBayer(x, y)
                var ink: UInt8
                switch field {
                case 0: ink = VInk.mid
                case 1: ink = b < 0.25 ? VInk.midShade : VInk.mid
                case 2: ink = b < 0.75 ? VInk.midShade : VInk.mid
                default: ink = (y & 1) == 0 ? VInk.midShade : VInk.mid // ploughed
                }
                if y == top { ink = VInk.mid }
                if onHedge { ink = VInk.midShade }
                put(x, y, ink, VLayer.midHills)
                let at = 0.3 + Double(drift.sample(Double(x) * 0.06, Double(y) * 0.15)) * 0.3 + (onHedge ? 0.62 : 0)
                    + (field == 3 ? 0.08 : 0) + Double(b) * 0.06
                setSnow(x, y, at, field == 3 && (y & 1) == 0 ? VInk.snowFar : VInk.snowMid)
            }
        }
        // Copses on the hedgerows and the crest.
        for _ in 0..<Int(Double(W) / (14 * u)) {
            let x = rng.int(0, W - 1)
            let top = geo.midTop[x], bottom = max(top + 1, geo.meadowTop[x])
            let y = rng.chance(0.4) ? top : top + Int(Double(bottom - top) * hedgeRows[rng.int(0, 1)])
            let r = rng.range(1.2, 2.6) * u
            for dy in Int(-r - 1)...0 {
                for dx in Int(-r - 1)...Int(r + 1) where Double(dx * dx + dy * dy) <= r * r + 0.5 {
                    put(x + dx, y + dy, VInk.midShade, VLayer.midHills)
                    setSnow(x + dx, y + dy, dy == Int(-r) - 1 ? 0.55 : 1.0, VInk.snowMid)
                }
            }
        }

        // The meadow and the knoll: lit near the top, deepening toward her feet; the knoll's crest
        // catches the light on its rim, its far flank lies in shade.
        let snowSeed = rng.next()
        var noiseRow = [(Double, Double)](repeating: (0, 0), count: H)
        for x in 0..<W {
            let mt = geo.meadowTop[x], rt = geo.riseTop[x]
            let onRise = geo.riseLift[x] > 1.5 * u
            let slope = (geo.riseLift[min(W - 1, x + 4)] - geo.riseLift[max(0, x - 4)]) / 8
            for y in max(0, rt)..<H {
                let b = valleyBayer(x, y)
                var ink: UInt8
                let k = onRise && y < mt + Int(3 * u) ? VLayer.rise : VLayer.meadow
                var flank = false
                if onRise && y < mt {
                    let d = Double(y - rt)
                    // The far flank turns from the light; lower down the knoll faces her more, so the
                    // terminator curves rather than dropping straight.
                    let face = slope * 5 + d / max(1, geo.riseLift[x]) * 0.6
                    flank = face + Double(b - 0.5) * 0.35 < -0.55
                    if d < 1.5 * u { ink = VInk.grass3 }
                    else if flank { ink = VInk.grass1 }
                    else { ink = d < 6 * u && b < 0.5 ? VInk.grass3 : VInk.grass2 }
                } else {
                    let v = Double(y - mt) / Double(max(1, H - mt))
                    if y - mt < Int(1.2 * u) { ink = VInk.grass3 }
                    else if v < 0.18 { ink = b < Float(v / 0.18) * 0.35 ? VInk.grass1 : VInk.grass2 }
                    else if v < 0.55 { ink = b < 0.35 + Float((v - 0.18) / 0.37) * 0.65 ? VInk.grass1 : VInk.grass2 }
                    else { ink = b < Float((v - 0.55) / 0.45) * 0.8 ? VInk.grass0 : VInk.grass1 }
                }
                put(x, y, ink, k)
                // Snow: patches first in the hollows, the deepest drift in the knoll's lee; the wind
                // combs thin ripples into it here and there.
                // Smooth noise (not the bilinear tile): thresholded, its edges stay round. It is found on
                // even columns and shared with the odd one beside it (the dither hides the step).
                let fx = Double(x & ~1) / u, fy = Double(y) / u
                let dn: Double, rippleN: Double
                if x & 1 == 0 || y >= noiseRow.count {
                    dn = Noise.smooth(fx / 70, fy / 26, seed: snowSeed) * 0.7 + Noise.smooth(fx / 23, fy / 9, seed: snowSeed &+ 1) * 0.3
                    rippleN = Noise.smooth(fx / 48, fy / 15, seed: snowSeed &+ 2)
                    if y < noiseRow.count { noiseRow[y] = (dn, rippleN) }
                } else {
                    (dn, rippleN) = noiseRow[y]
                }
                let at = 0.36 + (dn - 0.5) * 0.6 + Double(b) * 0.07
                let depth = geo.meadowDepth(Double(y))
                let wav = Double(y) + 7 * u * (Double(fine.sample(Double(x) * 0.04, Double(y) * 0.03)) - 0.5)
                let spacing = (4 + 12 * depth) * u
                let ripple = wav.truncatingRemainder(dividingBy: spacing) < 1 && rippleN > 0.62
                    && valleyHash(x / Int(max(3, 5 * u)), y, 41) < 0.7
                setSnow(x, y, at, flank || ripple ? VInk.snowShade : VInk.snow)
            }
        }

        // The grain of the meadow, in its own small type: ticks and commas, larger toward her feet.
        let glyphs: [VGlyph] = [.tick, .comma, .quote, .grave, .tick, .comma]
        var gy = Double(eye) + 0.08 * Double(H)
        while gy < Double(H) {
            let depth = geo.meadowDepth(gy)
            let step = (3 + 9 * depth) * u
            var gx = rng.range(0, step)
            while gx < Double(W) {
                let x = Int(gx), y = Int(gy + rng.range(-1, 1) * depth * 2 * u)
                if x < W, y < H, y > geo.riseTop[x] + 1, !geo.inPond(x, y), !geo.inPond(x, y + 3),
                   kind[y * W + x] >= VLayer.rise {
                    let g = glyphs[rng.int(0, glyphs.count - 1)]
                    let large = depth > 0.62
                    let light = rng.chance(depth < 0.5 ? 0.7 : 0.35)
                    let base = backdrop[y * W + x]
                    let ink: UInt8 = light ? (base == VInk.grass3 ? VInk.grass2 : min(VInk.grass3, base + 1))
                                           : max(VInk.grass0, base &- 1)
                    if depth > 0.12 { glyphInto(g, large: large, x, y, ink) }
                    else if rng.chance(0.6) { put(x, y, ink, kind[y * W + x]) }
                }
                gx += step * rng.range(0.6, 1.5)
            }
            gy += max(1, (2 + 5 * depth) * u * rng.range(0.8, 1.2))
        }

        // The pond, its banks, and where its ice takes hold first (at the edges).
        for x in 0..<W where geo.pondTop[x] >= 0 {
            for y in max(0, geo.pondTop[x] - 1)...min(H - 1, geo.pondBottom[x] + Int(1.5 * u)) {
                if y < geo.pondTop[x] || y > geo.pondBottom[x] {
                    // The banks stay dark under all but the deepest snow: the pond keeps its outline.
                    put(x, y, VInk.grass0, VLayer.meadow)
                    setSnow(x, y, y < geo.pondTop[x] ? 0.93 : 1.0, VInk.snowShade)
                    continue
                }
                put(x, y, VInk.water, VLayer.pond)
                let dx = (Double(x) + 0.5 - geo.pondCenter.x) / geo.pondRadius.x
                let dy = (Double(y) + 0.5 - geo.pondCenter.y) / geo.pondRadius.y
                let r = min(1, (dx * dx + dy * dy).squareRoot())
                let at = (1 - r) * 0.9 + Double(fine.sample(Double(x) * 0.2, Double(y) * 0.5)) * 0.14 + Double(valleyBayer(x, y)) * 0.04
                iceAt[y * W + x] = UInt8(clamp(Int(at * 254), 0, 254))
                setSnow(x, y, 0.42 + (1 - r) * 0.65 + Double(fine.sample(Double(x) * 0.12, Double(y) * 0.4)) * 0.22, VInk.snow)
            }
        }

        // Mist lies in the low ground: in the hollow behind each nearer rise of land, and over the pond.
        mistCells.reserveCapacity(W * Int(46 * u))
        for x in 0..<W {
            func band(_ from: Int, _ to: Int, _ peak: Int, _ depth: Double) {
                for y in max(0, from)..<min(H, to) {
                    let half = Double(y < peak ? peak - from : to - peak)
                    let d = pow(max(0, 1 - abs(Double(y - peak)) / max(1, half)), 1.4)
                    guard d > 0.02 else { continue }
                    mistCells.append((Int32(y * W + x), UInt8(clamp(Int(d * depth * 255), 1, 255))))
                }
            }
            band(geo.midTop[x] - Int(16 * u), geo.midTop[x] + Int(3 * u), geo.midTop[x] - Int(3 * u), 0.9)
            band(geo.meadowTop[x] - Int(15 * u), geo.meadowTop[x] + Int(5 * u), geo.meadowTop[x] - Int(2 * u), 0.85)
            if geo.pondTop[x] >= 0 { band(geo.pondTop[x] - Int(9 * u), geo.pondTop[x] + Int(14 * u), geo.pondTop[x] + Int(2 * u), 1.0) }
        }
    }

    private func glyphInto(_ g: VGlyph, large: Bool, _ x: Int, _ y: Int, _ ink: UInt8) {
        let s = g.shape(large: large)
        for k in 0..<s.dx.count {
            let px = x + Int(s.dx[k]), py = y + Int(s.dy[k])
            guard px >= 0, py >= 0, px < geo.width, py < geo.height else { continue }
            let i = py * geo.width + px
            guard kind[i] >= VLayer.rise, kind[i] != VLayer.pond else { continue }
            backdrop[i] = ink
        }
    }

    // MARK: The snow as it lies

    /// Bring `layer` up to the snow on the land (`land` 0…1) and on the mountains (`peaks` 0…1).
    func settle(land: Double, peaks: Double) {
        let kl = Int((land * 160).rounded()), kp = Int((peaks * 80).rounded())
        guard kl != layerKey.0 || kp != layerKey.1 else { return }
        layerKey = (kl, kp)
        let n = geo.width * geo.height
        layer.update(from: backdrop, count: n)
        guard kl > 0 || kp > 0 else { return }
        // Even the deepest snow leaves the hedgerows, the copses and the pond's near bank dark.
        let lv = UInt8(clamp(Int(land * 0.96 * 254), 0, 255)), pv = UInt8(clamp(Int(peaks * 254), 0, 255))
        for i in 0..<n {
            let k = kind[i]
            guard k != VLayer.sky, k != VLayer.pond else { continue }
            let level = k == VLayer.mountain ? pv : lv
            if snowAt[i] < level { layer[i] = snowInk[i] }
        }
    }
}
