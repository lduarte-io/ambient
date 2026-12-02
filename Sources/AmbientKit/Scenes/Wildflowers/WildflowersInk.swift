import Foundation

// The bed's inks, as they are at noon. Every glyph is drawn through a table built once a frame from
// these (`Wildflowers.mixInks`): the hour dims and cools them, cloud greys them, lightning whitens them
// for a moment, and the far row of plants gets its own table, halfway to the dark.

enum WildflowersInk: UInt8, CaseIterable {
    // Stems and leaves, through the year.
    case stemFresh, stemGreen, stemYellow, stemStraw, stemDry
    case leafFresh, leafGreen, leafYellow, leafBrown
    case bud
    // The blooms.
    case pasque, pollen
    case bannerYellow, bannerGold
    case columbineBlue, columbineWhite
    case flaxSky, flaxPale
    case lupinePurple, lupineViolet, lupinePale
    case brushScarlet, brushOrange
    case yarrowWhite, yarrowCream
    case firePink, fireMagenta, fireBud
    case thistlePink, thistleBulb
    case sunGold, sunDeep, sunDisc
    case asterLavender
    case grassHead
    case seedTan, seedStraw
    // The ground.
    case soilDark, soilMid, soilLit, pebble, code, codeLit, rootWord, puddle, worm
    // Weather and sky.
    case snowLit, snowMid, snowDeep, frost
    case star, sun, sunRay, moon, cloud, cloudDeep, stormCloud, rain, bolt
    case peak, peakSnow, peakFace, peakBody, peakSnowBody, pine, pineLit, pineBody
    case bowRed, bowOrange, bowYellow, bowGreen, bowBlue, bowViolet
    // The visitors.
    case beeAmber, beeDark, wing, flyOrange, flyDeep, hummer, hummerThroat, ladybird
    case finch, finchWing, rabbit, rabbitEye, rabbitNose, track, web, dew, breeze, goose

    var hex: UInt32 {
        switch self {
        case .stemFresh: 0x56903A
        case .stemGreen: 0x3F7A34
        case .stemYellow: 0x80802E
        case .stemStraw: 0x8E7440
        case .stemDry: 0x6A5234
        case .leafFresh: 0x58903A
        case .leafGreen: 0x347030
        case .leafYellow: 0x8A7E2A
        case .leafBrown: 0x6E4E2A
        case .bud: 0x8CA860
        case .pasque: 0xA080E0
        case .pollen: 0xF0D050
        case .bannerYellow: 0xF4E040
        case .bannerGold: 0xE0B828
        case .columbineBlue: 0x7C8CF0
        case .columbineWhite: 0xF4F4FF
        case .flaxSky: 0x78B8F4
        case .flaxPale: 0xB8DCFF
        case .lupinePurple: 0x8A5CE0
        case .lupineViolet: 0xB48CF0
        case .lupinePale: 0xD8C8F8
        case .brushScarlet: 0xF04A30
        case .brushOrange: 0xF07838
        case .yarrowWhite: 0xF2F0E0
        case .yarrowCream: 0xD8D4B0
        case .firePink: 0xF060A8
        case .fireMagenta: 0xC8408C
        case .fireBud: 0x9A3070
        case .thistlePink: 0xD060C8
        case .thistleBulb: 0x6A8A5A
        case .sunGold: 0xF4C430
        case .sunDeep: 0xE09A20
        case .sunDisc: 0x8A5424
        case .asterLavender: 0xB08CE8
        case .grassHead: 0xC8B46A
        case .seedTan: 0xA08858
        case .seedStraw: 0xC0A870
        case .soilDark: 0x3A2A1E
        case .soilMid: 0x4E3A28
        case .soilLit: 0x665036
        case .pebble: 0x7A7268
        case .code: 0x3E2E20
        case .codeLit: 0x574230
        case .rootWord: 0xB48A50
        case .puddle: 0x4A78B0
        case .worm: 0xD08A80
        case .snowLit: 0xE8EEF6
        case .snowMid: 0x8E9CB4
        case .snowDeep: 0x5E6C86
        case .frost: 0xC8DCF0
        case .star: 0xC8D0E8
        case .sun: 0xF8D048
        case .sunRay: 0xE0A030
        case .moon: 0xE0E4F0
        case .cloud: 0x7A8498
        case .cloudDeep: 0x525C70
        case .stormCloud: 0x3C4458
        case .rain: 0x6C98D0
        case .bolt: 0xFFFFFF
        case .peak: 0x263448
        case .peakSnow: 0x66728C
        case .peakFace: 0x222E40
        case .peakBody: 0x141C2A
        case .peakSnowBody: 0x2A3446
        case .pine: 0x24463A
        case .pineBody: 0x0C1614
        case .pineLit: 0x34604A
        case .bowRed: 0xE05048
        case .bowOrange: 0xE89040
        case .bowYellow: 0xE8D850
        case .bowGreen: 0x58C068
        case .bowBlue: 0x5090E0
        case .bowViolet: 0x9068D8
        case .beeAmber: 0xF0B820
        case .beeDark: 0xB07810
        case .wing: 0xD8E0F0
        case .flyOrange: 0xF08A28
        case .flyDeep: 0xB05A18
        case .hummer: 0x40C890
        case .hummerThroat: 0xE04070
        case .ladybird: 0xE03020
        case .finch: 0xF4D830
        case .finchWing: 0x9A9A9A
        case .rabbit: 0xB8A080
        case .rabbitEye: 0xECE2D0
        case .rabbitNose: 0xE08890
        case .track: 0x4E5A72
        case .web: 0x8A94A8
        case .dew: 0xD8ECFF
        case .breeze: 0x90A0B8
        case .goose: 0xB4AC9C
        }
    }

    /// Soil and stone: the rain darkens these.
    var isEarth: Bool {
        switch self {
        case .soilDark, .soilMid, .soilLit, .pebble, .code, .codeLit: true
        default: false
        }
    }

    /// Light of its own: night does not dim these as it dims the bed.
    var glows: Bool {
        switch self {
        case .star, .moon, .bolt: true
        default: false
        }
    }
}
