import Foundation

// The high country's light. Each ink has a day colour for each season (spring, summer, autumn, winter);
// the aspens and the cottonwood keep their own calendars so stands turn in patches; and every ink has a
// way of going to dusk (alpenglow on the summits) and to night (moonlit snow). Weather greys it, frost
// whitens the meadow at dawn, lightning flashes it.

enum HCPalette {
    /// Day colours by season, per ink.
    static let seasons: [[RGB]] = {
        var t = [[RGB]](repeating: [RGB](repeating: RGB(hex: 0xFF00FF), count: HInk.count), count: 4)
        func p(_ ink: UInt8, _ sp: UInt32, _ su: UInt32, _ au: UInt32, _ wi: UInt32) {
            t[0][Int(ink)] = RGB(hex: sp); t[1][Int(ink)] = RGB(hex: su); t[2][Int(ink)] = RGB(hex: au); t[3][Int(ink)] = RGB(hex: wi)
        }
        func a(_ ink: UInt8, _ c: UInt32) { p(ink, c, c, c, c) }
        // The high country's sky is a deep blue overhead (the thin air), paling only low between the summits.
        let skies: [[UInt32]] = [
            [0x2A63B8, 0x336DBF, 0x3D77C5, 0x4882CB, 0x568ED0, 0x6A9BD4, 0x88B1DC, 0xA9C6E2],
            [0x1A50A8, 0x2259B0, 0x2B63B7, 0x356EBE, 0x4279C4, 0x4E81C4, 0x709FD2, 0x95B8DA],
            [0x2558A6, 0x2E62AD, 0x386CB3, 0x4477B9, 0x5383BF, 0x6691C4, 0x84A8CB, 0xA8BFCC],
            [0x3A64A0, 0x436EA7, 0x4D78AE, 0x5983B5, 0x678FBC, 0x799CC3, 0x92B0CC, 0xADC2D6],
        ]
        for k in 0..<8 { p(UInt8(k), skies[0][k], skies[1][k], skies[2][k], skies[3][k]) }
        a(HInk.sun, 0xFFF8DC); a(HInk.sunHalo, 0xFFE9A8)
        a(HInk.moon, 0xF1EEDC); a(HInk.moonShade, 0x8E93AE)
        a(HInk.star, 0x8890B8); a(HInk.starBright, 0xE8EAFF); a(HInk.milky, 0x46528A)
        a(HInk.cloudLit, 0xF8FAFD); a(HInk.cloudMid, 0xD8E0EB); a(HInk.cloudShade, 0xA9B6CB); a(HInk.cloudDark, 0x667288)
        p(HInk.rockLit, 0xA89C94, 0xB0A294, 0xAE9E8C, 0x9C98A0)
        p(HInk.rock, 0x8C8288, 0x93877F, 0x90827A, 0x827F8C)
        p(HInk.rockShade, 0x6A6880, 0x6E6A7C, 0x6C6678, 0x62647E)
        p(HInk.rockDark, 0x4E5068, 0x525268, 0x504E62, 0x484C66)
        p(HInk.peakSnow, 0xF4F7FB, 0xF6F8FB, 0xF4F6FA, 0xEFF3F9)
        a(HInk.peakSnowShade, 0x6C84B0)
        p(HInk.fir, 0x3E5A62, 0x38585A, 0x3C5658, 0x44586A)
        p(HInk.firShade, 0x2E4852, 0x2A464A, 0x2C4448, 0x34485A)
        p(HInk.ridge, 0x2F5446, 0x2A5140, 0x30503E, 0x3A5058)
        p(HInk.ridgeShade, 0x234238, 0x1F4032, 0x243E30, 0x2C3E48)
        a(HInk.ridgeSnow, 0xB9C8DA)
        p(HInk.hill, 0x86995A, 0x6F9A4E, 0xB09A52, 0x8E8A72)
        p(HInk.hillShade, 0x6C8050, 0x5A8444, 0x937F46, 0x767462)
        p(HInk.hillLight, 0x9CAE66, 0x86B058, 0xCDB866, 0xA6A086)
        p(HInk.aspenTrunk, 0xE6E2D4, 0xE8E4D6, 0xE8E2D0, 0xDEDCD6)
        a(HInk.aspenMark, 0x3A342E)
        p(HInk.spruce0, 0x1C3A2C, 0x183826, 0x1A3624, 0x203830)
        p(HInk.spruce1, 0x2A5038, 0x244E30, 0x284A2E, 0x2E4C40)
        p(HInk.spruce2, 0x3E6A48, 0x386A3E, 0x3C643A, 0x44625A)
        p(HInk.grass0, 0x4A6A34, 0x2F5E28, 0x6E6230, 0x5C5A44)
        p(HInk.grass1, 0x5E8240, 0x407632, 0x8C7C3C, 0x747052)
        p(HInk.grass2, 0x7A9C4C, 0x58903C, 0xAE9A4C, 0x8E8862)
        p(HInk.grass3, 0xA0BA62, 0x86B24E, 0xD2BC66, 0xACA47C)
        p(HInk.mud, 0x6A5238, 0x4A7434, 0x80703A, 0x6A6248)
        p(HInk.bark, 0x4A3A2E, 0x46382C, 0x4A3A2E, 0x443A34)
        p(HInk.barkLight, 0x7A6450, 0x76624C, 0x7C6650, 0x6E6058)
        p(HInk.leaf0, 0x6E9A3C, 0x2F6A26, 0xC08A20, 0x7A6A40)
        p(HInk.leaf1, 0x93BC4E, 0x4A8A32, 0xE2AE2E, 0x9A8650)
        p(HInk.leaf2, 0xBEDB6E, 0x76AE44, 0xF6D452, 0xB8A468)
        a(HInk.catkin, 0xB8A45A)
        p(HInk.willow0, 0x8E7A3A, 0x3E6A30, 0xA8842E, 0x5E4438)
        p(HInk.willow1, 0xB8A848, 0x567E3C, 0xC8A040, 0x7C5A46)
        p(HInk.water, 0x2A5A86, 0x285880, 0x2B5278, 0x1E3852)
        p(HInk.waterDeep, 0x1F4468, 0x1D4264, 0x203E5C, 0x142A40)
        a(HInk.riffle, 0xF2F8FC); a(HInk.glint, 0xDCEEFA)
        p(HInk.pond, 0x3F74A6, 0x3A6EA2, 0x3E6890, 0x2A4662)
        p(HInk.pondSky, 0x6E9CC6, 0x6898C4, 0x7896B4, 0x4E6A88)
        a(HInk.ice, 0xC4D6E6); a(HInk.iceShade, 0x93AAC4); a(HInk.crack, 0x4A6484)
        a(HInk.snow, 0xEEF3F8); a(HInk.snowShade, 0xA9BEDD); a(HInk.snowBlue, 0x5F80BA); a(HInk.snowGlint, 0xFFFFFF)
        a(HInk.fence, 0x5A4A3C); a(HInk.fenceLight, 0x8A7660)
        a(HInk.cabin, 0x5C4030); a(HInk.cabinRoof, 0x3C3430); a(HInk.window, 0x2A2C34); a(HInk.smoke, 0xB8BCC8)
        a(HInk.boulder, 0x6E6C72); a(HInk.boulderLight, 0x9A968E)
        a(HInk.fBlue, 0x5F7CE8); a(HInk.fWhite, 0xF4F2EA); a(HInk.fRed, 0xE2482E); a(HInk.fYellow, 0xF6C830)
        a(HInk.fPurple, 0xA07CD8); a(HInk.fCenter, 0x6A4A20)
        a(HInk.mist, 0xD0DAE4); a(HInk.rain, 0x7088A8); a(HInk.hail, 0xF0F4F8)
        let bow: [UInt32] = [0xE5484D, 0xF29A3A, 0xF5DE5A, 0x6CC46A, 0x4E8FDA, 0x8A62C8]
        for k in 0..<6 { a(HInk.bow0 + UInt8(k), bow[k]) }
        a(HInk.flash, 0xF8F8FF)
        p(HInk.fox, 0xD2682A, 0xD2682A, 0xD2682A, 0xD8702E); a(HInk.foxDark, 0x4A281C); a(HInk.foxWhite, 0xF0E8DC)
        a(HInk.elk, 0x8A6240); a(HInk.elkDark, 0x3E2A20); a(HInk.elkRump, 0xE0CDA2); a(HInk.antler, 0xD8CCB0)
        a(HInk.marmot, 0x8C6A40); a(HInk.marmotLight, 0xC09A60)
        a(HInk.bird, 0x2A2C38); a(HInk.bluebird, 0x3F8CE8); a(HInk.robin, 0xD8602C); a(HInk.hawk, 0x5A4032)
        a(HInk.owl, 0x7A6A54); a(HInk.owlEye, 0xFFD040); a(HInk.hare, 0xF2F2EE); a(HInk.chick, 0xD8D4C8)
        a(HInk.hummer, 0x2E9A5A); a(HInk.hummerThroat, 0xE0306A); a(HInk.breath, 0xE8EEF4); a(HInk.track, 0x8FA6C8)
        a(HInk.goldLeaf0, 0xE2A62A); a(HInk.goldLeaf1, 0xF8D850); a(HInk.leafFall, 0xC8922A)
        a(HInk.hand0, 0xF08A2A); a(HInk.hand1, 0x2A2420); a(HInk.glow, 0xFFD27A)
        a(HInk.frost, 0xD6E2EA)
        p(HInk.foxShade, 0xA24C1E, 0xA24C1E, 0xA24C1E, 0xA85220)
        a(HInk.aspenTrunkShade, 0x7E7C74)
        a(HInk.moonHarvest, 0xF2B45C); a(HInk.moonHarvestShade, 0xC08048); a(HInk.beaver, 0x5A3A26)
        return t
    }()

    /// The aspens' own calendar: (year phase, dark, light). Bare stands read as a grey-lavender haze of
    /// twigs; catkins, pale lime, summer green; then lime, gold, orange and bare again.
    static let aspenKeys: [(Double, UInt32, UInt32)] = [
        (0.00, 0x857E86, 0xA9A29E), (0.11, 0x857E86, 0xA9A29E), (0.155, 0x9A9460, 0xB8B070),
        (0.21, 0x8FB04A, 0xB6D060), (0.31, 0x4E8A32, 0x6FA63E), (0.50, 0x4A8630, 0x6CA43C),
        (0.535, 0x8FA838, 0xB4C83E), (0.565, 0xD79A1E, 0xF2C22E), (0.61, 0xC8701C, 0xEE962A),
        (0.66, 0x8E7A70, 0xB09A84), (0.70, 0x857E86, 0xA9A29E), (1.00, 0x857E86, 0xA9A29E),
    ]
    static let aspenOffsets = [0.0, 0.014, 0.03, 0.05]

    /// The cottonwood's calendar: (year phase, dark, mid, light) — fresh green in spring, deep green all
    /// summer, then a week or two after the aspens, yellow-green, gold, and a browner gold as it drops.
    static let cottonKeys: [(Double, UInt32, UInt32, UInt32)] = [
        (0.00, 0x6E9A3C, 0x93BC4E, 0xBEDB6E), (0.2, 0x6E9A3C, 0x93BC4E, 0xBEDB6E), (0.3, 0x2F6A26, 0x4A8A32, 0x76AE44),
        (0.56, 0x2F6A26, 0x4A8A32, 0x76AE44), (0.6, 0x7A8E2C, 0x9EAE38, 0xC4CC58), (0.635, 0xC08A20, 0xE2AE2E, 0xF6D452),
        (0.7, 0xA87A2A, 0xC8963A, 0xDCB44E), (1.0, 0xA87A2A, 0xC8963A, 0xDCB44E),
    ]

    static func cottonwood(_ yp: Double) -> (RGB, RGB, RGB) {
        var k = 0
        while k < cottonKeys.count - 2, cottonKeys[k + 1].0 <= yp { k += 1 }
        let a = cottonKeys[k], b = cottonKeys[k + 1]
        let t = Float(clamp((yp - a.0) / max(1e-6, b.0 - a.0), 0, 1))
        return (RGB(hex: a.1).mixed(RGB(hex: b.1), t), RGB(hex: a.2).mixed(RGB(hex: b.2), t), RGB(hex: a.3).mixed(RGB(hex: b.3), t))
    }

    static func aspen(_ yp: Double, group: Int) -> (RGB, RGB) {
        // A stand that turns late also leafs out a little late.
        let o = aspenOffsets[group]
        let p = yp > 0.4 ? yp - o : yp - o * 0.5
        var k = 0
        while k < aspenKeys.count - 2, aspenKeys[k + 1].0 <= p { k += 1 }
        let a = aspenKeys[k], b = aspenKeys[k + 1]
        let t = Float(clamp((p - a.0) / max(1e-6, b.0 - a.0), 0, 1))
        return (RGB(hex: a.1).mixed(RGB(hex: b.1), t), RGB(hex: a.2).mixed(RGB(hex: b.2), t))
    }

    static let duskSky: [RGB] = [0x2A2B5E, 0x3C3474, 0x543E84, 0x744888, 0x9A5484, 0xC46A78, 0xE78C6C, 0xF5B874].map { RGB(hex: $0) }
    static let nightSky: [RGB] = [0x05081E, 0x070B23, 0x0A0F29, 0x0D1330, 0x111837, 0x151E3F, 0x1A2547, 0x202D50].map { RGB(hex: $0) }
    static let duskClouds: [RGB] = [0xF7B285, 0xD07D7C, 0x7A4A6C, 0x46304E].map { RGB(hex: $0) }
    static let nightClouds: [RGB] = [0x3A4466, 0x2A3252, 0x1C2340, 0x141A30].map { RGB(hex: $0) }
    static let stormClouds: [RGB] = [0xA8AFBA, 0x868D99, 0x5C626E, 0x383D4A].map { RGB(hex: $0) }
    static let moonSilver = RGB(hex: 0x6A7AAE)

    struct Shift { var dusk: RGB; var duskBy: Float; var night: RGB; var nightBy: Float; var moonBy: Float }

    static let shifts: [Shift] = {
        let meadow = Shift(dusk: RGB(hex: 0x30223E), duskBy: 0.5, night: RGB(hex: 0x070B1B), nightBy: 0.80, moonBy: 0.10)
        var s = [Shift](repeating: meadow, count: HInk.count)
        func set(_ inks: [UInt8], _ shift: Shift) { for i in inks { s[Int(i)] = shift } }
        // Alpenglow: the lit rock and the summit snow take the last light, rose and salmon.
        set([HInk.rockLit], Shift(dusk: RGB(hex: 0xE08A72), duskBy: 0.72, night: RGB(hex: 0x141C3A), nightBy: 0.74, moonBy: 0.14))
        set([HInk.rock], Shift(dusk: RGB(hex: 0xB86A70), duskBy: 0.6, night: RGB(hex: 0x121A36), nightBy: 0.76, moonBy: 0.12))
        set([HInk.rockShade, HInk.rockDark], Shift(dusk: RGB(hex: 0x4E3A66), duskBy: 0.6, night: RGB(hex: 0x0E1430), nightBy: 0.78, moonBy: 0.10))
        set([HInk.peakSnow], Shift(dusk: RGB(hex: 0xF6A294), duskBy: 0.8, night: RGB(hex: 0x1E2A52), nightBy: 0.78, moonBy: 0.40))
        set([HInk.peakSnowShade], Shift(dusk: RGB(hex: 0x86629A), duskBy: 0.65, night: RGB(hex: 0x141C3E), nightBy: 0.78, moonBy: 0.22))
        set([HInk.fir, HInk.firShade, HInk.ridge, HInk.ridgeShade],
            Shift(dusk: RGB(hex: 0x3A2A52), duskBy: 0.55, night: RGB(hex: 0x0A1024), nightBy: 0.78, moonBy: 0.08))
        set([HInk.ridgeSnow], Shift(dusk: RGB(hex: 0x8A6A92), duskBy: 0.5, night: RGB(hex: 0x182346), nightBy: 0.76, moonBy: 0.28))
        set([HInk.water, HInk.waterDeep, HInk.pond], Shift(dusk: RGB(hex: 0x2E2850), duskBy: 0.45, night: RGB(hex: 0x080C22), nightBy: 0.8, moonBy: 0.12))
        set([HInk.pondSky], Shift(dusk: RGB(hex: 0xD88470), duskBy: 0.6, night: RGB(hex: 0x10173A), nightBy: 0.8, moonBy: 0.2))
        set([HInk.riffle, HInk.glint], Shift(dusk: RGB(hex: 0xF6C68E), duskBy: 0.6, night: RGB(hex: 0x56628E), nightBy: 0.78, moonBy: 0.30))
        set([HInk.snow, HInk.snowGlint, HInk.hail, HInk.frost, HInk.hare],
            Shift(dusk: RGB(hex: 0xC09AB4), duskBy: 0.5, night: RGB(hex: 0x1A2548), nightBy: 0.78, moonBy: 0.34))
        set([HInk.snowShade, HInk.ice, HInk.track], Shift(dusk: RGB(hex: 0x8A6A9A), duskBy: 0.5, night: RGB(hex: 0x162042), nightBy: 0.78, moonBy: 0.26))
        set([HInk.snowBlue, HInk.iceShade], Shift(dusk: RGB(hex: 0x5A4A84), duskBy: 0.5, night: RGB(hex: 0x101838), nightBy: 0.78, moonBy: 0.18))
        set([HInk.mist, HInk.smoke, HInk.breath], Shift(dusk: RGB(hex: 0xB08092), duskBy: 0.5, night: RGB(hex: 0x323C5E), nightBy: 0.66, moonBy: 0.3))
        set([HInk.rain], Shift(dusk: RGB(hex: 0x806082), duskBy: 0.5, night: RGB(hex: 0x2E3858), nightBy: 0.7, moonBy: 0.15))
        // White aspen bark greys quickly in the dusk.
        set([HInk.aspenTrunk], Shift(dusk: RGB(hex: 0x6A5070), duskBy: 0.72, night: RGB(hex: 0x1C2440), nightBy: 0.8, moonBy: 0.24))
        set([HInk.fWhite, HInk.foxWhite, HInk.elkRump, HInk.chick],
            Shift(dusk: RGB(hex: 0x9A7086), duskBy: 0.5, night: RGB(hex: 0x1C2440), nightBy: 0.8, moonBy: 0.24))
        let fixed = Shift(dusk: .black, duskBy: 0, night: .black, nightBy: 0, moonBy: 0)
        set([HInk.moon, HInk.moonShade, HInk.star, HInk.starBright, HInk.milky, HInk.flash, HInk.glow, HInk.moonHarvest, HInk.moonHarvestShade], fixed)
        set([HInk.owlEye], Shift(dusk: RGB(hex: 0xC89A30), duskBy: 0.3, night: RGB(hex: 0x4A3A18), nightBy: 0.6, moonBy: 0.2))
        return s
    }()

    /// The three palettes (day, dusk, night) as packed colours.
    static func build(year yp: Double, season: (Int, Int, Float), overcast o: Float, moon: Float, frost: Float,
                      flash: Bool, day: UnsafeMutablePointer<UInt32>, dusk: UnsafeMutablePointer<UInt32>,
                      night: UnsafeMutablePointer<UInt32>) {
        let a = seasons[season.0], b = seasons[season.1], t = season.2
        for i in 0..<HInk.count {
            var base = a[i].mixed(b[i], t)
            let ink = UInt8(i)
            if ink >= HInk.aspen0, ink < HInk.aspen0 + 8 {
                let g = Int(ink - HInk.aspen0)
                let c = aspen(yp, group: g / 2)
                base = g & 1 == 0 ? c.0 : c.1
            } else if ink >= HInk.leaf0, ink <= HInk.leaf2 {
                let c = cottonwood(yp)
                base = ink == HInk.leaf0 ? c.0 : (ink == HInk.leaf1 ? c.1 : c.2)
            }
            if frost > 0, ink >= HInk.grass0, ink <= HInk.mud { base = base.mixed(RGB(hex: 0xC8D8E4), 0.55 * frost) }
            var d = base, du: RGB, n: RGB
            let sh = shifts[i]
            if ink <= HInk.sky7 {
                du = duskSky[i].mixed(base, 0.12)
                n = nightSky[i]
                d = d.mixed(RGB(hex: 0x7A8390).mixed(RGB(hex: 0x3C4454), o * o), 0.66 * o)
                du = du.mixed(RGB(hex: 0x4A4658), 0.5 * o)
                n = n.mixed(RGB(hex: 0x0E1220), 0.4 * o)
            } else if ink == HInk.sun || ink == HInk.sunHalo {
                du = RGB(hex: ink == HInk.sun ? 0xFFBC6A : 0xF08A52); n = du
            } else if ink == HInk.window {
                du = RGB(hex: 0xFFC860); n = RGB(hex: 0xFFB648)
            } else if ink >= HInk.cloudLit && ink <= HInk.cloudDark {
                let k = Int(ink - HInk.cloudLit)
                du = duskClouds[k]; n = nightClouds[k]
                let storm = stormClouds[k]
                d = d.mixed(storm, 0.75 * o)
                du = du.mixed(storm.mixed(.black, 0.4), 0.5 * o)
                n = n.mixed(RGB(hex: 0x0C1018), 0.4 * o)
            } else {
                du = base.mixed(sh.dusk, sh.duskBy * (1 - 0.5 * o))
                n = base.mixed(sh.night, sh.nightBy)
                if sh.nightBy > 0 {
                    d = d.mixed(RGB(hex: 0x262E36), 0.44 * o)
                    du = du.mixed(RGB(hex: 0x1C1E2A), 0.3 * o)
                }
            }
            if moon > 0 {
                if ink <= HInk.sky7 { n = n.mixed(moonSilver, 0.07 * moon) }
                else if ink >= HInk.cloudLit, ink <= HInk.cloudDark { n = n.mixed(moonSilver, (ink == HInk.cloudLit ? 0.45 : 0.18) * moon) }
                else { n = n.mixed(base.mixed(moonSilver, 0.4), sh.moonBy * moon) }
            }
            if flash {
                if ink <= HInk.cloudDark && ink != HInk.sun {
                    d = d.mixed(RGB(hex: 0xE8EAFF), 0.55); du = du.mixed(RGB(hex: 0xE8EAFF), 0.55); n = n.mixed(RGB(hex: 0xC8CCF0), 0.55)
                } else if sh.nightBy > 0 {
                    d = d.mixed(RGB(hex: 0xC4CCE4), 0.3); du = du.mixed(RGB(hex: 0xC4CCE4), 0.34); n = n.mixed(RGB(hex: 0x9CA4C8), 0.45)
                }
            }
            day[i] = d.packed; dusk[i] = du.packed; night[i] = n.packed
        }
    }
}
