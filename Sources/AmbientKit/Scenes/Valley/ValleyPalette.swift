import Foundation

// The valley's light: a deliberate day palette for each season, the same inks at dusk and at night, and
// how weather (an overcast, a storm, lightning) and the moon move them. A season hands over to the next
// by mixing (slowly, over a couple of minutes); the hour hands over by dither (ValleyInk.swift).

enum ValleyPalette {
    /// The four seasons' day palettes, one colour per ink, in ink order.
    static let spring: [UInt32] = [
        0x3F7CC8, 0x4A88CF, 0x5795D5, 0x67A2DB, 0x7DB2E1, 0x97C3E7, 0xB4D5EC, // sky, zenith → horizon
        0xFFF6D6, 0xFCE6A2,                                                   // sun, halo
        0xF1EEDC, 0x8E93AE,                                                   // moon, its shade
        0x8890B8, 0xE8EAFF,                                                   // stars
        0xF7F9FC, 0xD5DEEA, 0xA6B4CA, 0x6E7A90,                               // cloud lit → dark
        0x6882A5, 0x5A7096,                                                   // mountains
        0x7FA4AE, 0x6B929C,                                                   // far hills
        0x6C9C68, 0x568756,                                                   // middle hills
        0x3D6E37, 0x4E8740, 0x68A14B, 0x91C064,                               // the meadow, dark → light
        0x4A3326, 0x705038,                                                   // bark
        0x4C892E, 0x76AF3C, 0xACD65C,                                         // fresh leaves
        0x8A3A22, 0xC8662A, 0xE8B040,                                         // turned leaves
        0xEE9DBB, 0xFCDCE6,                                                   // blossom
        0x2E5C84, 0xE2F0FA,                                                   // water, glint
        0xB8CCDC, 0x8FA6BC,                                                   // ice
        0xEEF2F6, 0xB8C7D8,                                                   // snow
        0xC9D6E0, 0x6C84A4,                                                   // mist, rain
        0xE5484D, 0xF29A3A, 0xF5DE5A, 0x6CC46A, 0x4E8FDA, 0x8A62C8,           // the bow
        0xB8E05A, 0xF6FFB8,                                                   // firefly glow, core
        0x2A2C38,                                                             // birds
        0xD06A2A, 0x5A2E1C,                                                   // fox
        0xF8F8FF,                                                             // lightning
        0xF4D84A, 0xF8F4F0,                                                   // dandelions, daisies
        0xB8C5D8, 0xCDD7E4,                                                   // snow far, snow middle
    ]
    static let summer: [UInt32] = [
        0x2C6AC0, 0x3677C6, 0x4384CC, 0x5592D1, 0x6CA2D4, 0x8DB6D7, 0xB4CDD8,
        0xFFFBE8, 0xFFEFB4,
        0xF1EEDC, 0x8E93AE,
        0x8890B8, 0xE8EAFF,
        0xFAFBFD, 0xDCE3EE, 0xADB9CD, 0x5E6878,
        0x6A82A2, 0x5C7294,
        0x88A9A6, 0x749A94,
        0x5C8E50, 0x487842,
        0x2E5D26, 0x3E7530, 0x578F3B, 0x9EB452,
        0x3E2A20, 0x5E4230,
        0x23551D, 0x387829, 0x5C9C38,
        0x8A3A22, 0xC8662A, 0xE8B040,
        0xEE9DBB, 0xFCDCE6,
        0x244F7C, 0xEAF4FC,
        0xB8CCDC, 0x8FA6BC,
        0xEEF2F6, 0xB8C7D8,
        0xD4DCE2, 0x6A82A0,
        0xE5484D, 0xF29A3A, 0xF5DE5A, 0x6CC46A, 0x4E8FDA, 0x8A62C8,
        0xB8E05A, 0xF6FFB8,
        0x24262F,
        0xD06A2A, 0x5A2E1C,
        0xF8F8FF,
        0xF2C640, 0xF2EEE8,
        0xB8C5D8, 0xCDD7E4,
    ]
    static let autumn: [UInt32] = [
        0x3C6EB2, 0x497BB8, 0x5888BE, 0x6A96C4, 0x83A7C9, 0xA2BAC9, 0xC6CCC2,
        0xFFE9B4, 0xF7CF8C,
        0xF1EEDC, 0x8E93AE,
        0x8890B8, 0xE8EAFF,
        0xF6F2EC, 0xD6D2D0, 0xA6A6B4, 0x646676,
        0x66789A, 0x58688C,
        0x989A80, 0x84866E,
        0x9A8A4C, 0x7D6D3D,
        0x575126, 0x736D2E, 0x968E3C, 0xC2B05C,
        0x3E2C22, 0x624636,
        0x56682A, 0x788A32, 0x9AA842,
        0x8E2E1E, 0xCC5A22, 0xEAA234,
        0xEE9DBB, 0xFCDCE6,
        0x2B4D70, 0xE8EEF2,
        0xB8CCDC, 0x8FA6BC,
        0xEEF2F6, 0xB8C7D8,
        0xCECDC8, 0x6E7E96,
        0xE5484D, 0xF29A3A, 0xF5DE5A, 0x6CC46A, 0x4E8FDA, 0x8A62C8,
        0xB8E05A, 0xF6FFB8,
        0x26242A,
        0xD06A2A, 0x5A2E1C,
        0xF8F8FF,
        0xD8A030, 0xCCBCAA,
        0xB8C5D8, 0xCDD7E4,
    ]
    static let winter: [UInt32] = [
        0x587AA6, 0x6486AD, 0x7192B4, 0x7F9EBC, 0x90AAC4, 0xA4B9CC, 0xB8C8D4,
        0xFFF4E2, 0xF0DEC6,
        0xF1EEDC, 0x8E93AE,
        0x8890B8, 0xE8EAFF,
        0xECEFF4, 0xC8D0DA, 0x9AA6B6, 0x687284,
        0x6E80A0, 0x5E7092,
        0x7C8A94, 0x6A7884,
        0x6C7466, 0x5A6258,
        0x474B39, 0x5C6045, 0x737755, 0x959772,
        0x3A2E2A, 0x5C4C44,
        0x56682A, 0x788A32, 0x9AA842,
        0x7C3424, 0xA8582C, 0xC08A44,
        0xEE9DBB, 0xFCDCE6,
        0x2D4864, 0xE2EAF2,
        0xBCCDDA, 0x91A3B7,
        0xEDF1F5, 0xB4C2D2,
        0xC8D0D8, 0x74849C,
        0xE5484D, 0xF29A3A, 0xF5DE5A, 0x6CC46A, 0x4E8FDA, 0x8A62C8,
        0xB8E05A, 0xF6FFB8,
        0x22242C,
        0xC8602A, 0x52301E,
        0xF8F8FF,
        0xD8C878, 0xE8E4DE,
        0xA8B6CB, 0xBDC8D8,
    ]
    static let seasons = [spring, summer, autumn, winter].map { $0.map { RGB(hex: $0) } }

    /// The dusk sky, zenith → horizon: indigo down through rose to the afterglow.
    static let duskSky: [RGB] = [0x2C2D60, 0x433878, 0x634388, 0x8A4D88, 0xBB5F7A, 0xE5896A, 0xF4B672].map { RGB(hex: $0) }
    static let nightSky: [RGB] = [0x060920, 0x090D27, 0x0D122F, 0x111837, 0x161F40, 0x1C2749, 0x233153].map { RGB(hex: $0) }

    /// How each ink goes to dusk and to night: toward this colour, by this much (sky, clouds and the
    /// lights are authored apart).
    struct Shift { var dusk: RGB; var duskBy: Float; var night: RGB; var nightBy: Float; var moonBy: Float }

    static let shifts: [Shift] = {
        let meadow = Shift(dusk: RGB(hex: 0x30223E), duskBy: 0.5, night: RGB(hex: 0x070B1B), nightBy: 0.79, moonBy: 0.10)
        var s = [Shift](repeating: meadow, count: VInk.count)
        func set(_ inks: [UInt8], _ shift: Shift) { for i in inks { s[Int(i)] = shift } }
        set([VInk.mtn, VInk.mtnShade], Shift(dusk: RGB(hex: 0x5A3E6E), duskBy: 0.56, night: RGB(hex: 0x141C3A), nightBy: 0.70, moonBy: 0.12))
        set([VInk.far, VInk.farShade], Shift(dusk: RGB(hex: 0x4A3460), duskBy: 0.56, night: RGB(hex: 0x10162F), nightBy: 0.72, moonBy: 0.10))
        set([VInk.mid, VInk.midShade], Shift(dusk: RGB(hex: 0x3E2C50), duskBy: 0.55, night: RGB(hex: 0x0C1227), nightBy: 0.76, moonBy: 0.10))
        set([VInk.water], Shift(dusk: RGB(hex: 0x2E2850), duskBy: 0.45, night: RGB(hex: 0x080C22), nightBy: 0.78, moonBy: 0.12))
        set([VInk.glint], Shift(dusk: RGB(hex: 0xF6C68E), duskBy: 0.6, night: RGB(hex: 0x8C96C6), nightBy: 0.62, moonBy: 0.30))
        set([VInk.snow, VInk.snowShade, VInk.ice, VInk.iceShade, VInk.snowFar, VInk.snowMid],
            Shift(dusk: RGB(hex: 0x8A6A92), duskBy: 0.45, night: RGB(hex: 0x182346), nightBy: 0.74, moonBy: 0.36))
        set([VInk.mist], Shift(dusk: RGB(hex: 0xB08092), duskBy: 0.5, night: RGB(hex: 0x283150), nightBy: 0.74, moonBy: 0.26))
        set([VInk.rain], Shift(dusk: RGB(hex: 0x806082), duskBy: 0.5, night: RGB(hex: 0x2E3858), nightBy: 0.7, moonBy: 0.15))
        set([VInk.bird], Shift(dusk: RGB(hex: 0x1A1424), duskBy: 0.5, night: RGB(hex: 0x05060C), nightBy: 0.8, moonBy: 0))
        // The lights keep their own colour whatever the hour.
        let fixed = Shift(dusk: .black, duskBy: 0, night: .black, nightBy: 0, moonBy: 0)
        set([VInk.moon, VInk.moonShade, VInk.star, VInk.starBright, VInk.glow, VInk.glowCore, VInk.flash], fixed)
        return s
    }()

    static let duskSun = (RGB(hex: 0xFFBC6A), RGB(hex: 0xF08A52))
    static let duskClouds: [RGB] = [0xF7B285, 0xD07D7C, 0x7A4A6C, 0x46304E].map { RGB(hex: $0) }
    static let nightClouds: [RGB] = [0x3A4466, 0x2A3252, 0x1C2340, 0x141A30].map { RGB(hex: $0) }
    static let stormClouds: [RGB] = [0xA8AFBA, 0x868D99, 0x5C626E, 0x383D4A].map { RGB(hex: $0) }
    static let moonSilver = RGB(hex: 0x6A7AAE)

    /// The three palettes (day, dusk, night) as packed colours into `day`, `dusk`, `night`.
    /// `season` is (from, to, t) over `seasons`; `overcast` 0…1 greys and dims; `moon` 0…1 silvers the
    /// night; `flash` is a lightning stroke's instant.
    static func build(season: (Int, Int, Float), overcast: Float, moon: Float, flash: Bool,
                      day: UnsafeMutablePointer<UInt32>, dusk: UnsafeMutablePointer<UInt32>,
                      night: UnsafeMutablePointer<UInt32>) {
        let a = seasons[season.0], b = seasons[season.1], t = season.2
        let o = overcast
        for i in 0..<VInk.count {
            let base = a[i].mixed(b[i], t)
            let ink = UInt8(i)
            var d = base, du: RGB, n: RGB
            let sh = shifts[i]
            if ink <= VInk.sky6 {
                du = duskSky[i].mixed(base, 0.12)
                n = nightSky[i]
                // Grey under cloud, slate under a storm.
                d = d.mixed(RGB(hex: 0x7A8390).mixed(RGB(hex: 0x3C4454), o * o), 0.62 * o)
                du = du.mixed(RGB(hex: 0x4A4658), 0.5 * o)
                n = n.mixed(RGB(hex: 0x0E1220), 0.4 * o)
            } else if ink == VInk.sun || ink == VInk.sunHalo {
                du = ink == VInk.sun ? duskSun.0 : duskSun.1
                n = du
            } else if ink >= VInk.cloudLit && ink <= VInk.cloudDark {
                let k = Int(ink - VInk.cloudLit)
                du = duskClouds[k]
                n = nightClouds[k]
                let storm = stormClouds[k]
                d = d.mixed(storm, 0.75 * o)
                du = du.mixed(storm.mixed(.black, 0.4), 0.5 * o)
                n = n.mixed(RGB(hex: 0x0C1018), 0.4 * o)
            } else {
                du = base.mixed(sh.dusk, sh.duskBy)
                n = base.mixed(sh.night, sh.nightBy)
                if sh.nightBy > 0 {
                    d = d.mixed(RGB(hex: 0x262E36), 0.38 * o)
                    du = du.mixed(RGB(hex: 0x1C1E2A), 0.25 * o)
                }
            }
            if moon > 0, ink <= VInk.sky6 {
                n = n.mixed(moonSilver, 0.07 * moon)
            } else if moon > 0, ink >= VInk.cloudLit, ink <= VInk.cloudDark {
                n = n.mixed(moonSilver, (ink == VInk.cloudLit ? 0.45 : 0.18) * moon)
            } else if moon > 0 {
                n = n.mixed(base.mixed(moonSilver, 0.4), sh.moonBy * moon)
            }
            if flash {
                if ink <= VInk.cloudDark && ink != VInk.sun {
                    d = d.mixed(RGB(hex: 0xE8EAFF), 0.55); du = du.mixed(RGB(hex: 0xE8EAFF), 0.55); n = n.mixed(RGB(hex: 0xC8CCF0), 0.55)
                } else if sh.nightBy > 0 {
                    d = d.mixed(RGB(hex: 0xB4BCD4), 0.22); du = du.mixed(RGB(hex: 0xB4BCD4), 0.25); n = n.mixed(RGB(hex: 0x8C94B8), 0.35)
                }
            }
            day[i] = d.packed
            dusk[i] = du.packed
            night[i] = n.packed
        }
    }
}
