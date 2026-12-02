import Foundation

// big-sur — the land, painted ONCE as inks (and a depth per pixel) and never per frame: the sky's
// bands, the sea's zones from cobalt to jade, three headlands stepping away up the coast, the coast
// highway's arch bridge over its canyon, the near cliff with its cove and crescent of sand, the sea
// stacks and the arch rock, and the bluff at her feet. Everything is laid out in proportions of the
// canvas, so it is the same coast at 245×160 and at 864×559.

final class BigSurLand {
    let W: Int, H: Int
    /// Sizes scale with this (1 at the Pro's 576×373).
    let k: Double
    let hz: Int
    let base: UnsafeMutablePointer<UInt8>
    /// 0 sky · 1 far sea · 2,3,4 the headlands · 5 the sea · 6 the rocks offshore · 7 the near cliff
    /// and its sand · 9 the bluff.
    let depth: UnsafeMutablePointer<UInt8>

    struct Rock { var cx: Double; var baseY: Double; var halfW: Double; var height: Double }
    let stackA: Rock, stackB: Rock, archRock: Rock, sealRock: Rock
    private(set) var archHole: (x0: Int, x1: Int, y0: Int, y1: Int) = (0, 0, 0, 0)
    /// The cove: its first sandy column, the still-water row and the cliff's foot, per column.
    let coveX0: Int
    private(set) var shore: [Double]
    private(set) var cliffFoot: [Double]
    private(set) var fgTop: [Int]
    /// The far headlands' waterlines (their surf flickers).
    private(set) var farShore: [(x: Int32, y: Int32)] = []
    private(set) var bridge: (x0: Int, x1: Int, deckY: Int) = (0, 0, 0)
    private(set) var lighthouse: (x: Int, y: Int) = (0, 0)
    private(set) var fall: (x: Int, top: Int, bottom: Int) = (0, 0, 0)
    private(set) var creek: [(x: Int32, y: Int32)] = []
    /// The cypress: where its trunk meets the crown, and the post the hawk sits on.
    private(set) var cypressTop = Vec2.zero
    private(set) var post: (x: Int, top: Int) = (0, 0)
    private(set) var seaTopAt: [Int]
    let seed: UInt64

    struct Headland { var tipX: Double; var tipY: Double; var rightTop: Double; var baseRight: Double; var cliffH: Double }
    let heads: [Headland]

    init(size: PixelSize, seed: UInt64) {
        W = size.width; H = size.height
        self.seed = seed
        let Wd = Double(W), Hd = Double(H)
        k = max(0.4, min(Wd / 576, Hd / 373))
        hz = Int(0.40 * Hd)
        base = .allocate(capacity: W * H); base.initialize(repeating: BInk.sky0, count: W * H)
        depth = .allocate(capacity: W * H); depth.initialize(repeating: 0, count: W * H)
        let hzd = Double(hz)
        heads = [
            Headland(tipX: 0.33 * Wd, tipY: hzd + 1, rightTop: 0.285 * Hd, baseRight: hzd + 0.02 * Hd, cliffH: 0.012 * Hd),
            Headland(tipX: 0.44 * Wd, tipY: hzd + 0.03 * Hd, rightTop: 0.23 * Hd, baseRight: hzd + 0.075 * Hd, cliffH: 0.03 * Hd),
            Headland(tipX: 0.54 * Wd, tipY: hzd + 0.08 * Hd, rightTop: 0.15 * Hd, baseRight: hzd + 0.17 * Hd, cliffH: 0.06 * Hd),
        ]
        stackA = Rock(cx: 0.365 * Wd, baseY: 0.615 * Hd, halfW: 0.024 * Wd, height: 0.145 * Hd)
        stackB = Rock(cx: 0.295 * Wd, baseY: 0.59 * Hd, halfW: 0.016 * Wd, height: 0.07 * Hd)
        archRock = Rock(cx: 0.495 * Wd, baseY: 0.71 * Hd, halfW: 0.062 * Wd, height: 0.105 * Hd)
        sealRock = Rock(cx: 0.265 * Wd, baseY: 0.752 * Hd, halfW: 0.052 * Wd, height: 0.024 * Hd)
        coveX0 = Int(0.60 * Wd)
        shore = [Double](repeating: -1, count: W)
        cliffFoot = [Double](repeating: -1, count: W)
        fgTop = [Int](repeating: H, count: W)
        seaTopAt = [Int](repeating: hz, count: W)
        paint()
    }

    deinit { base.deallocate(); depth.deallocate() }

    @inline(__always) private func set(_ x: Int, _ y: Int, _ ink: UInt8, _ d: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        base[y * W + x] = ink
        depth[y * W + x] = d
    }

    private func n(_ x: Double, _ y: Double, _ s: UInt64) -> Double { Noise.smooth(x, y, seed: seed &+ s) }

    func headRidge(_ L: Int, _ x: Double) -> Double {
        let h = heads[L]
        let t = clamp((x - h.tipX) / (Double(W) - h.tipX), 0, 1)
        var y = h.tipY - h.cliffH * smoothstep(0, 0.05, t) - (h.tipY - h.cliffH - h.rightTop) * pow(t, 0.75)
        y += (Noise.smooth(x * 0.045 / k, seed: seed &+ UInt64(L) &* 11) - 0.5) * 0.035 * Double(H) * min(1, t * 6)
        if L == 2 { // the canyon the bridge spans
            let cx = 0.70 * Double(W), half = 0.05 * Double(W)
            y += 0.085 * Double(H) * pow(max(0, 1 - abs(x - cx) / half), 0.8)
        }
        return y
    }

    func headBase(_ L: Int, _ x: Double) -> Double {
        let h = heads[L]
        let t = clamp((x - h.tipX) / (Double(W) - h.tipX), 0, 1)
        return h.tipY + (h.baseRight - h.tipY) * t
    }

    /// The near cliff's skyline.
    func cliffTop(_ x: Double) -> Double {
        let pts: [(Double, Double)] = [(0.575, 0.612), (0.60, 0.50), (0.635, 0.43), (0.70, 0.375), (0.80, 0.315), (0.90, 0.27), (1.0, 0.23)]
        let fx = x / Double(W)
        var y = pts[pts.count - 1].1
        for i in 0..<(pts.count - 1) where fx < pts[i + 1].0 {
            let t = clamp((fx - pts[i].0) / (pts[i + 1].0 - pts[i].0), 0, 1)
            y = pts[i].1 + (pts[i + 1].1 - pts[i].1) * t
            break
        }
        let t = clamp((fx - 0.575) / 0.05, 0, 1)
        return y * Double(H) + (Noise.smooth(x * 0.07 / k, seed: seed &+ 91) - 0.5) * 0.03 * Double(H) * t
    }

    private func paint() {
        let Wd = Double(W), Hd = Double(H)
        // The sky: eight bands, each handing over to the next by dither.
        for y in 0..<hz {
            let f = Double(y) * 8 / Double(hz)
            let b = Int(f), fr = f - Double(b)
            for x in 0..<W {
                var band = b
                if fr > 0.4, BHash.dither(x, y) < (fr - 0.4) / 0.6 { band += 1 }
                set(x, y, BInk.sky0 + UInt8(min(7, band)), 0)
            }
        }
        // The sea, cobalt deepening toward her.
        let seaH = Double(H - hz)
        for y in hz..<H {
            let p = Double(y - hz) / seaH
            for x in 0..<W {
                let q = p + (BHash.dither(x, y) - 0.5) * 0.05
                let ink: UInt8 = y == hz ? BInk.seaFar0 : q < 0.1 ? BInk.seaFar1 : q < 0.36 ? BInk.seaMid : BInk.seaNear
                set(x, y, ink, p < 0.2 ? 1 : 5)
            }
        }
        // The headlands, farthest first.
        let tops: [UInt8] = [BInk.h0Top, BInk.h1Top, BInk.h2Top]
        for L in 0..<3 {
            let h = heads[L]
            for x in Int(h.tipX)..<W {
                let xd = Double(x)
                let top = Int(headRidge(L, xd)), bot = Int(headBase(L, xd))
                guard top < bot else { continue }
                let t = (xd - h.tipX) / (Wd - h.tipX)
                let cliff = max(1, Int(h.cliffH * (0.7 + 0.6 * n(xd * 0.05 / k, 0, 31 + UInt64(L)))))
                for y in top..<bot {
                    var ink = tops[L]
                    if y >= bot - cliff {
                        ink = tops[L] + 1
                        if n(xd * 0.22 / k, Double(y) * 0.05 / k, 41) > 0.62 || y == bot - 1 { ink = tops[L] + 2 }
                    } else {
                        let g = n(xd * 0.035 / k + Double(L) * 9, Double(y) * 0.09 / k, 51)
                        if g > 0.56 || (g > 0.46 && BHash.dither(x, y) < 0.5) { ink = tops[L] + 2 }
                        if y - top < 2 && t > 0.03 && L == 2 { ink = tops[L] + 2 }
                    }
                    set(x, y, ink, UInt8(2 + L))
                }
            }
        }
        paintLighthouse()
        paintBridge()
        paintCove()
        paintRocks()
        paintBluff()
        // Where the far land meets the water (its surf), and the first row of sea per column.
        for L in 0..<3 {
            var x = Int(heads[L].tipX) - 1
            while x < W {
                let y = Int(headBase(L, Double(max(x, Int(heads[L].tipX)))))
                if y > 0, y < H, x >= 0, BInk.isWater(base[y * W + x]), depth[(y - 1) * W + x] == UInt8(2 + L) || x < Int(heads[L].tipX) + 1 {
                    farShore.append((Int32(x), Int32(y)))
                }
                x += 1
            }
        }
        _ = Hd
    }

    private func paintLighthouse() {
        // A far light on the farthest point.
        let x = Int(heads[0].tipX + 0.03 * Double(W))
        let y = Int(headRidge(0, Double(x)))
        let h = max(3, Int(5 * k))
        // A white tower, its lantern a dark cap that lights only when the lamp flashes (burn-in: nothing
        // bright may sit on one pixel all night).
        for r in 1..<h { set(x, y - r, BInk.concreteShade, 2); if k > 0.8 { set(x + 1, y - r, BInk.h0Shade, 2) } }
        set(x, y - h, BInk.outline, 2)
        set(x, y - h - 1, BInk.outline, 2)
        lighthouse = (x, y - h)
    }

    private func paintBridge() {
        let Wd = Double(W), Hd = Double(H)
        let cx = 0.70 * Wd, half = 0.05 * Wd
        let x0 = Int(cx - half * 0.92), x1 = Int(cx + half * 0.92)
        let deck = Int(min(headRidge(2, Double(x0)), headRidge(2, Double(x1)))) + 1
        let rise = 0.058 * Hd
        // The canyon's shadow behind the arch.
        for x in x0...x1 {
            let gy = Int(headRidge(2, Double(x)))
            for y in deck..<max(deck, gy) where depth[y * W + x] <= 3 { set(x, y, BInk.h1Shade, 3) }
        }
        var lastArch = deck
        for x in x0...x1 {
            let d = (Double(x) - cx) / (half * 0.92)
            let arch = deck + 2 + Int(rise * d * d)
            // Deck, parapet shadow, the arch rib, and a spandrel column every few pixels.
            set(x, deck, BInk.concrete, 4)
            set(x, deck + 1, BInk.concreteShade, 4)
            let ground = Int(headRidge(2, Double(x)))
            if arch < ground {
                set(x, arch, BInk.concrete, 4)
                if abs(arch - lastArch) > 1 { for y in min(arch, lastArch)...max(arch, lastArch) where y < ground { set(x, y, BInk.concrete, 4) } }
                set(x, arch + 1, BInk.concreteShade, 4)
                let gap = max(3, Int(4 * k))
                if (x - x0) % gap == gap / 2, arch - deck > 2 { for y in (deck + 2)..<arch { set(x, y, BInk.concrete, 4) } }
            }
            lastArch = arch
        }
        bridge = (x0 - Int(0.03 * Wd), x1 + Int(0.03 * Wd), deck)
    }

    private func paintCove() {
        let Wd = Double(W), Hd = Double(H)
        let tipX = Int(0.575 * Wd)
        let fallX = Int(0.775 * Wd)
        let span = Wd - Double(coveX0)
        for x in tipX..<W {
            let xd = Double(x)
            let t = max(0, (xd - Double(coveX0)) / span)
            let foot = x < coveX0 ? 0.618 * Hd + (xd - Double(tipX)) * 0.1 : 0.615 * Hd + t * 0.095 * Hd + 2 * k
            let sh = 0.628 * Hd + 0.185 * Hd * pow(t, 0.8)
            cliffFoot[x] = foot
            shore[x] = x < coveX0 ? foot : max(foot + 2, sh)
            let top = Int(cliffTop(xd))
            let footI = Int(foot)
            let cap = Int((0.035 + 0.03 * n(xd * 0.06 / k, 3, 61)) * Hd * min(1, Double(x - tipX) / (0.04 * Wd)))
            let gully = abs(x - fallX) <= max(1, Int(2.5 * k))
            for y in top..<max(top, footI) {
                var ink: UInt8
                if y == top { ink = BInk.outline }
                else if y - top <= cap {
                    let g = n(xd * 0.16 / k, Double(y) * 0.22 / k, 71)
                    ink = g > 0.55 ? BInk.chap1 : BInk.chap0
                    if y - top == cap, BHash.dither(x, y) < 0.5 { ink = BInk.rock2 }
                } else {
                    // Broad buttresses, lit and in shade, handing over by dither; thin broken ledges of
                    // strata tilting across them; crevices running down.
                    let but = n(xd * 0.028 / k, Double(y) * 0.007 / k, 81)
                    ink = but > 0.5 ? BInk.rock0 : BInk.rock1
                    if but > 0.43, but <= 0.5 { ink = BHash.dither(x, y) < (but - 0.43) / 0.07 ? BInk.rock0 : BInk.rock1 }
                    let ledge = (Double(y) + xd * 0.16 + 7 * n(xd * 0.02 / k, 0, 85)) / (11 * k)
                    if ledge - ledge.rounded(.down) < 0.12, BHash.unit(x / 5, Int(ledge)) < 0.75 { ink = ink == BInk.rock0 ? BInk.rock1 : BInk.rock2 }
                    let crev = n(xd * 0.3 / k, Double(y) * 0.035 / k, 83)
                    if crev > 0.7 { ink = BInk.rock2 }
                    if crev > 0.83 { ink = BInk.rock3 }
                    let low = Double(y - top - cap) / Double(max(1, footI - top - cap))
                    if low > 0.8, BHash.dither(x, y) < (low - 0.8) * 4 { ink = ink == BInk.rock0 ? BInk.rock1 : BInk.rock2 }
                    if gully { ink = abs(x - fallX) <= max(0, Int(1.2 * k)) ? BInk.rock3 : BInk.rock2 }
                }
                set(x, y, ink, 7)
            }
            if footI > top { set(x, footI - 1, BInk.rock3, 7) }
            guard x >= coveX0 else { continue }
            // The crescent of sand.
            let shI = Int(shore[x])
            for y in footI..<shI {
                var ink = BInk.sand0
                if y - footI < Int(3 * k) + 1 { ink = BInk.sand1 }
                if BHash.unit(x * 7 + 3, y * 13) < 0.06 { ink = BInk.sand1 }
                if BHash.unit(x * 31, y * 17 + 5) < 0.006 { ink = BInk.rock2 } // wrack and driftwood
                set(x, y, ink, 7)
            }
        }
        // The cove's water: jade against the sand, turquoise beyond, then the open cobalt.
        let ex = Double(coveX0), ey = shore[coveX0]
        for y in Int(0.6 * Hd)..<H {
            for x in Int(0.42 * Wd)..<W {
                guard depth[y * W + x] == 5 else { continue }
                let xd = Double(x), yd = Double(y)
                let dist: Double
                if x >= coveX0 { dist = yd - shore[x] } else {
                    let dx = (ex - xd) * 0.75, dy = yd - ey
                    dist = (dx * dx + dy * dy).squareRoot() + (dy < 0 ? -dy : 0)
                }
                guard dist >= 0 else { continue }
                let q = dist / Hd + (BHash.dither(x, y) - 0.5) * 0.022
                if q < 0.026 { set(x, y, BInk.turq1, 5) } else if q < 0.085 { set(x, y, BInk.turq0, 5) }
            }
        }
        // The creek's fall onto the beach, and its run to the sea.
        let lip = Int(cliffTop(Double(fallX))) + Int(0.14 * Hd)
        fall = (fallX, lip, Int(cliffFoot[fallX]) + Int(2 * k))
        var cxk = Double(fallX)
        var y = fall.bottom
        while y < Int(shore[min(W - 1, Int(cxk))]) {
            cxk -= 0.55 + 0.5 * sin(Double(y) * 0.5)
            let xi = Int(cxk)
            if xi >= coveX0, xi < W - 1 {
                set(xi, y, BInk.sandWet, 7); set(xi + 1, y, BInk.sandWet, 7)
                creek.append((Int32(xi), Int32(y)))
            }
            y += 1
        }
    }

    /// A rock's skyline at a column (its top row), or nil off the rock.
    private func rockTop(_ r: Rock, _ x: Int, spire: Bool) -> Double? {
        let d = (Double(x) - r.cx) / r.halfW
        guard abs(d) < 1 else { return nil }
        let rough = Noise.smooth(Double(x) * (spire ? 0.4 : 0.12) / k, seed: seed &+ UInt64(r.cx)) - 0.5
        let prof = spire ? pow(1 - pow(abs(d + 0.12 * (1 - abs(d))), 1.5), 0.62) : pow(1 - pow(abs(d), 3.2), 0.5) * (0.82 + 0.18 * rough * 2)
        return r.baseY - r.height * max(0, prof) + rough * 2.5 * k * (spire ? 1 : 0.8)
    }

    private func paintRocks() {
        let rocks: [(Rock, Bool)] = [(stackB, true), (stackA, true), (archRock, false), (sealRock, false)]
        for (r, spire) in rocks {
            let isArch = r.cx == archRock.cx
            let hc = r.cx - r.halfW * 0.22, hw = r.halfW * 0.34, hh = r.height * 0.5
            if isArch { archHole = (Int(hc - hw), Int(hc + hw), Int(r.baseY - hh), Int(r.baseY)) }
            for x in Int(r.cx - r.halfW)...Int(r.cx + r.halfW) {
                guard let topD = rockTop(r, x, spire: spire) else { continue }
                let top = Int(topD), bot = Int(r.baseY)
                guard top < bot else { continue }
                let d = (Double(x) - r.cx) / r.halfW
                var holeTop = bot
                if isArch, abs(Double(x) - hc) < hw {
                    let e = (Double(x) - hc) / hw
                    holeTop = Int(r.baseY - hh * (1 - e * e).squareRoot())
                }
                for y in top..<holeTop {
                    let j = BHash.unit(x * 3 + y, y * 7 + x) - 0.5
                    let strata = n(Double(x) * 0.05 / k, Double(y) * 0.35 / k, 101)
                    var ink: UInt8 = d + j * 0.3 < -0.3 ? BInk.stack0 : d + j * 0.3 < 0.28 ? BInk.stack1 : BInk.stack2
                    if strata > 0.68, ink != BInk.stack2 { ink += 1 }
                    if y >= bot - Int(2 * k) - 1 { ink = BInk.stack2 } // wet at the waterline
                    if isArch, y >= holeTop - 2, abs(Double(x) - hc) < hw { ink = BInk.stack2 }
                    set(x, y, ink, 6)
                }
            }
        }
        // Dark outlines round the rocks (the house style).
        var edge: [Int] = []
        for y in 1..<(H - 1) {
            for x in 1..<(W - 1) where depth[y * W + x] == 6 {
                let i = y * W + x
                if depth[i - 1] != 6 || depth[i + 1] != 6 || depth[i - W] != 6 { edge.append(i) }
            }
        }
        for i in edge { base[i] = BInk.outline }
    }

    private func paintBluff() {
        let Wd = Double(W), Hd = Double(H)
        // Her bluff: higher on the left, where the cypress stands.
        for x in 0..<W {
            let xd = Double(x)
            let top = Hd * (0.805 + 0.115 * smoothstep(0.1, 1, xd / Wd)) + (Noise.smooth(xd * 0.05 / k, seed: seed &+ 111) - 0.5) * 7 * k
            let ti = Int(top)
            fgTop[x] = ti
            for y in ti..<H {
                let dy = y - ti
                var ink: UInt8
                if dy == 0 { ink = BInk.outline }
                else if dy <= 2 { ink = BHash.unit(x, y * 5) < 0.6 ? BInk.fg0 : BInk.fg1 }
                else {
                    // Swathes of deeper green: value noise sampled on a slant, two octaves, its edge
                    // dithered (thresholded on the lattice's own axes it left straight-edged blocks).
                    let yd = Double(y)
                    let u = (xd * 0.075 + yd * 0.06) / k, v = (yd * 0.19 - xd * 0.035) / k
                    let g = 0.7 * n(u, v, 121) + 0.3 * n(u * 2.3 + 5, v * 2.3 + 3, 125)
                    let deep = Double(dy) / max(1, Hd - top)
                    let t = g + deep * 0.3 - 0.6
                    ink = t > 0.035 || (t > -0.035 && BHash.dither(x, y) < (t + 0.035) / 0.07) ? BInk.fg2 : BInk.fg1
                    if BHash.unit(x * 5 + 1, y * 3) < 0.07 { ink = BInk.fg0 }
                    if BHash.unit(x * 11, y * 9 + 2) < 0.03 + deep * 0.08 { ink = BInk.fg2 }
                }
                set(x, y, ink, 9)
            }
        }
        // Ice plant, in mats that hang over the edge, in magenta bloom.
        for (fx, fw) in [(0.47, 0.085), (0.76, 0.07), (0.215, 0.045)] {
            let cx = fx * Wd, hw = fw * Wd
            for x in Int(cx - hw)...Int(cx + hw) where x >= 0 && x < W {
                let d = (Double(x) - cx) / hw
                let hgt = Int((0.05 * Hd) * (1 - d * d) * (0.7 + 0.6 * Noise.smooth(Double(x) * 0.2, seed: seed &+ 131)))
                for y in (fgTop[x] - 1)..<(fgTop[x] + hgt) where y < H {
                    let r = BHash.unit(x * 3 + 7, y * 5 + 1)
                    let ink: UInt8 = y == fgTop[x] - 1 ? BInk.outline : r < 0.14 ? BInk.magenta0 : r < 0.2 ? BInk.magenta1 : r < 0.45 ? BInk.fg2 : BInk.iceGreen
                    set(x, y, ink, 9)
                }
            }
        }
        // The cypress's trunk: grey, wind-bent toward the land, forking into the crown.
        let bx = 0.075 * Wd, by = Hd * 0.9
        let tx = 0.15 * Wd, ty = 0.615 * Hd
        cypressTop = Vec2(tx, ty)
        func limb(_ a: Vec2, _ b: Vec2, _ w0: Double, _ w1: Double, bow: Double = 3) {
            let steps = Int(max(abs(b.x - a.x), abs(b.y - a.y)) * 1.5) + 1
            for s in 0...steps {
                let t = Double(s) / Double(steps)
                let p = Vec2(a.x + (b.x - a.x) * t + sin(t * 3.1) * bow * k, a.y + (b.y - a.y) * t)
                let w = max(1, Int((w0 + (w1 - w0) * t).rounded()))
                let x0 = Int(p.x) - w / 2
                for dx in -1...w {
                    // Grey weathered bark: a lit windward edge, ridges running up it, a dark lee edge.
                    let ink: UInt8
                    if dx < 0 || dx == w { ink = BInk.outline }
                    else if dx == 0 { ink = BInk.trunk1 }
                    else if dx >= w - 1 - w / 4 { ink = BInk.trunk0 }
                    else { ink = (dx + Int(p.y / (2 * k))) % 3 == 0 ? BInk.trunk0 : BInk.wood1 }
                    set(x0 + dx, Int(p.y), ink, 9)
                }
            }
        }
        // Two twisting stems from one root, and limbs out to the crown's pads.
        limb(Vec2(bx, by + 0.02 * Hd), Vec2(tx, ty), 9 * k, 3.5 * k)
        limb(Vec2(bx + 0.012 * Wd, by - 0.02 * Hd), Vec2(tx + 0.055 * Wd, ty + 0.005 * Hd), 4.5 * k, 2.2 * k, bow: -4)
        limb(Vec2(tx + 0.055 * Wd, ty + 0.005 * Hd), Vec2(tx + 0.12 * Wd, ty - 0.03 * Hd), 2.2 * k, 1.2 * k, bow: 1)
        limb(Vec2(tx, ty), Vec2(tx + 0.06 * Wd, ty - 0.07 * Hd), 2.6 * k, 1.2 * k)
        limb(Vec2(tx, ty), Vec2(tx - 0.035 * Wd, ty - 0.05 * Hd), 2 * k, 1, bow: -1.5)
        // The fence post the hawk keeps, and a leaning one beyond it.
        let px = Int(0.635 * Wd)
        let ph = Int(0.085 * Hd)
        let pw = max(2, Int(3 * k))
        let ptop = fgTop[px] - ph
        for y in ptop..<(fgTop[px] + 2) {
            for dx in 0..<pw { set(px + dx, y, y == ptop ? BInk.outline : dx == 0 ? BInk.wood1 : BInk.wood0, 9) }
            set(px + pw, y, BInk.outline, 9)
        }
        post = (px, ptop)
        let qx = Int(0.70 * Wd), qh = Int(0.05 * Hd)
        for r in 0..<qh { set(qx + r / 5, fgTop[qx] - r, BInk.wood0, 9); set(qx + r / 5 + 1, fgTop[qx] - r, BInk.outline, 9) }
    }
}
