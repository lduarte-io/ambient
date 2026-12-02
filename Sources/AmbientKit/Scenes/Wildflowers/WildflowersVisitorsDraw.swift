import Foundation

// How the visitors are drawn: a few characters each, in their own inks, moving every frame.
//
//     8>   a bee, wings a blur of " and '         }{  )(  |   a butterfly's wings, opening and closing
//     (o-  a hummingbird, wings ^ and v by turns   o          a ladybird on a stem
//     (o>  a goldfinch on a seed head              (\_/)      a rabbit in the snow, : : behind it
//     ~s-  a worm, after rain                      -/\-       a web between two stems, . and o of dew

extension Wildflowers {
    func drawVisitors(_ pen: WildflowersPen) {
        drawWeb(pen)
        let beat = Int(clock * 12)

        let l = visitors.ladybird
        if l.state != .away {
            let g: UInt8 = l.state == .flying ? (beat & 1 == 0 ? 42 : 46) : 111
            pen.glyph(g, Int(l.x.rounded()), Int(l.y.rounded()), ink(.ladybird))
        }

        let g = visitors.goldfinch
        if g.state == .perched {
            let x = Int(g.x.rounded()), y = Int(g.y.rounded()) - 8
            // It pecks at the seed head now and then: the head dips and the beak turns down.
            let peck = Int(clock * 1.7) % 4 == 0
            let dip = peck ? 1 : 0
            if g.facing > 0 {
                pen.glyph(40, x - 8, y, ink(.finchWing))
                pen.glyph(111, x - 2, y + dip, ink(.finch))
                pen.glyph(peck ? 44 : 62, x + 4, y + dip, ink(.beeDark))
            } else {
                pen.glyph(peck ? 44 : 60, x - 8, y + dip, ink(.beeDark))
                pen.glyph(111, x - 2, y + dip, ink(.finch))
                pen.glyph(41, x + 4, y, ink(.finchWing))
            }
        } else if g.state != .away {
            pen.glyph(beat & 2 == 0 ? 118 : 94, Int(g.x.rounded()) - 2, Int(g.y.rounded()) - 4, ink(.finch))
        }

        let f = visitors.butterfly
        if !f.out {
            // Wings: open }{, half )(, shut | — fast in flight, slow at rest.
            let phase = f.rest > 0 ? Int(clock * 2.2) % 4 : beat % 4
            let x = Int(f.x.rounded()), y = Int(f.y.rounded()) - 4
            let c = ink(.flyOrange)
            switch phase {
            case 0:
                pen.glyph(125, x - 5, y, c)
                pen.glyph(123, x, y, c)
            case 2:
                pen.glyph(124, x - 2, y, ink(.flyDeep))
            default:
                pen.glyph(41, x - 4, y, c)
                pen.glyph(40, x - 1, y, c)
            }
        }

        let h = visitors.hummingbird
        if h.state != .away {
            let x = Int(h.x.rounded()), y = Int(h.y.rounded()) - 4
            let body = ink(.hummer), throat = ink(.hummerThroat)
            // A blur of wings: above and below by turns.
            pen.glyph(beat & 1 == 0 ? 94 : 118, x - 2 - Int(h.facing) * 4, y + (beat & 1 == 0 ? -6 : 5), ink(.wing))
            if h.facing > 0 {
                pen.glyph(40, x - 8, y, body)
                pen.glyph(111, x - 2, y, throat)
                pen.glyph(45, x + 4, y, body)
            } else {
                pen.glyph(45, x - 8, y, body)
                pen.glyph(111, x - 2, y, throat)
                pen.glyph(41, x + 4, y, body)
            }
        }

        for bee in visitors.bees where bee.x > -20 && bee.x < W + 20 {
            let x = Int(bee.x.rounded()), y = Int(bee.y.rounded()) - 4
            pen.glyph(beat & 1 == 0 ? 34 : 39, x - 2, y - 5, ink(.wing))
            if bee.facing > 0 {
                pen.glyph(56, x - 5, y, ink(.beeAmber))
                pen.glyph(62, x, y, ink(.beeDark))
            } else {
                pen.glyph(60, x - 5, y, ink(.beeDark))
                pen.glyph(56, x, y, ink(.beeAmber))
            }
        }

        drawWorm(pen)
    }

    /// What lives on the snow, drawn over the drifts: the rabbit's prints, and the rabbit — a cottontail,
    /// brown on the snow, two rows of characters:
    ///
    ///     (\_/)      ears; one twitches upright while it sits
    ///     (o.o)      or (-.-) as it blinks
    func drawOnSnow(_ pen: WildflowersPen) {
        drawTracks(pen)
        let r = visitors.rabbit
        guard r.state != .away else { return }
        let up = r.state == .hopping ? sin(r.hop * .pi) * 9 * u : 0
        let x = Int(r.x.rounded()) - 14, y = Int((surfaceY(r.x) - up).rounded()) - 15
        let c = ink(.rabbit), eye = ink(.rabbitEye)
        let twitch = r.state == .sitting && Int(clock * 1.3) % 3 == 0
        let blink = Int(clock * 2.1 + r.x * 0.1) % 9 == 0
        pen.glyph(40, x, y, c)
        pen.glyph(twitch ? 124 : 92, x + 6, y, c)
        pen.glyph(95, x + 12, y - 1, c)
        pen.glyph(47, x + 18, y, c)
        pen.glyph(41, x + 24, y, c)
        pen.glyph(40, x, y + 7, c)
        pen.glyph(blink ? 45 : 111, x + 6, y + 7, eye)
        pen.glyph(46, x + 12, y + 6, ink(.rabbitNose))
        pen.glyph(blink ? 45 : 111, x + 18, y + 7, eye)
        pen.glyph(41, x + 24, y + 7, c)
    }

    /// The rabbit's prints: a pair of points in the snow, flickering out as they fill in.
    func drawTracks(_ pen: WildflowersPen) {
        let c = ink(.track)
        for k in 0..<WildflowersVisitors.trackCount where visitors.trackAge[k] >= 0 {
            let x = Double(visitors.trackX[k])
            if visitors.trackAge[k] > 30, wildflowersHash(k, Int(clock * 2)) % 3 == 0 { continue }
            pen.glyph(58, Int(x) - 2, Int(surfaceY(x)) - 3, c)
        }
    }

    /// After rain a worm comes up, works its way along the surface, and goes back down.
    func drawWorm(_ pen: WildflowersPen) {
        guard wet > 0.3, rain < 0.35, snowCover < 0.05 else { return }
        let slot = Int(clock / 26)
        let t = clock - Double(slot) * 26
        guard t > 2, t < 22 else { return }
        let h = wildflowersHash(slot, 6161)
        let dir = h & 1 == 0 ? 1.0 : -1.0
        let x = Double((h >> 4) & 0xFFF) / 4095 * W + dir * t * 2.4
        let wriggle = Int(clock * 3) % 3
        let g: UInt8 = wriggle == 0 ? 126 : wriggle == 1 ? 115 : 45
        pen.glyph(g, Int(x), Int(groundY) - 5 - (wriggle == 1 ? 2 : 0), ink(.worm))
    }

    /// The web: strands of - between the two stems with a zigzag of / and \ across the middle, and beads
    /// of dew glinting along it.
    func drawWeb(_ pen: WildflowersPen) {
        guard visitors.webA >= 0, visitors.webB >= 0 else { return }
        let a = plants[visitors.webA], b = plants[visitors.webB]
        let top = Int(min(a.grow, b.grow)) - 1
        guard top >= 4 else { return }
        let c = ink(.web), dew = ink(.dew)
        let tick = Int(clock * 1.5)
        for r in 0..<3 {
            let k = top - r
            let pa = cellPoint(a, k), pb = cellPoint(b, k)
            let cells = Int((pb.x - pa.x) / Double(Wildflowers.cw))
            guard cells >= 2 else { continue }
            for s in 1..<cells {
                let x = Int(pa.x + (pb.x - pa.x) * Double(s) / Double(cells))
                let h = wildflowersHash(s * 7 + r, tick / 3)
                if light > 0.2, h % 9 == 0 {
                    pen.glyph(h & 16 == 0 ? 46 : 111, x, Int(pa.y) + (h & 16 == 0 ? 0 : 1), dew)
                } else {
                    pen.glyph(r == 1 ? ((s + k) & 1 == 0 ? 47 : 92) : 45, x, Int(pa.y), c)
                }
            }
        }
    }
}
