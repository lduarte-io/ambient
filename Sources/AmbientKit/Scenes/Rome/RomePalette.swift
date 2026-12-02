import Foundation

// Rome's own day and its light. The day is about twenty minutes long and a pure function of the seconds
// the scene has been stepped (never the wall clock): the hours do not pass evenly — the golden hour and
// the blue dusk are given room. `RomeLight` is the palette that follows from the hour: six sky bands, the
// tint a sunlit surface takes and the cooler tint of one in shade, the far skyline's two inks, and how far
// the stars, the lamps and the lit windows are up. Seven hand-picked keys are mixed along the day in
// steps, so the cached town holds between notches.

enum RomeDay {
    /// Seconds in the scene's day.
    static let length = 1200.0
    /// (the hour, the second of the day it is reached): 05:00 at 0 … 05:00 the next morning at 1200. The
    /// golden hour (15:00–18:30, 240 s) and the dusk get room; the night gets a quarter of the day, so a
    /// sunlit wall is bright for about half of it and never long enough to burn in.
    static let marks: [(h: Double, s: Double)] = [
        (5, 0), (7, 100), (11, 210), (15, 320), (18.5, 560), (20, 700), (22, 900), (29, 1200),
    ]

    /// The hour (0 ..< 24) at this second of the day.
    static func hour(at seconds: Double) -> Double {
        var s = seconds.truncatingRemainder(dividingBy: length)
        if s < 0 { s += length }
        var h = 5.0
        for i in 1..<marks.count where s <= marks[i].s {
            let a = marks[i - 1], b = marks[i]
            h = a.h + (b.h - a.h) * (s - a.s) / (b.s - a.s)
            break
        }
        return h >= 24 ? h - 24 : h
    }

    /// The second of the day at which this hour is reached.
    static func seconds(forHour hour: Double) -> Double {
        var h = hour.truncatingRemainder(dividingBy: 24)
        if h < 5 { h += 24 }
        for i in 1..<marks.count where h <= marks[i].h {
            let a = marks[i - 1], b = marks[i]
            return a.s + (b.s - a.s) * (h - a.h) / (b.h - a.h)
        }
        return 0
    }

    static let sunrise = 5.8, sunset = 19.6
}

struct RomeLight: Equatable {
    var sky0 = RGB.black, sky1 = RGB.black, sky2 = RGB.black, sky3 = RGB.black, sky4 = RGB.black, sky5 = RGB.black
    /// What a sunlit surface is multiplied by, and one in shade.
    var tintR: Float = 1, tintG: Float = 1, tintB: Float = 1
    var shadeR: Float = 0.6, shadeG: Float = 0.6, shadeB: Float = 0.75
    var far = RGB.black, farShade = RGB.black
    var stars: Float = 0
    /// 0 = day, 1 = every lamp is on.
    var lamps: Float = 0
    /// The share of windows whose turn it is that are lit.
    var windows: Float = 0
    var sun = RGB.white
    var cloud = RGB.white, cloudShade = RGB.white
    /// How much colour is left (rain and haze drain it).
    var saturation: Float = 1

    @inline(__always)
    func sky(_ i: Int) -> RGB {
        switch i {
        case ...0: return sky0
        case 1: return sky1
        case 2: return sky2
        case 3: return sky3
        case 4: return sky4
        default: return sky5
        }
    }

    static func key(sky: [UInt32], tint: (Float, Float, Float), shade: (Float, Float, Float), far: [UInt32],
                    stars: Float, lamps: Float, windows: Float, sun: UInt32, cloud: [UInt32]) -> RomeLight {
        var l = RomeLight()
        l.sky0 = RGB(hex: sky[0]); l.sky1 = RGB(hex: sky[1]); l.sky2 = RGB(hex: sky[2])
        l.sky3 = RGB(hex: sky[3]); l.sky4 = RGB(hex: sky[4]); l.sky5 = RGB(hex: sky[5])
        (l.tintR, l.tintG, l.tintB) = tint
        (l.shadeR, l.shadeG, l.shadeB) = shade
        l.far = RGB(hex: far[0]); l.farShade = RGB(hex: far[1])
        l.stars = stars; l.lamps = lamps; l.windows = windows
        l.sun = RGB(hex: sun)
        l.cloud = RGB(hex: cloud[0]); l.cloudShade = RGB(hex: cloud[1])
        return l
    }

    // The seven keys. Night is blue, never black; dawn is a cool pink; midday is white; the golden hour is
    // the scene's heart (every wall orange, every shadow violet); sunset burns apricot to violet behind
    // dark domes; dusk is deep blue under warm lamps.
    static let night = key(sky: [0x070A1E, 0x0A0E28, 0x0E1332, 0x141A3E, 0x1C2148, 0x262850],
                           tint: (0.30, 0.34, 0.56), shade: (0.21, 0.25, 0.46), far: [0x161C3C, 0x0F1330],
                           stars: 1, lamps: 1, windows: 0.55, sun: 0xFFF0C0, cloud: [0x2C3460, 0x1C2248])
    static let dawn = key(sky: [0x3A4A88, 0x6A6AA0, 0x9A80A8, 0xC898A8, 0xE8B0A0, 0xF4C8A0],
                          tint: (0.84, 0.68, 0.72), shade: (0.50, 0.45, 0.62), far: [0xA07E94, 0x74608A],
                          stars: 0.06, lamps: 0.45, windows: 0.22, sun: 0xFFC890, cloud: [0xFFD0C0, 0xB890A8])
    static let morning = key(sky: [0x3E78C0, 0x4E88C8, 0x64A0D0, 0x80B4D8, 0xA0C8DC, 0xC4DADC],
                             tint: (1.0, 0.94, 0.84), shade: (0.58, 0.60, 0.78), far: [0x9AA8B8, 0x6E84A6],
                             stars: 0, lamps: 0, windows: 0.04, sun: 0xFFF2C0, cloud: [0xFFF8EC, 0xC8D0E0])
    static let midday = key(sky: [0x2E6EC4, 0x3A7ACC, 0x4A8AD2, 0x60A0DA, 0x7CB4E0, 0x9CC8E4],
                            tint: (1.07, 1.04, 0.97), shade: (0.60, 0.63, 0.78), far: [0x98ACC0, 0x7088A8],
                            stars: 0, lamps: 0, windows: 0.02, sun: 0xFFFBE8, cloud: [0xFFFFFF, 0xCCD6E6])
    static let golden = key(sky: [0x3A64A8, 0x5478B0, 0x7C90B4, 0xB0A8A8, 0xE0B888, 0xF8C870],
                            tint: (1.14, 0.84, 0.50), shade: (0.50, 0.42, 0.62), far: [0xD09C64, 0x8A6C74],
                            stars: 0, lamps: 0, windows: 0.06, sun: 0xFFD070, cloud: [0xFFE0A0, 0xD09880])
    static let sunset = key(sky: [0x2C2E6C, 0x4C3A80, 0x7C4A88, 0xB86080, 0xE88860, 0xFCB060],
                            tint: (0.96, 0.58, 0.40), shade: (0.40, 0.31, 0.54), far: [0x7E4458, 0x542F54],
                            stars: 0.04, lamps: 0.25, windows: 0.3, sun: 0xFF8840, cloud: [0xFFA070, 0x9A5880])
    static let dusk = key(sky: [0x101640, 0x1A2054, 0x282C68, 0x3C3A78, 0x5C4880, 0x84587C],
                          tint: (0.42, 0.44, 0.72), shade: (0.29, 0.31, 0.57), far: [0x2C2E5C, 0x1E2048],
                          stars: 0.4, lamps: 1, windows: 1, sun: 0xFF7040, cloud: [0x6A5890, 0x3A3468])

    static func mix(_ a: RomeLight, _ b: RomeLight, _ t: Float) -> RomeLight {
        @inline(__always) func f(_ x: Float, _ y: Float) -> Float { x + (y - x) * t }
        var l = RomeLight()
        l.sky0 = a.sky0.mixed(b.sky0, t); l.sky1 = a.sky1.mixed(b.sky1, t); l.sky2 = a.sky2.mixed(b.sky2, t)
        l.sky3 = a.sky3.mixed(b.sky3, t); l.sky4 = a.sky4.mixed(b.sky4, t); l.sky5 = a.sky5.mixed(b.sky5, t)
        l.tintR = f(a.tintR, b.tintR); l.tintG = f(a.tintG, b.tintG); l.tintB = f(a.tintB, b.tintB)
        l.shadeR = f(a.shadeR, b.shadeR); l.shadeG = f(a.shadeG, b.shadeG); l.shadeB = f(a.shadeB, b.shadeB)
        l.far = a.far.mixed(b.far, t); l.farShade = a.farShade.mixed(b.farShade, t)
        l.stars = f(a.stars, b.stars); l.lamps = f(a.lamps, b.lamps); l.windows = f(a.windows, b.windows)
        l.sun = a.sun.mixed(b.sun, t)
        l.cloud = a.cloud.mixed(b.cloud, t); l.cloudShade = a.cloudShade.mixed(b.cloudShade, t)
        return l
    }

    /// The light at this hour under this much weather (`gloom` 0 clear … 1 a downpour; `haze` 0 … 1 the
    /// scirocco's dust). Taken in steps, so the palette moves a notch at a time.
    static func at(hour h: Double, gloom: Double, haze: Double, autumn: Bool = false) -> RomeLight {
        // Autumn's low light: from late morning the afternoon's turn towards gold runs about an hour ahead.
        let h = autumn && h >= 11 && h < 17.7 ? min(17.7, h + 0.9 * min(1, (h - 11) / 1.5)) : h
        @inline(__always) func between(_ a: Double, _ b: Double, _ ka: RomeLight, _ kb: RomeLight) -> RomeLight {
            let raw = (h - a) / (b - a)
            let t = (smoothstep(0, 1, raw) * 36).rounded() / 36
            return mix(ka, kb, Float(t))
        }
        var l = night
        if h >= 4.7, h < 5.7 { l = between(4.7, 5.7, night, dawn) }
        else if h >= 5.7, h < 7.6 { l = between(5.7, 7.6, dawn, morning) }
        else if h >= 7.6, h < 11 { l = between(7.6, 11, morning, midday) }
        else if h >= 11, h < 14.6 { l = midday }
        else if h >= 14.6, h < 17.7 { l = between(14.6, 17.7, midday, golden) }
        else if h >= 17.7, h < 19.3 { l = between(17.7, 19.3, golden, sunset) }
        else if h >= 19.3, h < 20.3 { l = between(19.3, 20.3, sunset, dusk) }
        else if h >= 20.3, h < 21.8 { l = between(20.3, 21.8, dusk, night) }
        // Late at night the windows go dark a few at a time.
        if h >= 22.5 || h < 4.7 {
            let late = h >= 22.5 ? (h - 22.5) / 3 : 1
            l.windows *= Float(1 - 0.8 * (min(1, late) * 12).rounded() / 12)
        }
        let g = Float((clamp(gloom, 0, 1) * 16).rounded() / 16)
        if g > 0 {
            @inline(__always) func grey(_ c: RGB, _ k: Float) -> RGB {
                let v = c.luminance * 255 * k
                return c.mixed(RGB(UInt8(min(255, v * 0.94)), UInt8(min(255, v * 0.98)), UInt8(min(255, v * 1.06))), g * 0.85)
            }
            l.sky0 = grey(l.sky0, 0.72); l.sky1 = grey(l.sky1, 0.74); l.sky2 = grey(l.sky2, 0.76)
            l.sky3 = grey(l.sky3, 0.78); l.sky4 = grey(l.sky4, 0.8); l.sky5 = grey(l.sky5, 0.82)
            l.far = grey(l.far, 0.8); l.farShade = grey(l.farShade, 0.8)
            l.cloud = grey(l.cloud, 0.55); l.cloudShade = grey(l.cloudShade, 0.5)
            let dim = 1 - 0.3 * g
            // Under cloud there is no sun side: the lit tint falls towards the shade's.
            l.tintR = (l.tintR + (l.shadeR * 1.25 - l.tintR) * g * 0.8) * dim
            l.tintG = (l.tintG + (l.shadeG * 1.25 - l.tintG) * g * 0.8) * dim
            l.tintB = (l.tintB + (l.shadeB * 1.2 - l.tintB) * g * 0.8) * dim
            l.saturation = 1 - 0.35 * g
            l.stars *= max(0, 1 - 1.6 * g)
            l.lamps = max(l.lamps, min(1, g * 0.8))
            l.windows = max(l.windows, min(0.5, g * 0.6))
        }
        let z = Float((clamp(haze, 0, 1) * 12).rounded() / 12)
        if z > 0 {
            // The scirocco: a yellow veil, the far city sinking into it.
            // The dust is lit by the hour: gold by day, dim by night (a fixed bright veil would burn in).
            let dust = RGB(UInt8(min(255, 216 * l.tintR)), UInt8(min(255, 184 * l.tintG)), UInt8(min(255, 128 * l.tintB)))
            l.sky0 = l.sky0.mixed(dust, z * 0.45); l.sky1 = l.sky1.mixed(dust, z * 0.5); l.sky2 = l.sky2.mixed(dust, z * 0.55)
            l.sky3 = l.sky3.mixed(dust, z * 0.6); l.sky4 = l.sky4.mixed(dust, z * 0.65); l.sky5 = l.sky5.mixed(dust, z * 0.7)
            l.far = l.far.mixed(l.sky4, z * 0.6); l.farShade = l.farShade.mixed(l.sky4, z * 0.55)
            l.tintG *= 1 - 0.06 * z; l.tintB *= 1 - 0.18 * z
            l.saturation = min(l.saturation, 1 - 0.2 * z)
        }
        return l
    }

    // MARK: Painting through the light

    @inline(__always)
    private func through(_ c: RGB, _ tr: Float, _ tg: Float, _ tb: Float) -> RGB {
        var r = Float(c.r), g = Float(c.g), b = Float(c.b)
        if saturation < 1 {
            let v = 0.2126 * r + 0.7152 * g + 0.0722 * b
            r = v + (r - v) * saturation; g = v + (g - v) * saturation; b = v + (b - v) * saturation
        }
        return RGB(UInt8(min(255, r * tr)), UInt8(min(255, g * tg)), UInt8(min(255, b * tb)))
    }

    /// A daylight colour as the sun shows it now.
    @inline(__always)
    func lit(_ c: RGB) -> RGB { through(c, tintR, tintG, tintB) }

    /// The same colour in shade.
    @inline(__always)
    func shaded(_ c: RGB) -> RGB { through(c, shadeR, shadeG, shadeB) }

    /// Under a lamp at night: the hour's tint pulled `k` of the way to the lamp's warm light.
    @inline(__always)
    func lit(_ c: RGB, warm k: Float) -> RGB {
        guard k > 0.001 else { return lit(c) }
        let q = min(1, k)
        return through(c, tintR + (1.0 - tintR) * q, tintG + (0.78 - tintG) * q, tintB + (0.52 - tintB) * q)
    }
}

/// The colours the town is painted in, as they look at noon (the light does the rest).
enum RomeInk {
    static let outline: UInt32 = 0x2A1C1A
    static let walls: [UInt32] = [0xD9A441, 0xC98A32, 0xC06C40, 0xD88A50, 0xD89484, 0xE6CE9C, 0xB0503A, 0xE0B654, 0xE2A878, 0xCC7A5A]
    static let roofs: [UInt32] = [0xB85A38, 0xA64C30, 0xC46A40]
    static let roofDark: UInt32 = 0x7A3424
    static let roofLight: UInt32 = 0xD8805A
    static let shutters: [UInt32] = [0x3E6B4A, 0x2F5540, 0x4E7458, 0x6A4A32, 0x4A6478, 0x355848]
    static let stone: UInt32 = 0xD8CCB0, stoneMid: UInt32 = 0xB8AA90, stoneDark: UInt32 = 0x8E826C
    static let cobble: UInt32 = 0x86847F, cobbleDark: UInt32 = 0x6E6C68, cobbleLight: UInt32 = 0x9C9A94
    static let glass: UInt32 = 0x2C3A4C, glassLit: UInt32 = 0xFFD070
    static let pine: UInt32 = 0x4A6A3A, pineDark: UInt32 = 0x2E4A2C
    static let cypress: UInt32 = 0x26402E
    static let leaf: UInt32 = 0x4E8A3E, leafDark: UInt32 = 0x2E5A30, leafLight: UInt32 = 0x7AAE4A
    static let wisteria: UInt32 = 0xA078D0, wisteriaLight: UInt32 = 0xC8A8E8
    static let wood: UInt32 = 0x6A4630, woodDark: UInt32 = 0x402818
    static let iron: UInt32 = 0x30302E
    static let water: UInt32 = 0x4A9AA8, waterDark: UInt32 = 0x2E6E86, waterLight: UInt32 = 0xBFE8EC
    static let lamp = RGB(hex: 0xFFC860)
}
