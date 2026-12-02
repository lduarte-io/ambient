import Foundation

// Her idea was drawn in characters, so the valley keeps a small type of its own, drawn in code: the
// grass is `, ' "`, the water `~`, the snow `* .`, the reeds `| !`, a bird `v` that flaps through `-` to
// `^`, the rain `/`. Two sizes — a small one for the middle distance and the falling things, a larger
// one for the meadow at her feet — so the texture recedes with the land.

enum VGlyph: Int, CaseIterable {
    case tick, quote, comma, grave, dot, star, plus, tilde, caret, vee, dash, bar, bang, slash, colon

    /// The glyph's pixels, small and large: rows top first, `#` set.
    var art: (small: [String], large: [String]) {
        switch self {
        case .tick: return (["#", "#"], ["#", "#", "#"])
        case .quote: return (["#.#", "#.#"], ["#.#", "#.#", "#.#"])
        case .comma: return ([".#", "#."], [".#", ".#", "#."])
        case .grave: return (["#.", ".#"], ["#.", "#.", ".#"])
        case .dot: return (["#"], ["##", "##"])
        case .star: return (["#.#", ".#.", "#.#"], ["..#..", "#.#.#", ".###.", "#.#.#", "..#.."])
        case .plus: return ([".#.", "###", ".#."], ["..#..", "..#..", "#####", "..#..", "..#.."])
        case .tilde: return ([".##..", "#..##"], [".##....", "#..#..#", "....##."])
        case .caret: return ([".#.", "#.#"], ["..#..", ".#.#.", "#...#"])
        case .vee: return (["#.#", ".#."], ["#...#", ".#.#.", "..#.."])
        case .dash: return (["##"], ["####"])
        case .bar: return (["#", "#", "#"], ["#", "#", "#", "#", "#"])
        case .bang: return (["#", "#", ".", "#"], ["#", "#", "#", "#", ".", "#"])
        case .slash: return (["..#", ".#.", "#.."], ["..#", "..#", ".#.", "#..", "#.."])
        case .colon: return (["#", ".", "#"], ["#", "#", ".", "#", "#"])
        }
    }

    struct Shape {
        let width: Int
        let height: Int
        let dx: [Int8]
        let dy: [Int8]
    }

    static func parse(_ rows: [String]) -> Shape {
        var dx: [Int8] = [], dy: [Int8] = []
        var w = 0
        for (y, row) in rows.enumerated() {
            w = max(w, row.count)
            for (x, c) in row.enumerated() where c == "#" { dx.append(Int8(x)); dy.append(Int8(y)) }
        }
        return Shape(width: w, height: rows.count, dx: dx, dy: dy)
    }

    static let small: [Shape] = allCases.map { parse($0.art.small) }
    static let large: [Shape] = allCases.map { parse($0.art.large) }

    @inline(__always) func shape(large: Bool) -> Shape { large ? VGlyph.large[rawValue] : VGlyph.small[rawValue] }
}

extension ValleyFrame {
    /// A glyph with its top-left at (x, y).
    @inline(__always) func glyph(_ g: VGlyph, large: Bool, _ x: Int, _ y: Int, _ c: UInt8) {
        let s = g.shape(large: large)
        for k in 0..<s.dx.count { plot(x + Int(s.dx[k]), y + Int(s.dy[k]), c) }
    }
}
