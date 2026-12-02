import Foundation

// A koi in colour. The fish itself — its spine, its swimming, its variety and the exact markings on its
// back — is the shared `Koi` of the 1-bit pond; this file only paints it differently: one sample per
// pixel centre (so edges are clean hard pixels), a dark outline, two-tone shading from a light at the
// upper left, and translucent fins. Each koi is painted once a frame into its own small ink sprite,
// which is then stamped twice: darkened, offset, onto the pond floor as its shadow, and as itself.

final class KoiSprite {
    /// Marks a body pixel inside the sprite (so the body's outline never eats the body); stripped on
    /// the way to the canvas.
    static let bodyFlag: UInt8 = 0x80
    /// Marks a tail-fin pixel (the body's outline does not cross into the tail); stripped too.
    static let tailFlag: UInt8 = 0x40

    let side: Int
    let px: UnsafeMutablePointer<UInt8>
    var originX = 0
    var originY = 0
    /// The rectangle used this frame, in sprite pixels (empty when x1 < x0).
    var x0 = 0, y0 = 0, x1 = -1, y1 = -1

    init(length: Double) {
        side = Int(length * 1.5) + 14
        px = .allocate(capacity: side * side)
        px.initialize(repeating: 0, count: side * side)
    }

    deinit { px.deallocate() }

    /// Place the sprite over a world rectangle and clear that much of it.
    func begin(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        let cx = (minX + maxX) / 2, cy = (minY + maxY) / 2
        originX = ifloor(cx) - side / 2
        originY = ifloor(cy) - side / 2
        x0 = max(0, ifloor(minX) - originX)
        y0 = max(0, ifloor(minY) - originY)
        x1 = min(side - 1, ifloor(maxX) - originX + 1)
        y1 = min(side - 1, ifloor(maxY) - originY + 1)
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 { (px + y * side + x0).update(repeating: 0, count: x1 - x0 + 1) }
    }

    /// The fish's shadow on the pond floor: one depth band darker than the floor there, and no light
    /// web. `floor` is the pond's depth map (the band ink of every pixel).
    func castShadow(onto canvas: IndexCanvas, floor: IndexCanvas, dx: Int, dy: Int) {
        guard x0 <= x1, y0 <= y1 else { return }
        let w = canvas.width, h = canvas.height
        let shadowOf = Ink.floorShadow
        for y in y0...y1 {
            let ty = originY + y + dy
            guard ty >= 0, ty < h else { continue }
            let row = px + y * side
            var x = x0
            while x <= x1 {
                // Eight empty sprite pixels at a time (VX-1002).
                if x + 7 <= x1, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                defer { x += 1 }
                guard row[x] != 0 else { continue }
                let tx = originX + x + dx
                guard tx >= 0, tx < w else { continue }
                let i = ty * w + tx
                canvas.px[i] = shadowOf[Int(floor.px[i])]
            }
        }
    }

    /// The fish itself at `level`, 0 … 2: 0 its true colours, 1 a shade down, 2 under the water's tint
    /// with the light web on its back; between two tiers that fraction of its pixels, by ordered dither,
    /// take the deeper one. `water` is the water layer, web included.
    func stamp(onto canvas: IndexCanvas, water: IndexCanvas, level: Float) {
        guard x0 <= x1, y0 <= y1 else { return }
        let w = canvas.width, h = canvas.height
        let base = Int(level), frac = level - Float(base)
        let shaded = Ink.shaded, submerged = Ink.submerged
        for y in y0...y1 {
            let ty = originY + y
            guard ty >= 0, ty < h else { continue }
            let row = px + y * side
            var x = x0
            while x <= x1 {
                if x + 7 <= x1, UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) == 0 { x += 8; continue }
                defer { x += 1 }
                guard row[x] != 0 else { continue }
                let tx = originX + x
                guard tx >= 0, tx < w else { continue }
                let i = ty * w + tx
                var ink = row[x] & 0x3F
                let tier = frac > 0 && Bayer.at(tx, ty) < frac ? base + 1 : base
                if tier == 1 {
                    ink = shaded[Int(ink)]
                } else if tier >= 2 {
                    ink = water.px[i] == Ink.causticHi ? Ink.caustic : submerged[Int(ink)]
                }
                canvas.px[i] = ink
            }
        }
    }
}

/// The paints of one patch of koi: its colour, the same in shade, the same in light.
struct KoiTone {
    let main: UInt8, shade: UInt8, lit: UInt8

    static let white = KoiTone(main: Ink.white, shade: Ink.whiteSh, lit: Ink.white)
    static let hi = KoiTone(main: Ink.hi, shade: Ink.hiSh, lit: Ink.hi)
    static let sumi = KoiTone(main: Ink.sumi, shade: Ink.outline, lit: Ink.sumi)
    static let gold = KoiTone(main: Ink.gold, shade: Ink.goldSh, lit: Ink.yellow)
    static let goldLight = KoiTone(main: Ink.yellow, shade: Ink.gold, lit: Ink.yellow)
    static let blue = KoiTone(main: Ink.blue, shade: Ink.blueSh, lit: Ink.blueLt)
    static let blueLight = KoiTone(main: Ink.blueLt, shade: Ink.blue, lit: Ink.white)
    static let brown = KoiTone(main: Ink.brown, shade: Ink.brownSh, lit: Ink.goldSh) // a bronze sheen

    /// The colour of a marking. `p` is the shared pattern's value there — the 1-bit pond's dither
    /// density, which names the patch (its white is 1.0, its hi 0.5, its sumi about 0.1).
    @inline(__always)
    static func of(_ variety: KoiVariety, _ p: Float) -> KoiTone {
        switch variety {
        case .kohaku, .tancho: return p < 0.75 ? hi : white
        case .sanke: return p < 0.3 ? sumi : (p < 0.75 ? hi : white)
        case .showa: return p < 0.35 ? sumi : (p < 0.75 ? hi : white)
        case .ogon: return gold
        case .chagoi: return brown
        case .asagi:
            if p > 0.865 { return blueLight }       // the pale head
            if p > 0.775 { return blueLight }       // a scale's edge
            if p > 0.6 { return hi }                // the red flanks
            return blue
        case .shiroUtsuri: return p < 0.5 ? sumi : white
        case .kigoi: return goldLight
        }
    }

    static func fins(_ variety: KoiVariety) -> (fill: UInt8, edge: UInt8) {
        switch variety {
        case .ogon, .kigoi: (Ink.yellow, Ink.gold)
        case .chagoi: (Ink.goldSh, Ink.brown)
        default: (Ink.fin, Ink.finSh)
        }
    }
}

final class KoiPainter {
    /// The direction the light comes from (unit; y down): the upper left.
    static let light = Vec2(-0.55, -0.835)

    /// Half the fish's width along its whole length, as a fraction of the length: the shared body
    /// profile to `Koi.bodyEnd`, then the tail fin widening behind it.
    static let widthSamples = 256
    static let width: [Double] = (0...widthSamples).map { k in
        let s = Double(k) / Double(widthSamples)
        // A rounder, blunter face than the 1-bit koi's, and a tail that fans.
        if s <= Koi.bodyEnd { return Koi.halfWidth(s) * (1 + 0.3 * max(0, 1 - s / 0.17)) }
        let tf = (s - Koi.bodyEnd) / (1 - Koi.bodyEnd)
        return 0.03 + 0.14 * pow(tf, 0.6)
    }
    /// A pectoral fin's half-width along its length (0…1), as a fraction of its full half-width.
    static let finProfile: [Double] = (0...32).map { pow(sin(.pi * pow(Double($0) / 32, 0.75)), 0.6) }

    @inline(__always)
    static func halfWidth(_ s: Double) -> Double {
        let x = clamp(s, 0, 1) * Double(widthSamples)
        let i = min(widthSamples - 1, Int(x))
        return width[i] + (width[i + 1] - width[i]) * (x - Double(i))
    }

    /// `width` as a plain block the pixel loops read without a static's lazy check or a bounds check
    /// (VX-1002); `table(_:)` is `halfWidth` exactly, read from it.
    private let widthTable: UnsafeMutablePointer<Double>

    init() {
        widthTable = .allocate(capacity: Self.widthSamples + 1)
        for (i, w) in Self.width.enumerated() { widthTable[i] = w }
    }

    deinit { widthTable.deallocate() }

    @inline(__always)
    private func table(_ s: Double) -> Double {
        let x = clamp(s, 0, 1) * Double(Self.widthSamples)
        let i = min(Self.widthSamples - 1, Int(x))
        let w = widthTable
        return w[i] + (w[i + 1] - w[i]) * (x - Double(i))
    }

    private var pts = [Vec2](repeating: .zero, count: Koi.joints)
    private var tans = [Vec2](repeating: .zero, count: Koi.joints)

    /// The spine with the swimming wave applied — the same travelling wave the 1-bit koi draws with.
    private func wave(_ k: Koi) {
        let n = Koi.joints
        let activity = clamp(0.25 + k.speed / (0.45 * k.length), 0.25, 1.4)
        let amp = 0.07 * k.length * activity
        for i in 0..<n {
            let a = k.spine[max(0, i - 1)], b = k.spine[min(n - 1, i + 1)]
            tans[i] = (a - b).normalized
        }
        for i in 0..<n {
            let s = Double(i) / Double(n - 1)
            let off = amp * pow(s, 1.4) * sin(k.phase - s * 5.5)
            pts[i] = k.spine[i] + tans[i].perpendicular * off
        }
        for i in 0..<n {
            let a = pts[max(0, i - 1)], b = pts[min(n - 1, i + 1)]
            let t = (a - b).normalized
            if t.length > 0 { tans[i] = t }
        }
    }

    /// Centre, tangent (toward the head) and normal at fraction `s` of the length.
    private func frame(_ s: Double) -> (Vec2, Vec2, Vec2) {
        let n = Koi.joints
        let x = clamp(s, 0, 1) * Double(n - 1)
        let i = min(n - 2, Int(x)), t = x - Double(i)
        let c = Vec2.lerp(pts[i], pts[i + 1], t)
        let tan = Vec2.lerp(tans[i], tans[i + 1], t).normalized
        return (c, tan, tan.perpendicular)
    }

    /// `blink`: its eyes are shut this frame. `mouth`: it is at the surface with its mouth open.
    func paint(_ k: Koi, into sp: KoiSprite, blink: Bool = false, mouth: Bool = false) {
        wave(k)
        let n = Koi.joints
        let L = k.length
        let scale = L * (1 - 0.12 * k.depth) * k.girth
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for p in pts {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        guard minX.isFinite, minY.isFinite, maxX.isFinite, maxY.isFinite else { sp.x1 = -1; return }
        let pad = 0.2 * L + 3
        sp.begin(minX: minX - pad, minY: minY - pad, maxX: maxX + pad, maxY: maxY + pad)
        guard sp.x0 <= sp.x1, sp.y0 <= sp.y1 else { return }

        let variety = k.pattern.variety
        let finInk = KoiTone.fins(variety)

        // The tail fin: translucent, forked, swishing with the wave.
        tailFin(sp, scale: scale, fin: finInk)

        // Pectoral fins (paddling harder when slow) and small pelvic fins.
        let activity = clamp(0.25 + k.speed / (0.45 * L), 0.25, 1.4)
        let paddle = 0.16 + 0.32 * (1.4 - activity) / 1.15
        fins(at: 0.17, length: 0.17 * L, width: 0.07 * L, spread: 0.95, swing: paddle, k, sp, scale: scale, ink: finInk)
        fins(at: 0.46, length: 0.085 * L, width: 0.032 * L, spread: 1.05, swing: 0.1, k, sp, scale: scale, ink: finInk)

        // The body, inside its outline: every link's flank first (the flanks carry the shading smoothly
        // from link to link), then the rounded link ends fill only what no flank reached — the nose, and
        // the outer side of each bend. Each pixel is worked out about once.
        for i in 0..<(n - 2) { segment(i, k, sp, scale: scale, tail: false, caps: false, fin: finInk) }
        for i in 0..<(n - 2) { segment(i, k, sp, scale: scale, tail: false, caps: true, fin: finInk) }

        // The face: big round eyes with a glint (shut in a blink), a blush on each cheek, two whiskers,
        // and at the surface an open mouth.
        let flag = KoiSprite.bodyFlag
        @inline(__always) func put(_ q: Vec2, _ ink: UInt8, over: Bool = true) {
            let x = ifloor(q.x) - sp.originX, y = ifloor(q.y) - sp.originY
            guard x >= sp.x0, x <= sp.x1, y >= sp.y0, y <= sp.y1 else { return }
            if over || sp.px[y * sp.side + x] == 0 { sp.px[y * sp.side + x] = ink | (over ? flag : 0) }
        }
        let (c, tan, nrm) = frame(0.075)
        let hw = Self.halfWidth(0.075) * scale
        let big = hw > 4.2
        for sideIndex in 0..<2 {
            let side = sideIndex == 0 ? -1.0 : 1.0
            let e = c + nrm * (side * hw * 0.6)
            if blink {
                put(e, Ink.outline)
                if big { put(e - tan, Ink.outline) }
            } else {
                put(e, Ink.outline)
                if big {
                    put(e - tan, Ink.outline)
                    put(e + nrm * side, Ink.outline)
                    put(e - tan + nrm * side, Ink.outline)
                    put(e + nrm * (side * 0.5) + tan * 0.6, Ink.white) // the glint, toward the nose
                }
            }
            let cheek = c - tan * (hw * 0.95) + nrm * (side * hw * 0.72)
            put(cheek, Ink.pink)
            // A whisker: out and forward from the lip.
            let (lip, lt, ln) = frame(0.012)
            let root = lip + ln * (side * Self.halfWidth(0.012) * scale * 0.9)
            let dir = (lt + ln * (side * 1.1)).normalized
            for j in 1...max(2, Int(hw * 0.55)) { put(root + dir * Double(j), Ink.fin, over: false) }
        }
        if mouth {
            let (lip, lt, ln) = frame(0)
            let m = lip + lt * (Self.halfWidth(0) * scale * 0.4)
            for (a, b) in [(0.0, 1.0), (0.0, -1.0), (1.0, 0.0), (-1.0, 0.0)] { put(m + lt * a + ln * b, Ink.pinkDark) }
            put(m, Ink.outline)
        }
    }

    /// The tail fin, painted forward (VX-1002): walked from where the body ends to the tip in steps of
    /// 0.4 px and across in steps of 0.5 px — close enough that no pixel is missed even on the outside of
    /// the swing — with the rules the fin always had: a shallow fork at the tip, a few darker rays fanning
    /// to the trailing edge, an edge a pixel wide round it (into empty pixels only) and a square tip. Its
    /// pixels carry `tailFlag`. Before, each of its three links scanned a capsule as wide as the whole fan,
    /// so every pixel of it was worked out about three times over.
    private func tailFin(_ sp: KoiSprite, scale: Double, fin: (fill: UInt8, edge: UInt8)) {
        let n = Koi.joints
        let mark = KoiSprite.tailFlag
        let side = sp.side, px = sp.px
        let x0 = sp.x0, x1 = sp.x1, y0 = sp.y0, y1 = sp.y1
        var arc = 0.0
        for i in 0..<(n - 1) { arc += pts[i].distance(to: pts[i + 1]) }
        guard arc > 1e-6 else { return }
        let span = 1 - Koi.bodyEnd
        let rows = max(2, Int((arc * span / 0.4).rounded(.up)))
        let past = Int((1.0 / 0.4).rounded(.up)) // rows past the tip: its square end, a pixel deep
        for r in 0...(rows + past) {
            let sRaw = Koi.bodyEnd + span * Double(r) / Double(rows)
            let beyond = r > rows
            let s = min(1, sRaw)
            var (c, tan, nrm) = frame(s)
            if beyond { c = c - tan * (Double(r - rows) * 0.4) }
            let hw = table(s) * scale
            let edgeOut = hw + 0.75
            let cols = max(1, Int((2 * edgeOut / 0.5).rounded(.up)))
            // A shallow notch at the very tip (as the fin has always looked).
            let fork = s > 0.965 ? (s - 0.965) / 0.035 * 0.3 : -1
            for j in 0...cols {
                let across = -edgeOut + 2 * edgeOut * Double(j) / Double(cols)
                let un = across / max(hw, 1e-6)
                if abs(un) < fork { continue } // the fork
                let x = ifloor(c.x + nrm.x * across) - sp.originX, y = ifloor(c.y + nrm.y * across) - sp.originY
                guard x >= x0, x <= x1, y >= y0, y <= y1 else { continue }
                let i = y * side + x
                if beyond || abs(across) > hw {
                    // The edge round it and the square tip: only where nothing is painted yet.
                    if px[i] == 0 { px[i] = fin.edge | mark }
                    continue
                }
                let ray = abs(un * 2.5 - (un * 2.5).rounded()) < 0.13 && s > Koi.bodyEnd + 0.05
                px[i] = ((hw - abs(across) < 1 || ray) ? fin.edge : fin.fill) | mark
            }
        }
    }

    /// One link of the spine, as a capsule whose radius follows the width profile: the body (with its
    /// markings, shading and outline) or, behind `Koi.bodyEnd`, the tail fin. For the body, `caps` false
    /// paints the link's flank (pixels alongside it), true its rounded ends where nothing is painted yet.
    private func segment(_ i: Int, _ k: Koi, _ sp: KoiSprite, scale: Double, tail: Bool, caps: Bool,
                         fin: (fill: UInt8, edge: UInt8)) {
        let n = Koi.joints
        let a = pts[i], b = pts[i + 1]
        let dx = b.x - a.x, dy = b.y - a.y
        let dd = dx * dx + dy * dy
        guard dd > 1e-9 else { return }
        let len = dd.squareRoot()
        let ds = 1 / Double(n - 1)
        let s0 = Double(i) * ds
        if tail, s0 + ds < Koi.bodyEnd { return }
        if !tail, s0 > Koi.bodyEnd { return }
        let reach = max(Self.halfWidth(s0), Self.halfWidth(s0 + ds * 0.5), Self.halfWidth(s0 + ds)) * scale + 1.6
        let xa = max(sp.x0, ifloor(min(a.x, b.x) - reach) - sp.originX)
        let xb = min(sp.x1, ifloor(max(a.x, b.x) + reach) - sp.originX)
        let ya = max(sp.y0, ifloor(min(a.y, b.y) - reach) - sp.originY)
        let yb = min(sp.y1, ifloor(max(a.y, b.y) + reach) - sp.originY)
        guard xa <= xb, ya <= yb else { return }
        let lastLink = i == n - 2
        let pattern = k.pattern // once a link, not once a pixel (VX-1002)
        let variety = pattern.variety
        let lx = Self.light.x, ly = Self.light.y
        let reach2 = reach * reach
        let flag = KoiSprite.bodyFlag
        let tailMark = KoiSprite.tailFlag
        // VX-1002: each row is scanned only over the columns that can pass the tests below (a flank's
        // band, a cap's half-discs, the tail's whole capsule), found conservatively; every test stays in
        // the loop, so the picture is exactly what a scan of the whole box paints.
        let ox = Double(sp.originX) + 0.5 - a.x
        let invDD = 1 / dd, invLen = 1 / len
        let mode = tail ? 2 : (caps ? 1 : 0)
        // The body paints a pixel only within the half-width there + 1 (its outline): a flank pixel within
        // the link's widest (the profile is linear between the table's knots, so the widest is at an end
        // or a knot), a cap pixel within its own end's. The tail keeps the whole reach (its square tip
        // reaches a little past it).
        var band = reach, ra = reach, rb = reach
        if mode != 2 {
            var widest = max(table(s0), table(s0 + ds))
            let k0 = Int(s0 * Double(Self.widthSamples)) + 1
            let k1 = min(Self.widthSamples, Int((s0 + ds) * Double(Self.widthSamples)))
            if k0 <= k1 { for kk in k0...k1 { widest = max(widest, widthTable[kk]) } }
            band = widest * scale + 1 + 1e-6
            ra = table(s0) * scale + 1 + 1e-6
            rb = table(s0 + ds) * scale + 1 + 1e-6
        }
        let rl = band * len, ra2 = ra * ra, rb2 = rb * rb
        for py in ya...yb {
            let wy = Double(py + sp.originY) + 0.5 - a.y
            let row = sp.px + py * sp.side
            let spans = Self.rowSpans(mode: mode, wy: wy, dx: dx, dy: dy, dd: dd, rl: rl, ra2: ra2, rb2: rb2)
            for part in 0..<2 {
            let (lw, uw) = part == 0 ? spans.0 : spans.1
            guard lw <= uw else { continue }
            let lo = max(Double(xa), (lw - ox).rounded(.down) - 1), hi = min(Double(xb), (uw - ox).rounded(.up) + 1)
            guard lo <= hi else { continue }
            for px in Int(lo)...Int(hi) {
                // A cap never repaints the body (most of a cap's disc already is): asked first, it skips
                // the arithmetic (the same two skips as ever, in the cheaper order).
                if caps, !tail, row[px] & flag != 0 { continue }
                let wx = Double(px + sp.originX) + 0.5 - a.x
                let rawT = (wx * dx + wy * dy) * invDD
                if !tail, caps == (rawT >= 0 && rawT < 1) { continue }
                let t = rawT < 0 ? 0 : (rawT > 1 ? 1 : rawT)
                let qx = wx - dx * t, qy = wy - dy * t
                let d2 = qx * qx + qy * qy
                if d2 > reach2 { continue }
                let s = s0 + t * ds
                let hw = table(s) * scale
                // Signed distance off the spine, positive on the fish's `normal` side.
                let across = (wx * dy - wy * dx) * invLen
                if tail {
                    guard s >= Koi.bodyEnd else { continue }
                    let un = across / max(hw, 1e-6)
                    if s > 0.94, abs(un) < (s - 0.94) / 0.06 * 0.45 { continue } // the fork
                    if lastLink, rawT > 1 {
                        // Past the tip: the fin ends square, with its edge.
                        if (rawT - 1) * len <= 1, abs(across) <= hw + 1, row[px] == 0 { row[px] = fin.edge | tailMark }
                        continue
                    }
                    let dist = d2.squareRoot()
                    if dist <= hw {
                        // Rays: a few darker lines fanning to the trailing edge.
                        let ray = abs(un * 2.5 - (un * 2.5).rounded()) < 0.13 && s > Koi.bodyEnd + 0.05
                        row[px] = ((hw - dist < 1 || ray) ? fin.edge : fin.fill) | tailMark
                    } else if dist <= hw + 1, row[px] == 0 {
                        row[px] = fin.edge | tailMark
                    }
                    continue
                }
                guard s <= Koi.bodyEnd else { continue }
                let dist = d2.squareRoot()
                if dist <= hw {
                    let un = clamp(across / max(hw, 1e-6), -1, 1)
                    let tone = KoiTone.of(variety, pattern.value(s: s, u: un))
                    let lit = (qx * lx + qy * ly) / max(hw, 0.75)
                    var ink = tone.main
                    if lit < -0.36 { ink = tone.shade }
                    else if lit > 0.3, lit < 0.78 { ink = tone.lit }
                    // The dorsal fin: a thin dark line down the back.
                    if dist < 0.72, s > 0.3, s < 0.6 { ink = tone.shade }
                    row[px] = ink | flag
                } else if dist <= hw + 1, row[px] & flag == 0 {
                    row[px] = Ink.outline
                }
            }
            }
        }
    }

    /// The columns of one row (as `wx`, the offset from the link's start `a`) that can hold a pixel the
    /// link paints, as two spans (the second empty but for a cap's two half-discs). `mode` 0 is a flank:
    /// the band beside the link (0 ≤ t < 1) within `reach`; 1 the caps: the half-disc behind `a` (t < 0)
    /// and the one past `b` (t ≥ 1); 2 the tail fin: the whole capsule. Conservative by construction:
    /// the caller widens each span by a pixel and keeps every test, so a span can only save work.
    /// `wy` is the row's offset from `a`, (dx, dy) the link, `dd` its length squared, `rl` the band's
    /// half-width × the length, `ra2` and `rb2` the squared radii about a and b. No allocation.
    @inline(__always)
    static func rowSpans(mode: Int, wy: Double, dx: Double, dy: Double, dd: Double, rl: Double,
                         ra2: Double, rb2: Double) -> ((Double, Double), (Double, Double)) {
        let none = (1.0, 0.0)
        let eps = 1e-6
        // Discs about a (centre wx 0) and b (centre wx dx).
        let ha = ra2 - wy * wy, hb = rb2 - (wy - dy) * (wy - dy)
        let sa = ha >= 0 ? ha.squareRoot() : -1, sb = hb >= 0 ? hb.squareRoot() : -1
        // t's two edges along the row, where t = 0 and t = 1 (nil when the link is near vertical).
        let t0: Double? = abs(dx) > eps ? -wy * dy / dx : nil
        let t1: Double? = abs(dx) > eps ? (dd - wy * dy) / dx : nil
        switch mode {
        case 0:
            var lo = -Double.infinity, hi = Double.infinity
            if let t0, let t1 { lo = min(t0, t1); hi = max(t0, t1) }
            if abs(dy) > eps {
                let e0 = (wy * dx - rl) / dy, e1 = (wy * dx + rl) / dy
                lo = max(lo, min(e0, e1)); hi = min(hi, max(e0, e1))
            } else if abs(wy * dx) > rl + 1 {
                return (none, none)
            }
            return ((lo, hi), none)
        case 1:
            var a = none, b = none
            if sa >= 0 {
                a = (-sa, sa)
                // Behind a: t < 0.
                if let t0 { if dx > 0 { a.1 = min(a.1, t0) } else { a.0 = max(a.0, t0) } }
            }
            if sb >= 0 {
                b = (dx - sb, dx + sb)
                // Past b: t ≥ 1.
                if let t1 { if dx > 0 { b.0 = max(b.0, t1) } else { b.1 = min(b.1, t1) } }
            }
            return (a, b)
        default:
            // The capsule: the hull of the two discs and the band between them.
            var lo = Double.infinity, hi = -Double.infinity
            if sa >= 0 { lo = min(lo, -sa); hi = max(hi, sa) }
            if sb >= 0 { lo = min(lo, dx - sb); hi = max(hi, dx + sb) }
            if abs(dy) > eps {
                let e0 = (wy * dx - rl) / dy, e1 = (wy * dx + rl) / dy
                var bl = min(e0, e1), bh = max(e0, e1)
                if let t0, let t1 { bl = max(bl, min(t0, t1)); bh = min(bh, max(t0, t1)) }
                if bl <= bh { lo = min(lo, bl); hi = max(hi, bh) }
            } else {
                return ((-Double.infinity, Double.infinity), none)
            }
            return ((lo, hi), none)
        }
    }

    /// A pair of fins at fraction `s`, one each side, swept back and swinging.
    private func fins(at sFin: Double, length fl: Double, width fw: Double, spread: Double, swing: Double,
                      _ k: Koi, _ sp: KoiSprite, scale: Double, ink: (fill: UInt8, edge: UInt8)) {
        let (c, tan, nrm) = frame(sFin)
        let hw = Koi.halfWidth(sFin) * scale
        guard fl > 1 else { return }
        let profile = Self.finProfile
        for sideIndex in 0..<2 {
            let side = sideIndex == 0 ? -1.0 : 1.0
            let root = c + nrm * (side * hw * 0.8)
            let ang = spread + swing * sin(k.finPhase + side * 0.6)
            let dir = (tan * -1).rotated(by: -side * ang)
            let across = dir.perpendicular
            let tip = root + dir * fl
            let reach = fw + 2
            let xa = max(sp.x0, ifloor(min(root.x, tip.x) - reach) - sp.originX)
            let xb = min(sp.x1, ifloor(max(root.x, tip.x) + reach) - sp.originX)
            let ya = max(sp.y0, ifloor(min(root.y, tip.y) - reach) - sp.originY)
            let yb = min(sp.y1, ifloor(max(root.y, tip.y) + reach) - sp.originY)
            guard xa <= xb, ya <= yb else { continue }
            for py in ya...yb {
                let wy = Double(py + sp.originY) + 0.5 - root.y
                let row = sp.px + py * sp.side
                for px in xa...xb {
                    let wx = Double(px + sp.originX) + 0.5 - root.x
                    let r = wx * dir.x + wy * dir.y
                    guard r >= -1, r <= fl + 1 else { continue }
                    let a = abs(wx * across.x + wy * across.y)
                    let x = clamp(r / fl, 0, 1) * 32
                    let j = min(31, Int(x))
                    let w = fw * (profile[j] + (profile[j + 1] - profile[j]) * (x - Double(j)))
                    if r >= 0, r <= fl, a <= w {
                        row[px] = (w - a < 0.9 && r > fl * 0.35) ? ink.edge : ink.fill
                    } else if a <= w + 1, row[px] == 0 {
                        row[px] = ink.edge
                    }
                }
            }
        }
    }
}
