import Foundation

// The meadow is INDEXED pixel art (the koi-color idiom): every layer paints palette slots ("inks") into a
// byte frame, a depth byte rides beside each one, and one pass at the end turns inks into colours. So the
// dusk deepening to night and back, and the moon's light, are changes of PALETTE, never of drawing; a
// firefly's glow is an ink-to-ink table (grass → lit grass), so nothing on screen is ever off-palette; and
// the depth byte lets a near blade stand dark against the glow behind it.

enum MeadowInk {
    // The sky's bands, zenith first, down to the afterglow on the horizon.
    static let sky0: UInt8 = 0
    static let sky5: UInt8 = 5
    static let sky6: UInt8 = 6
    static let sky7: UInt8 = 7
    static let starDim: UInt8 = 8
    static let starBright: UInt8 = 9
    static let moonLit: UInt8 = 10
    static let moonMare: UInt8 = 11
    static let moonDark: UInt8 = 12
    static let cloudDark: UInt8 = 13
    static let cloudLit: UInt8 = 14
    static let ridge: UInt8 = 15
    static let trees: UInt8 = 16
    static let mist1: UInt8 = 17
    static let mist2: UInt8 = 18
    /// The grass ramp g0 (darkest) … g6 (a gust's sheen), as `grass + k`.
    static let grass: UInt8 = 19
    static let grassTop = 6
    static let plume: UInt8 = 26
    static let flower: UInt8 = 27
    /// Firefly light, dimmest first, as `lit + k`; then the flash's own core.
    static let lit: UInt8 = 28
    static let core: UInt8 = 31
    static let coat: UInt8 = 32
    static let coatRim: UInt8 = 33
    static let fox: UInt8 = 34
    static let wisp: UInt8 = 35
    static let wispCore: UInt8 = 36
    static let count = 37

    @inline(__always) static func g(_ k: Int) -> UInt8 { grass &+ UInt8(clamp(k, 0, grassTop)) }

    /// What a pixel becomes in firefly light of level 1, 2, 3 (index 0 is the identity). Lights only ever
    /// brighten, so two glows overlapping read as the stronger.
    static let litBy: [[UInt8]] = {
        var t = [[UInt8]](repeating: (0..<256).map { UInt8($0) }, count: 4)
        func set(_ ink: UInt8, _ a: UInt8, _ b: UInt8, _ c: UInt8) {
            t[1][Int(ink)] = a; t[2][Int(ink)] = b; t[3][Int(ink)] = c
        }
        for k in 0...grassTop { set(g(k), lit, lit + 1, lit + 2) }
        set(plume, lit, lit + 1, lit + 2)
        set(flower, lit + 1, lit + 2, core)
        set(mist1, mist2, lit, lit + 1)
        set(mist2, lit, lit + 1, lit + 1)
        set(trees, g(1), g(3), lit)
        set(ridge, g(1), g(3), lit)
        set(coat, coatRim, lit, lit)
        set(coatRim, lit, lit, lit + 1)
        set(fox, fox, lit, lit + 1)
        set(lit, lit, lit + 1, lit + 2)
        set(lit + 1, lit + 1, lit + 1, lit + 2)
        return t
    }()

    /// Inks a glow may touch at all (the sky, stars, moon, the flash itself and the wisp never change).
    static let litable: [Bool] = (0..<256).map { litBy[3][$0] != UInt8($0) }

    /// The 4×4 ordered-dither thresholds (0.03 … 0.97).
    @inline(__always) static func bayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }
}

/// The meadow's light: a colour for every ink, at deep dusk and at full night, and how much the moon
/// silvers each one.
enum MeadowPalette {
    static let dusk: [UInt32] = [
        0x0A0919, 0x0E0D24, 0x131330, 0x191A3D, 0x20224A, 0x2A2B57, 0x3B3463, 0x5A426E, // sky0–7
        0x5F6498, 0xB9BEE6,                     // stars
        0xEFE8C8, 0xCFC8A8, 0x1C1D40,           // moon lit, mare, dark
        0x15142F, 0x4B4577,                     // cloud dark, lit
        0x161D38, 0x0A1120,                     // ridge, trees
        0x26364C, 0x3A4D66,                     // mist thin, dense
        0x050E0B, 0x08150F, 0x0B1D15, 0x10281C, 0x163523, 0x1E452C, 0x295A39, // grass g0–g6
        0x4C5234, 0x8A8678,                     // seed plume, flower (pale umbels)
        0x35602A, 0x6E9A34, 0xB4D24C, 0xF2F7A2, // firefly light, core
        0x2A2333, 0x5A4A68, 0x6E3E26,           // coat, rim, fox
        0xE8A050, 0xFFE6A8,                     // the wisp
    ]
    static let night: [UInt32] = [
        0x05050F, 0x07071A, 0x0A0A21, 0x0D0E28, 0x10122F, 0x141737, 0x191C3F, 0x1F2247,
        0x6A70A4, 0xD0D4F4,
        0xEFE8C8, 0xCFC8A8, 0x121330,
        0x0A0A1C, 0x2A2D52,
        0x0D1127, 0x060A16,
        0x172334, 0x23344A,
        0x03080A, 0x050D0E, 0x081413, 0x0B1C19, 0x0F2620, 0x153228, 0x1D4134,
        0x2C322A, 0x464650,
        0x35602A, 0x6E9A34, 0xB4D24C, 0xF2F7A2,
        0x161320, 0x2E2A44, 0x3A2418,
        0xE8A050, 0xFFE6A8,
    ]
    /// Moonlight: everything it falls on moves this far toward a cool silver at full moon, overhead.
    static let silver = RGB(hex: 0x8A96C8)
    static let moonWeight: [Float] = {
        var w = [Float](repeating: 0, count: MeadowInk.count)
        for i in 0...7 { w[i] = 0.05 }
        w[Int(MeadowInk.cloudDark)] = 0.10; w[Int(MeadowInk.cloudLit)] = 0.25
        w[Int(MeadowInk.ridge)] = 0.10; w[Int(MeadowInk.trees)] = 0.07
        w[Int(MeadowInk.mist1)] = 0.24; w[Int(MeadowInk.mist2)] = 0.26
        for k in 0...MeadowInk.grassTop { w[Int(MeadowInk.g(k))] = 0.12 }
        w[Int(MeadowInk.plume)] = 0.14; w[Int(MeadowInk.flower)] = 0.18
        w[Int(MeadowInk.coat)] = 0.10; w[Int(MeadowInk.coatRim)] = 0.16; w[Int(MeadowInk.fox)] = 0.10
        return w
    }()

    /// The colour of every ink for this much night (0 deep dusk … 1 full night) and moonlight (0 … 1).
    static func colors(night: Float, moon: Float) -> [RGB] {
        (0..<MeadowInk.count).map { i in
            let c = RGB(hex: dusk[i]).mixed(RGB(hex: Self.night[i]), night)
            return c.mixed(silver, moonWeight[i] * moon)
        }
    }
}

/// The frame the meadow paints: an ink and a depth byte per pixel (0 the sky, 1 the treeline, then the
/// meadow's depth from its far edge, 2, to the viewer's feet, 255).
final class MeadowFrame {
    let width: Int
    let height: Int
    let ink: UnsafeMutablePointer<UInt8>
    let z: UnsafeMutablePointer<UInt8>

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        ink = .allocate(capacity: self.width * self.height)
        ink.initialize(repeating: 0, count: self.width * self.height)
        z = .allocate(capacity: self.width * self.height)
        z.initialize(repeating: 0, count: self.width * self.height)
    }

    deinit {
        ink.deallocate()
        z.deallocate()
    }

    var count: Int { width * height }

    /// A meadow depth (0 far … ~1.1 near) as a depth byte. Its lowest bit tells grass blades (odd) from
    /// the ground under them (even), so a glow can light the blades and leave the ground in shadow.
    @inline(__always) static func z(_ d: Double) -> UInt8 { UInt8(clamp(Int(2 + d * 228), 2, 254)) }
    @inline(__always) static func zGround(_ d: Double) -> UInt8 { z(d) & 0xFE }
    @inline(__always) static func zBlade(_ d: Double) -> UInt8 { z(d) | 1 }

    /// Paint where nothing nearer than `zv` is already.
    @inline(__always) func plot(_ x: Int, _ y: Int, _ c: UInt8, z zv: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        if z[i] <= zv { ink[i] = c }
    }
}
