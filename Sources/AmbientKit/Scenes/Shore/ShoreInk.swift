import Foundation

// The shore is INDEXED pixel art (the koi-color and lighthouse idiom): every layer paints palette slots
// ("inks") into one byte frame, and one pass at the end turns inks into the moment's colours. So the day
// turning — a pale dawn, noon, a gold evening, a moonlit night with phosphorescent foam — is a change of
// PALETTE, never of drawing; a shadow (a cloud, a gull, a bird) is an ink-to-ink table; and nothing on
// screen is ever off-palette.
//
// Burn-in (plan §4): every ink a large still area can wear — the water's ramp, the films, wet and dry
// sand, the things left on the sand — stays at or under luminance 0.5 at noon. Only what always moves is
// bright: foam, the sun's glitter, the caustic light, the second or two of sky in just-uncovered sand, a
// bird's belly.

enum ShoreInk {
    /// The water's ramp, darkest (far out) to lightest (over the sand): `deep`, then `water0 + k`.
    static let deep: UInt8 = 0
    static let water0: UInt8 = 1
    static let waterLevels = 7
    static let caustic: UInt8 = 8
    static let glint: UInt8 = 9
    static let glintDim: UInt8 = 10
    static let foam: UInt8 = 11
    static let foamMid: UInt8 = 12
    static let lace: UInt8 = 13
    static let foamShade: UInt8 = 14
    /// A sheet of swash over the sand: thin, then thicker.
    static let film0: UInt8 = 15
    static let film1: UInt8 = 16
    /// Sand, from glassy just-uncovered through wet and damp to dry.
    static let sheen: UInt8 = 17
    static let sheenDim: UInt8 = 18
    static let wet: UInt8 = 19
    static let damp: UInt8 = 20
    static let dry: UInt8 = 21
    static let dryDark: UInt8 = 22
    static let sandShade: UInt8 = 23
    static let wetShade: UInt8 = 24
    // What the sea leaves and who lives here.
    static let shell: UInt8 = 25
    static let shellDark: UInt8 = 26
    static let pebble: UInt8 = 27
    static let pebbleDark: UInt8 = 28
    static let weed: UInt8 = 29
    static let weedLight: UInt8 = 30
    static let crab: UInt8 = 31
    static let crabDark: UInt8 = 32
    static let birdBack: UInt8 = 33
    static let birdDark: UInt8 = 34
    static let birdBelly: UInt8 = 35
    static let jelly: UInt8 = 36
    static let jellyRing: UInt8 = 37
    static let star: UInt8 = 38
    static let starDark: UInt8 = 39
    // Under the water: weed on the bed, the fish of the shoal. And the gulls.
    static let kelp: UInt8 = 40
    static let kelpLight: UInt8 = 41
    static let fish: UInt8 = 42
    static let gullGrey: UInt8 = 43
    static let beak: UInt8 = 44
    /// Darker than the deep water: a swell's face far out, a shadow on the deep.
    static let trough: UInt8 = 45
    static let count = 46

    /// The base pass's level ramp: 0 deep, 1…7 water0…water6, 8 caustic.
    @inline(__always) static func level(_ l: Int) -> UInt8 {
        l <= 0 ? deep : l >= 8 ? caustic : water0 &+ UInt8(l - 1)
    }

    @inline(__always) static func isSea(_ i: UInt8) -> Bool { i <= caustic }
    @inline(__always) static func isSand(_ i: UInt8) -> Bool { i >= sheen && i <= wetShade }
    @inline(__always) static func isFoam(_ i: UInt8) -> Bool { i >= foam && i <= foamShade }

    /// In shadow (a cloud, a gull's shadow, a bird, a castle): each ink's darker partner.
    static let shaded: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(deep)] = trough
        t[Int(trough)] = trough
        t[Int(water0)] = deep
        for k in 1..<waterLevels { t[Int(water0) + k] = water0 &+ UInt8(max(0, k - 2)) }
        t[Int(caustic)] = water0 + 4
        t[Int(glint)] = glintDim; t[Int(glintDim)] = water0 + 5
        t[Int(foam)] = foamShade; t[Int(foamMid)] = foamShade; t[Int(lace)] = water0 + 4
        t[Int(foamShade)] = water0 + 5
        t[Int(film0)] = wetShade; t[Int(film1)] = water0 + 4
        t[Int(sheen)] = wetShade; t[Int(sheenDim)] = wetShade
        t[Int(wet)] = wetShade; t[Int(damp)] = wet; t[Int(dry)] = sandShade; t[Int(dryDark)] = sandShade
        t[Int(sandShade)] = wetShade; t[Int(wetShade)] = wetShade
        t[Int(shell)] = shellDark; t[Int(shellDark)] = wetShade
        t[Int(pebble)] = pebbleDark; t[Int(pebbleDark)] = wetShade
        t[Int(weed)] = wetShade; t[Int(weedLight)] = weed
        t[Int(crab)] = crabDark; t[Int(crabDark)] = wetShade
        t[Int(birdBack)] = sandShade; t[Int(birdDark)] = birdDark; t[Int(birdBelly)] = birdBack
        t[Int(jelly)] = sandShade; t[Int(jellyRing)] = shellDark
        t[Int(star)] = starDark; t[Int(starDark)] = wetShade
        t[Int(kelp)] = kelp; t[Int(kelpLight)] = kelp; t[Int(fish)] = fish
        t[Int(gullGrey)] = birdBack; t[Int(beak)] = crabDark
        return t
    }()

    /// One step lighter on the water: a crest catching the light.
    static let lifted: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(deep)] = water0
        t[Int(trough)] = deep
        for k in 0..<(waterLevels - 1) { t[Int(water0) + k] = water0 &+ UInt8(k + 1) }
        t[Int(water0) + waterLevels - 1] = caustic
        return t
    }()

    /// One step darker on the water: a wave's face, the step in front of a bore.
    static let sunk: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(deep)] = trough
        t[Int(water0)] = deep
        for k in 1..<waterLevels { t[Int(water0) + k] = water0 &+ UInt8(k - 1) }
        t[Int(caustic)] = water0 + 5
        return t
    }()

    /// The 4×4 ordered-dither thresholds (0.03 … 0.97).
    @inline(__always) static func bayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }
}

/// The shore's light: the inks' colours at five moments of the day, and the mix of them that the clock
/// asks for. The water, the foam and the sand are picked by hand for each key; the small things (shells,
/// birds, the crab) are the noon colours under each key's tint.
enum ShorePalette {
    static let noon: [UInt32] = [
        0x0E3860,                                                   // deep
        0x11446E, 0x13537D, 0x15648A, 0x187693, 0x1E8995, 0x2A958F, 0x439179, // water0–6
        0x6DB8A3,                                                   // caustic
        0xFFFBE6, 0xC4E8DF,                                         // glint, glintDim
        0xF3F8F1, 0xC9DED8, 0x86B5AB, 0x9BB2AE,                     // foam, foamMid, lace, foamShade
        0x588A7A, 0x359488,                                         // film0, film1
        0x9FBAC6, 0x6E7F86,                                         // sheen (the sky in the glassy sand), sheenDim
        0x664F38, 0x80633F, 0x9B7B4F, 0x86683F, 0x6B5946, 0x45372B, // wet, damp, dry, dryDark, sandShade, wetShade
        0x927A73, 0x6B544B,                                         // shell
        0x6F6B66, 0x4A4643,                                         // pebble
        0x3E3A1E, 0x5E5A2A,                                         // weed
        0xB3532E, 0x74301E,                                         // crab
        0x877E73, 0x2B2725, 0xD8D3CA,                               // bird back, dark, belly
        0x6D819C, 0xA3729B,                                         // jelly, its rings
        0xC5612B, 0x893C20,                                         // starfish
        0x12403E, 0x1F5F4A,                                         // kelp on the bed, its lighter fronds
        0x0A2A48,                                                   // a fish of the shoal, from above
        0x8E98A4, 0xE0A22C,                                         // a gull's grey wings, its bill and legs
        0x0A2B4E,                                                   // trough (every key darkens its own deep)
    ]

    /// The low evening sun: warm water, orange sand, cream foam, gold glitter.
    static let golden: [UInt32] = [
        0x0B2340,
        0x0E2C4A, 0x123858, 0x184766, 0x22586F, 0x356A72, 0x4E766E, 0x687C68,
        0x96A585,
        0xFFE29E, 0xF2B86E,
        0xFFF1DA, 0xEDCFAE, 0xB49B80, 0x998B86,
        0x84735E, 0x597668,
        0xE2B484, 0x91694A,
        0x573A25, 0x82532E, 0xA66E39, 0x8F5D30, 0x594537, 0x382922,
    ]

    /// After sunset: violet water, mauve sand, lavender foam, the afterglow's pink in the glitter.
    static let dusk: [UInt32] = [
        0x080E26,
        0x0C1532, 0x101C40, 0x16264E, 0x1E335C, 0x2A4266, 0x3A4E6A, 0x4E566C,
        0x6A6A86,
        0xFFB89C, 0xC98C9C,
        0xF2D9E3, 0xC7AFC6, 0x887B98, 0x6C6582,
        0x5C5367, 0x3E4E68,
        0xA98FB4, 0x5E4F6C,
        0x392D35, 0x4D3D44, 0x655159, 0x57454F, 0x3C3345, 0x29212E,
    ]

    /// Before sunrise: cool blue water warming to pink, pale rosy foam.
    static let dawn: [UInt32] = [
        0x283358,
        0x2E3C63, 0x35466D, 0x3D5277, 0x495F80, 0x586C86, 0x687886, 0x788080,
        0x9AA4B4,
        0xFFDAC2, 0xE2B2BA,
        0xFBEBEF, 0xD7C6D5, 0x9C98AF, 0x86869F,
        0x75717E, 0x4E6680,
        0xC9B2C6, 0x7A6879,
        0x48393F, 0x624E57, 0x7E666B, 0x6E585F, 0x4C4357, 0x312839,
    ]

    /// A moonlit night: deep blue, silver glitter, and the foam alight with phosphorescence.
    static let night: [UInt32] = [
        0x020812,
        0x030B1A, 0x051226, 0x081A32, 0x0B243E, 0x102F48, 0x173A50, 0x203F52,
        0x2A4A5E,
        0xDDE8FF, 0x8EA4CC,
        0x7DF5D5, 0x3FC3A2, 0x1F7A6F, 0x2A6A6A,
        0x1F2B39, 0x15314A,
        0x4C648E, 0x27314C,
        0x161A26, 0x1E2331, 0x2C3141, 0x262B39, 0x161A28, 0x0F121C,
    ]

    /// How each key tints the small things (noon's colours × this).
    static let tints: [(Float, Float, Float)] = [(1, 1, 1), (1.10, 0.84, 0.62), (0.62, 0.52, 0.70),
                                                 (0.80, 0.72, 0.84), (0.22, 0.27, 0.42)]

    /// The five keys as whole palettes, in the order noon, golden, dusk, dawn, night.
    static let keys: [[RGB]] = {
        let scenes = [noon, golden, dusk, dawn, night]
        return scenes.enumerated().map { k, hex in
            (0..<ShoreInk.count).map { i -> RGB in
                if i == Int(ShoreInk.trough) { return RGB(hex: hex[Int(ShoreInk.deep)]).mixed(.black, 0.3) }
                if i < hex.count { return RGB(hex: hex[i]) }
                let c = RGB(hex: noon[i]), t = tints[k]
                return RGB(UInt8(clamp(Float(c.r) * t.0, 0, 255)), UInt8(clamp(Float(c.g) * t.1, 0, 255)),
                           UInt8(clamp(Float(c.b) * t.2, 0, 255)))
            }
        }
    }()

    /// A night with no moon: the same, darker — all but the phosphorescence, which shows the more.
    static let darkNight: [RGB] = keys[4].enumerated().map { i, c in
        let ink = UInt8(i)
        if ink == ShoreInk.foam || ink == ShoreInk.foamMid || ink == ShoreInk.lace { return c }
        if ink == ShoreInk.glint || ink == ShoreInk.glintDim { return c.mixed(RGB(hex: 0x203048), 0.7) }
        return c.mixed(.black, 0.38)
    }

    /// The weights of the keys (noon, golden, dusk, dawn, night) for this clock.
    static func weights(_ clock: ShoreClock) -> (Float, Float, Float, Float, Float) {
        let e = clock.sunElevation
        let evening = clock.isEvening
        var w: (Float, Float, Float, Float, Float) = (0, 0, 0, 0, 0)
        func low(_ a: Float) {
            // The low sun: gold in the evening, a softer gold-and-rose in the morning.
            if evening { w.1 += a } else { w.1 += a * 0.5; w.3 += a * 0.5 }
        }
        func twilight(_ a: Float) { if evening { w.2 += a } else { w.3 += a } }
        if e >= 24 {
            w.0 = 1
        } else if e >= 6 {
            let t = Float((e - 6) / 18)
            w.0 = t; low(1 - t)
        } else if e >= -3 {
            let t = Float((e + 3) / 9)
            low(t); twilight(1 - t)
        } else if e >= -11 {
            let t = Float((e + 11) / 8)
            twilight(t); w.4 = 1 - t
        } else {
            w.4 = 1
        }
        return w
    }

    /// The colour of every ink for this clock and moonlight (0 … 1); `into` is reused.
    static func colors(_ clock: ShoreClock, moon: Float, into out: inout [RGB]) {
        if out.count != ShoreInk.count { out = Array(repeating: .black, count: ShoreInk.count) }
        let w = weights(clock)
        // The weights by key, read from the tuple (no array: this runs every frame).
        @inline(__always) func weight(_ k: Int) -> Float {
            switch k { case 0: return w.0; case 1: return w.1; case 2: return w.2; case 3: return w.3; default: return w.4 }
        }
        for i in 0..<ShoreInk.count {
            var r: Float = 0, g: Float = 0, b: Float = 0
            for k in 0..<5 {
                let wk = weight(k)
                guard wk > 0 else { continue }
                let c = k == 4 ? darkNight[i].mixed(keys[4][i], moon) : keys[k][i]
                r += Float(c.r) * wk; g += Float(c.g) * wk; b += Float(c.b) * wk
            }
            out[i] = RGB(UInt8(clamp(r.rounded(), 0, 255)), UInt8(clamp(g.rounded(), 0, 255)),
                         UInt8(clamp(b.rounded(), 0, 255)))
        }
    }
}

/// The frame the shore paints: one ink per pixel.
final class ShoreFrame {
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

    /// Re-ink a pixel through a table (a shadow, a lift).
    @inline(__always) func map(_ x: Int, _ y: Int, _ table: UnsafePointer<UInt8>) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        ink[i] = table[Int(ink[i])]
    }
}

/// The ink tables as raw pointers, for the hot loops.
enum ShoreTables {
    nonisolated(unsafe) static let shaded: UnsafeMutablePointer<UInt8> = pointer(ShoreInk.shaded)
    nonisolated(unsafe) static let lifted: UnsafeMutablePointer<UInt8> = pointer(ShoreInk.lifted)
    nonisolated(unsafe) static let sunk: UnsafeMutablePointer<UInt8> = pointer(ShoreInk.sunk)

    static func pointer(_ a: [UInt8]) -> UnsafeMutablePointer<UInt8> {
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: a.count)
        p.initialize(from: a, count: a.count)
        return p
    }
}
