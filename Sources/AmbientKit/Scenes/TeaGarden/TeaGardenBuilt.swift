import Foundation

// The built things: the tea house corner, the stone lantern on the islet, the arched vermilion bridge.

extension TGGarden {
    func paintTeaHouse() {
        let g = geo
        let eave = g.eaveY
        // The roof: a deep eave rising away to the right, its courses following the slope.
        base.stamp = TGKind.roofTile
        let course = max(3, Int(4 * g.u))
        // The slope reaches its top at the design's right edge: the frame's, unless a tall frame has the
        // house running on past it.
        let span = g.tall ? max(1, g.roofRight - Double(g.roofLeft)) : Double(max(1, g.W - g.roofLeft))
        for x in g.roofLeft..<g.W {
            let s = Double(x - g.roofLeft) / span
            let top = Int(Double(eave) - 3 * g.u - s * (Double(eave) - 3 * g.u - g.y(0.035, .teahouse)))
            for y in top...eave {
                let ink: UInt8
                if y == top { ink = TG.outline }
                else if y == eave { ink = TG.wood0 }
                else if y == eave - 1 { ink = TG.wood2 }
                else { ink = (y - top) % course == 1 ? TG.roof1 : TG.roof0 }
                base.plot(x, y, ink)
            }
        }
        // The corner post, the plaster above the lintel, the shoji, the boards below.
        base.stamp = TGKind.plain
        let x0 = g.teaPostX
        let postW = max(2, Int(3.5 * g.u))
        let lintel = Int(g.y(0.268, .teahouse)), sill = Int(g.y(0.505, .teahouse))
        let cw = max(5, Int(g.w(0.036))), ch = max(5, Int(g.h(0.052)))
        let plank = max(5, Int(7 * g.u))
        for y in (eave + 1)..<g.verandaY {
            for x in x0..<g.W {
                let ink: UInt8
                if x < x0 + postW {
                    ink = x == x0 || x == x0 + postW - 1 ? TG.wood0 : TG.wood1
                } else if y < lintel {
                    ink = y < eave + 4 || tgBayer(x, y) > 0.55 ? TG.plasterShade : TG.plaster
                } else if y < lintel + max(2, Int(2 * g.u)) {
                    ink = TG.wood0
                } else if y < sill {
                    let lx = (x - x0 - postW) % cw, ly = (y - lintel) % ch
                    if lx == 0 || ly == 0 { ink = TG.wood0 } else { ink = TG.paper; panes.append(Int32(y * g.W + x)) }
                } else {
                    ink = y == sill || (x - x0) % plank == 0 ? TG.wood0 : TG.wood1
                }
                base.plot(x, y, ink)
            }
        }
        // The veranda's edge, and the dark under it.
        let vx = x0 - Int(8 * g.u), vh = max(3, Int(5 * g.u))
        for x in vx..<g.W {
            for y in g.verandaY..<(g.verandaY + vh) {
                base.plot(x, y, y == g.verandaY ? TG.wood2 : (y == g.verandaY + vh - 1 ? TG.wood0 : TG.wood1))
            }
            let under = g.verandaY + vh
            let post = (x - vx) % max(8, Int(26 * g.u)) < max(2, Int(2.5 * g.u))
            if x > vx + Int(2 * g.u) {
                for y in under..<(under + max(4, Int(11 * g.u))) { base.plot(x, y, post ? TG.wood0 : TG.outline) }
            }
        }
    }

    /// A dressed-stone block: lit on its left, dark on its right, a dark line under.
    private func block(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        guard w > 0, h > 0 else { return }
        for yy in y..<(y + h) {
            for xx in x..<(x + w) {
                let ink: UInt8 = yy == y + h - 1 && h > 1 ? TG.stone0 : (xx == x ? TG.stone2 : (xx >= x + w - max(1, w / 4) ? TG.stone0 : TG.stone1))
                base.plot(xx, yy, ink)
            }
        }
    }

    func paintLantern() {
        let g = geo, u = g.u
        base.stamp = TGKind.built
        let cx = Int(g.lantern.x)
        var y = Int(g.lantern.y)
        func layer(_ w: Double, _ h: Double) -> (x: Int, y: Int, w: Int, h: Int) {
            let wi = max(2, Int((w * u).rounded())), hi = max(1, Int((h * u).rounded()))
            y -= hi
            return (cx - wi / 2, y, wi, hi)
        }
        var r = layer(20, 4); block(r.x, r.y, r.w, r.h)
        r = layer(7, 16); block(r.x, r.y, r.w, r.h)
        r = layer(17, 4); block(r.x, r.y, r.w, r.h)
        r = layer(12, 10); block(r.x, r.y, r.w, r.h)
        // The firebox's window.
        let ww = max(1, r.w / 3), wh = max(2, r.h / 2)
        for yy in (r.y + (r.h - wh) / 2)..<(r.y + (r.h - wh) / 2 + wh) {
            for xx in (cx - ww / 2)..<(cx - ww / 2 + ww) {
                base.plot(xx, yy, TG.outline)
                if xx >= 0, yy >= 0, xx < g.W, yy < g.H { lanternWindow.append(Int32(yy * g.W + xx)) }
            }
        }
        // The cap: a wide roof with turned-up corners, and the finial.
        let capH = max(3, Int((8 * u).rounded())), capW = max(6, Int((28 * u).rounded()))
        for k in 0..<capH {
            let w = max(3, capW - (capH - 1 - k) * capW / (capH + 1))
            block(cx - w / 2, y - capH + k, w, 1)
            base.plot(cx - w / 2, y - capH + k, TG.stone2)
        }
        base.plot(cx - capW / 2 - 1, y - 2, TG.stone1); base.plot(cx + capW / 2, y - 2, TG.stone0)
        for xx in (cx - capW / 2)..<(cx - capW / 2 + capW) { base.plot(xx, y - 1, TG.outline) }
        lanternCap = (cx, y - 2, capW / 2 + max(1, Int(u.rounded())), capH)
        y -= capH
        r = layer(4, 5); block(r.x, r.y, r.w, r.h)
    }

    /// Winter's hat of snow on the lantern's cap: a rounded heap over the roof, its top edge in blue
    /// shade so it reads against the white bank behind, shaded on its lower right.
    func paintLanternSnow(_ f: TGFrame, cover: Double) {
        let amount = clamp((cover - 0.32) / 0.45, 0, 1)
        guard amount > 0.05 else { return }
        let c = lanternCap
        let rise = Double(c.h) * 0.55 + Double(c.h) * 0.75 * amount
        let hw = Double(c.halfW) * (0.8 + 0.2 * amount)
        for dx in -Int(hw)...Int(hw) {
            let t = Double(dx) / (hw + 0.5)
            let top = c.bottom - Int((rise * (1 - t * t).squareRoot()).rounded())
            let bottom = c.bottom - (abs(t) > 0.82 ? 0 : 1)
            guard top <= bottom else { continue }
            for y in top...bottom {
                let ink: UInt8 = y == top ? TG.ice0 : (t > 0.25 && y > top + 1 ? TG.snow0 : TG.snow1)
                f.plot(c.cx + dx, y, ink)
            }
        }
    }

    func buildBridge() {
        let g = geo, u = g.u
        let xa = Int(g.bridgeX0), xb = Int(g.bridgeX1)
        let deckT = max(2, Int((3 * u).rounded())), railH = max(6, Int((13 * u).rounded()))
        let postStep = max(8, Int((17 * u).rounded())), postW = max(1, Int((2 * u).rounded()))
        func put(_ x: Int, _ y: Int, _ ink: UInt8, top: Bool = false) {
            guard x >= 0, y >= 0, x < g.W, y < g.H else { return }
            bridge.append((Int16(x), Int16(y), ink, top ? 1 : 0))
        }
        for x in xa...xb {
            let dy = Int(g.bridgeDeckY(Double(x)).rounded())
            // The deck and the dark under it.
            for k in 0..<deckT { put(x, dy + k, k == 0 ? TG.verm2 : (k == deckT - 1 ? TG.verm0 : TG.verm1)) }
            put(x, dy + deckT, TG.outline)
            // The rails.
            put(x, dy - railH / 2, TG.verm0)
            put(x, dy - railH, TG.verm2, top: true)
            put(x, dy - railH + 1, TG.verm1)
            put(x, dy - railH + 2, TG.verm0)
            // The posts, and a taller newel with a dark cap at each end.
            let end = x - xa < postW + 1 || xb - x < postW + 1
            if (x - xa) % postStep < postW || end {
                let lift = end ? max(2, Int(4 * u)) : 1
                for yy in (dy - railH - lift)..<dy { put(x, yy, (x - xa) % postStep == postW - 1 && postW > 1 ? TG.verm0 : TG.verm1) }
                put(x, dy - railH - lift - 1, end ? TG.outline : TG.verm2, top: true)
                if end { put(x, dy - railH - lift - 2, TG.outline, top: true) }
            }
        }
    }
}
