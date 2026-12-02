import Foundation

// The planets scene is INDEXED pixel art, like the colour koi pond: every layer paints palette slots
// ("inks") into one byte canvas and a single pass at the end turns slots into colours, so nothing on
// screen is ever off the palette. Shading is a choice of ink from a material's ramp (night, dusk, mid,
// lit, highlight), hue-shifted the pixel-art way: shadows go to violet and plum, light goes to gold.
//
// 32-bit clean (this scene also runs compiled to WebAssembly, where `Int` is 32 bits): every hash and
// every wrap is on explicit UInt64 or a small Int, and the dice below never shift an Int past 30 bits.

enum PlanetsInk {
    static let clear: UInt8 = 0
    // Space and the nebula: a deep blue-violet night, two veils of colour (violet-magenta and teal).
    static let space0: UInt8 = 1
    static let space1: UInt8 = 2
    static let nebV1: UInt8 = 3
    static let nebV2: UInt8 = 4
    static let nebV3: UInt8 = 5
    static let nebV4: UInt8 = 6
    static let nebV5: UInt8 = 7
    static let nebT1: UInt8 = 8
    static let nebT2: UInt8 = 9
    static let nebT3: UInt8 = 10
    static let nebT4: UInt8 = 11
    // Starlight.
    static let starFaint: UInt8 = 12
    static let starDim: UInt8 = 13
    static let starMid: UInt8 = 14
    static let white: UInt8 = 15
    static let gold: UInt8 = 16
    static let cyan: UInt8 = 17
    static let pink: UInt8 = 18
    // The giant: its night side, the dusk shades every band shares, and each band's mid, lit and high.
    static let night0: UInt8 = 19
    static let night1: UInt8 = 20
    static let duskViolet: UInt8 = 21
    static let duskPlum: UInt8 = 22
    static let duskMauve: UInt8 = 23
    static let tanMid: UInt8 = 24
    static let tanLit: UInt8 = 25
    static let tanHi: UInt8 = 26
    static let creamMid: UInt8 = 27
    static let creamLit: UInt8 = 28
    static let creamHi: UInt8 = 29
    static let roseMid: UInt8 = 30
    static let roseLit: UInt8 = 31
    static let roseHi: UInt8 = 32
    static let plumMid: UInt8 = 33
    static let plumLit: UInt8 = 34
    static let plumHi: UInt8 = 35
    static let goldMid: UInt8 = 36
    static let goldLit: UInt8 = 37
    static let goldHi: UInt8 = 38
    static let stormMid: UInt8 = 39
    static let stormLit: UInt8 = 40
    static let spotMid: UInt8 = 41
    static let spotLit: UInt8 = 42
    static let spotHi: UInt8 = 43
    // The rings: four ringlet colours, each dim, mid, lit and high (a ring in the giant's shadow is night1).
    static let lilacDim: UInt8 = 44
    static let lilacMid: UInt8 = 45
    static let lilacLit: UInt8 = 46
    static let rRoseDim: UInt8 = 47
    static let rRoseMid: UInt8 = 48
    static let rRoseLit: UInt8 = 49
    static let tealDim: UInt8 = 50
    static let tealMid: UInt8 = 51
    static let tealLit: UInt8 = 52
    static let paleDim: UInt8 = 53
    static let paleMid: UInt8 = 54
    static let paleLit: UInt8 = 55
    // The moons: an icy one and an ember one.
    static let iceDark: UInt8 = 56
    static let iceMid: UInt8 = 57
    static let iceLit: UInt8 = 58
    static let emberDark: UInt8 = 59
    static let emberMid: UInt8 = 60
    static let emberLit: UInt8 = 61
    // Visitors: the comet's blues, the aurora, the rocket's red.
    static let cometBlue: UInt8 = 62
    static let cometDeep: UInt8 = 63
    static let auroraGreen: UInt8 = 64
    static let auroraTeal: UInt8 = 65
    static let rocketRed: UInt8 = 66
    // The ringlets' high step: only when the sun stands high over the rings.
    static let lilacHi: UInt8 = 67
    static let rRoseHi: UInt8 = 68
    static let tealHi: UInt8 = 69
    static let paleHi: UInt8 = 70
    // The nebula's densest knots (still under the burn-in bar: it drifts slowly).
    static let nebV6: UInt8 = 71
    static let nebT5: UInt8 = 72
    static let count = 73

    /// The colours, one per ink.
    static let hex: [UInt32] = [
        0x000000,
        0x0A0A22, 0x10102F,                                           // space
        0x191547, 0x2A1A5C, 0x45207A, 0x6E2789, 0x9C3290,             // violet veil
        0x0E1D45, 0x102E5A, 0x134870, 0x176A88,                       // teal veil
        0x2E3270, 0x5A60A8, 0x9AA6EA,                                 // starFaint, starDim, starMid
        0xFFFFFF, 0xFFE08A, 0x8CF0FF, 0xFFA6D6,                       // white, gold, cyan, pink
        0x120E30, 0x1C1442,                                           // night 0, 1
        0x33195A, 0x52215F, 0x6E3466,                                 // dusk violet, plum, mauve
        0xA8382E, 0xD8542A, 0xFF9A40,                                 // tangerine
        0x904860, 0xD2646A, 0xFFD6A6,                                 // cream (salmon lit, cream in the sun)
        0x8E2A68, 0xC2407A, 0xFF7EAA,                                 // rose
        0x4F2A7C, 0x7B3C96, 0xB060B4,                                 // plum
        0x9A4C2A, 0xCC7020, 0xFFD060,                                 // gold (amber lit, gold in the sun)
        0xCBA6C2, 0xFFEEDD,                                           // storm white
        0x9A2236, 0xDF3B2F, 0xFF7650,                                 // the red spot
        0x3E3478, 0x5E50A6, 0x8670D4,                                 // lilac ringlet
        0x4A2460, 0x80408E, 0xB45AA4,                                 // rose ringlet
        0x163E5C, 0x23708A, 0x2C9296,                                 // teal ringlet
        0x4A4880, 0x625E98, 0x7A76B4,                                 // pale ringlet
        0x4A5498, 0x8E9EDC, 0xDCE6FF,                                 // ice moon
        0x7A3020, 0xCC6428, 0xFFB45A,                                 // ember moon
        0x3E9EE8, 0x2456B0,                                           // comet blues
        0x3EF0A6, 0x1C9C88,                                           // aurora
        0xE8363E,                                                     // rocket red
        0xB4A4F0, 0xEA92CE, 0x6CD8D0, 0xCCC8F2,                       // ringlets' high step
        0xC448A6, 0x1E8EA6,                                           // the nebula's densest knots
    ]

    /// Every colour the scene can put on screen, packed as the canvas stores them.
    static let packed: [UInt32] = hex.map { 0xFF00_0000 | $0 }
}

/// A byte canvas of inks. y down, origin top-left.
final class PlanetsCanvas {
    let width: Int
    let height: Int
    let px: UnsafeMutablePointer<UInt8>

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        px = .allocate(capacity: self.width * self.height)
        px.initialize(repeating: PlanetsInk.space0, count: self.width * self.height)
    }

    deinit { px.deallocate() }

    var count: Int { width * height }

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

    /// A one-pixel line, sampled densely enough to leave no gaps.
    func line(from a: Vec2, to b: Vec2, _ ink: UInt8) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(4096, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            plot(ifloor(p.x), ifloor(p.y), ink)
        }
    }

    /// A 4-point sparkle: the core, and arms of `reach` pixels.
    func sparkle(_ x: Int, _ y: Int, core: UInt8, arm: UInt8, reach: Int, tip: UInt8 = 0) {
        plot(x, y, core)
        guard reach > 0 else { return }
        for k in 1...reach {
            let ink = (k == reach && tip != 0 && reach > 1) ? tip : arm
            plot(x - k, y, ink); plot(x + k, y, ink)
            plot(x, y - k, ink); plot(x, y + k, ink)
        }
    }
}

/// The 4×4 ordered-dither thresholds (0.03 … 0.97), read from one packed word (rank i at bits 4i…4i+3):
/// the same ranks as `Dither.bayer4`, read with no table and no lazy static.
enum PlanetsDither {
    static let packed: UInt64 = 0x5D7F_91B3_6E4C_A280
    @inline(__always)
    static func at(_ x: Int, _ y: Int) -> Double {
        let i = ((y & 3) << 2) | (x & 3)
        return (Double((packed >> UInt64(i << 2)) & 15) + 0.5) / 16
    }
}

/// The scene's dice: SplitMix64 underneath, with every conversion to a fraction done on UInt64 and a
/// Double constant, never on an `Int` shifted past 32 bits (so it reads the same compiled for 32 bits).
struct PlanetsDice {
    var rng: SplitMix64
    init(seed: UInt64) { rng = SplitMix64(seed: seed) }
    mutating func next() -> UInt64 { rng.next() }
    /// A fraction in [0, 1).
    mutating func unit() -> Double { Double(rng.next() >> 11) * 0x1p-53 }
    mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
    mutating func chance(_ p: Double) -> Bool { unit() < p }
    /// An integer in lo…hi (a small range).
    mutating func int(_ lo: Int, _ hi: Int) -> Int {
        guard hi > lo else { return lo }
        return lo + Int(rng.next() % UInt64(hi - lo + 1))
    }
}

/// Hashes on explicit 64-bit words: the same numbers on any machine.
enum PlanetsHash {
    @inline(__always)
    static func word(_ i: Int, _ j: Int, _ seed: UInt64) -> UInt64 {
        var h = UInt64(bitPattern: Int64(i)) &* 0x9E37_79B9_7F4A_7C15
        h ^= UInt64(bitPattern: Int64(j)) &* 0xC2B2_AE3D_27D4_EB4F
        h ^= seed &* 0x1656_67B1_9E37_79F9
        h = (h ^ (h >> 29)) &* 0xBF58_476D_1CE4_E5B9
        h = (h ^ (h >> 32)) &* 0x94D0_49BB_1331_11EB
        return h ^ (h >> 29)
    }

    /// A fraction in [0, 1) from a hash word's top 24 bits.
    @inline(__always)
    static func unit(_ h: UInt64) -> Double { Double(h >> 40) * 0x1p-24 }
}
