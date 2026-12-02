import Foundation

// Above the horizon: the banded night sky, stars that come out as the dusk goes and slowly wheel, the moon
// that rises out of the sea, crosses, sets and changes phase from pass to pass, clouds in lanes that
// thicken into a squall's overcast and thin again, and now and then a ship's lights crossing the horizon.

final class CoastSky {
    struct Star {
        var x: Double
        var y: Int
        var phase: Double
        var rate: Double
        /// 0 the brightest … 1 the faintest: a star shows once the night is deep enough for it.
        var magnitude: Double
        var big: Bool
    }

    struct Cloud {
        var x: Double
        var y: Int
        var speed: Double
        var width: Int
        var height: Int
        /// Its shape: 1 where it is cloud; a flat base and rounded heads.
        var mask: [UInt8]
        /// Clouds beyond the cover the weather calls for are not drawn: a squall brings them all.
        var rank: Double
    }

    struct Ship {
        enum Kind { case freighter, trawler, yacht }
        var kind: Kind
        var x: Double
        var speed: Double
        var length: Double
        var lightPhase: Double
    }

    let cam: CoastCamera
    var rng: SplitMix64
    let back: UnsafeMutablePointer<UInt8>
    var stars: [Star] = []
    /// The Milky Way: a slanting river of faint points (x, y, 0 haze … 2 a star), shown on clear deep
    /// nights with no bright moon.
    private(set) var milky: [(x: Float, y: Int32, tone: UInt8)] = []
    var clouds: [Cloud] = []
    var starDrift = 0.0

    var moonU: Double
    var moonGap = 0.0
    var moonAge: Double
    let moonRadius: Double
    let moonSeed: UInt64
    private(set) var moonCenter = Vec2.zero
    /// How much moonlight reaches the coast, 0 … 1 (before cloud).
    private(set) var moonLight = 0.0
    static let moonPass = 19.0 * 60

    /// The ordered-dither thresholds scaled for the deck's integer test.
    nonisolated(unsafe) static let bay60: UnsafeMutablePointer<Int32> = {
        let p = UnsafeMutablePointer<Int32>.allocate(capacity: 16)
        for i in 0..<16 { p[i] = Int32(Dither.bayer4[i] * 60) }
        return p
    }()

    /// A squall's overcast: a streaky cloud deck (tiling), drifting with the wind.
    static let deckW = 512, deckH = 64
    let deck: [UInt8]
    var deckDrift = 0.0

    var ship: Ship?
    var shipIn: Double
    private(set) var ships = 0
    /// The ship's lights this frame (scratch, kept so a frame allocates nothing).
    private var lights: [(x: Int, y: Int, c: UInt8)] = []

    init(cam: CoastCamera, seed: UInt64) {
        self.cam = cam
        rng = SplitMix64(seed: seed)
        let W = cam.width, hz = cam.horizon
        back = .allocate(capacity: W * hz)
        back.initialize(repeating: 0, count: W * hz)
        moonRadius = max(3, 9 * cam.unit)
        moonSeed = rng.next()
        moonU = rng.range(0.06, 0.3)
        moonAge = rng.range(0.2, 0.42)
        shipIn = rng.range(40, 160)
        let tile = TileNoise(size: 128, period: 8, seed: rng.next())
        var d = [UInt8](repeating: 0, count: Self.deckW * Self.deckH)
        for yy in 0..<Self.deckH {
            for xx in 0..<Self.deckW {
                d[yy * Self.deckW + xx] = UInt8(clamp(Double(tile.sample(Double(xx) / 4, Double(yy))) * 1.5 - 0.25, 0, 1) * 255)
            }
        }
        deck = d

        // The bands, zenith to horizon, ordered-dithered into each other.
        let bands = CoastInk.skyBands
        for y in 0..<hz {
            let pos = pow(Double(y) / Double(hz), 1.55) * Double(bands - 1)
            let i = min(bands - 2, Int(pos))
            let t = Float(clamp((pos - Double(i) - 0.2) / 0.6, 0, 1))
            for x in 0..<W {
                back[y * W + x] = CoastInk.bayer(x, y) < t ? CoastInk.sky(i + 1) : CoastInk.sky(i)
            }
        }
        let w = Double(W), h = Double(hz)
        let count = max(12, Int(w * h / 430))
        for _ in 0..<count {
            stars.append(Star(x: rng.range(0, w), y: Int(h * 0.93 * pow(rng.unit(), 1.2)),
                              phase: rng.range(0, 2 * .pi), rate: rng.range(0.3, 1.4),
                              magnitude: rng.unit(), big: rng.chance(0.07)))
        }
        // The river runs from high on one side down toward the horizon on the other, widest in its middle.
        let riverCount = Int(w * h / 26)
        milky.reserveCapacity(riverCount)
        for _ in 0..<riverCount {
            let t = rng.unit()
            let spread = (rng.unit() + rng.unit() + rng.unit() - 1.5) * (7 + 15 * sin(.pi * t)) * cam.unit
            let x = w * (0.02 + 1.1 * t) + spread * 0.5
            let y = h * (0.04 + 0.86 * t * t) - spread
            guard y >= 0, y < h - 2 else { continue }
            let roll = rng.unit()
            milky.append((Float(x), Int32(y), roll < 0.08 ? 2 : roll < 0.4 ? 1 : 0))
        }
        for i in 0..<12 { clouds.append(makeCloud(x: rng.range(-0.25, 1.0) * w, slot: i)) }
        lights.reserveCapacity(96)
        place()
    }

    deinit { back.deallocate() }

    private func makeCloud(x: Double, slot: Int) -> Cloud {
        let u = cam.unit
        // Lanes down the sky; lower ones (toward the horizon) longer and flatter.
        let lane = (Double(slot % 12) + rng.range(0.1, 0.9)) / 12
        let width = max(16, Int(rng.range(50, 140) * u * (0.7 + 0.6 * lane)))
        let height = max(5, Int(Double(width) * rng.range(0.13, 0.22) * (1.15 - 0.4 * lane)))
        var mask = [UInt8](repeating: 0, count: width * height)
        let w = Double(width), h = Double(height)
        var lumps: [(Double, Double, Double)] = []
        for _ in 0..<rng.int(3, 6) {
            let r = h * rng.range(0.35, 0.62)
            lumps.append((w * rng.range(0.16, 0.84), h - r * rng.range(0.75, 1.0), r))
        }
        for yy in 0..<height {
            for xx in 0..<width {
                let px = Double(xx) + 0.5, py = Double(yy) + 0.5
                let bx = (px - w / 2) / (w / 2), by = (py - h) / (h * 0.48)
                var inside = bx * bx + by * by <= 1
                if !inside {
                    for l in lumps {
                        let dx = px - l.0, dy = py - l.1
                        if dx * dx + dy * dy * 1.3 <= l.2 * l.2 { inside = true; break }
                    }
                }
                if inside { mask[yy * width + xx] = 1 }
            }
        }
        return Cloud(x: x, y: Int((0.04 + 0.78 * lane) * Double(cam.horizon)) - height / 2,
                     speed: rng.range(0.6, 1.6) * u, width: width, height: height, mask: mask, rank: rng.unit())
    }

    // MARK: Update

    func update(dt: Double, wind: Double, fog: Double) {
        starDrift += dt * 0.04 * cam.unit
        deckDrift += dt * (3 + 9 * wind) * cam.unit
        for i in clouds.indices {
            clouds[i].x += clouds[i].speed * dt * (0.6 + wind * 1.6)
            if clouds[i].x > Double(cam.width) + 8 {
                let rank = clouds[i].rank
                clouds[i] = makeCloud(x: 0, slot: i)
                clouds[i].rank = rank
                clouds[i].x = -Double(clouds[i].width) - rng.range(4, 160)
            }
        }
        if moonGap > 0 {
            moonGap -= dt
            if moonGap <= 0 {
                moonU = 0
                moonAge = (moonAge + rng.range(0.1, 0.17)).truncatingRemainder(dividingBy: 1)
                if moonAge < 0.13 || moonAge > 0.87 { moonAge = 0.13 + rng.range(0, 0.06) }
            }
        } else {
            moonU += dt / Self.moonPass
            if moonU >= 1 { moonGap = rng.range(160, 300) }
        }
        place(dt: dt)

        if var s = ship {
            s.x += s.speed * dt
            s.lightPhase += dt
            ship = s
            let margin = s.length + 10
            if s.x < -margin || s.x > Double(cam.width) + margin { ship = nil }
        } else {
            shipIn -= dt
            if shipIn <= 0 {
                shipIn = rng.range(240, 560)
                let roll = rng.unit()
                let kind: Ship.Kind = roll < 0.5 ? .freighter : roll < 0.8 ? .trawler : .yacht
                let len = (kind == .freighter ? rng.range(18, 30) : kind == .trawler ? rng.range(7, 10) : rng.range(5, 7)) * cam.unit
                let dir: Double = rng.chance(0.5) ? 1 : -1
                let speed = (kind == .freighter ? rng.range(2.2, 3.4) : rng.range(1.6, 2.6)) * cam.unit * dir
                ship = Ship(kind: kind, x: dir > 0 ? -len - 4 : Double(cam.width) + len + 4, speed: speed,
                            length: len, lightPhase: rng.range(0, 10))
                ships += 1
            }
        }
    }

    var moonFullness: Double { moonAge <= 0.5 ? moonAge * 2 : (1 - moonAge) * 2 }
    var moonUp: Bool { moonGap <= 0 }

    /// Where the moon is; once it has set, its light on the coast fades out over a few seconds (a rate in
    /// `dt`, so it is the same however the show slices its time).
    private func place(dt: Double = 0) {
        guard moonGap <= 0 else {
            moonLight *= exp(-dt * 0.5)
            if moonLight < 0.002 { moonLight = 0 }
            return
        }
        let w = Double(cam.width), h = Double(cam.horizon)
        let arc = sin(.pi * clamp(moonU, 0, 1))
        moonCenter = Vec2(-0.04 * w + 1.08 * w * moonU, h + moonRadius - (h * 0.82 + moonRadius) * pow(arc, 0.75))
        moonLight = smoothstep(0.02, 0.22, arc) * (0.3 + 0.7 * moonFullness)
    }

    // MARK: Draw

    /// `cover` 0 … 1 is how much of the sky the clouds take; `veil` how far they hide the moon.
    func draw(into f: CoastFrame, time: Double, night: Double, cover: Double, storm: Double, fog: Double = 0) {
        let W = cam.width, hz = cam.horizon
        f.ink.update(from: back, count: W * hz)
        let px = f.ink
        let clear = moonRadius * 1.8
        // The Milky Way comes out as the night deepens, if the moon and the weather allow.
        let river = smoothstep(0.6, 0.95, night) * (1 - smoothstep(0.05, 0.3, storm)) * (1 - smoothstep(0.25, 0.6, moonLight))
            * (1 - smoothstep(0.3, 0.7, fog))
        if river > 0.02 {
            let n = Int(Double(milky.count) * river)
            let drift = Float(starDrift), fw = Float(W)
            for k in 0..<n {
                let m = milky[k]
                var fx = (m.x - drift).truncatingRemainder(dividingBy: fw)
                if fx < 0 { fx += fw }
                let i = Int(m.y) * W + min(W - 1, Int(fx))
                px[i] = m.tone == 2 ? CoastInk.starDim : m.tone == 1 ? CoastInk.sky(5) : CoastInk.sky(4)
            }
        }
        let shown = (0.25 + 0.75 * night) * (1 - 0.85 * storm)
        let lowest = Double(hz) * (0.55 + 0.45 * night)
        for s in stars where s.magnitude < shown && Double(s.y) < lowest {
            var fx = (s.x - starDrift).truncatingRemainder(dividingBy: Double(W))
            if fx < 0 { fx += Double(W) }
            let x = min(W - 1, Int(fx)), y = s.y
            if moonUp, abs(Double(x) - moonCenter.x) < clear, abs(Double(y) - moonCenter.y) < clear { continue }
            let v = sin(s.phase + time * s.rate) + 0.35 * sin(s.phase * 3 + time * s.rate * 2.7)
            if v < -0.8 { continue }
            let bright = v > 0.9 - 0.5 * (1 - s.magnitude / max(0.01, shown))
            px[y * W + x] = bright ? CoastInk.starBright : CoastInk.starDim
            if s.big, bright {
                if x > 0 { px[y * W + x - 1] = CoastInk.starDim }
                if x < W - 1 { px[y * W + x + 1] = CoastInk.starDim }
                if y > 0 { px[(y - 1) * W + x] = CoastInk.starDim }
                if y + 1 < hz { px[(y + 1) * W + x] = CoastInk.starDim }
            }
        }
        if moonUp { drawMoon(px) }
        drawDeck(px, storm: storm)
        drawClouds(px, night: night, cover: cover, storm: storm)
    }

    private func drawMoon(_ px: UnsafeMutablePointer<UInt8>) {
        let W = cam.width, hz = cam.horizon
        let r = moonRadius, c = moonCenter
        let halo = r * 3
        let y0 = max(0, Int(c.y - halo)), y1 = min(hz, Int(c.y + halo) + 1)
        let x0 = max(0, Int(c.x - halo)), x1 = min(W, Int(c.x + halo) + 1)
        guard y0 < y1, x0 < x1 else { return }
        let k = moonFullness
        let waxing = moonAge <= 0.5
        let terminator = cos(.pi * k)
        let tilt = 0.4, ct = cos(tilt), st = sin(tilt)
        let glow = Float(moonLight)
        for y in y0..<y1 {
            let dy = Double(y) + 0.5 - c.y
            for x in x0..<x1 {
                let dx = Double(x) + 0.5 - c.x
                let d2 = dx * dx + dy * dy
                if d2 <= r * r {
                    let nx = (dx * ct - dy * st) / r, ny = (dx * st + dy * ct) / r
                    let limb = max(0, 1 - ny * ny).squareRoot()
                    let lit = waxing ? nx >= limb * terminator : -nx >= limb * terminator
                    if lit {
                        let mare = Noise.smooth(nx * 2.2 + 7, ny * 2.2 + 3, seed: moonSeed)
                        px[y * W + x] = mare > 0.6 ? CoastInk.moonMare : CoastInk.moonLit
                    } else {
                        px[y * W + x] = CoastInk.sky(1)
                    }
                } else if d2 < halo * halo {
                    let d = d2.squareRoot()
                    let fall = Float(1 - (d - r) / (halo - r)) * glow
                    let t = CoastInk.bayer(x, y)
                    let cur = px[y * W + x]
                    guard cur < CoastInk.starDim else { continue }
                    if fall > 0.55 + 0.4 * t { px[y * W + x] = CoastInk.sky(5) }
                    else if fall > 0.12 + 0.5 * t { px[y * W + x] = max(cur, CoastInk.sky(4)) }
                }
            }
        }
    }

    /// The overcast closing in as a squall builds: thickest overhead, thinning to the horizon, gaps in it
    /// (the moon may show through one) until it is whole.
    private func drawDeck(_ px: UnsafeMutablePointer<UInt8>, storm: Double) {
        guard storm > 0.05 else { return }
        let W = cam.width, hz = cam.horizon
        let dw = Self.deckW, dh = Self.deckH
        let off = ((Int(deckDrift) % dw) + dw) % dw
        let bay60 = Self.bay60
        deck.withUnsafeBufferPointer { d in
            for y in 0..<hz {
                let dens = Int32(storm * (1.25 - 0.55 * Double(y) / Double(hz)) * 300)
                guard dens > 20 else { continue }
                let row = (y & (dh - 1)) * dw
                let bRow = (y & 3) << 2
                for x in 0..<W {
                    let t = Int32(d[row + ((x + off) & (dw - 1))]) + bay60[bRow | (x & 3)]
                    if dens > 330 - t { px[y * W + x] = dens > 420 - t ? CoastInk.cloudDark : CoastInk.sky(1) }
                }
            }
        }
    }

    private func drawClouds(_ px: UnsafeMutablePointer<UInt8>, night: Double, cover: Double, storm: Double) {
        let W = cam.width, hz = cam.horizon
        let moonUp = self.moonUp
        let reach = moonRadius * 7, reach2 = reach * reach
        for c in clouds where c.rank < cover {
            let near = moonUp && abs(c.x + Double(c.width) / 2 - moonCenter.x) < Double(c.width) / 2 + reach
            let x0 = Int(c.x)
            c.mask.withUnsafeBufferPointer { m in
                for yy in 0..<c.height {
                    let y = c.y + yy
                    guard y >= 0, y < hz else { continue }
                    // The afterglow at dusk catches the clouds low in the sky.
                    let glow = Float(max(0, 1 - night * 1.5) * Double(y) / Double(hz)) * Float(1 - storm)
                    for xx in 0..<c.width where m[yy * c.width + xx] != 0 {
                        let x = x0 + xx
                        guard x >= 0, x < W else { continue }
                        // The tops catch the light: one row at the edge, a dithered second below it.
                        let edge1 = yy == 0 || m[(yy - 1) * c.width + xx] == 0
                        let edge2 = !edge1 && (yy < 2 || m[(yy - 2) * c.width + xx] == 0)
                        var ink = CoastInk.cloudDark
                        if edge1 || edge2 {
                            var lit = glow
                            if near {
                                let dx = Double(x) - moonCenter.x, dy = Double(y) - moonCenter.y
                                let d2 = dx * dx + dy * dy
                                if d2 < reach2 { lit = max(lit, Float(moonLight * 1.4 * (1 - d2 / reach2))) }
                            }
                            if edge2 { lit *= 0.55 }
                            if lit > CoastInk.bayer(x, y) * 0.8 { ink = CoastInk.cloudLit }
                        }
                        px[y * W + x] = ink
                    }
                }
            }
        }
    }

    /// The ship, on the horizon line, and its lights' broken reflections on the far water. `haze` 0 … 1:
    /// fog at the horizon swallows it.
    func drawShip(into f: CoastFrame, time: Double, haze: Double) {
        guard let s = ship, haze < 0.85 else { return }
        let W = cam.width, hz = cam.horizon, u = cam.unit
        let px = f.ink
        func put(_ x: Int, _ y: Int, _ c: UInt8) {
            guard x >= 0, x < W, y >= 0, y < cam.height else { return }
            px[y * W + x] = c
        }
        let dir = s.speed > 0 ? 1 : -1
        let x0 = Int(s.x - s.length / 2), x1 = Int(s.x + s.length / 2)
        let hullH = max(1, Int(1.6 * u))
        // Its lights, kept to: a white masthead light, the side light we see, a few deck lights.
        lights.removeAll(keepingCapacity: true)
        switch s.kind {
        case .freighter:
            for x in x0...x1 { for y in (hz - hullH)...hz { put(x, y, CoastInk.rock0) } }
            // The superstructure aft, a mast forward.
            let aft = dir > 0 ? x0 + Int(2 * u) : x1 - Int(6 * u)
            for x in aft..<(aft + Int(4 * u)) { for y in (hz - hullH - Int(3 * u))..<(hz - hullH) { put(x, y, CoastInk.rock0) } }
            let fore = dir > 0 ? x1 - Int(4 * u) : x0 + Int(4 * u)
            for y in (hz - hullH - Int(5 * u))..<(hz - hullH) { put(fore, y, CoastInk.rock0) }
            lights.append((fore, hz - hullH - Int(5 * u) - 1, CoastInk.starBright))
            lights.append((aft + Int(2 * u), hz - hullH - Int(3 * u) - 1, CoastInk.starBright))
            // Lit portholes along the bridge, and a row of deck lights the length of the hull.
            for k in stride(from: 0, to: Int(4 * u), by: 2) { lights.append((aft + k, hz - hullH - Int(1.5 * u), CoastInk.warm4)) }
            for x in stride(from: x0 + Int(2 * u), to: x1 - Int(2 * u), by: max(3, Int(4 * u))) where x < aft || x > aft + Int(4 * u) {
                lights.append((x, hz - hullH, CoastInk.warm3))
            }
            lights.append((dir > 0 ? x1 - 1 : x0 + 1, hz - hullH - 1, dir > 0 ? CoastInk.shipGreen : CoastInk.shipRed))
        case .trawler:
            for x in x0...x1 { for y in (hz - hullH)...hz { put(x, y, CoastInk.rock0) } }
            let wh = s.x - Double(dir) * 1.5 * u
            for x in Int(wh - 1.5 * u)...Int(wh + 1.5 * u) { for y in (hz - hullH - Int(2.5 * u))..<(hz - hullH) { put(x, y, CoastInk.rock0) } }
            let mast = Int(s.x + Double(dir) * 2 * u)
            for y in (hz - hullH - Int(6 * u))..<(hz - hullH) { put(mast, y, CoastInk.rock0) }
            lights.append((mast, hz - hullH - Int(6 * u) - 1, CoastInk.starBright))
            // Work lights on deck, warm.
            lights.append((Int(wh), hz - hullH - 1, CoastInk.warm4))
            lights.append((Int(wh) + dir, hz - hullH - 1, CoastInk.warm3))
            lights.append((Int(s.x - Double(dir) * 3 * u), hz - hullH, dir > 0 ? CoastInk.shipGreen : CoastInk.shipRed))
        case .yacht:
            for x in x0...x1 { put(x, hz, CoastInk.rock0); put(x, hz - 1, CoastInk.rock0) }
            let mast = Int(s.x)
            for y in (hz - Int(9 * u))..<(hz - 1) { put(mast, y, CoastInk.rock0) }
            // Its sail, dark against the band.
            for dy in 0..<Int(7 * u) {
                let w = Int(Double(dy) * 0.45)
                for k in 0...w { put(mast - dir * (k + 1), hz - Int(8 * u) + dy, CoastInk.rock1) }
            }
            lights.append((mast, hz - Int(9 * u) - 1, CoastInk.starBright))
            lights.append((x0 + (x1 - x0) / 2, hz - 1, dir > 0 ? CoastInk.shipGreen : CoastInk.shipRed))
        }
        let twinkle = Int(time * 9 + s.lightPhase * 3)
        for (k, l) in lights.enumerated() {
            if haze > 0.5, (k + twinkle) % 3 == 0 { continue }
            put(l.x, l.y, l.c)
            // A broken streak on the water below.
            let len = Int((4 + 5 * Noise.smooth(time * 0.7 + Double(k), seed: moonSeed)) * u)
            for dy in stride(from: 2, to: 2 + len, by: 2) {
                let jitter = Int((Noise.smooth(time * 2 + Double(dy) * 0.7 + Double(k * 5), seed: moonSeed &+ 2) - 0.5) * 2.4)
                let c: UInt8 = l.c == CoastInk.starBright ? (dy < 4 ? CoastInk.crest : CoastInk.sea(5)) : (l.c == CoastInk.shipRed || l.c == CoastInk.shipGreen ? CoastInk.sea(5) : CoastInk.warm2)
                put(l.x + jitter, hz + dy, c)
            }
        }
    }
}
