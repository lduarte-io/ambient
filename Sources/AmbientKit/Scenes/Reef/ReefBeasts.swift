import Foundation

// The big animals' pictures, built once in code from a few shapes and ringed in the dark outline: the
// reef shark, the turtle's three strokes, the manta's three wingbeats, the dolphin at five pitches, and
// the pufferfish blown up. (The small ones are typed by hand in ReefArt.)

enum ReefBeasts {
    private static func i(_ c: Character) -> UInt8 { ReefInk.of(c) }

    /// A blacktip reef shark, 52 long: grey back, pale belly, black tips to its fins.
    static let shark: ReefSprite = {
        var s = ReefStamp(w: 54, h: 25)
        let cy = 12.0
        let e = i("e"), E = i("E"), w = i("W"), n = i("n")
        s.triangle(Vec2(9, cy), Vec2(1, 2), Vec2(6, cy + 1.5), E)
        s.triangle(Vec2(9, cy), Vec2(3, 20), Vec2(7, cy - 1), E)
        for y in 0..<5 { for x in 0..<6 where s.get(x, y) != 0 { s.set(x, y, n) } }
        for x in 6..<52 {
            let t = Double(x - 6) / 45
            var hh = 1.3 + 4.4 * smoothstep(0, 0.58, t) * (1 - 0.82 * smoothstep(0.7, 1.04, t))
            if x >= 50 { hh *= 0.6 }
            let top = cy - hh, bottom = cy + hh * 0.85
            for y in Int(top.rounded())...Int(bottom.rounded()) {
                let f = (Double(y) - top) / max(1, bottom - top)
                s.set(x, y, f < 0.16 ? E : (f < 0.6 ? e : w))
            }
        }
        // First dorsal, second dorsal, pectoral, pelvic.
        s.triangle(Vec2(28, 8), Vec2(36, 7.5), Vec2(27, 0.5), E)
        for y in 0..<3 { for x in 24..<32 where s.get(x, y) != 0 { s.set(x, y, n) } }
        s.triangle(Vec2(14, 10.8), Vec2(18, 10.2), Vec2(13, 8), E)
        s.triangle(Vec2(33, 15), Vec2(39, 15), Vec2(29, 22), E)
        for y in 20..<24 { for x in 26..<34 where s.get(x, y) != 0 { s.set(x, y, n) } }
        s.triangle(Vec2(18, 13.5), Vec2(22, 14), Vec2(16, 17), E)
        s.set(46, 11, n); s.set(46, 10, w)
        for gx in [39, 41, 43] { s.set(gx, 11, E); s.set(gx, 12, E); s.set(gx, 13, E) }
        return s.outlined(i("k")).sprite
    }()

    /// A green turtle, flipper up, trailing, and down.
    static let turtle: [ReefSprite] = (0..<3).map { frame in
        var s = ReefStamp(w: 34, h: 26)
        let g = i("g"), G = i("G"), L = i("L"), t = i("t"), T = i("T"), n = i("n"), k = i("k")
        // Rear flipper and tail.
        s.triangle(Vec2(7, 13), Vec2(10, 16), Vec2(1, frame == 1 ? 17 : 15), g)
        // The neck and head.
        s.ellipse(23.5, 12.5, 3, 2.2, g)
        s.ellipse(27.5, 11.5, 3.6, 3, g)
        s.set(29, 10, n); s.set(28, 10, i("m"))
        s.set(30, 13, L); s.set(29, 13, L)
        // The shell: dark scutes edged pale, a tan rim beneath.
        s.ellipse(14.5, 12, 9.5, 5.6, G)
        for y in 0..<s.h {
            for x in 0..<s.w where s.get(x, y) == G {
                let dx = Double(x) - 14.5, dy = Double(y) - 12
                if y >= 16 { s.set(x, y, t) } else if Int((dx + dy * 0.7 + 40).rounded()) % 5 == 0 || (y == 11 && x % 2 == 0) {
                    s.set(x, y, T)
                }
            }
        }
        // The near front flipper, a long blade from the shoulder.
        let tip = [Vec2(13, 1.5), Vec2(9, 17.5), Vec2(15, 24.5)][frame]
        s.triangle(Vec2(17, 12), Vec2(23, 14), tip + Vec2(-1, 0), k)
        s.triangle(Vec2(18, 12.5), Vec2(22, 13.5), tip, g)
        s.line(19, 13, tip.x * 0.5 + 9.5, tip.y * 0.5 + 6.5, L)
        return s.outlined(k).sprite
    }

    /// A manta, wings up, level, and down. Drawn through the far table: it is always off in the blue.
    static let manta: [ReefSprite] = (0..<3).map { frame in
        var s = ReefStamp(w: 48, h: 24)
        let K = i("K"), E = i("E"), w = i("W")
        s.line(14, 12, 0, 13, K)
        s.ellipse(23, 12, 10, 3.2, K)
        for x in 14..<34 where s.get(x, 14) != 0 { s.set(x, 14, w) }
        let tip = [Vec2(20, 0.5), Vec2(17, 7), Vec2(20, 23.5)][frame]
        s.triangle(Vec2(14, 11.5), Vec2(31, 11.5), tip, frame == 2 ? E : K)
        s.line(32, 11, 37, 12.5, K, thick: 1.6)
        s.line(31, 13, 35, 15.5, K, thick: 1.4)
        s.set(31, 11, w)
        return s.outlined(i("k")).sprite
    }

    /// A dolphin pitched from diving (0) through level (2) to rising (4).
    static let dolphin: [ReefSprite] = (0..<5).map { frame in
        var s = ReefStamp(w: 34, h: 34)
        let K = i("K"), e = i("e"), n = i("n")
        let a = Double(frame - 2) * 0.42
        let c = Vec2(17, 17), dir = Vec2(cos(a), -sin(a)), up = Vec2(-sin(a), -cos(a))
        s.triangle(c + dir * -9.5, c + dir * -14 + up * 3.4, c + dir * -14 + up * -3.4, K)
        s.triangle(c + dir * -2 + up * 2, c + dir * 3 + up * 2, c + dir * -3.5 + up * 7, K)
        s.triangle(c + dir * 3 + up * -2, c + dir * 6 + up * -2, c + dir * 1 + up * -6, K)
        var d = -10.0
        while d <= 10 {
            let r = 3.3 * max(0, 1 - pow((d - 1.5) / 12, 2)).squareRoot()
            let at = c + dir * d
            s.ellipse(at.x, at.y, r, r, K)
            d += 0.5
        }
        d = -6
        while d <= 9 {
            let at = c + dir * d + up * -1.5
            s.ellipse(at.x, at.y, 1.5, 1.5, e)
            d += 0.5
        }
        let beak = c + dir * 13
        s.line(c.x + dir.x * 10, c.y + dir.y * 10, beak.x, beak.y, K, thick: 1.8)
        let eye = c + dir * 8 + up * 0.6
        s.set(ifloor(eye.x), ifloor(eye.y), n)
        return s.outlined(i("k")).sprite
    }

    /// The pufferfish blown up: a spiked ball.
    static let puffed: ReefSprite = {
        var s = ReefStamp(w: 19, h: 19)
        let t = i("t"), T = i("T"), m = i("m"), n = i("n"), k = i("k")
        s.ellipse(9.5, 9.5, 6.4, 6.4, t)
        for y in 0..<s.h {
            for x in 0..<s.w where s.get(x, y) == t {
                if y >= 11 { s.set(x, y, m) } else if (x * 3 + y * 5) % 7 == 0 { s.set(x, y, T) }
            }
        }
        s.set(13, 8, n); s.set(13, 7, i("w")); s.set(15, 10, k); s.set(16, 10, k)
        s.set(2, 9, t); s.set(1, 8, t); s.set(1, 10, t)
        var o = s.outlined(k)
        for j in 0..<12 {
            let a = Double(j) / 12 * 2 * .pi + 0.26
            o.line(9.5 + cos(a) * 7.2, 9.5 + sin(a) * 7.2, 9.5 + cos(a) * 9, 9.5 + sin(a) * 9, k)
        }
        return o.sprite
    }()
}
