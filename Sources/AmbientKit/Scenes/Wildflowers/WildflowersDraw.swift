import Foundation

// The bed's picture. Everything is a character on the 6×8 grid: rows are fixed, and each cell of a
// plant is nudged sideways by whole pixels as the wind, the breeze and its own curve lean it — so a stem
// bends smoothly, and where it leans hard its | turns to / or \. The far row of plants is drawn first in
// dimmer ink, then the near row, the visitors, whatever is in the air, the soil with its strata of
// Swift, and the snow lying over it all.

extension Wildflowers {
    public func draw(into canvas: ColorCanvas) {
        guard canvas.width == size.width, canvas.height == size.height,
              let base = canvas.pixels.baseAddress else { return }
        mixInks()
        let pen = WildflowersPen(px: base, w: size.width, h: size.height, font: font)
        drawSky(pen)
        drawGeese(pen)
        drawBed(pen, far: true)
        drawBed(pen, far: false)
        drawVisitors(pen)
        drawMotes(pen)
        drawSoil(pen)
        drawDrifts(pen)
        drawOnSnow(pen)
        drawFalling(pen)
        drawBreeze(pen)
    }

    // MARK: Inks

    @inline(__always)
    func ink(_ i: Ink) -> UInt32 { inks[Int(i.rawValue)] }

    /// This frame's inks from the noon palette: the hour dims and cools them, cloud greys them, rain
    /// darkens the earth, lightning whitens everything for a moment. The far table sits halfway to the dark.
    func mixInks() {
        let L = Float(light)
        // Night dims the bed and turns it moonlit blue, but never so far that the flowers are lost.
        let dim = (0.6 + 0.4 * L) * (1 - 0.18 * Float(overcast))
        let night = RGB(hex: 0x4A5C90), dark = RGB(hex: 0x0A0E18), mud = RGB(hex: 0x141A26)
        let f = Float(flash)
        for k in 0..<Wildflowers.inkCount {
            guard let i = Ink(rawValue: UInt8(k)) else { continue }
            var c = RGB(hex: i.hex)
            if i.isEarth { c = c.mixed(mud, Float(wet) * 0.45) }
            if !i.glows {
                c = c.mixed(night, (1 - L) * 0.34)
                c = RGB(UInt8(Float(c.r) * dim), UInt8(Float(c.g) * dim), UInt8(Float(c.b) * dim))
            }
            if f > 0 { c = c.mixed(.white, f * 0.6) }
            inks[k] = c.packed
            inks[Wildflowers.inkCount + k] = c.mixed(dark, 0.45).packed
        }
    }

    // MARK: Plants

    func drawBed(_ pen: WildflowersPen, far: Bool) {
        let table = far ? inks + Wildflowers.inkCount : inks
        for i in 0..<capPlants where plants[i].live && plants[i].sprouted && plants[i].far == far {
            drawPlant(pen, plants[i], table)
        }
    }

    func drawPlant(_ pen: WildflowersPen, _ p: Plant, _ t: UnsafeMutablePointer<UInt32>) {
        let sp = Wildflowers.species[p.species]
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let full = Double(p.tall)
        let shown = p.grow * (1 - p.fall)
        let foot = Int(groundY) - ch
        let x0 = Int(p.x.rounded()) - 2
        let fresh = t[Int(Ink.stemFresh.rawValue)]
        // The sprout: a comma in the soil, an apostrophe, then the first of the stem coming up.
        if p.grow < 0.3 {
            pen.glyph(44, x0, foot, fresh)
            return
        }
        if p.grow < 0.6 {
            pen.glyph(39, x0, foot + 4, fresh)
            return
        }
        let n = min(p.tall, Int(shown.rounded(.up)))
        guard n >= 1 else { return }
        let w = wind(p.x)
        let top = min(offs.count - 3, p.tall + sp.crown + 1)
        for k in 0...(top + 1) { offs[k] = Int(lean(p, k, wind: w).rounded()) }

        let young = p.grow < full * 0.6
        let stemInk: Ink = p.dry >= 0.8 ? .stemDry : p.dry >= 0.45 ? .stemStraw : p.dry > 0.08 ? .stemYellow
            : young ? .stemFresh : .stemGreen
        let leafInk: Ink = p.dry >= 0.5 ? .leafBrown : p.dry > 0.1 ? .leafYellow : young ? .leafFresh : .leafGreen
        let sc = t[Int(stemInk.rawValue)], lc = t[Int(leafInk.rawValue)]
        let unfinished = p.grow < full || p.fall > 0

        for k in 0..<n {
            let d = offs[k + 1] - offs[k]
            var g: UInt8 = 124                                   // |
            if d >= 2 { g = 47 } else if d <= -2 { g = 92 }      // / and \ where it leans hard
            else if sp.habit == .slender {
                let h = wildflowersHash(Int(p.hash), k) & 7
                if h == 0 { g = 41 } else if h == 1 { g = 40 }   // ) and ( : a slender stem wanders
            } else if sp.habit == .prickly, (k + Int(p.hash & 1)) % 3 == 2 {
                g = 43                                           // + : a thistle's prickles
            }
            if sp.habit != .grass {
                for j in 0..<sp.forks where fork(p, sp, j).row == k && shown > Double(k) + 1 { g = 89 }   // Y
            }
            let x = x0 + offs[k], y = foot - k * ch
            if k == n - 1, unfinished {
                // The tip comes up a pixel row at a time.
                let part = shown - Double(n - 1)
                let r = clamp(Int((part * 8).rounded(.up)), 1, 8)
                pen.glyphRows(g, x, y, from: 8 - r, to: 8, sc)
            } else {
                pen.glyph(g, x, y, sc)
            }
            let side = leafSide(p, sp, k)
            if side != 0, shown > Double(k) + 1.3, k >= 32 || p.shed & (UInt32(1) << UInt32(k)) == 0 {
                pen.glyph(side < 0 ? sp.leafL : sp.leafR, x + side * cw, y, lc)
            }
        }

        // Side branches: a run of / or \ from each fork, and what it carries.
        for j in 0..<sp.forks {
            let f = fork(p, sp, j)
            var cx = 0, last = 0
            for s in 1...f.len {
                let k = f.row + s
                guard shown > Double(k) + 0.4, k <= top else { break }
                var g: UInt8 = f.side > 0 ? 47 : 92
                if sp.habit == .grass, s % 2 == 0 { g = 124 } else { cx += f.side }
                pen.glyph(g, x0 + cx * cw + offs[k], foot - k * ch, sc)
                last = s
            }
            if last == f.len, !unfinished, !sp.sprig.isEmpty {
                drawBloom(pen, p, sp.sprig, cx: cx, k: min(top, f.row + f.len + 1), t)
            }
        }
        if !unfinished { drawBloom(pen, p, sp.cells, cx: 0, k: p.tall, t) }
        if frost > 0.05 { drawFrost(pen, p, n) }
        if snowCover > 0.25 { drawSnowCaps(pen, p, n) }
    }

    /// A bloom, as far as it has opened: a bud, then its characters in the order its kind opens them,
    /// then % as it goes to seed, then : when the seed is ripe — fewer of them once the seeds have gone.
    func drawBloom(_ pen: WildflowersPen, _ p: Plant, _ cells: [WildflowersSpecies.Cell], cx: Int, k: Int,
                   _ t: UnsafeMutablePointer<UInt32>) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let x0 = Int(p.x.rounded()) - 2 + cx * cw
        let foot = Int(groundY) - ch
        if p.open < 0.12 {
            let x = x0 + offs[min(k, offs.count - 1)], y = foot - k * ch
            if p.fade >= 0.3 {
                pen.glyph(58, x, y, t[Int(Ink.seedStraw.rawValue)])
            } else if p.rebud > 2.5 {
                pen.glyph(46, x, y, t[Int(Ink.bud.rawValue)])
            } else {
                pen.glyph(111, x, y + 1, t[Int(Ink.bud.rawValue)])
            }
            return
        }
        let spent = p.fade >= 1 && p.seeds == 0
        for (n, cell) in cells.enumerated() where cell.at <= p.open {
            let heart = cell.dx == 0 && cell.up == 0
            if spent, !heart, wildflowersHash(Int(p.hash), n) % 3 == 0 { continue }
            if p.dry >= 1, !heart, wildflowersHash(Int(p.hash), n &+ 40) & 1 == 0 { continue }
            var g = cell.glyph
            var c = cell.ink
            let green = c == .stemGreen || c == .thistleBulb
            if p.fade >= 0.65 {
                if !green { g = 58 }
                c = green ? .stemStraw : .seedStraw
            } else if p.fade >= 0.3 {
                if !green { g = 37 }
                c = green ? .stemYellow : .seedTan
            }
            let row = k + cell.up
            pen.glyph(g, x0 + cell.dx * cw + offs[min(row, offs.count - 1)], foot - row * ch, t[Int(c.rawValue)])
        }
    }

    /// First frost: pale points on the stems, glinting as the light moves.
    func drawFrost(_ pen: WildflowersPen, _ p: Plant, _ n: Int) {
        let tick = Int(clock * 1.6)
        let x0 = Int(p.x.rounded()) - 2, foot = Int(groundY) - Wildflowers.ch
        let c = ink(.frost)
        for k in 0..<n {
            let h = wildflowersHash(Int(p.hash) &+ k * 7, tick / 3)
            guard Double(h & 0xFF) / 255 < frost * 0.55 else { continue }
            pen.glyph(46, x0 + offs[k] + Int((h >> 8) % 5) - 2, foot - k * Wildflowers.ch - Int((h >> 12) % 6), c)
        }
    }

    // MARK: The air

    func drawMotes(_ pen: WildflowersPen) {
        for i in 0..<moteCount {
            let m = motes[i]
            var c = m.ink
            if m.resting, m.life < 6, m.kind != .sown { c = .soilLit }
            pen.glyph(m.glyph, Int(m.x.rounded(.down)), Int(m.y.rounded(.down)), ink(c))
        }
    }

    /// The breeze at the pointer: a few wisps trailing behind the way it moves.
    func drawBreeze(_ pen: WildflowersPen) {
        guard let p = pointer else { return }
        let c = ink(.breeze)
        let tick = Int(clock * 6)
        for k in 0..<3 {
            let x = p.x - pointerDir * Double(4 + 8 * k) + sin(clock * 5 + Double(k) * 1.3) * 2
            let y = p.y - 4 + sin(clock * 3.1 + Double(k) * 1.7) * 3
            pen.glyph((tick + k) & 1 == 0 ? 126 : 45, Int(x.rounded()) - 2, Int(y.rounded()), c)
        }
    }

    // MARK: The soil

    static let soilGlyphs: [UInt8] = Array(".,:;~_.,:;".utf8)
    static let snowGlyphs: [UInt8] = Array("*.:+.*':".utf8)

    func drawSoil(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let top = oy + groundRow * ch
        // The surface: . , : ; ~ _ that shift a little, a pebble here and there, puddles after rain.
        let raining = rain > 0.15
        let tick = Int(clock * 3)
        for c in 0..<cols {
            let h = wildflowersHash(c, 977)
            let px = ox + c * cw
            if snowCover > 0.02, Double(h & 0xFF) / 255 < snowCover * 1.4 {
                let glint = wildflowersHash(c, Int(clock * 1.1)) % 11 == 0
                pen.glyph(h & 0x100 == 0 ? 95 : 46, px, top - 4, ink(glint ? .snowLit : .snowMid))
                continue
            }
            let low = Noise.smooth(Double(c) * 0.21, seed: noiseSeed &+ 61)
            if wet > 0.35, low < 0.18 + wet * 0.22 {
                let g: UInt8 = raining ? ((tick + c) & 1 == 0 ? 126 : 45) : ((tick / 4 + c) % 5 == 0 ? 126 : 95)
                pen.glyph(g, px, top - (g == 95 ? 5 : 0), ink(.puddle))
                continue
            }
            if (h >> 12) % 17 == 0 {
                pen.glyph(111, px, top - 2, ink(.pebble))
                continue
            }
            let k = Int(clock * 0.05 + Double((h >> 8) & 0xFF) / 40)
            let g = Wildflowers.soilGlyphs[Int(wildflowersHash(Int(h), k) % UInt32(Wildflowers.soilGlyphs.count))]
            // First frost lies on the soil too, pale, glinting as the light moves.
            if frost > 0.12, Double((h >> 16) & 0xFF) / 255 < frost * 0.75 {
                let glint = wildflowersHash(c, tick / 2) % 9 == 0
                pen.glyph(g, px, top - 3, ink(glint ? .snowLit : .frost))
                continue
            }
            pen.glyph(g, px, top - 3, ink((h >> 5) & 1 == 0 ? .soilLit : .soilMid))
        }
        // The strata: this scene's own Swift, pressed into earth, each row creeping its own way.
        let stream = WildflowersSource.stream
        guard !stream.isEmpty else { return }
        // Deeper rows lie darker, so the band reads as earth with words pressed into it.
        let earth = RGB(packed: groundFill)
        for r in 1..<max(1, soilRows) {
            let scroll = clock * (0.45 + 0.2 * Double(r % 3)) * (r & 1 == 0 ? 1 : -1) + Double(r * 131)
            let whole = Int((scroll / Double(cw)).rounded(.down))
            let sub = Int(scroll.rounded(.down)) - whole * cw
            let y = top + r * ch
            let deep = 0.15 + 0.55 * Float(r - 1) / Float(max(1, soilRows - 1))
            let plain = RGB(packed: ink(r == 1 ? .soilDark : .code)).mixed(earth, deep).packed
            let lit = RGB(packed: ink(.codeLit)).mixed(earth, deep).packed
            for c in 0...cols {
                let j = c + whole
                let g = stream[wildflowersMod(j + r * 53, stream.count)]
                pen.glyph(g, ox + c * cw - sub, y, wildflowersHash(j, r) % 7 == 0 ? lit : plain)
            }
        }
        drawSeedWords(pen)
    }

    /// Every seed is a word. As one settles in (and again as it sprouts) its name is typed along the
    /// soil, a letter at a time, and then crumbles back into earth.
    func drawSeedWords(_ pen: WildflowersPen) {
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let top = oy + groundRow * ch
        let ground = groundFill
        let c = ink(.rootWord)
        for i in 0..<capPlants where plants[i].live && plants[i].word > 0 {
            let p = plants[i]
            let name = Wildflowers.species[p.species].name.utf8
            // A newer word typed over this one wins: the two never run together.
            var covered = false
            for j in 0..<capPlants where j != i && plants[j].live && plants[j].word > 0 && plants[j].wordAt > p.wordAt {
                let reach = Double((name.count + Wildflowers.species[plants[j].species].name.utf8.count) / 2 + 1) * Double(cw)
                if abs(plants[j].x - p.x) < reach { covered = true; break }
            }
            if covered { continue }
            let typed = Int((clock - p.wordAt) * 9)
            var x = Int(p.x.rounded()) - 2 - (name.count / 2) * cw
            var n = 0
            for g in name {
                defer { x += cw; n += 1 }
                guard n < typed else { break }
                // Crumbling: in its last seconds the letters go one by one.
                if p.word < 3, Double(wildflowersHash(Int(p.hash), n) & 0xFF) / 255 > p.word / 3 { continue }
                pen.fill(x, top, cw, ch, ground)
                pen.glyph(g, x, top, c)
            }
        }
    }

    /// The dark of the soil band under its glyphs.
    var groundFill: UInt32 {
        RGB(packed: ink(.soilDark)).mixed(.black, 0.62).packed
    }

    // MARK: Snow on the ground

    /// Drifts: pale glyphs heaped over the soil, deeper where the wind has piled them, glinting.
    func drawDrifts(_ pen: WildflowersPen) {
        guard snowCover > 0.01 else { return }
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let top = oy + groundRow * ch
        // The body of a drift: a slate ground packed with pale glyphs, every cell of it, so it reads
        // as a heap of snow and not as a band of sky; its crest a bright line of _ and ~.
        let under = RGB(packed: ink(.snowDeep)).mixed(.black, 0.45).packed
        let tick = Int(clock * 1.4)
        let lit = ink(.snowLit), mid = ink(.snowMid), deep = ink(.snowDeep)
        for c in 0..<cols {
            let d = driftRows(c)
            guard d > 0.15 else { continue }
            let n = Int(d.rounded(.up))
            for j in 0..<n {
                let px = ox + c * cw, py = top - (j + 1) * ch
                let h = wildflowersHash(c * 31 + j, 4242)
                let part = j == n - 1 ? d - Double(n - 1) : 1
                let lift = Int((1 - part) * 7)
                pen.fill(px, py + lift, cw, ch - lift, under)
                if j == n - 1 {
                    // The crest: a line that sits as high as the snow is deep, glinting here and there.
                    let glint = wildflowersHash(c, tick / 2) % 7 == 0
                    let g: UInt8 = h & 3 == 0 ? 126 : 95
                    pen.glyph(g, px, py + lift - (g == 95 ? 7 : 1), glint ? lit : mid)
                    if glint { pen.glyph(46, px, py + lift - 9, lit) }
                }
                if lift < 5 {
                    let k = Int(clock * 0.11 + Double(h & 0xFF) / 30)
                    let g = Wildflowers.snowGlyphs[Int(wildflowersHash(Int(h), k) % UInt32(Wildflowers.snowGlyphs.count))]
                    let glint = wildflowersHash(c * 31 + j, tick) % 11 == 0
                    pen.glyph(g, px, py + lift, glint ? lit : j >= n - 2 ? mid : (h >> 9) & 3 == 0 ? deep : mid)
                }
            }
        }
    }

    /// Snow lying on what stands through the winter: a pale cap on each seed head, a little on the
    /// leaves, coming as the snow deepens.
    func drawSnowCaps(_ pen: WildflowersPen, _ p: Plant, _ n: Int) {
        let sp = Wildflowers.species[p.species]
        let cw = Wildflowers.cw, ch = Wildflowers.ch
        let x0 = Int(p.x.rounded()) - 2, foot = Int(groundY) - ch
        let h = wildflowersHash(Int(p.hash), 3131)
        guard Double(h & 0xFF) / 255 < (snowCover - 0.2) * 1.6 else { return }
        let c = ink(.snowLit), soft = ink(.snowMid)
        let unfinished = p.grow < Double(p.tall) || p.fall > 0
        let k = unfinished ? n - 1 : p.tall + (p.open >= 0.12 ? sp.crown - 1 : 0)
        guard k >= 0 else { return }
        let x = x0 + offs[min(k, offs.count - 1)], y = foot - k * ch
        pen.glyph(95, x, y - 6, c)
        if !unfinished, p.open >= 0.12, sp.cells.contains(where: { $0.up == sp.crown - 1 && $0.dx != 0 }) {
            pen.glyph(95, x - cw, y - 5, soft)
            pen.glyph(95, x + cw, y - 5, soft)
        }
        for r in stride(from: 1, to: n - 1, by: 3) where leafSide(p, sp, r) != 0 && (h >> UInt32(r % 16)) & 1 == 0 {
            pen.glyph(46, x0 + offs[r] + leafSide(p, sp, r) * cw, foot - r * ch - 5, soft)
        }
    }
}
