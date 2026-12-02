import Foundation

// The sky over the wetland: sixteen bands of colour from the zenith down to the horizon, dithered where
// band meets band and lifted into hotter bands around the low sun; long bars of cloud drifting on the
// wind with lit edges; the sun and the moon crossing; at night the stars and the Milky Way, wheeling
// slowly. It paints one row at a time into the backdrop cache (Starlings.swift refreshes a sixteenth of
// the rows each frame, and the patch round the sun and moon every frame).

final class StarlingsSky {
    static let bands = 16
    /// Extra bands past the horizon's colour, toward the sun's: the glow round a low sun.
    static let hot = 5
    private static let bayer: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map {
        (Float($0) + 0.5) / 16 - 0.5
    }

    let W: Int
    /// Rows `0 ..< rows` are sky (down to the far shore).
    let rows: Int
    let unit: Double
    private let noiseA: TileNoise, noiseB: TileNoise

    private var bandInk = [UInt32](repeating: 0, count: bands + hot)
    private var cloudLit: UInt32 = 0, cloudMid: UInt32 = 0, cloudBody: UInt32 = 0
    private var sunInk: UInt32 = 0, moonInk: UInt32 = 0, starInk: UInt32 = 0, starDim: UInt32 = 0

    /// How far the clouds have drifted, in pixels (the scene moves it with the wind).
    var drift = 0.0
    /// 0 a clear sky … 1 overcast.
    var cover = 0.4
    private(set) var sun = Vec2.zero
    private(set) var sunR = 0.0
    private(set) var sunShown = false
    private(set) var moon = Vec2.zero
    private(set) var moonR = 0.0
    private(set) var moonShown = false
    /// How full the moon is tonight, 0 a thin crescent … 1 full (the scene sets it by the day).
    var moonPhase = 0.3
    private var glow: Float = 0
    private var glowX: Float = 0
    private var stars: Float = 0
    private var starShift = 0

    init(width: Int, rows: Int, unit: Double, seed: UInt64) {
        W = width
        self.rows = max(1, rows)
        self.unit = unit
        var r = SplitMix64(seed: seed)
        noiseA = TileNoise(size: 256, period: 16, seed: r.next())
        noiseB = TileNoise(size: 256, period: 16, seed: r.next())
    }

    /// Sets the sky for a moment: `phase` of the day, the palette already set for it, `night` seconds of
    /// accumulated time (the stars wheel by it).
    func prepare(palette: StarlingsPalette, phase p: Double, time: Double) {
        let n = StarlingsSky.bands
        let z = palette[.zenith], hi = palette[.high], lo = palette[.low], hz = palette[.horizon]
        for b in 0..<n {
            let v = (Float(b) + 0.5) / Float(n)
            let c: RGB
            if v < 0.45 { c = z.mixed(hi, v / 0.45) }
            else if v < 0.8 { c = hi.mixed(lo, (v - 0.45) / 0.35) }
            else { c = lo.mixed(hz, (v - 0.8) / 0.2) }
            bandInk[b] = c.packed
        }
        let sunC = palette[.sun]
        for k in 0..<StarlingsSky.hot {
            bandInk[n + k] = hz.mixed(sunC, Float(k + 1) / Float(StarlingsSky.hot + 1) * 0.85).packed
        }
        let lit = palette[.cloudLit], body = palette[.cloudBody]
        cloudLit = lit.packed
        cloudMid = lit.mixed(body, 0.55).packed
        cloudBody = body.packed
        sunInk = sunC.mixed(.white, 0.12).packed
        moonInk = RGB(hex: 0xE8E8D8).packed
        starInk = RGB(hex: 0xD8DCF0).packed
        starDim = RGB(hex: 0x6A7498).packed
        stars = palette.stars
        starShift = Int(time * 0.12)

        // The sun: up on the right at dawn, over the top of the picture through the day, down on the
        // left at dusk. The moon: up on the right as the night comes, down on the left before dawn.
        let w = Double(W), hr = Double(rows)
        let s = (p - 0.065) / 0.55
        if s > -0.14, s < 1.14 {
            let alt = sin(.pi * s)
            sun = Vec2(w * (0.74 - 0.46 * clamp(s, 0, 1)), hr - 2 * unit - alt * hr * 2.4)
            sunR = 7.5 * unit
            sunShown = sun.y > -sunR - 2 && sun.y < hr + sunR
            glow = Float(clamp(1 - abs(alt - 0.06) / 0.5, 0, 1))
            glowX = Float(sun.x)
        } else {
            sunShown = false
            glow = 0
        }
        let q = p < 0.3 ? p + 1 : p
        let m = (q - 0.745) / 0.27
        if m > 0, m < 1 {
            moon = Vec2(w * (0.86 - 0.7 * m), hr - sin(.pi * m) * hr * 0.78 + 3 * unit)
            moonR = 6.5 * unit
            moonShown = true
        } else {
            moonShown = false
        }
    }

    /// Paints columns `x0 ..< x1` of sky row `y` into `row` (which points at the row's first pixel).
    func paintRow(_ y: Int, _ x0: Int, _ x1: Int, into row: UnsafeMutablePointer<UInt32>) {
        let n = StarlingsSky.bands
        let last = n + StarlingsSky.hot - 1
        let v = Float(y) / Float(rows)
        let base = v * Float(n)
        let fy = Double(y)
        let cu = 0.2 / unit, cv = 1.45 / unit
        let thr = Float(0.78 - 0.34 * cover) - 0.05 * v
        let glowOn = glow > 0.01
        let invR = 1 / (0.5 * Float(W))
        let dyg = (Float(y) - Float(rows)) * invR * 1.9
        let dyg2 = dyg * dyg
        let starry = stars > 0.02
        let starCut = UInt32(stars * 255)
        // The Milky Way: a slanting river of faint stars.
        let mwC = Float(W) * 0.62, mwW = Float(W) * 0.13
        let milky: UInt32 = 0xFF6A_74A0
        let sunX = ifloor(sun.x), sunY = ifloor(sun.y), sunR2 = Int(sunR * sunR)
        let sunRow = sunShown && abs(y - sunY) <= Int(sunR) + 1
        let moonX = ifloor(moon.x), moonY = ifloor(moon.y), moonR2 = Int(moonR * moonR)
        let moonRow = moonShown && abs(y - moonY) <= Int(moonR) + 1
        // The dark limb's circle, slid off the lit one: a crescent when it nearly covers it, full when clear.
        let bite = Int(moonR * (0.45 + 1.7 * moonPhase))
        let moonSea = RGB(hex: 0xB8B8AE).packed
        let yBayer = (y & 3) * 4
        let slow = drift * 0.02

        var x = x0 & ~1
        while x < x1 {
            let u = (Double(x) + drift) * cu
            let cloud = noiseA.sample(u, fy * cv + slow) * 0.62
                + noiseB.sample(u * 2.3 + 91 + drift * 0.11, fy * cv * 1.9) * 0.38
            var xx = max(x, x0)
            let end = min(x + 2, x1)
            while xx < end {
                var idx = base + StarlingsSky.bayer[(xx & 3) + yBayer] * 0.95
                if glowOn {
                    let dx = (Float(xx) - glowX) * invR
                    let d2 = dx * dx + dyg2
                    if d2 < 1 {
                        let k = 1 - d2
                        idx += glow * k * k * k * 7
                    }
                }
                var c = bandInk[max(0, min(last, Int(idx)))]
                if starry {
                    let hsh = starlingHash(xx + starShift, y)
                    let mw = max(0, 1 - abs(Float(xx + starShift) * 0.55 + Float(y) - mwC) / mwW)
                    let want = 2 + UInt32(mw * mw * 26)
                    if (hsh & 0x3FF) < want, ((hsh >> 12) & 0xFF) < starCut {
                        c = (hsh >> 22) & 3 == 0 ? starInk : starDim
                    } else if mw > 0.25 {
                        // The Milky Way's own faint light, dithered: a soft river across the dark.
                        let lv = (mw - 0.25) * stars * 2.4 + StarlingsSky.bayer[(xx & 3) + yBayer]
                        if lv > 0.95 { c = starlingMix(c, milky, 46) } else if lv > 0.45 { c = starlingMix(c, milky, 24) }
                    }
                }
                if sunRow {
                    let dx = xx - sunX, dy = y - sunY
                    if dx * dx + dy * dy <= sunR2 { c = sunInk }
                }
                if moonRow {
                    let dx = xx - moonX, dy = y - moonY
                    if dx * dx + dy * dy <= moonR2 {
                        let ex = dx - bite, ey = dy + bite / 2
                        if ex * ex + ey * ey > moonR2 {
                            // A few darker seas on the face.
                            c = starlingHash((xx - moonX + 40) / 2, (y - moonY + 40) / 2) & 7 == 0 ? moonSea : moonInk
                        }
                    }
                }
                if cloud > thr {
                    c = cloud > thr + 0.085 ? cloudBody : (cloud > thr + 0.035 ? cloudMid : cloudLit)
                }
                row[xx] = c
                xx += 1
            }
            x += 2
        }
    }
}

// The night's own motion, drawn every frame over the cached sky: the brightest stars twinkle, and now
// and then a shooting star runs down the sky.
extension Starlings {
    func drawNightSky(into out: UnsafeMutablePointer<UInt32>) {
        let stars = palette.stars
        guard stars > 0.05 else { return }
        let mat = land.mat
        let rows = land.waterY
        let shift = Int(clock * 0.12)
        let white: UInt32 = 0xFFF0_F2FF
        let count = W / 10
        for k in 0..<count {
            let hsh = starlingHash(k, 1913)
            let x = (Int(hsh & 0xFFFF) * W / 65536 - shift) % W
            let xx = x < 0 ? x + W : x
            let y = Int((hsh >> 16) & 0x3FF) * rows * 8 / 10 / 1024
            let i = y * W + xx
            guard mat[i] == StarlingsLand.M.sky, starlingLuma(out[i]) < 60 else { continue }
            let tw = sin(time * (1.3 + Double(hsh & 7) * 0.35) + Double(k) * 2.3)
            let a = UInt32(clamp((150 + 100 * tw) * Double(stars), 0, 250))
            out[i] = starlingMix(out[i], white, a)
            // The few brightest flash a tiny cross at the top of their twinkle.
            if k % 5 == 0, tw > 0.55, xx > 0, xx < W - 1, y > 0 {
                let b = a / 3
                out[i - 1] = starlingMix(out[i - 1], white, b)
                out[i + 1] = starlingMix(out[i + 1], white, b)
                out[i - W] = starlingMix(out[i - W], white, b)
                if y + 1 < rows { out[i + W] = starlingMix(out[i + W], white, b) }
            }
        }
        // A shooting star: a bright head and a fading tail.
        guard meteorAge < meteorLife else { return }
        let f = meteorAge / meteorLife
        let fade = f < 0.2 ? f / 0.2 : 1 - (f - 0.2) / 0.8
        let head = meteorFrom + meteorDir * (meteorAge * 150 * unit)
        let tail = 14 * unit * (0.4 + 0.6 * min(1, f * 3))
        let n = max(2, Int(tail))
        for s in 0..<n {
            let p = head - meteorDir * (Double(s) * tail / Double(n))
            let x = ifloor(p.x), y = ifloor(p.y)
            guard x >= 0, x < W, y >= 0, y < rows, mat[y * W + x] == StarlingsLand.M.sky else { continue }
            let a = UInt32(clamp(235 * fade * (1 - Double(s) / Double(n)) * Double(stars), 0, 240))
            out[y * W + x] = starlingMix(out[y * W + x], white, a)
        }
    }

    /// Counts down to the next shooting star (only on a clear night) and ages the one in flight.
    func updateMeteor(_ dt: Double, _ p: Double) {
        meteorAge += dt
        let night = p >= 0.75 || p < 0.025
        guard night, gloom < 0.3 else { return }
        meteorWait -= dt
        guard meteorWait <= 0 else { return }
        meteorWait = rng.range(25, 90)
        meteorAge = 0
        meteorLife = rng.range(0.6, 1.1)
        meteorFrom = Vec2(rng.range(0.1, 0.9) * w, rng.range(0.04, 0.4) * Double(land.waterY))
        let a = rng.range(0.35, 0.8) * (rng.chance(0.5) ? 1 : -1)
        meteorDir = Vec2(sin(a), cos(a))
    }
}
