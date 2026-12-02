import Foundation

// The nearest layer, drawn each frame over everything in the piazza: our own window. We look out from a
// first floor, so the ends of its stone sill stand at the two bottom corners with pots of geraniums on
// them (and basil), stirring in the air; in the morning a cup of espresso steams there. The traffic
// and the people pass behind it. And, a little further off, the trattoria's tables, carried out at dusk
// and filled through the evening.

extension RomeScene {
    /// Where the sill's two ends reach: the left end runs from the edge to `left`; the right from `right`
    /// to the edge (on a narrow canvas there is no right end: `right == W`).
    func sillEnds() -> (left: Int, right: Int) {
        let W = layout.W
        let left = clamp(W * 12 / 100, 22, 70)
        let right = W >= 300 ? W - clamp(W * 10 / 100, 24, 60) : W
        return (left, max(left, right))
    }

    func drawSill(_ c: ColorCanvas) {
        let L = layout
        let top = L.H - 4
        let ends = sillEnds()
        // Our side of the street: in the sun until the piazza's shade reaches the window, then in shade;
        // at night the room behind us lights it a little.
        var l = actorLight(L.W / 2, L.H - 1)
        l.warm = max(l.warm, light.lamps > 0.5 ? 0.3 : 0)
        let stone = tone(RomeInk.stoneMid, l), stoneTop = tone(RomeInk.stone, l).mixed(stone, 0.4)
        let stoneD = tone(RomeInk.stoneDark, l), line = tone(RomeInk.outline, l)
        func ledge(_ x0: Int, _ x1: Int, returnAt ex: Int) {
            guard x1 > x0 else { return }
            c.fillRect(x: x0, y: top - 1, w: x1 - x0, h: 1, line)
            c.fillRect(x: x0, y: top, w: x1 - x0, h: 1, stoneTop)
            c.fillRect(x: x0, y: top + 1, w: x1 - x0, h: 3, stone)
            c.fillRect(x: x0, y: top + 3, w: x1 - x0, h: 1, stoneD)
            c.fillRect(x: ex, y: top - 1, w: 1, h: 5, stoneD)
        }
        ledge(0, ends.left, returnAt: ends.left - 1)
        if ends.right < L.W { ledge(ends.right, L.W, returnAt: ends.right) }

        geranium(c, x: 3, base: top, seed: 1, red: 0xE0383A, l)
        if ends.left >= 40 { basil(c, x: ends.left - 11, base: top, l) }
        if ends.right < L.W - 18 { geranium(c, x: L.W - 16, base: top, seed: 2, red: 0xF0607A, l) }
        // The first espresso, on the sill in the morning.
        if hour >= 6.6, hour < 10.4 {
            let cx = ends.right < L.W - 30 ? ends.right + 5 : (ends.left >= 50 ? ends.left - 24 : -1)
            if cx >= 0 { espresso(c, x: cx, base: top, l) }
        }
    }

    /// A terracotta pot of geraniums: a clump of leaves, three heads of flowers swaying on their stems.
    func geranium(_ c: ColorCanvas, x: Int, base: Int, seed: UInt64, red: UInt32, _ l: (shade: Bool, warm: Float)) {
        let pot = tone(0xC4663C, l), potL = tone(0xDC8A5E, l), potD = tone(0x8A4028, l)
        c.fillRect(x: x, y: base - 9, w: 12, h: 1, potL)
        c.fillRect(x: x, y: base - 8, w: 12, h: 1, pot)
        c.fillRect(x: x, y: base - 7, w: 12, h: 1, potD)
        for j in 0..<6 {
            let inset = 1 + j / 3
            c.fillRect(x: x + inset, y: base - 6 + j, w: 12 - inset * 2, h: 1, pot)
            c.plot(x + inset, base - 6 + j, potL)
            c.fillRect(x: x + 12 - inset - 3, y: base - 6 + j, w: 3, h: 1, potD)
        }
        let leaf = tone(RomeInk.leaf, l), leafD = tone(RomeInk.leafDark, l), leafL = tone(RomeInk.leafLight, l)
        // The leaves: round lobes, the top ones stirring.
        let stir = Int((Noise.wander(time * 0.45, seed: seed &+ 5) * 1.4).rounded())
        c.fillRect(x: x - 1, y: base - 10, w: 14, h: 1, leafD)
        c.fillRect(x: x - 2, y: base - 12, w: 16, h: 2, leaf)
        c.fillRect(x: x - 1 + stir, y: base - 14, w: 14, h: 2, leaf)
        c.fillRect(x: x + 1 + stir, y: base - 15, w: 4, h: 1, leaf); c.fillRect(x: x + 7 + stir, y: base - 15, w: 4, h: 1, leaf)
        for k in 0..<5 { c.plot(x + k * 3 - 1, base - 11, leafD); c.plot(x + k * 3 + stir, base - 13, leafL) }
        c.plot(x - 2, base - 12, leafD); c.plot(x + 13, base - 11, leafD)
        // Three heads of flowers.
        let r = tone(red, l), rL = tone(RGB(hex: red).mixed(.white, 0.35).hex, l), rD = tone(RGB(hex: red).mixed(.black, 0.35).hex, l)
        for k in 0..<3 {
            let sway = Int((Noise.wander(time * 0.6 + Double(k) * 1.7, seed: seed &* 31 &+ UInt64(k)) * 1.6).rounded())
            let hx = x + 1 + k * 4 + sway + (k == 1 ? 0 : 0), hy = base - 19 + (k == 1 ? -2 : (k == 2 ? 1 : 0))
            c.fillRect(x: x + 2 + k * 4, y: hy + 3, w: 1, h: base - 14 - (hy + 3), leafD)
            c.fillRect(x: hx, y: hy, w: 3, h: 3, r)
            c.plot(hx + 1, hy - 1, r); c.plot(hx - 1, hy + 1, r); c.plot(hx + 3, hy + 1, rD)
            c.plot(hx + 1, hy + 1, rL); c.fillRect(x: hx, y: hy + 2, w: 3, h: 1, rD)
        }
    }

    /// A small pot of basil.
    func basil(_ c: ColorCanvas, x: Int, base: Int, _ l: (shade: Bool, warm: Float)) {
        let pot = tone(0xB85E38, l), potD = tone(0x7A3A24, l)
        c.fillRect(x: x, y: base - 6, w: 8, h: 1, tone(0xD07A50, l))
        c.fillRect(x: x + 1, y: base - 5, w: 6, h: 5, pot); c.fillRect(x: x + 5, y: base - 5, w: 2, h: 5, potD)
        let leaf = tone(0x5AA040, l), leafL = tone(0x8AC858, l), leafD = tone(0x3A7A30, l)
        let stir = Int((Noise.wander(time * 0.5, seed: 61) * 1.2).rounded())
        c.fillRect(x: x, y: base - 8, w: 8, h: 2, leaf)
        c.fillRect(x: x + 1 + stir, y: base - 10, w: 6, h: 2, leaf)
        c.fillRect(x: x + 2 + stir, y: base - 11, w: 4, h: 1, leafL)
        c.plot(x + 1, base - 7, leafD); c.plot(x + 4, base - 8, leafL); c.plot(x + 6, base - 7, leafD); c.plot(x + 3 + stir, base - 9, leafD)
    }

    /// An espresso cup on its saucer, steaming.
    func espresso(_ c: ColorCanvas, x: Int, base: Int, _ l: (shade: Bool, warm: Float)) {
        let china = tone(0xE8E2D4, l), chinaD = tone(0xB8B0A0, l)
        c.fillRect(x: x - 1, y: base - 1, w: 7, h: 1, china)
        c.fillRect(x: x, y: base - 4, w: 5, h: 3, china); c.fillRect(x: x + 3, y: base - 4, w: 2, h: 3, chinaD)
        c.plot(x + 5, base - 3, chinaD)
        c.fillRect(x: x + 1, y: base - 4, w: 3, h: 1, tone(0x4A2A1A, l))
        // Steam: three wisps rising and fading.
        for k in 0..<3 {
            let ph = (time * 0.35 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
            let sx = x + 2 + Int((sin(ph * 7 + Double(k) * 2) * 1.5).rounded()), sy = base - 6 - Int(ph * 12)
            let a = Float(sin(ph * .pi)) * 0.4
            c.blend(sx, sy, .white, a); c.blend(sx, sy - 1, .white, a * 0.7)
        }
    }

    // MARK: The trattoria's evening

    /// How full the trattoria's tables are: they are carried out at dusk, fill by half past eight, and
    /// empty towards midnight.
    func trattoriaShare() -> Float {
        let h = hour
        if raining > 0.2 || h < 19.3 { return 0 }
        if h < 20.4 { return Float((h - 19.3) / 1.1) * 0.9 }
        if h < 22.9 { return 0.9 }
        return Float(max(0, 0.9 - (h - 22.9) * 0.9))
    }

    func drawTrattoria(_ c: ColorCanvas) {
        let L = layout
        guard !L.trattoriaTables.isEmpty, raining < 0.2, hour >= 18.9 else { return }
        let share = trattoriaShare()
        for (k, t) in L.trattoriaTables.enumerated() {
            let l = actorLight(t.x + 5, t.y)
            // A chequered cloth on a small table, a chair either side.
            let red = tone(0xB8342C, l), white = tone(0xCCC4B4, l), wood = tone(RomeInk.wood, l), woodD = tone(RomeInk.woodDark, l)
            for x in 0..<9 {
                c.plot(t.x + 1 + x, t.y - 6, x & 1 == 0 ? red : white)
                c.plot(t.x + 1 + x, t.y - 5, x & 1 == 1 ? red : white)
            }
            c.fillRect(x: t.x + 1, y: t.y - 4, w: 9, h: 1, red.mixed(.black, 0.3))
            c.fillRect(x: t.x + 5, y: t.y - 3, w: 1, h: 3, woodD)
            c.fillRect(x: t.x - 1, y: t.y - 8, w: 1, h: 8, woodD); c.fillRect(x: t.x - 1, y: t.y - 4, w: 3, h: 1, wood)
            c.fillRect(x: t.x + 11, y: t.y - 8, w: 1, h: 8, woodD); c.fillRect(x: t.x + 9, y: t.y - 4, w: 3, h: 1, wood)
            // The diners: they come and go through the evening, talking with their hands.
            let slot = UInt32(truncatingIfNeeded: Int((time + dayOffset) / 70 + Double(k) * 0.41))
            let talker = Int(time / 3 + Double(k)) & 1
            for seat in 0..<2 {
                let h = RomeHash.u32(UInt32(k * 2 + seat) &+ L.seed &+ 404, slot)
                guard Float(h & 0xFFFF) / 65536 < share else { continue }
                setPersonPalette(seed: h, l)
                let hands = talker == seat && Int(time * 2.4 + Double(h & 7)) % 3 != 0
                stamp(hands ? RomeArt.seatedB : RomeArt.seatedA, c, x: seat == 0 ? t.x - 3 : t.x + 7, y: t.y - 10, flip: seat == 1)
                // A glass of wine.
                c.plot(t.x + 3 + seat * 4, t.y - 7, tone(0x8A1A2A, l))
            }
            // A candle in a bottle, its flame a deep warm orange (it glows without counting as bright).
            let flick = 0.75 + 0.25 * Float(sin(time * 7.3 + Double(k) * 2.1) * sin(time * 3.1 + Double(k)))
            c.fillRect(x: t.x + 5, y: t.y - 9, w: 1, h: 3, tone(0x2E4A2E, l))
            c.plot(t.x + 5, t.y - 10, RomeScene.flame.mixed(.black, 1 - flick))
            c.add(t.x + 4, t.y - 10, RomeScene.flame, 0.12 * flick); c.add(t.x + 6, t.y - 10, RomeScene.flame, 0.12 * flick)
            c.add(t.x + 5, t.y - 11, RomeScene.flame, 0.1 * flick)
        }
    }

    /// Luminance 0.47.
    static let flame = RGB(hex: 0xD86428)
}
