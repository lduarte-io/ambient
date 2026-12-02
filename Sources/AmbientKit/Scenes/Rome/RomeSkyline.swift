import Foundation

// The far layer, painted into the cached town: the banded sky, the hill with its umbrella pines and
// cypresses, the distant roofline, the bell towers and the domes — one great ribbed dome a little apart.
// Everything here is a hazy two-ink silhouette that takes the hour's far colours.

extension RomeScene {
    static let bayer: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

    func paintSky(_ c: ColorCanvas) {
        let L = layout
        let base = Double(max(8, L.skyBase))
        for y in 0..<min(L.H, L.groundY) {
            let f = min(4.999, Double(y) / base * 5)
            let i = Int(f)
            let frac = Float(f - Double(i))
            let a = light.sky(i).packed, b = light.sky(i + 1).packed
            let row = y * L.W
            for x in 0..<L.W {
                let d = (RomeScene.bayer[(y & 3) * 4 + (x & 3)] + 0.5) / 16
                c.pixels[row + x] = frac > d ? b : a
            }
        }
    }

    func paintFar(_ c: ColorCanvas) {
        let L = layout, W = L.W, u = L.u
        var r = SplitMix64(seed: UInt64(L.seed) &+ 11)
        let far = light.far, shade = light.farShade
        let mid = far.mixed(shade, 0.5)
        let dark = shade.mixed(.black, 0.3)
        let base = L.skyBase

        // The distant roofline.
        var x = 0
        while x < W {
            let w = r.int(5, 14), h = Int(r.range(3, 12) * u)
            let top = base - h
            c.fillRect(x: x, y: top, w: w, h: L.groundY - top, r.chance(0.5) ? mid : shade)
            c.fillRect(x: x, y: top, w: w, h: 1, far)
            if sunSide != 0 { c.fillRect(x: sunSide < 0 ? x : x + w - 1, y: top, w: 1, h: h, far) }
            if h > 5, r.chance(0.6) {
                for k in 0..<max(1, w / 3) { c.plot(x + 1 + k * 3, top + 3, dark) }
            }
            x += w
        }

        // The hill at the left, crowned with pines and cypress.
        let hillW = Double(W) * 0.40, hillH = Double(L.H) * 0.085
        let pine = light.lit(RGB(hex: RomeInk.pine)).mixed(far, 0.4)
        let pineDark = light.shaded(RGB(hex: RomeInk.pineDark)).mixed(shade, 0.4)
        let trunk = dark
        @inline(__always) func hillTop(_ x: Int) -> Int {
            let s = clamp((Double(x) + 0.15 * hillW) / (1.15 * hillW), 0, 1)
            return base - Int(2 * u) - Int(hillH * pow(sin(.pi * s), 0.8))
        }
        // The hill's body: one hazy green, lit on the side the sun is on and cooler on the other, the turn
        // across the crest ordered-dithered over a few pixels so it reads as a rounded hill.
        let peakX = 0.425 * hillW
        let body = light.lit(RGB(hex: 0x587048)).mixed(far, 0.5)
        let bodyLit = light.lit(RGB(hex: 0x6E8850)).mixed(far, 0.42)
        let bodySh = body.mixed(light.shaded(RGB(hex: 0x40563A)).mixed(shade, 0.45), 0.6)
        let turn = max(6.0, hillW * 0.12)
        for hx in 0..<min(W, Int(hillW)) {
            let top = hillTop(hx)
            guard sunSide != 0 else { c.fillRect(x: hx, y: top, w: 1, h: L.groundY - top, body); continue }
            let toward = clamp((Double(hx) - peakX) / turn * Double(sunSide), -1, 1)   // -1 away … 1 toward
            for y in top..<min(L.groundY, base + 6) {
                let d = Double(RomeScene.bayer[(y & 3) * 4 + (hx & 3)] + 0.5) / 16 - 0.5
                let v = toward + d * 0.9
                c.plot(hx, y, v > 0.33 ? bodyLit : (v < -0.33 ? bodySh : body))
            }
            if base + 6 < L.groundY { c.fillRect(x: hx, y: base + 6, w: 1, h: L.groundY - base - 6, body) }
        }
        // Groves down its flank: rows of small flat-topped pines with clearings between, a cypress here
        // and there — each a shape, never a noise field.
        let grove = pineDark.mixed(shade, 0.2), groveTop = pine.mixed(far, 0.2)
        for row in 0..<3 {
            var gx = 2 + row * 3
            while gx < Int(hillW) - 3 {
                let h = RomeHash.cell(gx, row, L.seed &+ 17)
                let cw = 3 + Int(h % 4)
                let gy = hillTop(gx + cw / 2) + 4 + row * max(4, Int(4.5 * u)) + Int(h >> 4 & 1)
                if h % 5 != 0, gy < base + 2 {
                    if h % 7 == 3 {
                        // A cypress.
                        c.fillRect(x: gx + 1, y: gy - 4, w: 1, h: 6, grove); c.fillRect(x: gx, y: gy - 2, w: 3, h: 4, grove)
                    } else {
                        c.fillRect(x: gx + 1, y: gy - 1, w: max(1, cw - 2), h: 1, groveTop)
                        c.fillRect(x: gx, y: gy, w: cw, h: 1, grove)
                        c.plot(gx + cw / 2, gy + 1, dark)
                    }
                }
                gx += cw + 1 + Int(h >> 6 % 4)
            }
        }
        let vx = Int(hillW * 0.62), vy = hillTop(vx) + Int(5 * u)
        if vx + 12 < W {
            c.fillRect(x: vx, y: vy - 5, w: 11, h: 6, far.mixed(.white, 0.12)); c.fillRect(x: vx - 1, y: vy - 6, w: 13, h: 1, shade)
            c.fillRect(x: vx + 4, y: vy - 9, w: 3, h: 3, far.mixed(.white, 0.12)); c.fillRect(x: vx + 3, y: vy - 10, w: 5, h: 1, shade)
            c.plot(vx + 2, vy - 3, dark); c.plot(vx + 5, vy - 3, dark); c.plot(vx + 8, vy - 3, dark)
        }
        let trees = max(4, Int(9 * u))
        for i in 0..<trees {
            let tx = Int(hillW * (0.04 + 0.84 * (Double(i) + r.range(0, 0.7)) / Double(trees)))
            guard tx >= 0, tx < W else { continue }
            let gy = hillTop(tx)
            if i % 3 == 1 {
                // A cypress: a narrow dark flame.
                let h = max(6, Int(r.range(9, 15) * u))
                for j in 0..<h {
                    let w = j < 2 ? 1 : (j > h - 3 ? 2 : 3)
                    c.fillRect(x: tx - w / 2, y: gy - h + j, w: w, h: 1, pineDark)
                }
                if sunSide != 0 { c.fillRect(x: tx + (sunSide < 0 ? -1 : 1), y: gy - h + 3, w: 1, h: max(1, h - 5), pine.mixed(pineDark, 0.5)) }
            } else {
                // An umbrella pine: a bare trunk under a flat parasol.
                let th = max(5, Int(r.range(8, 13) * u)), cw = max(5, Int(r.range(9, 15) * u)) | 1
                let chh = max(2, Int(3.4 * u))
                c.fillRect(x: tx, y: gy - th, w: 1, h: th, trunk)
                c.plot(tx - 1, gy - th, trunk); c.plot(tx + 1, gy - th - 1, trunk)
                for j in 0...chh {
                    let w = j == 0 ? cw - 4 : (j == chh ? cw - 2 : cw)
                    c.fillRect(x: tx - w / 2, y: gy - th - chh + j - 1, w: w, h: 1, j == chh ? pineDark : (j == 0 ? pine : pine.mixed(pineDark, 0.4)))
                }
            }
        }

        // Bell towers and small domes along the roofline.
        let towers = max(2, Int(Double(W) / 150))
        for i in 0..<towers {
            let tx = Int(Double(W) * (0.30 + 0.55 * (Double(i) + r.range(0.1, 0.8)) / Double(towers)))
            let tw = max(3, Int(5 * u)), th = Int(r.range(16, 28) * u)
            guard abs(tx - L.domeX) > L.domeR + tw + 2 else { continue }
            let top = base - th
            c.fillRect(x: tx, y: top, w: tw, h: th + 2, shade)
            if sunSide != 0 { c.fillRect(x: sunSide < 0 ? tx : tx + tw - 1, y: top, w: max(1, tw / 2), h: th, far) }
            c.fillRect(x: tx + tw / 2, y: top + 2, w: 1, h: 2, dark)
            if th > 14 { c.fillRect(x: tx + tw / 2, y: top + 7, w: 1, h: 2, dark) }
            c.fillRect(x: tx - 1, y: top, w: tw + 2, h: 1, far)
            for j in 1...max(1, tw / 2 + 1) { c.fillRect(x: tx + j - 1, y: top - j, w: max(1, tw - 2 * (j - 1)), h: 1, mid) }
        }
        let domes = max(2, Int(Double(W) / 110))
        for i in 0..<domes {
            let dx = Int(Double(W) * (0.34 + 0.6 * (Double(i) + r.range(0.1, 0.9)) / Double(domes)))
            let dr = max(3, Int(r.range(3.6, 6.4) * u))
            guard abs(dx - L.domeX) > L.domeR + dr + 3 else { continue }
            paintDome(c, cx: dx, baseY: base - Int(r.range(2, 7) * u), r: dr, ribs: false)
        }
        paintDome(c, cx: L.domeX, baseY: L.domeY, r: L.domeR, ribs: true)
    }

    /// A dome on its drum with a lantern on top; the great one is ribbed.
    func paintDome(_ c: ColorCanvas, cx: Int, baseY: Int, r: Int, ribs: Bool) {
        let far = light.far, shade = light.farShade
        let dark = shade.mixed(.black, 0.3)
        let mid = far.mixed(shade, 0.55)
        let drumH = max(2, r * 2 / 5), drumHW = max(2, r - 1)
        let groundY = layout.groundY
        // The drum (and its wall on down, behind the roofs).
        c.fillRect(x: cx - drumHW, y: baseY - drumH, w: drumHW * 2 + 1, h: groundY - baseY + drumH, shade)
        if sunSide != 0 {
            c.fillRect(x: sunSide < 0 ? cx - drumHW : cx + 1, y: baseY - drumH, w: drumHW, h: drumH, mid)
        }
        if r >= 6 {
            var wx = cx - drumHW + 1
            while wx < cx + drumHW { c.fillRect(x: wx, y: baseY - drumH + 1, w: 1, h: max(1, drumH - 2), dark); wx += 3 }
        }
        c.fillRect(x: cx - drumHW - 1, y: baseY - drumH - 1, w: drumHW * 2 + 3, h: 1, far)
        // The shell.
        let dh = max(3, Int(Double(r) * 1.08))
        let top = baseY - drumH - 1
        for j in 0..<dh {
            let t = Double(j) / Double(dh)
            let hw = Int((Double(r) * (1 - t * t).squareRoot()).rounded())
            let y = top - 1 - j
            for dx in -hw...hw {
                let side = Double(dx) / Double(max(1, hw))
                var ink = shade
                if sunSide != 0 {
                    let s = side * Double(sunSide)
                    ink = s > 0.25 ? far : (s > -0.3 ? mid : shade)
                } else if side < -0.5 { ink = mid }
                if ribs, hw > 3 {
                    let a = Int((Double(hw) * 0.42).rounded()), b = Int((Double(hw) * 0.8).rounded())
                    if dx == 0 || abs(dx) == a || abs(dx) == b { ink = dark.mixed(shade, 0.4) }
                }
                if abs(dx) == hw { ink = dark.mixed(shade, 0.5) }
                c.plot(cx + dx, y, ink)
            }
        }
        // The lantern, its cap and the ball.
        let lw = max(1, r / 5), lh = max(2, r / 3)
        let ly = top - dh - lh
        c.fillRect(x: cx - lw, y: ly, w: lw * 2 + 1, h: lh, mid)
        c.fillRect(x: cx, y: ly + 1, w: 1, h: max(1, lh - 1), dark)
        c.fillRect(x: cx - lw - 1, y: ly, w: lw * 2 + 3, h: 1, far)
        c.fillRect(x: cx - max(0, lw - 1), y: ly - 1, w: max(1, lw * 2 - 1), h: 1, shade)
        c.fillRect(x: cx, y: ly - 3, w: 1, h: 2, dark)
        if ribs { c.plot(cx - 1, ly - 3, dark); c.plot(cx + 1, ly - 3, dark); c.plot(cx, ly - 4, dark) }
    }
}
