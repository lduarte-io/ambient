import Foundation

// The city's lettering, drawn in code: a 5×7 face for the billboard and the big signs and a 3×5 face
// for the small ones. Glyphs are proportional (a colon is one column wide), hard pixels, any integer
// scale. Lowercase is drawn as uppercase; a character the face lacks is a blank of the face's space.

struct CityFont {
    let height: Int
    /// Indexed by the slot `CityFont.slot(for:)` gives: the glyph's width and its rows, bit 0 = the
    /// leftmost column.
    private var widths = [UInt8](repeating: 0, count: 130)
    private var rows = [UInt8](repeating: 0, count: 130 * 7)

    /// ASCII is its own slot; the degree sign and the heart ride in two spare ones.
    @inline(__always)
    static func slot(for scalar: Unicode.Scalar) -> Int {
        var v = Int(scalar.value)
        if v >= 97, v <= 122 { v -= 32 }
        if v < 128 { return v }
        if v == 0xB0 { return 128 }
        if v == 0x2665 { return 129 }
        return 32
    }

    init(height: Int, space: Int, glyphs: [(String, [String])]) {
        self.height = height
        widths[32] = UInt8(space)
        for (name, art) in glyphs {
            precondition(art.count == height, "glyph \(name) has \(art.count) rows")
            guard let scalar = name.unicodeScalars.first else { continue }
            let s = CityFont.slot(for: scalar)
            let w = art[0].utf8.count
            widths[s] = UInt8(w)
            for (y, line) in art.enumerated() {
                precondition(line.utf8.count == w, "glyph \(name) row \(y) is ragged")
                var bits: UInt8 = 0
                for (x, ch) in line.utf8.enumerated() where ch == UInt8(ascii: "#") { bits |= 1 << UInt8(x) }
                rows[s * 7 + y] = bits
            }
        }
    }

    /// The width in pixels `text` takes at `scale`, with `spacing` blank columns between glyphs.
    func width(of text: String, scale: Int = 1, spacing: Int = 1) -> Int {
        var w = 0, n = 0
        for u in text.unicodeScalars {
            w += Int(widths[CityFont.slot(for: u)]) * scale
            n += 1
        }
        return w + max(0, n - 1) * spacing * scale
    }

    /// Draws `text` with its top-left corner at (x, y); returns the x just past it.
    /// `clip`, when given, keeps every pixel inside it (a sign's face). `first` draws only that many
    /// glyphs and `skip` leaves one out (neon spelling itself out, a letter on the blink); the pen still
    /// advances past them.
    @discardableResult
    func draw(_ text: String, into c: ColorCanvas, x: Int, y: Int, _ color: RGB, scale: Int = 1, spacing: Int = 1,
              clip: CityRect? = nil, first: Int = .max, skip: Int = -1) -> Int {
        var pen = x
        var n = -1
        for u in text.unicodeScalars {
            n += 1
            let s = CityFont.slot(for: u)
            let w = Int(widths[s])
            if n >= first || n == skip { pen += (w + spacing) * scale; continue }
            for gy in 0..<height {
                let bits = rows[s * 7 + gy]
                guard bits != 0 else { continue }
                for gx in 0..<w where bits & (1 << UInt8(gx)) != 0 {
                    for sy in 0..<scale {
                        for sx in 0..<scale {
                            let px = pen + gx * scale + sx, py = y + gy * scale + sy
                            if let clip, !clip.contains(px, py) { continue }
                            c.plot(px, py, color)
                        }
                    }
                }
            }
            pen += (w + spacing) * scale
        }
        return pen - spacing * scale
    }

    /// Whether the glyph pixel at (`px`, `py`) is on when `text` is drawn at (x, y) — what the tests read
    /// a sign against.
    func isOn(_ text: String, x: Int, y: Int, scale: Int = 1, spacing: Int = 1, at px: Int, _ py: Int) -> Bool {
        var pen = x
        for u in text.unicodeScalars {
            let s = CityFont.slot(for: u)
            let w = Int(widths[s])
            if px >= pen, px < pen + w * scale {
                let gx = (px - pen) / scale, gy = (py - y) / scale
                guard py >= y, gy < height else { return false }
                return rows[s * 7 + gy] & (1 << UInt8(gx)) != 0
            }
            pen += (w + spacing) * scale
        }
        return false
    }

    /// The same text stacked one glyph per line (a vertical sign); `only` limits it to the first few and
    /// `skip` leaves one out.
    func drawVertical(_ text: String, into c: ColorCanvas, x: Int, y: Int, _ color: RGB, pitch: Int, only: Int = .max,
                      skip: Int = -1) {
        var py = y, n = 0
        for u in text.unicodeScalars {
            guard n < only else { break }
            if n == skip { py += pitch; n += 1; continue }
            let s = CityFont.slot(for: u)
            let w = Int(widths[s])
            let ox = x + (5 - w) / 2
            for gy in 0..<height {
                let bits = rows[s * 7 + gy]
                for gx in 0..<w where bits & (1 << UInt8(gx)) != 0 { c.plot(ox + gx, py + gy, color) }
            }
            py += pitch
            n += 1
        }
    }

    // MARK: The faces

    static let big = CityFont(height: 7, space: 3, glyphs: [
        ("A", [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"]),
        ("B", ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."]),
        ("C", [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."]),
        ("D", ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."]),
        ("E", ["#####", "#....", "#....", "####.", "#....", "#....", "#####"]),
        ("F", ["#####", "#....", "#....", "####.", "#....", "#....", "#...."]),
        ("G", [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."]),
        ("H", ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"]),
        ("I", ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"]),
        ("J", ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."]),
        ("K", ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"]),
        ("L", ["#....", "#....", "#....", "#....", "#....", "#....", "#####"]),
        ("M", ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"]),
        ("N", ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"]),
        ("O", [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."]),
        ("P", ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."]),
        ("Q", [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"]),
        ("R", ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"]),
        ("S", [".####", "#....", "#....", ".###.", "....#", "....#", "####."]),
        ("T", ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."]),
        ("U", ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."]),
        ("V", ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."]),
        ("W", ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"]),
        ("X", ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"]),
        ("Y", ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."]),
        ("Z", ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"]),
        ("0", [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."]),
        ("1", ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."]),
        ("2", [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"]),
        ("3", ["####.", "....#", "....#", ".###.", "....#", "....#", "####."]),
        ("4", ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."]),
        ("5", ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."]),
        ("6", ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."]),
        ("7", ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."]),
        ("8", [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."]),
        ("9", [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."]),
        (":", [".", ".", "#", ".", "#", ".", "."]),
        (".", [".", ".", ".", ".", ".", ".", "#"]),
        (",", ["..", "..", "..", "..", "..", ".#", "#."]),
        ("!", ["#", "#", "#", "#", "#", ".", "#"]),
        ("?", [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."]),
        ("-", ["...", "...", "...", "###", "...", "...", "..."]),
        ("+", ["...", "...", ".#.", "###", ".#.", "...", "..."]),
        ("'", ["#", "#", ".", ".", ".", ".", "."]),
        ("/", ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."]),
        ("%", ["##..#", "##.#.", "...#.", "..#..", ".#...", ".#.##", "#..##"]),
        ("&", [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"]),
        ("*", ["...", "#.#", ".#.", "#.#", "...", "...", "..."]),
        ("\u{B0}", [".#.", "#.#", ".#.", "...", "...", "...", "..."]),
        ("\u{2665}", [".....", ".#.#.", "#####", "#####", ".###.", "..#..", "....."]),
    ])

    static let small = CityFont(height: 5, space: 2, glyphs: [
        ("A", [".#.", "#.#", "###", "#.#", "#.#"]),
        ("B", ["##.", "#.#", "##.", "#.#", "##."]),
        ("C", [".##", "#..", "#..", "#..", ".##"]),
        ("D", ["##.", "#.#", "#.#", "#.#", "##."]),
        ("E", ["###", "#..", "##.", "#..", "###"]),
        ("F", ["###", "#..", "##.", "#..", "#.."]),
        ("G", [".##", "#..", "#.#", "#.#", ".##"]),
        ("H", ["#.#", "#.#", "###", "#.#", "#.#"]),
        ("I", ["#", "#", "#", "#", "#"]),
        ("J", ["..#", "..#", "..#", "#.#", ".#."]),
        ("K", ["#.#", "#.#", "##.", "#.#", "#.#"]),
        ("L", ["#..", "#..", "#..", "#..", "###"]),
        ("M", ["#...#", "##.##", "#.#.#", "#...#", "#...#"]),
        ("N", ["#..#", "##.#", "#.##", "#..#", "#..#"]),
        ("O", [".#.", "#.#", "#.#", "#.#", ".#."]),
        ("P", ["##.", "#.#", "##.", "#..", "#.."]),
        ("Q", [".#.", "#.#", "#.#", "###", ".##"]),
        ("R", ["##.", "#.#", "##.", "#.#", "#.#"]),
        ("S", [".##", "#..", ".#.", "..#", "##."]),
        ("T", ["###", ".#.", ".#.", ".#.", ".#."]),
        ("U", ["#.#", "#.#", "#.#", "#.#", "###"]),
        ("V", ["#.#", "#.#", "#.#", "#.#", ".#."]),
        ("W", ["#...#", "#...#", "#.#.#", "##.##", "#...#"]),
        ("X", ["#.#", "#.#", ".#.", "#.#", "#.#"]),
        ("Y", ["#.#", "#.#", ".#.", ".#.", ".#."]),
        ("Z", ["###", "..#", ".#.", "#..", "###"]),
        ("0", ["###", "#.#", "#.#", "#.#", "###"]),
        ("1", [".#.", "##.", ".#.", ".#.", "###"]),
        ("2", ["##.", "..#", ".#.", "#..", "###"]),
        ("3", ["##.", "..#", ".#.", "..#", "##."]),
        ("4", ["#.#", "#.#", "###", "..#", "..#"]),
        ("5", ["###", "#..", "##.", "..#", "##."]),
        ("6", [".##", "#..", "###", "#.#", "###"]),
        ("7", ["###", "..#", ".#.", ".#.", ".#."]),
        ("8", ["###", "#.#", "###", "#.#", "###"]),
        ("9", ["###", "#.#", "###", "..#", "##."]),
        (":", [".", "#", ".", "#", "."]),
        (".", [".", ".", ".", ".", "#"]),
        ("!", ["#", "#", "#", ".", "#"]),
        ("-", ["..", "..", "##", "..", ".."]),
        ("+", ["...", ".#.", "###", ".#.", "..."]),
        ("'", ["#", "#", ".", ".", "."]),
        ("/", ["..#", "..#", ".#.", "#..", "#.."]),
        ("&", [".#.", "#.#", ".#.", "#.#", ".##"]),
        ("\u{B0}", ["##", "##", "..", "..", ".."]),
        ("\u{2665}", ["#.#", "###", "###", ".#.", "..."]),
    ])
}
