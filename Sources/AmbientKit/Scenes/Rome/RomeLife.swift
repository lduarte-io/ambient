import Foundation

// The town's own small motions, drawn each frame over the cached picture: the fountain's water and the
// nasone's thread of it, the church clock's hands and the bell, laundry on its lines, the lamps' light.

extension RomeScene {
    /// How much of a lamp's warm light reaches this spot (0 … 1): what stands under a lamp at night is
    /// painted warm.
    func lampWarmth(atX x: Int, y: Int) -> Float {
        guard light.lamps > 0.3 else { return 0 }
        var best: Float = 0
        for (i, l) in layout.lamps.enumerated() where lampOn(i) {
            let dx = Float(x - l.x), dy = Float(y - l.footY) * 2
            let d = (dx * dx + dy * dy).squareRoot()
            best = max(best, 1 - d / Float(34 * max(0.6, layout.u)))
        }
        return max(0, best) * 0.8
    }

    /// The lamps come on one by one as the dusk deepens.
    @inline(__always) func lampOn(_ i: Int) -> Bool {
        light.lamps > 0.28 + 0.6 * RomeHash.unit(UInt32(i), layout.seed)
    }

    func drawFountain(_ c: ColorCanvas) {
        let L = layout
        let fx = L.fountainX, fy = L.fountainY, rx = L.fountainRX, ry = L.fountainRY
        let inShade = fy > groundShadeLine(fx)
        let water = inShade ? shaded(RomeInk.water) : lit(RomeInk.water)
        let dark = inShade ? shaded(RomeInk.waterDark) : lit(RomeInk.waterDark)
        let glint = light.lit(RGB(hex: RomeInk.waterLight)).mixed(light.sun, sunSide != 0 ? 0.4 : 0)
        let frame = UInt32(truncatingIfNeeded: Int(time * 5))
        // The pool: ripples running outward from where the water falls.
        for dy in -(ry - 1)...(ry - 1) {
            let e = (1 - Double(dy * dy) / Double(ry * ry)).squareRoot()
            let half = Int(Double(rx - 2) * e)
            guard half > 0 else { continue }
            for dx in -half...half {
                let x = fx + dx, y = fy + dy
                let rr = (Double(dx * dx) / Double(rx * rx) + Double(dy * dy) / Double(ry * ry)).squareRoot()
                let wave = sin(rr * 16 - time * 3.2 + Double(RomeHash.cell(dx / 3, dy, 3) % 5))
                var ink = wave > 0.55 ? dark : water
                if wave < -0.82, RomeHash.cell(x, y, frame) % 3 == 0 { ink = glint }
                c.plot(x, y, ink)
            }
        }
        // Coins' rings.
        for r in rings {
            let age = time - r.t
            guard age >= 0, age < 2.2 else { continue }
            let rad = 2 + age * 9
            let a = Float(1 - age / 2.2)
            var th = 0.0
            while th < 2 * .pi {
                let dx = cos(th) * rad, dy = sin(th) * rad * Double(ry) / Double(rx)
                let x = Int(r.x + dx), y = Int(r.y + dy)
                let ex = Double(x - fx) / Double(rx - 2), ey = Double(y - fy) / Double(max(1, ry - 1))
                if ex * ex + ey * ey < 1 { c.blend(x, y, glint, a) }
                th += 1 / max(2, rad)
            }
        }
        // The water falling: from the finial into the bowl, from the bowl's lip to the pool.
        let stemH = max(8, rx / 2), bowlRX = max(5, rx * 2 / 5)
        let by = fy - stemH
        let run = Int(time * 22)
        let fall = light.lit(RGB(hex: 0xDDF4F4)).mixed(light.sun, sunSide != 0 ? 0.3 : 0)
        let fallD = light.lit(RGB(hex: RomeInk.water))
        for sideIndex in 0..<2 {
            let side = sideIndex * 2 - 1
            // The top jet's little arc.
            for k in 0..<5 {
                let x = fx + side * (1 + k * (bowlRX - 2) / 5), y = by - 9 + (k * k) / 3 + (k == 0 ? 0 : 1)
                if (k + run) % 3 != 0 { c.plot(x, y, fall) }
            }
            // Threads over the lip.
            for n in 0..<3 {
                let lip = n == 0 ? bowlRX : (n == 1 ? bowlRX * 2 / 3 : bowlRX / 3)
                let x = fx + side * lip
                let top = by - (n == 0 ? 2 : 0)
                let bottom = fy - 1 + n
                for y in stride(from: top, to: bottom, by: 1) {
                    let on = (y - run + n * 2 + (side < 0 ? 1 : 0)) % 4 != 0
                    c.plot(x, y, on ? fall : fallD)
                }
                // Where it lands: a spatter.
                if (run + n) & 1 == 0 { c.plot(x - 1, bottom, fall); c.plot(x + 1, bottom, fall) } else { c.plot(x, bottom, fall); c.plot(x + side, bottom - 1, fall) }
            }
        }
        // The nasone's thread and its puddle.
        let nx = L.nasoneX, ny = L.nasoneY
        for j in 0..<5 { if (j + run) % 3 != 0 { c.plot(nx + 5, ny - 4 + j, fall) } }
        c.plot(nx + 4 + (run & 1) * 2, ny + 1, fall)
        c.plot(nx + 5, ny + 2, light.lit(RGB(hex: RomeInk.water)))
    }

    func drawTownLife(_ c: ColorCanvas) {
        let L = layout
        // The clock's hands: the scene's own hour.
        let cx = Double(L.clockX) + 0.5, cy = Double(L.clockY) + 0.5, cr = Double(L.clockR)
        let ink = RGB(hex: 0x2A2020)
        let ha = (hour.truncatingRemainder(dividingBy: 12)) / 12 * 2 * .pi - .pi / 2
        let ma = (hour - hour.rounded(.down)) * 2 * .pi - .pi / 2
        c.line(from: Vec2(cx, cy), to: Vec2(cx + cos(ma) * cr, cy + sin(ma) * cr), ink.mixed(RGB(hex: 0x806050), 0.4))
        c.line(from: Vec2(cx, cy), to: Vec2(cx + cos(ha) * cr * 0.6, cy + sin(ha) * cr * 0.6), ink)
        // The bell, swinging while it rings.
        let swing = bellRing > 0 ? sin(time * 9) * min(1, bellRing / 1.5) : 0
        let bx = L.bellX + Int((swing * 2.6).rounded()), by = L.bellY + 2
        let bronze = light.lit(RGB(hex: 0xB08A40)), bronzeD = light.shaded(RGB(hex: 0x7A5A28))
        c.fillRect(x: bx - 1, y: by, w: 3, h: 2, bronze)
        c.fillRect(x: bx - 2, y: by + 2, w: 5, h: 2, bronze); c.fillRect(x: bx + 1, y: by, w: 1, h: 4, bronzeD)
        c.plot(bx - Int((swing * 2).rounded()), by + 4, bronzeD)
        c.plot(L.bellX, L.bellY + 1, bronzeD)
    }

    /// Coins on their way into the fountain: a glint on a little arc.
    func drawCoins(_ c: ColorCanvas) {
        for coin in coins {
            let k = clamp((time - coin.t) / 0.6, 0, 1)
            let p = Vec2.lerp(coin.from, coin.to, k)
            let y = p.y - sin(k * .pi) * 22
            let x = Int(p.x), yi = Int(y)
            let spin = Int(time * 18) & 1 == 0
            c.plot(x, yi, RGB(hex: 0xFFE070))
            if spin { c.plot(x + 1, yi, RGB(hex: 0xFFF8D0)); c.plot(x - 1, yi, RGB(hex: 0xD8A030)) } else { c.plot(x, yi - 1, RGB(hex: 0xFFF8D0)); c.plot(x, yi + 1, RGB(hex: 0xD8A030)) }
        }
    }
}
