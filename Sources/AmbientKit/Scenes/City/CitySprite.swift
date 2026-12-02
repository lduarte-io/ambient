import Foundation

// Sprites as pictures typed in code: each row a string, each character a slot in the palette handed in
// at draw time ('.' is clear). The same picture is drawn for every colourway and every hour; only the
// palette changes.

struct CitySprite {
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
    /// `rows`, when given, draws only that band of the picture (a coat's hem, bare legs).
    func draw(into c: ColorCanvas, x: Int, y: Int, palette: [RGB], flip: Bool = false, rows: Range<Int>? = nil) {
        guard x < c.width, y < c.height, x + w > 0, y + h > 0 else { return }
        for sy in max(0, rows?.lowerBound ?? 0)..<min(h, rows?.upperBound ?? h) {
            let row = sy * w
            for sx in 0..<w {
                let v = Int(cells[row + (flip ? w - 1 - sx : sx)])
                if v != 0, v <= palette.count { c.plot(x + sx, y + sy, palette[v - 1]) }
            }
        }
    }
}

/// A small fast hash for everything that must look random but repeat exactly.
enum CityHash {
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
}

// MARK: The vehicles (all drawn facing right)

enum CityArt {
    /// Palette order for every vehicle: Body, body shade, Glass, tire (K), Hub, headLight, Rear light,
    /// Trim, White highlight, Dark line.
    static let vehicleKey = "BbGKHLRTWD"

    static let sedan = CitySprite([
        "..........BBBBBBBBBBBB........",
        ".........BGGGGGBGGGGGGB.......",
        "........BGGGGGGBGGGGGGGB......",
        "..WBBBBBBBBBBBBBBBBBBBBBBBBB..",
        ".BBBBBBBBBBBBBBDBBBBBBBBBBBBBL",
        "RBBBBBBBBBBBBBBDBBBBBBBBBBBBBL",
        "Rbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
        "TbbbKKKKbbbbbbbbbbbbbbKKKKbbbT",
        "TTbKKKKKKbbbbbbbbbbbbKKKKKKbTT",
        "...KKHHKK............KKHHKK...",
        "....KKKK..............KKKK....",
    ], key: vehicleKey)

    static let hatch = CitySprite([
        "........BBBBBBBBBBB.......",
        ".......BGGGGBGGGGGGB......",
        "......BGGGGGBGGGGGGGB.....",
        ".WBBBBBBBBBBBBBBBBBBBBBB..",
        ".BBBBBBBBBBBDBBBBBBBBBBBBL",
        "RBBBBBBBBBBBDBBBBBBBBBBBBL",
        "Rbbbbbbbbbbbbbbbbbbbbbbbbb",
        "TbbKKKKbbbbbbbbbbbbKKKKbbT",
        "TTKKKKKKbbbbbbbbbbKKKKKKTT",
        "..KKHHKK..........KKHHKK..",
        "...KKKK............KKKK...",
    ], key: vehicleKey)

    static let van = CitySprite([
        "....BBBBBBBBBBBBBBBBBBBBBB......",
        "...BWWWWWWWWWWWWWWWWWWWBGGB.....",
        "...BBBBBBBBBBBBBBBBBBBBGGGGB....",
        "...BBBBBBBBBBBBBBBBBBBBGGGGGB...",
        "...BBBBBBBBBBBBBBBBBBBBGGGGGGB..",
        "...BBBBBBBBBBBBBBBBBBBDBBBBBBBB.",
        "...BBBBBBBBBBBBBBBBBBBDBBBBBBBBL",
        "..RBBBBBBBBBBBBBBBBBBBDBBBBBBBBL",
        "..RbbbbbbbbbbbbbbbbbbbbbbbbbbbbB",
        "..TbbKKKKbbbbbbbbbbbbbbbKKKKbbbT",
        "..TTKKKKKKbbbbbbbbbbbbbKKKKKKbTT",
        "....KKHHKK.............KKHHKK...",
        ".....KKKK...............KKKK....",
    ], key: vehicleKey)

    static let pickup = CitySprite([
        "................BBBBBBBB........",
        "...............BGGGGBGGGB.......",
        "..............BGGGGGBGGGGB......",
        ".BBBBBBBBBBBBBBBBBBBBBBBBBBBBB..",
        ".BBBBBBBBBBBBBDBBBBBBDBBBBBBBBBL",
        "RBBBBBBBBBBBBBDBBBBBBDBBBBBBBBBL",
        "Rbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
        "TbbbKKKKbbbbbbbbbbbbbbbbKKKKbbbT",
        "TTbKKKKKKbbbbbbbbbbbbbbKKKKKKbTT",
        "...KKHHKK..............KKHHKK...",
        "....KKKK................KKKK....",
    ], key: vehicleKey)

    // MARK: The walkers (facing right). Hair, Skin, shirt (C, c = the far arm), pants (P, p = the far
    // leg), shoe (F).

    static let personKey = "HSCcPpF"

    static let strideA = CitySprite([
        ".......",
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".CCCCc.",
        "S.CCC.S",
        "..CCC..",
        "..PPP..",
        ".pPPP..",
        ".pp.PP.",
        "pp...PP",
        "pp...PP",
        "FF...FF",
    ], key: personKey)

    static let passing = CitySprite([
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        "..CCC..",
        "..CCC..",
        "..CSC..",
        "..CCC..",
        "..PPP..",
        "..PPP..",
        "..PPP..",
        "..PpP..",
        "..PP...",
        "..FFF..",
    ], key: personKey)

    static let strideB = CitySprite([
        ".......",
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".cCCCC.",
        "S.CCC.S",
        "..CCC..",
        "..PPP..",
        ".PPPp..",
        ".PP.pp.",
        "PP...pp",
        "PP...pp",
        "FF...FF",
    ], key: personKey)

    /// Standing still (waiting, looking in a shop window).
    static let standing = CitySprite([
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".CCCCC.",
        ".CCCCC.",
        ".SCCCS.",
        "..CCC..",
        "..PPP..",
        "..PPP..",
        "..P.P..",
        "..P.P..",
        "..P.P..",
        ".FF.FF.",
    ], key: personKey)

    // MARK: The dog (facing right): Dog, dark (K), Tail.

    static let dogKey = "DKT"

    static let dogA = CitySprite([
        "......D.D",
        "T.....DDD",
        ".TDDDDDDK",
        ".DDDDDD..",
        ".D.D.D.D.",
        ".D.D.D.D.",
    ], key: dogKey)

    static let dogB = CitySprite([
        "......D.D",
        ".T....DDD",
        ".TDDDDDDK",
        ".DDDDDD..",
        "..DD.DD..",
        "..D...D..",
    ], key: dogKey)

    // MARK: The cat (facing right): Orange fur, o = stripe, White, Eye, Nose, K = dark.

    static let catKey = "OoWENK"

    static let catSitA = CitySprite([
        "........O.O",
        "........OOO",
        ".......OOEO",
        ".......OOON",
        "......OOOW.",
        ".....OoOOW.",
        "....OOOoOW.",
        "....OoOOOW.",
        "o...OOOOOW.",
        "oo..OOOOWW.",
        ".oooOOOOWW.",
    ], key: catKey)

    static let catSitB = CitySprite([
        "........O.O",
        "........OOO",
        ".......OOEO",
        ".......OOON",
        "......OOOW.",
        ".....OoOOW.",
        "....OOOoOW.",
        "....OoOOOW.",
        "....OOOOOW.",
        ".o..OOOOWW.",
        "oooOOOOOWW.",
    ], key: catKey)

    /// Washing: a paw at the mouth, head dipped.
    static let catWashA = CitySprite([
        "...........",
        "........O.O",
        "........OOO",
        ".......OOoO",
        ".......OOWW",
        ".....OoOOW.",
        "....OOOoOW.",
        "....OoOOOW.",
        "o...OOOOOW.",
        "oo..OOOOWW.",
        ".oooOOOOWW.",
    ], key: catKey)

    static let catWashB = CitySprite([
        "...........",
        "........O.O",
        "........OOO",
        ".......OOoO",
        ".......OOON",
        ".....OoOWW.",
        "....OOOoOW.",
        "....OoOOOW.",
        "o...OOOOOW.",
        "oo..OOOOWW.",
        ".oooOOOOWW.",
    ], key: catKey)

    static let catWalkA = CitySprite([
        "...........O.O",
        "o..........OOO",
        "o.........OOEO",
        ".oOOOOOOOOOOON",
        "..OoOOoOOOOO..",
        "..OOOOOOOOW...",
        "..O..O...O..O.",
        ".O...O...O...O",
    ], key: catKey)

    static let catWalkB = CitySprite([
        "...........O.O",
        ".o.........OOO",
        "o.........OOEO",
        ".oOOOOOOOOOOON",
        "..OoOOoOOOOO..",
        "..OOOOOOOOW...",
        "...OO.....OO..",
        "...O.O....O.O.",
    ], key: catKey)

    /// Crouched, head up, watching something in the sky.
    static let catWatchA = CitySprite([
        "..........O.O",
        "..........OEO",
        "..........ONO",
        "ooo.OOOOOOOO.",
        "...oOoOOoOOW.",
        "....OO...OW..",
    ], key: catKey)

    static let catWatchB = CitySprite([
        "..........O.O",
        "o.........OEO",
        ".oo.......ONO",
        "...oOOOOOOOO.",
        "....OoOOoOOW.",
        "....OO...OW..",
    ], key: catKey)

    /// Curled up asleep.
    static let catSleep = CitySprite([
        "....OOOOO...",
        "..OOOoOOOO.O",
        ".OOoOOOOOOOO",
        ".OOOOOOOOOoO",
        "oOOOOOOOOOOO",
        ".ooooooooo..",
    ], key: catKey)

    /// Stretched out on its side in the sun, eyes shut, belly to the warmth.
    static let catSprawl = CitySprite([
        "............O.O",
        "..OOOOOoOOOOOOO",
        ".OOoOOOOoOOOKOO",
        "oOOWWWWWWWOOOON",
        "o..O.O...O.O...",
    ], key: catKey)

    /// Sitting, facing you.
    static let catFront = CitySprite([
        "O.....O",
        "OO...OO",
        "OOOOOOO",
        "OEOOOEO",
        "OOONOOO",
        ".OWWWO.",
        ".OWWWO.",
        ".OWWWO.",
        ".OOOOO.",
        ".WO.OW.",
    ], key: catKey)

    static let catFrontBlink = CitySprite([
        "O.....O",
        "OO...OO",
        "OOOOOOO",
        "OoOOOoO",
        "OOONOOO",
        ".OWWWO.",
        ".OWWWO.",
        ".OWWWO.",
        ".OOOOO.",
        ".WO.OW.",
    ], key: catKey)

    // MARK: Birds: Body, wing (W), beaK.

    static let birdKey = "BWK"

    static let birdUp = CitySprite([
        "W...W",
        ".WBW.",
        "..BBK",
    ], key: birdKey)

    static let birdDown = CitySprite([
        ".....",
        ".BBBK",
        "W.W..",
    ], key: birdKey)

    static let birdPerched = CitySprite([
        "..BB.",
        ".BBBK",
        "WBB..",
    ], key: birdKey)
}
