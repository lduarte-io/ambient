import Foundation

// The sky over the bed, in characters: banded dark that follows the hour, stars that wheel and
// twinkle, a moon, a sun `O` whose rays turn, a far ridge of / \ _ with snow on its peaks, clouds as
// banks of ~ and -, a storm's dark mass of heavier glyphs, a rainbow of coloured =, and what falls:
// rain as ' and |, snow as . + *, lightning as a jagged run of / and \. All of it is read from the
// clock; nothing here is stored but the ridge's outline and the last bolt.

extension Wildflowers {
    /// The range's outline: a few peaks, each its own height and steepness, over a lower shoulder, walked
    /// a row up or down at a time so the slopes draw as unbroken / and \.
    func raiseRidge() {
        guard cols > 0 else { return }
        let highest = max(1.0, Double(groundRow) * 0.5)
        var dice = SplitMix64(seed: noiseSeed ^ 0x9EA4_C0DE)
        let peaks = max(2, cols / 22)
        var want = [Double](repeating: highest * 0.22, count: cols)
        for k in 0..<peaks {
            let at = (Double(k) + dice.range(0.15, 0.85)) / Double(peaks) * Double(cols)
            let top = highest * dice.range(0.55, 0.98)
            let slope = dice.range(0.7, 1.0)
            for c in 0..<cols { want[c] = max(want[c], top - abs(Double(c) - at) * slope) }
        }
        var h = 0
        for c in 0..<cols {
            let rough = (Noise.smooth(Double(c) * 0.23, seed: noiseSeed &+ 72) - 0.5) * 2.5
            let w = Int((want[c] + rough).rounded())
            if c == 0 { h = w } else { h += clamp(w - h, -1, 1) }
            ridge[c] = Int8(clamp(h, 1, 100))
        }
        // The foothills: a low rolling line of spruce in front of the range.
        let low = max(1.0, Double(groundRow) * 0.16)
        for c in 0..<cols {
            let n = Noise.smooth(Double(c) * 0.07, seed: noiseSeed &+ 73) * 0.75
                + Noise.smooth(Double(c) * 0.31, seed: noiseSeed &+ 74) * 0.25
            hills[c] = Int8(clamp(Int((0.35 + 0.65 * n) * low), 1, 100))
        }
    }

    /// Each season's day sky, top and horizon (still dark: the characters are the light): a fresh blue in
    /// spring, a deep one in summer, a hazy violet-grey with a warm edge in autumn, a cold pale grey in
    /// winter. The year blends from one to the next.
    static let daySky: [(top: UInt32, low: UInt32)] = [
        (0x0E1E36, 0x24405C), (0x0C1E40, 0x284A72), (0x161C30, 0x3C3444), (0x182030, 0x36424F),
    ]

    /// The four seasons' weights at a point of the year: each peaks mid-season and hands over to the
    /// next across the turn.
    static func seasonBlend(_ y: Double) -> (Int, Int, Float) {
        let s = (y - 0.125) * 4
        let lo = s.rounded(.down)
        let a = wildflowersMod(Int(lo), 4)
        return (a, (a + 1) % 4, Float(smoothstep(0, 1, s - lo)))
    }

    func drawSky(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let L = Float(light)
        let dusk = 4 * L * (1 - L)
        let grey = Float(overcast) * 0.55
        let lit = Float(flash) * 0.4
        let (sa, sb, sf) = Wildflowers.seasonBlend(year)
        let dayTop = RGB(hex: Wildflowers.daySky[sa].top).mixed(RGB(hex: Wildflowers.daySky[sb].top), sf)
        let dayLow = RGB(hex: Wildflowers.daySky[sa].low).mixed(RGB(hex: Wildflowers.daySky[sb].low), sf)
        // Bands of dark, one to a row of characters: night, day, a warm edge at dawn and dusk.
        for r in 0..<max(1, groundRow) {
            let t = Float(r) / Float(max(1, groundRow - 1))
            var c = RGB(hex: 0x04050B).mixed(RGB(hex: 0x0B0F1C), t)
            c = c.mixed(dayTop.mixed(dayLow, t * t), L)
            c = c.mixed(RGB(hex: 0x4A2630), dusk * t * t * 0.7)
            c = c.mixed(RGB(hex: 0x141820), grey)
            c = c.mixed(RGB(hex: 0x8A96B8), lit)
            pen.fill(0, r == 0 ? 0 : oy + r * ch, size.width, r == 0 ? oy + ch : ch, c.packed)
        }
        pen.fill(0, oy + groundRow * ch, size.width, size.height, groundFill)

        let half = Wildflowers.dayLength(year) / 2
        let clear = 1 - overcast
        // Stars: they wheel slowly, and each blinks out now and then.
        if light < 0.5, clear > 0.3 {
            let count = cols * groundRow / 26
            let tick = Int(clock * 1.3)
            let c = ink(.star)
            for i in 0..<count {
                let h = wildflowersHash(i, 1301)
                if Double(h & 0xFF) / 255 > (0.5 - light) * 2 * clear { continue }
                if wildflowersHash(i, tick &+ Int(h >> 20)) % 6 == 0 { continue }
                let x = (Double((h >> 8) & 0xFFF) / 4095 * W + clock * 0.4).truncatingRemainder(dividingBy: max(1, W))
                let y = Double((h >> 20) & 0x3FF) / 1023 * groundY * 0.82
                let big = (h >> 3) % 7 == 0
                pen.glyph(big ? 43 : 46, Int(x), Int(y) - (big ? 0 : 5), c)
            }
        }
        // The moon: a pair of characters by its phase, with a few points of halo.
        if light < 0.6 {
            var m = (day - (0.5 + half)).truncatingRemainder(dividingBy: 1)
            if m < 0 { m += 1 }
            m /= max(0.05, 1 - 2 * half)
            if m >= 0, m <= 1, clear > 0.25 {
                let x = Int(W * (0.1 + 0.8 * m)), y = Int(groundY * (0.6 - 0.42 * sin(.pi * m)))
                let days = Int((dayStart + clock / Wildflowers.daySeconds).rounded(.down))
                let phase = wildflowersMod(days, 6)
                let c = ink(.moon)
                let left: UInt8 = phase == 1 ? 32 : phase == 2 ? 32 : phase == 4 ? 67 : 40
                let right: UInt8 = phase == 1 ? 41 : phase == 2 ? 68 : phase == 4 ? 32 : phase == 5 ? 32 : 41
                pen.glyph(left, x - cw, y, c)
                pen.glyph(right, x, y, c)
                let tick = Int(clock * 0.9)
                for k in 0..<5 where wildflowersHash(k, tick) % 3 != 0 {
                    let a = Double(k) * 1.26 + clock * 0.05
                    pen.glyph(46, x - 3 + Int(cos(a) * 13), y - 3 + Int(sin(a) * 10), ink(.star))
                }
            }
        }
        // The sun: an O, and rays that turn between + and x.
        if light > 0.05, clear > 0.35 {
            let s = (day - (0.5 - half)) / max(0.05, 2 * half)
            let arc = 0.5 + 0.1 * cos(2 * .pi * (year - 0.375))
            let x = Int(W * (0.06 + 0.88 * s)) - 2, y = Int(groundY * (0.68 - arc * sin(.pi * clamp(s, 0, 1))))
            pen.glyph(79, x, y, ink(.sun))
            let c = ink(.sunRay)
            if Int(clock * 1.25) & 1 == 0 {
                pen.glyph(124, x, y - ch, c)
                pen.glyph(124, x, y + ch, c)
                pen.glyph(45, x - cw, y, c)
                pen.glyph(45, x + cw, y, c)
            } else {
                pen.glyph(92, x - cw, y - ch, c)
                pen.glyph(47, x + cw, y - ch, c)
                pen.glyph(47, x - cw, y + ch, c)
                pen.glyph(92, x + cw, y + ch, c)
            }
        }
        drawRidge(pen)
        drawClouds(pen)
        // A rainbow wants the sun: none at night.
        if rainbow * light > 0.02 { drawRainbow(pen) }
    }

    static let faceGlyphs: [UInt8] = Array(".,':.;'`".utf8)
    static let snowfieldGlyphs: [UInt8] = Array(".:'^.:+'".utf8)

    /// The far range: an outline of / up, \ down, _ along, its faces stippled with scree and its high
    /// ground with snow down to the snow line — which comes down the slopes through autumn and goes back
    /// up in spring — and in front of it the foothills, a rolling line of spruce (^ and A) that holds
    /// snow in winter. All of it lies behind the bed and is dim; none of it is ever bright.
    func drawRidge(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let highest = Double(groundRow) * 0.5
        let wintry = max(smoothstep(0.58, 0.8, year), 1 - smoothstep(0.02, 0.2, year))
        let snowLine = Int(highest * (0.78 - 0.6 * wintry))
        let rock = ink(.peak), snow = ink(.peakSnow), face = ink(.peakFace)
        let body = ink(.peakBody), snowBody = ink(.peakSnowBody)
        let foot = oy + (groundRow - 1) * ch
        for c in 0..<cols {
            let h = Int(ridge[c]), next = Int(ridge[min(cols - 1, c + 1)])
            let level = next > h ? h : next < h ? next : h
            let g: UInt8 = next > h ? 47 : next < h ? 92 : 95
            let x = ox + c * cw
            let y0 = foot - level * ch
            if g != 95 {
                // The slope's cell: the mountain side of the / or \ is mountain, the other side sky.
                let rows = font + Int(g - 32) * 8
                let fillInk = level >= snowLine ? snowBody : body
                for r in 0..<ch {
                    let m = rows[r]
                    var lo = 0, hi = cw
                    if m != 0 {
                        var first = 4, last = 0
                        for k in 0..<5 where m & UInt8(16 >> k) != 0 {
                            first = min(first, k)
                            last = max(last, k)
                        }
                        if g == 47 { lo = last + 1 } else { hi = first }
                    }
                    if lo < hi { pen.fill(x + lo, y0 + r, hi - lo, 1, fillInk) }
                }
            }
            pen.glyph(g, x, y0 + (g == 95 ? 1 : 0), level >= snowLine ? snow : rock)
            // The mountain under the line, a shade darker than the sky: snowfields high up, then rock
            // stippled with scree, down to the foothills.
            for lv in stride(from: level - 1, through: Int(hills[c]) - 1, by: -1) {
                let k = wildflowersHash(c * 131 + lv, 5150)
                let y = foot - lv * ch
                if lv >= snowLine {
                    pen.fill(x, y, cw, ch, snowBody)
                    let thin = lv - snowLine < 2 ? 3 : 5
                    guard k % 8 < thin else { continue }
                    pen.glyph(Wildflowers.snowfieldGlyphs[Int(k >> 8) & 7], x, y, snow)
                } else {
                    pen.fill(x, y, cw, ch, body)
                    if k % 4 == 0 { pen.glyph(Wildflowers.faceGlyphs[Int(k >> 8) & 7], x, y, face) }
                }
            }
        }
        // The spruce of the foothills: a dark band of forest, its tips ^ and A against the mountain.
        let pine = ink(.pine), pineLit = ink(.pineLit), forest = ink(.pineBody)
        let snowy = snowCover > 0.3
        for c in 0..<cols {
            let top = Int(hills[c])
            let x = ox + c * cw
            for lv in 0..<top {
                let k = wildflowersHash(c * 37 + lv, 7373)
                let y = foot - lv * ch
                if lv < top - 1 {
                    pen.fill(x, y, cw, ch, forest)
                    if k % 3 == 0 { pen.glyph(94, x, y + 2, pine) }
                } else {
                    pen.fill(x, y + 5, cw, 3, forest)
                    pen.glyph(k & 4 == 0 ? 65 : 94, x, y, k & 1 == 0 ? pineLit : pine)   // A, or ^
                    if snowy, k & 2 == 0 { pen.glyph(46, x, y - 5, snow) }
                }
            }
        }
    }

    /// Fair-weather clouds drift across as soft banks of ~ and -; rain and snow bring a low grey
    /// ceiling; a storm brings a dark mass of heavier glyphs that boils as it comes over.
    func drawClouds(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let fair = 2 + Int(Noise.smooth(clock * 0.004, seed: noiseSeed &+ 81) * 4)
        let c0 = ink(.cloud), c1 = ink(.cloudDeep)
        for k in 0..<fair {
            let h = wildflowersHash(k, 8181)
            let wide = 8 + Int(h % 9)
            let span = W + Double(wide * cw) + 30
            let speed = (3.5 + Double((h >> 8) & 0xFF) / 255 * 5) * (1 + gust)
            var x = (Double((h >> 16) & 0xFFF) / 4095 * span + clock * speed).truncatingRemainder(dividingBy: span)
            x -= Double(wide * cw)
            let row = 1 + Int((h >> 4) % UInt32(max(1, groundRow / 3)))
            for cy in 0..<3 {
                for cx in 0..<wide {
                    let e = (Double(cx) - Double(wide) / 2) / (Double(wide) / 2)
                    let body = (1 - e * e) * (cy == 1 ? 1 : 0.62)
                    let n = Noise.smooth(Double(cx) * 0.6 + Double(k) * 9 + clock * 0.05, Double(cy) * 0.9, seed: noiseSeed &+ 82)
                    let v = body - n * 0.75
                    guard v > 0.08 else { continue }
                    pen.glyph(v > 0.38 ? 126 : 45, Int(x) + cx * cw, oy + (row + cy) * ch, cy == 2 ? c1 : c0)
                }
            }
        }
        let ceiling = max(overcast * 0.75, storm)
        guard ceiling > 0.08 else { return }
        let deep = max(2, Int(Double(groundRow) * (0.16 + 0.14 * storm)))
        let ramp = Wildflowers.cloudRamp
        let dark = storm > 0.3
        for r in 0..<deep {
            for c in 0..<cols {
                let n = Noise.smooth(Double(c) * 0.17 + clock * 0.13, Double(r) * 0.55 - clock * 0.04, seed: noiseSeed &+ 83)
                let v = ceiling * 1.5 - Double(r) / Double(deep) * 0.6 - n * 0.95
                guard v > 0.05 else { continue }
                let g = ramp[min(ramp.count - 1, Int(v * (dark ? 9 : 5)))]
                pen.glyph(g, ox + c * cw, oy + r * ch, dark ? ink(.stormCloud) : (v > 0.5 ? c0 : c1))
            }
        }
    }

    static let cloudRamp: [UInt8] = Array("-~~=+*%#@@".utf8)
    static let bow: [WildflowersInk] = [.bowRed, .bowOrange, .bowYellow, .bowGreen, .bowBlue, .bowViolet]

    /// After the storm: six bands of =, a colour each, in a wide low arc across the upper sky whose feet
    /// are lost in the haze above the bed. It comes glyph by glyph and goes the same way. Each cell of the
    /// sky asks how far it is from the bow's centre, so the bands lie one cell deep and never tangle.
    func drawRainbow(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let cx = W * 0.58, cy = groundY * 1.45
        let outer = cy - groundY * 0.1
        let inner = outer - 6 * Double(ch)
        let lowest = min(groundRow, Int(groundY * 0.5 / Double(ch)))
        let tick = Int(clock * 0.8)
        let sky = RGB(packed: ink(.cloudDeep))
        for row in 0..<lowest {
            let py = Double(oy + row * ch) + 4
            let dy = py - cy
            guard dy * dy < outer * outer else { continue }
            // The columns this row crosses the bow at: two runs, left and right of the centre.
            let reachOut = (outer * outer - dy * dy).squareRoot()
            let reachIn = inner * inner > dy * dy ? (inner * inner - dy * dy).squareRoot() : 0
            let fade = Float(1 - Double(row) / Double(max(1, lowest)) * 0.55)
            for s in 0..<2 {
                let side = s == 0 ? -1.0 : 1.0
                let a = cx + side * reachIn, b = cx + side * reachOut
                let c0 = max(0, Int((min(a, b) - Double(ox)) / Double(cw)))
                let c1 = min(cols - 1, Int((max(a, b) - Double(ox)) / Double(cw)))
                guard c0 <= c1 else { continue }
                for col in c0...c1 {
                    let px = Double(ox + col * cw) + 3
                    let d = ((px - cx) * (px - cx) + dy * dy).squareRoot()
                    let band = Int((outer - d) / Double(ch))
                    guard band >= 0, band < 6 else { continue }
                    let cell = row * 4096 + col
                    let h = wildflowersHash(cell, 77)
                    guard Double(h & 0xFF) / 255 < rainbow * light * 1.1, wildflowersHash(cell, tick) % 11 != 0 else { continue }
                    let c = RGB(packed: ink(Wildflowers.bow[band])).mixed(sky, 0.5 - 0.4 * fade)
                    pen.glyph(61, ox + col * cw, oy + row * ch, c.packed)
                }
            }
        }
    }

    // MARK: What falls

    func drawFalling(_ pen: WildflowersPen) {
        let ch = Wildflowers.ch
        if rain > 0.02 {
            let hard = rain > 0.6
            let count = Int(rain * Double(cols) * (hard ? 2.2 : 1.3))
            let span = groundY + 16
            let slant = 0.1 + 0.3 * storm
            let c = ink(.rain)
            for i in 0..<count {
                let h = wildflowersHash(i, 3311)
                let speed = 210 + Double((h >> 8) & 0xFF) * 0.5
                let y = (clock * speed + Double((h >> 16) & 0xFFF) / 4095 * span).truncatingRemainder(dividingBy: span) - 8
                let x = Double(h & 0xFFF) / 4095 * (W + 60) - 30 + slant * y
                guard y + 6 < surfaceY(x) else { continue }
                pen.glyph(hard && i & 1 == 0 ? 124 : 39, Int(x), Int(y), c)
            }
        }
        if snowing > 0.02 {
            let count = Int(snowing * Double(cols) * 1.2)
            let span = max(8, groundY)
            let drift = clock * (5 + 18 * gust)
            let near = ink(.snowLit), soft = ink(.snowMid)
            for i in 0..<count {
                let h = wildflowersHash(i, 7717)
                let kind = (h >> 4) % 20
                let speed = kind < 12 ? 10.0 : kind < 17 ? 15 : 21
                let y = (clock * speed + Double((h >> 16) & 0xFFF) / 4095 * span).truncatingRemainder(dividingBy: span) - 8
                var x = Double(h & 0xFFF) / 4095 * W + drift + sin(clock * 0.8 + Double(h >> 9 & 0x3F)) * 5
                x = x.truncatingRemainder(dividingBy: max(1, W))
                guard y + 7 < surfaceY(x) else { continue }
                pen.glyph(kind < 12 ? 46 : kind < 17 ? 43 : 42, Int(x), Int(y), kind < 12 ? soft : near)
            }
        }
        // Lightning, while its light lasts.
        if flash > 0.3, boltCount > 0 {
            let c = ink(.bolt)
            var k = 0
            while k + 2 < boltCount {
                let step = bolt[k + 2]
                let g: UInt8 = step > 0 ? 92 : step < 0 ? 47 : 124
                let x = ox + Int(bolt[k]) * Wildflowers.cw, y = oy + Int(bolt[k + 1]) * ch
                // Drawn twice, a pixel apart: a bolt is the boldest line in the picture.
                pen.glyph(g, x, y, c)
                pen.glyph(g, x + 1, y, c)
                k += 3
            }
        }
    }
}
