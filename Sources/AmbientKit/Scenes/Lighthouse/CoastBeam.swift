import Foundation

// The light: a lens turning once every `period` seconds, its beam the one warm light on the coast. Seen
// from the shore it is a shaft through the haze that swings out across the sky, grows and fattens as it
// comes round toward the viewer, flares as it looks straight at them, swings off to the other side and
// recedes out to sea, angling down toward the horizon behind the tower. Where it passes over the water
// the crests and the foam in its path catch it; fog, rain and spray inside it glow. The lamp room pulses
// with it (the lens is bright only while it faces the viewer), so nothing bright sits still.
//
// Angles: θ is the beam's heading seen from above, 0 = straight at the viewer, positive = turning toward
// the viewer's right.

final class CoastBeam {
    let cam: CoastCamera
    let land: CoastLand
    let period: Double
    var theta: Double { didSet { sinT = sin(theta); cosT = cos(theta) } }
    /// Half-widths: of the shaft in the air, and of its light on the water.
    static let airHalf = 1.9 * Double.pi / 180
    static let seaHalf = 7 * Double.pi / 180
    static let seaLim = sin(seaHalf)
    static let gullLim = sin(airHalf * 2.5)
    /// The beam tilts a little down, toward the water far out.
    static let tilt = 0.011
    /// How much haze the shaft lights: more in fog and rain.
    var haze = 0.6
    /// The horn's answer in light, 0 … 1: the lamp flares and the shaft brightens, then settles.
    var pulse = 0.0
    private var sinT = 0.0, cosT = 1.0

    init(cam: CoastCamera, land: CoastLand, seed: UInt64) {
        self.cam = cam
        self.land = land
        var rng = SplitMix64(seed: seed)
        period = rng.range(13.2, 16.8)
        theta = rng.range(-Double.pi, Double.pi)
        sinT = sin(theta); cosT = cos(theta)
    }

    func update(dt: Double) {
        theta += 2 * .pi * dt / period
        if theta > .pi { theta -= 2 * .pi }
        pulse = max(0, pulse - dt / 0.9)
    }

    /// How squarely the lens faces the viewer, 0 … 1 (sharp: a brief flare).
    var flare: Double { pow(max(0, cos(theta)), 9) }
    /// The flare as drawn: the lens facing the viewer, or the horn's pulse.
    var glow: Double { max(flare, pulse * pulse * 0.85) }

    /// How lit a point on or over the water is (metres out `z`, across `X`): 0 … 1. No trigonometry
    /// beyond the heading's own sine and cosine, so a thousand drops of spray may ask.
    func light(X: Double, z: Double, lim: Double = CoastBeam.seaLim) -> Double {
        let dX = X - land.lighthouseX, dZ = land.lighthouseZ - z
        let r2 = dX * dX + dZ * dZ
        guard r2 > 16 else { return 0 }
        let along = dX * sinT + dZ * cosT
        guard along > 0 else { return 0 }
        let r = r2.squareRoot()
        // The angle off the axis, from its sine (`lim` is the half-width's sine).
        let off = abs(dX * cosT - dZ * sinT) / r
        guard off < lim else { return 0 }
        return (1 - off / lim) * radial(r)
    }

    /// The beam's light on the water by distance from the tower: nothing right under it, strong from a
    /// little way out to far out to sea (where its spread comes down to the water), fading at the last.
    @inline(__always) func radial(_ r: Double) -> Double {
        smoothstep(12, 50, r) * (1 - 0.35 * smoothstep(120, 300, r)) * (1 - smoothstep(600, 1500, r))
    }

    // MARK: The lamp room

    /// Paint the lantern's glass: a dim warm glow, the bright lens panel passing across it, a white-hot
    /// core while it faces the viewer.
    func drawLamp(into f: CoastFrame) {
        let W = cam.width
        let half = land.lanternHalf
        let c = cos(theta), s = sin(theta)
        let fl = glow
        // Where the lens panel sits on the glass, as seen: it swings across as the beam turns.
        let spot = Double(land.lampX) + s * Double(half - 1)
        for y in (land.lanternTop + 1)..<land.galleryY {
            for x in (land.lampX - half + 1)...(land.lampX + half - 1) {
                guard x >= 0, x < W else { continue }
                let i = y * W + x
                guard land.ink[i] == CoastLand.empty else { continue }
                // The glass: dim while the lens looks away, warmer as it comes round, the lens panel a
                // bright bar crossing it, white-hot at the flare. Bright only for a part of each turn.
                var ink = c > 0 ? CoastInk.warm2 : CoastInk.warm1
                let d = abs(Double(x) - spot)
                if d < 1.6 { ink = c > 0.55 ? CoastInk.warm4 : c > 0.25 ? CoastInk.warm3 : ink }
                if fl > 0.4 { ink = CoastInk.warm5 } else if fl > 0.12, d < 2.5 { ink = CoastInk.warm4 }
                f.ink[i] = ink
            }
        }
        // The lamp itself, at the centre: white while the flare is on, warm as the lens nears.
        guard fl > 0.18 || c > 0.52 else { return }
        let core: UInt8 = fl > 0.18 ? CoastInk.warm5 : (c > 0.7 ? CoastInk.warm4 : CoastInk.warm3)
        let cy = land.lampY
        for dy in 0..<max(1, Int(cam.unit * 1.5)) {
            for dx in 0..<max(1, Int(cam.unit * 1.5)) {
                let x = land.lampX + dx - (dx > 0 ? 1 : 0), y = cy + dy
                let i = y * W + x
                if x >= 0, x < W, land.ink[i] == CoastLand.empty { f.ink[i] = core }
            }
        }
    }

    // MARK: The shaft in the air

    /// The shaft, as a quad on screen from the lamp outward, lit by the `litBy` tables: a long beam that
    /// runs right out of the frame when it lies across the view, descends toward the horizon as it swings
    /// away, and opens wide overhead as it comes round.
    func drawShaft(into f: CoastFrame) {
        let c = cos(theta), s = sin(theta)
        // It fades as it comes squarely toward the viewer (the flare takes over) and is fainter receding.
        var strength = (0.86 + 0.24 * max(0, c) - 0.22 * max(0, -c)) * (1 - smoothstep(0.82, 0.985, c))
        strength *= 0.78 + 0.42 * haze + 0.5 * pulse
        guard strength > 0.03 else { return }
        let Lz = land.lighthouseZ, LX = land.lighthouseX, LY = land.lampHeight
        // How far it reaches: until it nears the viewer, dips to the water, or fades.
        var sEnd = 1400.0
        if c > 0.05 { sEnd = min(sEnd, (Lz - 10) / c) }
        sEnd = min(sEnd, LY / Self.tilt)
        let ex = LX + s * sEnd, ez = Lz - c * sEnd, ey = LY - Self.tilt * sEnd
        var a = Vec2(Double(land.lampX) + 0.5, Double(land.lampY) + 0.5)
        var b = Vec2(cam.screenX(ex, z: ez), cam.screenY(height: ey, z: ez))
        // It leaves from the lantern's glass, not through it: the lamp room keeps its own pulse.
        let out = b - a
        let reach = out.length
        let glass = Double(land.lanternHalf) + 1.5
        guard reach > glass + 2 else { return }
        a = a + out * (glass / reach)
        let wa = max(1.0, Double(land.lanternHalf) * 0.55)
        var wb = max(wa + 1, (sEnd * tan(Self.airHalf) + 0.7) * cam.f / max(1, ez))
        wb = min(wb, 0.3 * Double(cam.height))
        // Clip the far end to a sensible distance off screen (it only ever matters on screen).
        let dir = b - a
        let len0 = dir.length
        guard len0 > 1 else { return }
        let maxLen = 1.3 * Double(cam.width)
        if len0 > maxLen {
            let k = maxLen / len0
            b = a + dir * k
            wb = wa + (wb - wa) * k
        }
        // It leaves the lamp above the land, so it never lights the headland, the tower or the cottage.
        fillQuad(f, a: a, b: b, wa: wa, wb: wb, strength: strength, fades: len0 <= maxLen, table: CoastInk.litBehind)
    }

    private func fillQuad(_ f: CoastFrame, a: Vec2, b: Vec2, wa: Double, wb: Double, strength: Double, fades: Bool,
                          table: [[UInt8]]) {
        let W = cam.width, H = cam.height
        let ab = b - a
        let L = ab.length
        let uX = ab.x / L, uY = ab.y / L
        let nX = -uY, nY = uX
        let w0 = max(wa, wb)
        let ymin = max(0, Int(min(a.y, b.y) - w0 - 1)), ymax = min(H - 1, Int(max(a.y, b.y) + w0 + 1))
        guard ymin <= ymax else { return }
        let dw = (wb - wa) / L
        let s3 = Float(strength * 3.7)
        let reachInv = Float(1 / (1.05 * Double(W)))
        let fuX = Float(uX), fuY = Float(uY), fnX = Float(nX), fnY = Float(nY)
        let fwa = Float(wa), fdw = Float(dw), fL = Float(L)
        let tipInv: Float = fades ? 1 / max(8, fL * 0.25) : 0
        let ink = f.ink
        let bay = CoastSea.bayerP
        table[1].withUnsafeBufferPointer { t1 in
        table[2].withUnsafeBufferPointer { t2 in
        table[3].withUnsafeBufferPointer { t3 in
            for y in ymin...ymax {
                let ry = Double(y) + 0.5 - a.y
                // Along: t(x) = ((x - ax) uX + ry uY) / L.  Across: d(x) = (x - ax) nX + ry nY.
                // Inside: 0 ≤ t ≤ 1 and |d| ≤ wa + dw·L·t — all linear in x, so the row's span is solved.
                var lo = -Double.infinity, hi = Double.infinity
                func bound(_ k: Double, _ c0: Double) { // k·(x − ax) + c0 ≥ 0
                    if abs(k) < 1e-12 { if c0 < 0 { lo = .infinity; hi = -.infinity }; return }
                    let r = -c0 / k
                    if k > 0 { lo = max(lo, r) } else { hi = min(hi, r) }
                }
                bound(uX, ry * uY)                         // t ≥ 0
                bound(-uX, L - ry * uY)                    // t ≤ 1
                // w(t) − d ≥ 0 and w(t) + d ≥ 0, with w(t) = wa + dw (along).
                bound(dw * uX - nX, wa + dw * ry * uY - ry * nY)
                bound(dw * uX + nX, wa + dw * ry * uY + ry * nY)
                guard lo <= hi else { continue }
                let xa = max(0, Int((a.x + max(lo, -1e6)).rounded(.up))), xb = min(W - 1, Int((a.x + min(hi, 1e6)).rounded(.down)))
                guard xa <= xb else { continue }
                let row = y * W
                let fry = Float(ry)
                let bRow = (y & 3) << 2
                // Along and across step linearly with x.
                var along = (Float(xa) + 0.5 - Float(a.x)) * fuX + fry * fuY
                var d = (Float(xa) + 0.5 - Float(a.x)) * fnX + fry * fnY
                for x in xa...xb {
                    let w = max(0.5, fwa + fdw * along)
                    let q = d / w
                    // A bright core, a dimmer sheath, thinning slowly with distance: bands, the dither
                    // only at their edges.
                    var v = (1 - q * q) * s3 * (1 - 0.6 * min(1, along * reachInv))
                    if tipInv > 0 { v *= min(1, (fL - along) * tipInv) }
                    v += (bay[bRow | (x & 3)] - 0.5) * 0.8
                    let i = row + x
                    if v >= 2.6 { ink[i] = t3[Int(ink[i])] }
                    else if v >= 1.5 { ink[i] = t2[Int(ink[i])] }
                    else if v >= 0.55 { ink[i] = t1[Int(ink[i])] }
                    along += fuX
                    d += fnX
                }
            }
        }
        }
        }
    }

    // MARK: Its light on the water

    /// Row by row, the stretch of water inside the beam's sweep, as seen from above: lit by the tables,
    /// strongest on its centre line.
    func drawOnWater(into f: CoastFrame) {
        let W = cam.width, H = cam.height, hz = cam.horizon
        let Lz = land.lighthouseZ, LX = land.lighthouseX
        let half = Self.seaHalf
        let near = 0.5 * Double.pi - 0.002
        // Swung along the coast the beam only grazes the water (a thin strip at the tower's own distance):
        // its light lies on the near water as it faces the viewer's side, on the far water as it faces
        // out to sea.
        let c = cos(theta)
        let nearFacing = smoothstep(0.1, 0.5, c), farFacing = smoothstep(0.1, 0.5, -c)
        guard nearFacing > 0 || farFacing > 0 else { return }
        CoastInk.litBy[1].withUnsafeBufferPointer { f1 in
        CoastInk.litBy[2].withUnsafeBufferPointer { f2 in
        CoastInk.litBy[3].withUnsafeBufferPointer { f3 in
        CoastInk.litNear[1].withUnsafeBufferPointer { n1 in
        CoastInk.litNear[2].withUnsafeBufferPointer { n2 in
        CoastInk.litNear[3].withUnsafeBufferPointer { n3 in
            for y in (hz + 1)..<H {
                let z = cam.z(atRow: Double(y) + 0.5)
                let dZ = Lz - z
                guard abs(dZ) > 1 else { continue }
                // Nearer than the tower: the near water's tables (see `CoastInk.litNear`).
                let t1 = dZ > 0 ? n1 : f1, t2 = dZ > 0 ? n2 : f2, t3 = dZ > 0 ? n3 : f3
                // On the near side the beam must be heading toward the viewer; beyond the tower, away.
                var th = theta
                if dZ < 0 { th = angleDelta(from: .pi, to: theta) }
                let lo = th - half, hi = th + half
                guard hi > -near, lo < near else { continue }
                let tlo = tan(max(lo, -near)), thi = tan(min(hi, near)), tc = tan(clamp(th, -near, near))
                var xa = cam.screenX(LX + dZ * tlo, z: z), xb = cam.screenX(LX + dZ * thi, z: z)
                var xc = cam.screenX(LX + dZ * tc, z: z)
                if xa > xb { swap(&xa, &xb) }
                xc = clamp(xc, xa, xb)
                // Its strength at this distance (measured along the centre line).
                let dXc = (xc - cam.cx) * z / cam.f - LX
                let r = (dXc * dXc + dZ * dZ).squareRoot()
                let k = Float(radial(r) * 3.4 * (dZ > 0 ? nearFacing : farFacing))
                guard k > 0.05 else { continue }
                let x0 = max(0, Int(xa)), x1 = min(W - 1, Int(xb))
                guard x0 <= x1 else { continue }
                let lw = Float(max(0.5, xc - xa)), rw = Float(max(0.5, xb - xc))
                let xcf = Float(xc)
                let row = y * W
                for x in x0...x1 {
                    let fx = Float(x) + 0.5
                    let tent = fx < xcf ? 1 - (xcf - fx) / lw : 1 - (fx - xcf) / rw
                    let v = tent * tent * k + CoastInk.bayer(x, y) - 0.5
                    let i = row + x
                    if v >= 3 { f.ink[i] = t3[Int(f.ink[i])] }
                    else if v >= 2 { f.ink[i] = t2[Int(f.ink[i])] }
                    else if v >= 1 { f.ink[i] = t1[Int(f.ink[i])] }
                }
            }
        }
        }
        }
        }
        }
        }
    }

    // MARK: The flare

    /// As the lens faces the viewer: a halo round the lamp and a short cross of light.
    func drawFlare(into f: CoastFrame) {
        let fl = glow
        guard fl > 0.04 else { return }
        let u = cam.unit
        let cx = Double(land.lampX) + 0.5, cy = Double(land.lampY) + 0.5
        let R = (3 + 24 * fl) * u
        let W = cam.width, H = cam.height
        let t1 = CoastInk.litBy[1], t2 = CoastInk.litBy[2], t3 = CoastInk.litBy[3]
        let y0 = max(0, Int(cy - R)), y1 = min(H - 1, Int(cy + R))
        let x0 = max(0, Int(cx - R)), x1 = min(W - 1, Int(cx + R))
        if y0 <= y1, x0 <= x1 {
            for y in y0...y1 {
                for x in x0...x1 {
                    let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                    let d = (dx * dx + dy * dy).squareRoot() / R
                    guard d < 1 else { continue }
                    let v = Float(fl * 3.6 * pow(1 - d, 1.3)) + CoastInk.bayer(x, y) - 0.5
                    let i = y * W + x
                    if v >= 3 { f.ink[i] = t3[Int(f.ink[i])] }
                    else if v >= 2 { f.ink[i] = t2[Int(f.ink[i])] }
                    else if v >= 1 { f.ink[i] = t1[Int(f.ink[i])] }
                }
            }
        }
        // The burst: long arms across, shorter up and down, short diagonals; dithered as they fade.
        let lx = land.lampX, ly = land.lampY
        func arm(_ dx: Int, _ dy: Int, _ length: Double, _ gain: Double) {
            let n = Int(length * u)
            guard n > 0 else { return }
            for k in 1...n {
                let x = lx + dx * k, y = ly + dy * k
                let fade = 1 - Double(k) / Double(n + 1)
                let v = Float(fl * gain * fade * fade) + CoastInk.bayer(x, y) * 0.9 - 0.45
                let lv = v >= 2.5 ? 3 : v >= 1.5 ? 2 : v >= 0.6 ? 1 : 0
                if lv > 0 { f.map(x, y, CoastInk.litBy[lv]) }
            }
        }
        arm(-1, 0, 4 + 48 * fl, 3.4); arm(1, 0, 4 + 48 * fl, 3.4)
        arm(0, -1, 3 + 13 * fl, 2.8); arm(0, 1, 3 + 13 * fl, 2.8)
        let diag = 2 + 8 * fl
        arm(-1, -1, diag, 2.2); arm(1, -1, diag, 2.2); arm(-1, 1, diag, 2.2); arm(1, 1, diag, 2.2)
    }
}

extension CoastFrame {
    @inline(__always) func map(_ x: Int, _ y: Int, _ table: [UInt8]) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        ink[i] = table[Int(ink[i])]
    }
}
