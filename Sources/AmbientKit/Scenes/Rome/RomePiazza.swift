import Foundation

// The near layer, painted into the cached town: the sampietrini (small dark cobbles, their rows growing
// towards the window we look from), the shade that crosses them, and the piazza's furniture — the
// fountain's stone, the nasone, a bench, the newsstand, the café's tables and umbrellas, the lamp posts,
// and the fenced patch of ruins with its broken column.

extension RomeScene {
    /// The row below which the cobbles lie in the shade of the houses behind us, at column `x`.
    @inline(__always) func groundShadeLine(_ x: Int) -> Int {
        groundShadeY + (x * groundShadeSlope) / 16
    }

    func paintGround(_ c: ColorCanvas) {
        let L = layout
        let lit0 = lit(RomeInk.cobble), lit1 = lit(RomeInk.cobbleLight), lit2 = lit(RomeInk.cobbleDark)
        let sh0 = shaded(RomeInk.cobble), sh1 = shaded(RomeInk.cobbleLight), sh2 = shaded(RomeInk.cobbleDark)
        let joint = lit(0x5A554E), jointSh = shaded(0x5A554E)
        let gh = max(1, L.groundH)
        var rowTop = L.groundY, row = 0
        while rowTop < L.H {
            let d = rowTop - L.groundY
            let rh = 2 + d * 3 / gh, cw = 3 + d * 4 / gh
            for y in rowTop..<min(L.H, rowTop + rh) {
                let base = y * L.W
                for x in 0..<L.W {
                    let inShade = y > groundShadeLine(x)
                    let cell = (x + row * 2) / cw
                    let isJoint = y == rowTop || (x + row * 2) % cw == 0
                    let h = RomeHash.cell(cell, row, L.seed) % 9
                    let k = h < 5 ? 0 : (h < 7 ? 1 : 2)
                    c.pixels[base + x] = (isJoint ? (inShade ? jointSh : joint) : (inShade ? (k == 0 ? sh0 : (k == 1 ? sh1 : sh2)) : (k == 0 ? lit0 : (k == 1 ? lit1 : lit2)))).packed
                }
            }
            rowTop += rh
            row += 1
        }
        // The pavement at the foot of the houses.
        c.fillRect(x: 0, y: L.groundY, w: L.W, h: 2, lit(RomeInk.stoneMid))
        c.fillRect(x: 0, y: L.groundY + 2, w: L.W, h: 1, shaded(RomeInk.stoneDark))
    }

    func paintFurniture(_ c: ColorCanvas) {
        let L = layout
        let stone = lit(RomeInk.stone), stoneM = lit(RomeInk.stoneMid), stoneD = shaded(RomeInk.stoneDark)
        let line = shaded(RomeInk.outline)
        let iron = shaded(RomeInk.iron).mixed(lit(RomeInk.iron), 0.5)
        let wood = lit(RomeInk.wood), woodD = shaded(RomeInk.woodDark)

        // The ruins: a fenced patch of earth and grass, a standing broken column, drums and a brick stub.
        if L.ruinsX < L.W - 6 {
            let x0 = L.ruinsX + 2, y0 = L.groundY + max(6, L.groundH * 9 / 50), y1 = min(L.H - 1, L.groundY + max(14, L.groundH * 27 / 50))
            let earth = lit(0x9A8458), grass = lit(0x6E8A48), grassD = shaded(0x4A6A38)
            for y in y0..<y1 {
                for x in x0..<L.W {
                    let h = RomeHash.cell(x / 2, y, L.seed &+ 5) % 11
                    c.plot(x, y, h < 4 ? grass : (h < 6 ? grassD : earth))
                }
            }
            // The column.
            let cx = L.columnX, cy = min(y1 - 2, L.columnY), chh = max(12, L.floorH * 5 / 4)
            for j in 0..<chh {
                let y = cy - j
                let jag = j >= chh - 3 ? Int(RomeHash.cell(j, 1, L.seed) % 3) : 0
                c.fillRect(x: cx - 3 + (j == chh - 1 ? jag : 0), y: y, w: 7 - jag, h: 1, stone)
                c.plot(cx - 3, y, stoneD); c.plot(cx - 1, y, stoneM); c.plot(cx + 1, y, stoneM); c.plot(cx + 3, y, stoneD)
            }
            c.fillRect(x: cx - 5, y: cy, w: 11, h: 2, stoneM); c.fillRect(x: cx - 5, y: cy + 2, w: 11, h: 1, stoneD)
            // Fallen drums and a block.
            let dx = cx - 16
            if dx > x0 {
                c.fillRect(x: dx, y: cy - 3, w: 8, h: 5, stone); c.fillRect(x: dx, y: cy + 1, w: 8, h: 1, stoneD)
                c.fillRect(x: dx + 2, y: cy - 3, w: 1, h: 5, stoneM); c.fillRect(x: dx + 5, y: cy - 3, w: 1, h: 5, stoneM)
                c.fillRect(x: dx, y: cy - 3, w: 1, h: 5, stoneD)
            }
            if cx + 10 < L.W {
                let bx = cx + 9
                for j in 0..<6 { c.fillRect(x: bx + (j > 3 ? 2 : 0), y: cy - j, w: max(3, 10 - j), h: 1, j & 1 == 0 ? lit(0xB8643C) : lit(0xC87A4A)) }
                c.fillRect(x: bx, y: cy + 1, w: 10, h: 1, stoneD)
            }
            // The railing in front.
            for x in stride(from: x0 - 1, to: L.W, by: 1) {
                if (x - x0) % 4 == 0 { c.fillRect(x: x, y: y1 - 6, w: 1, h: 6, iron) }
                c.plot(x, y1 - 5, iron)
            }
            c.fillRect(x: x0 - 1, y: y0, w: 1, h: y1 - y0, iron)
        }

        paintFountain(c)

        // The nasone: a cast-iron drinking fountain, its spout always running.
        let nx = L.nasoneX, ny = L.nasoneY
        c.fillRect(x: nx - 1, y: ny - 9, w: 4, h: 9, iron); c.fillRect(x: nx - 1, y: ny - 9, w: 1, h: 9, lit(0x5A5E60))
        c.fillRect(x: nx - 2, y: ny - 10, w: 6, h: 1, iron); c.fillRect(x: nx, y: ny - 11, w: 2, h: 1, iron)
        c.fillRect(x: nx - 2, y: ny, w: 6, h: 1, line)
        c.fillRect(x: nx + 3, y: ny - 6, w: 3, h: 1, iron); c.plot(nx + 5, ny - 5, iron)
        c.fillRect(x: nx + 3, y: ny + 1, w: 5, h: 2, shaded(RomeInk.stoneDark))

        // The bench.
        let bx = L.benchX, bby = L.benchY
        c.fillRect(x: bx, y: bby - 8, w: 16, h: 1, wood); c.fillRect(x: bx, y: bby - 6, w: 16, h: 1, wood)
        c.fillRect(x: bx - 1, y: bby - 4, w: 18, h: 2, wood); c.fillRect(x: bx - 1, y: bby - 2, w: 18, h: 1, woodD)
        c.fillRect(x: bx, y: bby - 8, w: 1, h: 8, iron); c.fillRect(x: bx + 15, y: bby - 8, w: 1, h: 8, iron)

        // The newsstand: a green kiosk hung with papers.
        let kx = L.kioskX, ky = L.kioskY
        let green = lit(0x2F5A40), greenD = shaded(0x1E3A2A)
        c.fillRect(x: kx, y: ky - 18, w: 20, h: 18, green); c.fillRect(x: kx + 19, y: ky - 18, w: 1, h: 18, greenD)
        c.fillRect(x: kx, y: ky - 1, w: 20, h: 1, line)
        for j in 0..<4 { c.fillRect(x: kx - 2 + j * 2, y: ky - 19 - j, w: 24 - j * 4, h: 1, j == 0 ? greenD : green) }
        c.fillRect(x: kx + 2, y: ky - 15, w: 16, h: 9, light.lamps > 0.5 ? RGB(hex: 0xE8B060) : shaded(0x3A3028))
        let papers: [UInt32] = [0xF0EAD8, 0xE04A3A, 0x4A8AD0, 0xF0D040, 0xF0EAD8, 0x6AB05A]
        for k in 0..<5 {
            c.fillRect(x: kx + 3 + k * 3, y: ky - 14, w: 2, h: 3, lit(papers[k % papers.count]))
            c.fillRect(x: kx + 3 + k * 3, y: ky - 10, w: 2, h: 3, lit(papers[(k + 2) % papers.count]))
        }
        c.fillRect(x: kx + 2, y: ky - 5, w: 16, h: 1, greenD)

        paintTables(c)

        // The lamp posts and the wall lanterns (their light is drawn each frame).
        for l in L.lamps {
            if l.post {
                c.fillRect(x: l.x, y: l.y + 3, w: 1, h: l.footY - l.y - 3, iron)
                c.fillRect(x: l.x - 1, y: l.footY - 2, w: 3, h: 2, iron)
                c.fillRect(x: l.x - 2, y: l.y - 2, w: 5, h: 1, iron); c.plot(l.x, l.y - 3, iron)
                c.fillRect(x: l.x - 1, y: l.y - 1, w: 3, h: 4, shaded(0x6A7078)); c.fillRect(x: l.x - 2, y: l.y + 3, w: 5, h: 1, iron)
            } else {
                c.fillRect(x: l.x, y: l.y - 3, w: 3, h: 1, iron)
                c.fillRect(x: l.x + 2, y: l.y - 2, w: 3, h: 4, shaded(0x6A7078)); c.fillRect(x: l.x + 1, y: l.y - 3, w: 5, h: 1, iron)
                c.plot(l.x + 3, l.y + 2, iron)
            }
        }
    }

    /// The fountain's stone (painted into the town, and again each frame over whoever walks behind it).
    func paintFountain(_ c: ColorCanvas) {
        let L = layout
        let inShade = L.fountainY > groundShadeLine(L.fountainX)
        let stone = inShade ? shaded(RomeInk.stone) : lit(RomeInk.stone), stoneM = inShade ? shaded(RomeInk.stoneMid) : lit(RomeInk.stoneMid)
        let stoneD = shaded(RomeInk.stoneDark)
        let line = shaded(RomeInk.outline)
        // The fountain's stone: a round basin, a stem, an upper bowl, a finial.
        let fx = L.fountainX, fy = L.fountainY, rx = L.fountainRX, ry = L.fountainRY
        let wallH = max(4, ry)
        for dx in -rx...rx {
            let e = (1 - Double(dx * dx) / Double(rx * rx)).squareRoot()
            let half = Int((Double(ry) * e).rounded())
            let x = fx + dx
            // The rim's far side, the water, the near wall.
            c.fillRect(x: x, y: fy - half - 1, w: 1, h: 2, stoneM)
            c.fillRect(x: x, y: fy + half, w: 1, h: wallH, abs(dx) > rx * 3 / 4 ? stoneD : stoneM)
            c.plot(x, fy + half, stone)
            c.plot(x, fy + half + wallH - 1, line)
            if dx % 6 == 0, abs(dx) < rx - 2 { c.fillRect(x: x, y: fy + half + 1, w: 1, h: wallH - 2, stoneD) }
        }
        c.fillRect(x: fx - rx - 1, y: fy - 1, w: 1, h: wallH + 1, line); c.fillRect(x: fx + rx + 1, y: fy - 1, w: 1, h: wallH + 1, line)
        let stemH = max(8, rx / 2), bowlRX = max(5, rx * 2 / 5)
        c.fillRect(x: fx - 3, y: fy - 3, w: 7, h: 4, stoneM); c.fillRect(x: fx - 4, y: fy, w: 9, h: 1, stoneD)
        c.fillRect(x: fx - 1, y: fy - stemH, w: 3, h: stemH - 2, stone); c.fillRect(x: fx + 1, y: fy - stemH, w: 1, h: stemH - 2, stoneD)
        c.fillRect(x: fx - 2, y: fy - stemH / 2 - 1, w: 5, h: 2, stoneM)
        let by = fy - stemH
        c.fillRect(x: fx - bowlRX, y: by - 2, w: bowlRX * 2 + 1, h: 1, stone)
        c.fillRect(x: fx - bowlRX + 1, y: by - 1, w: bowlRX * 2 - 1, h: 1, stoneM)
        c.fillRect(x: fx - bowlRX + 3, y: by, w: max(1, bowlRX * 2 - 5), h: 1, stoneD)
        c.fillRect(x: fx - 1, y: by - 7, w: 3, h: 5, stone); c.fillRect(x: fx + 1, y: by - 7, w: 1, h: 5, stoneD)
        c.fillRect(x: fx - 2, y: by - 8, w: 5, h: 1, stoneM); c.plot(fx, by - 9, stone)
    }

    /// The café's tables and umbrellas (painted into the town, and again each frame over whoever passes
    /// behind them).
    func paintTables(_ c: ColorCanvas) {
        let L = layout
        let stone = lit(RomeInk.stone), stoneD = shaded(RomeInk.stoneDark)
        let line = shaded(RomeInk.outline)
        let iron = shaded(RomeInk.iron).mixed(lit(RomeInk.iron), 0.5)
        let wood = lit(RomeInk.wood), woodD = shaded(RomeInk.woodDark)
        // The café's tables: an umbrella over each, two chairs.
        for (k, t) in L.tables.enumerated() {
            let canopy = k & 1 == 0 ? lit(0xF0E6D0) : lit(0xE8D8B0), stripe = k & 1 == 0 ? lit(0xC84838) : lit(0x3E7A4A)
            c.fillRect(x: t.x + 6, y: t.y - 17, w: 1, h: 17, iron)
            for j in 0..<5 {
                let hw = 2 + j * 2
                for x in (t.x + 6 - hw)...(t.x + 6 + hw) {
                    c.plot(x, t.y - 21 + j, abs(x - t.x - 6) % 4 < 2 ? canopy : stripe)
                }
            }
            c.fillRect(x: t.x - 4, y: t.y - 16, w: 21, h: 1, line)
            c.fillRect(x: t.x + 3, y: t.y - 6, w: 7, h: 1, stone); c.fillRect(x: t.x + 3, y: t.y - 5, w: 7, h: 1, stoneD)
            c.fillRect(x: t.x + 5, y: t.y - 1, w: 3, h: 1, iron)
            // Chairs.
            c.fillRect(x: t.x, y: t.y - 8, w: 1, h: 8, woodD); c.fillRect(x: t.x, y: t.y - 4, w: 3, h: 1, wood); c.plot(t.x + 2, t.y - 1, woodD); c.plot(t.x + 2, t.y - 2, woodD); c.plot(t.x + 2, t.y - 3, woodD)
            c.fillRect(x: t.x + 12, y: t.y - 8, w: 1, h: 8, woodD); c.fillRect(x: t.x + 10, y: t.y - 4, w: 3, h: 1, wood); c.plot(t.x + 10, t.y - 1, woodD); c.plot(t.x + 10, t.y - 2, woodD); c.plot(t.x + 10, t.y - 3, woodD)
        }
    }
}
