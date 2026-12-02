import Foundation

// The middle layer, painted into the cached town: the row behind (upper floors and roofs only), the
// palazzi in ochre, sienna, rose and cream with their tile roofs and terraces, their shops and doors, the
// church with its pediment and bell-cote, and the ivy wall at the right. Windows are painted one at a
// time (`paintWindow`), so a shutter or a light changing repaints only its own patch.

extension RomeScene {
    @inline(__always) func lit(_ hex: UInt32) -> RGB { light.lit(RGB(hex: hex)) }
    @inline(__always) func shaded(_ hex: UInt32) -> RGB { light.shaded(RGB(hex: hex)) }

    // MARK: The row behind

    func paintBackRow(_ c: ColorCanvas) {
        let L = layout
        let haze = light.sky5
        for b in L.back {
            var r = SplitMix64(seed: UInt64(b.seed))
            let wallLit = lit(b.wall).mixed(haze, 0.26)
            let wallSh = shaded(b.wall).mixed(haze, 0.2)
            let wall = b.depth == 1 ? wallLit.mixed(wallSh, 0.45) : wallLit
            let roof = lit(b.roofInk).mixed(haze, 0.18), roofD = shaded(RomeInk.roofDark).mixed(haze, 0.15)
            let roofL = lit(RomeInk.roofLight).mixed(haze, 0.18)
            let line = shaded(RomeInk.outline).mixed(haze, 0.25)
            let y0 = b.roofY, hgt = L.groundY - y0
            c.fillRect(x: b.x, y: y0, w: b.w, h: hgt, wall)
            if sunSide != 0 {
                let sw = max(2, b.w / 5)
                c.fillRect(x: sunSide < 0 ? b.x + b.w - sw : b.x, y: y0, w: sw, h: hgt, wallSh)
            }
            c.fillRect(x: b.x + b.w - 1, y: y0, w: 1, h: hgt, wallSh.mixed(line, 0.4))
            c.fillRect(x: b.x, y: y0, w: b.w, h: max(1, eavePx - 1), wallSh)
            // Windows: small, shuttered.
            let fh = max(7, L.floorH * 3 / 4), step = max(6, L.bayW * 3 / 4)
            let glass = shaded(RomeInk.glass).mixed(haze, 0.15), sh = lit(b.shutter).mixed(haze, 0.25)
            var wy = y0 + 4
            var row = 0
            while wy + 5 < L.groundY, row < 6 {
                var wx = b.x + 3
                while wx + 3 < b.x + b.w - 1 {
                    let h = RomeHash.cell(wx, wy, b.seed)
                    let litNow = light.windows > 0.25 && Float(h % 100) / 100 < light.windows * 0.5
                    c.fillRect(x: wx, y: wy, w: 2, h: 4, litNow ? RGB(hex: 0xF2B860) : (h % 3 == 0 ? sh : glass))
                    if h % 3 != 0, !litNow { c.plot(wx - 1, wy + 1, sh); c.plot(wx + 2, wy + 1, sh); c.plot(wx - 1, wy + 2, sh); c.plot(wx + 2, wy + 2, sh) }
                    wx += step
                }
                wy += fh
                row += 1
            }
            // The roof.
            if b.roof == 0 {
                let rh = r.int(3, 5)
                for j in 0..<rh {
                    let y = y0 - 1 - j
                    for x in stride(from: b.x - 1 + j, to: b.x + b.w + 1 - j, by: 1) {
                        c.plot(x, y, (x + j) % 3 == 0 ? roofD : (j == rh - 1 ? roofL : roof))
                    }
                }
                c.fillRect(x: b.x - 1, y: y0, w: b.w + 2, h: 1, line)
                if b.w > 16 {
                    let cx = b.x + r.int(3, b.w - 6)
                    c.fillRect(x: cx, y: y0 - rh - 3, w: 3, h: 4, roof); c.fillRect(x: cx - 1, y: y0 - rh - 4, w: 5, h: 1, roofD)
                }
            } else {
                c.fillRect(x: b.x, y: y0 - 3, w: b.w, h: 3, wall); c.fillRect(x: b.x, y: y0 - 3, w: b.w, h: 1, lit(RomeInk.stone).mixed(haze, 0.3))
                var px = b.x + 2
                let leaf = lit(RomeInk.leaf).mixed(haze, 0.2), leafD = shaded(RomeInk.leafDark).mixed(haze, 0.15)
                while px + 4 < b.x + b.w {
                    if r.chance(0.6) {
                        c.fillRect(x: px, y: y0 - 7, w: 3, h: 3, leaf); c.plot(px, y0 - 5, leafD); c.plot(px + 1, y0 - 8, leaf)
                        c.plot(px + 1, y0 - 4, roofD)
                    }
                    px += r.int(4, 7)
                }
            }
            // A TV aerial.
            if r.chance(0.7), b.w > 10 {
                let ax = b.x + r.int(2, b.w - 3), ah = r.int(5, 9), top = y0 - (b.roof == 0 ? 4 : 3) - ah
                c.fillRect(x: ax, y: top, w: 1, h: ah, line)
                c.fillRect(x: ax - 2, y: top + 1, w: 5, h: 1, line); c.fillRect(x: ax - 1, y: top + 3, w: 3, h: 1, line)
            }
        }
    }

    // MARK: The palazzi

    /// The y from which column `x` of front building `i` lies in its forward neighbour's shadow.
    func castShadowTop(_ i: Int, _ x: Int) -> Int? {
        guard sunSide != 0, shadowPx > 0 else { return nil }
        let L = layout
        let b = L.front[i]
        guard b.depth == 1 else { return nil }
        let n = i + sunSide
        guard n >= 0, n < L.front.count, L.front[n].depth == 0 else { return nil }
        let d = sunSide < 0 ? x - b.x : b.x + b.w - 1 - x
        guard d >= 0, d < min(shadowPx, b.w * 2 / 3) else { return nil }
        return max(b.roofY, L.front[n].roofY) + d * shadowSlope
    }

    func paintFrontRow(_ c: ColorCanvas) {
        for i in layout.front.indices {
            if i == layout.church { paintChurch(c) } else { paintPalazzo(c, i) }
        }
        paintIvyWall(c)
        for i in layout.windows.indices { paintWindow(c, i) }
    }

    func paintPalazzo(_ c: ColorCanvas, _ i: Int) {
        let L = layout
        let b = L.front[i]
        var r = SplitMix64(seed: UInt64(b.seed))
        let wall = lit(b.wall), wallSh = shaded(b.wall)
        let stain = wall.mixed(wallSh, 0.3)
        let trim = lit(b.trim), trimSh = shaded(b.trim)
        let line = shaded(RomeInk.outline)
        let hgt = L.groundY - b.roofY
        c.fillRect(x: b.x, y: b.roofY, w: b.w, h: hgt, wall)
        // Weather: streaks and patches where the plaster has aged.
        var sy = b.roofY + 2
        while sy < b.firstY {
            var sx = b.x + 1
            while sx < b.x + b.w - 3 {
                let h = RomeHash.cell(sx, sy, b.seed)
                if h % 100 < 9 { c.fillRect(x: sx, y: sy, w: 2 + Int(h >> 8 & 3), h: 1 + Int(h >> 12 & 1), stain) }
                sx += 4
            }
            sy += 3
        }
        // The ground floor: a darker base, a string course above it.
        c.fillRect(x: b.x, y: b.firstY, w: b.w, h: L.groundFloorH, wall.mixed(wallSh, 0.22))
        c.fillRect(x: b.x, y: b.firstY, w: b.w, h: 1, trim)
        c.fillRect(x: b.x, y: b.firstY + 1, w: b.w, h: 1, wallSh)
        c.fillRect(x: b.x, y: L.groundY - 3, w: b.w, h: 3, lit(RomeInk.stoneMid))
        // The neighbour's shadow, slanting down the wall.
        for x in stride(from: max(0, b.x), to: min(L.W, b.x + b.w), by: 1) {
            if let top = castShadowTop(i, x) {
                for y in stride(from: max(0, top, b.roofY), to: L.groundY, by: 1) {
                    let p = c.pixels[y * L.W + x]
                    c.pixels[y * L.W + x] = (p == wall.packed ? wallSh : RGB(packed: p).mixed(wallSh, 0.6)).packed
                }
            }
        }
        c.fillRect(x: b.x, y: b.roofY, w: b.w, h: eavePx, wallSh)
        c.fillRect(x: b.x + b.w - 1, y: b.roofY, w: 1, h: hgt, wallSh.mixed(line, 0.5))
        if b.depth == 0 { c.fillRect(x: b.x, y: b.roofY, w: 1, h: hgt, wall.mixed(trim, 0.4)) }

        // The roof.
        let roof = lit(b.roofInk), roofD = shaded(RomeInk.roofDark), roofL = lit(RomeInk.roofLight)
        if b.roof == 0 {
            let rh = max(3, L.floorH / 4 + r.int(0, 2))
            for j in 0..<rh {
                let y = b.roofY - 1 - j
                for x in stride(from: b.x - 2 + j, to: b.x + b.w + 2 - j, by: 1) {
                    c.plot(x, y, (x + j * 2) % 3 == 0 ? roofD : (j == rh - 1 ? roofL : (j & 1 == 0 ? roof : roof.mixed(roofL, 0.35))))
                }
            }
            c.fillRect(x: b.x - 2, y: b.roofY, w: b.w + 4, h: 1, line)
            if b.w > 14 {
                let cx = b.x + r.int(3, b.w - 7)
                c.fillRect(x: cx, y: b.roofY - rh - 4, w: 4, h: 5, lit(b.wall)); c.fillRect(x: cx - 1, y: b.roofY - rh - 5, w: 6, h: 1, roofD)
                c.fillRect(x: cx + 3, y: b.roofY - rh - 4, w: 1, h: 5, wallSh)
            }
        } else {
            // A terrace: a parapet, pots, lemon trees, perhaps a pergola.
            c.fillRect(x: b.x, y: b.roofY - 4, w: b.w, h: 4, wall)
            c.fillRect(x: b.x - 1, y: b.roofY - 5, w: b.w + 2, h: 1, trim)
            c.fillRect(x: b.x, y: b.roofY - 1, w: b.w, h: 1, wallSh)
            let leaf = lit(RomeInk.leaf), leafD = shaded(RomeInk.leafDark), leafL = lit(RomeInk.leafLight)
            let pot = lit(RomeInk.roofs[0]), potD = roofD
            var px = b.x + 2
            if b.roof == 2, b.w > 24 {
                let pw = min(b.w - 8, max(16, b.w / 2)), x0 = b.x + r.int(2, max(2, b.w - pw - 2))
                let wood = lit(RomeInk.wood), woodD = shaded(RomeInk.woodDark), ph = max(7, L.floorH / 2)
                c.fillRect(x: x0, y: b.roofY - 5 - ph, w: 1, h: ph, woodD); c.fillRect(x: x0 + pw - 1, y: b.roofY - 5 - ph, w: 1, h: ph, woodD)
                c.fillRect(x: x0 - 1, y: b.roofY - 6 - ph, w: pw + 2, h: 1, wood)
                for x in stride(from: x0 - 1, to: x0 + pw + 1, by: 1) {
                    let h = RomeHash.cell(x, 3, b.seed)
                    c.plot(x, b.roofY - 7 - ph, h % 4 == 0 ? leafL : leaf)
                    if h % 3 != 0 { c.plot(x, b.roofY - 8 - ph, h % 5 == 0 ? leafD : leaf) }
                    if h % 4 == 1 { c.plot(x, b.roofY - 5 - ph, leafD) }
                    if h % 9 == 2 { c.plot(x, b.roofY - 4 - ph, lit(RomeInk.wisteria)) }
                }
                c.fillRect(x: x0 + pw / 2 - 2, y: b.roofY - 8, w: 5, h: 1, trim); c.fillRect(x: x0 + pw / 2, y: b.roofY - 7, w: 1, h: 2, woodD)
            }
            while px + 5 < b.x + b.w {
                let kind = r.int(0, 3)
                if kind == 0 {
                    // A lemon tree in a pot.
                    c.fillRect(x: px, y: b.roofY - 7, w: 3, h: 2, pot); c.plot(px + 1, b.roofY - 8, potD)
                    c.fillRect(x: px + 1, y: b.roofY - 10, w: 1, h: 2, shaded(RomeInk.woodDark))
                    c.fillRect(x: px - 1, y: b.roofY - 14, w: 5, h: 4, leaf); c.fillRect(x: px, y: b.roofY - 15, w: 3, h: 1, leafL)
                    c.plot(px - 1, b.roofY - 11, leafD); c.plot(px + 3, b.roofY - 11, leafD)
                    c.plot(px, b.roofY - 13, lit(0xF0D040)); c.plot(px + 2, b.roofY - 12, lit(0xF0D040))
                } else if kind == 1 {
                    // Geraniums.
                    c.fillRect(x: px, y: b.roofY - 7, w: 4, h: 2, pot)
                    c.fillRect(x: px, y: b.roofY - 9, w: 4, h: 2, leaf)
                    c.plot(px, b.roofY - 10, lit(0xE03A3A)); c.plot(px + 2, b.roofY - 10, lit(0xF06080)); c.plot(px + 3, b.roofY - 9, lit(0xE03A3A))
                } else if kind == 2 {
                    c.fillRect(x: px, y: b.roofY - 7, w: 3, h: 2, pot)
                    c.fillRect(x: px, y: b.roofY - 10, w: 3, h: 3, leafD); c.plot(px + 1, b.roofY - 11, leaf)
                }
                px += r.int(5, 8)
            }
        }
        // A TV aerial or two.
        for _ in 0..<r.int(0, 2) where b.w > 12 {
            let ax = b.x + r.int(2, b.w - 3), ah = r.int(6, 11), top = b.roofY - 5 - ah
            c.fillRect(x: ax, y: top, w: 1, h: ah, line)
            c.fillRect(x: ax - 2, y: top + 1, w: 5, h: 1, line); c.fillRect(x: ax - 1, y: top + 3, w: 3, h: 1, line)
            c.fillRect(x: ax - 2, y: top + 5, w: 5, h: 1, line)
        }
        // A drainpipe.
        if b.seed & 1 == 0, b.w > 10 {
            c.fillRect(x: b.x + b.w - 3, y: b.roofY + 1, w: 1, h: hgt - 2, shaded(0x7A6A58))
        }
        paintShop(c, i)
        // A painted shrine on the corner, a red lamp under it.
        if b.seed % 3 == 0, b.w > 18, b.floors >= 2 {
            let sx = b.x + 2, sy = b.firstY - L.floorH + 2
            c.fillRect(x: sx, y: sy, w: 5, h: 7, trim); c.fillRect(x: sx + 1, y: sy - 1, w: 3, h: 1, trim)
            c.fillRect(x: sx + 1, y: sy + 1, w: 3, h: 5, lit(0x4A6AA8))
            c.plot(sx + 2, sy + 2, lit(0xE8C070)); c.fillRect(x: sx + 2, y: sy + 3, w: 1, h: 3, lit(0xC04A3A))
            c.fillRect(x: sx, y: sy + 7, w: 5, h: 1, trimSh)
            shrine = (sx + 2, sy + 9)
        }
    }

    /// The ground floor of palazzo `i`: its door, or its shop.
    func paintShop(_ c: ColorCanvas, _ i: Int) {
        let L = layout
        let b = L.front[i]
        let trim = lit(b.trim), wood = lit(RomeInk.wood), woodD = shaded(RomeInk.woodDark)
        let line = shaded(RomeInk.outline)
        let gy = L.groundY, gh = L.groundFloorH
        let night = light.lamps > 0.5
        let inside = night ? RGB(hex: 0xE8A850) : shaded(0x3A2E2A)
        let glow = night ? RGB(hex: 0xFFD080) : shaded(0x5A4A3E)
        func door(_ dx: Int) {
            let dw = max(5, L.winW + 3), dh = max(8, gh - 5)
            c.fillRect(x: dx - 1, y: gy - dh - 1, w: dw + 2, h: dh + 1, trim)
            c.fillRect(x: dx, y: gy - dh, w: dw, h: dh, wood)
            c.fillRect(x: dx + dw / 2, y: gy - dh, w: 1, h: dh, woodD)
            c.plot(dx, gy - dh, trim); c.plot(dx + dw - 1, gy - dh, trim)
            c.plot(dx + dw / 2 + 1, gy - dh / 2, lit(0xD8B050))
        }
        func sign(_ text: StaticString, _ x0: Int, _ x1: Int, _ y: Int, _ bg: UInt32, _ fg: UInt32) {
            guard x1 - x0 >= 13 else { return }
            c.fillRect(x: x0, y: y, w: x1 - x0, h: 7, shaded(bg).mixed(lit(bg), 0.5))
            let tw = min(RomeFont.width(text), x1 - x0 - 2)
            // Painted letters, lit only by the hour: bright in the sun, dim at night (burn-in — the same
            // pixels must rest for half the day).
            RomeFont.draw(text, into: c, x: x0 + (x1 - x0 - tw) / 2, y: y + 1, maxX: x1 - 1, lit(fg))
        }
        switch b.shop {
        case 1:
            // The café: a wide glazed front, the bar inside, BAR over the door.
            let x0 = b.x + 3, w = b.w - 7, h = max(7, gh - 9)
            c.fillRect(x: x0 - 1, y: gy - h - 1, w: w + 2, h: h + 1, woodD)
            c.fillRect(x: x0, y: gy - h, w: w, h: h, inside)
            c.fillRect(x: x0 + 1, y: gy - h / 2, w: w * 2 / 3, h: h / 2, woodD.mixed(inside, 0.4))
            for k in 0..<max(1, w / 4) { c.plot(x0 + 2 + k * 3, gy - h + 2, glow); c.plot(x0 + 3 + k * 3, gy - h + 2, k & 1 == 0 ? lit(0x4A8A5A) : lit(0xC04A3A)) }
            c.fillRect(x: x0 + w * 2 / 3 + 1, y: gy - h, w: 1, h: h, woodD)
            sign("BAR", x0, x0 + w, gy - h - 9, 0x2F4A38, 0xF0E0B0)
        case 2:
            // The trattoria: a door, a window with a curtain, a striped awning.
            door(b.x + 4)
            let wx = b.x + 6 + max(5, L.winW + 3) + 2, ww = max(6, b.w - (wx - b.x) - 5), h = max(6, gh - 11)
            c.fillRect(x: wx - 1, y: gy - h - 5, w: ww + 2, h: h + 2, trim)
            c.fillRect(x: wx, y: gy - h - 4, w: ww, h: h, inside)
            c.fillRect(x: wx, y: gy - h - 4, w: ww, h: 2, night ? RGB(hex: 0xC04A3A) : lit(0xB04A3A))
            for j in 0..<5 {
                let y = b.firstY + 3 + j
                for x in stride(from: b.x + 1 - j, to: b.x + b.w - 1 + j, by: 1) {
                    let stripe = ((x - b.x + 40) / 3) % 2 == 0
                    c.plot(x, y, j == 4 && (x & 1 == 0) ? line : (stripe ? lit(0xC84838) : lit(0xF0E4C8)))
                }
            }
            sign(b.w >= 44 ? "TRATTORIA" : "PIZZA", b.x + 2, b.x + b.w - 2, b.firstY - 8, 0x7A2A22, 0xF8E8C0)
        case 3:
            // The fruit shop: a dark doorway, a green awning, crates out on the pavement.
            let x0 = b.x + 3, w = b.w - 7, h = max(7, gh - 9)
            c.fillRect(x: x0, y: gy - h, w: w, h: h, inside)
            c.fillRect(x: x0 - 1, y: gy - h - 1, w: w + 2, h: 1, trim)
            for j in 0..<4 {
                let y = b.firstY + 3 + j
                for x in stride(from: b.x + 2 - j, to: b.x + b.w - 2 + j, by: 1) {
                    c.plot(x, y, ((x - b.x + 40) / 4) % 2 == 0 ? lit(0x3E7A4A) : lit(0xF0E8D0))
                }
            }
            sign("FRUTTA", b.x + 2, b.x + b.w - 2, b.firstY - 8, 0x2F4A38, 0xF8E8C0)
            let fruit: [UInt32] = [0xE03A2A, 0xF09A2A, 0x7AB03A, 0xF0D040, 0xC02A4A, 0xF0B050]
            var cx = x0
            var k = 0
            while cx + 7 <= x0 + w {
                c.fillRect(x: cx, y: gy - 6, w: 7, h: 6, wood); c.fillRect(x: cx, y: gy - 1, w: 7, h: 1, woodD)
                let f = lit(fruit[k % fruit.count]), f2 = lit(fruit[(k + 3) % fruit.count])
                for q in 0..<6 { c.plot(cx + 1 + q % 5, gy - 6 - q % 2, q % 3 == 0 ? f2 : f) }
                c.fillRect(x: cx + 1, y: gy - 5, w: 5, h: 2, f)
                cx += 8; k += 1
            }
        case 4:
            // An archway through to a courtyard.
            let aw = max(7, L.bayW - 2), ah = max(9, gh - 3), ax = b.x + (b.w - aw) / 2
            c.fillRect(x: ax - 1, y: gy - ah - 1, w: aw + 2, h: ah + 1, trim)
            c.fillRect(x: ax, y: gy - ah, w: aw, h: ah, shaded(0x2A2420))
            c.plot(ax, gy - ah, trim); c.plot(ax + aw - 1, gy - ah, trim)
            c.fillRect(x: ax + 1, y: gy - 3, w: aw - 2, h: 3, shaded(0x4A5A3A))
        default:
            door(b.x + max(3, (b.w - L.winW - 3) / 2 + (b.seed & 2 == 0 ? -L.bayW / 2 : L.bayW / 2)))
        }
    }

    // MARK: The church

    func paintChurch(_ c: ColorCanvas) {
        let L = layout
        let b = L.front[L.church]
        let wall = lit(b.wall), wallSh = shaded(b.wall), trim = lit(0xF0E6CC), trimSh = shaded(0xD8CCB0)
        let line = shaded(RomeInk.outline), wood = lit(RomeInk.wood), woodD = shaded(RomeInk.woodDark)
        let hgt = L.groundY - b.roofY
        c.fillRect(x: b.x, y: b.roofY, w: b.w, h: hgt, wall)
        // Pilasters, a cornice between the two orders, a base.
        let pw = max(2, b.w / 14)
        for px in [b.x + 1, b.x + b.w / 4, b.x + b.w * 3 / 4 - pw, b.x + b.w - 1 - pw] {
            c.fillRect(x: px, y: b.roofY, w: pw, h: hgt, trim)
            c.fillRect(x: px + pw, y: b.roofY, w: 1, h: hgt, wallSh)
        }
        let midY = b.roofY + (hgt * 2) / 5
        // Niches between the pilasters, a saint's shadow in each; panels above.
        let nw = max(3, b.w / 12), nh = max(6, L.floorH * 2 / 3)
        for nx in [b.x + (b.w / 4 + pw + 1 + b.x - b.x) / 2 + 1, b.x + b.w - (b.w / 4 + pw + 1) / 2 - nw + 1] where b.w >= 40 {
            c.fillRect(x: nx, y: midY + 6, w: nw, h: nh, wallSh); c.fillRect(x: nx + 1, y: midY + 5, w: max(1, nw - 2), h: 1, wallSh)
            c.fillRect(x: nx + nw / 2, y: midY + 8, w: 1, h: nh - 3, trimSh.mixed(wallSh, 0.3))
            c.fillRect(x: nx - 1, y: midY + 6 + nh, w: nw + 2, h: 1, trim)
            c.fillRect(x: nx, y: b.roofY + (midY - b.roofY) / 2 - 2, w: nw, h: max(3, nh / 2), wall.mixed(wallSh, 0.35))
        }
        c.fillRect(x: b.x - 1, y: midY, w: b.w + 2, h: 2, trim); c.fillRect(x: b.x, y: midY + 2, w: b.w, h: 1, wallSh)
        c.fillRect(x: b.x, y: b.roofY, w: b.w, h: eavePx, wallSh)
        c.fillRect(x: b.x, y: L.groundY - 3, w: b.w, h: 3, lit(RomeInk.stoneMid))
        c.fillRect(x: b.x + b.w - 1, y: b.roofY, w: 1, h: hgt, wallSh.mixed(line, 0.5))
        // The pediment.
        let ph = max(4, b.w / 6)
        for j in 0..<ph {
            let inset = (b.w / 2 + 1) * j / ph
            let y = b.roofY - 1 - j
            c.fillRect(x: b.x - 1 + inset, y: y, w: b.w + 2 - inset * 2, h: 1, j == 0 ? trim : wall)
            c.plot(b.x - 1 + inset, y, trim); c.plot(b.x + b.w - inset, y, trim)
        }
        c.fillRect(x: b.x - 2, y: b.roofY, w: b.w + 4, h: 1, trimSh)
        // The bell-cote and its cross.
        let bw = 4, bh = max(8, L.floorH * 2 / 3)
        let top = L.bellY - 3
        c.fillRect(x: L.bellX - bw - 1, y: top, w: bw * 2 + 3, h: b.roofY - ph - top + 2, wall)
        c.fillRect(x: L.bellX - bw + 1, y: top + 2, w: bw * 2 - 1, h: bh, light.sky(4))
        c.fillRect(x: L.bellX - bw - 2, y: top, w: bw * 2 + 5, h: 1, trim)
        c.fillRect(x: L.bellX - bw, y: top - 1, w: bw * 2 + 1, h: 1, lit(RomeInk.roofs[0]))
        c.fillRect(x: L.bellX - 1, y: top - 2, w: 3, h: 1, lit(RomeInk.roofs[0]))
        c.fillRect(x: L.bellX, y: top - 7, w: 1, h: 5, line); c.fillRect(x: L.bellX - 1, y: top - 6, w: 3, h: 1, line)
        c.fillRect(x: L.bellX - bw - 1, y: top, w: 1, h: b.roofY - ph - top + 2, wallSh)
        // The clock's stone ring.
        let cr = L.clockR + 1
        c.fillDisc(center: Vec2(Double(L.clockX) + 0.5, Double(L.clockY) + 0.5), radius: Double(cr) + 0.6, trimSh)
        c.fillDisc(center: Vec2(Double(L.clockX) + 0.5, Double(L.clockY) + 0.5), radius: Double(cr) - 0.4, lit(0xF4EAD0))
        // The door, its little pediment, the steps.
        let dw = max(8, b.w / 4), dh = max(12, L.groundFloorH + L.floorH / 4), dx = b.x + (b.w - dw) / 2
        c.fillRect(x: dx - 2, y: L.groundY - dh - 2, w: dw + 4, h: dh + 2, trim)
        c.fillRect(x: dx, y: L.groundY - dh, w: dw, h: dh, wood)
        c.fillRect(x: dx + dw / 2, y: L.groundY - dh, w: 1, h: dh, woodD)
        for k in stride(from: 2, to: dh - 2, by: 4) { c.fillRect(x: dx + 1, y: L.groundY - dh + k, w: dw - 2, h: 1, woodD.mixed(wood, 0.5)) }
        for j in 0..<3 { c.fillRect(x: dx - 3 + j * 2, y: L.groundY - dh - 3 - j, w: dw + 6 - j * 4, h: 1, j == 0 ? trimSh : trim) }
        c.fillRect(x: dx - 5, y: L.groundY, w: dw + 10, h: 2, lit(RomeInk.stone))
        c.fillRect(x: dx - 7, y: L.groundY + 2, w: dw + 14, h: 2, lit(RomeInk.stoneMid))
        c.fillRect(x: dx - 7, y: L.groundY + 4, w: dw + 14, h: 1, shaded(RomeInk.stoneDark))
        // A round window over the door.
        if midY - (L.groundY - dh) < -6 {
            c.fillDisc(center: Vec2(Double(b.x + b.w / 2) + 0.5, Double(midY + 3 + (L.groundY - dh - midY) / 2)), radius: 2.6, shaded(RomeInk.glass))
        }
    }

    // MARK: The ivy wall

    func paintIvyWall(_ c: ColorCanvas) {
        let L = layout
        guard L.ruinsX < L.W else { return }
        let x0 = L.ruinsX, y0 = L.wallTopY
        let wall = lit(0xC09A70), wallD = shaded(0xA07850), course = lit(0xA87A52)
        let leaf = lit(RomeInk.leaf), leafD = shaded(RomeInk.leafDark), leafL = lit(RomeInk.leafLight)
        let wis = lit(RomeInk.wisteria), wisL = lit(RomeInk.wisteriaLight)
        // A big umbrella pine and a cypress stand behind it.
        let tx = min(L.W - 6, x0 + (L.W - x0) / 4), pineD = shaded(RomeInk.pineDark), pine = lit(RomeInk.pine)
        let th = max(14, L.floorH * 2), cw = max(15, L.floorH * 2) | 1
        c.fillRect(x: tx, y: y0 - th, w: 2, h: th, shaded(0x5A4030))
        c.plot(tx - 1, y0 - th, shaded(0x5A4030)); c.plot(tx + 2, y0 - th - 1, shaded(0x5A4030)); c.plot(tx - 2, y0 - th - 1, shaded(0x5A4030))
        for j in 0..<6 {
            let w = j == 0 ? cw - 6 : (j == 1 ? cw - 2 : (j == 5 ? cw - 4 : cw))
            for x in stride(from: tx + 1 - w / 2, to: tx + 1 + w / 2 + 1, by: 1) {
                let h = RomeHash.cell(x, j, L.seed)
                c.plot(x, y0 - th - 6 + j, j >= 4 ? pineD : (j == 0 || h % 4 == 0 ? pine.mixed(leafL, 0.25) : pine))
            }
        }
        for x in x0..<L.W {
            for y in y0..<L.groundY {
                let brick = (y - y0) % 3 == 0 || (x + ((y - y0) / 3) * 3) % 6 == 0
                var ink = brick ? course : wall
                if (y - y0) < eavePx - 1 { ink = wallD }
                // Ivy: thick at the top, thinning down the wall in tongues.
                let n = Noise.smooth(Double(x) * 0.16, Double(y) * 0.11, seed: UInt64(L.seed))
                let reach = Double(y - y0) / Double(max(1, L.groundY - y0))
                if n > 0.30 + reach * 0.42 {
                    let h = RomeHash.cell(x, y, L.seed) % 7
                    ink = h == 0 ? leafL : (h < 3 ? leafD : leaf)
                }
                c.plot(x, y, ink)
            }
        }
        // Wisteria hanging in clusters from the cap.
        var wx = x0 + 3
        while wx < L.W - 2 {
            let h = RomeHash.cell(wx, 9, L.seed)
            let len = 3 + Int(h % 6)
            for j in 0..<len { c.plot(wx + (j & 1), y0 + 1 + j, j % 3 == 0 ? wisL : wis); if j < len - 2 { c.plot(wx + 1 - (j & 1), y0 + 1 + j, wis) } }
            wx += 4 + Int(h >> 4 % 7)
        }
        c.fillRect(x: x0, y: y0 - 2, w: L.W - x0, h: 2, lit(RomeInk.roofs[0]))
        c.fillRect(x: x0, y: y0 - 2, w: L.W - x0, h: 1, lit(RomeInk.roofLight))
        c.fillRect(x: x0, y: y0, w: 1, h: L.groundY - y0, wallD)
    }

    // MARK: Windows

    /// Window `i` as it stands now: its surround, its glass (dark, or lit from inside), its shutters
    /// closed, ajar or flung open, a box of geraniums under some. It first repaints its own patch of wall.
    func paintWindow(_ c: ColorCanvas, _ i: Int) {
        let L = layout
        let w = L.windows[i]
        let b = L.front[w.building]
        var inShade = false
        if let top = castShadowTop(w.building, w.x + w.w / 2), top <= w.y + w.h / 2 { inShade = true }
        if w.y - b.roofY < eavePx { inShade = true }
        let wall = inShade ? shaded(b.wall) : lit(b.wall)
        let trim = inShade ? shaded(b.trim) : lit(b.trim)
        let sc = inShade ? shaded(b.shutter) : lit(b.shutter)
        let sd = shaded(b.shutter).mixed(.black, 0.15)
        let sw = max(2, w.w / 2 + 1)
        c.fillRect(x: w.x - 1 - sw, y: w.y - 1, w: w.w + 2 + sw * 2, h: w.h + 4, wall)
        c.fillRect(x: w.x - 1, y: w.y - 1, w: w.w + 2, h: w.h + 2, trim)
        c.fillRect(x: w.x - 2, y: w.y + w.h + 1, w: w.w + 4, h: 1, trim)
        let state = shutters[i]
        if windowLit[i], state != 0 {
            let warm = RGB(hex: w.seed & 4 == 0 ? 0xFFD070 : 0xF8B860)
            c.fillRect(x: w.x, y: w.y, w: w.w, h: w.h, warm)
            c.fillRect(x: w.x, y: w.y, w: w.w, h: 1, warm.mixed(RGB(hex: 0xA04A30), 0.5))
            if w.seed & 8 == 0 { c.fillRect(x: w.x, y: w.y + 1, w: 1, h: w.h - 1, RGB(hex: 0xD08A50)) }
        } else {
            c.fillRect(x: w.x, y: w.y, w: w.w, h: w.h, shaded(RomeInk.glass))
            if light.lamps < 0.5 { c.plot(w.x + w.w - 1, w.y, lit(0x6A8AA0)) }
        }
        if w.w >= 5, state != 0 { c.fillRect(x: w.x + w.w / 2, y: w.y, w: 1, h: w.h, trim.mixed(sd, 0.5)) }
        @inline(__always) func leaf(_ x: Int, _ lw: Int) {
            for j in 0..<w.h { c.fillRect(x: x, y: w.y + j, w: lw, h: 1, j & 1 == 0 ? sc : sd) }
        }
        switch state {
        case 0:
            leaf(w.x, w.w)
            c.fillRect(x: w.x + w.w / 2, y: w.y, w: 1, h: w.h, sd)
            if windowLit[i] { c.fillRect(x: w.x + 1, y: w.y + w.h / 2, w: max(1, w.w - 2), h: 1, RGB(hex: 0xE8A850)) }
        case 1:
            let lw = max(1, w.w / 3)
            leaf(w.x, lw); leaf(w.x + w.w - lw, lw)
        default:
            leaf(w.x - 1 - sw, sw); leaf(w.x + w.w + 1, sw)
        }
        if w.box {
            c.fillRect(x: w.x - 1, y: w.y + w.h + 2, w: w.w + 2, h: 1, lit(RomeInk.roofs[1]))
            let red = lit(w.seed & 16 == 0 ? 0xE03A3A : 0xF06890), green = lit(RomeInk.leaf)
            for k in 0..<(w.w + 2) { c.plot(w.x - 1 + k, w.y + w.h + 1, (k + Int(w.seed & 1)) % 2 == 0 ? red : green) }
            c.plot(w.x, w.y + w.h, green); c.plot(w.x + w.w - 1, w.y + w.h, red)
        }
    }
}
