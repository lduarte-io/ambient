import Foundation

// The garden's light: a deliberate day palette for each season (summer written whole, the other three as
// what they change), the same inks at dusk and at night, and what an overcast does. A season hands over
// to the next by mixing over a couple of minutes; so does the hour.

enum TeaGardenPalette {
    static let summer: [UInt32] = [
        0x3A78C4, 0x4A88CC, 0x5E98D2, 0x77AAD8, 0x93BDDD, 0xB2D0E0, // sky, zenith → horizon
        0xFFF6D6, 0xFCE6A2,                                         // sun, halo
        0xF1EEDC, 0x8E93AE, 0xE8EAFF,                               // moon, its shade, stars
        0xF4F6FA, 0xD2DBE8, 0xA3B1C8,                               // cloud
        0x7C9CB0, 0x6A8AA0, 0x4F7F62, 0x3F6B52,                     // far hills, the distant trees
        0x8C4A3A, 0x3A2A30,                                         // the pagoda
        0x3C4048, 0x5A606A, 0xCFC6AE, 0xA89F88, 0x5A5248,           // wall: tiles, plaster, footing
        0x1E1A20,                                                   // the outline
        0x2C5226, 0x3E6E2E, 0x5A8E3A, 0x6A5638,                     // moss, earth
        0x9A968A, 0xBDB8A8, 0xD6D2C4,                               // gravel
        0x4A4C52, 0x74767A, 0x9C9E9E, 0x5E7A46,                     // stone, mossy stone
        0x1E4450, 0x2A5A66, 0x8FC0C8,                               // water
        0x8FA6BC, 0xC4D6E2, 0x4E6C88,                               // ice
        0xB4C4D8, 0xEEF2F6,                                         // snow
        0x3A2A22, 0x6A4C36, 0x9A7650,                               // wood
        0x8E2418, 0xD23C22, 0xF0683C,                               // vermilion
        0x847C6A, 0xFFD98A, 0xF2A650,                               // paper, paper lit, lamp glow
        0x2E2A2C, 0x4E4844,                                         // the tea house roof
        0x2E2018, 0x5A4030,                                         // bark
        0x173A2A, 0x24553A, 0x3A744A,                               // pine
        0x245A22, 0x3A7E2C, 0x62A63C,                               // leaves
        0xC2543A, 0xE8B030, 0xF6D45A, 0xE07424, 0x8E1C1C, 0xCC2E22, 0x5A2418, // maple: fresh, gold, orange, crimson, rust
        0xD86A96, 0xF2A2C0, 0xFBD8E4, 0xF6E6EA,                     // blossom, plum
        0xA8206A, 0xE2409A,                                         // azalea
        0x2E5A2E, 0x5A9A44, 0x94C45C,                               // bamboo
        0x5A3AA8, 0x9A7AE0,                                         // iris
        0x3E5ECC, 0x86A6EE,                                         // hydrangea
        0x2A6A3A, 0x4A9A4E, 0xF6C2D6,                               // lotus pads, lotus
        0xD42A3A, 0xF6D84A, 0xF0822A,                               // camellia, yellow, persimmon
        0xE8502A, 0xF2EEE4, 0xF0B43A, 0x26262E,                     // koi
        0x9FB6CC, 0xC9D4DC,                                         // rain, mist
        0xB8E05A, 0xF6FFB8,                                         // firefly
        0x2A2C38, 0x7A8A4A, 0xE8ECF0,                               // birds
        0x6ABE3C,                                                   // frog
        0xFF5A6A, 0xFFD86A, 0x7AD8FF,                               // fireworks
        0xE0443A, 0x3A6AD0, 0xD8C088, 0xE84A3A,                     // streamer, straw, dragonfly
        0xA8622E, 0x4A2A1C,                                         // the far lit paper, a shadow on it
    ]

    /// What spring, autumn and winter change from summer: (ink, colour).
    static let springChanges: [(UInt8, UInt32)] = [
        (0, 0x4A84CC), (1, 0x5A92D2), (2, 0x6EA2D8), (3, 0x86B4DE), (4, 0xA2C6E4), (5, 0xC0D8EA),
        (TG.hillNear, 0x5E9066), (TG.hillNearShade, 0x4A7A56),
        (TG.moss0, 0x33602A), (TG.moss1, 0x4A8034), (TG.moss2, 0x74A846),
        (TG.leaf0, 0x2E6A26), (TG.leaf1, 0x4E9434), (TG.leaf2, 0x86C24A),
        (TG.water1, 0x2E6270),
    ]
    static let autumnChanges: [(UInt8, UInt32)] = [
        (0, 0x4274B8), (1, 0x5484BE), (2, 0x6894C4), (3, 0x82A6CA), (4, 0xA2BACE), (5, 0xC6CCC4),
        (TG.sun, 0xFFE9B4),
        (TG.hillFar, 0x8C94A0), (TG.hillFarShade, 0x7A8290), (TG.hillNear, 0x8A7A44), (TG.hillNearShade, 0x6E5E38),
        (TG.moss0, 0x35501F), (TG.moss1, 0x4E6A28), (TG.moss2, 0x74883A),
        (TG.leaf0, 0x3E5A22), (TG.leaf1, 0x5E7A2A), (TG.leaf2, 0x8A9A3A),
        (TG.water0, 0x1E3E4C), (TG.water1, 0x2A5260),
        (TG.bamboo1, 0x6A9A40),
    ]
    static let winterChanges: [(UInt8, UInt32)] = [
        (0, 0x6E86A6), (1, 0x7E94B0), (2, 0x90A4BC), (3, 0xA4B6C8), (4, 0xB8C6D2), (5, 0xCAD4DA),
        (TG.cloudLit, 0xE4E8EE), (TG.cloudMid, 0xC2CAD6), (TG.cloudShade, 0x98A4B6),
        (TG.hillFar, 0xA6B4C4), (TG.hillFarShade, 0x8E9EB2), (TG.hillNear, 0x7E8C94), (TG.hillNearShade, 0x64727C),
        (TG.moss0, 0x2E4426), (TG.moss1, 0x40582E), (TG.moss2, 0x58703A),
        (TG.water0, 0x1A3644), (TG.water1, 0x24485A), (TG.water2, 0x9AB8C8),
        (TG.plaster, 0xC4C0B0),
        (TG.bamboo1, 0x4E8A44), (TG.bamboo2, 0x82B25A),
    ]

    static let seasons: [[UInt32]] = {
        func with(_ changes: [(UInt8, UInt32)]) -> [UInt32] {
            var p = summer
            for (i, c) in changes { p[Int(i)] = c }
            return p
        }
        return [with(springChanges), summer, with(autumnChanges), with(winterChanges)]
    }()

    static let duskSky: [UInt32] = [0x2E3A78, 0x5A4A8C, 0x9A5A8A, 0xD86E6A, 0xF09A52, 0xF8C66A]
    static let nightSky: [UInt32] = [0x070B1C, 0x0A1026, 0x0E1630, 0x121C3A, 0x172442, 0x1D2C4A]
    static let duskCloud: [UInt32] = [0xF4B48A, 0xC4788A, 0x7A5A86]
    static let nightCloud: [UInt32] = [0x3A4662, 0x2A3450, 0x1E2640]
    static let isEmissive: [Bool] = {
        var t = [Bool](repeating: false, count: 256)
        for i in TG.emissive { t[Int(i)] = true }
        return t
    }()

    @inline(__always) private static func rgb(_ h: UInt32) -> (Float, Float, Float) {
        (Float((h >> 16) & 0xFF), Float((h >> 8) & 0xFF), Float(h & 0xFF))
    }
    @inline(__always) private static func mix(_ a: (Float, Float, Float), _ b: (Float, Float, Float), _ t: Float) -> (Float, Float, Float) {
        (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
    }
    @inline(__always) private static func pack(_ c: (Float, Float, Float)) -> UInt32 {
        let r = UInt32(max(0, min(255, c.0.rounded()))), g = UInt32(max(0, min(255, c.1.rounded()))), b = UInt32(max(0, min(255, c.2.rounded())))
        return 0xFF00_0000 | r << 16 | g << 8 | b
    }

    /// One ink's colour: the season's (a mix of two), then the hour's (`light`: 0 day, 1 dusk, 2 night),
    /// under `overcast` cloud and `moon` light.
    static func color(_ i: Int, season: (Int, Int, Float), light: Float, overcast: Float, moon: Float) -> UInt32 {
        let day0 = mix(rgb(seasons[season.0][i]), rgb(seasons[season.1][i]), season.2)
        if isEmissive[i] { return pack(day0) }
        var day = day0
        let dusk: (Float, Float, Float), night: (Float, Float, Float)
        if i <= Int(TG.sky5) {
            let grey: (Float, Float, Float) = (150 + Float(i) * 6, 158 + Float(i) * 6, 168 + Float(i) * 5)
            day = mix(day, grey, overcast * 0.9)
            dusk = mix(rgb(duskSky[i]), (grey.0 * 0.55, grey.1 * 0.5, grey.2 * 0.6), overcast * 0.85)
            night = mix(rgb(nightSky[i]), (22, 26, 38), overcast * 0.7)
        } else if i >= Int(TG.cloudLit), i <= Int(TG.cloudShade) {
            let k = i - Int(TG.cloudLit)
            day = mix(day, (day.0 * 0.78, day.1 * 0.8, day.2 * 0.84), overcast)
            dusk = mix(rgb(duskCloud[k]), (day.0 * 0.5, day.1 * 0.48, day.2 * 0.56), overcast * 0.8)
            night = rgb(nightCloud[k])
        } else {
            let lum = 0.3 * day.0 + 0.59 * day.1 + 0.11 * day.2
            day = mix(day, (lum * 0.86, lum * 0.88, lum * 0.92), overcast * 0.38)
            dusk = (day.0 * 0.86 + 20, day.1 * 0.64 + 8, day.2 * 0.62 + 16)
            let m = 1 + moon * 0.5
            night = ((day.0 * 0.2 + 5) * m, (day.1 * 0.27 + 9) * m, (day.2 * 0.42 + 22) * m)
        }
        return pack(light <= 1 ? mix(day, dusk, max(0, light)) : mix(dusk, night, min(1, light - 1)))
    }

    static func build(into lut: UnsafeMutablePointer<UInt32>, season: (Int, Int, Float), light: Float, overcast: Float, moon: Float) {
        for i in 0..<TG.count { lut[i] = color(i, season: season, light: light, overcast: overcast, moon: moon) }
    }
}
