import Foundation

// The garden's creatures are SPRITES drawn pixel by pixel here: rows of characters, each a palette slot
// ("." is clear), with a dark outline and two or three shades. A sprite is stamped nearest-neighbour at
// the garden's scale (1 on the Pro and the Air, 2 on the largest canvases, shrunk on the smallest), and
// one standing in water also lays a broken reflection under itself.

final class TGSprite: Sendable {
    let w: Int, h: Int
    let px: [UInt8]
    /// The pixel that stands on the spot the sprite is drawn at (the feet, the perch).
    let ax: Int, ay: Int
    static let clear: UInt8 = 255

    init(_ rows: [String], anchor: (Int, Int)? = nil) {
        h = rows.count
        w = rows.map(\.count).max() ?? 1
        var p = [UInt8](repeating: Self.clear, count: w * h)
        for (y, r) in rows.enumerated() {
            for (x, ch) in r.enumerated() { p[y * w + x] = Self.ink(ch) }
        }
        px = p
        ax = anchor?.0 ?? w / 2
        ay = anchor?.1 ?? h - 1
    }

    static func ink(_ c: Character) -> UInt8 {
        switch c {
        case "o": return TG.outline
        case "w": return TG.birdWhite
        case "s": return TG.snow0
        case "k": return TG.bird0
        case "y": return TG.yellow
        case "g": return TG.frog
        case "G": return TG.leaf0
        case "l": return TG.leaf2
        case "v": return TG.bird1
        case "b": return TG.wood1
        case "r": return TG.crimson1
        case "p": return TG.paperLit
        case "L": return TG.lampGlow
        case "c": return TG.cloudShade
        case "z": return TG.paperShadow
        default: return clear
        }
    }

    /// The scale every creature is drawn at for a garden of design-pixel `u`.
    static func scale(_ u: Double) -> Double { u >= 1.45 ? 2 : (u >= 0.78 ? 1 : max(0.4, u)) }

    // MARK: The art (each faces LEFT; a flip turns it round)

    /// An egret standing in the shallows, its neck in an S.
    static let egretStand = TGSprite([
        ".....ooo......",
        "....owwwo.....",
        "yyyyoswwo.....",
        "....owwo......",
        ".....owo......",
        "......owo.....",
        ".......owo....",
        ".......owo....",
        "......owo.....",
        ".....owwoo....",
        ".....owwwwoo..",
        "....owwwwwwwo.",
        "....owwwwwwwso",
        "....oswwwwwsso",
        ".....osswwssso",
        "......ossssoo.",
        ".......oooo...",
        "........o.o...",
        "........o.o...",
        "........o.o...",
        "........o.o...",
        "........o.o...",
        ".......oo.oo..",
    ], anchor: (9, 22))

    /// Leaning out over the water, the neck drawn forward.
    static let egretLean = TGSprite([
        "....................",
        "...ooo..............",
        "..owwwo.............",
        "yyoswwwoooooo.oo....",
        "...owwwwwwwwwwwwoo..",
        "....oooooooowwwwwwo.",
        "..........owwwwwwwso",
        "..........oswwwwwsso",
        "...........osswwssso",
        "............ossssoo.",
        ".............oooo...",
        "..............o.o...",
        "..............o.o...",
        "..............o.o...",
        "..............o.o...",
        "..............o.o...",
        ".............oo.oo..",
    ], anchor: (15, 16))

    /// The strike: the bill in the water.
    static let egretStrike = TGSprite([
        "...........oooo.....",
        "..........owwwwoo...",
        ".........owwwwwwwo..",
        "........owwwwwwwwso.",
        ".......owwoswwwwsso.",
        "......owwo.osswwssso",
        ".....owwo...ossssoo.",
        "....owwo.....oooo...",
        "...owwo.......o.o...",
        "..owwo........o.o...",
        ".oswo.........o.o...",
        ".ooo..........o.o...",
        "..y...........o.o...",
        "..y..........oo.oo..",
    ], anchor: (15, 13))

    /// A crow on a twig.
    static let crow = TGSprite([
        "...ooo.....",
        "..okkko....",
        "oockkkko...",
        "...okkkkoo.",
        "...okkkkkko",
        "....okkkkko",
        ".....oookko",
        "......o.o..",
    ], anchor: (6, 7))

    /// A white wagtail on the snow, and with its tail up.
    static let wagtail = TGSprite([
        "..oo.......",
        "ookwo......",
        "..owkko....",
        "...owwkkoo.",
        "....owwkkko",
        ".....o.o...",
    ], anchor: (5, 5))
    static let wagtailUp = TGSprite([
        "..oo......o",
        "ookwo....oo",
        "..owkko.oko",
        "...owwkkoo.",
        "....owwko..",
        ".....o.o...",
    ], anchor: (5, 5))

    /// A bush warbler on the plum, and singing.
    static let warbler = TGSprite([
        "..ooo...",
        ".ovvvo..",
        "ocvvvvo.",
        "..ovvvvo",
        "..olvvvo",
        "...oo.oo",
    ], anchor: (4, 5))
    static let warblerSing = TGSprite([
        "..ooo...",
        "o.vvvo..",
        "ocvvvvo.",
        "o.ovvvvo",
        "..olvvvo",
        "...oo.oo",
    ], anchor: (4, 5))

    /// The frog on its stone: sitting, and its throat swelling as it calls.
    static let frog = TGSprite([
        "..oo.....",
        ".oyoo....",
        "oggggooo.",
        "oglgggggo",
        "oGgggGggo",
        ".oo.ooGoo",
    ], anchor: (4, 5))
    static let frogCall = TGSprite([
        "..oo.....",
        ".oyoo....",
        "oggggooo.",
        "ollgggggo",
        "ollggGggo",
        ".oo.ooGoo",
    ], anchor: (4, 5))

    /// A floating paper lantern of the festival night.
    static let toro = TGSprite([
        ".ooooo.",
        "oppLppo",
        "opLLLpo",
        "oppLppo",
        "obbbbbo",
        ".ooooo.",
    ], anchor: (3, 5))
}

extension TGFrame {
    /// Stamps a sprite with its anchor at (x, y). With `behind`, it shows only over sky and hills (a
    /// thing standing behind the wall and the trees).
    func stamp(_ s: TGSprite, _ x: Int, _ y: Int, scale: Double, flip: Bool, behind kind: UnsafeMutablePointer<UInt8>? = nil) {
        let dw = max(1, Int((Double(s.w) * scale).rounded())), dh = max(1, Int((Double(s.h) * scale).rounded()))
        let ax = Int((Double(s.ax) * scale).rounded()), ay = Int((Double(s.ay) * scale).rounded())
        let x0 = flip ? x - (dw - 1 - ax) : x - ax, y0 = y - ay
        let W = width, H = height, out = ink
        s.px.withUnsafeBufferPointer { p in
            for dy in 0..<dh {
                let yy = y0 + dy
                guard yy >= 0, yy < H else { continue }
                let sy = min(s.h - 1, Int(Double(dy) / scale))
                for dx in 0..<dw {
                    let xx = x0 + dx
                    guard xx >= 0, xx < W else { continue }
                    var sx = min(s.w - 1, Int(Double(dx) / scale))
                    if flip { sx = s.w - 1 - sx }
                    let v = p[sy * s.w + sx]
                    if v == TGSprite.clear { continue }
                    let i = yy * W + xx
                    if let kind, kind[i] > TGKind.hill { continue }
                    out[i] = v
                }
            }
        }
    }

    /// The sprite seen in the water at `waterY` (its anchor row): upside down, squashed, a shade deeper,
    /// in the broken rows the pond's mirror lies in, and only on open water.
    func reflect(_ s: TGSprite, _ x: Int, _ waterY: Int, scale: Double, flip: Bool, garden: TGGarden) {
        let dw = max(1, Int((Double(s.w) * scale).rounded())), dh = max(1, Int((Double(s.h) * scale).rounded()))
        let ax = Int((Double(s.ax) * scale).rounded()), ay = Int((Double(s.ay) * scale).rounded())
        let x0 = flip ? x - (dw - 1 - ax) : x - ax, y0 = waterY - ay
        let W = width, H = height, out = ink, kind = garden.kind
        TG.reflected.withUnsafeBufferPointer { refl in
            s.px.withUnsafeBufferPointer { p in
                for dy in 0..<dh {
                    let above = waterY - (y0 + dy)
                    guard above >= 0 else { continue }
                    let yy = waterY + 1 + Int(Double(above) * 0.62)
                    guard yy >= 0, yy < H, (yy & 1) == 0 else { continue }
                    let sy = min(s.h - 1, Int(Double(dy) / scale))
                    for dx in 0..<dw {
                        let xx = x0 + dx
                        guard xx >= 0, xx < W else { continue }
                        var sx = min(s.w - 1, Int(Double(dx) / scale))
                        if flip { sx = s.w - 1 - sx }
                        let v = p[sy * s.w + sx]
                        let i = yy * W + xx
                        if v == TGSprite.clear || kind[i] != TGKind.pond || out[i] == TG.ice0 || out[i] == TG.ice1 { continue }
                        out[i] = refl[Int(v)]
                    }
                }
            }
        }
    }

    /// A bird on the wing, drawn from its parts: an outlined body, a head and bill to the front, two
    /// wings beating (`flap` in radians), and an egret's legs trailing.
    func flyer(_ p: Vec2, face: Double, flap: Double, size s: Double, body: UInt8, shade: UInt8, bill: UInt8, legs: Bool, carry: UInt8? = nil) {
        let up = sin(flap)
        let shoulder = p + Vec2(face * 0.6 * s, -0.8 * s)
        // The far wing, a shade darker, only while it is raised.
        if up > 0.2 { stroke(shoulder + Vec2(face * 0.8 * s, 0), shoulder + Vec2(-face * 1.5 * s, -up * 6.5 * s), width: max(1, 1.6 * s), fill: shade, edge: TG.outline) }
        blob(p.x, p.y, 3.6 * s, 1.5 * s, dark: shade, mid: body, light: body, rim: TG.outline, seed: 5)
        let head = p + Vec2(face * 4.2 * s, -1.2 * s)
        disc(head.x, head.y, max(1, 1.5 * s), TG.outline)
        disc(head.x, head.y, max(0.8, 0.9 * s), body)
        let tip = head + Vec2(face * 2.6 * s, 0.4 * s)
        line(head + Vec2(face * 1.2 * s, 0), tip, bill)
        if let carry { disc(tip.x, tip.y + 0.6 * s, max(0.8, 0.9 * s), carry) }
        if legs { line(p + Vec2(-face * 3.2 * s, 0.4 * s), p + Vec2(-face * 8 * s, 1.2 * s), TG.outline) }
        // The near wing over the body.
        stroke(shoulder, shoulder + Vec2(-face * 2.2 * s, -up * 6.5 * s + 0.8 * s), width: max(1, 2 * s), fill: body, edge: TG.outline)
    }
}
