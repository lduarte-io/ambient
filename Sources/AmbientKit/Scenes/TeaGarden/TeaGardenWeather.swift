import Foundation

// The garden's weather and sky. The weather is a pure function of the scene's time and the year (so a
// seed's year is the same year every time): spring showers, the rainy season's steady rain, summer's rare
// evening shower, autumn's first cold rain and morning mist, winter's snow. Rain and snow are drawn
// straight from the clock (no lists to fill); petals, leaves and shaken snow are a bounded pool of motes
// that settle as litter on the ground or as rafts on the pond.

struct TGMote {
    var p: Vec2
    var v: Vec2
    var ink: UInt8
    /// 0 petal, 1 leaf, 2 snow, 3 a camellia's whole flower
    var kind: UInt8
    var phase: Double
    var land: Double
    var alive: Bool
}

struct TGLitter { var i: Int32; var ink: UInt8; var born: Double; var big: Bool }

final class TGWeather {
    let geo: TGGeo
    let seed: UInt64
    var rng: SplitMix64

    var rain = 0.0, snowfall = 0.0, overcast = 0.0, mist = 0.0, wind = 0.0, gust = 0.0
    /// 1 while it is cold enough to snow and freeze.
    var cold = 0.0
    var snowCover = 0.0, ice = 0.0
    /// The eaves drip while it rains, for a while after, and through the thaw.
    var wet = 0.0

    var motes: [TGMote] = []
    private var moteNext = 0
    static let moteCap = 260
    var litter: [TGLitter] = []
    private var litterNext = 0
    static let litterCap = 420
    static let litterLife = 150.0
    /// Motes that came down this step: (where, ink, kind).
    var landed: [(Vec2, UInt8, UInt8)] = []

    /// Clouds: a few puffs built once, drifting on the wind.
    struct Cloud { var x: Double; var y: Double; var sprite: Int; var speed: Double }
    var clouds: [Cloud] = []
    var sprites: [[(dx: Int16, dy: Int16, ink: UInt8)]] = []
    var spriteWidth: [Int] = []
    /// The stars: where each starts, and how dark the sky must be to show it. The sky turns, so they drift
    /// slowly west and no pixel holds a star for long (rail 8).
    var stars: [(x: Double, y: Int32, at: Float)] = []
    let tile: [UInt8]

    init(geo: TGGeo, seed: UInt64) {
        self.geo = geo
        self.seed = seed
        rng = SplitMix64(seed: seed)
        let t = TileNoise(size: 64, period: 4, seed: seed &+ 1)
        var bytes = [UInt8](repeating: 0, count: 64 * 64)
        for y in 0..<64 { for x in 0..<64 { bytes[y * 64 + x] = UInt8(clamp(t.sample(Double(x), Double(y)) * 255, 0, 255)) } }
        tile = bytes
        motes.reserveCapacity(Self.moteCap)
        litter.reserveCapacity(Self.litterCap)
        landed.reserveCapacity(32)
        let u = geo.u
        for k in 0..<6 {
            var px: [(dx: Int16, dy: Int16, ink: UInt8)] = []
            let w = rng.range(34, 74) * u, h = rng.range(7, 13) * u
            let lumps = 4 + k % 3
            var discs: [(Double, Double)] = []
            for l in 0..<lumps {
                let t = (Double(l) + 0.5) / Double(lumps)
                discs.append((t * w, h * (0.45 + 0.55 * sin(.pi * t)) * rng.range(0.7, 1)))
            }
            for y in 0..<Int(h + 2) {
                for x in 0..<Int(w + h) {
                    var inside = false, top = false
                    for d in discs {
                        let dx = Double(x) - d.0 - h * 0.5, dy = (h - Double(y)) / max(1, d.1) * (h * 0.5)
                        let r = h * 0.62
                        if dx * dx + dy * dy < r * r { inside = true; if dy > r * 0.55 { top = true } }
                    }
                    if inside {
                        let ink: UInt8 = Double(y) > h - max(1.5, 2 * u) ? TG.cloudShade : (top ? TG.cloudLit : TG.cloudMid)
                        px.append((Int16(x), Int16(y), ink))
                    }
                }
            }
            sprites.append(px)
            spriteWidth.append(Int(w + h))
            clouds.append(Cloud(x: rng.range(-0.1, 1.0) * geo.Wd, y: geo.y(0.03) + rng.unit() * geo.y(0.17), sprite: k, speed: rng.range(0.6, 1.4)))
        }
        for _ in 0..<Int(110 * geo.Wd / 576) {
            let x = rng.range(0, geo.Wd), y = rng.int(0, max(1, geo.wallTop - 1))
            stars.append((x, Int32(y), Float(rng.range(0.15, 0.95))))
        }
    }

    // MARK: The year's weather

    /// How much of the weather's slow noise it takes to bring rain or snow at this point of the year
    /// (lower = wetter): showers in spring, steady rain in the rainy season, snow most of the winter.
    static let wetKeys: [(Double, Double)] = [(0, 0.9), (0.03, 0.72), (0.24, 0.72), (0.26, 0.36), (0.33, 0.36), (0.35, 0.88), (0.5, 0.84),
                                              (0.69, 0.8), (0.71, 0.5), (0.755, 0.5), (0.77, 0.45), (0.92, 0.45), (0.94, 0.92), (1, 0.9)]
    static func wetThreshold(_ yp: Double) -> Double {
        let keys = wetKeys
        for k in 1..<keys.count where yp <= keys[k].0 {
            let a = keys[k - 1], b = keys[k]
            return a.1 + (b.1 - a.1) * (yp - a.0) / max(1e-9, b.0 - a.0)
        }
        return 0.9
    }
    static func coldness(_ yp: Double) -> Double { tgRamp(yp, 0.755, 0.775) * (1 - tgRamp(yp, 0.925, 0.945)) }
    static func snowTarget(_ yp: Double) -> Double { tgRamp(yp, 0.775, 0.82) * (1 - tgRamp(yp, 0.925, 0.962)) }
    static func iceTarget(_ yp: Double) -> Double { tgRamp(yp, 0.80, 0.85) * (1 - tgRamp(yp, 0.915, 0.95)) }

    /// Sets the settled state straight to what the year would have made it (the scene's opening).
    func settle(yp: Double) {
        snowCover = Self.snowTarget(yp) * 0.92
        ice = Self.iceTarget(yp)
    }

    func update(dt: Double, time: Double, yp: Double, morning: Double) {
        let n = Noise.smooth(time / 55 + 40, seed: seed &+ 2) * 0.75 + Noise.smooth(time / 19 + 7, seed: seed &+ 3) * 0.25
        let thr = Self.wetThreshold(yp)
        let fall = smoothstep(thr, thr + 0.09, n)
        cold = Self.coldness(yp)
        rain = fall * (1 - cold)
        snowfall = fall * cold
        overcast = max(fall, smoothstep(thr - 0.2, thr, n) * 0.85, cold * 0.3)
        wind = Noise.wander(time / 37, seed: seed &+ 4) * 0.9 + Noise.wander(time / 11, seed: seed &+ 5) * 0.35
        let gg = max(0, Noise.wander(time / 8.5, seed: seed &+ 6))
        gust = gg * gg * (wind < 0 ? -1 : 1)
        let autumn = tgRamp(yp, 0.52, 0.57) * (1 - tgRamp(yp, 0.72, 0.77))
        mist = autumn * morning * (0.55 + 0.45 * Noise.smooth(time / 23, seed: seed &+ 7)) * (1 - rain)
        snowCover = clamp(snowCover + (Self.snowTarget(yp) * 0.92 - snowCover) * approach(dt, 28) + snowfall * dt * 0.012, 0, 1)
        ice += (Self.iceTarget(yp) - ice) * approach(dt, 18)
        let thaw = tgRamp(yp, 0.92, 0.935) * (1 - tgRamp(yp, 0.97, 0.99))
        let wantWet = max(rain, thaw * 0.8)
        wet += (wantWet - wet) * approach(dt, wantWet > wet ? 2 : 14)

        for i in clouds.indices {
            clouds[i].x += (wind * 5 + 2.2) * clouds[i].speed * geo.u * dt
            let w = Double(spriteWidth[clouds[i].sprite])
            if clouds[i].x > geo.Wd + 4 { clouds[i].x = -w - 2 }
            if clouds[i].x < -w - 6 { clouds[i].x = geo.Wd + 2 }
        }

        // Motes fall, flutter and settle.
        landed.removeAll(keepingCapacity: true)
        let u = geo.u
        for i in motes.indices where motes[i].alive {
            var m = motes[i]
            let fallSpeed: Double = m.kind == 0 ? 10 : (m.kind == 1 ? 15 : (m.kind == 2 ? 46 : 60))
            let flutter = m.kind >= 2 ? 0 : sin(time * 2.3 + m.phase) * 9 * u
            m.v.x += ((wind * 13 + gust * 20) * u + flutter - m.v.x) * approach(dt, 0.7)
            m.v.y += (fallSpeed * u * (1 + 0.3 * sin(time * 1.7 + m.phase * 2)) - m.v.y) * approach(dt, 0.5)
            m.p += m.v * dt
            if m.p.y >= m.land {
                m.alive = false
                landed.append((m.p, m.ink, m.kind))
            } else if m.p.x < -4 || m.p.x > geo.Wd + 4 {
                m.alive = false
            }
            motes[i] = m
        }
    }

    func emit(_ m: TGMote) {
        if motes.count < Self.moteCap { motes.append(m) } else {
            // Take a dead mote's place if there is one near the ring's hand; else the oldest's.
            motes[moteNext] = m
            moteNext = (moteNext + 1) % Self.moteCap
        }
    }

    func lay(_ p: Vec2, ink: UInt8, time: Double, big: Bool) {
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < geo.W, y < geo.H else { return }
        let l = TGLitter(i: Int32(y * geo.W + x), ink: ink, born: time, big: big)
        if litter.count < Self.litterCap { litter.append(l) } else {
            litter[litterNext] = l
            litterNext = (litterNext + 1) % Self.litterCap
        }
    }

    /// A breath from the hand: motes near it are pushed along.
    func stir(at p: Vec2, by v: Vec2) {
        let r = 30 * geo.u
        for i in motes.indices where motes[i].alive {
            let d = motes[i].p - p
            let l = d.length
            if l < r { motes[i].v += (v * 0.6 + d * (1 / max(1, l)) * 18 * geo.u) * (1 - l / r) }
        }
    }

    // MARK: Draw

    func drawSky(_ f: TGFrame, kind: UnsafeMutablePointer<UInt8>, night: Double, sun: Vec2?, moon: Vec2?, moonAge: Double, moonSize: Double, time: Double) {
        let W = geo.W, ink = f.ink
        let clear = (1 - overcast) * (1 - overcast)
        if night * clear > 0.08 {
            let v = Float(night * clear)
            let drift = time * 0.45 * geo.u
            for (k, s) in stars.enumerated() where s.at < v {
                var x = (s.x - drift).truncatingRemainder(dividingBy: geo.Wd)
                if x < 0 { x += geo.Wd }
                let i = Int(s.y) * W + min(W - 1, Int(x))
                if kind[i] == TGKind.sky, sin(time * (0.7 + Double(k % 7) * 0.23) + Double(k)) > -0.75 { ink[i] = TG.star }
            }
        }
        func disc(_ c: Vec2, _ r: Double, _ paint: (Double, Double) -> UInt8?) {
            for y in ifloor(c.y - r)...ifloor(c.y + r) {
                for x in ifloor(c.x - r)...ifloor(c.x + r) where x >= 0 && y >= 0 && x < W && y < geo.H {
                    let dx = Double(x) + 0.5 - c.x, dy = Double(y) + 0.5 - c.y
                    if dx * dx + dy * dy <= r * r, kind[y * W + x] == TGKind.sky, let p = paint(dx / r, dy / r) { ink[y * W + x] = p }
                }
            }
        }
        if let s = sun, overcast < 0.75 {
            let r = max(3, 6.5 * geo.u)
            disc(s, r + max(2, 2.5 * geo.u)) { dx, dy in (Int((dx + 2) * 40) + Int((dy + 2) * 40)) & 1 == 0 ? TG.sunHalo : nil }
            disc(s, r) { _, _ in TG.sun }
        }
        if let m = moon, overcast < 0.6 {
            let r = max(3, moonSize * geo.u)
            // The phase: the lit part is what lies on the sun's side of a terminator that crosses the disc.
            let k = cos(2 * .pi * moonAge)   // 1 new … -1 full
            disc(m, r) { dx, dy in
                let edge = (1 - dy * dy).squareRoot() * k
                let lit = moonAge < 0.5 ? dx > edge : dx < -edge
                return lit ? ((dx * 0.7 + dy * 0.5 > 0.45 && (dx + dy) > 0.3) ? TG.moonShade : TG.moon) : nil
            }
        }
        for c in clouds {
            let x0 = Int(c.x), y0 = Int(c.y)
            for p in sprites[c.sprite] {
                let x = x0 + Int(p.dx), y = y0 + Int(p.dy)
                if x >= 0, x < W, y >= 0, y < geo.H, kind[y * W + x] == TGKind.sky { ink[y * W + x] = p.ink }
            }
        }
    }

    /// Cloud shadow sliding over the ground, the gravel and the snow (never under an overcast).
    func drawShadows(_ f: TGFrame, time: Double, strength: Double) {
        guard strength > 0.2 else { return }
        let W = geo.W, H = geo.H, ink = f.ink
        let sx = Int(time * 4.5), sy = Int(time * 0.9)
        let off = sx & 3, bx0 = sx >> 2
        // The shadow's edge is ordered-dithered across a band, so it reads as a soft cloud edge, not steps.
        let cut = 138
        TG.shaded.withUnsafeBufferPointer { shade in
            tile.withUnsafeBufferPointer { tl in
                Dither.bayer4.withUnsafeBufferPointer { bayer in
                    for y in geo.wallBottom..<H {
                        let trow = (((y + sy) / 3) & 63) << 6
                        let brow = (y & 3) << 2
                        let row = y * W
                        var x = -off, b = 0
                        while x < W {
                            let v = Int(tl[trow | ((b &- bx0) & 63)])
                            if v > cut - 30 {
                                for xx in max(0, x)..<min(W, x + 4) where v > cut + Int((bayer[brow | (xx & 3)] - 0.5) * 60) {
                                    ink[row + xx] = shade[Int(ink[row + xx])]
                                }
                            }
                            x += 4; b += 1
                        }
                    }
                }
            }
        }
    }

    func drawLitter(_ f: TGFrame, kind: UnsafeMutablePointer<UInt8>, time: Double) {
        let W = geo.W
        for l in litter where time - l.born < Self.litterLife {
            let i = Int(l.i)
            f.ink[i] = l.ink
            if l.big, i + 1 < W * geo.H { f.ink[i + 1] = l.ink }
        }
    }

    /// Autumn's morning mist lying on the pond: wisps of haze drifting on the air, never a wall. It is
    /// ordered-dithered, at most four pixels in ten, so the garden shows through it everywhere.
    func drawMist(_ f: TGFrame, time: Double) {
        guard mist > 0.05 else { return }
        let W = geo.W, ink = f.ink
        let y0 = Int(geo.pondY(0.56)), y1 = min(geo.H, Int(geo.pondY(0.86)))
        let sx = Int(time * 4), sy = Int(time * 0.6)
        let mid = geo.pondY(0.70), half = Double(y1 - y0) / 2
        tile.withUnsafeBufferPointer { tl in
            for y in y0..<y1 {
                // Thickest over the water's middle, thinning out row by row above and below.
                let band = max(0, 1 - abs(Double(y) - mid) / half)
                let thick = Float(mist * band * 0.6)
                guard thick > 0.02 else { continue }
                let trow = (((y + sy) / 3) & 63) << 6
                for x in 0..<W {
                    // Wisps: the drifting noise, stretched sideways, sets how dense the haze is here
                    // (never past four pixels in ten, so the garden always shows through).
                    let w = min(1, max(0, (Float(tl[trow | (((x + sx) / 7) & 63)]) - 70) / 110))
                    if tgBayer(x, y) < min(0.4, thick * (0.1 + 0.8 * w)) { ink[y * W + x] = TG.mist }
                }
            }
        }
    }

    func drawFalling(_ f: TGFrame, kind: UnsafeMutablePointer<UInt8>, time: Double) {
        let W = geo.W, H = geo.H, u = geo.u
        let area = geo.Wd * geo.Hd / (576 * 373)
        if rain > 0.02 {
            let n = Int(rain * 150 * area)
            let len = max(2, Int(4 * u))
            let slant = wind * 0.35
            for k in 0..<n {
                let sp = 1.5 + tgUnit(k, 21) * 0.9
                let t = time * sp + tgUnit(k, 22) * 7
                let cyc = Int(t.rounded(.down))
                let y = (t - Double(cyc)) * (geo.Hd + 12) - 6
                let x = tgUnit(k &+ cyc &* 131, 23) * geo.Wd * 1.2 - 0.1 * geo.Wd + slant * y
                for d in 0..<len {
                    let px = Int(x + slant * Double(d)), py = Int(y) + d
                    if px >= 0, px < W, py >= 0, py < H, kind[py * W + px] != TGKind.plain { f.ink[py * W + px] = TG.rain }
                }
            }
            // Splashes where it lands.
            let bucket = Int(time * 10)
            for k in 0..<Int(rain * 26 * area) {
                let x = Int(tgUnit(k &+ bucket &* 37, 24) * geo.Wd), y = geo.wallBottom + Int(tgUnit(k &+ bucket &* 41, 25) * Double(H - geo.wallBottom))
                if x < W, y < H, kind[y * W + x] != TGKind.pond, kind[y * W + x] != TGKind.plain { f.ink[y * W + x] = TG.rain }
            }
        }
        if snowfall > 0.02 {
            let n = Int(snowfall * 170 * area)
            for k in 0..<n {
                let sp = 0.085 + tgUnit(k, 31) * 0.07
                let t = time * sp + tgUnit(k, 32) * 5
                let cyc = Int(t.rounded(.down))
                let y = (t - Double(cyc)) * (geo.Hd + 6) - 3
                var x = tgUnit(k &+ cyc &* 97, 33) * geo.Wd + sin(time * 0.8 + Double(k)) * 5 * u + wind * 20 * u * (t - Double(cyc))
                x = x.truncatingRemainder(dividingBy: geo.Wd); if x < 0 { x += geo.Wd }
                let px = Int(x), py = Int(y)
                guard px >= 0, px < W - 1, py >= 0, py < H - 1 else { continue }
                f.ink[py * W + px] = TG.snow1
                if k % 4 == 0 { f.ink[py * W + px + 1] = TG.snow1; f.ink[(py + 1) * W + px] = TG.snow0 }
            }
        }
        // The eaves drip.
        if wet > 0.08 {
            let n = 9
            for k in 0..<n {
                if tgUnit(k, 41) > wet + 0.15 { continue }
                let x = geo.roofLeft + 3 + k * max(1, (W - geo.roofLeft - 4) / n)
                let t = time * (0.55 + tgUnit(k, 42) * 0.5) + tgUnit(k, 43) * 3
                let q = t - t.rounded(.down)
                if q < 0.45 { continue }
                let y = geo.eaveY + 1 + Int(((q - 0.45) / 0.55) * ((q - 0.45) / 0.55) * Double(geo.verandaY - geo.eaveY))
                f.plot(x, y, TG.water2); f.plot(x, y - 1, TG.rain)
            }
        }
        for m in motes where m.alive {
            let x = Int(m.p.x), y = Int(m.p.y)
            f.plot(x, y, m.ink)
            if m.kind == 1 { f.plot(x + (sin(m.phase + time * 3) > 0 ? 1 : -1), y, m.ink) }
            if m.kind >= 2 { f.plot(x + 1, y, m.ink); f.plot(x, y + 1, m.ink); f.plot(x + 1, y + 1, m.kind == 3 ? TG.yellow : m.ink) }
        }
    }
}
