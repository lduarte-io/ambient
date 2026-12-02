import Foundation

// The animals, drawn pixel by pixel in code. A sprite is rows of characters, each an ink; `.` is clear.
// All face right; a flipped blit faces left.

struct HCSprite {
    let w: Int
    let h: Int
    let px: [UInt8]   // 255 = clear

    init(_ rows: [String]) {
        h = rows.count
        w = rows.map(\.count).max() ?? 0
        var p = [UInt8](repeating: 255, count: w * h)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() { p[y * w + x] = Self.ink(ch) }
        }
        px = p
    }

    static func ink(_ c: Character) -> UInt8 {
        switch c {
        case "o": return HInk.fox
        case "q": return HInk.foxShade
        case "d": return HInk.foxDark
        case "w": return HInk.foxWhite
        case "e": return HInk.elk
        case "k": return HInk.elkDark
        case "r": return HInk.elkRump
        case "a": return HInk.antler
        case "m": return HInk.marmot
        case "l": return HInk.marmotLight
        case "b": return HInk.bird
        case "h": return HInk.hawk
        case "O": return HInk.owl
        case "y": return HInk.owlEye
        case "H": return HInk.hare
        case "g": return HInk.hummer
        case "t": return HInk.hummerThroat
        case "s": return HInk.snow
        case "R": return HInk.robin
        default: return 255
        }
    }

    /// Stamp with the sprite's foot (bottom centre) at `x, y`; rows below `clipY` are hidden (a fox in snow).
    func draw(_ f: HCFrame, x: Int, y: Int, flip: Bool, scale: Int = 1, clipY: Int = .max) {
        let ox = x - w * scale / 2, oy = y - h * scale + 1
        for sy in 0..<h {
            for sx in 0..<w {
                let c = px[sy * w + (flip ? w - 1 - sx : sx)]
                guard c != 255 else { continue }
                for dy in 0..<scale {
                    let yy = oy + sy * scale + dy
                    guard yy <= clipY else { continue }
                    for dx in 0..<scale { f.plot(ox + sx * scale + dx, yy, c) }
                }
            }
        }
    }

    // The fox: black-tipped ears, a white cheek and chest, a cream belly, black stockings, a darker
    // back, and the brush held out behind with its white tip.
    static let foxTrot1 = HCSprite([
        "................d..d..",
        "................oooo..",
        "...............ooooood",
        "..............ooowww..",
        "wwooooqqqqqqqqqoww....",
        ".woooooooooooooow.....",
        "......oowwwwwwoo......",
        ".....d..d.....d..d....",
        "....d....d...d....d...",
    ])
    static let foxTrot2 = HCSprite([
        "................d..d..",
        "................oooo..",
        "...............ooooood",
        "..............ooowww..",
        ".wwoooqqqqqqqqqoww....",
        "wwooooooooooooooow....",
        "......oowwwwwwoo......",
        "......d.d.....dd......",
        ".....d...d....d.d.....",
    ])
    /// Sitting up, listening for the vole under the snow; the brush curled round the forepaws.
    static let foxSit = HCSprite([
        "......d..d..",
        "......oooo..",
        ".....ooooood",
        ".....oowww..",
        "....oowww...",
        "....qoww....",
        "...qqooow...",
        "...qooooo...",
        "..qooooooo..",
        "wwooooooodd.",
        ".wwoood.dd..",
    ])
    static let foxLeap = HCSprite([
        ".............d.d..",
        ".............oooo.",
        "............ooooood",
        "..........oooww...",
        "........qqoowd....",
        "......qqoooo.d....",
        "....oooowww.......",
        "..wooooo.d........",
        "wwoo.....d........",
        "w.................",
    ])
    /// Head-first in the snow: only the hindquarters and the brush show.
    static let foxDive = HCSprite([
        "ww........",
        ".wo.......",
        "..oo......",
        "..qoo.....",
        "...qooo...",
        "...qoooo.d",
        "....oooood",
        "....oooo..",
        ".....ooo..",
        ".....oow..",
    ])
    static let elkCow1 = HCSprite([
        "................k.k.",
        "...............eeee.",
        "...............eeeek",
        "..............kkk...",
        "..reeeeeeeeeekkk....",
        ".rreeeeeeeeeekk.....",
        ".rreeeeeeeeeeee.....",
        "..eeeeeeeeeeeee.....",
        "..ee.e.....e.ee.....",
        "..k..k.....k..k.....",
        "..k..k.....k..k.....",
        "..k..k.....k..k.....",
    ])
    static let elkCow2 = HCSprite([
        "................k.k.",
        "...............eeee.",
        "...............eeeek",
        "..............kkk...",
        "..reeeeeeeeeekkk....",
        ".rreeeeeeeeeekk.....",
        ".rreeeeeeeeeeee.....",
        "..eeeeeeeeeeeee.....",
        "..e.ee.....ee.e.....",
        ".k...k....k...k.....",
        ".k....k...k....k....",
        ".k....k...k....k....",
    ])
    static let elkGraze = HCSprite([
        "....................",
        "....................",
        "....................",
        "....................",
        "..reeeeeeeeeekk.....",
        ".rreeeeeeeeeekkk....",
        ".rreeeeeeeeeeekkk...",
        "..eeeeeeeeeeee.kkk..",
        "..ee.e.....e.e.keee.",
        "..k..k.....k..k.eeek",
        "..k..k.....k..k.....",
        "..k..k.....k..k.....",
    ])
    static let bull1 = HCSprite([
        "...........a..a.a..a..",
        "............a.a.a.a...",
        ".............aaaaa....",
        "..............a.kk....",
        "................eeee..",
        "................eeeek.",
        "..............kkkk....",
        "..reeeeeeeeeekkkk.....",
        ".rreeeeeeeeeekkk......",
        ".rreeeeeeeeeeeee......",
        "..eeeeeeeeeeeeee......",
        "..ee.ee.....ee.e......",
        "..k...k.....k..k......",
        "..k...k.....k..k......",
        "..k...k.....k..k......",
    ])
    static let bull2 = HCSprite([
        "...........a..a.a..a..",
        "............a.a.a.a...",
        ".............aaaaa....",
        "..............a.kk....",
        "................eeee..",
        "................eeeek.",
        "..............kkkk....",
        "..reeeeeeeeeekkkk.....",
        ".rreeeeeeeeeekkk......",
        ".rreeeeeeeeeeeee......",
        "..eeeeeeeeeeeeee......",
        "..e.ee.......ee.e.....",
        ".k...k......k...k.....",
        ".k....k.....k....k....",
        ".k....k.....k....k....",
    ])
    /// The bugle: neck out, muzzle lifted, the antlers laid back along the shoulders.
    static let bullBugle = HCSprite([
        "......a...a.......ee..",
        ".......a.a.a.....eee..",
        "........aaaaa...eeek..",
        ".........a..akkkee....",
        "............kkkk......",
        "...........kkkkk......",
        "..........kkkkk.......",
        "..reeeeeeekkkkk.......",
        ".rreeeeeeeeekkk.......",
        ".rreeeeeeeeeeeee......",
        "..eeeeeeeeeeeeee......",
        "..ee.ee.....ee.e......",
        "..k...k.....k..k......",
        "..k...k.....k..k......",
        "..k...k.....k..k......",
    ])
    /// A robin on the grass, and with its head down pulling at a worm.
    static let robin = HCSprite([
        "..bb.",
        "bbbRR",
        ".bRR.",
        "..k..",
    ])
    static let robinPeck = HCSprite([
        ".....",
        "bbbb.",
        ".bRRb",
        "..k.b",
    ])
    static let marmotLie = HCSprite([
        "........mm.",
        ".mmmmmmmmlb",
        "mmmmmmmmml.",
        "dmmlllmmm..",
    ])
    static let marmotSit = HCSprite([
        "..mm.",
        ".mmlb",
        ".mll.",
        ".mll.",
        "mmll.",
        "mmml.",
        "dmmm.",
    ])
    static let hawk1 = HCSprite([
        "hh.......hh",
        ".hhhhwhhhh.",
        "....hhh....",
    ])
    static let hawk2 = HCSprite([
        "...........",
        "hhhhhwhhhhh",
        "h...hhh...h",
    ])
    static let owl = HCSprite([
        "O...O",
        "OOOOO",
        "OyOyO",
        "OOdOO",
        "OwOwO",
        "OOwOO",
        ".OOO.",
        ".d.d.",
    ])
    static let owlBlink = HCSprite([
        "O...O",
        "OOOOO",
        "OdOdO",
        "OOdOO",
        "OwOwO",
        "OOwOO",
        ".OOO.",
        ".d.d.",
    ])
    static let hareSit = HCSprite([
        "....H.H",
        "....HHH",
        ".HHHHHb",
        "HHHHHH.",
        "HHHHHH.",
        ".HH.HH.",
    ])
    static let hareHop = HCSprite([
        "......H.H",
        ".....HHHH",
        "..HHHHHHb",
        "HHHHHHH..",
        "H..HH..H.",
    ])
}
