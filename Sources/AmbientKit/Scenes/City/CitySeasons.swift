import Foundation

// What each season sets out on the street, drawn every frame over the still city: the puddles a shower
// leaves (they mirror the sky by day and the neon by night, and ring under the rain); winter's strings of
// lights from lamp to lamp, the lit tree on the pavement, the lights in the windows.

extension CityYear {
    /// The weeks the lights are up: from the first snows to the end of deep winter.
    static func festive(_ p: Double) -> Double { bump(late(p), 0.765, 0.795, 0.95, 0.985) }
}

extension CityScene {
    static let bulbs: [UInt32] = [0xFF4A3A, 0xFFC83A, 0x4AE06A, 0x4AA8FF, 0xFF6AC8]

    /// Whether a festive bulb is lit this instant: about two in five of them, changing unevenly (never a
    /// beat a sampler could fall in step with, and never on so often that one bulb burns in).
    @inline(__always) func bulbOn(_ k: UInt32, share: Float = 0.42) -> Bool {
        let slot = UInt32(truncatingIfNeeded: Int((time + Double(k % 7) * 0.13) / 0.83))
        return CityHash.unit(k &* 2_654_435 &+ 11, slot) < share
    }

    // MARK: Puddles

    func drawPuddles(_ c: ColorCanvas) {
        let wet = weather.wet
        guard wet > 0.22, snow.depth < 0.3 else { return }
        let night = light.lamps > 0.5
        let fill = min(1, (wet - 0.22) / 0.5)
        let water = light.still(RGB(hex: 0x2A3442).mixed(light.sky3, night ? 0.25 : 0.6))
        let rim = light.still(RGB(hex: 0x24282E))
        let glintCol = light.lit(RGB(hex: 0xC8DCF4))
        for (n, p) in layout.puddles.enumerated() {
            let w = max(3, Int(Double(p.w) * (0.45 + 0.55 * fill)))
            let x0 = p.x + (p.w - w) / 2
            var neon: RGB?
            if night, p.sign >= 0 {
                let s = layout.signs[p.sign]
                if neonState(s, letters: s.text.unicodeScalars.count).on { neon = s.neon }
            }
            for r in 0..<p.h {
                // An oval: the first and last rows drawn in at the ends.
                let inset = (r == 0 || r == p.h - 1) ? max(1, w / 6) : 0
                for x in (x0 + inset)..<(x0 + w - inset) {
                    var col = water
                    if let neon, (x + r + Int(time * 3.3)) % 3 != 0 { col = CityLight.capped(water.mixed(neon, 0.5)) }
                    if x >= 0, x < W, night { col = col.mixed(RGB(255, 206, 140), layout.lampGlow[x] * 0.22) }
                    c.plot(x, p.y + r, col)
                }
                c.plot(x0 + inset - 1, p.y + r, rim)
            }
            // Rings where the rain lands; a glint of sky when it has stopped.
            if weather.rain > 0.1 {
                for k in 0..<2 {
                    let ph = (time * 1.4 + Double(n) * 0.37 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                    let cell = UInt32(truncatingIfNeeded: Int(time * 1.4 + Double(n) * 0.37 + Double(k) * 0.5))
                    let cx = x0 + 2 + Int(CityHash.u32(UInt32(n * 7 + k), cell) % UInt32(max(1, w - 4)))
                    let rr = 1 + Int(ph * 3)
                    let cy = p.y + p.h / 2
                    let a = Float(1 - ph) * 0.7
                    if cx - rr > x0, cx + rr < x0 + w { c.blend(cx - rr, cy, glintCol, a); c.blend(cx + rr, cy, glintCol, a) }
                    if rr < 3, p.h > 2 { c.blend(cx, cy - 1, glintCol, a * 0.7) }
                }
            } else if !night {
                let gx = x0 + 2 + Int((sin(time * 0.6 + Double(n)) * 0.5 + 0.5) * Double(max(1, w - 5)))
                c.blend(gx, p.y + p.h / 2, glintCol, 0.5); c.blend(gx + 1, p.y + p.h / 2, glintCol, 0.35)
            }
        }
    }

    // MARK: Winter's lights

    func drawFestive(_ c: ColorCanvas) {
        let f = CityYear.festive(year.phase)
        guard f > 0.02 else { return }
        let L = layout
        let night = light.lamps > 0.45
        let wire = light.still(RGB(hex: 0x1E2226))
        let gate = UInt32(f * 255)
        // Strings from lamp to lamp, sagging; they go up bulb by bulb and come down the same way.
        if L.lamps.count >= 2 {
            for i in 0..<(L.lamps.count - 1) {
                let a = L.lamps[i] + 1, b = L.lamps[i + 1] + 1
                let span = Double(b - a)
                guard span > 8 else { continue }
                for x in a...b {
                    let t = Double(x - a) / span
                    let y = L.lampHeadY + 1 + Int((4 * t * (1 - t) * 10).rounded())
                    guard x >= 0, x < W else { continue }
                    if (x - a) % 6 == 3 {
                        let k = UInt32(truncatingIfNeeded: x &* 31 &+ i)
                        guard CityHash.u32(k, 3) & 255 <= gate else { continue }
                        let col = RGB(hex: CityScene.bulbs[(x - a) / 6 % 5])
                        if night, bulbOn(k) {
                            c.plot(x, y + 1, col)
                            c.add(x - 1, y + 1, col, 0.25); c.add(x + 1, y + 1, col, 0.25); c.add(x, y + 2, col, 0.25)
                        } else {
                            c.plot(x, y + 1, CityLight.capped(light.lit(col).mixed(.black, night ? 0.55 : 0.2)))
                        }
                    }
                    if f > 0.3 { c.plot(x, y, wire) }
                }
            }
        }
        // The lit tree: a fir on the pavement in tiers, snow on its boughs, bulbs and a star.
        if f > 0.25 {
            let tx = L.festiveX, base = L.groundY + 12
            let fir = light.still(RGB(hex: 0x1E5A34)), firDark = light.still(RGB(hex: 0x123C24))
            c.fillRect(x: tx, y: base - 2, w: 2, h: 3, light.still(RGB(hex: 0x4A3222)))
            c.fillRect(x: tx - 3, y: base + 1, w: 8, h: 2, light.still(RGB(hex: 0x7A2A26)))
            c.fillRect(x: tx - 3, y: base + 1, w: 8, h: 1, light.still(RGB(hex: 0xA83A30)))
            var y = base - 3
            var n: UInt32 = 0
            for tier in 0..<4 {
                let rows = 8 - tier
                let wide = 11 - tier * 3
                for r in 0..<rows {
                    let half = max(0, wide * (rows - r) / rows)
                    let yy = y - r
                    for dx in -half...(half + 1) {
                        let px = tx + dx
                        c.plot(px, yy, (dx + r) & 3 == 0 || dx == half + 1 ? firDark : fir)
                        if snow.depth > 0.25, r == rows - 1 || (r == 0 && abs(dx) == half) , (dx + tier) & 1 == 0 { c.plot(px, yy - 1, snowAt(clamp(px, 0, W - 1), yy - 1)) }
                        if (dx &+ r &* 3 &+ tier) % 4 == 1, abs(dx) < half {
                            n &+= 1
                            let k = UInt32(tier * 256 + r * 32 + dx + 16)
                            let col = RGB(hex: CityScene.bulbs[Int(k) % 5])
                            if night, bulbOn(k &+ 900) { c.plot(px, yy, col) }
                            else if !night, k % 3 == 0 { c.plot(px, yy, CityLight.capped(light.lit(col))) }
                        }
                    }
                }
                y -= rows - 2
            }
            // The star.
            let sy = y - 3
            let star = night && bulbOn(4242) ? RGB(hex: 0xFFE890) : CityLight.capped(light.lit(RGB(hex: 0xE8C040)))
            c.plot(tx, sy, star); c.plot(tx + 1, sy, star); c.plot(tx, sy - 1, star); c.plot(tx + 1, sy - 1, star)
            if night, bulbOn(4243) { c.add(tx - 1, sy, star, 0.5); c.add(tx + 2, sy, star, 0.5); c.add(tx, sy - 2, star, 0.5); c.add(tx + 1, sy + 1, star, 0.4) }
            if night {
                for dy in -30...2 { for dx in -12...13 where (dx + dy) & 1 == 0 {
                    glow(c, tx + dx, base + dy, RGB(255, 190, 120), 0.05)
                } }
            }
        }
        // Lights round some of the windows.
        if night, f > 0.4 {
            for (i, w) in L.windows.enumerated() where !w.office && w.seed % 6 == 0 {
                let x = Int(w.x), y = Int(w.y)
                for k in 0..<Int(w.w) where k & 1 == 0 {
                    let id = UInt32(i * 8 + k)
                    if bulbOn(id, share: 0.34) { c.plot(x + k, y - 1, RGB(hex: CityScene.bulbs[Int(id) % 5])) }
                }
            }
        }
    }
}

// MARK: - Summer on the street: the open hydrant and its kids, the ice-cream cart, washing on a roof,
// the air wavering over the asphalt.

extension CityScene {
    static let kidDown = CitySprite([
        ".HH..",
        ".SS..",
        "CCCC.",
        "SCCS.",
        ".CC..",
        ".PP..",
        ".P.P.",
        ".S.S.",
    ], key: "HSCP")
    static let kidUp = CitySprite([
        ".HH..",
        "SSSS.",
        "SCCS.",
        ".CC..",
        ".CC..",
        ".PP..",
        "P..P.",
        "S..S.",
    ], key: "HSCP")

    func updateSeasonProps(_ dt: Double) {
        let yp = year.phase
        let day = light.lamps < 0.25
        // The hydrant is opened on a hot afternoon, for a while.
        let hot = CityYear.heat(yp) > 0.45 && day && weather.rain < 0.1 && clock.hours > 9.5
        // One opened by hand stays open on any warm, dry day.
        let warm = CityYear.heat(yp) > 0.12 && day && weather.rain < 0.1
        if sprayLeft > 0 {
            sprayLeft -= dt
            if !(sprayByHand ? warm : hot) { sprayLeft = min(sprayLeft, 1) }
            if sprayLeft <= 0 { sprayByHand = false }
        } else if hot {
            nextSpray -= dt
            if nextSpray <= 0 { sprayLeft = rng.range(45, 80); nextSpray = rng.range(25, 55) }
        }
        spray += ((sprayLeft > 0 ? 1 : 0) - spray) * approach(dt, 0.9)
        // The cart is out on warm days; the washing on dry ones from spring to the leaves' turning.
        let cartOut = CityYear.heat(yp) > 0.15 && clock.hours > 9.5 && clock.hours < 21 && weather.rain < 0.2
        cart += ((cartOut ? 1 : 0) - cart) * approach(dt, 2.5)
        let dry = yp > 0.09 && yp < 0.66 && day && weather.wet < 0.25 && weather.gloom < 0.5
        washing += ((dry ? 1 : 0) - washing) * approach(dt, 5)
    }

    /// A gate that lets a still thing arrive and leave pixel by pixel (0 none … 1 all of it).
    @inline(__always) func here(_ x: Int, _ y: Int, _ amount: Double) -> Bool {
        amount >= 0.995 || Double(CityHash.unit(UInt32(truncatingIfNeeded: x &* 7 &+ 3), UInt32(truncatingIfNeeded: y &* 13 &+ 1))) < amount
    }

    func drawSummer(_ c: ColorCanvas) {
        let L = layout
        let G = L.groundY
        // Washing on a roof: a line between two poles, shirts and sheets lifting in the wind.
        if washing > 0.03, let line = L.washLine {
            let pole = light.still(RGB(hex: 0x4A4640)), cord = light.still(RGB(hex: 0x8A8478))
            c.fillRect(x: line.x0, y: line.y, w: 1, h: line.roof - line.y, pole)
            c.fillRect(x: line.x1, y: line.y, w: 1, h: line.roof - line.y, pole)
            let span = Double(line.x1 - line.x0)
            for x in line.x0...line.x1 {
                let t = Double(x - line.x0) / span
                c.plot(x, line.y + 1 + Int((4 * t * (1 - t) * 2).rounded()), cord)
            }
            var x = line.x0 + 3
            var k: UInt32 = 0
            let cloths: [UInt32] = [0xE8E8E0, 0xC8463A, 0x3A78C8, 0xE8C04A, 0xE8E8E0, 0x4A9A6A, 0xD87AA8]
            while x < line.x1 - 5 {
                let h = CityHash.u32(UInt32(truncatingIfNeeded: line.x0), k)
                let w = 3 + Int(h % 4), tall = 4 + Int(h >> 4 % 5)
                if Double(k) / 8 < washing {
                    let t = Double(x - line.x0) / span
                    let top = line.y + 2 + Int((4 * t * (1 - t) * 2).rounded())
                    let col = light.still(RGB(hex: cloths[Int(h >> 8) % cloths.count]))
                    let shade = col.mixed(.black, 0.25)
                    for r in 0..<tall {
                        // The hem swings further than the pegs.
                        let swing = Int((sin(time * 2.6 + Double(k) * 1.7) * (0.4 + 2.2 * weather.gust) * Double(r) / Double(tall)).rounded())
                        for dx in 0..<w { c.plot(x + dx + swing, top + r, dx == w - 1 || (h & 64 != 0 && r & 1 == 1) ? shade : col) }
                    }
                }
                x += w + 2 + Int(h >> 12 % 3)
                k += 1
            }
        }
        // The ice-cream cart: a striped umbrella over a white box on wheels, its seller beside it.
        if cart > 0.03 {
            let x0 = L.festiveX - 8, base = G + 13
            let white = light.still(RGB(hex: 0xE8E4DC)), red = light.still(RGB(hex: 0xD8483A)), steel = light.still(RGB(hex: 0x5A5E66))
            let pink = light.still(RGB(hex: 0xF08AB0)), tyre = light.still(RGB(hex: 0x1E1E22))
            @inline(__always) func p(_ x: Int, _ y: Int, _ col: RGB) { if here(x, y, cart) { c.plot(x, y, col) } }
            for r in 0..<3 { for dx in (2 - r)..<(15 + r) { p(x0 + dx, base - 21 + r, ((dx + 30) / 3) & 1 == 0 ? red : white) } }
            for r in 0..<8 { p(x0 + 8, base - 18 + r, steel) }
            for r in 0..<8 { for dx in 0..<16 { p(x0 + dx, base - 10 + r, r == 0 || dx == 0 || dx == 15 ? steel : white) } }
            for r in 0..<3 { for dx in 0..<3 { p(x0 + 3 + dx, base - 8 + r, pink) } }
            p(x0 + 4, base - 5, light.still(RGB(hex: 0xC89A5A))); p(x0 + 4, base - 4, light.still(RGB(hex: 0xC89A5A)))
            for dx in 0..<5 { p(x0 + 8 + dx, base - 7, red) }
            for wx in [x0 + 2, x0 + 11] { for r in 0..<3 { for dx in 0..<3 where !(r != 1 && dx != 1) || r == 1 { p(wx + dx, base - 2 + r, tyre) } } }
            p(x0 + 16, base - 9, steel); p(x0 + 17, base - 9, steel)
            // The seller, in a white jacket and a paper hat (held under "bright": he stands about a lot),
            // turning to look up and down the street, stepping round to serve.
            if cart > 0.6 {
                pal[0] = light.still(RGB(hex: 0xE8E8E8)); pal[1] = light.still(RGB(hex: 0xC68642)); pal[2] = light.still(RGB(hex: 0xE4E0D8))
                pal[3] = light.still(RGB(hex: 0xB8B4AC)); pal[4] = light.lit(RGB(hex: 0x34495E)); pal[5] = light.lit(RGB(hex: 0x26384A))
                pal[6] = light.lit(RGB(hex: 0x1A1A1A))
                let step = Int((4 + 4 * Noise.wander(time * 0.23, seed: 61)).rounded())
                CityArt.standing.draw(into: c, x: x0 + 15 + step, y: base - 13, palette: pal, flip: Int(time / 5.3) & 1 == 0)
            }
        }
        // The open hydrant: an arc of water across the pavement, the kids jumping in it.
        if spray > 0.03 {
            let hx = L.hydrantX + 4, hy = G + 8
            // The jet surges and sags (the pressure is never steady), so its arc never holds one place.
            let surge = 1 + 0.16 * Noise.wander(time * 0.9, seed: 57)
            let reach = 32 * spray * surge
            // The pavement it soaks: dark and glossy, ragged at the edge, spreading as the jet grows.
            let wetCol = light.still(RGB(hex: 0x46484E)), sheen = light.still(RGB(hex: 0x6E7480))
            for y in (G + 10)..<L.curbY {
                let row = (y - G - 1) * W
                for x in (hx - 3)..<min(W, hx + Int(reach) + 9) where x >= 0 {
                    let edge = min(x - (hx - 3), hx + Int(reach) + 9 - x)
                    let n = Int(L.paveGrain[row + (x >> 1)])
                    guard n < min(250, edge * 40) else { continue }
                    c.plot(x, y, n & 15 == 3 && Int(time * 2 + Double(x) * 0.3) & 3 == 0 ? sheen : wetCol)
                }
            }
            // The body of the jet in a held-down blue; the bright drops are the few racing along it.
            let water = light.lit(RGB(hex: 0xD8ECFF))
            let body = CityLight.capped(light.lit(RGB(hex: 0x9CC4EC))), deep = CityLight.capped(light.lit(RGB(hex: 0x6A98CC)))
            let lift = 11 * spray * (0.9 + 0.1 * surge)
            for k in 0..<30 {
                let t = (time * 1.25 + Double(k) / 30).truncatingRemainder(dividingBy: 1)
                let cell = UInt32(truncatingIfNeeded: Int(time * 1.25 + Double(k) / 30))
                let j = Double(CityHash.u32(UInt32(k), cell) % 5) - 2
                let x = Double(hx) + t * reach + j * t
                let y = Double(hy) - sin(.pi * t) * lift + t * 6 + j * 0.6 * t
                c.plot(Int(x), Int(y), k % 6 == 0 ? water : k % 3 == 0 ? deep : body)
                if k % 4 == 0 { c.plot(Int(x) + 1, Int(y), body) }
            }
            // Where it lands: spatter, and a scrap of rainbow in the mist when the sun is on it.
            let lx = hx + Int(reach), ly = G + 14
            for k in 0..<6 {
                let h = CityHash.u32(UInt32(k), UInt32(truncatingIfNeeded: Int(time * 9)))
                c.plot(lx - 3 + Int(h % 8), ly - Int(h >> 4 % 4), water)
            }
            if weather.gloom < 0.3, spray > 0.7 {
                for k in 0..<5 { c.blend(hx + Int(reach * 0.5) - 2 + k, hy - 13 + (k == 0 || k == 4 ? 1 : 0), RGB(hex: CityScene.bowBands[k]), 0.55) }
            }
            // The kids.
            for i in 0..<3 {
                let h = CityHash.u32(UInt32(i), UInt32(truncatingIfNeeded: L.hydrantX))
                let home = Double(hx) + reach * (0.45 + 0.22 * Double(i)) + (1 - spray) * 60
                let x = home + sin(time * 0.9 + Double(i) * 2.1) * 4
                let hop = max(0, sin(time * 5.2 + Double(i) * 1.7)) * 2.4
                pal[0] = light.lit(RGB(hex: CityStreet.hairs[Int(h % 7)]))
                pal[1] = light.lit(RGB(hex: CityStreet.skins[Int(h >> 4 % 6)]))
                pal[2] = light.lit(RGB(hex: CityStreet.shirts[Int(h >> 8 % 11)]))
                pal[3] = light.lit(RGB(hex: CityStreet.pants[Int(h >> 12 % 8)]))
                (hop > 1.2 ? CityScene.kidUp : CityScene.kidDown).draw(into: c, x: Int(x), y: G + 14 - 7 - Int(hop), palette: pal,
                                                                       flip: sin(time * 0.9 + Double(i) * 2.1) < 0)
            }
        }
    }

    /// Summer's heat over the asphalt: the rows just above the road waver at midday.
    func drawShimmer(_ c: ColorCanvas) {
        let amount = CityYear.heat(year.phase) * (light.lamps < 0.15 ? 1 : 0) * (1 - weather.gloom * 2) * (weather.wet < 0.3 ? 1 : 0)
        guard amount > 0.3 else { return }
        let L = layout
        // These rows are written straight into the canvas, so the band is kept inside the picture: on one
        // shorter than the street (the web page's shortest shows, 64 … 67 rows) it ran a row or two past the
        // bottom, and wrote over whatever lay after the canvas in memory (VX-1100). On any picture the Mac
        // shows it is the same band as ever.
        let y0 = L.groundY + 9, y1 = max(y0, min(H, L.roadTop + 9))
        for y in y0..<y1 {
            let s = sin(Double(y) * 1.9 + time * 8.5) + sin(Double(y) * 0.7 - time * 5.1)
            let off = Int((s * 0.55 * amount).rounded())
            guard off != 0 else { continue }
            let row = c.pixels.baseAddress! + y * W
            for x in 0..<W { rowBuffer[x] = row[x] }
            for x in 0..<W { row[x] = rowBuffer[clamp(x - off, 0, W - 1)] }
        }
    }

    // MARK: Autumn: pumpkins by the doors, steam off the street; spring: window boxes, a nest going up.

    func drawAutumnAndSpring(_ c: ColorCanvas) {
        let L = layout
        let G = L.groundY
        let yp = year.phase
        let night = light.lamps > 0.5
        // Pumpkins on the stoops.
        let pk = CityYear.bump(yp, 0.515, 0.545, 0.72, 0.745)
        if pk > 0.02 {
            let rind = light.still(RGB(hex: 0xE07A1E)), rib = light.still(RGB(hex: 0xA8501A)), stem = light.still(RGB(hex: 0x4A6A2A))
            for (n, b) in L.buildings.enumerated() where b.role != .tower && n % 2 == 0 {
                let door = b.x + b.w - 14
                for (k, dx) in [-6, 9, -11].enumerated() where k < 2 + n % 2 {
                    let x = door + dx, y = G + 1 + (k & 1)
                    guard x > 1, x < W - 5, Double(CityHash.unit(UInt32(n * 4 + k), 9)) < pk * 1.4 else { continue }
                    let big = (n + k) % 3 != 0
                    c.fillRect(x: x, y: y, w: big ? 4 : 3, h: 3, rind)
                    c.plot(x, y, rib); c.plot(x + (big ? 3 : 2), y + 2, rib)
                    c.plot(x + 1, y - 1, stem)
                    // One on each stoop is carved, and flickers after dark.
                    if night, k == 0, big {
                        let lit = CityHash.unit(UInt32(n), UInt32(truncatingIfNeeded: Int(time * 7))) < 0.55
                        let glowCol = lit ? RGB(hex: 0xFFD860) : RGB(hex: 0xC87A20)
                        c.plot(x + 1, y + 1, glowCol); c.plot(x + 2, y + 1, glowCol)
                    }
                }
            }
        }
        // Steam off the manholes when the air is cold and the pipes are warm.
        let temp = CityYear.temperature(yp)
        if temp < 9 {
            let amount = Float(clamp((9 - temp) / 8, 0.25, 1))
            let steam = CityLight.capped(light.lit(RGB(hex: 0xC8CCD4), warm: light.lamps * 0.3))
            for (n, mx) in [W / 5, W * 3 / 5 + 17].enumerated() {
                for k in 0..<6 {
                    let ph = (time * 0.16 + Double(k) / 6 + Double(n) * 0.31).truncatingRemainder(dividingBy: 1)
                    let px = Double(mx + 5) + ph * weather.wind * 0.7 + Noise.wander(time * 0.4 + Double(k + n * 9), seed: 19) * 3
                    let py = Double(L.farLaneY + 5) - ph * 26
                    let r = 1.3 + ph * 3.4
                    let a = 0.36 * Float(1 - ph) * amount
                    for dy in -4...4 { for dx in -5...5 where Double(dx * dx + dy * dy) <= r * r && (dx + dy + k) & 1 == 0 {
                        c.blend(Int(px) + dx, Int(py) + dy, steam, a)
                    } }
                }
            }
        }
        // Window boxes: shoots in early spring, in flower by its middle and all summer, brown by autumn.
        let grow = CityYear.bump(yp, 0.02, 0.14, 0.6, 0.72), bloom = CityYear.bump(yp, 0.07, 0.16, 0.5, 0.6)
        let withered = smoothstep(0.55, 0.66, yp)
        let boxCol = light.still(RGB(hex: 0x6A4630))
        let leafCol = light.still(RGB(hex: 0x3E8A3A).mixed(RGB(hex: 0x8A6A32), Float(withered)))
        for w in L.windows where !w.office && w.seed % 7 == 3 {
            let x = Int(w.x), y = Int(w.y) + Int(w.h)
            c.fillRect(x: x - 1, y: y, w: Int(w.w) + 2, h: 2, boxCol)
            guard grow > 0.05 else { continue }
            for k in 0..<Int(w.w) {
                let h = CityHash.u32(w.seed, UInt32(k))
                guard Double(h & 255) / 255 < grow * 1.2 else { continue }
                c.plot(x + k, y - 1, leafCol)
                if grow > 0.6, h & 256 != 0 { c.plot(x + k, y - 2, leafCol) }
                if Double(h >> 9 & 255) / 255 < bloom * 0.6 {
                    c.plot(x + k, y - (grow > 0.6 && h & 256 != 0 ? 3 : 2), light.still(RGB(hex: CityScene.flowers[Int(h >> 18 % 4)])))
                }
            }
        }
        // The nest on a cornice: two sparrows carrying twigs to it all spring, then feeding what hatched.
        let nesting = CityYear.bump(yp, 0.015, 0.03, 0.3, 0.34)
        let built = smoothstep(0.02, 0.11, yp) * (1 - smoothstep(0.6, 0.66, yp))
        if built > 0.05 || nesting > 0.05, let nest = L.nest {
            let twig = light.still(RGB(hex: 0x6A4A2A)), twigLit = light.still(RGB(hex: 0x8A6A3E))
            let half = Int(1 + built * 2.4)
            for dx in -half...half { c.plot(nest.x + dx, nest.y, (dx & 1 == 0) ? twig : twigLit) }
            if built > 0.6 { for dx in -(half - 1)...(half - 1) { c.plot(nest.x + dx, nest.y - 1, (dx & 1 == 0) ? twigLit : twig) } }
            // Chicks, once the nest is done: beaks up when a parent is near.
            let hatched = yp > 0.14 && yp < 0.3
            if nesting > 0.3, light.lamps < 0.6 {
                let brown = light.lit(RGB(hex: 0x7A5A3A)), pale = light.lit(RGB(hex: 0xC8B090)), wing = light.lit(RGB(hex: 0x4A3626))
                let target = Vec2(Double(nest.treeX), Double(nest.treeY))
                let home = Vec2(Double(nest.x), Double(nest.y - 2))
                for bird in 0..<2 {
                    let u = (time / 10.5 + Double(bird) * 0.47).truncatingRemainder(dividingBy: 1)
                    var pos = home
                    var flying = false, carrying = false
                    if u < 0.3 { let t = smoothstep(0, 1, u / 0.3); pos = Vec2.lerp(home, target, t); pos.y -= sin(.pi * t) * 12; flying = true }
                    else if u < 0.45 { pos = target }
                    else if u < 0.78 { let t = smoothstep(0, 1, (u - 0.45) / 0.33); pos = Vec2.lerp(target, home, t); pos.y -= sin(.pi * t) * 14; flying = true; carrying = true }
                    else { pos = home + Vec2(bird == 0 ? -1 : 2, 0) }
                    if u >= 0.3, u < 0.45 { continue } // in the tree, out of sight
                    let x = Int(pos.x), y = Int(pos.y)
                    let right = (u < 0.3) == (target.x > home.x)
                    c.plot(x, y, brown); c.plot(x + (right ? 1 : -1), y, pale); c.plot(x + (right ? -1 : 1), y, brown)
                    if flying { c.plot(x, y + (Int(time * 9) & 1 == 0 ? -1 : 1), wing) }
                    if carrying { c.plot(x + (right ? 2 : -2), y, hatched ? RGB(hex: 0xC8D050) : twigLit); if !hatched { c.plot(x + (right ? 3 : -3), y, twig) } }
                }
                if hatched {
                    let beak = RGB(hex: 0xF0C040)
                    for k in 0..<2 where Int(time * 3 + Double(k) * 1.3) & 1 == 0 { c.plot(nest.x - 1 + k * 2, nest.y - 2, beak) }
                }
            }
        }
    }
}

// MARK: - The roofs and the windows through the year: the roof gardens, windows thrown open in summer
// with their curtains blowing and the air-conditioners out, steam off the cat's vent in the cold.

extension CityScene {
    func drawGarden(_ c: ColorCanvas) {
        let L = layout
        guard !L.beds.isEmpty else { return }
        let yp = year.phase
        let grow = CityYear.bump(yp, 0.03, 0.2, 0.6, 0.72)
        let bloom = CityYear.bump(yp, 0.1, 0.2, 0.42, 0.52)
        let fruit = CityYear.bump(yp, 0.3, 0.38, 0.55, 0.62)
        let turned = Float(smoothstep(0.5, 0.64, yp))
        let fresh = Float(CityYear.fresh(yp))
        let g0 = light.still(RGB(hex: 0x2E6A30).mixed(RGB(hex: 0x4E8A30), fresh).mixed(RGB(hex: 0x7A5A2A), turned))
        let g1 = light.still(RGB(hex: 0x3E8A3A).mixed(RGB(hex: 0x72B040), fresh).mixed(RGB(hex: 0xA86A2A), turned))
        let box0 = light.still(RGB(hex: 0x24442E)), box1 = light.still(RGB(hex: 0x345E3A))
        let stalk = light.still(RGB(hex: 0x6A5A3A)), tomato = light.still(RGB(hex: 0xD83A2A))
        let bare = yp > 0.6 || yp < 0.03
        for b in L.beds {
            let seed = UInt32(truncatingIfNeeded: b.x &* 40_503 &+ 7)
            if b.evergreen {
                // A box shrub, clipped round.
                for dy in 0..<b.h {
                    for dx in 0..<6 where !(dy == b.h - 1 && (dx == 0 || dx == 5)) {
                        let h = CityHash.u32(seed, UInt32(dy * 8 + dx))
                        c.plot(b.x + dx, b.y - 1 - dy, h & 3 == 0 || dx == 5 ? box0 : box1)
                    }
                }
                continue
            }
            let tall = Int((Double(b.h) * grow).rounded())
            guard tall > 0 else {
                if bare { for dx in [1, 4] { c.plot(b.x + dx, b.y - 1, stalk); c.plot(b.x + dx, b.y - 2, stalk) } }
                continue
            }
            for dx in 0..<6 {
                let h = CityHash.u32(seed, UInt32(dx))
                let colH = max(1, tall - Int(h % 2))
                for dy in 0..<colH { c.plot(b.x + dx, b.y - 1 - dy, (dy + dx + Int(h >> 3 & 1)) & 1 == 0 ? g0 : g1) }
                let top = b.y - colH
                if Double(h >> 8 & 255) / 255 < bloom * 0.8 {
                    c.plot(b.x + dx, top, light.still(RGB(hex: CityScene.flowers[Int(h >> 16 % 4)])))
                } else if colH > 2, Double(h >> 20 & 255) / 255 < fruit * 0.7 {
                    c.plot(b.x + dx, top + 1, tomato)
                }
            }
        }
    }

    /// Summer's windows: some thrown open (the lower sash up, a dark room, the curtain blowing out and
    /// back), an air-conditioner jutting under others.
    func drawOpenWindows(_ c: ColorCanvas) {
        let open = CityYear.bump(year.phase, 0.2, 0.27, 0.47, 0.53)
        guard open > 0.04 else { return }
        let room = light.still(RGB(hex: 0x1A1410)), roomLit = CityLight.capped(RGB(hex: 0x5A3A20))
        let unit = light.still(RGB(hex: 0x9A9EA4)), grille = light.still(RGB(hex: 0x5A5E66))
        let dry = weather.rain < 0.2
        for (i, w) in layout.windows.enumerated() where !w.office {
            let x = Int(w.x), y = Int(w.y), ww = Int(w.w), hh = Int(w.h)
            let pick = Double(CityHash.unit(w.seed, 21))
            if w.seed % 9 == 4, pick < open * 1.2 {
                // An air-conditioner on the sill, its grille, a drip now and then.
                c.fillRect(x: x, y: y + hh - 3, w: ww, h: 3, unit)
                for k in stride(from: 1, to: ww - 1, by: 2) { c.plot(x + k, y + hh - 2, grille) }
                if CityHash.unit(w.seed, UInt32(truncatingIfNeeded: Int(time * 0.7))) < 0.3 {
                    let dy = Int((time * 0.7).truncatingRemainder(dividingBy: 1) * 8)
                    c.plot(x + ww - 2, y + hh + 1 + dy, light.lit(RGB(hex: 0x9AB8D8)))
                }
                continue
            }
            guard dry, w.seed % 5 == 1, pick < open else { continue }
            let lit = windowLit(i)
            let half = hh / 2, top = y + hh - half
            c.fillRect(x: x, y: top, w: ww, h: half, lit ? roomLit : room)
            // The curtain blows out over the sill and back: further at the hem, more in a gust.
            let cur = light.still(RGB(hex: CityScene.curtains[Int(w.seed >> 4 & 3)]).mixed(RGB(hex: 0xE8E0D0), 0.4))
            let blow = sin(time * (1.1 + Double(w.seed % 7) * 0.12) + Double(w.seed % 100)) * 0.5 + 0.5
            let reach = blow * (0.8 + 2.4 * weather.gust)
            let left = w.seed & 1 == 0
            for r in 0..<half {
                let out = Int((reach * Double(r + 1) / Double(half)).rounded())
                let cx = left ? x + 1 - out : x + ww - 2 + out
                c.plot(cx, top + r, cur)
                c.plot(left ? cx + 1 : cx - 1, top + r, cur.mixed(.black, 0.2))
            }
        }
    }

    /// Steam off the vent on the cat's roof, whenever the air is cool enough to show it.
    func drawVentSteam(_ c: ColorCanvas) {
        let temp = CityYear.temperature(year.phase)
        guard temp < 12 else { return }
        let amount = Float(clamp((12 - temp) / 10, 0.2, 1))
        let v = layout.vent
        // Held under "bright": it is always rising from the same mouth.
        let steam = CityLight.capped(light.lit(RGB(hex: 0xD8DCE4), warm: light.lamps * 0.3))
        for k in 0..<6 {
            let ph = (time * 0.22 + Double(k) / 6).truncatingRemainder(dividingBy: 1)
            let px = Double(v.x + 1) + ph * weather.wind * 0.5 + Noise.wander(time * 0.5 + Double(k) * 3, seed: 23) * 2
            let py = Double(v.y - 1) - ph * 22
            let r = 0.8 + ph * 2.6
            let a = 0.42 * Float(1 - ph) * amount
            for dy in -3...3 {
                for dx in -3...3 where Double(dx * dx + dy * dy) <= r * r && (dx + dy + k) & 1 == 0 {
                    c.blend(Int(px) + dx, Int(py) + dy, steam, a)
                }
            }
        }
    }
}

extension CityScene {
    /// Whether a click lands on the hydrant (generously).
    func onHydrant(_ px: Int, _ py: Int) -> Bool {
        let G = layout.groundY
        return px >= layout.hydrantX - 3 && px <= layout.hydrantX + 7 && py >= G + 3 && py <= G + 15
    }

    /// A click on the hydrant on a warm day opens it, the kids come running; open, a click shuts it.
    /// On a cold or a wet day, or after dark, it is only a hydrant (false).
    func clickHydrant() -> Bool {
        guard CityYear.heat(year.phase) > 0.12, light.lamps < 0.25, weather.rain < 0.1 else { return false }
        if sprayLeft > 1 {
            sprayLeft = 0.6
            sprayByHand = false
        } else {
            sprayLeft = rng.range(40, 70)
            sprayByHand = true
        }
        return true
    }
}

extension CityScene {
    /// Summer nights: moths wheeling round the lamp heads.
    func drawLampMoths(_ c: ColorCanvas) {
        let warm = CityYear.bump(year.phase, 0.2, 0.28, 0.5, 0.57)
        guard warm > 0.05, light.lamps > 0.6, weather.rain < 0.1 else { return }
        let L = layout
        let moth = RGB(222, 210, 176)
        for (n, l) in L.lamps.enumerated() {
            let count = Int((4 * warm).rounded())
            for k in 0..<count {
                let speed = 1.7 + Double((n * 7 + k * 3) % 5) * 0.35
                let a = time * speed * (k & 1 == 0 ? 1 : -1) + Double(k) * 1.9 + Double(n)
                let r = 4.5 + Double((k * 5 + n) % 4) + sin(time * 0.7 + Double(k)) * 1.5
                let x = Int((Double(l + 1) + cos(a) * r).rounded())
                let y = Int((Double(L.lampHeadY + 3) + sin(a * 1.3) * r * 0.55).rounded())
                c.plot(x, y, moth)
                if Int(time * 14 + Double(k)) & 1 == 0 { c.plot(x + 1, y, moth.mixed(.black, 0.4)) }
            }
        }
    }
}
