import Foundation

// Weather and light that moves: clouds, the sudden summer downpour that empties the piazza and leaves the
// cobbles shining, the steam after it, the scirocco's yellow haze; the lamps coming on warm one by one,
// the strings of bulbs over the tables, the laundry stirring on its lines.

struct RomeWeather {
    /// 0 clear, 1 the rain building, 2 raining, 3 clearing, 4 the scirocco.
    var kind = 0
    var left = 200.0
}

extension RomeScene {
    /// The trattoria's bulbs: luminance 0.49 and 0.45.
    static let bulbA = RGB(hex: 0xF06424), bulbB = RGB(hex: 0xD85C34)
    static let clothInks: [UInt32] = [0xF4F0E8, 0xE8D0C0, 0x8AB0D8, 0xF0B8B0, 0xF0E0A0, 0xC84838, 0xA8D0B0]

    func updateWeather(_ dt: Double) {
        weather.left -= dt
        if weather.left <= 0 {
            switch weather.kind {
            case 0:
                let roll = rng.unit()
                if roll < 0.5 { weather.kind = 1; weather.left = 14 }
                else if roll < 0.75 { weather.kind = 4; weather.left = rng.range(110, 190) }
                else { weather.left = rng.range(120, 260) }
            case 1: weather.kind = 2; weather.left = rng.range(50, 95); flash = 0.25
            case 2: weather.kind = 3; weather.left = 22
            default: weather.kind = 0; weather.left = rng.range(170, 420)
            }
        }
        let wantGloom = weather.kind == 1 || weather.kind == 2 ? 1.0 : 0
        gloom += (wantGloom - gloom) * approach(dt, weather.kind == 3 ? 9 : 5)
        if abs(gloom - wantGloom) < 0.01 { gloom = wantGloom }
        let wantRain = weather.kind == 2 ? 1.0 : 0
        raining += (wantRain - raining) * approach(dt, 2.5)
        if raining < 0.01, wantRain == 0 { raining = 0 }
        let wantHaze = weather.kind == 4 ? 1.0 : 0
        haze += (wantHaze - haze) * approach(dt, 14)
        if abs(haze - wantHaze) < 0.01 { haze = wantHaze }
        if raining > 0.3 { rainWet = min(1, rainWet + dt / 6) } else { rainWet = max(0, rainWet - dt / 55) }
        if flash > 0 { flash -= dt }
        if weather.kind == 2, flash <= 0, rng.chance(dt / 28) { flash = 0.22 }
    }

    /// Tests and renders set the weather here: 0 clear, 2 rain (already falling), 4 the scirocco.
    func place(weather kind: Int) {
        weather.kind = kind
        weather.left = 1e9
        gloom = kind == 2 ? 1 : 0
        raining = kind == 2 ? 1 : 0
        rainWet = kind == 2 ? 1 : 0
        haze = kind == 4 ? 1 : 0
        readDay()
        settleWindows()
    }

    func drawClouds(_ c: ColorCanvas) {
        let L = layout
        let n = 4 + Int(gloom * 5)
        let span = Double(L.W + 140)
        for i in 0..<n {
            let h = RomeHash.u32(UInt32(i), L.seed &+ 31)
            let speed = 1.2 + Double(h & 15) * 0.14
            var x = (Double(h >> 4 % 997) / 997 * span + time * speed).truncatingRemainder(dividingBy: span)
            if x < 0 { x += span }
            let w = Int(Double(26 + Int(h >> 14 % 34)) * max(0.6, L.u)), y0 = Int(Double(L.skyBase) * (0.06 + 0.5 * Double(h >> 20 & 31) / 31))
            let x0 = Int(x) - 70
            let rows = 4 + Int(h >> 26 & 1)
            for j in 0..<rows {
                let hj = RomeHash.u32(h, UInt32(j))
                let inset = j == rows - 1 ? 1 : (rows - 1 - j) * w / (rows * 3) + Int(hj % 5)
                let shift = Int(hj >> 8 % 7) - 3
                let ink = j == 0 ? light.cloud : (j >= rows - 2 ? light.cloudShade : light.cloud.mixed(light.cloudShade, 0.35))
                for px in (x0 + inset + shift)..<(x0 + max(inset + shift + 1, w - inset + shift)) where isSky(px, y0 + j * 2) {
                    c.plot(px, y0 + j * 2, ink)
                    if isSky(px, y0 + j * 2 + 1) { c.plot(px, y0 + j * 2 + 1, ink) }
                }
            }
        }
        if flash > 0 {
            let k = Float(flash / 0.25) * 0.5
            for y in 0..<min(L.H, L.groundY) {
                for x in 0..<L.W where skyMask[y * L.W + x] != 0 { c.add(x, y, RGB(200, 210, 255), k) }
            }
        }
    }

    func drawWeather(_ c: ColorCanvas) {
        let L = layout
        // The wet cobbles: the sky's light lying on them in broken streaks, the lamps' in long ones.
        if rainWet > 0.03 {
            let frame = UInt32(truncatingIfNeeded: Int(time * 4))
            let n = Int(Double(L.W * L.groundH) / 110 * rainWet)
            let sheen = light.sky(4).mixed(.white, 0.25)
            for i in 0..<n {
                let h = RomeHash.u32(UInt32(i), frame / 3 &+ 7)
                let x = Int(h % UInt32(L.W)), y = L.groundY + 3 + Int((h >> 12) % UInt32(max(1, L.groundH - 3)))
                let len = 2 + Int(h >> 26 & 3)
                let a = Float(rainWet) * (0.16 + Float(RomeHash.u32(h, frame) & 7) / 40)
                for k in 0..<len { c.blend(x + k, y, sheen, a) }
            }
            if light.lamps > 0.3 {
                for (i, l) in L.lamps.enumerated() where lampOn(i) {
                    for k in 0..<max(6, L.groundH / 4) {
                        let y = l.footY + 2 + k
                        let wob = Int(sin(time * 3 + Double(k)) * 1.5)
                        c.add(l.x + wob, y, RomeInk.lamp, Float(rainWet) * 0.34 * (1 - Float(k) / Float(max(6, L.groundH / 4))))
                        c.add(l.x + wob + 1, y, RomeInk.lamp, Float(rainWet) * 0.2 * (1 - Float(k) / Float(max(6, L.groundH / 4))))
                    }
                }
            }
            // After the rain, in the sun, the stones steam.
            if raining < 0.1, sunSide != 0, rainWet > 0.1 {
                for i in 0..<Int(18 * rainWet * max(0.6, L.u)) {
                    let h = RomeHash.u32(UInt32(i), L.seed &+ 99)
                    let ph = (time * 0.12 + Double(h & 255) / 255).truncatingRemainder(dividingBy: 1)
                    let x = Int(h >> 8 % UInt32(L.W)) + Int(sin(time * 0.6 + Double(h & 31)) * 4)
                    let y = L.groundY + Int(h >> 20 % UInt32(max(1, L.groundH))) - Int(ph * 26)
                    let a = Float(sin(ph * .pi)) * 0.22 * Float(rainWet)
                    c.blend(x, y, .white, a); c.blend(x + 1, y, .white, a); c.blend(x, y - 1, .white, a * 0.7); c.blend(x + 2, y - 1, .white, a * 0.5)
                }
            }
        }
        guard raining > 0.02 else { return }
        // The rain itself: slanting streaks, and where they land a spatter.
        let n = Int(Double(L.W * L.H) / 900 * raining)
        let ink = light.sky(5).mixed(.white, 0.45)
        let fall = Double(L.H) * 2.6
        for i in 0..<n {
            let h = RomeHash.u32(UInt32(i), 1213)
            let sp = 0.8 + Double(h & 63) / 160
            var y = (Double(h >> 6 % 1021) / 1021 * Double(L.H + 20) + time * fall * sp).truncatingRemainder(dividingBy: Double(L.H + 20))
            y -= 10
            let x = Int(h >> 16 % UInt32(L.W + 40)) - Int(y * 0.22)
            let yi = Int(y)
            c.blend(x, yi, ink, 0.5); c.blend(x, yi + 1, ink, 0.4); c.blend(x - 1, yi + 2, ink, 0.3)
        }
        let frame = UInt32(truncatingIfNeeded: Int(time * 10))
        for i in 0..<Int(Double(L.W) / 5 * raining) {
            let h = RomeHash.u32(UInt32(i), frame)
            let x = Int(h % UInt32(L.W)), y = L.groundY + 2 + Int((h >> 12) % UInt32(max(1, L.groundH - 2)))
            c.blend(x, y, .white, 0.4); c.blend(x - 1, y - 1, .white, 0.2); c.blend(x + 1, y - 1, .white, 0.2)
        }
    }

    /// The lamps' light (drawn each frame, so nothing bright is painted into the still town): a lantern,
    /// a dithered halo, a pool on the cobbles; the trattoria's string of bulbs; the shrine's red lamp.
    func drawLamps(_ c: ColorCanvas) {
        let L = layout
        guard light.lamps > 0.25 else { return }
        let u = max(0.6, L.u)
        for (i, l) in L.lamps.enumerated() where lampOn(i) {
            let cx = l.post ? l.x : l.x + 3, cy = l.y
            // It hums: the light breathes a little.
            let breath = 0.9 + 0.1 * Float(sin(time * 1.3 + Double(i) * 1.7))
            c.fillRect(x: cx - 1, y: cy - 1, w: 3, h: 3, RGB(hex: 0xFFE9A8))
            c.plot(cx, cy, RGB(hex: 0xFFFBE8))
            let r = Int(13 * u)
            for dy in -r...r {
                for dx in -r...r {
                    let d = Float(dx * dx + dy * dy).squareRoot()
                    guard d < Float(r), d > 1.5 else { continue }
                    let k = 1 - d / Float(r)
                    let bay = (RomeScene.bayer[((cy + dy) & 3) * 4 + ((cx + dx) & 3)] + 0.5) / 16
                    if k * 1.25 > bay { c.add(cx + dx, cy + dy, RomeInk.lamp, 0.20 * k * breath) }
                }
            }
            // Its pool on the ground.
            let pr = Int(22 * u), py = l.footY + 1
            for dy in -pr / 3...pr / 3 {
                for dx in -pr...pr {
                    let d = (Float(dx * dx) + Float(dy * dy) * 9).squareRoot()
                    guard d < Float(pr) else { continue }
                    let k = 1 - d / Float(pr)
                    let bay = (RomeScene.bayer[((py + dy) & 3) * 4 + ((l.x + dx) & 3)] + 0.5) / 16
                    if k * 1.4 > bay { c.add(l.x + dx, py + dy, RomeInk.lamp, 0.22 * k * breath) }
                }
            }
        }
        // The string of bulbs over the trattoria's door and along to the café.
        if L.trattoria >= 0, light.lamps > 0.6 {
            let b = L.front[L.trattoria]
            let x0 = b.x + 1, x1 = min(L.W - 2, L.cafe >= 0 ? L.front[L.cafe].x + L.front[L.cafe].w : b.x + b.w)
            let y0 = b.firstY + 9
            // It sways in the evening air. The bulbs are a warm orange that glows on the dark wall without
            // counting as bright: by day the same pixels are sunlit plaster and umbrellas (burn-in).
            let spans = Double(max(1, (x1 - x0) / 40))
            var x = x0, k = 0
            while x < x1 {
                let along = Double(x - x0) / Double(max(1, x1 - x0))
                let sway = 1.6 * sin(time * 0.55 + along * 5) + 0.8 * sin(time * 1.3 + Double(k) * 0.4)
                let sag = Int((3 * sin(along * .pi * spans).magnitude * (1 + 0.25 * sin(time * 0.4)) + sway).rounded())
                let on = RomeHash.unit(UInt32(k), UInt32(truncatingIfNeeded: Int(time * 1.2 + Double(k) * 0.37))) > 0.12
                let ink = k % 2 == 0 ? RomeScene.bulbA : RomeScene.bulbB
                if on { c.plot(x, y0 + sag, ink); c.add(x, y0 + sag + 1, ink, 0.18); c.add(x - 1, y0 + sag, ink, 0.14); c.add(x + 1, y0 + sag, ink, 0.14) }
                else { c.plot(x, y0 + sag, RGB(hex: 0x4A3424)) }
                x += 5; k += 1
            }
        }
        if let s = shrine {
            let k = 0.75 + 0.25 * Float(sin(time * 5.1) * sin(time * 1.7))
            c.plot(s.0, s.1, RGB(hex: 0xFF5030).mixed(.black, 1 - k))
            c.add(s.0, s.1 + 1, RGB(hex: 0xFF5030), 0.3 * k); c.add(s.0 - 1, s.1, RGB(hex: 0xFF5030), 0.25 * k); c.add(s.0 + 1, s.1, RGB(hex: 0xFF5030), 0.25 * k)
        }
    }

    /// Laundry on the lines between the houses, stirring in the air.
    func drawLaundry(_ c: ColorCanvas) {
        let rope = light.shaded(RGB(hex: 0x4A4038))
        for ln in layout.lines {
            let n = max(2, (ln.x1 - ln.x0) / 6)
            let taken = raining > 0.3
            for k in 0...(ln.x1 - ln.x0) {
                let t = Double(k) / Double(max(1, ln.x1 - ln.x0))
                let y = Double(ln.y0) + Double(ln.y1 - ln.y0) * t + sin(t * .pi) * 3
                c.plot(ln.x0 + k, Int(y), rope)
            }
            guard !taken, hour > 7.4, hour < 20.8 else { continue }
            for g in 0..<n {
                let t = (Double(g) + 0.5) / Double(n)
                let x = ln.x0 + Int(Double(ln.x1 - ln.x0) * t) - 2
                let y = Int(Double(ln.y0) + Double(ln.y1 - ln.y0) * t + sin(t * .pi) * 3) + 1
                let h = RomeHash.u32(ln.seed, UInt32(g))
                let ink = light.lit(RGB(hex: RomeScene.clothInks[Int(h % 7)]))
                let sway = Int((Noise.wander(time * 0.5 + Double(g) * 0.7, seed: UInt64(ln.seed)) * 1.6).rounded())
                let len = 4 + Int(h >> 4 & 3)
                for j in 0..<len {
                    let dx = sway * j / len
                    c.fillRect(x: x + dx, y: y + j, w: h & 64 == 0 ? 4 : 3, h: 1, j == len - 1 ? ink.mixed(.black, 0.18) : ink)
                }
            }
        }
    }
}
