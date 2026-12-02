import Foundation

// The bonsai's picture. Everything living is drawn on the 6×8 character grid, each cell nudged sideways
// by the wind at its height; the still things (the wall's glow, the table, the stand and its shadow, the
// pot) are drawn once into a backdrop. Back pads go behind the wood, front pads over it — each leaf's cell
// filled in the deep tone of its colour so a pad reads as a cloud, with dappled light drifting across;
// then snow lying on the wood, everything falling or lying on the ground, the visiting bird, the glint
// of a cut, and the shears at the pointer.

extension Bonsai {
    public func draw(into canvas: ColorCanvas) {
        guard canvas.width == size.width, canvas.height == size.height,
              let base = canvas.pixels.baseAddress else { return }
        if woodDirty { rasterWood() }
        if !backdropBuilt { buildBackdrop() }
        backdrop.withUnsafeBufferPointer { base.update(from: $0.baseAddress!, count: size.count) }
        let pen = BonsaiPen(px: base, w: size.width, h: size.height, font: font)
        for x in 0..<cols {
            swayCol[x] = Noise.wander(windT - Double(ox + x * Bonsai.cw + 3) * 0.006, seed: noiseSeed)
        }
        for y in 0..<rows {
            let h = (soilY - Double(oy + y * Bonsai.ch + 4)) / treeH
            swayRow[y] = h > 0 ? h * h.squareRoot() : 0
        }
        markAim()
        layLeaves()
        drawSoil(pen)
        drawLeaves(pen, back: true)
        drawWood(pen)
        drawLeaves(pen, back: false)
        drawSnowCaps(pen)
        drawMotes(pen)
        drawBird(pen)
        drawGlints(pen)
        drawShears(pen)
    }

    // MARK: Helpers

    /// The wind's push on cell (x, y), in whole pixels (for the draw pass, from this frame's tables).
    @inline(__always)
    func swayPx(_ x: Int, _ y: Int) -> Int {
        Int(((windBase + swayCol[x] * windAmp) * swayRow[y]).rounded())
    }

    /// The same push, worked out directly (for things that happen outside the draw pass).
    func swayAt(_ x: Int, _ y: Int) -> Double {
        sway(Double(ox + x * Bonsai.cw + 3), Double(oy + y * Bonsai.ch + 4)).rounded()
    }

    /// Mark in `out` every limb that a cut of limb `i` at node `n` would take with it.
    func markBeyond(_ i: Int, _ n: Int, _ out: inout [Bool]) {
        for k in 0..<Bonsai.maxLimbs { out[k] = false }
        guard i >= 0, i < Bonsai.maxLimbs, limbs[i].alive else { return }
        if n == 0 { out[i] = true }
        for k in 1..<Bonsai.maxLimbs where limbs[k].alive && limbs[k].parent == i && limbs[k].parentNode >= n {
            out[k] = true
        }
        for _ in 0..<3 {
            for k in 1..<Bonsai.maxLimbs where limbs[k].alive && !out[k] && limbs[k].parent >= 0 && out[limbs[k].parent] {
                out[k] = true
            }
        }
    }

    func markAim() {
        if let a = aim { markBeyond(a.limb, a.node, &aimMark) } else if aimMarked {
            for k in 0..<Bonsai.maxLimbs { aimMark[k] = false }
        }
        aimMarked = aim != nil
    }

    /// The aimed branch blinks, so it is plain what a click would take.
    var aimBlink: Bool { (time * 2.2).truncatingRemainder(dividingBy: 1) < 0.55 }

    @inline(__always)
    func isAimed(_ l: Int, _ node: Int) -> Bool {
        guard let a = aim else { return false }
        return aimMark[l] || (l == a.limb && node >= a.node)
    }

    /// The line of code on the trunk's text row `T`, at cell column `x`, set against the trunk's left edge
    /// in grid row `anchorRow` and indented as code is.
    @inline(__always)
    func trunkChar(_ T: Int, x: Int, anchorRow: Int) -> UInt8 {
        guard rows > 0 else { return 32 }
        let r = clamp(anchorRow, 0, rows - 1)
        var a = Int(rowAnchor[r])
        if a < 0 { a = Int(rowAnchor[clamp(r - 1, 0, rows - 1)]) }
        guard a >= 0 else { return 32 }
        let n = BonsaiSource.lines.count
        let line = BonsaiSource.bytes[bonsaiMod(T + limbs[0].lineBase, n)]
        let k = x - a - Int(bonsaiHash(T, 3) % 3)
        return k >= 0 && k < line.count ? line[k] : 32
    }

    /// The character of code along branch `l` at node `node`: the stream slides outward.
    @inline(__always)
    func branchChar(_ l: Int, node: Int) -> UInt8 {
        let s = BonsaiSource.stream
        let idx = limbs[l].lineBase + Int((Double(node) * Bonsai.ds / Double(Bonsai.cw) - flow).rounded(.down))
        return s[bonsaiMod(idx, s.count)]
    }

    /// How a cell of wood is drawn now (its glyph and colour): what falls when it is cut.
    func woodLook(_ ci: Int) -> (UInt8, UInt32) {
        let shade = Int(cellShade[ci])
        let l = Int(cellLimb[ci])
        if shade == 0 {
            let x = ci % cols, y = ci / cols
            if l == 0 {
                let T = y + Int((sap).rounded(.down))
                return (trunkChar(T, x: x, anchorRow: y), codeColor(T))
            }
            return (branchChar(l, node: Int(cellNode[ci])), BonsaiPalette.code[0])
        }
        return (cellGlyph[ci], BonsaiPalette.bark[shade])
    }

    /// Code rows in amber, every few a little brighter, and a slow pulse of sap climbing faster than the text.
    @inline(__always)
    func codeColor(_ T: Int) -> UInt32 {
        let pulse = Int((time * 0.55).rounded(.down))
        if bonsaiMod(T * 5 - pulse, 23) == 0 { return BonsaiPalette.code[2] }
        return bonsaiHash(T, 11) % 5 == 0 ? BonsaiPalette.code[1] : BonsaiPalette.code[0]
    }

    // MARK: Leaves

    func layLeaves() {
        for i in 0..<leafFront.count {
            leafFront[i] = -1
            leafBack[i] = -1
        }
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive && limbs[i].leafCount > 0 && limbs[i].nodes.count >= 3 {
            let c = padCell(i)
            let base = i * Bonsai.leavesPerPad
            let back = limbs[i].back
            for k in 0..<limbs[i].leafCount where leaves[base + k].on {
                let x = c.x + Int(leaves[base + k].dx), y = c.y + Int(leaves[base + k].dy)
                guard x >= 0, x < cols, y >= 0, y < soilRow else { continue }
                if back { leafBack[y * cols + x] = Int32(base + k) } else { leafFront[y * cols + x] = Int32(base + k) }
            }
        }
    }

    func drawLeaves(_ pen: BonsaiPen, back: Bool) {
        let layerArray = back ? leafBack : leafFront
        layerArray.withUnsafeBufferPointer { layer in
            drawLeaves(pen, back: back, layer: layer)
        }
    }

    private func drawLeaves(_ pen: BonsaiPen, back: Bool, layer: UnsafeBufferPointer<Int32>) {
        for y in 0..<min(rows, soilRow) {
            for x in 0..<cols {
                let ci = y * cols + x
                let li = Int(layer[ci])
                guard li >= 0 else { continue }
                if back, cellLimb[ci] >= 0 || leafFront[ci] >= 0 { continue }
                let l = leaves[li]
                let limb = li / Bonsai.leavesPerPad
                // Dappled light drifts across the crown: a leaf is at its brightest only while a patch of it
                // passes, and a little darker in the gaps between.
                let d = Noise.smooth(Double(x) * 0.21 + time * 0.06, Double(y) * 0.5 - time * 0.025, seed: noiseSeed &+ 41)
                var level = max(1, leafLevel(l, back: back)) + (d > 0.6 ? -1 : d < 0.33 ? 1 : 0)
                level = clamp(level, 0, 3)
                let aimed = isAimed(limb, Int.max)
                if aimed { level = aimBlink ? 0 : max(0, level - 1) }
                let px = ox + x * Bonsai.cw + swayPx(x, y), py = oy + y * Bonsai.ch
                // The pad's body: each leaf's cell in the deepest tone of its colour, so a pad reads as a cloud;
                // the rim's cells halfway to the dark, so its edge is soft and ragged rather than stepped.
                let inner = x > 0 && x < cols - 1 && y > 0 && layer[ci - 1] >= 0 && layer[ci + 1] >= 0
                    && layer[ci - cols] >= 0 && layer[ci + cols] >= 0
                // What the shears would take blinks a step brighter, its cells and all.
                let body = aimed && aimBlink ? 2 : inner ? 3 : 4
                pen.fill(px, py, Bonsai.cw, Bonsai.ch, leafColor(l, level: body))
                // Each leaf sits a pixel off the grid its own way, so a pad never reads as lines of text.
                let jx = Int((l.hash >> 24) % 3) - 1, jy = Int((l.hash >> 26) % 3) - 1
                pen.glyph(leafGlyph(l), px + jx, py + jy, leafColor(l, level: min(level, 2)))
            }
        }
    }

    // MARK: Wood

    func drawWood(_ pen: BonsaiPen) {
        let sapPx = sap * Double(Bonsai.ch)
        let k = Int((sapPx / Double(Bonsai.ch)).rounded(.down))
        let f = Int(sapPx.rounded(.down)) - k * Bonsai.ch
        for c in woodCells {
            let ci = Int(c)
            if leafFront[ci] >= 0 { continue }
            let x = ci % cols, y = ci / cols
            let l = Int(cellLimb[ci])
            let node = Int(cellNode[ci])
            let px = ox + x * Bonsai.cw + swayPx(x, y), py = oy + y * Bonsai.ch
            let shade = Int(cellShade[ci])
            if shade == 0 {
                if l == 0 {
                    let T = y + k
                    pen.glyphRows(trunkChar(T, x: x, anchorRow: y), px, py - f, from: f, to: 8, codeColor(T))
                    if f > 0 {
                        pen.glyphRows(trunkChar(T + 1, x: x, anchorRow: y + 1), px, py + Bonsai.ch - f, from: 0, to: f,
                                      codeColor(T + 1))
                    }
                } else {
                    pen.glyph(branchChar(l, node: node), px, py, isAimed(l, node) ? BonsaiPalette.bark[6] : BonsaiPalette.code[0])
                }
            } else {
                var col = BonsaiPalette.bark[shade]
                if limbs[l].scar, node >= limbs[l].nodes.count - 2 { col = BonsaiPalette.bark[5] }
                if isAimed(l, node) { col = BonsaiPalette.bark[6] }
                pen.glyph(cellGlyph[ci], px, py, col)
            }
        }
    }

    /// Snow lying along the tops of the level wood, as much as has settled.
    func drawSnowCaps(_ pen: BonsaiPen) {
        guard snowCover > 0.02 else { return }
        for c in woodCells {
            let ci = Int(c)
            let x = ci % cols, y = ci / cols
            guard y > 0, y < soilRow, cellLimb[ci - cols] < 0, leafFront[ci] < 0, leafFront[ci - cols] < 0 else { continue }
            let g = cellGlyph[ci]
            guard cellShade[ci] != 0, g == Bonsai.tilde || g == Bonsai.under else { continue }
            let h = bonsaiHash(ci, 4242)
            guard Double(h & 0xFF) / 255 < snowCover else { continue }
            let px = ox + x * Bonsai.cw + swayPx(x, y), py = oy + y * Bonsai.ch
            // A crystal now and then catches the light.
            let glitter = bonsaiHash(ci, Int(time * 1.3)) % 9 == 0
            let col = glitter ? BonsaiPalette.snow[0] : BonsaiPalette.snow[(h >> 9) & 1 == 0 ? 1 : 2]
            pen.glyph(Bonsai.under, px, g == Bonsai.tilde ? py - 7 : py - 1, col)
        }
    }

    // MARK: The soil, the motes, the glints, the shears

    static let soilGlyphs: [UInt8] = Array(".,:;'`.,".utf8)

    func drawSoil(_ pen: BonsaiPen) {
        let y = soilRow
        let x0 = max(0, potL + 1), x1 = min(cols - 1, potR - 1)
        guard y >= 0, y < rows, x0 <= x1 else { return }
        for x in x0...x1 {
            let ci = y * cols + x
            if cellLimb[ci] >= 0 { continue }
            let h = bonsaiHash(x, 977)
            let px = ox + x * Bonsai.cw, py = oy + y * Bonsai.ch - 4
            // Surface roots run out over the soil from the trunk's foot, thinning as they go.
            if footL >= 0 {
                let outL = footL - x, outR = x - footR
                if (outL >= 0 && outL <= rootL) || (outR >= 0 && outR <= rootR) {
                    let out = max(outL, outR), reach = outL >= 0 ? rootL : rootR
                    let g = out == reach ? UInt8(ascii: ".") : out >= reach - 1 && h & 1 == 0 ? Bonsai.tilde : Bonsai.under
                    pen.glyph(g, px, py + (g == Bonsai.tilde ? 4 : 0), BonsaiPalette.bark[outL >= 0 ? (out <= 1 ? 3 : 2) : 1])
                    continue
                }
            }
            if snowCover > 0.02, Double(h & 0xFF) / 255 < snowCover * 1.2 {
                let glitter = bonsaiHash(x, Int(time * 1.1)) % 11 == 0
                pen.glyph(Bonsai.under, px, py, glitter ? BonsaiPalette.snow[0] : BonsaiPalette.snow[2])
                continue
            }
            let k = Int(time * 0.06 + Double((h >> 8) & 0xFF) / 40)
            // `truncatingIfNeeded`: a UInt32 hash past Int32.max must not trap where Int is 32 bits (VX-1099);
            // bonsaiHash reads only the low 32 bits, so the Mac's value is unchanged.
            let g = Bonsai.soilGlyphs[Int(bonsaiHash(Int(truncatingIfNeeded: h), k) % UInt32(Bonsai.soilGlyphs.count))]
            let moss = (h >> 3) % 3 == 0
            let col = moss ? BonsaiPalette.soil[(h >> 5) & 1 == 0 ? 3 : 4] : BonsaiPalette.soil[(h >> 5) & 1 == 0 ? 1 : 2]
            pen.glyph(moss ? UInt8(ascii: "\"") : g, px, py, col)
        }
    }

    func drawMotes(_ pen: BonsaiPen) {
        for i in 0..<moteCount {
            let m = motes[i]
            var col = m.color
            if m.resting, m.life < 12 {
                // It fades into the ground in three steps.
                let t = 1 - m.life / 12
                let step = Float(Int(t * 3)) / 3
                let ground = m.y > Float(oy + tableRow * Bonsai.ch) ? BonsaiPalette.table[1] : BonsaiPalette.soil[0]
                col = RGB(packed: col).mixed(RGB(packed: ground), step * 0.85).packed
            }
            pen.glyph(m.glyph, Int(m.x.rounded(.down)), Int(m.y.rounded(.down)), col)
        }
    }

    func drawGlints(_ pen: BonsaiPen) {
        for g in glints where g.age < 0.9 {
            let x = Int(g.x.rounded()) - 2, y = Int(g.y.rounded()) - 4
            if g.age < 0.2 { pen.glyph(UInt8(ascii: "*"), x, y, BonsaiPalette.steel[3]) }
            else if g.age < 0.5 { pen.glyph(UInt8(ascii: "+"), x, y, BonsaiPalette.steel[2]) }
            else { pen.glyph(UInt8(ascii: "."), x, y - 2, BonsaiPalette.steel[1]) }
        }
    }

    /// The shears, drawn as `8<`: the blades open toward the branch they would cut, the jaw at the pointer,
    /// a glint running along them; snapped shut (`8=`) for a moment after a click.
    func drawShears(_ pen: BonsaiPen) {
        guard let p = pointer else { return }
        let x = Int(p.x.rounded()), y = Int(p.y.rounded())
        var left = false
        if let a = aim, a.limb >= 0, a.node < limbs[a.limb].nodes.count {
            let q = limbs[a.limb].nodes[a.node]
            left = q.x < p.x - 2
            // Where the blades would close: a small x, blinking.
            if aimBlink {
                let cx = Int(((q.x - Double(ox)) / Double(Bonsai.cw)).rounded(.down)), cy = Int(((q.y - Double(oy)) / Double(Bonsai.ch)).rounded(.down))
                let s = cx >= 0 && cx < cols && cy >= 0 && cy < rows ? swayPx(cx, cy) : 0
                pen.glyph(UInt8(ascii: "x"), Int(q.x.rounded()) - 2 + s, Int(q.y.rounded()) - 5, BonsaiPalette.steel[2])
            }
        }
        let shut = snip > 0
        let blade: UInt8 = shut ? UInt8(ascii: "=") : (left ? UInt8(ascii: ">") : UInt8(ascii: "<"))
        let glint = (time * 0.7).truncatingRemainder(dividingBy: 1) < 0.12
        let bladeCol = glint ? BonsaiPalette.steel[3] : BonsaiPalette.steel[2]
        if left {
            pen.glyph(blade, x - 1, y - 3, bladeCol)
            pen.glyph(UInt8(ascii: "8"), x + 5, y - 3, BonsaiPalette.steel[1])
        } else {
            pen.glyph(UInt8(ascii: "8"), x - 9, y - 3, BonsaiPalette.steel[1])
            pen.glyph(blade, x - 3, y - 3, bladeCol)
        }
    }

    // MARK: The backdrop

    /// The still part of the picture: a dark wall with a soft glow behind the crown, the table, the
    /// stand and the glazed pot. Banded and dithered, nothing over half bright.
    func buildBackdrop() {
        backdropBuilt = true
        let w = size.width, h = size.height
        let tableTop = oy + tableRow * Bonsai.ch
        let gx = W * 0.5, gy = soilY - treeH * 0.55
        let gr = H * 0.62
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                if y >= tableTop {
                    let d = Double(y - tableTop) / Double(max(1, h - tableTop))
                    let v = (1 - d) * 2.2 + Double(Dither.bayer4[((y & 3) << 2) | (x & 3)]) * 0.9
                    backdrop[i] = BonsaiPalette.table[y == tableTop ? 3 : min(2, max(0, Int(v)))]
                    continue
                }
                let dx = (Double(x) - gx) / gr, dy = (Double(y) - gy) / (gr * 0.8)
                let r = (dx * dx + dy * dy).squareRoot()
                let v = (1 - r) * 3.6 + Double(Dither.bayer4[((y & 3) << 2) | (x & 3)]) - 0.5
                backdrop[i] = BonsaiPalette.wall[clamp(Int(v), 0, 3)]
            }
        }
        // Grain on the table: a few dim strokes.
        backdrop.withUnsafeMutableBufferPointer { buf in
            let pen = BonsaiPen(px: buf.baseAddress!, w: w, h: h, font: font)
            for k in 0..<24 {
                let hh = bonsaiHash(k, 31)
                let gy = tableTop + 4 + Int(hh % UInt32(max(1, h - tableTop - 6)))
                let gx = Int((hh >> 8) % UInt32(max(1, w)))
                let len = 2 + Int((hh >> 20) % 5)
                for j in 0..<len {
                    pen.glyph((hh >> 4) & 1 == 0 ? UInt8(ascii: "_") : UInt8(ascii: "~"), gx + j * Bonsai.cw, gy - 6,
                              BonsaiPalette.table[2])
                }
            }
            drawStand(pen)
            drawPot(pen)
        }
    }

    func drawStand(_ pen: BonsaiPen) {
        let x0 = ox + slabL * Bonsai.cw, x1 = ox + (slabR + 1) * Bonsai.cw
        let top = oy + slabRow * Bonsai.ch
        // Its shadow on the table: a few rows darker, dithered out at the ends.
        let tableTop = oy + tableRow * Bonsai.ch
        let ya = max(0, tableTop), yb = min(size.height, tableTop + 5)
        let xa = max(0, x0 - 4), xb = min(size.width, x1 + 6)
        for yy in ya..<max(ya, yb) {
            for xx in xa..<max(xa, xb) {
                let edge = min(xx - (x0 - 4), (x1 + 6) - xx)
                let b = Double(Dither.bayer4[((yy & 3) << 2) | (xx & 3)])
                if Double(edge) / 10 + Double(tableTop + 5 - yy) / 6 > b + 0.4 { pen.plot(xx, yy, BonsaiPalette.table[0]) }
            }
        }
        pen.fill(x0, top, x1 - x0, 7, BonsaiPalette.stand[2])
        pen.fill(x0, top, x1 - x0, 1, BonsaiPalette.stand[3])
        pen.fill(x0, top + 6, x1 - x0, 1, BonsaiPalette.stand[0])
        for c in slabL...slabR where bonsaiHash(c, 55) % 3 == 0 {
            pen.glyph(UInt8(ascii: "-"), ox + c * Bonsai.cw, top - 1, BonsaiPalette.stand[1])
        }
        // Two short feet down to the table.
        for fx in [x0 + 6, x1 - 12] {
            pen.fill(fx, top + 7, 6, tableTop - top - 7, BonsaiPalette.stand[1])
            pen.fill(fx, top + 7, 1, tableTop - top - 7, BonsaiPalette.stand[2])
        }
    }

    /// A shallow glazed pot: a lip, a body banded in its glaze (a light band under the lip, deep at the
    /// foot), the outline in characters, a band of ~ painted round it, and two feet.
    func drawPot(_ pen: BonsaiPen) {
        let gz = BonsaiPalette.glazes[glaze]
        let x0 = ox + potL * Bonsai.cw, x1 = ox + (potR + 1) * Bonsai.cw
        let lipTop = Int(soilY) + 2
        let bodyTop = lipTop + 3
        let bodyBottom = oy + (slabRow * Bonsai.ch) - 5
        // The soil in the pot, under its surface glyphs.
        pen.fill(x0 + 2, Int(soilY) - 1, x1 - x0 - 4, lipTop - Int(soilY) + 1, BonsaiPalette.soil[0])
        // The lip, a little proud of the body.
        pen.fill(x0 - 2, lipTop, x1 - x0 + 4, 3, gz[2])
        pen.fill(x0 - 2, lipTop + 2, x1 - x0 + 4, 1, gz[1])
        let bodyH = max(4, bodyBottom - bodyTop)
        for yy in 0..<bodyH {
            let t = Double(yy) / Double(bodyH)
            let inset = Int((t * t * 5).rounded())
            let row = bodyTop + yy
            for xx in (x0 + inset)..<(x1 - inset) {
                let b = Double(Dither.bayer4[((row & 3) << 2) | (xx & 3)])
                let v = t < 0.22 ? 2.0 - (t / 0.22) + b * 0.6 : 1.0 - (t - 0.22) * 1.6 + b * 0.8
                pen.plot(xx, row, gz[clamp(Int(v), 0, 2)])
            }
        }
        // The outline and a painted band, in characters.
        let bandY = bodyTop + bodyH / 2 - 3
        pen.fill(x0 + 4, bandY, x1 - x0 - 8, 5, gz[0])
        for c in (potL + 1)...(potR - 1) {
            pen.glyph(Bonsai.tilde, ox + c * Bonsai.cw, bandY + 1, gz[2])
        }
        pen.glyph(Bonsai.backslash, x0 - 1, bodyTop, gz[2])
        pen.glyph(Bonsai.slash, x1 - 5, bodyTop, gz[2])
        for c in potL...potR {
            pen.glyph(Bonsai.under, ox + c * Bonsai.cw, bodyBottom - 7, gz[0])
        }
        // Feet.
        let tableTop = oy + slabRow * Bonsai.ch
        for fx in [x0 + 8, x1 - 16] {
            pen.fill(fx, bodyBottom, 8, tableTop - bodyBottom, gz[0])
            pen.fill(fx, bodyBottom, 8, 1, gz[1])
        }
    }
}
