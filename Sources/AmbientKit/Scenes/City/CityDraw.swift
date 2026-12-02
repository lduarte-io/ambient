import Foundation

// What the city draws every frame over its still backdrop: the sky's moving things behind the skyline,
// the train behind the near row, lit windows, shop interiors and neon, the rooftop, the street's light,
// the walkers and the traffic, the weather, and the pointer's moth.

extension CityScene {
    static let curtains: [UInt32] = [0x8A2A2A, 0x2A5A3A, 0x2A3A6A, 0x8A6A2A]
    static let flowers: [UInt32] = [0xE85A8A, 0xF0C83A, 0xC8302A, 0xF0F0F0]
    static let fruit: [UInt32] = [0xD83A2A, 0xF09A2A, 0x6AAA3A, 0xE8D04A]

    @inline(__always) func L_skyTop(_ x: Int) -> Int16 { layout.skyTop[x] }

    /// Light that stays where it is (a lamp's pool, cone and halo, the roof door's bulb, a sign's spill):
    /// added like light, but it never makes a pixel bright that was not — burn-in's rule for what stands
    /// still.
    @inline(__always) func glow(_ c: ColorCanvas, _ x: Int, _ y: Int, _ col: RGB, _ k: Float) {
        guard x >= 0, y >= 0, x < W, y < H, k > 0 else { return }
        let i = y * W + x
        if RGB(packed: c.pixels[i]).luminance > 0.5 { c.add(x, y, col, k); return }
        c.add(x, y, col, k)
        let p = RGB(packed: c.pixels[i])
        if p.luminance > 0.46 { c.pixels[i] = CityLight.capped(p).packed }
    }

    @inline(__always) func skyVisible(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && x < W && y >= 0 && y < Int(layout.skyTop[x])
    }

    // MARK: The sky

    func drawSky(_ c: ColorCanvas) {
        let L = layout
        // Stars, wheeling slowly west.
        if light.stars > 0.02 {
            let span = Double(W + 60)
            let veil = 1 - Float(weather.cloudiness) * 0.7
            for s in sky.stars {
                var x = (s.x - time * 0.02).truncatingRemainder(dividingBy: span)
                if x < 0 { x += span }
                let xi = Int(x) - 30
                guard skyVisible(xi, s.y) else { continue }
                let tw = 0.62 + 0.38 * sin(Float(time) * s.rate + s.phase)
                let k = s.base * tw * light.stars * veil
                if k > 0.04 { c.add(xi, s.y, s.warm ? RGB(255, 226, 190) : RGB(205, 222, 255), k) }
            }
            if let m = sky.meteor {
                let hx = m.x - m.t * 130, hy = m.y + m.t * 46
                for k in 0..<9 {
                    let px = Int(hx + Double(k) * 2.8), py = Int(hy - Double(k))
                    if skyVisible(px, py) { c.add(px, py, RGB(230, 240, 255), Float(1 - m.t) * (1 - Float(k) / 9)) }
                }
            }
        }
        drawMoon(c)
        drawSun(c)
        drawBow(c)
        drawClouds(c)
        if let p = sky.plane {
            let x = Int(p.x), y = Int(p.y)
            if light.lamps < 0.5 {
                let grey = light.lit(RGB(hex: 0xC8CCD4)), dark = light.lit(RGB(hex: 0x8A9098))
                for dx in 0..<8 where skyVisible(x + dx, y) { c.plot(x + dx, y, grey) }
                let tail = p.dir > 0 ? x : x + 7
                if skyVisible(tail, y - 1) { c.plot(tail, y - 1, dark) }
                if skyVisible(x + 3, y + 1) { c.plot(x + 3, y + 1, dark) }
            }
            let blink = (time * 1.1).truncatingRemainder(dividingBy: 1) < 0.16
            let strobe = (time * 0.8 + 0.5).truncatingRemainder(dividingBy: 1) < 0.07
            if blink, skyVisible(x + 3, y) { c.plot(x + 3, y, RGB(255, 60, 50)) }
            if strobe, skyVisible(x + 6, y) { c.plot(x + 6, y, RGB(255, 255, 255)) }
            if light.lamps >= 0.5, skyVisible(x, y) { c.plot(x, y, RGB(150, 150, 170)) }
        }
        // Lightning: the sky flashes, a bolt for an instant.
        if weather.flash > 0 {
            let k = Float(min(1, weather.flash / 0.22)) * (weather.bolt == 0 ? 0.3 : 0.55)
            for x in 0..<W {
                let top = Int(L.skyTop[x])
                for y in 0..<top { c.add(x, y, RGB(190, 200, 255), k) }
            }
            if weather.flash > 0.12, weather.bolt != 0 {
                var h = weather.bolt
                var x = Double(Int(h % UInt32(W)))
                var y = 0.0
                while y < Double(L.skyTop[clamp(Int(x), 0, W - 1)]) {
                    h = CityHash.u32(h, 7)
                    let nx = x + Double(Int(h % 7)) - 3, ny = y + 3 + Double(h >> 8 & 3)
                    c.line(from: Vec2(x, y), to: Vec2(nx, ny), RGB(245, 245, 255))
                    x = nx; y = ny
                }
            }
        }
    }

    func drawMoon(_ c: ColorCanvas) {
        let m = clock.moonTrack
        guard m > 0, m < 1, light.stars > 0.08 else { return }
        let phase = clock.moonPhase
        let litShare = 0.5 * (1 - cos(2 * .pi * phase))
        guard litShare > 0.03 else { return }
        let sb = Double(layout.skyBottom)
        let cx = Double(W) * (-0.1 + 1.2 * m), cy = sb * 0.46 - sin(.pi * m) * sb * 0.34
        let r = 4.6
        let cph = cos(2 * .pi * phase)
        let bright = RGB(hex: 0xF2EEDA), crater = RGB(hex: 0xC8C2AA)
        let dark = light.sky1.mixed(RGB(hex: 0x4A5070), 0.25)
        let ix = Int(cx), iy = Int(cy)
        let veil = Float(weather.cloudiness) > 0.9 ? Float(0.5) : 1
        for dy in -5...5 {
            for dx in -5...5 {
                let px = ix + dx, py = iy + dy
                let nx = (Double(px) + 0.5 - cx) / r, ny = (Double(py) + 0.5 - cy) / r
                let d2 = nx * nx + ny * ny
                guard d2 <= 1, skyVisible(px, py) else { continue }
                let edge = (1 - ny * ny).squareRoot()
                let isLit = phase < 0.5 ? nx > cph * edge : nx < -cph * edge
                if isLit {
                    let isCrater = (dx == -1 && dy == -1) || (dx == 1 && dy == 1) || (dx == 2 && dy == -2) || (dx == -2 && dy == 2)
                    c.plot(px, py, (isCrater ? crater : bright).mixed(dark, 1 - veil))
                } else {
                    c.plot(px, py, dark)
                }
            }
        }
        // A faint halo when it is round enough.
        if litShare > 0.45 {
            for dy in -8...8 {
                for dx in -8...8 where (dx + dy) & 1 == 0 {
                    let d = (Double(dx * dx + dy * dy)).squareRoot()
                    if d > r + 0.8, d < r + 3.5, skyVisible(ix + dx, iy + dy) {
                        c.add(ix + dx, iy + dy, RGB(150, 160, 200), Float(0.12 * (r + 3.5 - d) / 3) * veil)
                    }
                }
            }
        }
    }

    func drawSun(_ c: ColorCanvas) {
        let t = clock.sunTrack
        guard t > -0.02, t < 1.02 else { return }
        let e = sin(.pi * clamp(t, 0, 1))
        let sb = Double(layout.skyBottom)
        let x = Double(W) * (0.12 + 0.76 * clamp(t, 0, 1))
        let y = sb + 26 - e * (sb + 26) * 2.4
        guard y > -12 else { return }
        let sun = light.sun.mixed(light.cloudBody, Float(weather.gloom) * 0.8)
        let ix = Int(x), iy = Int(y)
        for dy in -11...11 {
            for dx in -11...11 {
                let d = Double(dx * dx + dy * dy).squareRoot()
                let px = ix + dx, py = iy + dy
                guard d < 11, skyVisible(px, py) else { continue }
                if d <= 5.6 {
                    c.plot(px, py, sun)
                } else if (dx + dy) & 1 == 0 || d < 8 {
                    c.add(px, py, light.sun, Float((11 - d) / 11 * 0.22) * Float(1 - weather.gloom))
                }
            }
        }
    }

    func drawClouds(_ c: ColorCanvas) {
        // Heavy weather lowers a deck of cloud over the whole sky.
        let deck = (weather.cloudiness - 0.72) / 0.28
        if deck > 0 {
            // It hangs there for minutes: painted in still colours, never bright.
            let deckBody = CityLight.capped(light.cloudBody.mixed(light.cloudShade, 0.45))
            let deckShade = CityLight.capped(light.cloudShade.mixed(light.sky2, 0.2))
            let depth = deck * 30
            let drift = time * 1.5
            for x in 0..<W {
                // A scalloped hem of puffs, each its own size, drifting.
                let u = Double(x) + drift
                let cell = (u / 16).rounded(.down)
                let r = 5 + Noise.hash(Int(cell), 0, 63) * 5
                let off = u - cell * 16 - 8
                let bump = (max(0, r * r - off * off)).squareRoot()
                let wave = Noise.smooth(u / 41, seed: 61) * 8
                let bottom = Int(depth + bump + wave - 10)
                guard bottom > 0 else { continue }
                let top = Int(L_skyTop(x))
                for y in 0..<min(bottom, top) {
                    c.plot(x, y, y >= bottom - 2 ? deckShade : y >= bottom - 5 && (x + y) & 1 == 0 ? deckShade : deckBody)
                }
            }
        }
        // Each cloud is a picture worked out once (`CityCloud.shape`), laid down where it has drifted to.
        let tones = (light.cloudShade.packed, light.cloudBody.packed, light.cloudTop.packed)
        let px = c.pixels.baseAddress!
        for cl in sky.clouds where cl.on {
            let ox = Int(cl.x.rounded(.down)) + cl.mx, oy = Int(cl.y.rounded(.down)) + cl.my
            guard ox + cl.mw > 0, ox < W else { continue }
            for ly in 0..<cl.mh {
                let y = oy + ly
                guard y >= 0, y < H else { continue }
                let row = ly * cl.mw
                for lx in max(0, -ox)..<min(cl.mw, W - ox) {
                    let v = cl.mask[row + lx]
                    guard v != 0 else { continue }
                    let x = ox + lx
                    guard y < Int(layout.skyTop[x]) else { continue }
                    px[y * W + x] = v == 1 ? tones.0 : v == 2 ? tones.1 : tones.2
                }
            }
        }
    }

    // MARK: Far lights and the train

    func drawFarLights(_ c: ColorCanvas) {
        let L = layout
        guard light.lamps > 0.3 else { return }
        let share = light.windowShare
        let dot = CityLight.capped(RGB(hex: 0xE8C878).mixed(light.farB, 0.4))
        for d in L.farDots {
            let p = 180 + Double(d.seed % 240)
            let slot = UInt32(truncatingIfNeeded: Int((time + Double(d.seed % 300)) / p))
            if CityHash.unit(d.seed, slot) < 0.42 * share { c.plot(Int(d.x), Int(d.y), dot) }
        }
        // Aircraft-warning lights on the spire and the antennas.
        let red = RGB(255, 52, 40)
        if (time / 1.9).truncatingRemainder(dividingBy: 1) < 0.2, skyVisible(L.spire.x, L.spire.top) || L.spire.top >= 0 {
            c.plot(L.spire.x, L.spire.top, red)
            c.add(L.spire.x - 1, L.spire.top, red, 0.3); c.add(L.spire.x + 1, L.spire.top, red, 0.3)
        }
        for a in L.antennas where (time / 1.6 + Double(a.x) * 0.07).truncatingRemainder(dividingBy: 1) < 0.18 {
            c.plot(a.x, a.top, red)
            c.add(a.x - 1, a.top, red, 0.35); c.add(a.x + 1, a.top, red, 0.35); c.add(a.x, a.top - 1, red, 0.3)
        }
    }

    func drawTrain(_ c: ColorCanvas) {
        guard let t = train else { return }
        let night = light.lamps > 0.5
        let body = light.lit(RGB(hex: 0xB4BAC4)), shade = light.lit(RGB(hex: 0x6E747E))
        let stripe = light.lit(t.stripe), glass = light.lit(RGB(hex: 0x2A3440).mixed(light.sky2, 0.3))
        let lit: RGB? = night || weather.gloom > 0.5 ? RGB(hex: 0xFFE4AC) : nil
        for k in 0..<t.cars {
            let x = Int(t.x) + k * (CityTrain.carLength + 2)
            CityTrain.drawCar(into: c, x: x, rail: layout.trackY, body: body, shade: shade, stripe: stripe, glass: glass,
                              lit: lit, clipTop: layout.nearTop, seed: t.seed, index: k)
            if k > 0 {
                for yy in (layout.trackY - 8)..<(layout.trackY - 3) where x - 2 >= 0 && x - 2 < W && yy < Int(layout.nearTop[x - 2]) {
                    c.plot(x - 2, yy, shade); c.plot(x - 1, yy, shade)
                }
            }
        }
        // The headlamp at the front.
        let fx = t.dir > 0 ? Int(t.x) + t.cars * (CityTrain.carLength + 2) - 3 : Int(t.x)
        let fy = layout.trackY - 4
        if fx >= 0, fx < W, fy < Int(layout.nearTop[fx]) { c.plot(fx, fy, RGB(255, 250, 220)) }
    }

    // MARK: Windows, shops, signs

    func drawWindows(_ c: ColorCanvas) {
        let night = light.lamps
        let glass = light.still(RGB(hex: 0x1E2838).mixed(light.sky3, 0.35))
        // By day a lit room shows only faintly through the glass.
        let dayMix: Float = night > 0.6 ? 0 : (1 - night / 0.6) * 0.5
        for i in layout.windows.indices where windowLit(i) {
            let w = layout.windows[i]
            let x = Int(w.x), y = Int(w.y), ww = Int(w.w), hh = Int(w.h)
            if w.office {
                let col = RGB(hex: w.seed & 3 == 0 ? 0xE8F0D2 : 0xCCDCE6).mixed(glass, dayMix)
                c.fillRect(x: x, y: y, w: ww, h: hh, col)
                c.fillRect(x: x, y: y + hh - 2, w: ww, h: 1, col.mixed(.black, 0.4))
                continue
            }
            let warms: (UInt32, UInt32, UInt32, UInt32) = (0xF6C66A, 0xF0B85C, 0xE8A858, 0xF8D48A)
            let pick = w.seed % 4
            let warm = RGB(hex: pick == 0 ? warms.0 : pick == 1 ? warms.1 : pick == 2 ? warms.2 : warms.3).mixed(glass, dayMix)
            let deep = warm.mixed(RGB(hex: 0x6A3A1A), 0.45)
            switch w.kind {
            case 1: // curtains
                c.fillRect(x: x, y: y, w: ww, h: hh, warm)
                let cur = RGB(hex: CityScene.curtains[Int(w.seed >> 4 & 3)]).mixed(glass, dayMix)
                c.fillRect(x: x, y: y, w: 1 + Int(w.seed >> 6 & 1), h: hh, cur)
                c.fillRect(x: x + ww - 1 - Int(w.seed >> 7 & 1), y: y, w: 1 + Int(w.seed >> 7 & 1), h: hh, cur)
                c.fillRect(x: x, y: y, w: ww, h: 1, cur)
            case 2: // blinds
                for yy in 0..<hh { c.fillRect(x: x, y: y + yy, w: ww, h: 1, yy & 1 == 0 ? warm : deep) }
            case 3: // a plant on the sill
                c.fillRect(x: x, y: y, w: ww, h: hh, warm)
                let leaf = RGB(hex: 0x2E6A30).mixed(glass, dayMix), pot = RGB(hex: 0x8A4A2A).mixed(glass, dayMix)
                c.fillRect(x: x + 1, y: y + hh - 2, w: 2, h: 2, pot)
                c.fillRect(x: x, y: y + hh - 4, w: 4, h: 2, leaf)
                c.plot(x + 1, y + hh - 5, leaf); c.plot(x + 3, y + hh - 6, leaf)
            case 4: // the blue of a television
                let flick = CityHash.unit(w.seed, UInt32(truncatingIfNeeded: Int(time * 3)))
                let tv = RGB(hex: 0x2A3C70).mixed(RGB(hex: 0x9AB8FF), 0.25 + flick * 0.5).mixed(glass, dayMix)
                c.fillRect(x: x, y: y, w: ww, h: hh, tv)
                c.fillRect(x: x, y: y + hh - 2, w: ww, h: 2, tv.mixed(.black, 0.45))
            case 5: // someone at home
                c.fillRect(x: x, y: y, w: ww, h: hh, warm)
                let who = RGB(hex: 0x3A2618).mixed(glass, dayMix)
                let shift = Int(CityHash.u32(w.seed, UInt32(truncatingIfNeeded: Int(time / 9))) % UInt32(max(1, ww - 2)))
                c.fillRect(x: x + shift, y: y + 2, w: 2, h: 2, who)
                c.fillRect(x: x + max(0, shift - 1), y: y + 4, w: 4, h: hh - 4, who)
            case 6: // a lamp in the corner
                c.fillRect(x: x, y: y, w: ww, h: hh, deep)
                let lx = w.seed & 1 == 0 ? x : x + ww - 3
                c.fillRect(x: lx, y: y + 2, w: 3, h: 2, RGB(hex: 0xFFE6A8).mixed(glass, dayMix))
                c.fillRect(x: lx + 1, y: y + 4, w: 1, h: hh - 4, deep.mixed(.black, 0.4))
            case 7: // a cat on the sill
                c.fillRect(x: x, y: y, w: ww, h: hh, warm)
                let cat = RGB(hex: 0x24180E).mixed(glass, dayMix)
                let cx = x + ww - 4
                c.fillRect(x: cx, y: y + hh - 3, w: 3, h: 3, cat)
                c.plot(cx, y + hh - 4, cat); c.plot(cx + 2, y + hh - 4, cat)
                if Int(time / 1.3) % 3 != 0 { c.plot(x + ww - 5, y + hh - 1, cat) }
            default:
                c.fillRect(x: x, y: y, w: ww, h: hh, warm)
                c.fillRect(x: x, y: y + hh - 1, w: ww, h: 1, deep)
            }
        }
    }

    func drawFireEscapes(_ c: ColorCanvas) {
        for b in layout.buildings where b.fireEscape { layout.paintFireEscape(c, b, light) }
    }

    func drawShops(_ c: ColorCanvas) {
        let h = clock.hours
        let evening = light.lamps > 0.35
        for sw in layout.shopWindows {
            let shop = CityLayout.shops[sw.shop]
            let late = layout.shopIsLate[sw.shop]
            let open = late ? (h >= 10 || h < 2) : (h >= 7.5 && h < 21.5)
            let r = sw.rect
            let inner = CityRect(x: r.x + 1, y: r.y + 1, w: r.w - 2, h: r.h - 2)
            let interior: RGB
            if evening, open {
                interior = CityLight.capped(RGB(hex: late ? 0xE8B070 : 0xF0CC88))
                c.fillRect(x: inner.x, y: inner.y, w: inner.w, h: inner.h, interior)
            } else {
                interior = light.still(RGB(hex: 0x1C2430).mixed(light.sky2, 0.3))
            }
            drawGoods(c, inner, shop.goods, lit: evening && open, seed: UInt32(truncatingIfNeeded: r.x))
            // The shopkeeper, pottering about while it is open.
            if open {
                let span = Double(max(4, inner.w - 6))
                let kx = inner.x + 2 + Int((Noise.smooth(time * 0.07 + Double(r.x), seed: 5) * span))
                let who = evening ? RGB(hex: 0x3A2818) : light.still(RGB(hex: 0x4A3A30).mixed(interior, 0.5))
                c.fillRect(x: kx, y: inner.y + 3, w: 2, h: 2, who)
                c.fillRect(x: kx - 1, y: inner.y + 5, w: 4, h: inner.h - 9, who)
            }
        }
        for p in layout.barberPoles {
            let shift = Int(time * 5)
            let red = light.lit(RGB(hex: 0xD8302A)), white = light.lit(RGB(hex: 0xF0F0F0)), blue = light.lit(RGB(hex: 0x2A4AB8))
            for yy in 0..<12 {
                for xx in 0..<2 {
                    let k = ((yy + xx + shift) % 6 + 6) % 6
                    c.plot(p.x + xx, p.y + 1 + yy, k < 2 ? red : k < 4 ? white : blue)
                }
            }
            let cap = light.still(RGB(hex: 0x9A9AA0))
            c.fillRect(x: p.x, y: p.y, w: 2, h: 1, cap)
            c.fillRect(x: p.x, y: p.y + 13, w: 2, h: 1, cap)
        }
    }

    func drawGoods(_ c: ColorCanvas, _ r: CityRect, _ goods: Int, lit: Bool, seed: UInt32) {
        @inline(__always) func col(_ hex: UInt32) -> RGB { lit ? CityLight.capped(RGB(hex: hex).mixed(RGB(hex: 0xF0CC88), 0.15)) : light.still(RGB(hex: hex)) }
        let bottom = r.maxY - 1
        let palette: (UInt32, UInt32, UInt32, UInt32, UInt32) = (0xC83A2A, 0x2A6AB8, 0xE8B83A, 0x3A9A5A, 0x8A4AA8)
        @inline(__always) func pick(_ k: UInt32) -> UInt32 {
            switch CityHash.u32(seed, k) % 5 { case 0: return palette.0; case 1: return palette.1; case 2: return palette.2; case 3: return palette.3; default: return palette.4 }
        }
        switch goods {
        case 1: // books on two shelves
            for shelf in 0..<2 {
                let sy = bottom - shelf * 6
                c.fillRect(x: r.x, y: sy, w: r.w, h: 1, col(0x5A3A22))
                var x = r.x + 1
                var k: UInt32 = UInt32(shelf * 50)
                while x < r.maxX - 1 {
                    let h = 3 + Int(CityHash.u32(seed, k + 99) % 3)
                    c.fillRect(x: x, y: sy - h, w: 1, h: h, col(pick(k)))
                    x += 1 + Int(CityHash.u32(seed, k + 7) % 2)
                    k += 1
                }
            }
        case 2: // buckets of flowers
            var x = r.x + 1
            var k: UInt32 = 0
            while x < r.maxX - 3 {
                c.fillRect(x: x, y: bottom - 2, w: 3, h: 3, col(0x6A6A70))
                c.fillRect(x: x + 1, y: bottom - 5, w: 1, h: 3, col(0x2E6A30))
                let f = col(CityScene.flowers[Int(CityHash.u32(seed, k) % 4)])
                c.plot(x, bottom - 6, f); c.plot(x + 2, bottom - 6, f); c.plot(x + 1, bottom - 7, f); c.plot(x + 1, bottom - 5, f)
                x += 4
                k += 1
            }
        case 3: // loaves on a counter
            c.fillRect(x: r.x, y: bottom - 1, w: r.w, h: 2, col(0x6A4A2A))
            var x = r.x + 1
            while x < r.maxX - 3 {
                c.fillRect(x: x, y: bottom - 3, w: 3, h: 2, col(0xC88A40))
                c.plot(x + 1, bottom - 4, col(0xC88A40))
                x += 4
            }
        case 4: // a counter, cups, the machine with its red light
            c.fillRect(x: r.x, y: bottom - 2, w: r.w, h: 3, col(0x5A3A22))
            c.fillRect(x: r.x + 2, y: bottom - 8, w: 4, h: 6, col(0x3A3A40))
            if lit { c.plot(r.x + 4, bottom - 7, RGB(255, 60, 50)) }
            var x = r.x + 8
            while x < r.maxX - 2 { c.fillRect(x: x, y: bottom - 4, w: 2, h: 2, col(0xE8E4DC)); x += 4 }
        case 5: // record sleeves propped up
            var x = r.x + 1
            var k: UInt32 = 0
            while x < r.maxX - 4 {
                c.fillRect(x: x, y: bottom - 4, w: 4, h: 4, col(pick(k)))
                c.plot(x + 1, bottom - 3, col(0x1A1A1A)); c.plot(x + 2, bottom - 2, col(0x1A1A1A))
                x += 5
                k += 1
            }
        case 6: // crates of fruit
            var x = r.x + 1
            var k: UInt32 = 0
            while x < r.maxX - 4 {
                c.fillRect(x: x, y: bottom - 2, w: 4, h: 3, col(0x8A6A3A))
                let f = col(CityScene.fruit[Int(CityHash.u32(seed, k) % 4)])
                c.fillRect(x: x, y: bottom - 4, w: 4, h: 2, f)
                x += 5
                k += 1
            }
        case 7: // tables and chairs, a hanging lamp
            var x = r.x + 2
            while x < r.maxX - 6 {
                c.fillRect(x: x, y: bottom - 4, w: 5, h: 1, col(0x4A3020))
                c.fillRect(x: x + 2, y: bottom - 3, w: 1, h: 4, col(0x4A3020))
                c.fillRect(x: x - 1, y: bottom - 2, w: 1, h: 3, col(0x3A2418))
                c.plot(x + 2, r.y, col(0x2A2A2A))
                c.plot(x + 2, r.y + 1, lit ? CityLight.capped(RGB(hex: 0xFFE8B0)) : col(0x8A8070))
                x += 11
            }
        default: // shelves of tins and boxes
            for shelf in 0..<2 {
                let sy = bottom - shelf * 5
                c.fillRect(x: r.x, y: sy, w: r.w, h: 1, col(0x4A4A50))
                var x = r.x + 1
                var k: UInt32 = UInt32(shelf * 30)
                while x < r.maxX - 2 {
                    c.fillRect(x: x, y: sy - 2, w: 2, h: 2, col(pick(k)))
                    x += 3
                    k += 1
                }
            }
        }
    }

    /// Neon spelling itself out: letters one by one, all on, three blinks, dark. Never on for more than
    /// about half of its cycle.
    func neonState(_ s: CitySign, letters n: Int) -> (count: Int, on: Bool) {
        let p = Double(s.period)
        var t = (time + Double(s.phase)).truncatingRemainder(dividingBy: p)
        let spell = Double(n) * 0.35
        if t < spell { return (Int(t / 0.35) + 1, true) }
        t -= spell
        if t < 1.6 { return (n, true) }
        t -= 1.6
        if t < 1.5 { return (n, Int(t / 0.25) & 1 == 0) }
        return (0, false)
    }

    func drawSigns(_ c: ColorCanvas) {
        let neonOn = light.lamps > 0.5
        for s in layout.signs {
            let n = s.text.unicodeScalars.count
            // One letter in some signs is on the blink.
            let broken = CityHash.unit(UInt32(truncatingIfNeeded: s.x), 3) < 0.35 ? Int(CityHash.u32(UInt32(truncatingIfNeeded: s.x), 4) % UInt32(n)) : -1
            let buzzing = broken >= 0 && CityHash.unit(UInt32(truncatingIfNeeded: s.x), UInt32(truncatingIfNeeded: Int(time * 9))) < 0.3
            switch s.style {
            case .blade:
                let h = n * 9 + 3
                let frame = light.still(RGB(hex: 0x4A4A50)), board = light.still(RGB(hex: 0x1E1A22))
                c.fillRect(x: s.x, y: s.y, w: 9, h: h, frame)
                c.fillRect(x: s.x + 1, y: s.y + 1, w: 7, h: h - 2, board)
                c.fillRect(x: s.x + 9, y: s.y + 3, w: 2, h: 1, frame)
                c.fillRect(x: s.x + 9, y: s.y + h - 4, w: 2, h: 1, frame)
                let tube = s.neon.mixed(RGB(hex: 0x1E1A22), 0.7)
                let unlitTube = neonOn ? tube : light.still(tube)
                CityFont.big.drawVertical(s.text, into: c, x: s.x + 2, y: s.y + 2, unlitTube, pitch: 9)
                guard neonOn else { continue }
                let st = neonState(s, letters: n)
                if st.on {
                    for yy in (s.y + 1)..<(s.y + h - 1) { for xx in (s.x + 1)..<(s.x + 8) { c.blend(xx, yy, s.neon, 0.12) } }
                    CityFont.big.drawVertical(s.text, into: c, x: s.x + 2, y: s.y + 2, s.neon, pitch: 9, only: st.count,
                                              skip: buzzing ? broken : -1)
                }
                // Chasing bulbs round the frame, every third one lit.
                let chase = Int(time * 7)
                for k in 0..<(2 * h) where (k + chase) % 3 == 0 {
                    let (px, py) = k < h ? (s.x, s.y + k) : (s.x + 8, s.y + h - 1 - (k - h))
                    c.plot(px, py, RGB(hex: 0xFFE8A0))
                }
            case .board:
                guard s.isNeon, neonOn else { continue }
                let st = neonState(s, letters: n)
                guard st.on else { continue }
                CityFont.small.draw(s.text, into: c, x: s.x, y: s.y, s.neon, first: st.count, skip: buzzing ? broken : -1)
                let w = CityFont.small.width(of: s.text)
                for yy in (s.y - 2)..<(s.y + 7) { for xx in (s.x - 3)..<(s.x + w + 3) where (xx + yy) & 1 == 0 { glow(c, xx, yy, s.neon, 0.06) } }
            }
        }
    }

    // MARK: The rooftop

    func drawRoof(_ c: ColorCanvas) {
        let L = layout
        // The roof door's lamp, at night.
        let bulb = (x: L.bulkhead.x + 8, y: L.bulkhead.y + 2)
        if light.lamps > 0.4 {
            c.plot(bulb.x, bulb.y, CityLight.capped(RGB(hex: 0xFFE0A0)))
            for dy in -4...6 { for dx in -6...6 where (dx + dy) & 1 == 0 && dx * dx + dy * dy < 30 && !(dx == 0 && dy == 0) {
                glow(c, bulb.x + dx, bulb.y + dy, RGB(255, 210, 140), 0.07 * light.lamps)
            } }
        }
        // Pigeons.
        let body = light.lit(RGB(hex: 0x8C9098)), wing = light.lit(RGB(hex: 0x62666E)), beak = light.lit(RGB(hex: 0xD8A040))
        pal[0] = body; pal[1] = wing; pal[2] = beak
        for b in roof.birds {
            let s: CitySprite
            var dy = 0
            switch b.state {
            case .perched:
                s = CityArt.birdPerched
                if b.peck < 0 { dy = 1 }
            case .flying, .leaving:
                s = Int(b.flap * 8) & 1 == 0 ? CityArt.birdUp : CityArt.birdDown
            }
            s.draw(into: c, x: Int(b.p.x) - 2, y: Int(b.p.y) - s.h + 1 + dy, palette: pal, flip: !b.facingRight)
        }
        // The cat, warmed by the door's lamp at night.
        let cat = roof.cat
        let near = max(0, 1 - abs(cat.x - Double(bulb.x)) / 70)
        let warm = light.lamps * Float(0.25 + 0.45 * near)
        pal[0] = light.lit(RGB(hex: 0xE8913A), warm: warm)
        pal[1] = light.lit(RGB(hex: 0xB0602A), warm: warm)
        pal[2] = light.lit(RGB(hex: 0xF0EDE6), warm: warm)
        pal[3] = light.lamps > 0.5 ? RGB(hex: 0xD8F060) : light.lit(RGB(hex: 0x3E8A2E))
        pal[4] = light.lit(RGB(hex: 0xE08080), warm: warm)
        pal[5] = light.lit(RGB(hex: 0x2A1A10), warm: warm)
        let (s, sx, sy) = cat.sprite(ledge: L.ledgeY)
        s.draw(into: c, x: sx, y: sy, palette: pal, flip: cat.pose != .look && !cat.facingRight)
        if cat.pose == .sleep, Int(time / 1.7) & 1 == 0 { c.plot(sx + 5, sy - 1 + 1, pal[0]) } // breathing
        // Chimney smoke when there is a chill in the air.
        if CityYear.temperature(year.phase) < 7 {
            // Held under "bright": it rises from the same chimney pot all winter.
            let smoke = light.still(RGB(hex: 0xB8B8C0))
            for ch in L.chimneys {
                for k in 0..<7 {
                    let ph = (time * 0.12 + Double(k) / 7).truncatingRemainder(dividingBy: 1)
                    let px = Double(ch.x + 3) + ph * 16 + Noise.wander(time * 0.3 + Double(k), seed: 9) * 2
                    let py = Double(ch.y) - ph * 34
                    let r = 1.2 + ph * 3
                    let a = Float(0.4 * (1 - ph))
                    for dy in -3...3 { for dx in -4...4 where Double(dx * dx + dy * dy) <= r * r {
                        c.blend(Int(px) + dx, Int(py) + dy, smoke, a)
                    } }
                }
            }
        }
    }

    // MARK: The street

    func drawStreetLight(_ c: ColorCanvas) {
        let L = layout
        let k = light.lamps
        guard k > 0.25 else { return }
        let warm = RGB(255, 206, 140)
        // Pools on the pavement.
        for y in (L.groundY + 1)..<L.curbY {
            for x in 0..<W {
                let g = L.lampGlow[x]
                guard g > 0.05 else { continue }
                if g < 0.45, (x + y) & 1 == 1 { continue }
                glow(c, x, y, warm, g * 0.2 * k)
            }
        }
        // A wet road mirrors the lamps.
        if weather.wet > 0.2 {
            for l in L.lamps {
                for y in (L.roadTop + 1)..<L.frontCurbY {
                    let fade = 1 - Float(y - L.roadTop) / Float(L.frontCurbY - L.roadTop)
                    for dx in -1...1 where CityHash.unit(UInt32(truncatingIfNeeded: l + dx), UInt32(truncatingIfNeeded: y + Int(time * 5))) < 0.55 {
                        glow(c, l + dx, y, warm, 0.28 * Float(weather.wet) * fade * k)
                    }
                }
            }
        }
        // Each lamp's cone down to the pavement, dithered.
        for l in L.lamps {
            let top = L.lampHeadY + 3, bottom = L.curbY - 1
            for y in top..<bottom {
                let t = Float(y - top) / Float(bottom - top)
                let half = 3 + Int(t * 10)
                for dx in -half...half {
                    let x = l + 1 + dx
                    if (x + y) & 1 == 1 || (abs(dx) > half - 3 && (x + y) & 3 != 0) { continue }
                    glow(c, x, y, warm, 0.10 * k * (1 - 0.5 * t))
                }
            }
        }
        // Halos, then the heads.
        for l in L.lamps {
            let hx = l + 1, hy = L.lampHeadY + 2
            for dy in -6...7 {
                for dx in -9...9 {
                    let d = Float(dx * dx + dy * dy * 2).squareRoot()
                    guard d < 8, d > 0.5 else { continue }
                    if d > 4.5, (dx + dy) & 1 == 1 { continue }
                    glow(c, hx + dx, hy + dy, warm, (1 - d / 8) * 0.22 * k)
                }
            }
            c.fillRect(x: l - 3, y: hy, w: 8, h: 1, CityLight.capped(RGB(hex: 0xFFE4A8)).mixed(light.still(RGB(hex: 0x8A8670)), 1 - k))
        }
    }

    func drawWalkers(_ c: ColorCanvas) {
        let L = layout
        let frames = (CityArt.strideA, CityArt.passing, CityArt.strideB)
        let shopLight: Float = light.lamps * 0.2
        let frostNow = CityYear.frost(year.phase)
        let breath = light.lit(RGB(hex: 0xE8EEF8), warm: light.lamps * 0.4)
        for line in 0..<2 {
            let base = line == 0 ? L.groundY + 11 : L.groundY + 15
            for w in street.walkers where w.line == line {
                let s: CitySprite
                var head = 0 // the row the head starts on
                if w.paused || w.waiting != nil { s = CityArt.standing } else {
                    switch Int(w.stride / 3.2) & 3 {
                    case 0: s = frames.0; head = 1
                    case 2: s = frames.2; head = 1
                    default: s = frames.1
                    }
                }
                let x = Int(w.x) - 3, top = base - s.h + 1
                let gx = clamp(Int(w.x), 0, W - 1)
                let boost = light.lamps * L.lampGlow[gx] * 0.75 + shopLight
                pal[0] = light.lit(w.hair, warm: boost)
                pal[1] = light.lit(w.skin, warm: boost)
                pal[2] = light.lit(w.shirt, warm: boost)
                pal[3] = light.lit(w.shirt.mixed(.black, 0.3), warm: boost)
                pal[4] = light.lit(w.pants, warm: boost)
                pal[5] = light.lit(w.pants.mixed(.black, 0.3), warm: boost)
                pal[6] = light.lit(w.shoe, warm: boost)
                let flip = w.dir < 0
                if let dog = w.dog {
                    let ds = Int(w.stride / 2.5) & 1 == 0 ? CityArt.dogA : CityArt.dogB
                    let dx = flip ? x - 13 : x + 11
                    let hand = (x: flip ? x + 1 : x + 5, y: top + 7)
                    let collar = (x: flip ? dx + 2 : dx + 6, y: base - 3)
                    c.line(from: Vec2(Double(hand.x), Double(hand.y)), to: Vec2(Double(collar.x), Double(collar.y)),
                           light.lit(RGB(hex: 0x3A2A22), warm: boost))
                    let dpal0 = pal[0], dpal1 = pal[1], dpal2 = pal[2]
                    pal[0] = light.lit(dog, warm: boost); pal[1] = light.lit(dog.mixed(.black, 0.5), warm: boost)
                    pal[2] = light.lit(dog.mixed(.black, 0.2), warm: boost)
                    ds.draw(into: c, x: dx, y: base - ds.h + 1, palette: pal, flip: flip)
                    pal[0] = dpal0; pal[1] = dpal1; pal[2] = dpal2
                }
                s.draw(into: c, x: x, y: top, palette: pal, flip: flip)
                if w.outfit != 0 {
                    let accent = light.lit(w.accent, warm: boost)
                    if w.outfit & 8 != 0 { // a long coat: its hem over the tops of the legs
                        let p4 = pal[4], p5 = pal[5]
                        pal[4] = pal[2]; pal[5] = pal[3]
                        s.draw(into: c, x: x, y: top, palette: pal, flip: flip, rows: 8..<10)
                        pal[4] = p4; pal[5] = p5
                    }
                    if w.outfit & 4 != 0 { // shorts: bare legs below the knee
                        let p4 = pal[4], p5 = pal[5]
                        pal[4] = pal[1]; pal[5] = pal[1].mixed(.black, 0.2)
                        s.draw(into: c, x: x, y: top, palette: pal, flip: flip, rows: 10..<13)
                        pal[4] = p4; pal[5] = p5
                    }
                    let hy = top + head
                    if w.outfit & 2 != 0 { // a knit hat with a bobble
                        c.fillRect(x: x + 2, y: hy, w: 3, h: 1, accent)
                        c.plot(x + 3, hy - 1, accent.mixed(.white, 0.4))
                    }
                    if w.outfit & 32 != 0 { // a cap, its peak forward
                        c.fillRect(x: x + 2, y: hy, w: 3, h: 1, accent)
                        c.plot(flip ? x + 1 : x + 5, hy, accent.mixed(.black, 0.3))
                    }
                    if w.outfit & 1 != 0 { // a scarf, its end down the back
                        c.fillRect(x: x + 2, y: hy + 3, w: 3, h: 1, accent)
                        let bx = flip ? x + 5 : x + 1
                        c.plot(bx, hy + 4, accent); c.plot(bx, hy + 5, accent.mixed(.black, 0.25))
                    }
                    if w.outfit & 16 != 0 { // an ice-cream cone
                        let hx = flip ? x : x + 6
                        c.plot(hx, top + 6, light.lit(RGB(hex: 0xC89A5A), warm: boost))
                        c.plot(hx, top + 5, light.lit(w.accent.mixed(.white, 0.55), warm: boost))
                    }
                }
                // Breath, in the cold: a little cloud ahead of the face, rising and gone.
                if frostNow > 0.3 {
                    let ph = (time * 0.42 + Double(w.seed % 1000) * 0.001).truncatingRemainder(dividingBy: 1)
                    if ph < 0.34 {
                        let k = ph / 0.34
                        let bx = (flip ? x + 1 - Int(1 + k * 3) : x + 5 + Int(1 + k * 3)), by = top + head + 2 - Int(k * 2.5)
                        let a = Float(1 - k) * 0.55
                        c.blend(bx, by, breath, a); c.blend(bx + (flip ? -1 : 1), by, breath, a * 0.7); c.blend(bx, by - 1, breath, a * 0.6)
                    }
                }
                if w.bag {
                    c.fillRect(x: flip ? x + 1 : x + 5, y: top + 7, w: 2, h: 3, light.lit(RGB(hex: 0x7A4A2A), warm: boost))
                }
                if let u = w.umbrella, w.open > 0.15 {
                    let col = light.lit(u, warm: boost), rib = light.lit(u.mixed(.black, 0.35), warm: boost)
                    let cx = x + 3
                    let open = w.open > 0.6
                    let half = open ? 5 : 3
                    let ty = top - (open ? 5 : 6)
                    c.fillRect(x: cx - half + 2, y: ty, w: 2 * half - 3, h: 1, col)
                    c.fillRect(x: cx - half + 1, y: ty + 1, w: 2 * half - 1, h: 1, col)
                    c.fillRect(x: cx - half, y: ty + 2, w: 2 * half + 1, h: 1, col)
                    for k in stride(from: -half, through: half, by: 2) { c.plot(cx + k, ty + 3, rib) }
                    c.fillRect(x: cx, y: ty + 3, w: 1, h: top + 7 - ty - 3, light.lit(RGB(hex: 0x2A2A2A), warm: boost))
                    c.plot(cx, ty - 1, rib)
                }
            }
        }
    }

    func drawVehicles(_ c: ColorCanvas) {
        let L = layout
        let night = light.lamps > 0.5 || weather.gloom > 0.6
        let tyre = light.lit(RGB(hex: 0x18181C)), hub = light.lit(RGB(hex: 0x9A9AA2))
        let trim = light.lit(RGB(hex: 0x46464C)), dark = light.lit(RGB(hex: 0x26262A))
        let head = night ? RGB(hex: 0xFFF4C8) : light.lit(RGB(hex: 0xE0D8B8))
        let tail = night ? RGB(hex: 0xFF3A2A) : light.lit(RGB(hex: 0x9A2A22))
        let glassDay = light.lit(RGB(hex: 0x86B4D4).mixed(light.sky2, 0.3))
        for lane in 0..<2 {
            let base = lane == 0 ? L.farLaneY : L.nearLaneY
            for v in street.vehicles where v.lane == lane {
                let mid = clamp(Int(v.x) + v.length / 2, 0, W - 1)
                let boost = light.lamps * L.lampGlow[mid] * 0.4
                let body = light.lit(v.body, warm: boost), shade = light.lit(v.body.mixed(.black, 0.32), warm: boost)
                let glass = night ? RGB(hex: 0x1A2232) : glassDay
                let flip = lane == 0
                if v.kind == .bike {
                    let h = v.seed
                    CityBike.draw(into: c, x: Int(v.x), base: base, flip: flip, frame: body,
                                  tyre: tyre, skin: light.lit(RGB(hex: CityStreet.skins[Int(h % 6)]), warm: boost),
                                  shirt: light.lit(RGB(hex: CityStreet.shirts[Int(h >> 4 % 11)]), warm: boost),
                                  pants: light.lit(RGB(hex: CityStreet.pants[Int(h >> 8 % 8)]), warm: boost),
                                  hair: light.lit(RGB(hex: CityStreet.hairs[Int(h >> 12 % 7)]), warm: boost),
                                  crank: (v.x / 3).truncatingRemainder(dividingBy: 2 * .pi) * (flip ? -1 : 1))
                    if night { c.plot(flip ? Int(v.x) : Int(v.x) + v.length - 1, base - 7, head) }
                    continue
                }
                if v.kind == .bus {
                    let litWin: RGB? = night ? RGB(hex: 0xF2E4B8) : nil
                    CityBus.draw(into: c, x: Int(v.x), base: base, flip: flip, body: body, shade: shade, glass: glass,
                                 lit: litWin, tyre: tyre, hub: hub, head: head, tail: tail, seed: v.seed)
                } else {
                    let s: CitySprite
                    switch v.kind {
                    case .hatch: s = CityArt.hatch
                    case .van: s = CityArt.van
                    case .pickup, .plough: s = CityArt.pickup
                    default: s = CityArt.sedan
                    }
                    pal[0] = body; pal[1] = shade; pal[2] = glass; pal[3] = tyre; pal[4] = hub
                    pal[5] = head; pal[6] = tail; pal[7] = trim
                    pal[8] = light.lit(v.body.mixed(.white, 0.45), warm: boost); pal[9] = dark
                    let top = base - s.h + 1
                    s.draw(into: c, x: Int(v.x), y: top, palette: pal, flip: flip)
                    if v.kind == .taxi {
                        let tx = Int(v.x) + (flip ? v.length - 18 : 12)
                        c.fillRect(x: tx, y: top - 2, w: 6, h: 2, night ? RGB(hex: 0xFFE070) : light.lit(RGB(hex: 0xE8D060)))
                        c.fillRect(x: tx + 1, y: top - 1, w: 4, h: 1, dark)
                    }
                    if v.kind == .plough {
                        // The blade out front, snow curling off it, an amber beacon turning on the cab.
                        let bx = flip ? Int(v.x) - 3 : Int(v.x) + v.length
                        c.fillRect(x: bx, y: base - 8, w: 3, h: 8, light.lit(RGB(hex: 0x8A9098)))
                        c.fillRect(x: flip ? bx : bx + 2, y: base - 9, w: 1, h: 9, light.lit(RGB(hex: 0xC8CCD4)))
                        if snow.road[lane] > 0.05 {
                            for k in 0..<5 {
                                let h = CityHash.u32(v.seed &+ UInt32(k), UInt32(truncatingIfNeeded: Int(time * 12)))
                                c.plot(bx + (flip ? -1 - Int(h % 4) : 3 + Int(h % 4)), base - 3 - Int(h >> 4 % 7), snowSun)
                            }
                        }
                        let cab = Int(v.x) + (flip ? v.length - 22 : 18)
                        if Int(time * 4) & 1 == 0 { c.fillRect(x: cab, y: top - 2, w: 3, h: 2, RGB(hex: 0xFFB020)) }
                        else { c.fillRect(x: cab, y: top - 2, w: 3, h: 2, light.lit(RGB(hex: 0x8A5A18))) }
                    } else if snow.depth > 0.3, weather.snow > 0.2 || snow.road[lane] > 0.3, v.seed & 3 != 0 {
                        // It has been standing out in it: a cap of snow on the roof.
                        let rx = Int(v.x) + s.w / 3
                        c.fillRect(x: rx, y: top - 1, w: s.w / 3 + 1, h: 1, snowBody)
                    }
                }
                if night { drawBeam(c, v, base: base) }
            }
        }
    }

    func drawBeam(_ c: ColorCanvas, _ v: CityVehicle, base: Int) {
        let warm = RGB(255, 240, 200)
        let fx = v.lane == 0 ? Int(v.x) - 1 : Int(v.x) + v.length
        let dir = v.lane == 0 ? -1 : 1
        let hy = base - (v.kind == .bus ? 8 : 5)
        for d in 1...34 {
            let x = fx + dir * d
            let spread = d / 7
            let amount = Float(34 - d) / 34 * 0.16
            for yy in (hy - spread)...(hy + 1 + spread) {
                if d > 14, (x + yy) & 1 == 1 { continue }
                c.add(x, yy, warm, amount)
            }
        }
    }

    // MARK: Weather and the moth

    func drawWeather(_ c: ColorCanvas) {
        let night = light.lamps > 0.5
        if weather.rain > 0.02 {
            let streak = night ? RGB(hex: 0x8A9AB8) : RGB(hex: 0xB8C6DA)
            for d in sky.drops where d.y >= 0 {
                let x = d.x, y = d.y
                for k in 0..<5 {
                    c.blend(Int(x + Double(k) * 0.18), Int(y) - k, streak, 0.55 - Float(k) * 0.08)
                }
            }
            for s in sky.splashes where s.t < 1 {
                let col = night ? RGB(hex: 0x9AAAC8) : RGB(hex: 0xC8D4E4)
                let spread = s.t < 0.5 ? 1 : 2
                c.blend(s.x - spread, s.y - 1, col, 0.6)
                c.blend(s.x + spread, s.y - 1, col, 0.6)
                if s.t < 0.5 { c.blend(s.x, s.y - 2, col, 0.5) }
            }
        }
        if weather.snow > 0.02 {
            let flake = night ? RGB(hex: 0xC8D0E4) : RGB(hex: 0xF4F6FF)
            let far = flake.mixed(light.sky3, 0.45)
            for f in sky.flakes where f.y >= 0 {
                let x = Int(f.x), y = Int(f.y)
                switch f.big {
                case 0: c.plot(x, y, Int(f.phase * 10) % 3 == 0 ? flake : far)
                case 1: c.plot(x, y, flake); c.plot(x + 1, y, flake)
                default: c.plot(x, y, flake); c.plot(x - 1, y, flake); c.plot(x + 1, y, flake); c.plot(x, y - 1, flake); c.plot(x, y + 1, flake)
                }
            }
        }
    }

    static let bowBands: [UInt32] = [0xE8504A, 0xF09A3A, 0xF0DC50, 0x58C870, 0x4A9CE8, 0x8A6AD8]

    /// A rainbow behind the skyline, after a shower with the sun out.
    func drawBow(_ c: ColorCanvas) {
        let k = Float(weather.bow)
        guard k > 0.02 else { return }
        let cx = Double(W) * 0.56, cy = Double(layout.skyBottom) + 46, R = Double(W) * 0.41
        for x in 0..<W {
            let dx = Double(x) - cx
            for band in 0..<6 {
                let ro = R - Double(band) * 2.4, ri = ro - 2.4
                let ho = ro * ro - dx * dx
                guard ho > 0 else { continue }
                let hi = ri * ri - dx * dx
                let y0 = Int(cy - ho.squareRoot()), y1 = hi > 0 ? Int(cy - hi.squareRoot()) : Int(cy)
                let col = RGB(hex: CityScene.bowBands[band])
                for y in y0..<max(y0 + 1, y1) where skyVisible(x, y) { c.blend(x, y, col, 0.4 * k) }
            }
        }
    }

    static let bayer4: [UInt8] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

    /// Fog on an autumn morning: long wisps drifting down the street, thickest near the ground.
    func drawFog(_ c: ColorCanvas) {
        let f = Float(weather.fog)
        guard f > 0.03 else { return }
        let col = light.lit(RGB(hex: 0xC4C8D0))
        let top = layout.skyBottom - 14, span = layout.frontCurbY - top
        for k in 0..<34 {
            let h = CityHash.u32(UInt32(k), 5)
            let low = Double(h % 1000) / 1000
            let y = top + Int((1 - low * low) * Double(span))
            let len = 70 + Int(h >> 10 % 120)
            let speed = 2.5 + Double(h >> 18 % 40) / 10
            let period = Double(W + len)
            var x = (Double(h >> 4 % 4096) + time * speed * weather.windSide).truncatingRemainder(dividingBy: period)
            if x < 0 { x += period }
            let x0 = Int(x) - len
            let thick = 3 + Int(h >> 26 % 5)
            for r in 0..<thick {
                // Soft all round: thinning towards its ends and its top and bottom rows, by dither.
                let mid = 1 - abs(Double(r) - Double(thick - 1) / 2) / (Double(thick) / 2)
                // A wisp half off either side of the street draws only its part on the canvas (and one
                // wholly off it, nothing — the range would turn inside out).
                let lo = max(0, x0), hi = min(W, x0 + len)
                guard lo < hi else { continue }
                for xx in lo..<hi {
                    let along = Double(xx - x0) / Double(len)
                    let body = min(1, 4 * along * (1 - along)) * (0.35 + 0.65 * mid)
                    // An ordered dither (it reads as a soft edge; noise would read as grain), tied to the
                    // wisp so its texture drifts with it.
                    guard body * 16 > Double(CityScene.bayer4[((y + r) & 3) << 2 | ((xx - x0) & 3)]) + 0.5 else { continue }
                    c.blend(xx, y + r, col, 0.26 * f)
                }
            }
        }
    }

    /// Lightning lights the whole street for an instant, and every dark window throws it back.
    func drawFlash(_ c: ColorCanvas) {
        guard weather.flash > 0, weather.bolt != 0 else { return }
        let k = Float(min(1, weather.flash / 0.2))
        let wash = RGB(150, 165, 225)
        for x in 0..<W {
            for y in Int(layout.skyTop[x])..<H { c.add(x, y, wash, 0.3 * k) }
        }
        let pane = RGB(212, 224, 255)
        for i in layout.windows.indices where !windowLit(i) {
            let w = layout.windows[i]
            for yy in 0..<Int(w.h) { for xx in 0..<Int(w.w) { c.blend(Int(w.x) + xx, Int(w.y) + yy, pane, 0.75 * k) } }
        }
    }

    /// The pointer's stand-in: a cabbage-white butterfly by day, a pale moth with a little glow by night,
    /// wings open and closed in turn. Body (B), wing (W), wing tip (T).
    static let wingsOpen = CitySprite(["TW...WT", "WWWBWWW", ".WWBWW.", ".W.B.W."], key: "BWT")
    static let wingsShut = CitySprite(["..T.T..", "..WBW..", "...B...", "...B..."], key: "BWT")

    func drawMoth(_ c: ColorCanvas) {
        guard let m = moth else { return }
        let x = Int(m.x) - 3, y = Int(m.y) - 2
        let open = Int(time * 9) & 1 == 0
        let night = light.lamps > 0.5
        if night {
            for dy in -4...4 { for dx in -5...5 where (dx + dy) & 1 == 0 && dx * dx + dy * dy <= 20 {
                c.add(Int(m.x) + dx, Int(m.y) + dy, RGB(255, 236, 180), 0.07)
            } }
        }
        pal[0] = night ? RGB(hex: 0x5A4A34) : RGB(hex: 0x2E2E2E)
        pal[1] = night ? RGB(hex: 0xE2D6B2) : RGB(hex: 0xF8F6EC)
        pal[2] = night ? RGB(hex: 0xA89A78) : RGB(hex: 0x3A3A3A)
        (open ? CityScene.wingsOpen : CityScene.wingsShut).draw(into: c, x: x, y: y, palette: pal)
    }
}
