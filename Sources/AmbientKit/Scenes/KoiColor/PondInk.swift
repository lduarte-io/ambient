import Foundation

// The colour pond is INDEXED pixel art: every layer paints palette slots ("inks") into a byte canvas,
// and one pass at the end turns slots into colours. So nothing on screen is ever off-palette, a shadow
// is a slot-to-slot table, "under water" is a second slot for the same paint, glass is a third, and a
// change of light (a passing cloud, a shower) is a change of palette, not of drawing.

enum Ink {
    static let clear: UInt8 = 0        // transparent in a sprite; never reaches the screen
    // Water, deepest to shallowest, and the light on it.
    static let abyss: UInt8 = 1        // only ever a shadow on the deepest band
    static let water1: UInt8 = 2
    static let water2: UInt8 = 3
    static let water3: UInt8 = 4
    static let water4: UInt8 = 5
    static let water5: UInt8 = 6
    static let caustic: UInt8 = 7
    static let causticHi: UInt8 = 8
    // Koi.
    static let outline: UInt8 = 9
    static let white: UInt8 = 10
    static let whiteSh: UInt8 = 11
    static let hi: UInt8 = 12          // the red-orange of kohaku
    static let hiSh: UInt8 = 13
    static let sumi: UInt8 = 14        // koi black
    static let gold: UInt8 = 15
    static let goldSh: UInt8 = 16
    static let yellow: UInt8 = 17
    static let blue: UInt8 = 18
    static let blueSh: UInt8 = 19
    static let blueLt: UInt8 = 20
    static let brown: UInt8 = 21
    static let brownSh: UInt8 = 22
    static let fin: UInt8 = 23
    static let finSh: UInt8 = 24
    // Lilypads and lotus.
    static let padDark: UInt8 = 25
    static let padVein: UInt8 = 26
    static let padMid: UInt8 = 27
    static let padLight: UInt8 = 28
    static let padHi: UInt8 = 29
    static let pink: UInt8 = 30
    static let pinkDark: UInt8 = 31
    static let pinkLight: UInt8 = 32
    // The same paints seen through water (a deep koi, a sinking leaf).
    static let subLight: UInt8 = 33
    static let subLightSh: UInt8 = 34
    static let subWarm: UInt8 = 35
    static let subWarmSh: UInt8 = 36
    static let subGold: UInt8 = 37
    static let subCool: UInt8 = 38
    static let subDark: UInt8 = 39
    // The bank: stones, moss, the sandy shallows with their pebbles, the jetty's wood, the irises.
    static let stoneDark: UInt8 = 40
    static let stone: UInt8 = 41
    static let stoneLight: UInt8 = 42
    static let mossDark: UInt8 = 43
    static let moss: UInt8 = 44
    static let sand: UInt8 = 45        // the shallowest water, over sand
    static let sandDeep: UInt8 = 46    // a step out
    static let pebble: UInt8 = 47
    static let wood: UInt8 = 48
    static let woodDark: UInt8 = 49
    static let iris: UInt8 = 50
    static let irisDark: UInt8 = 51
    // Lights that keep their own colour whatever the hour: a firefly, its halo, the lantern on the water.
    static let glow: UInt8 = 52
    static let glowDim: UInt8 = 53
    static let lampWater: UInt8 = 54
    static let count = 55

    /// Inks the hour does not dim.
    static func selfLit(_ i: Int) -> Bool { i >= Int(glow) && i <= Int(lampWater) }

    /// The slot the pond floor takes under a shadow (a koi's, a pad's, the bank's): a depth band darker.
    static let floorShadow: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(water1)] = abyss; t[Int(water2)] = water1; t[Int(water3)] = water2
        t[Int(water4)] = water3; t[Int(water5)] = water4
        t[Int(sand)] = sandDeep; t[Int(sandDeep)] = water4; t[Int(pebble)] = water3
        return t
    }()

    /// The slot a paint takes when it is under water.
    static let submerged: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        for i in [white, yellow, blueLt, fin, pinkLight] { t[Int(i)] = subLight }
        for i in [whiteSh, finSh, pink] { t[Int(i)] = subLightSh }
        for i in [hi] { t[Int(i)] = subWarm }
        for i in [hiSh, brown, pinkDark] { t[Int(i)] = subWarmSh }
        for i in [gold, padLight, padHi] { t[Int(i)] = subGold }
        for i in [goldSh] { t[Int(i)] = subWarmSh }
        for i in [blue, padMid] { t[Int(i)] = subCool }
        for i in [blueSh, sumi, outline, brownSh, padDark, padVein] { t[Int(i)] = subDark }
        return t
    }()

    /// The slot a paint takes seen through a dragonfly's wing: the same thing, lit (glass catches the
    /// sky), so the wing reads as clear and the pond shows through it.
    static let glazed: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(abyss)] = water2; t[Int(water1)] = water3; t[Int(water2)] = water4
        t[Int(water3)] = water5; t[Int(water4)] = caustic; t[Int(water5)] = caustic
        t[Int(caustic)] = causticHi
        t[Int(padDark)] = padMid; t[Int(padVein)] = padMid; t[Int(padMid)] = padLight; t[Int(padLight)] = padHi
        t[Int(pinkDark)] = pink; t[Int(pink)] = pinkLight
        t[Int(hiSh)] = hi; t[Int(goldSh)] = gold; t[Int(gold)] = yellow
        t[Int(blueSh)] = blue; t[Int(blue)] = blueLt
        t[Int(whiteSh)] = white; t[Int(finSh)] = fin
        t[Int(subDark)] = subCool; t[Int(subCool)] = subLightSh; t[Int(subLightSh)] = subLight
        return t
    }()

    /// The slot a paint takes in something's shadow (things on the surface: a falling leaf, the
    /// dragonfly). Shadows on the pond floor come from the depth map instead.
    static let shaded: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(water1)] = abyss; t[Int(water2)] = water1; t[Int(water3)] = water2
        t[Int(water4)] = water3; t[Int(water5)] = water4
        t[Int(caustic)] = water3; t[Int(causticHi)] = caustic
        t[Int(white)] = whiteSh; t[Int(whiteSh)] = subLightSh
        t[Int(hi)] = hiSh; t[Int(hiSh)] = subWarmSh
        t[Int(gold)] = goldSh; t[Int(yellow)] = gold; t[Int(goldSh)] = brownSh
        t[Int(blue)] = blueSh; t[Int(blueLt)] = blue
        t[Int(brown)] = brownSh
        t[Int(fin)] = finSh; t[Int(finSh)] = subLightSh
        t[Int(padHi)] = padLight; t[Int(padLight)] = padMid; t[Int(padMid)] = padVein; t[Int(padVein)] = padDark
        t[Int(pinkLight)] = pink; t[Int(pink)] = pinkDark
        t[Int(subLight)] = subLightSh; t[Int(subWarm)] = subWarmSh; t[Int(subGold)] = subWarmSh
        t[Int(subCool)] = subDark
        t[Int(stoneLight)] = stone; t[Int(stone)] = stoneDark; t[Int(moss)] = mossDark
        t[Int(sand)] = sandDeep; t[Int(sandDeep)] = water4; t[Int(pebble)] = water3
        t[Int(wood)] = woodDark; t[Int(iris)] = irisDark; t[Int(lampWater)] = woodDark
        return t
    }()
}

/// One light on the pond: a colour for every ink.
struct PondPalette {
    var colors: [RGB]

    init(_ hex: [UInt32]) {
        precondition(hex.count == Ink.count)
        colors = hex.map { RGB(hex: $0) }
    }

    /// Midday: deep teal-green water, pale aqua light, koi in their true colours.
    static let day = PondPalette([
        0x000000,
        0x06212B, 0x0A2F38, 0x0E3F45, 0x135150, 0x1A635C, 0x227467,   // abyss, water 1–5
        0x4DB3A1, 0xA4ECD8,                                           // caustic, causticHi
        0x0D1320,                                                     // outline
        0xF6EFE0, 0xCBC1B1,                                           // white
        0xE8502A, 0xB4322B,                                           // hi
        0x2B2632,                                                     // sumi
        0xF0AC2C, 0xC07C26, 0xFADB66,                                 // gold, goldSh, yellow
        0x5F8FC4, 0x3B6096, 0xA6CBE4,                                 // blue, blueSh, blueLt
        0xA26D3E, 0x744828,                                           // brown
        0xB7DED1, 0x74AFA2,                                           // fin
        0x103728, 0x1D6638, 0x2C8743, 0x4FAA4A, 0x97D96A,             // pad dark → hi
        0xF297B6, 0xD2588A, 0xFDD5E0,                                 // pink, pinkDark, pinkLight
        0x6CA596, 0x4F8A7F, 0x9A5E4C, 0x6E4643, 0x8C8E4E, 0x3E6E86, 0x0F2D36, // submerged
        0x2C3839, 0x52615C, 0x748272,                                 // stone dark, mid, light
        0x1F4A2C, 0x3A7A3C,                                           // moss
        0x558868, 0x3A7A68, 0x2B5B55,                                 // sand, sandDeep, pebble
        0x8A6238, 0x5A3C22,                                           // wood
        0x8B6FD6, 0x5A3F9E,                                           // iris
        0xE9F58A, 0x8FA84A, 0xA87236,                                 // glow, its halo, the lamp on water
    ])

    /// The last light: everything warmed, the water gone plum, the light web amber.
    static let dusk: PondPalette = {
        var p = day
        let warm = RGB(hex: 0xF08A4B), plum = RGB(hex: 0x4A2F5C)
        for i in 1..<Ink.count where !Ink.selfLit(i) {
            let c = p.colors[i]
            let wet = (i >= Int(Ink.abyss) && i <= Int(Ink.water5)) || (i >= Int(Ink.sand) && i <= Int(Ink.pebble))
            p.colors[i] = wet ? c.mixed(plum, 0.36).mixed(warm, 0.10) : c.mixed(warm, 0.22).mixed(plum, 0.14)
        }
        p.colors[Int(Ink.caustic)] = RGB(hex: 0xC98458)
        p.colors[Int(Ink.causticHi)] = RGB(hex: 0xFFCB86)
        return p
    }()

    /// A moonlit night: everything sunk toward navy, the light web a few pale blue glints.
    static let night: PondPalette = {
        var p = day
        let navy = RGB(hex: 0x0B1430)
        for i in 1..<Ink.count where !Ink.selfLit(i) { p.colors[i] = p.colors[i].mixed(navy, 0.6) }
        p.colors[Int(Ink.caustic)] = RGB(hex: 0x3B5C8C)
        p.colors[Int(Ink.causticHi)] = RGB(hex: 0x9DB4D8)
        return p
    }()

    func mixed(_ other: PondPalette, _ t: Float) -> PondPalette {
        var p = self
        for i in 0..<Ink.count { p.colors[i] = colors[i].mixed(other.colors[i], t) }
        return p
    }
}

/// A byte canvas of inks. y down, origin top-left.
final class IndexCanvas {
    let width: Int
    let height: Int
    let px: UnsafeMutablePointer<UInt8>

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        px = .allocate(capacity: self.width * self.height)
        px.initialize(repeating: 0, count: self.width * self.height)
    }

    deinit { px.deallocate() }

    var count: Int { width * height }

    func fill(_ ink: UInt8) { px.update(repeating: ink, count: count) }

    func copy(from other: IndexCanvas) {
        precondition(other.count == count)
        px.update(from: other.px, count: count)
    }

    @inline(__always)
    func plot(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        px[y * width + x] = ink
    }

    @inline(__always)
    func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return px[y * width + x]
    }

    /// Paint only where the sprite is still empty (how an outline goes on without eating the fill).
    @inline(__always)
    func plotIfClear(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        if px[i] == 0 { px[i] = ink }
    }

    /// Darken what is there by the shadow table.
    @inline(__always)
    func shade(_ x: Int, _ y: Int) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        px[i] = Ink.shaded[Int(px[i])]
    }

    func line(from a: Vec2, to b: Vec2, _ ink: UInt8) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(4096, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            plot(ifloor(p.x), ifloor(p.y), ink)
        }
    }

    func disc(center c: Vec2, radius r: Double, _ ink: UInt8) {
        guard r >= 0, c.isFinite else { return }
        let ya = max(0, ifloor(c.y - r)), yb = min(height - 1, ifloor(c.y + r))
        let xa = max(0, ifloor(c.x - r)), xb = min(width - 1, ifloor(c.x + r))
        guard ya <= yb, xa <= xb else { return }
        let r2 = r * r
        for y in ya...yb {
            let dy = Double(y) + 0.5 - c.y
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.x
                if dx * dx + dy * dy <= r2 { px[y * width + x] = ink }
            }
        }
    }
}

/// The 4×4 ordered-dither thresholds as a plain table (0.03 … 0.97), for mixing two inks by a fraction.
enum Bayer {
    static let table: [Float] = Dither.bayer4
    /// `Dither.bayer4`'s sixteen ranks, a nibble each (rank i at bits 4i…4i+3), so a pixel loop reads
    /// its threshold with no lazy static and no bounds check (VX-1002); `at` equals `table` exactly.
    static let packed: UInt64 = 0x5D7F_91B3_6E4C_A280
    @inline(__always)
    static func at(_ x: Int, _ y: Int) -> Float {
        let i = ((y & 3) << 2) | (x & 3)
        return (Float((packed >> UInt64(i << 2)) & 15) + 0.5) / 16
    }
}
