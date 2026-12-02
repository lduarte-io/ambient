import Foundation

// The water: the creek running (high and white with riffles in the melt, low and clear in autumn, a dark
// thread between ice shelves in winter) and the beaver pond (the sky lying on it in bands, trout rings on
// a summer evening, ice from its edges, snow on the ice). A stone's rings, a crack in the ice, leaves
// spinning down the current. Every list is bounded and the oldest makes room.

final class HCWater {
    let geo: HCGeometry
    var rng: SplitMix64
    struct Ring { var p: Vec2; var age: Double; var life: Double; var size: Double }
    var rings: [Ring] = []
    static let maxRings = 24
    struct Crack { var p: Vec2; var age: Double; var seed: UInt64 }
    var cracks: [Crack] = []
    static let maxCracks = 14
    static let crackLife = 16.0
    struct Floater { var p: Vec2; var ink: UInt8; var age: Double }
    var floaters: [Floater] = []
    static let maxFloaters = 40
    var nextRise = 4.0
    /// The beaver, crossing the pond from its lodge at dusk, a V of ripples behind its head.
    var beaver: Vec2?
    var beaverDir = -1.0
    var beaverGoal = 0.0
    var beaverNext = 15.0

    init(geo: HCGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        rings.reserveCapacity(Self.maxRings + 1)
        cracks.reserveCapacity(Self.maxCracks + 1)
        floaters.reserveCapacity(Self.maxFloaters + 1)
    }

    /// Rings on the water; when the list is full the oldest goes.
    func ring(at p: Vec2, size: Double, life: Double) {
        if rings.count >= Self.maxRings { rings.removeFirst() }
        rings.append(Ring(p: p, age: 0, life: life, size: size))
    }

    /// A crack in the ice: it refreezes over a quarter of a minute; a new one always lands.
    func crack(at p: Vec2) {
        if cracks.count >= Self.maxCracks { cracks.removeFirst() }
        cracks.append(Crack(p: p, age: 0, seed: rng.next()))
    }

    func float(_ p: Vec2, ink: UInt8) {
        if floaters.count >= Self.maxFloaters { floaters.removeFirst() }
        floaters.append(Floater(p: p, ink: ink, age: 0))
    }

    func update(dt: Double, time: Double, ice: Double, troutOut: Bool, high: Double, dusk: Bool = false) {
        let u = geo.unit
        if var b = beaver {
            b.x += beaverDir * 6.5 * u * dt
            b.y += sin(time * 0.7) * 0.6 * u * dt
            if (beaverDir < 0 && b.x <= beaverGoal) || (beaverDir > 0 && b.x >= beaverGoal) || ice > 0.3 {
                // At the far side: a slap of the tail, and it is under.
                if rng.chance(0.5) { ring(at: b, size: 10 * u, life: 2.2); ring(at: b, size: 5 * u, life: 1.4) }
                beaver = nil; beaverNext = rng.range(25, 70)
            } else { beaver = b }
        } else {
            beaverNext -= dt
            if beaverNext <= 0, dusk, ice < 0.15 {
                let lodge = geo.pondCenter + Vec2(geo.pondRX * 0.42, -geo.pondRY * 0.1)
                beaverDir = -1
                beaver = lodge
                beaverGoal = geo.pondCenter.x - geo.pondRX * rng.range(0.45, 0.75)
            } else if beaverNext <= 0 { beaverNext = rng.range(8, 20) }
        }
        var i = 0
        while i < rings.count {
            rings[i].age += dt
            if rings[i].age >= rings[i].life { rings.remove(at: i) } else { i += 1 }
        }
        i = 0
        while i < cracks.count {
            cracks[i].age += dt * (ice < 0.3 ? 6 : 1)
            if cracks[i].age >= Self.crackLife { cracks.remove(at: i) } else { i += 1 }
        }
        // Leaves ride the current down and out of the picture; on the pond they turn slowly.
        let H = Double(geo.height)
        i = 0
        while i < floaters.count {
            var fl = floaters[i]
            fl.age += dt
            if geo.inPond(fl.p.x, fl.p.y) {
                fl.p.x += sin(time * 0.5 + fl.age) * 1.2 * dt * geo.unit
            } else {
                let t = geo.meadowDepth(fl.p.y)
                fl.p.y += (9 + 16 * high) * (0.4 + t) * dt * geo.unit
                let t2 = geo.meadowDepth(fl.p.y)
                fl.p.x = geo.creekX(t2) + sin(fl.age * 2.2 + Double(fl.ink)) * geo.creekHalf(t2) * 0.5
            }
            if fl.p.y > H + 3 || fl.age > 60 || ice > 0.5 { floaters.remove(at: i) } else { floaters[i] = fl; i += 1 }
        }
        nextRise -= dt
        if nextRise <= 0 {
            nextRise = troutOut ? rng.range(1.5, 5) : rng.range(6, 14)
            if ice < 0.2 {
                let a = rng.range(0, 6.28), d = rng.unit().squareRoot() * 0.8
                ring(at: geo.pondCenter + Vec2(cos(a) * geo.pondRX * d, sin(a) * geo.pondRY * d), size: (troutOut ? 7 : 4) * geo.unit, life: 2.2)
            }
        }
    }

    func draw(_ f: HCFrame, land: HCLand, time: Double, ice: Double, high: Double, snow: Double, gust: Double, cold: Bool) {
        let W = geo.width
        let speed = 3 + 6 * high
        let edge = Float(1 + 0.33 * high)
        let iceIn = Float(1 - ice * 0.74)
        let snowOnIce = snow > 0.45
        // (Tall: the cottonwood's crown stands over the water there, so a leaf showing in front of the water
        // stays in front of it: the water is not painted over it.)
        let tall = geo.tall
        @inline(__always) func leafy(_ i: Int) -> Bool { land.overAt[i] < 255 && land.layer[i] == land.overInk[i] }
        for c in land.creekCells {
            let i = Int(c.index)
            guard land.kind[i] == HLayer.creek else { continue }
            if tall, leafy(i) { continue }
            if ice > 0.08, c.across > iceIn {
                if c.across > 1.02 { continue }
                let s = Float(c.seed) / 255
                f.ink[i] = snowOnIce && c.across > iceIn + 0.16 ? (s > 0.35 ? HInk.snow : HInk.snowShade) : (s > 0.5 ? HInk.ice : HInk.iceShade)
                continue
            }
            guard c.across < edge else { continue }
            let ph = Double(c.along) * 150 - time * speed + Double(c.seed) * 0.045
            let s = sin(ph) + 0.55 * sin(ph * 2.3 + Double(c.across) * 4)
            if s > 1.22 - 0.5 * high - (ice > 0.3 ? -0.2 : 0) { f.ink[i] = c.across < 0.8 ? HInk.riffle : HInk.glint }
            else if s > 0.75 { f.ink[i] = HInk.pondSky }
            else if c.across >= 1 { f.ink[i] = HInk.water }
            else if ice > 0.3 { f.ink[i] = HInk.waterDeep }
        }
        // The pond.
        let iceOut = Float(1 - ice * 1.08)
        let top = geo.pondCenter.y - geo.pondRY * 0.85, span = geo.pondRY * 1.85
        // Every column maps the same span, from the far hills to just over the highest summit, so the
        // range's own silhouette shows upside down in the water.
        let reflectTop = max(0, Double(geo.peakTop.min() ?? 0) - Double(geo.height) * 0.05)
        for c in land.pondCells {
            let i = Int(c.index)
            guard land.kind[i] == HLayer.pond else { continue }
            if tall, leafy(i) { continue }
            let y = i / W, x = i - y * W
            if c.out > iceOut {
                let s = Float(c.seed) / 255
                // Snow on the ice in patches the wind has left; bare black-blue ice where it scoured.
                if snowOnIce, s < Float(snow) * 0.85 { f.ink[i] = s < Float(snow) * 0.62 ? HInk.snow : HInk.snowShade }
                else { f.ink[i] = s > 0.74 ? HInk.iceShade : HInk.ice }
                continue
            }
            let band = sin(Double(y) * 1.7 + time * 0.9 + Double(x) * 0.05) + 0.6 * sin(Double(x) * 0.21 - time * (0.6 + 2.5 * gust) + Double(y))
            if band > 1.1 { f.ink[i] = gust > 0.5 && c.seed > 200 ? HInk.glint : HInk.pondSky; continue }
            if c.out > 0.86 { f.ink[i] = HInk.water; continue }
            // The range upside down in still water: the far shore's hills at the far edge, then the
            // peaks, then the sky (its clouds, the sun, the stars) toward her; a shade darker, wavering.
            let t = clamp((Double(y) - top) / span, 0, 1)
            let wob = Int((sin(Double(y) * 0.9 + time * 1.3) * (0.7 + 2.2 * gust)).rounded())
            let sx = clamp(x + wob, 0, W - 1)
            let sy = Int(Double(geo.hillTop[sx]) - t * (Double(geo.hillTop[sx]) - reflectTop))
            let src = f.ink[sy * W + sx]
            f.ink[i] = src <= HInk.sky7 ? (src >= 2 ? src - 2 : 0) : (src == HInk.sun || src == HInk.sunHalo ? HInk.glint : HInk.shaded[Int(src)])
        }
        for r in rings {
            let t = r.age / r.life
            let rad = r.size * (0.25 + t)
            let n = max(8, Int(rad * 5))
            for k in 0..<n {
                let a = Double(k) / Double(n) * 2 * .pi
                let x = Int(r.p.x + cos(a) * rad * 1.9), y = Int(r.p.y + sin(a) * rad * 0.7)
                guard x >= 0, y >= 0, x < W, y < geo.height else { continue }
                let i = y * W + x
                let kd = land.kind[i]
                if (kd == HLayer.pond || kd == HLayer.creek), f.ink[i] != HInk.ice, f.ink[i] != HInk.snow, Double(hcBayer(x, y)) > t * 0.9 - 0.1, !(tall && leafy(i)) {
                    f.ink[i] = t < 0.4 ? HInk.glint : HInk.pondSky
                }
            }
        }
        for c in cracks {
            let fade = c.age / Self.crackLife
            for k in 0..<6 {
                let a = Double(k) / 6 * 2 * .pi + Double(Noise.hash(k, 0, c.seed)) * 0.9
                let len = (5 + 9 * Noise.hash(k, 1, c.seed)) * geo.unit * min(1, c.age * 8 + 0.3)
                let steps = Int(len * 1.5) + 1
                for s in 0...steps {
                    let d = Double(s) / Double(steps)
                    if d < fade * 1.1 - 0.1 { continue }   // it heals from the middle out
                    let x = Int(c.p.x + cos(a) * len * d * 1.7 + sin(d * 7 + a) * 1.2), y = Int(c.p.y + sin(a) * len * d * 0.62)
                    guard x >= 0, y >= 0, x < W, y < geo.height else { continue }
                    let i = y * W + x
                    if land.kind[i] == HLayer.pond || land.kind[i] == HLayer.creek, !(tall && leafy(i)) { f.ink[i] = fade > 0.6 ? HInk.iceShade : HInk.crack }
                }
            }
            if c.age < 0.5 { f.disc(c.p, 1.6 * geo.unit, HInk.waterDeep) }
        }
        if let b = beaver {
            let x = Int(b.x), y = Int(b.y)
            let back = -Int(beaverDir)
            // The wake: two lines opening behind it.
            for k in 2..<Int(14 * geo.unit) {
                let dy = Int(Double(k) * 0.32)
                for (wx, wy) in [(x + back * k, y - dy), (x + back * k, y + dy)] where wx >= 0 && wy >= 0 && wx < W && wy < geo.height {
                    if land.kind[wy * W + wx] == HLayer.pond, Double(hcBayer(wx, wy)) > Double(k) / (14 * geo.unit) - 0.15, !(tall && leafy(wy * W + wx)) { f.ink[wy * W + wx] = HInk.pondSky }
                }
            }
            f.plot(x, y, HInk.beaver); f.plot(x - back, y, HInk.beaver); f.plot(x, y - 1, HInk.beaver); f.plot(x + Int(beaverDir), y, HInk.elkDark)
        }
        for fl in floaters {
            let x = Int(fl.p.x), y = Int(fl.p.y)
            f.plot(x, y, fl.ink)
            if Int(fl.age * 3) & 1 == 0 { f.plot(x + 1, y, fl.ink) } else { f.plot(x, y - 1, fl.ink) }
        }
    }

    /// Whether the water at a point is under ice now.
    func frozen(_ p: Vec2, ice: Double) -> Bool {
        if geo.inPond(p.x, p.y) {
            let dx = (p.x - geo.pondCenter.x) / geo.pondRX, dy = (p.y - geo.pondCenter.y) / geo.pondRY
            return (dx * dx + dy * dy).squareRoot() > 1 - ice * 1.08
        }
        return ice > 0.45
    }
}
