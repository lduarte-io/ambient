import Foundation

// The small animals are pixel sprites drawn in code: each a few rows of letters (a letter is an ink),
// facing up the page, with no outline of its own. `PondStampPainter` turns one to any heading, then gives it
// its dark outline afterwards — so the outline is always one clean pixel however the sprite is turned.

struct PondStamp {
    let w: Int
    let h: Int
    let cells: [UInt8]

    init(_ rows: [String]) {
        h = rows.count
        w = rows.map(\.count).max() ?? 0
        var c = [UInt8](repeating: 0, count: max(1, w * h))
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() { c[y * w + x] = Self.key[ch] ?? 0 }
        }
        cells = c
    }

    static let key: [Character: UInt8] = [
        "G": Ink.padHi, "g": Ink.padLight, "d": Ink.padMid, "v": Ink.padVein, "x": Ink.padDark,
        "Y": Ink.yellow, "o": Ink.gold, "O": Ink.goldSh, "k": Ink.outline,
        "W": Ink.white, "w": Ink.whiteSh, "B": Ink.brown, "b": Ink.brownSh,
        "r": Ink.hi, "R": Ink.hiSh, "p": Ink.pink, "P": Ink.pinkDark,
        "t": Ink.blue, "T": Ink.blueSh, "L": Ink.blueLt, "f": Ink.fin, "F": Ink.finSh, "s": Ink.sumi,
    ]
}

/// The animals, drawn at the size they are shown (about one stamp pixel to a screen pixel on the Pro):
/// big enough to read from across the room. Anything that sits still for long (the basking turtle) keeps
/// to inks under the burn-in bar; the frog and the ducks move on often enough to be bright.
enum PondSprites {
    /// The frog at rest: two big bulging eyes on top of a broad head, a speckled back, the front legs
    /// out at its sides and the long hind legs folded beside it.
    static let frogSit = PondStamp([
        "..oYo...oYo..",
        ".oYkYo.oYkYo.",
        ".gYYYgGgYYYg.",
        "..gGGGGGGGg..",
        ".dgGGGGGGGgd.",
        "ddgGvGGGvGgdd",
        "d.gGGGGGGGg.d",
        "..gGGvGvGGg..",
        ".dgGGGGGGGgd.",
        "ddgGvGGGvGgdd",
        "dd.gGGGGGg.dd",
        ".dd.ggggg.dd.",
        "..ddd...ddd..",
    ])
    /// The same, its pale throat blown out between its eyes.
    static let frogPuff = PondStamp([
        "..oYoWWWoYo..",
        ".oYkYWWWYkYo.",
        ".gYYYgWgYYYg.",
        "..gGGGGGGGg..",
        ".dgGGGGGGGgd.",
        "ddgGvGGGvGgdd",
        "d.gGGGGGGGg.d",
        "..gGGvGvGGg..",
        ".dgGGGGGGGgd.",
        "ddgGvGGGvGgdd",
        "dd.gGGGGGg.dd",
        ".dd.ggggg.dd.",
        "..ddd...ddd..",
    ])
    /// Mid-leap (and kicking under water): stretched long, the hind legs straight out behind.
    static let frogLeap = PondStamp([
        "..oYo...oYo..",
        ".oYkYo.oYkYo.",
        ".gYYYgGgYYYg.",
        "d.gGGGGGGGg.d",
        "d.gGvGGGvGg.d",
        "..gGGGGGGGg..",
        "..gGGvGvGGg..",
        "...gGGGGGg...",
        "....gGGGg....",
        "...dd.g.dd...",
        "...d.....d...",
        "..dd.....dd..",
        "..d.......d..",
        ".dd.......dd.",
        ".d.........d.",
        "dd.........dd",
    ])
    /// The turtle mid-stroke (flipped for the other stroke): a domed brown shell of scutes, a green head
    /// with a red patch behind each eye, four paddling legs and a stub of tail. All under the burn-in bar
    /// (it basks in one place for minutes).
    static let turtle = PondStamp([
        "......ddd......",
        ".....dkdkd.....",
        ".....rdddr.....",
        "......ddd......",
        ".dd.bbbbbbb.dd.",
        ".ddbBBbBbBBbdd.",
        "..bBBBbBbBBBb..",
        ".bBBbbbBbbbBBb.",
        ".bBbBBbbbBBbBb.",
        ".bBbBBbBbBBbBb.",
        ".bBbBBbbbBBbBb.",
        ".bBBbbbBbbbBBb.",
        "..bBBBbBbBBBb..",
        ".ddbBBbBbBBbdd.",
        ".dd.bbbbbbb.dd.",
        "......bdb......",
        ".......d.......",
    ])
    /// Head and legs pulled in.
    static let shell = PondStamp([
        "...............",
        "...............",
        "...............",
        "...............",
        "....bbbbbbb....",
        "...bBBbBbBBb...",
        "..bBBBbBbBBBb..",
        ".bBBbbbBbbbBBb.",
        ".bBbBBbbbBBbBb.",
        ".bBbBBbBbBBbBb.",
        ".bBbBBbbbBBbBb.",
        ".bBBbbbBbbbBBb.",
        "..bBBBbBbBBBb..",
        "...bBBbBbBBb...",
        "....bbbbbbb....",
        "...............",
        "...............",
    ])
    /// The mother duck from above, a mallard hen: an orange bill, a dark eye-stripe, a mottled brown
    /// back, the blue speculum on each wing and a pale tail.
    static let duck = PondStamp([
        "......o......",
        ".....ooo.....",
        ".....oOo.....",
        "....ObbbO....",
        "...OObbbOO...",
        "...kObbbOk...",
        "...OOObOOO...",
        "....BOOOB....",
        "....BBBBB....",
        "...BBBBBBB...",
        "..BBwBBBwBB..",
        ".BBwBBbBBwBB.",
        ".BwBBbBbBBwB.",
        "BBBbBBBBBbBBB",
        "BtTBbBBBbBTtB",
        "BtTBBbBbBBTtB",
        "BBtBbBBBbBtBB",
        ".BBbBBbBBbBB.",
        ".bBBbBBBbBBb.",
        "..bBbBbBbBb..",
        "...bBBwBBb...",
        "....bwwwb....",
        ".....www.....",
    ])
    /// A duckling: a round yellow ball of fluff with a little bill and two dark eyes.
    static let duckling = PondStamp([
        "....o....",
        "...ooo...",
        "..YYYYY..",
        ".YkYYYkY.",
        "..YYYYY..",
        "...YYY...",
        "..YYYYY..",
        ".YYYOYYY.",
        ".YYOYOYY.",
        "..YYYYY..",
        "...YYY...",
    ])
    /// A damselfly in flight: big blue eyes, a long thin ringed body, four pale wings spread.
    static let damselFly = PondStamp([
        "LkL",
        ".t.",
        "fTf",
        "f.f",
        ".t.",
        ".T.",
        ".t.",
        ".T.",
        ".t.",
    ])
    /// Perched: the wings folded along its back.
    static let damselRest = PondStamp([
        "LkL",
        ".t.",
        "fTf",
        "ftf",
        "fTf",
        ".T.",
        ".t.",
        ".T.",
        ".t.",
    ])
    /// A snail creeping over a pad: a coiled brown shell, its pale body and two feelers out in front.
    static let snail = PondStamp([
        "f.f",
        "fff",
        "bBb",
        "BOB",
        "bBb",
        ".f.",
    ])
    /// Baby koi: a tiny fish each, head, body and a forked tail, in four colourings.
    static let fry: [PondStamp] = [
        PondStamp([".W.", "WrW", "rWr", "WrW", ".W.", ".f.", "f.f"]),   // kohaku
        PondStamp([".r.", "rrr", "ror", "rrr", ".r.", ".f.", "f.f"]),   // orange
        PondStamp([".Y.", "YoY", "YYY", "YoY", ".Y.", ".o.", "o.o"]),   // ogon
        PondStamp([".W.", "WWW", "WsW", "WWW", ".W.", ".f.", "f.f"]),   // white with a black spot
    ]
    static let butterflyOpen = PondStamp([
        "WW.k.WW",
        "WWWkWWW",
        ".WWkWW.",
        "WWrkrWW",
        ".W.k.W.",
    ])
    static let butterflyShut = PondStamp([
        "...k...",
        "..WkW..",
        "..WkW..",
        "..WkW..",
        "...k...",
    ])
    /// A fallen maple leaf, red.
    static let maple = PondStamp([
        "...r...",
        ".r.r.r.",
        ".rrrrr.",
        "rrrRrrr",
        ".rrRrr.",
        "..rRr..",
        "...R...",
    ])
}

final class PondStampPainter {
    static let side = 72
    private let buf: UnsafeMutablePointer<UInt8>

    init() {
        buf = .allocate(capacity: Self.side * Self.side)
        buf.initialize(repeating: 0, count: Self.side * Self.side)
    }

    deinit { buf.deallocate() }

    /// Paint `s` centred at `p`, its top row facing `heading`. `outline` 0 leaves it bare; `remap` swaps
    /// its inks (a blink, the same thing under water); `shadow` first darkens what is under it, offset.
    func draw(_ s: PondStamp, at p: Vec2, heading: Double, scale: Double, flip: Bool = false, into c: IndexCanvas,
              outline: UInt8 = Ink.outline, remap: [UInt8]? = nil, shadow: Vec2? = nil) {
        guard p.isFinite, heading.isFinite, scale > 0.05, s.w > 0, s.h > 0 else { return }
        let f = Vec2.angle(heading), sd = f.perpendicular
        let cx = Double(s.w / 2) + 0.5, cy = Double(s.h / 2) + 0.5
        // The working square reaches the sprite's farthest corner, turned any way, and its outline.
        let corner = (max(cx, Double(s.w) - cx) * max(cx, Double(s.w) - cx)
            + max(cy, Double(s.h) - cy) * max(cy, Double(s.h) - cy)).squareRoot()
        let r = min(Self.side / 2 - 1, Int((corner * scale).rounded(.up)) + 2)
        let n = 2 * r + 1
        let inv = 1 / scale
        let buf = self.buf
        s.cells.withUnsafeBufferPointer { cells in
            for y in 0..<n {
                let dy = Double(y - r)
                for x in 0..<n {
                    let dx = Double(x - r)
                    let along = (dx * f.x + dy * f.y) * inv, side = (dx * sd.x + dy * sd.y) * inv
                    let col = Int((cx + (flip ? -side : side)).rounded(.down)), row = Int((cy - along).rounded(.down))
                    buf[y * n + x] = col >= 0 && col < s.w && row >= 0 && row < s.h ? cells[row * s.w + col] : 0
                }
            }
        }
        if outline != 0 {
            for y in 0..<n {
                for x in 0..<n where buf[y * n + x] == 0 {
                    let a = x > 0 ? buf[y * n + x - 1] : 0, b = x < n - 1 ? buf[y * n + x + 1] : 0
                    let u = y > 0 ? buf[(y - 1) * n + x] : 0, d = y < n - 1 ? buf[(y + 1) * n + x] : 0
                    if (a != 0 && a != 255) || (b != 0 && b != 255) || (u != 0 && u != 255) || (d != 0 && d != 255) {
                        buf[y * n + x] = 255
                    }
                }
            }
        }
        let ox = ifloor(p.x) - r, oy = ifloor(p.y) - r
        if let sh = shadow {
            let sx = Int(sh.x.rounded()), sy = Int(sh.y.rounded())
            for y in 0..<n {
                for x in 0..<n where buf[y * n + x] != 0 { c.shade(ox + x + sx, oy + y + sy) }
            }
        }
        for y in 0..<n {
            for x in 0..<n {
                let v = buf[y * n + x]
                if v == 0 { continue }
                c.plot(ox + x, oy + y, v == 255 ? outline : (remap?[Int(v)] ?? v))
            }
        }
    }
}
