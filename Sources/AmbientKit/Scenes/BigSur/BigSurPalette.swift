import Foundation

// big-sur — the palette. Every pixel of the scene is an INK (a small index); the frame's colours come
// from one 256-entry table rebuilt each frame from six hand-made keys of the day — night, the grey
// marine-layer morning, noon, the golden hour, sunset, dusk — so the whole coast shifts with the hour
// while the land itself is painted once (as inks) and never again.

enum BInk {
    static let none: UInt8 = 0
    // Sky bands, zenith to horizon.
    static let sky0: UInt8 = 1, sky7: UInt8 = 8
    // The sea: the horizon line, far, middle, near (cobalt), then turquoise and jade by the sand.
    static let seaFar0: UInt8 = 9, seaFar1: UInt8 = 10, seaMid: UInt8 = 11, seaNear: UInt8 = 12
    static let turq0: UInt8 = 13, turq1: UInt8 = 14
    static let swellDark: UInt8 = 15, swellLight: UInt8 = 16, foam: UInt8 = 17, foamShade: UInt8 = 18, glint: UInt8 = 19
    // Headlands, farthest first: top, cliff, shade.
    static let h0Top: UInt8 = 20, h0Cliff: UInt8 = 21, h0Shade: UInt8 = 22
    static let h1Top: UInt8 = 23, h1Cliff: UInt8 = 24, h1Shade: UInt8 = 25
    static let h2Top: UInt8 = 26, h2Cliff: UInt8 = 27, h2Shade: UInt8 = 28
    // The near cliff: tawny rock, lit to crevice; chaparral on top.
    static let rock0: UInt8 = 29, rock1: UInt8 = 30, rock2: UInt8 = 31, rock3: UInt8 = 32
    static let chap0: UInt8 = 33, chap1: UInt8 = 34
    static let sand0: UInt8 = 35, sand1: UInt8 = 36, sandWet: UInt8 = 37
    static let stack0: UInt8 = 38, stack1: UInt8 = 39, stack2: UInt8 = 40, outline: UInt8 = 41
    static let concrete: UInt8 = 42, concreteShade: UInt8 = 43
    // The bluff at her feet.
    static let fg0: UInt8 = 44, fg1: UInt8 = 45, fg2: UInt8 = 46, dirt: UInt8 = 47
    static let iceGreen: UInt8 = 48, magenta0: UInt8 = 49, magenta1: UInt8 = 50
    static let poppy0: UInt8 = 51, poppy1: UInt8 = 52, lupine0: UInt8 = 53, lupine1: UInt8 = 54
    static let pampas0: UInt8 = 55, pampas1: UInt8 = 56, stem: UInt8 = 57
    static let cyp0: UInt8 = 58, cyp1: UInt8 = 59, cyp2: UInt8 = 60, trunk0: UInt8 = 61, trunk1: UInt8 = 62
    static let wood0: UInt8 = 63, wood1: UInt8 = 64
    // The animals.
    static let otter0: UInt8 = 65, otter1: UInt8 = 66, seal0: UInt8 = 67, seal1: UInt8 = 68, sealSpot: UInt8 = 69
    static let birdW: UInt8 = 70, birdG: UInt8 = 71, birdK: UInt8 = 72, pelican: UInt8 = 73, beak: UInt8 = 74
    static let hawk0: UInt8 = 75, hawk1: UInt8 = 76, hawkTail: UInt8 = 77
    static let kelp0: UInt8 = 78, kelp1: UInt8 = 79
    // Lights and weather.
    static let sun: UInt8 = 80, sunCore: UInt8 = 81, moon: UInt8 = 82, moonShade: UInt8 = 83, star: UInt8 = 84
    static let fog0: UInt8 = 85, fog1: UInt8 = 86, cloud0: UInt8 = 87, cloud1: UInt8 = 88
    static let ship0: UInt8 = 89, ship1: UInt8 = 90, ship2: UInt8 = 91, sail: UInt8 = 92, lamp: UInt8 = 93, rain: UInt8 = 94
    static let skin: UInt8 = 95, board: UInt8 = 96, wetsuit: UInt8 = 97, monarch: UInt8 = 98, monarchDark: UInt8 = 99
    static let car: UInt8 = 100, whale: UInt8 = 101, dolphin: UInt8 = 102, spout: UInt8 = 103, green: UInt8 = 104
    static let fall: UInt8 = 105, beam: UInt8 = 106, sheen: UInt8 = 107, starDim: UInt8 = 108
    static let stormCloud: UInt8 = 109
    static let count = 110

    @inline(__always) static func isSky(_ i: UInt8) -> Bool { i >= sky0 && i <= sky7 }
    @inline(__always) static func isOpenSea(_ i: UInt8) -> Bool { i >= seaFar0 && i <= seaNear }
    @inline(__always) static func isWater(_ i: UInt8) -> Bool { i >= seaFar0 && i <= turq1 }
    @inline(__always) static func isCove(_ i: UInt8) -> Bool { i >= seaNear && i <= turq1 }
}

struct BigSurPalette {
    static let keys = 6 // night, grey, noon, golden, sunset, dusk
    static let night = 0, grey = 1, noon = 2, golden = 3, sunset = 4, dusk = 5

    /// `table[key * 256 + ink]`.
    private(set) var table = [RGB](repeating: .black, count: keys * 256)
    /// How far the fog (and the haze of distance) takes an ink: 0 at her feet, 1 at the horizon.
    private(set) var haze = [Float](repeating: 0, count: 256)

    // The hour of the day (0…1) as two keys and the mix between them.
    static let stops: [(d: Double, key: Int)] = [
        (0.0, night), (0.03, night), (0.075, grey), (0.19, grey), (0.26, noon), (0.47, noon),
        (0.555, golden), (0.615, sunset), (0.665, dusk), (0.735, night), (1.0, night),
    ]

    static func mix(at d: Double) -> (a: Int, b: Int, t: Float) {
        for i in 0..<(stops.count - 1) where d < stops[i + 1].d {
            let s0 = stops[i], s1 = stops[i + 1]
            return (s0.key, s1.key, Float((d - s0.d) / (s1.d - s0.d)))
        }
        return (night, night, 0)
    }

    init() {
        func set(_ ink: UInt8, _ c: [UInt32], haze h: Float = 0) {
            for k in 0..<Self.keys { table[k * 256 + Int(ink)] = RGB(hex: c[k]) }
            haze[Int(ink)] = h
        }
        /// An ink lit by the day: its noon colour, taken through each key's light.
        func lit(_ ink: UInt8, _ hex: UInt32, haze h: Float = 0) {
            let c = RGB(hex: hex)
            let r = Float(c.r), g = Float(c.g), b = Float(c.b)
            func rgb(_ r: Float, _ g: Float, _ b: Float) -> RGB {
                RGB(UInt8(clamp(r, 0, 255)), UInt8(clamp(g, 0, 255)), UInt8(clamp(b, 0, 255)))
            }
            let l = c.luminance * 255
            table[Self.night * 256 + Int(ink)] = rgb(r * 0.17 + 3, g * 0.23 + 5, b * 0.38 + 12)
            // The grey morning is a dim one: nothing lit by it counts as bright (the burn-in bar). Its
            // palest inks (the sand, the bridge, pampas) are held under 0.44, so the fog's haze, which
            // lifts them toward its own grey, still leaves them under half-bright.
            var grey = rgb((r * 0.5 + l * 0.5) * 0.55, (g * 0.5 + l * 0.5) * 0.57, (b * 0.5 + l * 0.5) * 0.62)
            if grey.luminance > 0.44 {
                let f = 0.44 / grey.luminance
                grey = rgb(Float(grey.r) * f, Float(grey.g) * f, Float(grey.b) * f)
            }
            table[Self.grey * 256 + Int(ink)] = grey
            table[Self.noon * 256 + Int(ink)] = c
            table[Self.golden * 256 + Int(ink)] = rgb(r * 1.1 + 6, g * 0.9, b * 0.64)
            table[Self.sunset * 256 + Int(ink)] = rgb(r * 0.78 + 4, g * 0.5, b * 0.5)
            table[Self.dusk * 256 + Int(ink)] = rgb(r * 0.34, g * 0.41, b * 0.66 + 6)
            haze[Int(ink)] = h
        }
        /// A light of its own: the same at every hour.
        func glow(_ ink: UInt8, _ hex: UInt32, haze h: Float = 0) { set(ink, [UInt32](repeating: hex, count: Self.keys), haze: h) }

        // The sky, zenith to horizon:       night     grey      noon      golden    sunset    dusk
        let sky: [[UInt32]] = [
            [0x050816, 0x6A7480, 0x1E54AC, 0x34609C, 0x283870, 0x0A1232],
            [0x060A1A, 0x707A86, 0x245CB4, 0x486E9E, 0x40407A, 0x0E183C],
            [0x080C1E, 0x76808C, 0x2A64BA, 0x6480A0, 0x644A7E, 0x121E48],
            [0x090E22, 0x7C8690, 0x306CBE, 0x88949A, 0x945276, 0x1A2854],
            [0x0B1126, 0x828C96, 0x3672C2, 0xB4A488, 0xC45C66, 0x26345E],
            [0x0D142C, 0x88919A, 0x3C78C4, 0xD8AC70, 0xE6764E, 0x3A4268],
            [0x101832, 0x8E969E, 0x427EC6, 0xECB25E, 0xF6963E, 0x56496A],
            [0x141D3A, 0x959CA3, 0x4A84C8, 0xF6BA58, 0xFCB446, 0x785264],
        ]
        for (i, row) in sky.enumerated() { set(BInk.sky0 + UInt8(i), row, haze: 0.55 + 0.05 * Float(i)) }
        //                 night     grey      noon      golden    sunset    dusk
        set(BInk.seaFar0, [0x0C1428, 0x5A6A74, 0x2A4E98, 0x7C7488, 0x9C6068, 0x222C50], haze: 1)
        set(BInk.seaFar1, [0x0A1326, 0x50626E, 0x1C4092, 0x465688, 0x5A4270, 0x182246], haze: 0.9)
        set(BInk.seaMid, [0x0A142A, 0x485A68, 0x18469C, 0x2C4A86, 0x322E66, 0x141E42], haze: 0.6)
        set(BInk.seaNear, [0x0B172E, 0x425866, 0x164EA4, 0x244882, 0x262C62, 0x121D40], haze: 0.32)
        set(BInk.turq0, [0x0F2C38, 0x4C7474, 0x1C8CA4, 0x3A8088, 0x2E5068, 0x183C4E], haze: 0.26)
        set(BInk.turq1, [0x143A40, 0x4E7C76, 0x44C0AC, 0x74AC8C, 0x506E72, 0x225254], haze: 0.24)
        set(BInk.swellDark, [0x060C1C, 0x34485A, 0x0E2E78, 0x1A2C62, 0x181C4A, 0x0A122E], haze: 0.5)
        set(BInk.swellLight, [0x1C2C4C, 0x6C808C, 0x3C78C8, 0x9C8C80, 0xB86C60, 0x34426C], haze: 0.5)
        // Night and dusk foam glow but stay under half-bright: the swash zone is foam much of every
        // night, and by day it is sand or white water (burn-in).
        set(BInk.foam, [0x62788F, 0xD4DADE, 0xFFFFFF, 0xFFE8C4, 0xFFCCA4, 0x6E7EA0], haze: 0.2)
        set(BInk.foamShade, [0x4E6488, 0x9CA8B2, 0xB4D4E8, 0xD8B490, 0xC88878, 0x6470A0], haze: 0.2)
        set(BInk.glint, [0xB8C8E8, 0xC8D0D8, 0xFFFFFF, 0xFFE890, 0xFFB050, 0xC0B8D8])
        set(BInk.sheen, [0x24304C, 0x8C989C, 0xB4CCD4, 0xE8C088, 0xE89468, 0x505A80], haze: 0.2)

        lit(BInk.h0Top, 0x7C98B6, haze: 0.95); lit(BInk.h0Cliff, 0x8CA2BC, haze: 0.95); lit(BInk.h0Shade, 0x6C88AC, haze: 0.95)
        lit(BInk.h1Top, 0x688C8E, haze: 0.8); lit(BInk.h1Cliff, 0x989C96, haze: 0.8); lit(BInk.h1Shade, 0x547686, haze: 0.8)
        lit(BInk.h2Top, 0x5C8658, haze: 0.62); lit(BInk.h2Cliff, 0xB4A078, haze: 0.62); lit(BInk.h2Shade, 0x426450, haze: 0.62)
        lit(BInk.rock0, 0xD2AA6A, haze: 0.3); lit(BInk.rock1, 0xB08850, haze: 0.3); lit(BInk.rock2, 0x7C5C3C, haze: 0.3)
        lit(BInk.rock3, 0x4A3828, haze: 0.3)
        lit(BInk.chap0, 0x6C8C3C, haze: 0.3); lit(BInk.chap1, 0x3A582A, haze: 0.3)
        lit(BInk.sand0, 0xECD8A8, haze: 0.26); lit(BInk.sand1, 0xD2BA86, haze: 0.26); lit(BInk.sandWet, 0xA48E62, haze: 0.26)
        lit(BInk.stack0, 0xB89868, haze: 0.42); lit(BInk.stack1, 0x806848, haze: 0.42); lit(BInk.stack2, 0x4C3C30, haze: 0.42)
        lit(BInk.outline, 0x1C1418, haze: 0.2)
        lit(BInk.concrete, 0xDCD4C4, haze: 0.66); lit(BInk.concreteShade, 0x8C8880, haze: 0.66)
        lit(BInk.fg0, 0xC8B45C); lit(BInk.fg1, 0x7A9A40); lit(BInk.fg2, 0x42662C); lit(BInk.dirt, 0x8C6C40)
        lit(BInk.iceGreen, 0x5C9C54); lit(BInk.magenta0, 0xD03C9C); lit(BInk.magenta1, 0xF078C0)
        lit(BInk.poppy0, 0xF08418); lit(BInk.poppy1, 0xFCB828); lit(BInk.lupine0, 0x6C4CC0); lit(BInk.lupine1, 0xA088E0)
        lit(BInk.pampas0, 0xF4E8C8); lit(BInk.pampas1, 0xC8B48C); lit(BInk.stem, 0x8C9C50)
        lit(BInk.cyp0, 0x162C1A); lit(BInk.cyp1, 0x2A4A26); lit(BInk.cyp2, 0x4C7038)
        lit(BInk.trunk0, 0x3C2C24); lit(BInk.trunk1, 0x8C7868)
        lit(BInk.wood0, 0x5C4430); lit(BInk.wood1, 0x9C8060)
        lit(BInk.otter0, 0x4C3020, haze: 0.2); lit(BInk.otter1, 0xC4A47C, haze: 0.2)
        lit(BInk.seal0, 0x8C8C94, haze: 0.3); lit(BInk.seal1, 0x4C4C58, haze: 0.3); lit(BInk.sealSpot, 0xB8B8BC, haze: 0.3)
        lit(BInk.birdW, 0xFFFFFF, haze: 0.3); lit(BInk.birdG, 0xA0A8B0, haze: 0.3); lit(BInk.birdK, 0x181820, haze: 0.3)
        lit(BInk.pelican, 0x8C7C6C, haze: 0.3); lit(BInk.beak, 0xF0C040, haze: 0.3)
        lit(BInk.hawk0, 0x6C4428); lit(BInk.hawk1, 0xE8D8B0); lit(BInk.hawkTail, 0xB85830)
        lit(BInk.kelp0, 0xB88828, haze: 0.25); lit(BInk.kelp1, 0x5C4C18, haze: 0.25)
        //            night     grey      noon      golden    sunset    dusk
        set(BInk.sun, [0xFFF0A0, 0xD8DAD4, 0xFFF4B0, 0xFFD860, 0xFF7830, 0xFF7830], haze: 0.35)
        set(BInk.sunCore, [0xFFFFE8, 0xE8E8E2, 0xFFFFF0, 0xFFF0A0, 0xFFA848, 0xFFA848], haze: 0.35)
        glow(BInk.moon, 0xE4E8EE, haze: 0.5); glow(BInk.moonShade, 0x98A2B8, haze: 0.5)
        glow(BInk.star, 0xE8ECFF, haze: 0.9); glow(BInk.starDim, 0x7C86A8, haze: 0.9)
        set(BInk.fog0, [0x3A4660, 0xB4BABE, 0xE6EAEC, 0xF2D8B0, 0xE0A890, 0x5C6688])
        set(BInk.fog1, [0x2A3650, 0x9CA4AA, 0xC8D0D6, 0xD8B890, 0xB88480, 0x485274])
        set(BInk.cloud0, [0x2C3854, 0xA8B0B6, 0xFFFFFF, 0xFFE4B0, 0xFFA878, 0x5A5C84], haze: 0.5)
        set(BInk.cloud1, [0x1E2840, 0x90989E, 0xC4D4E8, 0xE0AC80, 0xC86C68, 0x3C4268], haze: 0.5)
        // A storm's overcast: dark at every hour (it can cover a quarter of a storm day's sky).
        set(BInk.stormCloud, [0x121828, 0x50575F, 0x56606C, 0x5E5658, 0x52424C, 0x22283A], haze: 0.4)
        lit(BInk.ship0, 0x282C3C, haze: 0.9); lit(BInk.ship1, 0xB04030, haze: 0.9); lit(BInk.ship2, 0x3C6C9C, haze: 0.9)
        lit(BInk.sail, 0xFFFFFF, haze: 0.8)
        glow(BInk.lamp, 0xFFD880, haze: 0.4); glow(BInk.beam, 0xFFF8D0, haze: 0.3)
        set(BInk.rain, [0x3C4A6C, 0x9CA8B4, 0xA8B8CC, 0xC8B8A0, 0xB89088, 0x505C84])
        lit(BInk.skin, 0xE0A878, haze: 0.2); lit(BInk.board, 0xF4F0D8, haze: 0.2); lit(BInk.wetsuit, 0x181C28, haze: 0.2)
        lit(BInk.monarch, 0xF08020); lit(BInk.monarchDark, 0x281808)
        lit(BInk.car, 0xC83828, haze: 0.6)
        lit(BInk.whale, 0x283040, haze: 0.8); lit(BInk.dolphin, 0x506078, haze: 0.5)
        set(BInk.spout, [0x7C90B4, 0xC8D0D6, 0xF0F6FC, 0xFFE4C0, 0xF8C0A0, 0x94A0C8], haze: 0.6)
        glow(BInk.green, 0x60FF90)
        set(BInk.fall, [0x586C94, 0xC4CCD2, 0xF4FAFF, 0xFFE8C8, 0xF4C4A4, 0x6A78A6], haze: 0.25)
    }

    /// The frame's colours: the hour's two keys mixed, the storm's grey laid over, moonlight lifting
    /// the night, and the fog taking each ink as far as its distance says.
    func fill(_ lut: UnsafeMutablePointer<UInt32>, a: Int, b: Int, t: Float, fog: Float, storm: Float, moon: Float) {
        let fogInk = Int(BInk.fog1)
        var fogC = table[a * 256 + fogInk].mixed(table[b * 256 + fogInk], t)
        if storm > 0 { fogC = fogC.mixed(RGB(hex: 0x4C545E), storm * 0.5) }
        lut[0] = 0xFF00_0000
        for ink in 1..<BInk.count {
            var c = table[a * 256 + ink].mixed(table[b * 256 + ink], t)
            if moon > 0, a == Self.night || b == Self.night {
                let nightShare = (a == Self.night ? 1 - t : 0) + (b == Self.night ? t : 0)
                c = c.mixed(table[Self.dusk * 256 + ink], moon * 0.5 * nightShare)
            }
            if storm > 0 {
                let g = table[Self.grey * 256 + ink]
                c = c.mixed(RGB(UInt8(Float(g.r) * 0.72), UInt8(Float(g.g) * 0.74), UInt8(Float(g.b) * 0.8)), storm * 0.7)
            }
            let h = haze[ink] * fog
            if h > 0 { c = c.mixed(fogC, h) }
            lut[ink] = c.packed
        }
    }
}

/// A sprite drawn pixel by pixel in code: rows of characters, each mapped to an ink ('.' is nothing).
struct BSprite {
    let w: Int, h: Int
    let cells: [UInt8]

    init(_ rows: [String], _ map: [Character: UInt8]) {
        h = rows.count
        w = rows.map(\.count).max() ?? 0
        var c = [UInt8](repeating: 0, count: w * h)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() { c[y * w + x] = map[ch] ?? 0 }
        }
        cells = c
    }
}

/// What a frame is painted through: the canvas, the land's inks and depths, and the hour's colours.
struct BSurf {
    let px: UnsafeMutablePointer<UInt32>
    let base: UnsafeMutablePointer<UInt8>
    let depth: UnsafeMutablePointer<UInt8>
    let lut: UnsafeMutablePointer<UInt32>
    let W: Int, H: Int

    @inline(__always) func put(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        px[y &* W &+ x] = lut[Int(ink)]
    }

    /// Only over the open sea (so the rocks and the land stand in front by themselves).
    @inline(__always) func putSea(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        let i = y &* W &+ x
        if BInk.isOpenSea(base[i]) { px[i] = lut[Int(ink)] }
    }

    /// Over any water, the cove's turquoise included.
    @inline(__always) func putWater(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        let i = y &* W &+ x
        if BInk.isWater(base[i]) { px[i] = lut[Int(ink)] }
    }

    @inline(__always) func putSky(_ x: Int, _ y: Int, _ ink: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        let i = y &* W &+ x
        if BInk.isSky(base[i]) { px[i] = lut[Int(ink)] }
    }

    /// Behind everything nearer than `maxDepth` (the land's layers: 0 the sky … 9 the bluff).
    @inline(__always) func putBehind(_ x: Int, _ y: Int, _ ink: UInt8, _ maxDepth: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        let i = y &* W &+ x
        if depth[i] <= maxDepth { px[i] = lut[Int(ink)] }
    }

    func draw(_ s: BSprite, x: Int, y: Int, flip: Bool = false, maxDepth: UInt8 = 255) {
        for r in 0..<s.h {
            let yy = y + r
            guard yy >= 0, yy < H else { continue }
            for c in 0..<s.w {
                let ink = s.cells[r * s.w + (flip ? s.w - 1 - c : c)]
                guard ink != 0 else { continue }
                let xx = x + c
                guard xx >= 0, xx < W else { continue }
                let i = yy &* W &+ xx
                if depth[i] <= maxDepth { px[i] = lut[Int(ink)] }
            }
        }
    }
}

enum BHash {
    /// A quick integer hash to 0…1 (positions, flickers, laces: the same every run).
    @inline(__always) static func unit(_ a: Int, _ b: Int) -> Double {
        var h = UInt64(bitPattern: Int64(a)) &* 0x9E37_79B9_7F4A_7C15 ^ UInt64(bitPattern: Int64(b)) &* 0xC2B2_AE3D_27D4_EB4F
        h = (h ^ (h >> 29)) &* 0xBF58_476D_1CE4_E5B9
        h ^= h >> 32
        return Double(h & 0xFFFFFF) / Double(0x1000000)
    }

    static let bayer: [UInt8] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    /// The ordered-dither threshold at a pixel, 0…1.
    @inline(__always) static func dither(_ x: Int, _ y: Int) -> Double {
        (Double(bayer[((y & 3) << 2) | (x & 3)]) + 0.5) / 16
    }
}
