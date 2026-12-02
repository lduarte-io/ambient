import Foundation

// Rome's sprites, typed in code (the city's convention, copied here so the two scenes stay apart): each
// row a string, each character a slot in the palette handed in at draw time ('.' is clear). Plus the
// small hash everything "random but repeatable" uses, and a 3×5 face for the shop signs.

struct RomeSprite {
    let w: Int, h: Int
    /// Row-major palette slots; 0 = clear.
    let cells: [UInt8]

    /// `key` lists the characters in palette order: its first character is slot 1.
    init(_ art: [String], key: String) {
        let keyBytes = Array(key.utf8)
        w = art.first?.utf8.count ?? 0
        h = art.count
        var out = [UInt8]()
        out.reserveCapacity(w * h)
        for (y, row) in art.enumerated() {
            precondition(row.utf8.count == w, "sprite row \(y) is \(row.utf8.count) wide, not \(w): \(row)")
            for ch in row.utf8 {
                if ch == UInt8(ascii: ".") {
                    out.append(0)
                } else {
                    guard let i = keyBytes.firstIndex(of: ch) else { preconditionFailure("sprite uses '\(Character(UnicodeScalar(ch)))' outside its key") }
                    out.append(UInt8(i + 1))
                }
            }
        }
        cells = out
    }

    /// Top-left at (x, y); `flip` mirrors it left to right. `palette[0]` is slot 1.
    func draw(into c: ColorCanvas, x: Int, y: Int, palette: UnsafeBufferPointer<RGB>, flip: Bool = false) {
        guard x < c.width, y < c.height, x + w > 0, y + h > 0 else { return }
        for sy in 0..<h {
            let row = sy * w
            for sx in 0..<w {
                let v = Int(cells[row + (flip ? w - 1 - sx : sx)])
                if v != 0, v <= palette.count { c.plot(x + sx, y + sy, palette[v - 1]) }
            }
        }
    }
}

enum RomeHash {
    @inline(__always)
    static func u32(_ a: UInt32, _ b: UInt32) -> UInt32 {
        var h = a &* 0x9E37_79B1 ^ (b &+ 0x7F4A_7C15) &* 0x85EB_CA6B
        h ^= h >> 15
        h = h &* 0xC2B2_AE35
        h ^= h >> 13
        h = h &* 0x27D4_EB2F
        return h ^ (h >> 16)
    }

    /// Uniform in [0, 1).
    @inline(__always)
    static func unit(_ a: UInt32, _ b: UInt32) -> Float { Float(u32(a, b) >> 8) / 16_777_216 }

    @inline(__always)
    static func cell(_ x: Int, _ y: Int, _ s: UInt32) -> UInt32 {
        u32(UInt32(truncatingIfNeeded: x) &* 73_856_093 ^ UInt32(truncatingIfNeeded: y) &* 19_349_663, s)
    }
}

/// A 3×5 face for the painted shop signs: fifteen bits a glyph, the top row first, the left column high.
enum RomeFont {
    static func bits(_ ch: UInt8) -> UInt16 {
        switch ch {
        case UInt8(ascii: "A"): return 0b010_101_111_101_101
        case UInt8(ascii: "B"): return 0b110_101_110_101_110
        case UInt8(ascii: "C"): return 0b011_100_100_100_011
        case UInt8(ascii: "E"): return 0b111_100_110_100_111
        case UInt8(ascii: "F"): return 0b111_100_110_100_100
        case UInt8(ascii: "G"): return 0b011_100_101_101_011
        case UInt8(ascii: "H"): return 0b101_101_111_101_101
        case UInt8(ascii: "I"): return 0b111_010_010_010_111
        case UInt8(ascii: "L"): return 0b100_100_100_100_111
        case UInt8(ascii: "O"): return 0b010_101_101_101_010
        case UInt8(ascii: "P"): return 0b110_101_110_100_100
        case UInt8(ascii: "R"): return 0b110_101_110_101_101
        case UInt8(ascii: "T"): return 0b111_010_010_010_010
        case UInt8(ascii: "U"): return 0b101_101_101_101_111
        case UInt8(ascii: "Z"): return 0b111_001_010_100_111
        default: return 0
        }
    }

    /// Draws `text` with its top-left at (x, y), never past `maxX`; returns the x just past it.
    @discardableResult
    static func draw(_ text: StaticString, into c: ColorCanvas, x: Int, y: Int, maxX: Int, _ color: RGB) -> Int {
        var pen = x
        text.withUTF8Buffer { buf in
            for ch in buf {
                let b = bits(ch)
                if pen + 3 > maxX { break }
                for gy in 0..<5 {
                    for gx in 0..<3 where b & (1 << UInt16(14 - gy * 3 - gx)) != 0 { c.plot(pen + gx, y + gy, color) }
                }
                pen += 4
            }
        }
        return pen - 1
    }

    static func width(_ text: StaticString) -> Int { max(0, text.utf8CodeUnitCount * 4 - 1) }
}
