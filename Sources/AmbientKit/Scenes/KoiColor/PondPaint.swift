import Foundation

// The colour pond's water, pads and small things. The models are the shared pond's (`Lilypad`, `Flower`,
// `Leaf`, `Ripple`, the caustics' `CellPoints`); only the painting is here.

/// The water: a pond floor (still — it is the pond's geography, and dark) running from sandy shallows
/// with pebbles along the bank, out through five banded depths to deep teal far from it, with the bank
/// itself and its shadow painted in; and over it the light web — the 1-bit pond's slowly wobbling cell
/// edges, bent into curves by a slow warp, kept to scattered pools of light and cut to hard tones. The web is found at half resolution, then exactly at every pixel near a
/// line (so its lines are clean one-pixel curves), a sixteenth of the pond a frame: it creeps on at
/// a steady small cost instead of jumping once a second.
final class ColorWater {
    /// The coarse pass's resolution (the pixel pass below assumes exactly 2).
    static let reduction = 2
    /// Frames to sweep the whole web once (24: two seconds a sweep — the web creeps, it never jumps).
    static let slices = 24
    let width: Int
    let height: Int
    let unit: Double
    /// The depth band of every pixel (`Ink.water1` … `Ink.water5`).
    let floor: IndexCanvas
    /// The floor with the light web on it: what a frame starts from.
    let layer: IndexCanvas
    /// How much of the light web each pixel takes: none on land or in the bank's shadow, less in the deep.
    private var gain: [Float]
    /// The web's brightness at half resolution, (width / 2 + 2) × (height / 2 + 2).
    private var half: [Float]
    private let hw: Int
    private let hh: Int
    private let patches: TileNoise
    private let warp: TileNoise
    private let seed: UInt64
    private var nextRow = 0
    private var primed = false
    /// The moment the current sweep paints, and its cell points once found.
    private var sweep: (time: Double, light: Double, points: CellPoints?) = (0, 0, nil)

    init(size: PixelSize, unit: Double, seed: UInt64, bank: PondBank) {
        width = size.width
        height = size.height
        self.unit = unit
        self.seed = seed &+ 41
        floor = IndexCanvas(width: width, height: height)
        layer = IndexCanvas(width: width, height: height)
        hw = (width + Self.reduction - 1) / Self.reduction + 1
        hh = (height + Self.reduction - 1) / Self.reduction + 1
        half = [Float](repeating: 0, count: hw * hh)
        gain = [Float](repeating: 0, count: width * height)
        patches = TileNoise(size: 64, period: 3, seed: seed &+ 23)
        warp = TileNoise(size: 64, period: 4, seed: seed &+ 29)
        paintFloor(seed: seed, bank: bank)
        layer.copy(from: floor)
    }

    /// The floor: sand by the bank (pebbles showing), a deeper sandy green a step out, then five bands of
    /// teal, deepest far from any bank — every boundary a narrow ordered-dither seam, bent by broad
    /// noise. The bank's own shadow and the lantern's long one are painted in (they never move).
    private func paintFloor(seed: UInt64, bank: PondBank) {
        let depth = TileNoise(size: 128, period: 2, seed: seed &+ 5)
        let k = 72 / (280 * unit)
        var rng = SplitMix64(seed: seed &+ 77)
        let ox = rng.range(0, 128), oy = rng.range(0, 128)
        let off = KoiPainter.light * -1
        let reachA = 1.7 * unit, reachB = 3.4 * unit
        let lan = bank.lantern, lanAxis = off * (27 * unit), lanR = bank.lanternRadius * 0.7
        let lanLen2 = max(1e-6, lanAxis.dot(lanAxis))
        let shadowOf = Ink.floorShadow
        for y in 0..<height {
            for x in 0..<width {
                let i = y * width + x
                let l = bank.land.px[i]
                if l != 0 {
                    floor.px[i] = l
                    continue
                }
                let s = Double(bank.shore[i]) / unit
                let f = Double(depth.sample(Double(x) * k + ox, Double(y) * k + oy))
                let b = Double(Bayer.at(x, y)) - 0.5
                let out = s + (f - 0.5) * 18 + b * 2.6
                var ink: UInt8
                var g: Float = 1
                if out < 15 {
                    ink = out < 7 ? Ink.sand : Ink.sandDeep
                    let speck = Noise.hash(x, y, seed &+ 13)
                    if Noise.hash(x / 3, y / 3, seed &+ 14) > 0.9, x % 3 < 2, y % 3 < 2 { ink = Ink.pebble }
                    else if speck > 0.975 { ink = Ink.pebble } else if speck < 0.012 { ink = Ink.stone }
                } else {
                    let level = 4.95 - (out - 15) / 17 + (f - 0.5) * 2.4 + b * 0.4
                    let band = clamp(Int(level.rounded(.down)), 0, 4)
                    ink = Ink.water1 + UInt8(band)
                    g = 0.62 + 0.095 * Float(band)
                }
                // In the bank's shadow (down and to the right of it), or the lantern's long one.
                let fx = Double(x) + 0.5, fy = Double(y) + 0.5
                var shadowed = bank.land.get(ifloor(fx - off.x * reachA), ifloor(fy - off.y * reachA)) != 0
                    || bank.land.get(ifloor(fx - off.x * reachB), ifloor(fy - off.y * reachB)) != 0
                if !shadowed {
                    let v = Vec2(fx, fy) - lan
                    let t = clamp(v.dot(lanAxis) / lanLen2, 0, 1)
                    shadowed = (v - lanAxis * t).length < lanR * (1 - 0.35 * t)
                }
                if shadowed {
                    ink = shadowOf[Int(ink)]
                    g = 0
                }
                floor.px[i] = ink
                gain[i] = g
            }
        }
    }

    /// A tethered pad's shadow on the floor, painted in for good (the pad sways a pixel or two over it).
    func bakeShadow(of sprite: ColorPadSprite, at position: Vec2, dx: Int, dy: Int) {
        let ox = Int(position.x.rounded()) - sprite.side / 2 + dx, oy = Int(position.y.rounded()) - sprite.side / 2 + dy
        for y in 0..<sprite.side {
            let ty = oy + y
            guard ty >= 0, ty < height else { continue }
            for x in 0..<sprite.side where sprite.px[y * sprite.side + x] != 0 {
                let tx = ox + x
                guard tx >= 0, tx < width else { continue }
                let i = ty * width + tx
                guard gain[i] > 0 else { continue }
                floor.px[i] = Ink.floorShadow[Int(floor.px[i])]
                gain[i] = 0
            }
        }
    }

    /// Bring the next slice of the web up to time `t`; the first call paints all of it. `light` 0…1
    /// scales the web: 1 in sun, 0 under cloud.
    func refresh(time t: Double, light: Double) {
        guard primed else {
            primed = true
            sweep = (t, light, nil)
            computeRows(0, hh)
            pixelRows(0, height)
            return
        }
        // Each sweep paints one moment of the web (its cell points found once, at the sweep's start).
        if nextRow == 0 { sweep = (t, light, nil) }
        let n = (hh + Self.slices - 1) / Self.slices
        let a = nextRow, b = min(hh, a + n)
        computeRows(a, b)
        // Full rows y read half rows y / 2 and y / 2 + 1: everything touching rows a ..< b.
        pixelRows(max(0, 2 * (a - 1)), min(height, 2 * b))
        nextRow = b >= hh ? 0 : b
    }

    /// Hands `body` the web's brightness at a point of the 1-bit pond's quarter-resolution lattice (where
    /// its cell points live, so the web wobbles as that pond's does), for the current sweep's moment.
    private func withWeb<R>(_ body: ((Double, Double) -> Float) -> R) -> R {
        let t = sweep.time, light = sweep.light
        let q = Water.reduction
        if sweep.points == nil {
            sweep.points = CellPoints(width: (width + q - 1) / q + 1, height: (height + q - 1) / q + 1,
                                      time: t, unit: unit, seed: seed)
        }
        let points = sweep.points!
        let cell = points.cell
        let kp = 0.075 * Double(q) / unit
        let op = Vec2(t * 0.2, -t * 0.12)
        let kw = 16 / (0.9 * cell) // about one warp wave per cell
        let ow = Vec2(t * 0.045, t * 0.03)
        let amp = 0.6 * cell
        let edge = 0.1 * cell
        let cols = points.cols, rows = points.rows, baseX = points.baseX, baseY = points.baseY
        let dx0 = points.drift.x, dy0 = points.drift.y, inv = 1 / cell
        let warp = self.warp, patches = self.patches
        return points.px.withUnsafeBufferPointer { px in
            points.py.withUnsafeBufferPointer { py in
                // The two nearest cell points (squared distances), searching the 3×3 cells around the
                // point: `CellPoints.nearestTwo`, unrolled for this loop.
                @inline(__always) func nearestTwo(_ qx: Double, _ qy: Double) -> (Double, Double) {
                    let r0 = Int(((qy + dy0) * inv).rounded(.down)) + 1 - baseY
                    let c0 = Int(((qx + dx0) * inv).rounded(.down)) + 1 - baseX
                    let ra = max(0, r0 - 1), rb = min(rows - 1, max(0, r0 + 1))
                    let ca = max(0, c0 - 1), cb = min(cols - 1, max(0, c0 + 1))
                    var f1 = Double.greatestFiniteMagnitude, f2 = f1
                    var r = ra
                    while r <= rb {
                        var j = r * cols + ca
                        let end = r * cols + cb
                        while j <= end {
                            let ex = px[j] - qx, ey = py[j] - qy
                            let d = ex * ex + ey * ey
                            if d < f2 { if d < f1 { f2 = f1; f1 = d } else { f2 = d } }
                            j += 1
                        }
                        r += 1
                    }
                    return (f1, f2)
                }
                return body { fx, fy in
                    // Light gathers in drifting pools and is gone between them (so it never nets the whole
                    // pond); hot along a line. The pool is asked first: where there is none the answer is
                    // 0 whatever the web does, so the costly search for the web is skipped (VX-1002).
                    let pm = Double(patches.sample(fx * kp + op.x, fy * kp + op.y))
                    let pool = clamp((pm - 0.47) * 3.2, 0, 1.25)
                    guard pool > 0 else { return 0 }
                    let wx = Double(warp.sample(fx * kw + ow.x, fy * kw + ow.y)) - 0.5
                    let wy = Double(warp.sample(fx * kw + 31.7 - ow.y, fy * kw + 17.3 + ow.x)) - 0.5
                    let (f1, f2) = nearestTwo(fx + wx * amp, fy + wy * amp)
                    let e = 1 - (f2.squareRoot() - f1.squareRoot()) / edge
                    guard e > 0 else { return 0 }
                    let hot = Double(patches.sample(fx * kp * 3 - op.y, fy * kp * 3 + op.x))
                    return Float(e * pool * clamp((hot - 0.2) * 2.4, 0, 1.3) * light)
                }
            }
        }
    }

    /// The coarse pass: the web's brightness at half-resolution rows `a ..< b`.
    private func computeRows(_ a: Int, _ b: Int) {
        let hw = self.hw
        guard sweep.light > 0.02 else {
            half.withUnsafeMutableBufferPointer { half in
                for i in (a * hw)..<(b * hw) { half[i] = 0 }
            }
            return
        }
        withWeb { value in
            half.withUnsafeMutableBufferPointer { half in
                for y in a..<b {
                    let fy = Double(y) * 0.5
                    for x in 0..<hw { half[y * hw + x] = value(Double(x) * 0.5, fy) }
                }
            }
        }
    }

    /// Full-resolution rows `a ..< b` of the layer: the floor, with the web cut to its two tones (deeper
    /// water taking less light). A pixel the coarse pass found far from any line is floor at once; near
    /// one, it is found exactly, so lines come out as clean pixel curves rather than blocky blends.
    private func pixelRows(_ a: Int, _ b: Int) {
        let w = width, hw = self.hw
        let dark = sweep.light <= 0.02
        withWeb { value in
            half.withUnsafeBufferPointer { half in
              gain.withUnsafeBufferPointer { gain in
                for y in a..<b {
                    let y0 = y >> 1
                    let row0 = y0 * hw, row1 = row0 + hw
                    let out = layer.px + y * w, bands = floor.px + y * w
                    let fy = Double(y) * 0.25
                    for x in 0..<w {
                        let band = bands[x]
                        let x0 = x >> 1
                        let p = half[row0 + x0]
                        // Deeper water takes less light; land and shadow none.
                        let depth = gain[y * w + x]
                        // Between grid points the web is at most about twice its brightest corner: where
                        // even that stays under the first tone, this pixel is floor.
                        let corners = p + half[row0 + x0 + 1] + half[row1 + x0] + half[row1 + x0 + 1]
                        if dark || corners * depth < 0.25 {
                            out[x] = band
                            continue
                        }
                        // A pixel on the coarse grid already has its value; any other is found.
                        let v = ((x | y) & 1 == 0 ? p : value(Double(x) * 0.25, fy)) * depth
                        // Two hard tones, and a third, broken one where the line thins out.
                        out[x] = v > 0.85 ? Ink.causticHi
                            : (v > 0.55 || (v > 0.36 && Bayer.at(x, y) < 0.5) ? Ink.caustic : band)
                    }
                }
              }
            }
        }
    }
}

/// A lilypad and its lotus as an ink sprite, repainted only when the pad has turned a little (the
/// light is fixed in the world, so a turned pad is lit differently).
final class ColorPadSprite {
    /// How a pad is painted: the pond's own drifting pads in full light; the tethered clusters a shade
    /// down (they hardly move, so they stay under the burn-in bar); a young one small and red-edged, its
    /// rim turned up.
    enum Style { case floating, tethered, young }
    /// A bloom's colours: pink lotus, white lotus, yellow water lily.
    enum Tone { case pink, white, yellow }

    let side: Int
    let px: UnsafeMutablePointer<UInt8>
    private var angleKey = Int.min

    init(pad: Lilypad) {
        side = Int(2 * (pad.radius * 1.06 + 2)) + 3
        px = .allocate(capacity: side * side)
        px.initialize(repeating: 0, count: side * side)
    }

    deinit { px.deallocate() }

    static let lightAngle = KoiPainter.light.heading

    /// `open` 0 … 1: a bud, to full bloom.
    func update(pad: Lilypad, flower: Flower?, tone: Tone, open: Double = 1, style: Style = .floating) {
        let key = Int((pad.angle * 40).rounded()) &* 16 &+ Int((clamp(open, 0, 1) * 8).rounded())
        guard key != angleKey else { return }
        angleKey = key
        px.update(repeating: 0, count: side * side)
        let c = Double(side) / 2
        let radius = pad.radius
        let veins = Double(pad.veins)
        for y in 0..<side {
            let dy = Double(y) + 0.5 - c
            for x in 0..<side {
                let dx = Double(x) + 0.5 - c
                let d = (dx * dx + dy * dy).squareRoot()
                guard d <= radius * 1.06 else { continue }
                let world = atan2(dy, dx)
                let local = angleDelta(from: pad.angle, to: world)
                let re = pad.rim(at: local)
                guard d <= re else { continue }
                if abs(local) < pad.notch, d > radius * 0.1 { continue }
                let toLight = cos(world - Self.lightAngle)
                let lit = toLight * (d / re) + Double(Bayer.at(x, y) - 0.5) * 0.3 > 0.12
                var ink = lit ? Ink.padLight : Ink.padMid
                if re - d < 1.0 {
                    ink = Ink.padDark
                } else if abs(abs(local) - pad.notch) < 0.9 / max(d, 1) {
                    ink = Ink.padDark
                } else if re - d < 2.0, toLight > 0.35 {
                    ink = Ink.padHi
                } else if d < radius * 0.1 {
                    ink = Ink.padHi
                } else if d > radius * 0.14 {
                    let vein = (local + .pi) / (2 * .pi) * veins
                    if abs(vein - vein.rounded()) * (2 * .pi / veins) * d < 0.5 { ink = lit ? Ink.padMid : Ink.padVein }
                }
                switch style {
                case .floating: break
                case .tethered:
                    ink = ink == Ink.padHi ? Ink.padLight : (ink == Ink.padLight ? Ink.padMid
                        : (ink == Ink.padMid ? Ink.padVein : Ink.padDark))
                case .young:
                    // Red-brown at the rim, its lit side turned up and catching the light.
                    if re - d < 1.0 { ink = toLight > 0.2 ? Ink.hiSh : Ink.brownSh }
                    else if re - d < 2.1, toLight > 0.2 { ink = Ink.padHi }
                }
                px[y * side + x] = ink
            }
        }
        if let flower { paint(flower, angle: pad.angle, tone: tone, open: clamp(open, 0, 1)) }
    }

    private func paint(_ f: Flower, angle: Double, tone: Tone, open: Double) {
        let centre = Vec2(Double(side) / 2, Double(side) / 2) + f.offset.rotated(by: angle)
        if open < 0.2 {
            // Shut: a bud, dark pink with a paler tip.
            let c = centre
            for (dx, dy, ink) in [(0, 0, Ink.pink), (1, 0, Ink.pinkDark), (0, 1, Ink.pinkDark), (-1, 0, Ink.pinkDark),
                                  (0, -1, Ink.pinkDark), (1, 1, Ink.padDark), (-1, 1, Ink.padDark), (1, -1, Ink.padDark),
                                  (-1, -1, Ink.padDark)] {
                let x = ifloor(c.x) + dx, y = ifloor(c.y) + dy
                if x >= 0, y >= 0, x < side, y < side { px[y * side + x] = ink }
            }
            return
        }
        let r = f.radius * (0.45 + 0.55 * open)
        let n = Double(f.petals)
        let petal = tone == .white ? Ink.white : (tone == .yellow ? Ink.yellow : Ink.pink)
        let petalEdge = tone == .white ? Ink.whiteSh : (tone == .yellow ? Ink.gold : Ink.pinkDark)
        let inner = tone == .yellow ? Ink.white : Ink.pinkLight // a white lotus blushes at its heart too
        let innerEdge = tone == .white ? Ink.white : (tone == .yellow ? Ink.yellow : Ink.pink)
        let ya = max(0, ifloor(centre.y - r - 3)), yb = min(side - 1, ifloor(centre.y + r + 3))
        let xa = max(0, ifloor(centre.x - r - 3)), xb = min(side - 1, ifloor(centre.x + r + 3))
        guard ya <= yb, xa <= xb else { return }
        // Its shadow on the pad, down and to the right.
        let sc = centre + Vec2(1.4, 2.0)
        for y in ya...yb {
            for x in xa...xb where px[y * side + x] != 0 {
                let dx = Double(x) + 0.5 - sc.x, dy = Double(y) + 0.5 - sc.y
                if dx * dx + dy * dy <= r * r * 0.9 { px[y * side + x] = Ink.shaded[Int(px[y * side + x])] }
            }
        }
        for y in ya...yb {
            let dy = Double(y) + 0.5 - centre.y
            for x in xa...xb {
                let dx = Double(x) + 0.5 - centre.x
                let d = (dx * dx + dy * dy).squareRoot()
                guard d <= r else { continue }
                let a = atan2(dy, dx) - angle - f.twist * 2 * .pi
                var ink = Ink.padDark
                if d < r * 0.24 {
                    ink = d < r * 0.1 ? Ink.gold : Ink.yellow
                } else {
                    let outer = a / (2 * .pi) * n, oFrac = abs(outer - outer.rounded())
                    let oWidth = 0.44 * pow(sin(.pi * min(1, d / r)), 0.55)
                    var done = false
                    if d < r * 0.66 {
                        let inn = a / (2 * .pi) * n + 0.5, iFrac = abs(inn - inn.rounded())
                        let iWidth = 0.4 * pow(sin(.pi * min(1, d / (r * 0.66))), 0.5)
                        if iFrac < iWidth {
                            ink = iFrac > iWidth - 0.1 ? innerEdge : inner
                            done = true
                        }
                    }
                    if !done {
                        // Between the petal tips the pad (or past its rim, the water) shows.
                        guard oFrac < oWidth else { continue }
                        ink = oFrac > oWidth - 0.09 ? petalEdge : petal
                    }
                }
                px[y * side + x] = ink
            }
        }
    }

    func castShadow(at position: Vec2, onto canvas: IndexCanvas, floor: IndexCanvas, dx: Int, dy: Int) {
        let ox = Int(position.x.rounded()) - side / 2 + dx, oy = Int(position.y.rounded()) - side / 2 + dy
        let w = canvas.width, h = canvas.height
        let shadowOf = Ink.floorShadow
        for y in 0..<side {
            let ty = oy + y
            guard ty >= 0, ty < h else { continue }
            let row = px + y * side
            var x = 0
            while x < side {
                // Eight empty sprite pixels at a time (VX-1002).
                if x + 8 <= side, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                defer { x += 1 }
                guard row[x] != 0 else { continue }
                let tx = ox + x
                guard tx >= 0, tx < w else { continue }
                let i = ty * w + tx
                canvas.px[i] = shadowOf[Int(floor.px[i])]
            }
        }
    }

    func stamp(at position: Vec2, onto canvas: IndexCanvas) {
        let ox = Int(position.x.rounded()) - side / 2, oy = Int(position.y.rounded()) - side / 2
        let w = canvas.width, h = canvas.height
        for y in 0..<side {
            let ty = oy + y
            guard ty >= 0, ty < h else { continue }
            let row = px + y * side
            var x = 0
            while x < side {
                if x + 8 <= side, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                defer { x += 1 }
                guard row[x] != 0 else { continue }
                let tx = ox + x
                guard tx >= 0, tx < w else { continue }
                canvas.px[ty * w + tx] = row[x]
            }
        }
    }
}

extension IndexCanvas {
    /// A ripple ring of light with its dark trough just outside, breaking into dither as it weakens.
    func ripple(center c: Vec2, radius r: Double, strength v: Float) {
        guard r > 0.5, v > 0.02, c.isFinite else { return }
        let ink = v > 0.5 ? Ink.causticHi : Ink.caustic
        let steps = max(12, Int(2 * .pi * r * 1.4))
        let da = 2 * Double.pi / Double(steps)
        // Step around the circle by rotating a unit vector (no trig per pixel).
        let cs = cos(da), sn = sin(da)
        var ux = 1.0, uy = 0.0
        var lastX = Int.min, lastY = Int.min
        let solid = v * 1.9, trough = v * 1.3
        for _ in 0..<steps {
            let x = ifloor(c.x + r * ux), y = ifloor(c.y + r * uy)
            let nx = ux * cs - uy * sn
            uy = ux * sn + uy * cs
            ux = nx
            if x == lastX, y == lastY { continue }
            lastX = x; lastY = y
            guard x >= 0, y >= 0, x < width, y < height else { continue }
            let b = Bayer.at(x, y)
            if b < solid { px[y * width + x] = ink }
            if b < trough {
                let tx = ifloor(c.x + (r + 1.5) * ux), ty = ifloor(c.y + (r + 1.5) * uy)
                if tx >= 0, ty >= 0, tx < width, ty < height {
                    let i = ty * width + tx
                    let under = px[i]
                    if under != ink { px[i] = Ink.shaded[Int(under)] }
                }
            }
        }
    }

    /// A leaf: a pointed oval with a midrib and a stem. `altitude` 1 → 0 as it falls (bigger while
    /// high); `sink` 0 → 1 as it goes under.
    func leaf(_ l: Leaf, fill: UInt8, edge: UInt8, rib: UInt8) {
        let scale = 1 + 0.75 * l.altitude
        let len = l.length * scale, wid = l.length * 0.46 * scale
        let axis = Vec2.angle(l.angle), across = axis.perpendicular
        let reach = len * 0.5 + 2
        let sunk = Float(l.phase == .sinking ? l.sink : 0)
        guard let ys = span(l.position.y - reach, l.position.y + reach, height),
              let xs = span(l.position.x - reach, l.position.x + reach, width) else { return }
        for y in ys {
            for x in xs {
                let vx = Double(x) + 0.5 - l.position.x, vy = Double(y) + 0.5 - l.position.y
                let t = (vx * axis.x + vy * axis.y) / (len * 0.5)
                guard abs(t) <= 1 else { continue }
                let a = abs(vx * across.x + vy * across.y)
                let half = 0.5 * wid * (1 - t * t)
                guard a <= half + 0.35 else { continue }
                var ink = a < 0.55 ? rib : (half - a < 0.8 ? edge : fill)
                if sunk > 0 {
                    let b = Bayer.at(x, y)
                    if b < sunk * 0.9 { continue }
                    ink = Ink.submerged[Int(ink)]
                }
                px[y * width + x] = ink
            }
        }
        if sunk == 0 {
            let base = l.position - axis * (len * 0.5)
            line(from: base, to: base - axis * (len * 0.24) + across * (len * 0.07), edge)
        }
    }

    /// A cherry petal: a small rounded oval, notched at its tip, pink with a pale heart; bigger while it
    /// is still falling, dithering under as it sinks.
    func petal(_ l: Leaf) {
        let scale = 1 + 0.6 * l.altitude
        let len = l.length * scale, wid = l.length * 0.7 * scale
        let axis = Vec2.angle(l.angle), across = axis.perpendicular
        let reach = len * 0.5 + 1
        let sunk = Float(l.phase == .sinking ? l.sink : 0)
        guard let ys = span(l.position.y - reach, l.position.y + reach, height),
              let xs = span(l.position.x - reach, l.position.x + reach, width) else { return }
        for y in ys {
            for x in xs {
                let vx = Double(x) + 0.5 - l.position.x, vy = Double(y) + 0.5 - l.position.y
                let t = (vx * axis.x + vy * axis.y) / (len * 0.5)
                let a = (vx * across.x + vy * across.y) / (wid * 0.5)
                let r2 = t * t + a * a
                guard r2 <= 1.15 else { continue }
                if t > 0.55, abs(a) < 0.22 { continue } // the notch
                var ink = r2 < 0.3 ? Ink.pinkLight : (r2 > 0.8 && t < 0 ? Ink.pinkDark : Ink.pink)
                if sunk > 0 {
                    if Bayer.at(x, y) < sunk * 0.9 { continue }
                    ink = Ink.submerged[Int(ink)]
                }
                px[y * width + x] = ink
            }
        }
    }

    /// The shadow a leaf-shaped thing throws on whatever is below it.
    func leafShadow(_ l: Leaf, offset: Vec2) {
        let scale = 1 + 0.75 * l.altitude
        let len = l.length * scale, wid = l.length * 0.46 * scale
        let axis = Vec2.angle(l.angle), across = axis.perpendicular
        let p = l.position + offset
        let reach = len * 0.5 + 2
        guard let ys = span(p.y - reach, p.y + reach, height), let xs = span(p.x - reach, p.x + reach, width) else { return }
        for y in ys {
            for x in xs {
                let vx = Double(x) + 0.5 - p.x, vy = Double(y) + 0.5 - p.y
                let t = (vx * axis.x + vy * axis.y) / (len * 0.5)
                guard abs(t) <= 1 else { continue }
                if abs(vx * across.x + vy * across.y) <= 0.5 * wid * (1 - t * t) + 0.35 { shade(x, y) }
            }
        }
    }

    @inline(__always)
    func span(_ lo: Double, _ hi: Double, _ limit: Int) -> ClosedRange<Int>? {
        let a = max(0, ifloor(lo)), b = min(limit - 1, ifloor(hi))
        return a <= b ? a...b : nil
    }
}
