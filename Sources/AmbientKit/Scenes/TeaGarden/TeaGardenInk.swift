import Foundation

// The tea garden is INDEXED pixel art (the valley's idiom, copied here): every layer paints palette slots
// ("inks") into a byte frame and one pass at the end turns inks into colours. A season is a palette, the
// hour is a palette, so nothing on screen is ever off-palette.

enum TG {
    // The sky's bands, zenith first.
    static let sky0: UInt8 = 0
    static let sky5: UInt8 = 5
    static let sun: UInt8 = 6
    static let sunHalo: UInt8 = 7
    static let moon: UInt8 = 8
    static let moonShade: UInt8 = 9
    static let star: UInt8 = 10
    static let cloudLit: UInt8 = 11
    static let cloudMid: UInt8 = 12
    static let cloudShade: UInt8 = 13
    static let hillFar: UInt8 = 14
    static let hillFarShade: UInt8 = 15
    static let hillNear: UInt8 = 16
    static let hillNearShade: UInt8 = 17
    static let pagoda: UInt8 = 18
    static let pagodaDark: UInt8 = 19
    static let tile0: UInt8 = 20
    static let tile1: UInt8 = 21
    static let plaster: UInt8 = 22
    static let plasterShade: UInt8 = 23
    static let wallBase: UInt8 = 24
    static let outline: UInt8 = 25
    static let moss0: UInt8 = 26
    static let moss1: UInt8 = 27
    static let moss2: UInt8 = 28
    static let earth: UInt8 = 29
    static let gravel0: UInt8 = 30
    static let gravel1: UInt8 = 31
    static let gravel2: UInt8 = 32
    static let stone0: UInt8 = 33
    static let stone1: UInt8 = 34
    static let stone2: UInt8 = 35
    static let stoneMoss: UInt8 = 36
    static let water0: UInt8 = 37
    static let water1: UInt8 = 38
    static let water2: UInt8 = 39
    static let ice0: UInt8 = 40
    static let ice1: UInt8 = 41
    static let iceCrack: UInt8 = 42
    static let snow0: UInt8 = 43
    static let snow1: UInt8 = 44
    static let wood0: UInt8 = 45
    static let wood1: UInt8 = 46
    static let wood2: UInt8 = 47
    static let verm0: UInt8 = 48
    static let verm1: UInt8 = 49
    static let verm2: UInt8 = 50
    static let paper: UInt8 = 51
    static let paperLit: UInt8 = 52
    static let lampGlow: UInt8 = 53
    static let roof0: UInt8 = 54
    static let roof1: UInt8 = 55
    static let bark0: UInt8 = 56
    static let bark1: UInt8 = 57
    static let pine0: UInt8 = 58
    static let pine1: UInt8 = 59
    static let pine2: UInt8 = 60
    static let leaf0: UInt8 = 61
    static let leaf1: UInt8 = 62
    static let leaf2: UInt8 = 63
    static let mapleFresh: UInt8 = 64
    static let gold: UInt8 = 65
    static let goldLight: UInt8 = 66
    static let orange: UInt8 = 67
    static let crimson0: UInt8 = 68
    static let crimson1: UInt8 = 69
    static let rust: UInt8 = 70
    static let bloom0: UInt8 = 71
    static let bloom1: UInt8 = 72
    static let bloom2: UInt8 = 73
    static let plum: UInt8 = 74
    static let azalea0: UInt8 = 75
    static let azalea1: UInt8 = 76
    static let bamboo0: UInt8 = 77
    static let bamboo1: UInt8 = 78
    static let bamboo2: UInt8 = 79
    static let iris: UInt8 = 80
    static let irisLight: UInt8 = 81
    static let hydr0: UInt8 = 82
    static let hydr1: UInt8 = 83
    static let pad0: UInt8 = 84
    static let pad1: UInt8 = 85
    static let lotus: UInt8 = 86
    static let camellia: UInt8 = 87
    static let yellow: UInt8 = 88
    static let persimmon: UInt8 = 89
    static let koiRed: UInt8 = 90
    static let koiWhite: UInt8 = 91
    static let koiGold: UInt8 = 92
    static let koiBlack: UInt8 = 93
    static let rain: UInt8 = 94
    static let mist: UInt8 = 95
    static let glow: UInt8 = 96
    static let glowCore: UInt8 = 97
    static let bird0: UInt8 = 98
    static let bird1: UInt8 = 99
    static let birdWhite: UInt8 = 100
    static let frog: UInt8 = 101
    static let fire0: UInt8 = 102
    static let fire1: UInt8 = 103
    static let fire2: UInt8 = 104
    static let streamRed: UInt8 = 105
    static let streamBlue: UInt8 = 106
    static let straw: UInt8 = 107
    static let dragon: UInt8 = 108
    /// Lit paper far from the lamp, and a shadow cast on it.
    static let paperWarm: UInt8 = 109
    static let paperShadow: UInt8 = 110
    static let count = 111

    /// The inks that give their own light: the hour does not dim them.
    static let emissive: [UInt8] = [sun, sunHalo, moon, star, paperLit, lampGlow, glow, glowCore, fire0, fire1, fire2, paperWarm, paperShadow]

    /// What a paint looks like seen in the pond: the same thing, a shade deeper.
    static let reflected: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(sun)] = sunHalo
        t[Int(cloudLit)] = cloudMid; t[Int(cloudMid)] = cloudShade
        t[Int(plaster)] = plasterShade; t[Int(tile1)] = tile0
        t[Int(moss2)] = moss1; t[Int(moss1)] = moss0
        t[Int(stone2)] = stone1; t[Int(stone1)] = stone0
        t[Int(snow1)] = snow0; t[Int(snow0)] = ice0
        t[Int(wood2)] = wood1; t[Int(wood1)] = wood0
        t[Int(verm2)] = verm1; t[Int(verm1)] = verm0
        t[Int(pine2)] = pine1; t[Int(pine1)] = pine0
        t[Int(leaf2)] = leaf1; t[Int(leaf1)] = leaf0
        t[Int(goldLight)] = gold; t[Int(gold)] = orange
        t[Int(crimson1)] = crimson0
        t[Int(bloom2)] = bloom1; t[Int(bloom1)] = bloom0
        t[Int(plum)] = bloom1
        t[Int(azalea1)] = azalea0
        t[Int(bamboo2)] = bamboo1; t[Int(bamboo1)] = bamboo0
        t[Int(paper)] = plasterShade
        t[Int(birdWhite)] = snow0
        t[Int(paperLit)] = lampGlow; t[Int(lampGlow)] = paperWarm
        return t
    }()

    /// What a paint becomes under a cloud's or a bough's moving shadow.
    static let shaded: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(moss2)] = moss1; t[Int(moss1)] = moss0
        t[Int(gravel2)] = gravel1; t[Int(gravel1)] = gravel0
        t[Int(snow1)] = snow0
        t[Int(stone2)] = stone1
        t[Int(plaster)] = plasterShade
        return t
    }()
}

/// What a pixel of the backdrop is.
enum TGKind {
    static let sky: UInt8 = 0
    static let hill: UInt8 = 1
    static let wall: UInt8 = 2
    static let ground: UInt8 = 3
    static let gravel: UInt8 = 4
    static let pond: UInt8 = 5
    static let stone: UInt8 = 6
    /// A built thing snow caps (a roof, the lantern).
    static let built: UInt8 = 7
    /// A built thing snow does not cap (a wall, a window's lattice).
    static let plain: UInt8 = 8
    /// Trunks, boughs, clipped mounds, the pine's pads.
    static let tree: UInt8 = 9
    static let roofTile: UInt8 = 10

    @inline(__always) static func caps(_ k: UInt8) -> Bool { k == stone || k == built || k == tree || k == roofTile }
}

@inline(__always) func tgBayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }

/// A stable per-pixel random value in [0, 1).
@inline(__always) func tgHash(_ x: Int, _ y: Int, _ seed: UInt64) -> Float {
    // Multiplied as Int64, so the hash is the Mac's where Int is 32 bits (WebAssembly). VX-1099.
    var h = UInt64(bitPattern: Int64(x) &* 73_856_093 ^ Int64(y) &* 19_349_663) ^ (seed &* 0x9E37_79B9_7F4A_7C15)
    h = (h ^ (h >> 31)) &* 0xBF58_476D_1CE4_E5B9
    h ^= h >> 29
    return Float(h & 0xFFFF) / 65536
}

/// A stable random value in [0, 1) for the n-th of something.
@inline(__always) func tgUnit(_ n: Int, _ salt: UInt64) -> Double { Double(tgHash(n, n &* 31 &+ 7, salt)) }

/// An ink per pixel, y down, origin top-left. While `kind` is set (the backdrop being built) every plot
/// also records what the pixel is.
final class TGFrame {
    let width: Int
    let height: Int
    let ink: UnsafeMutablePointer<UInt8>
    var kind: UnsafeMutablePointer<UInt8>?
    var stamp: UInt8 = 0

    init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        ink = .allocate(capacity: self.width * self.height)
        ink.initialize(repeating: 0, count: self.width * self.height)
    }

    deinit { ink.deallocate() }

    var count: Int { width * height }

    @inline(__always) func plot(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        ink[y * width + x] = c
        if let kind { kind[y * width + x] = stamp }
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return ink[y * width + x]
    }

    func fillRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt8) {
        guard w > 0, h > 0 else { return }
        for yy in max(0, y)..<max(0, min(height, y + h)) {
            for xx in max(0, x)..<max(0, min(width, x + w)) { plot(xx, yy, c) }
        }
    }

    func line(_ a: Vec2, _ b: Vec2, _ c: UInt8) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(4096, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            plot(ifloor(p.x), ifloor(p.y), c)
        }
    }

    /// A stroke `w` pixels thick (a bough, a post): a dark edge under and to the right, `fill` inside.
    func stroke(_ a: Vec2, _ b: Vec2, width w: Double, fill: UInt8, edge: UInt8) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(4096, max(abs(d.x), abs(d.y)) * 1.5)))
        let r = max(0.5, w / 2)
        for pass in 0..<2 {
            for k in 0...steps {
                let p = a + d * (Double(k) / Double(steps))
                if pass == 0 { disc(p.x + 0.6, p.y + 0.6, r + 0.5, edge) } else { disc(p.x, p.y, r, fill) }
            }
        }
    }

    func disc(_ cx: Double, _ cy: Double, _ r: Double, _ c: UInt8) {
        if r <= 0.75 { plot(ifloor(cx), ifloor(cy), c); return }
        let r2 = r * r
        for y in ifloor(cy - r)...ifloor(cy + r) {
            for x in ifloor(cx - r)...ifloor(cx + r) {
                let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                if dx * dx + dy * dy <= r2 { plot(x, y, c) }
            }
        }
    }

    /// A shaded, outlined lump (a stone, a clipped mound, a pad of needles): light from the upper left,
    /// a dark rim, `speckle` of the mid shade broken into the light and the dark.
    func blob(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, dark: UInt8, mid: UInt8, light: UInt8,
              rim: UInt8, seed: UInt64, flatBase: Bool = false) {
        guard rx > 0.4, ry > 0.4 else { plot(ifloor(cx), ifloor(cy), mid); return }
        let x0 = ifloor(cx - rx - 1), x1 = ifloor(cx + rx + 1)
        let y0 = ifloor(cy - ry - 1), y1 = ifloor(flatBase ? cy : cy + ry + 1)
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                let d = dx * dx + dy * dy
                let edge = 1 + 1.6 / min(rx, ry)
                if d > edge { continue }
                if d > 1 || (flatBase && y == y1) { plot(x, y, rim); continue }
                let l = -dx * 0.55 - dy * 0.8 + Double(tgHash(x, y, seed) - 0.5) * 0.35
                plot(x, y, l > 0.38 ? light : (l < -0.3 ? dark : mid))
            }
        }
    }
}
