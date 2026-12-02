import Foundation

// The valley is INDEXED pixel art (the koi-color idiom): every layer paints palette slots ("inks") into a
// byte frame, and one pass at the end turns inks into colours. The year is a change of PALETTE (spring's
// greens, summer's deep ones, autumn's straw, winter's greys), the hour is a change of palette too — and,
// her words, "day and night show as dither density": the hand-over from the day palette to the dusk one,
// and from dusk to night, is an ordered dither whose density is the hour. So nothing on screen is ever
// off-palette, and a reflection, a cloud's shadow or the light through mist is an ink-to-ink table.

enum VInk {
    // The sky's bands, zenith first, down to the horizon.
    static let sky0: UInt8 = 0
    static let sky6: UInt8 = 6
    static let sun: UInt8 = 7
    static let sunHalo: UInt8 = 8
    static let moon: UInt8 = 9
    static let moonShade: UInt8 = 10
    static let star: UInt8 = 11
    static let starBright: UInt8 = 12
    static let cloudLit: UInt8 = 13
    static let cloudMid: UInt8 = 14
    static let cloudShade: UInt8 = 15
    static let cloudDark: UInt8 = 16
    // The land, farthest first: mountains, far hills, the patchwork of the middle hills, then the meadow.
    static let mtn: UInt8 = 17
    static let mtnShade: UInt8 = 18
    static let far: UInt8 = 19
    static let farShade: UInt8 = 20
    static let mid: UInt8 = 21
    static let midShade: UInt8 = 22
    /// The meadow ramp, darkest first: `grass0 + k`.
    static let grass0: UInt8 = 23
    static let grass1: UInt8 = 24
    static let grass2: UInt8 = 25
    static let grass3: UInt8 = 26
    // The tree.
    static let bark: UInt8 = 27
    static let barkLight: UInt8 = 28
    /// Green leaves, darkest first.
    static let leaf0: UInt8 = 29
    static let leaf1: UInt8 = 30
    static let leaf2: UInt8 = 31
    /// Turned leaves: red-brown, orange, gold.
    static let gold0: UInt8 = 32
    static let gold1: UInt8 = 33
    static let gold2: UInt8 = 34
    static let bloom0: UInt8 = 35
    static let bloom1: UInt8 = 36
    // Water, ice, snow, weather.
    static let water: UInt8 = 37
    static let glint: UInt8 = 38
    static let ice: UInt8 = 39
    static let iceShade: UInt8 = 40
    static let snow: UInt8 = 41
    static let snowShade: UInt8 = 42
    static let mist: UInt8 = 43
    static let rain: UInt8 = 44
    /// The rainbow, outside in: red … violet.
    static let bow0: UInt8 = 45
    static let glow: UInt8 = 51
    static let glowCore: UInt8 = 52
    static let bird: UInt8 = 53
    static let fox: UInt8 = 54
    static let foxDark: UInt8 = 55
    static let flash: UInt8 = 56
    static let flower: UInt8 = 57
    static let flower2: UInt8 = 58
    /// Snow seen through the haze: on the far hills, on the middle hills.
    static let snowFar: UInt8 = 59
    static let snowMid: UInt8 = 60
    static let count = 61

    @inline(__always) static func sky(_ k: Int) -> UInt8 { UInt8(clamp(k, 0, 6)) }

    /// What a paint looks like seen in the pond: the same thing, a shade deeper (water takes some light).
    static let reflected: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        for k in 1...6 { t[k] = UInt8(k - 1) }
        t[Int(sun)] = sunHalo; t[Int(sunHalo)] = sky6
        t[Int(cloudLit)] = cloudMid; t[Int(cloudMid)] = cloudShade; t[Int(cloudShade)] = cloudDark
        t[Int(starBright)] = star
        t[Int(moon)] = moon
        t[Int(grass3)] = grass1; t[Int(grass2)] = grass1; t[Int(grass1)] = grass0
        t[Int(barkLight)] = bark
        t[Int(leaf2)] = leaf1; t[Int(leaf1)] = leaf0
        t[Int(gold2)] = gold1; t[Int(gold1)] = gold0
        t[Int(bloom1)] = bloom0
        t[Int(snow)] = snowShade; t[Int(snowMid)] = snowShade; t[Int(snowFar)] = snowShade
        t[Int(mist)] = cloudShade
        return t
    }()

    /// What a paint becomes in a cloud's shadow (or any shade cast on the land).
    static let shaded: [UInt8] = {
        var t = (0..<256).map { UInt8($0) }
        t[Int(mtn)] = mtnShade
        t[Int(far)] = farShade
        t[Int(mid)] = midShade
        t[Int(grass3)] = grass2; t[Int(grass2)] = grass1; t[Int(grass1)] = grass0
        t[Int(snow)] = snowShade; t[Int(snowShade)] = iceShade
        t[Int(snowMid)] = snowShade; t[Int(snowFar)] = snowShade
        t[Int(ice)] = iceShade
        t[Int(mist)] = cloudMid
        t[Int(flower)] = grass2; t[Int(flower2)] = grass2
        t[Int(leaf2)] = leaf1; t[Int(leaf1)] = leaf0
        t[Int(gold2)] = gold1; t[Int(gold1)] = gold0
        return t
    }()

    /// The inks that are land (a cloud's shadow and the mist fall on these).
    static let isLand: [Bool] = {
        var t = [Bool](repeating: false, count: 256)
        for i in [mtn, mtnShade, far, farShade, mid, midShade, grass0, grass1, grass2, grass3,
                  snow, snowShade, snowFar, snowMid, flower, flower2] { t[Int(i)] = true }
        return t
    }()
}

/// The 4×4 ordered-dither thresholds (0.03 … 0.97).
@inline(__always) func valleyBayer(_ x: Int, _ y: Int) -> Float { Dither.bayer4[((y & 3) << 2) | (x & 3)] }

/// A stable per-pixel random value in [0, 1) (a hash, so a thinning crown loses the same leaves).
@inline(__always) func valleyHash(_ x: Int, _ y: Int, _ seed: UInt64) -> Float {
    // Multiplied as Int64, so the hash is the Mac's where Int is 32 bits (WebAssembly). VX-1099.
    var h = UInt64(bitPattern: Int64(x) &* 73_856_093 ^ Int64(y) &* 19_349_663) ^ (seed &* 0x9E37_79B9_7F4A_7C15)
    h = (h ^ (h >> 31)) &* 0xBF58_476D_1CE4_E5B9
    h ^= h >> 29
    return Float(h & 0xFFFF) / 65536
}

/// What a pixel of the backdrop is (the frame's second byte): the sky, a layer of the land, the pond.
enum VLayer {
    static let sky: UInt8 = 0
    static let mountain: UInt8 = 1
    static let farHills: UInt8 = 2
    static let midHills: UInt8 = 3
    static let rise: UInt8 = 4     // the knoll the tree stands on
    static let meadow: UInt8 = 5
    static let pond: UInt8 = 6
}

/// An ink per pixel. y down, origin top-left.
final class ValleyFrame {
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

    /// Paint only over the sky's own bands (so the sun sets behind the hills, a cloud never covers the
    /// tree, the rainbow stands behind the clouds).
    @inline(__always) func plotSky(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        if ink[i] <= VInk.sky6 { ink[i] = c }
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
}
