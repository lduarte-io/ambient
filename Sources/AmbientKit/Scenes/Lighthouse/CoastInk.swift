import Foundation

// The coast is INDEXED pixel art (the koi-color and fireflies idiom): every layer paints palette slots
// ("inks") into one byte frame, and a single pass at the end turns inks into colours. So dusk deepening to
// night, a squall's grey, the moon silvering the rocks, are changes of PALETTE, never of drawing; and the
// beam's light is an ink-to-ink table (sky → warm haze, fog → lit fog, a crest → a gold crest), so the one
// warm light in the scene is always on-palette and only ever brightens.

enum CoastInk {
    /// The sky's bands, zenith first, down to the glow on the horizon: `sky0 + k`.
    static let sky0: UInt8 = 0
    static let skyBands = 6
    static let starDim: UInt8 = 6
    static let starBright: UInt8 = 7
    static let moonLit: UInt8 = 8
    static let moonMare: UInt8 = 9
    static let cloudDark: UInt8 = 10
    static let cloudLit: UInt8 = 11
    /// The water, darkest (a front face near the viewer) to lightest (a back slope catching the horizon):
    /// `sea0 + k`.
    static let sea0: UInt8 = 12
    static let seaLevels = 6
    static let crest: UInt8 = 18
    static let foamDim: UInt8 = 19
    static let foam: UInt8 = 20
    static let glint: UInt8 = 21
    static let rock0: UInt8 = 22
    static let rock1: UInt8 = 23
    static let rock2: UInt8 = 24
    static let rock3: UInt8 = 25
    static let turf: UInt8 = 26
    static let towerDark: UInt8 = 27
    static let tower: UInt8 = 28
    static let towerLit: UInt8 = 29
    static let iron: UInt8 = 30
    /// The one warm light, dimmest haze first, up to the lamp's own core: `warm1 + k`.
    static let warm1: UInt8 = 31
    static let warm2: UInt8 = 32
    static let warm3: UInt8 = 33
    static let warm4: UInt8 = 34
    static let warm5: UInt8 = 35
    static let fog1: UInt8 = 36
    static let fog2: UInt8 = 37
    static let shipRed: UInt8 = 38
    static let shipGreen: UInt8 = 39
    /// The tower's red bands (and the cottage roof), lit side and shade side.
    static let redLit: UInt8 = 40
    static let redDark: UInt8 = 41
    /// The farthest fog bank: darker than the nearer ones, so each bank's top reads against the one
    /// behind it.
    static let fog0: UInt8 = 42
    static let count = 43

    @inline(__always) static func sky(_ k: Int) -> UInt8 { sky0 &+ UInt8(clamp(k, 0, skyBands - 1)) }
    @inline(__always) static func sea(_ k: Int) -> UInt8 { sea0 &+ UInt8(clamp(k, 0, seaLevels - 1)) }

    static func isSea(_ i: UInt8) -> Bool { i >= sea0 && i <= glint }
    /// The headland's own inks: the beam passes over them, and a light behind the tower never shows on it.
    static func isLand(_ i: UInt8) -> Bool { (i >= rock0 && i <= iron) || i == redLit || i == redDark }

    /// What a pixel becomes in the beam's light of level 1, 2, 3 (index 0 is the identity). Light only
    /// ever brightens, so two lights overlapping read as the stronger.
    static let litBy: [[UInt8]] = {
        var t = [[UInt8]](repeating: (0..<256).map { UInt8($0) }, count: 4)
        func set(_ ink: UInt8, _ a: UInt8, _ b: UInt8, _ c: UInt8) {
            t[1][Int(ink)] = a; t[2][Int(ink)] = b; t[3][Int(ink)] = c
        }
        for k in 0..<skyBands { set(sky(k), warm1, warm2, warm3) }
        set(starDim, warm1, warm2, warm3)
        set(starBright, warm2, warm2, warm3)
        set(cloudDark, warm1, warm2, warm2)
        set(cloudLit, warm2, warm2, warm3)
        // On the water the light catches the slopes that face it and the crests; the troughs stay dark.
        set(sea(0), sea(0), sea(0), sea(0))
        set(sea(1), sea(1), sea(1), sea(2))
        set(sea(2), sea(2), sea(3), sea(3))
        set(sea(3), sea(4), warm1, warm1)
        set(sea(4), warm1, warm1, warm2)
        set(sea(5), warm1, warm2, warm3)
        set(crest, warm2, warm3, warm4)
        set(foamDim, warm2, warm3, warm4)
        set(foam, warm3, warm4, warm4)
        set(fog0, warm1, warm1, warm2)
        set(fog1, warm1, warm2, warm3)
        set(fog2, warm2, warm3, warm4)
        set(towerDark, tower, towerLit, towerLit)
        set(tower, towerLit, towerLit, warm3)
        set(towerLit, towerLit, warm3, warm3)
        set(iron, iron, rock2, towerDark)
        set(redDark, redDark, redLit, redLit)
        set(redLit, redLit, redLit, warm3)
        set(rock3, rock3, rock3, towerDark)
        set(warm1, warm1, warm2, warm3)
        set(warm2, warm2, warm3, warm3)
        set(warm3, warm3, warm3, warm4)
        set(warm4, warm4, warm4, warm5)
        return t
    }()

    /// The beam's light on the NEAR water (between the viewer and the tower), where the swells' lit backs
    /// are broad: its weakest light only brightens the water's blue and it turns warm in the beam's core,
    /// so the path it lays is gold on the crests, never a brown smear over a swell's back. Far out the
    /// backs are thin lines and `litBy` lays a warm path to the horizon.
    static let litNear: [[UInt8]] = {
        var t = litBy
        func set(_ ink: UInt8, _ a: UInt8, _ b: UInt8, _ c: UInt8) {
            t[1][Int(ink)] = a; t[2][Int(ink)] = b; t[3][Int(ink)] = c
        }
        set(sea(3), sea(4), sea(5), warm1)
        set(sea(4), sea(5), warm1, warm2)
        set(sea(5), sea(5), warm2, warm3)
        return t
    }()

    /// Mist lying over something: it only ever lightens — the dark water and rock under it take the
    /// fog's tone, the lit water a paler one, and crests, foam, glints and every light show through.
    static let mistOver: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        for k in 0..<4 { t[Int(sea(k))] = fog1 }
        t[Int(sea(4))] = fog2; t[Int(sea(5))] = fog2
        for i in rock0...rock3 { t[Int(i)] = fog1 }
        t[Int(fog0)] = fog1; t[Int(fog1)] = fog2
        t[Int(cloudDark)] = fog1
        return t
    }()

    /// The same light seen BEHIND the headland (a beam swung away from the viewer, its shaft passing
    /// behind the tower): the land's inks keep their own colour.
    static let litBehind: [[UInt8]] = litBy.map { row in
        var r = row
        for i in 0..<256 where isLand(UInt8(i)) { r[i] = UInt8(i) }
        return r
    }

    /// The 4×4 ordered-dither thresholds (0.03 … 0.97).
    @inline(__always) static func bayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }
}

/// The coast's light: a colour for every ink at dusk and at full night; how far a squall greys each one;
/// how much the moon silvers it.
enum CoastPalette {
    static let dusk: [UInt32] = [
        0x0A1230, 0x111C44, 0x1A2856, 0x2A3668, 0x44487C, 0x6A5888, // sky0–5 (a mauve glow on the horizon)
        0x55608C, 0xB0BADF,                                         // stars
        0xEDEAD2, 0xC3C0A8,                                         // moon
        0x1E2648, 0x7A6890,                                         // cloud dark, lit (the afterglow)
        0x040A1C, 0x08142E, 0x0E2246, 0x18345E, 0x244A78, 0x366290, // sea0–5
        0x5680AA, 0x687EA4, 0xC4D2E6, 0xDCE4F0,                     // crest, foam dim (both under the burn-in line), foam, glint
        0x04060E, 0x0B1020, 0x182034, 0x323E5C,                     // rock0–3
        0x14281E,                                                   // turf
        0x2E3656, 0x4E5878, 0x787A96,                               // the white tower: deep shade, shade, lit
        0x0A0C16,                                                   // iron (the outlines)
        0x5C4A54, 0x8A7260, 0xC49C5C, 0xF2D48C, 0xFFF6DC,           // warm1–5 (haze up to the lamp's core)
        0x3A4468, 0x646A90,                                         // fog
        0xC4473A, 0x52B26F,                                         // a ship's red and green
        0xA4403A, 0x62283A,                                         // the red bands, lit and shade
        0x2E365C,                                                   // the far fog bank
    ]
    static let night: [UInt32] = [
        0x040818, 0x070E26, 0x0B1634, 0x112246, 0x1A325C, 0x264472,
        0x56628E, 0xC9D2F0,
        0xEDEAD2, 0xC3C0A8,
        0x141E3E, 0x42568A,
        0x030716, 0x061028, 0x0A1C40, 0x122C58, 0x1C4270, 0x2C5A8A,
        0x4E7CA8, 0x647CA4, 0xC4D2E6, 0xDCE4F0,
        0x03040A, 0x090D1A, 0x141B2E, 0x2A3652,
        0x0E2019,
        0x283050, 0x485478, 0x747C9C,
        0x080A12,
        0x5A4850, 0x86705E, 0xC09A5C, 0xF0D088, 0xFFF6DC,
        0x2A3C5E, 0x4C6288,
        0xC4473A, 0x52B26F,
        0x9C3A3A, 0x5A2236,
        0x1C2A4C,
    ]

    /// Moonlight: everything it falls on moves this far toward a cool silver, at a full moon high up.
    static let silver = RGB(hex: 0x8A97C6)
    static let moonWeight: [Float] = {
        var w = [Float](repeating: 0, count: CoastInk.count)
        for k in 0..<CoastInk.skyBands { w[Int(CoastInk.sky(k))] = 0.05 }
        w[Int(CoastInk.cloudDark)] = 0.10; w[Int(CoastInk.cloudLit)] = 0.22
        for k in 0..<CoastInk.seaLevels { w[Int(CoastInk.sea(k))] = 0.05 + 0.025 * Float(k) }
        w[Int(CoastInk.crest)] = 0.14; w[Int(CoastInk.foamDim)] = 0.12
        w[Int(CoastInk.rock1)] = 0.08; w[Int(CoastInk.rock2)] = 0.12; w[Int(CoastInk.rock3)] = 0.20
        w[Int(CoastInk.turf)] = 0.08
        w[Int(CoastInk.tower)] = 0.10
        w[Int(CoastInk.fog0)] = 0.14; w[Int(CoastInk.fog1)] = 0.18; w[Int(CoastInk.fog2)] = 0.22
        return w
    }()

    /// How far a squall greys and darkens each ink (the warm light, the lamp and the ship's lights keep
    /// their colour).
    static let stormWeight: [Float] = {
        var w = [Float](repeating: 0, count: CoastInk.count)
        for k in 0..<CoastInk.skyBands { w[Int(CoastInk.sky(k))] = 0.75 }
        w[Int(CoastInk.starDim)] = 0.8; w[Int(CoastInk.starBright)] = 0.8
        w[Int(CoastInk.cloudDark)] = 0.7; w[Int(CoastInk.cloudLit)] = 0.6
        for k in 0..<CoastInk.seaLevels { w[Int(CoastInk.sea(k))] = 0.6 }
        w[Int(CoastInk.crest)] = 0.5; w[Int(CoastInk.foamDim)] = 0.35; w[Int(CoastInk.foam)] = 0.2
        w[Int(CoastInk.glint)] = 0.5
        for i in CoastInk.rock0...CoastInk.iron { w[Int(i)] = 0.35 }
        w[Int(CoastInk.redLit)] = 0.3; w[Int(CoastInk.redDark)] = 0.3
        w[Int(CoastInk.fog0)] = 0.5; w[Int(CoastInk.fog1)] = 0.5; w[Int(CoastInk.fog2)] = 0.5
        return w
    }()

    /// The colour of every ink for this much night (0 dusk … 1 full night), moonlight (0 … 1) and
    /// squall (0 … 1); `into` is reused, so a palette change allocates nothing.
    static func colors(night: Float, moon: Float, storm: Float, into out: inout [RGB]) {
        if out.count != CoastInk.count { out = Array(repeating: .black, count: CoastInk.count) }
        for i in 0..<CoastInk.count {
            var c = RGB(hex: dusk[i]).mixed(RGB(hex: Self.night[i]), night)
            c = c.mixed(silver, moonWeight[i] * moon * (1 - storm))
            let s = stormWeight[i] * storm
            if s > 0 {
                // Overcast: towards a darker blue-grey of the same brightness.
                let l = c.luminance * 255 * 0.78
                let grey = RGB(UInt8(clamp(l * 0.86, 0, 255)), UInt8(clamp(l * 0.92, 0, 255)), UInt8(clamp(l * 1.06, 0, 255)))
                c = c.mixed(grey, s)
            }
            out[i] = c
        }
    }
}

/// The frame the coast paints: one ink per pixel, drawn the right way round for a headland on the right;
/// the last pass mirrors it when the seed put the headland on the left.
final class CoastFrame {
    let width: Int
    let height: Int
    let ink: UnsafeMutablePointer<UInt8>

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        ink = .allocate(capacity: self.width * self.height)
        ink.initialize(repeating: 0, count: self.width * self.height)
    }

    deinit { ink.deallocate() }

    var count: Int { width * height }

    @inline(__always) func plot(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        ink[y * width + x] = c
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return ink[y * width + x]
    }

    /// Light a pixel by a table (an ink-to-ink map).
    @inline(__always) func map(_ x: Int, _ y: Int, _ table: UnsafePointer<UInt8>) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        ink[i] = table[Int(ink[i])]
    }
}
