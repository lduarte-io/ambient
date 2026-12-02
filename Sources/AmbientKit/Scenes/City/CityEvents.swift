import Foundation

// What the street trees let go, and the city's rarer moments. Petals in spring and leaves in autumn come
// down from the crowns, flutter on the wind, lie where they land, and in every gust skitter along the
// pavement and the road until they fetch up against the kerb, where they pile in the gutter (a passing
// car sends the ones in its lane flying). And, on a clear night once in a long while (more often at the
// weekend), a few fireworks go up beyond the skyline.

struct CityFleck {
    var x: Double, y: Double
    var vx: Double, vy: Double
    /// The row it comes to rest on.
    var ground: Double
    /// 0 falling, 1 lying, 2 skittering along the ground.
    var state: UInt8
    var petal: Bool
    var onRoad: Bool
    var colour: RGB
    var phase: Double
    var life: Double
    /// A clump of snow shaken off a bough: it drops, lies a moment, and is one with the snow.
    var snow = false
}

struct CityFirework {
    var x: Double
    var from: Double
    var burstY: Double
    var t = 0.0
    var rise: Double
    var colour: RGB
    var seed: UInt32
}

struct CityEvents {
    var flecks: [CityFleck] = []
    static let maxFlecks = 150
    /// Per column, what has piled against the far kerb: petals, leaves (0 … 1).
    var petalPile: [Float]
    var leafPile: [Float]
    /// The share of a second's fall still owed, per kind.
    var owed = (petal: 0.0, leaf: 0.0)
    var pileClock = 0.0
    var fireworks: [CityFirework] = []
    var nextShow: Double
    var showLeft = 0
    var nextRocket = 0.0

    init(width: Int, rng: inout SplitMix64) {
        flecks.reserveCapacity(CityEvents.maxFlecks + 2)
        petalPile = [Float](repeating: 0, count: width)
        leafPile = [Float](repeating: 0, count: width)
        nextShow = rng.range(600, 2400)
    }

    static let leafColours: [UInt32] = [0xD86A2A, 0xE8A23A, 0xB8402A, 0xC88A30, 0xD8B83A, 0x9A5A22]
    static let petalColours: [UInt32] = [0xFFC8DC, 0xF8A8C8, 0xFFE4EE, 0xF4F0E0]
    static let sparks: [UInt32] = [0xFF6AA8, 0xFFD060, 0x6AF0A0, 0x6AD8FF, 0xFF8A50, 0xE8E8FF]

    /// One more petal or leaf off a tree. At the cap the oldest thing lying on the ground makes room (it
    /// was going anyway), so a fresh fall — or a shaken tree — always shows.
    mutating func shed(from t: CityTree, petal: Bool, layout L: CityLayout, wind: Double, rng: inout SplitMix64,
                       colour: RGB? = nil, snow: Bool = false) {
        if flecks.count >= CityEvents.maxFlecks { makeRoom() }
        let list = petal ? CityEvents.petalColours : CityEvents.leafColours
        var col = colour ?? RGB(hex: list[rng.int(0, list.count - 1)])
        if colour == nil, petal, t.kind != .cherry { col = RGB(hex: 0xE8ECC8) }
        let onRoad = !snow && rng.chance(0.3)
        let ground = onRoad ? Double(L.roadTop) + rng.range(2, 30) : Double(L.groundY) + rng.range(3, 15)
        flecks.append(CityFleck(x: Double(t.x) + rng.range(-Double(t.r), Double(t.r)), y: Double(t.crownY) + rng.range(-Double(t.r) * 0.6, Double(t.r) * 0.5),
                                vx: wind * 0.3, vy: snow ? rng.range(26, 40) : petal ? rng.range(7, 11) : rng.range(10, 16), ground: ground, state: 0,
                                petal: petal, onRoad: onRoad, colour: col, phase: rng.range(0, 6.3),
                                life: snow ? rng.range(1.5, 4) : rng.range(45, 110), snow: snow))
    }

    /// The oldest fleck lying on the ground goes (the one with least life left); failing that, the
    /// oldest in the air.
    mutating func makeRoom() {
        guard !flecks.isEmpty else { return }
        var pick = -1, least = Double.infinity, anyPick = 0, anyLeast = Double.infinity
        for (i, f) in flecks.enumerated() {
            if f.state == 1, f.life < least { least = f.life; pick = i }
            if f.life < anyLeast { anyLeast = f.life; anyPick = i }
        }
        let i = pick >= 0 ? pick : anyPick
        flecks[i] = flecks[flecks.count - 1]
        flecks.removeLast()
    }

    mutating func update(_ dt: Double, layout L: CityLayout, petalFall: Double, leafFall: Double, wind: Double, gust: Double,
                         rain: Double, vehicles: [CityVehicle], night: Bool, clearSky: Bool, weekend: Bool,
                         rng: inout SplitMix64) {
        // The trees let go, more in a gust.
        if !L.trees.isEmpty {
            let blow = 0.3 + 2.6 * gust
            owed.petal += petalFall * 2.4 * blow * dt
            owed.leaf += leafFall * 2.9 * blow * dt
            while owed.petal >= 1 {
                owed.petal -= 1
                let t = L.trees[rng.int(0, L.trees.count - 1)]
                if t.kind == .cherry || rng.chance(0.25) { shed(from: t, petal: true, layout: L, wind: wind, rng: &rng) }
            }
            while owed.leaf >= 1 {
                owed.leaf -= 1
                shed(from: L.trees[rng.int(0, L.trees.count - 1)], petal: false, layout: L, wind: wind, rng: &rng)
            }
        }
        let W = Double(L.W)
        let gutter = Double(L.roadTop)
        var i = 0
        while i < flecks.count {
            var f = flecks[i]
            var gone = false
            switch f.state {
            case 0:
                f.vx += (wind * (f.snow ? 0.12 : 0.55) - f.vx) * approach(dt, 0.9)
                f.x += (f.vx + (f.snow ? 0 : sin(f.y * 0.33 + f.phase) * (f.petal ? 9 : 6))) * dt
                f.y += f.vy * dt
                if f.y >= f.ground { f.y = f.ground; f.state = 1 }
            case 1:
                f.life -= dt
                // A gust lifts it and sends it along the ground; a car in its lane does too.
                if !f.snow, gust > 0.4, rng.chance(dt * gust * (f.petal ? 1.6 : 1.1)) { f.state = 2; f.vx = wind * rng.range(0.7, 1.3) }
                else if f.onRoad {
                    for v in vehicles where v.speed > 8 {
                        let base = Double(v.lane == 0 ? L.farLaneY : L.nearLaneY)
                        if f.y > base - 13, f.y < base + 3, f.x > v.x - 5, f.x < v.x + Double(v.length) + 5 {
                            f.state = 2
                            f.vx = v.dir * rng.range(16, 34)
                            break
                        }
                    }
                }
                if f.life <= 0 { gone = true }
            default:
                f.x += f.vx * dt
                f.phase += dt * 9
                f.vx *= 1 - min(1, dt * 0.5)
                // Along the ground it works its way to the kerb.
                f.y += (f.onRoad ? -4.5 : 4.5) * dt
                let atKerb = f.onRoad ? f.y <= gutter + 1 : f.y >= Double(L.curbY) - 1
                if atKerb {
                    let xi = Int(f.x)
                    if xi >= 1, xi < L.W - 1 {
                        if f.petal { petalPile[xi] = min(1, petalPile[xi] + 0.2); petalPile[xi - 1] = min(1, petalPile[xi - 1] + 0.1); petalPile[xi + 1] = min(1, petalPile[xi + 1] + 0.1) }
                        else { leafPile[xi] = min(1, leafPile[xi] + 0.22); leafPile[xi - 1] = min(1, leafPile[xi - 1] + 0.12); leafPile[xi + 1] = min(1, leafPile[xi + 1] + 0.12) }
                    }
                    gone = true
                } else if abs(f.vx) < 5 || (gust < 0.25 && rng.chance(dt * 1.5)) { f.state = 1 }
            }
            if f.x < -12 || f.x > W + 12 { gone = true }
            if gone {
                flecks[i] = flecks[flecks.count - 1]
                flecks.removeLast()
            } else {
                flecks[i] = f
                i += 1
            }
        }
        // The piles sink away slowly (the rain takes petals faster), and the wind evens them out.
        let pd = Float(dt * (0.006 + 0.02 * rain)), ld = Float(dt * 0.0042)
        pileClock += dt
        if pileClock >= 0.5 {
            let n = Float(pileClock / dt)
            pileClock = 0
            for x in 0..<L.W {
                if petalPile[x] > 0 { petalPile[x] = max(0, petalPile[x] - pd * n) }
                if leafPile[x] > 0 { leafPile[x] = max(0, leafPile[x] - ld * n) }
            }
        }

        // Fireworks.
        nextShow -= dt
        if nextShow <= 0 {
            nextShow = weekend ? rng.range(500, 1400) : rng.range(1200, 3000)
            if night, clearSky { showLeft = rng.int(3, 7); nextRocket = 0 }
        }
        if showLeft > 0 {
            nextRocket -= dt
            if nextRocket <= 0 {
                showLeft -= 1
                nextRocket = rng.range(0.8, 2.2)
                let x = rng.range(Double(L.W) * 0.15, Double(L.W) * 0.85)
                let from = Double(L.farTop[clamp(Int(x), 0, L.W - 1)])
                fireworks.append(CityFirework(x: x, from: from, burstY: rng.range(16, Double(L.skyBottom) * 0.35),
                                              rise: rng.range(1.0, 1.6),
                                              colour: RGB(hex: CityEvents.sparks[rng.int(0, CityEvents.sparks.count - 1)]),
                                              seed: UInt32(truncatingIfNeeded: rng.next())))
            }
        }
        for i in fireworks.indices { fireworks[i].t += dt }
        fireworks.removeAll { $0.t > $0.rise + 2.4 }
    }
}

extension CityScene {
    /// The piles against the kerb, then every petal and leaf in the air or on the ground.
    func drawLeaves(_ c: ColorCanvas) {
        let L = layout
        if snow.depth < 0.35 {
            let top = L.roadTop
            for x in 0..<W {
                let p = events.petalPile[x], l = events.leafPile[x]
                guard p > 0.04 || l > 0.04 else { continue }
                let h = min(4, Int((p + l) * 3.4 + 0.5))
                for k in 0..<h {
                    let pick = CityHash.u32(UInt32(truncatingIfNeeded: x &* 73 &+ 5), UInt32(k))
                    let petal = Float(pick & 255) / 255 < p / max(0.001, p + l)
                    let hex = petal ? CityEvents.petalColours[Int(pick >> 8 % 4)] : CityEvents.leafColours[Int(pick >> 8 % 6)]
                    // Up the kerb's face first, then out into the gutter.
                    c.plot(x, k == 3 ? L.curbY : top + k, light.still(RGB(hex: hex)))
                }
            }
        }
        for f in events.flecks {
            let x = Int(f.x), y = Int(f.y)
            if f.snow {
                guard x >= 0, x < W - 1, y >= 1, y < H else { continue }
                let col = snowAt(x, y)
                c.plot(x, y, col)
                if f.state == 0 { c.plot(x + 1, y, col); c.plot(x, y - 1, snowDark) }
                continue
            }
            if f.state == 1 {
                let col = light.still(f.colour)
                c.plot(x, y, col)
                if !f.petal { c.plot(x + 1, y, col.mixed(.black, 0.25)) }
                continue
            }
            let col = light.lit(f.colour, warm: light.lamps * 0.3)
            let hop = f.state == 2 && Int(f.phase) & 1 == 0 ? 1 : 0
            c.plot(x, y - hop, col)
            // Fluttering: now flat, now edge-on.
            if Int(f.y * 0.5 + f.phase) & 1 == 0 { c.plot(x + 1, y - hop, col) } else if !f.petal { c.plot(x, y - hop - 1, col.mixed(.black, 0.2)) }
        }
    }

    func drawFireworks(_ c: ColorCanvas) {
        for f in events.fireworks {
            if f.t < f.rise {
                // The rocket climbing, its sparks trailing.
                let k = f.t / f.rise
                let y = f.from + (f.burstY - f.from) * (1 - (1 - k) * (1 - k))
                for s in 0..<4 {
                    let py = Int(y) + s * 2, px = Int(f.x + sin(f.t * 30 + Double(s)) * 0.6)
                    if skyVisible(px, py) { c.add(px, py, RGB(255, 220, 160), 0.9 - Float(s) * 0.2) }
                }
                continue
            }
            let t = f.t - f.rise
            let fade = Float(max(0, 1 - t / 2.4))
            // Two rings: the outer in the shell's colour, the inner in a warm white that dies first.
            for ring in 0..<2 {
                let n = ring == 0 ? 28 : 14
                let colour = ring == 0 ? f.colour : RGB(255, 236, 200)
                let ringFade = ring == 0 ? fade : Float(max(0, 1 - t / 1.3))
                guard ringFade > 0 else { continue }
                for k in 0..<n {
                    let a = Double(k) / Double(n) * 2 * .pi + Double(f.seed % 100) * 0.01 + Double(ring) * 0.2
                    let speed = (ring == 0 ? 34 : 17) + Double(CityHash.u32(f.seed, UInt32(k + ring * 40)) % 7)
                    let drag = (1 - exp(-t * 1.5)) / 1.5
                    let px = f.x + cos(a) * speed * drag
                    let py = f.burstY + sin(a) * speed * drag + 7 * t * t
                    for tail in 0..<3 {
                        let back = Double(tail) * 1.4 * (1 - min(1, t))
                        let tx = Int(px - cos(a) * back), ty = Int(py - sin(a) * back - Double(tail) * t * 1.5)
                        if skyVisible(tx, ty) { c.add(tx, ty, colour, ringFade * (tail == 0 ? 1 : tail == 1 ? 0.55 : 0.3)) }
                    }
                    // Glitter as it fades.
                    if t > 1.2, CityHash.unit(f.seed &+ UInt32(k), UInt32(truncatingIfNeeded: Int(t * 14))) < 0.4 {
                        let gx = Int(px), gy = Int(py) + 1
                        if skyVisible(gx, gy) { c.add(gx, gy, RGB(255, 255, 255), ringFade * 0.8) }
                    }
                }
            }
            if t < 0.15 { // the flash of the burst
                for dy in -2...2 { for dx in -2...2 where skyVisible(Int(f.x) + dx, Int(f.burstY) + dy) {
                    c.add(Int(f.x) + dx, Int(f.burstY) + dy, RGB(255, 250, 230), 0.5)
                } }
            }
        }
    }
}
