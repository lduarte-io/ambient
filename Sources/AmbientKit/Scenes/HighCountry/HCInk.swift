import Foundation

// The high country is INDEXED pixel art, the valley's idiom: every layer paints palette slots ("inks")
// into a byte frame and one pass at the end turns inks into colours. The year and the hour are changes of
// PALETTE (HCPalette.swift); the hand-over between hours is an ordered dither.

enum HInk {
    static let sky0: UInt8 = 0
    static let sky7: UInt8 = 7
    static let sun: UInt8 = 8
    static let sunHalo: UInt8 = 9
    static let moon: UInt8 = 10
    static let moonShade: UInt8 = 11
    static let star: UInt8 = 12
    static let starBright: UInt8 = 13
    static let milky: UInt8 = 14
    static let cloudLit: UInt8 = 15
    static let cloudMid: UInt8 = 16
    static let cloudShade: UInt8 = 17
    static let cloudDark: UInt8 = 18
    // The peaks: rock lit → dark, the snow on them.
    static let rockLit: UInt8 = 19
    static let rock: UInt8 = 20
    static let rockShade: UInt8 = 21
    static let rockDark: UInt8 = 22
    static let peakSnow: UInt8 = 23
    static let peakSnowShade: UInt8 = 24
    // The treeline under the rock, the forested ridge, the foothills.
    static let fir: UInt8 = 25
    static let firShade: UInt8 = 26
    static let ridge: UInt8 = 27
    static let ridgeShade: UInt8 = 28
    static let ridgeSnow: UInt8 = 29
    static let hill: UInt8 = 30
    static let hillShade: UInt8 = 31
    static let hillLight: UInt8 = 32
    /// Four stands of aspen, each turning on its own week: `aspen0 + 2 * group` dark, `+ 1` light.
    static let aspen0: UInt8 = 33
    static let aspenTrunk: UInt8 = 41
    static let aspenMark: UInt8 = 42
    static let spruce0: UInt8 = 43
    static let spruce1: UInt8 = 44
    static let spruce2: UInt8 = 45
    /// The meadow, dark → light.
    static let grass0: UInt8 = 46
    static let grass1: UInt8 = 47
    static let grass2: UInt8 = 48
    static let grass3: UInt8 = 49
    static let mud: UInt8 = 50
    static let bark: UInt8 = 51
    static let barkLight: UInt8 = 52
    /// The cottonwood's leaves, dark → light.
    static let leaf0: UInt8 = 53
    static let leaf1: UInt8 = 54
    static let leaf2: UInt8 = 55
    static let catkin: UInt8 = 56
    static let willow0: UInt8 = 57
    static let willow1: UInt8 = 58
    static let water: UInt8 = 59
    static let waterDeep: UInt8 = 60
    static let riffle: UInt8 = 61
    static let glint: UInt8 = 62
    static let pond: UInt8 = 63
    static let pondSky: UInt8 = 64
    static let ice: UInt8 = 65
    static let iceShade: UInt8 = 66
    static let crack: UInt8 = 67
    static let snow: UInt8 = 68
    static let snowShade: UInt8 = 69
    static let snowBlue: UInt8 = 70
    static let snowGlint: UInt8 = 71
    static let fence: UInt8 = 72
    static let fenceLight: UInt8 = 73
    static let cabin: UInt8 = 74
    static let cabinRoof: UInt8 = 75
    static let window: UInt8 = 76
    static let smoke: UInt8 = 77
    static let boulder: UInt8 = 78
    static let boulderLight: UInt8 = 79
    static let fBlue: UInt8 = 80
    static let fWhite: UInt8 = 81
    static let fRed: UInt8 = 82
    static let fYellow: UInt8 = 83
    static let fPurple: UInt8 = 84
    static let fCenter: UInt8 = 85
    static let mist: UInt8 = 86
    static let rain: UInt8 = 87
    static let hail: UInt8 = 88
    /// The rainbow, outside in: `bow0 + k`, k in 0…5.
    static let bow0: UInt8 = 89
    static let flash: UInt8 = 95
    static let fox: UInt8 = 96
    static let foxDark: UInt8 = 97
    static let foxWhite: UInt8 = 98
    static let elk: UInt8 = 99
    static let elkDark: UInt8 = 100
    static let elkRump: UInt8 = 101
    static let antler: UInt8 = 102
    static let marmot: UInt8 = 103
    static let marmotLight: UInt8 = 104
    static let bird: UInt8 = 105
    static let bluebird: UInt8 = 106
    static let robin: UInt8 = 107
    static let hawk: UInt8 = 108
    static let owl: UInt8 = 109
    static let owlEye: UInt8 = 110
    static let hare: UInt8 = 111
    static let chick: UInt8 = 112
    static let hummer: UInt8 = 113
    static let hummerThroat: UInt8 = 114
    static let breath: UInt8 = 115
    static let track: UInt8 = 116
    static let goldLeaf0: UInt8 = 117
    static let goldLeaf1: UInt8 = 118
    static let leafFall: UInt8 = 119
    static let hand0: UInt8 = 120
    static let hand1: UInt8 = 121
    static let glow: UInt8 = 122
    static let frost: UInt8 = 123
    static let foxShade: UInt8 = 124
    static let moonHarvest: UInt8 = 125
    static let moonHarvestShade: UInt8 = 126
    static let beaver: UInt8 = 127
    static let aspenTrunkShade: UInt8 = 128
    static let count = 129

    /// What an ink becomes in shade (a cloud's shadow, the far side of a drift).
    static let shaded: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(rockLit)] = rock; t[Int(rock)] = rockShade; t[Int(rockShade)] = rockDark
        t[Int(peakSnow)] = peakSnowShade
        t[Int(fir)] = firShade; t[Int(ridge)] = ridgeShade
        t[Int(hillLight)] = hill; t[Int(hill)] = hillShade
        t[Int(grass3)] = grass2; t[Int(grass2)] = grass1; t[Int(grass1)] = grass0
        t[Int(snow)] = snowShade; t[Int(snowShade)] = snowBlue
        t[Int(pondSky)] = pond; t[Int(pond)] = water
        for g in 0..<4 { t[Int(aspen0) + 2 * g + 1] = aspen0 + UInt8(2 * g) }
        t[Int(leaf2)] = leaf1; t[Int(leaf1)] = leaf0
        t[Int(aspenTrunk)] = aspenTrunkShade
        return t
    }()

    /// Ground a track, a shadow or a flower may sit on.
    static let isGround: [Bool] = {
        var t = [Bool](repeating: false, count: 256)
        for i in [grass0, grass1, grass2, grass3, mud, snow, snowShade, snowBlue, frost] { t[Int(i)] = true }
        return t
    }()
}

/// The 4×4 ordered-dither thresholds.
@inline(__always) func hcBayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }

/// A stable per-pixel random value in [0, 1).
@inline(__always) func hcHash(_ x: Int, _ y: Int, _ seed: UInt64) -> Float {
    // Multiplied as Int64, so the hash is the Mac's where Int is 32 bits (WebAssembly). VX-1099.
    var h = UInt64(bitPattern: Int64(x) &* 73_856_093 ^ Int64(y) &* 19_349_663) ^ (seed &* 0x9E37_79B9_7F4A_7C15)
    h = (h ^ (h >> 31)) &* 0xBF58_476D_1CE4_E5B9
    h ^= h >> 29
    return Float(h & 0xFFFF) / 65536
}

/// What a pixel of the backdrop is, far to near.
enum HLayer {
    static let sky: UInt8 = 0
    static let peak: UInt8 = 1
    static let ridge: UInt8 = 2
    static let hill: UInt8 = 3
    static let meadow: UInt8 = 4
    static let creek: UInt8 = 5
    static let pond: UInt8 = 6
    static let thing: UInt8 = 7   // a trunk, the fence, the cabin, a boulder
}

/// An ink per pixel. y down, origin top-left.
final class HCFrame {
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

    func copy(from other: UnsafeMutablePointer<UInt8>) { ink.update(from: other, count: count) }

    @inline(__always) func plot(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        ink[y * width + x] = c
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return ink[y * width + x]
    }

    /// Paint only over the sky's own bands (the sun sets behind the peaks; stars never cross a cloud).
    @inline(__always) func plotSky(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        if ink[i] <= HInk.sky7 { ink[i] = c }
    }

    /// Paint only on open ground (grass, mud, snow).
    @inline(__always) func plotGround(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        if HInk.isGround[Int(ink[i])] { ink[i] = c }
    }

    func line(_ a: Vec2, _ b: Vec2, _ c: UInt8) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(2048, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            plot(ifloor(p.x), ifloor(p.y), c)
        }
    }

    func disc(_ c: Vec2, _ r: Double, _ ink: UInt8) {
        guard c.isFinite, r.isFinite, r >= 0 else { return }
        let ya = max(0, ifloor(c.y - r)), yb = min(height - 1, ifloor(c.y + r))
        let xa = max(0, ifloor(c.x - r)), xb = min(width - 1, ifloor(c.x + r))
        guard ya <= yb, xa <= xb else { return }
        let r2 = r * r
        for y in ya...yb {
            let dy = Double(y) + 0.5 - c.y
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.x
                if dx * dx + dy * dy <= r2 { self.ink[y * width + x] = ink }
            }
        }
    }
}
