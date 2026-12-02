import Foundation

// The wetland's colours through its day. A small deliberate palette — sixteen inks — keyed at eleven
// moments of the day and moved between them, so the hour shifts the whole picture together: sky, hills,
// reeds, water and birds. Where colour meets colour on the canvas it is banded or dithered, never ramped.

enum StarlingInk: Int, CaseIterable {
    /// The sky's four stops, top to horizon.
    case zenith, high, low, horizon
    case cloudLit, cloudBody
    case hillFar, hillNear
    case reedDark, reedMid, reedLight
    /// What the mirror is mixed toward.
    case water
    case mist
    /// A starling against a bright sky, and against a dark one.
    case bird, birdPale
    case sun
}

final class StarlingsPalette {
    /// One moment: where in the day (0 first light … 1), the sixteen inks, and
    /// [how far the mirror is mixed toward `water`, mist, stars, the tower's lamp, how lit things are].
    private static let keys: [(p: Double, hex: [UInt32], s: [Float])] = [
        // The last of the night.
        (0.000, [0x0B1026, 0x141A3A, 0x2A2A52, 0x5A3F5E, 0x6A4A66, 0x1C1C36, 0x14182C, 0x0E1222,
                 0x080B14, 0x10141F, 0x1A2030, 0x0C1228, 0x4A4E6E, 0x05060C, 0x8C93B0, 0xFFE0A0],
         [0.42, 0.55, 0.70, 0.8, 0.30]),
        // Dawn's glow.
        (0.045, [0x1E2A55, 0x4A4A7A, 0xB07A80, 0xF0B878, 0xF6C890, 0x5A4E78, 0x3A3A5C, 0x24283E,
                 0x14161E, 0x22242C, 0x3A3630, 0x2A3050, 0xC8B8B0, 0x0C0C14, 0xB0B0C8, 0xFFE8B0],
         [0.36, 0.90, 0.15, 0.3, 0.50]),
        // Sunrise: pale gold.
        (0.085, [0x4A6A9E, 0x8AA0BA, 0xE6C89A, 0xFBE3A6, 0xFFF0C8, 0xB09AA0, 0x7A7A8E, 0x4A4E5A,
                 0x2A2A22, 0x4A4428, 0x8A7438, 0x5A6A80, 0xF0E4CC, 0x14141C, 0xC0C0D0, 0xFFF6D8],
         [0.30, 1.00, 0.00, 0.0, 0.80]),
        // Morning.
        (0.170, [0x244E92, 0x3A68A8, 0x4C7CB0, 0x5886AC, 0xF4F4EC, 0xA8B8CC, 0x4E6E86, 0x3A5A52,
                 0x3A3E1E, 0x6E6A2E, 0xB09A4A, 0x2E5A8A, 0xD8E4EC, 0x16161E, 0xC0C0D0, 0xFFFFF0],
         [0.26, 0.25, 0.00, 0.0, 1.00]),
        // Midday.
        (0.300, [0x1E4C96, 0x3466AC, 0x4A7CB4, 0x5A88AE, 0xF8F8F0, 0xA0B4CC, 0x4A6E7E, 0x3A6048,
                 0x3E421E, 0x7A7232, 0xC0A650, 0x2C5C90, 0xD8E4EC, 0x16161E, 0xC0C0D0, 0xFFFFF0],
         [0.26, 0.08, 0.00, 0.0, 1.00]),
        // Late afternoon: gold.
        (0.440, [0x2A4E8E, 0x5A7AA6, 0xB0A68E, 0xE8C47A, 0xFFE6B0, 0x9A8E9E, 0x6A6A76, 0x4A4A3E,
                 0x3A3018, 0x8A6A26, 0xE0A840, 0x3A5070, 0xF0D8A8, 0x14121A, 0xC0C0D0, 0xFFF0C0],
         [0.28, 0.18, 0.00, 0.0, 0.95]),
        // Toward sunset: orange, rose and violet.
        (0.540, [0x2A2C66, 0x7A4E86, 0xE87A66, 0xFFB24A, 0xFF9A5A, 0x5A3A6E, 0x4A3050, 0x2A1E32,
                 0x140E14, 0x2E1C1C, 0x7A4420, 0x2A2040, 0xE89A80, 0x0A0810, 0xB0A0C0, 0xFFD070],
         [0.30, 0.35, 0.00, 0.2, 0.70]),
        // The sun down: the sky in flame.
        (0.610, [0x1A1C50, 0x5A2E72, 0xD8506A, 0xFF8A3A, 0xFF6A4A, 0x3A2456, 0x2E1E40, 0x180F22,
                 0x0C080E, 0x1A1016, 0x40241C, 0x1E1638, 0xB06A80, 0x060509, 0xA090B8, 0xFF9A50],
         [0.32, 0.45, 0.03, 0.6, 0.50]),
        // Afterglow: the colour draining.
        (0.680, [0x0E1236, 0x242458, 0x6A3A6E, 0xC0584A, 0x9A4A5A, 0x1E1A40, 0x1A1630, 0x0E0C1C,
                 0x07060C, 0x0E0C14, 0x1E161E, 0x10102C, 0x5A4A70, 0x040408, 0x8088A8, 0xFF8A50],
         [0.38, 0.50, 0.30, 1.0, 0.35]),
        // Night.
        (0.750, [0x060A1C, 0x0A1028, 0x121A38, 0x1E2848, 0x3A4666, 0x0C1226, 0x0C1224, 0x080C18,
                 0x04060C, 0x0A0E18, 0x141C2A, 0x080E20, 0x3A4666, 0x030408, 0x8A94B4, 0xE8E8D8],
         [0.42, 0.40, 1.00, 1.0, 0.28]),
        (0.960, [0x060A1C, 0x0A1028, 0x121A38, 0x1E2848, 0x3A4666, 0x0C1226, 0x0C1224, 0x080C18,
                 0x04060C, 0x0A0E18, 0x141C2A, 0x080E20, 0x3A4666, 0x030408, 0x8A94B4, 0xE8E8D8],
         [0.42, 0.45, 1.00, 1.0, 0.28]),
    ]

    private(set) var ink = [RGB](repeating: .black, count: StarlingInk.allCases.count)
    private(set) var waterMix: Float = 0.3
    private(set) var mist: Float = 0
    private(set) var stars: Float = 0
    private(set) var lamp: Float = 0
    /// How lit things standing in the scene are, 0…1 (creatures and the hawk are shaded by it).
    private(set) var light: Float = 1

    @inline(__always)
    subscript(_ i: StarlingInk) -> RGB { ink[i.rawValue] }

    /// Sets the inks for a moment of the day (`phase` 0…1 from first light), under `gloom` of grey
    /// weather (0 clear … 1 a leaden day).
    func set(phase: Double, gloom: Float) {
        let keys = StarlingsPalette.keys
        let p = phase - phase.rounded(.down)
        var k = keys.count - 1
        for i in 0..<keys.count where keys[i].p <= p { k = i }
        let a = keys[k], b = keys[(k + 1) % keys.count]
        let end = k + 1 < keys.count ? b.p : 1.0
        let t = Float(clamp((p - a.p) / max(1e-9, end - a.p), 0, 1))
        // A grey day: the sky and its clouds go to slate, and toward one another — an overcast is a lid
        // of nearly one grey, not white clouds on blue — as light or dark as the hour is overall.
        var mean: Float = 0
        if gloom > 0 {
            for i in 0...StarlingInk.horizon.rawValue { mean += RGB(hex: a.hex[i]).mixed(RGB(hex: b.hex[i]), t).luminance }
            mean /= Float(StarlingInk.horizon.rawValue + 1)
        }
        for i in 0..<ink.count {
            var c = RGB(hex: a.hex[i]).mixed(RGB(hex: b.hex[i]), t)
            if gloom > 0, i <= StarlingInk.cloudBody.rawValue || i == StarlingInk.water.rawValue {
                let l0 = c.luminance
                let lv = mean + 0.08 + (l0 - mean - 0.08) * (1 - 0.78 * gloom)
                let l = UInt8(clamp(lv * 235, 0, 255))
                c = c.mixed(RGB(UInt8(Float(l) * 0.92), l, UInt8(min(255, Float(l) * 1.1 + 6))), gloom * 0.82)
            } else if gloom > 0, i >= StarlingInk.hillFar.rawValue, i <= StarlingInk.reedLight.rawValue {
                // The land under it loses its sun: the reeds' gold goes dun.
                let l = UInt8(clamp(c.luminance * 230, 0, 255))
                c = c.mixed(RGB(l, l, UInt8(min(255, Int(l) + 8))), gloom * 0.32)
            }
            ink[i] = c
        }
        waterMix = a.s[0] + (b.s[0] - a.s[0]) * t
        mist = a.s[1] + (b.s[1] - a.s[1]) * t
        stars = (a.s[2] + (b.s[2] - a.s[2]) * t) * (1 - 0.85 * gloom)
        lamp = a.s[3] + (b.s[3] - a.s[3]) * t
        light = (a.s[4] + (b.s[4] - a.s[4]) * t) * (1 - 0.25 * gloom)
    }
}

/// `a` moved `t`/256 of the way to `b`, on packed `0xRRGGBB` pixels (alpha forced opaque).
@inline(__always)
func starlingMix(_ a: UInt32, _ b: UInt32, _ t: UInt32) -> UInt32 {
    let s = 256 - t
    let rb = ((a & 0xFF00FF) * s + (b & 0xFF00FF) * t) >> 8 & 0xFF00FF
    let g = ((a & 0x00FF00) * s + (b & 0x00FF00) * t) >> 8 & 0x00FF00
    return 0xFF00_0000 | rb | g
}

/// Brightness of a packed pixel, 0…255 (the Rec. 709 weights, in integers).
@inline(__always)
func starlingLuma(_ p: UInt32) -> UInt32 {
    (((p >> 16) & 0xFF) * 54 + ((p >> 8) & 0xFF) * 183 + (p & 0xFF) * 19) >> 8
}

/// A cheap, well-mixed hash of two integers.
@inline(__always)
func starlingHash(_ x: Int, _ y: Int) -> UInt32 {
    var h = UInt32(truncatingIfNeeded: x) &* 73_856_093 ^ UInt32(truncatingIfNeeded: y) &* 19_349_663
    h ^= h >> 13
    h = h &* 0x5BD1_E995
    h ^= h >> 15
    return h
}
