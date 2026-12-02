import Foundation

// The sky over the range: stars and a bright Milky Way on clear nights, the sun and a moon with its
// phase, cumulus that drift and — on a summer afternoon — pile into a thunderhead with an anvil, its
// lightning forking down to a far ridge, the rainbow after, and spindrift blowing off the summits.

final class HCSky {
    let geo: HCGeometry
    var rng: SplitMix64
    struct Star { var x: Int32; var y: Int32; var mag: Float; var phase: Float }
    var stars: [Star] = []
    struct Dust { var index: Int32; var need: Float; var bright: Bool }
    var milky: [Dust] = []
    /// A cloud: its sprite's left edge and the row its flat base sits on; 0 far (low among the summits,
    /// small, slow) … 1 near (high overhead, big, quick). A thunderhead grows `storm` 0.02 → 1.
    struct Cloud {
        var x: Double; var base: Double; var depth: Double
        var width: Int; var height: Int; var slot: Int
        var storm: Double; var stormDrawn: Int
    }
    var clouds: [Cloud] = []
    static let maxClouds = 10
    /// Cloud sprites: one reusable ink buffer per slot, painted when a cloud is born (and as a
    /// thunderhead grows), blitted each frame.
    let spriteW: Int
    let spriteH: Int
    let sprites: UnsafeMutablePointer<UInt8>
    let lightBuf: UnsafeMutablePointer<Float>
    static let slots = maxClouds + 1
    var bolt: [(Vec2, Vec2, Bool)] = []
    var boltLeft = 0.0
    var strikeAt = Vec2.zero
    var bow = 0.0
    var bowCenter = Vec2.zero

    init(geo: HCGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        let W = geo.width, H = geo.height
        // (Tall: a cloud keeps its design size; the sprite is most of the frame's width, so the anvil still
        // spreads across it, and as tall again as the sky is deeper, so the thunderhead towers into it.)
        spriteW = geo.tall ? max(16, Int(Double(W) * 0.9)) : max(16, Int(Double(W) * 0.56))
        spriteH = geo.tall ? max(10, Int(geo.rows * 0.5 + geo.drop * 0.9)) : max(10, Int(Double(H) * 0.5))
        sprites = .allocate(capacity: spriteW * spriteH * Self.slots)
        sprites.initialize(repeating: 0, count: spriteW * spriteH * Self.slots)
        lightBuf = .allocate(capacity: spriteW * spriteH)
        lightBuf.initialize(repeating: 0, count: spriteW * spriteH)
        let skyH = geo.tall ? Int(geo.far(0.5)) : Int(Double(H) * 0.5)
        for _ in 0..<(W * skyH / 150) {
            stars.append(Star(x: Int32(rng.int(0, W - 1)), y: Int32(rng.int(0, skyH)), mag: Float(pow(rng.unit(), 0.6)), phase: Float(rng.range(0, 6.28))))
        }
        // The Milky Way: a band rising from the left ridge to the upper right. (Tall: across the deeper sky,
        // from the ridge at the left to the top of the frame at the right.)
        let u = geo.unit
        let noise = TileNoise(size: 64, period: 6, seed: seed &+ 5)
        for y in 0..<skyH {
            for x in 0..<W where y < geo.peakTop[x] {
                let line = geo.tall ? geo.far(0.36) * (1 - Double(x) / Double(W)) : Double(H) * 0.36 - Double(x) * 0.36 * Double(H) / Double(W)
                let d = (Double(y) - line) / (20 * u)
                let core = exp(-d * d) * Double(0.35 + 1.1 * noise.sample(Double(x) * 0.09 / u, Double(y) * 0.09 / u))
                let lane = Double(noise.sample(Double(x) * 0.05 / u + 20, Double(y) * 0.16 / u)) > 0.62 && abs(d) < 0.5
                let h = Double(hcHash(x, y, seed &+ 6))
                if !lane, core > 0.2, h < core * 0.62 {
                    milky.append(Dust(index: Int32(y * W + x), need: Float(0.25 + 0.75 * h / (core * 0.62)), bright: hcHash(x, y, seed &+ 7) < 0.1))
                }
            }
        }
        clouds.reserveCapacity(Self.slots)
        lobes.reserveCapacity(256)
        bolt.reserveCapacity(64)
    }

    deinit { sprites.deallocate(); lightBuf.deallocate() }

    /// The stars and the Milky Way, wheeling slowly west through the night (`turn` pixels of it).
    func drawStars(_ f: HCFrame, amount: Double, milkyAmount: Double, time: Double, turn: Double) {
        guard amount > 0.05 else { return }
        let W = geo.width
        let shift = Int(turn.rounded())
        for s in stars where Double(s.mag) < amount * 1.05 {
            let tw = sin(time * (1.3 + Double(s.mag) * 2) + Double(s.phase))
            if tw < -0.82 { continue }
            var x = (Int(s.x) + shift) % W
            if x < 0 { x += W }
            let y = Int(s.y)
            f.plotSky(x, y, s.mag < 0.3 || tw > 0.9 ? HInk.starBright : HInk.star)
            if s.mag < 0.06, tw > 0.2 {
                f.plotSky(x + 1, y, HInk.star); f.plotSky(x - 1, y, HInk.star)
                f.plotSky(x, y + 1, HInk.star); f.plotSky(x, y - 1, HInk.star)
            }
        }
        guard milkyAmount > 0.2 else { return }
        let a = Float(milkyAmount)
        let flick = Int(time * 2.5)
        for (k, d) in milky.enumerated() where d.need < a {
            let i0 = Int(d.index)
            let y = i0 / W, x = i0 - y * W + shift
            guard x >= 0, x < W else { continue }
            let i = y * W + x
            guard f.ink[i] <= HInk.sky7 else { continue }
            f.ink[i] = d.bright ? ((k &+ flick) % 7 == 0 ? HInk.starBright : HInk.star) : HInk.milky
        }
    }

    func drawSun(_ f: HCFrame, at p: Vec2, low: Double) {
        let u = geo.unit
        let r = (6.5 + 2 * low) * u
        let ri = Int(r + 3 * u)
        for dy in -ri...ri {
            for dx in -ri...ri {
                let d = Double(dx * dx + dy * dy).squareRoot()
                let x = Int(p.x) + dx, y = Int(p.y) + dy
                if d <= r { f.plotSky(x, y, HInk.sun) }
                else if d <= r + 3 * u, Double(hcBayer(x, y)) < 1 - (d - r) / (3 * u) { f.plotSky(x, y, HInk.sunHalo) }
            }
        }
    }

    func drawMoon(_ f: HCFrame, at p: Vec2, age: Double, harvest: Double = 0) {
        let r = 5.5 * geo.unit * (1 + 0.45 * harvest)
        let ri = Int(r)
        let lightInk = harvest > 0.35 ? HInk.moonHarvest : HInk.moon
        let seaInk = harvest > 0.35 ? HInk.moonHarvestShade : HInk.moonShade
        let k = cos(2 * .pi * age)
        for dy in -ri...ri {
            let half = (r * r - Double(dy * dy)).squareRoot()
            for dx in -ri...ri where Double(dx * dx + dy * dy) <= r * r {
                let lit = age < 0.5 ? Double(dx) > k * half : Double(dx) < -k * half
                if lit {
                    let mare = hcHash((dx + 40) / 2, (dy + 40) / 2, 77) > 0.8
                    f.plotSky(Int(p.x) + dx, Int(p.y) + dy, mare ? seaInk : lightInk)
                }
            }
        }
    }

    // MARK: Clouds

    /// The row a cloud's base sits on: far ones low among the summits, near ones high overhead.
    /// (Tall: far ones as low among the summits, near ones up in the deeper sky.)
    func baseRow(_ depth: Double) -> Double {
        if geo.tall { return geo.far(0.31) - (geo.rows * 0.22 + geo.drop * 0.8) * depth }
        return Double(geo.height) * (0.31 - 0.22 * depth)
    }

    func freeSlot() -> Int? {
        (0..<Self.slots).first { s in !clouds.contains { $0.slot == s } }
    }

    /// A new cloud at `x` (its centre); a thunderhead takes the widest sprite and builds over the range.
    func spawn(x: Double, depth: Double, storm: Bool = false) {
        guard clouds.count < Self.maxClouds || storm, let slot = freeSlot() else { return }
        let u = geo.unit
        var w = Int((40 + 150 * depth) * u * rng.range(0.7, 1.25))
        var h = Int(Double(w) * (depth < 0.22 ? 0.14 : rng.range(0.3, 0.42)))
        if storm { w = Int(Double(spriteW) * 0.94); h = spriteH - 1 }
        w = max(8, min(w, spriteW)); h = max(4, min(h, spriteH))
        let base = storm ? geo.far(0.47) : baseRow(depth) + rng.range(-0.02, 0.02) * geo.rows
        let c = Cloud(x: x - Double(w) / 2, base: base, depth: storm ? 0.5 : depth, width: w, height: h, slot: slot,
                      storm: storm ? 0.02 : 0, stormDrawn: -1)
        // Kept far to near, the order they are drawn in.
        let at = clouds.firstIndex { $0.depth > c.depth } ?? clouds.count
        clouds.insert(c, at: at)
        paintSprite(at)
    }

    func update(dt: Double, wind: Double, target: Int) {
        let W = Double(geo.width), u = geo.unit
        for i in clouds.indices {
            // A thunderhead hangs over the range while it builds and breaks, drifting slowly.
            let speed = clouds[i].storm > 0.02 ? 0.14 : 0.25 + 0.6 * clouds[i].depth
            clouds[i].x += wind * speed * u * dt
        }
        clouds.removeAll { $0.x > W + 30 || $0.x < -Double($0.width) - 30 }
        let plain = clouds.reduce(0) { $0 + ($1.storm > 0 ? 0 : 1) }
        if plain < target, rng.chance(dt * 0.35) {
            let d = pow(rng.unit(), 0.8)
            let half = (40 + 150 * d) * u * 0.6
            spawn(x: wind >= 0 ? -half - rng.range(0, 30) : W + half + rng.range(0, 30), depth: d)
        } else if plain > target + 2, rng.chance(dt * 0.1), let i = clouds.firstIndex(where: { $0.storm == 0 && $0.depth < 0.3 }) {
            clouds.remove(at: i)
        }
    }

    /// Grow the thunderhead's sprite by a step when its storm has grown (14 steps over the build).
    func growStorm(_ i: Int, to g: Double) {
        clouds[i].storm = max(0.02, g)
        let key = Int(g * 14)
        guard key != clouds[i].stormDrawn else { return }
        clouds[i].stormDrawn = key
        paintSprite(i)
    }

    private var lobes: [(Double, Double, Double)] = []

    /// Paint cloud `i` into its slot: domes clustered over a flat base, shoulders toward the ends, lit
    /// from above and the sun's side; a streak far off; a thunderhead's cauliflower tower and its anvil
    /// sheared downwind. Each lobe is stamped over its own box, so a big tower stays cheap to repaint.
    func paintSprite(_ i: Int) {
        let c = clouds[i]
        let buf = sprites + c.slot * spriteW * spriteH
        buf.update(repeating: 0, count: spriteW * spriteH)
        var r = SplitMix64(seed: UInt64(c.slot) &* 7919 &+ UInt64(bitPattern: Int64(c.width * 31 + c.height)) &+ UInt64(c.base))
        let w = c.width, h = c.height
        let storm = c.storm > 0
        let lit = storm ? HInk.cloudMid : HInk.cloudLit
        let mid = storm ? HInk.cloudShade : HInk.cloudMid
        let shade = storm ? HInk.cloudDark : HInk.cloudShade
        if c.depth < 0.22 && !storm {
            // A streak: a few long dithered runs.
            for y in 0..<h {
                let f = (Double(y) + 0.5) / Double(h)
                let len = Int(Double(w) * (0.45 + 0.55 * sin(.pi * pow(f, 0.8))) * r.range(0.7, 1))
                let x0 = r.int(0, max(0, w - len))
                for x in x0..<min(w, x0 + len) {
                    let edge = min(x - x0, x0 + len - 1 - x)
                    if edge < 2 && hcBayer(x, y) < 0.5 { continue }
                    buf[y * spriteW + x] = y == h - 1 ? mid : lit
                }
            }
            return
        }
        lobes.removeAll(keepingCapacity: true)
        let base = Double(h) - 1.5
        let grow = storm ? max(0.25, c.storm) : 1
        let hh = Double(storm ? h / 4 : h)
        let centre = Double(w) * r.range(0.4, 0.6)
        for _ in 0..<r.int(2, 3) {
            let rr = hh * r.range(0.36, 0.5)
            lobes.append((centre + r.range(-0.18, 0.18) * Double(w), base - rr * r.range(0.45, 0.65), rr))
        }
        let shoulders = max(2, Int(Double(w) / max(8, hh * 0.9)))
        for k in 0..<shoulders {
            let f = (Double(k) + 0.5) / Double(shoulders)
            let rr = hh * r.range(0.16, 0.3) * (0.7 + 0.5 * sin(.pi * f))
            lobes.append((Double(w) * (0.06 + 0.88 * f) + r.range(-3, 3), base - rr * r.range(0.3, 0.55), rr))
        }
        for _ in 0..<r.int(1, 2) {
            let host = lobes[r.int(0, 1)]
            let rr = host.2 * r.range(0.4, 0.6)
            lobes.append((host.0 + r.range(-0.5, 0.5) * host.2, host.1 - host.2 * 0.62, rr))
        }
        if storm {
            // The tower: billows that narrow as they climb, each set off a little from the last, packed
            // close so they read as one cauliflower column, not a stack of balls.
            let towerH = Double(h) * 0.8 * grow
            let cxT = Double(w) * 0.5
            var y = base - hh * 0.5
            var drift = 0.0
            while y > base - towerH {
                let f = (base - y) / max(1, towerH)
                let width = Double(h) * (0.3 - 0.11 * f)
                drift += r.range(-0.22, 0.22) * width
                for _ in 0..<3 {
                    let rr = width * r.range(0.55, 0.85)
                    lobes.append((cxT + drift + r.range(-0.6, 0.6) * width, y + r.range(-0.3, 0.3) * rr, rr))
                }
                y -= width * 0.42
            }
            if grow > 0.6 {
                // The anvil: a flat, wide shelf sheared downwind (east, to the right).
                let anvilY = base - towerH + Double(h) * 0.05
                let spread = Double(w) * 0.42 * (grow - 0.6) / 0.4
                var ax = cxT + drift - spread * 0.55
                while ax < cxT + drift + spread * 1.15 {
                    let rr = Double(h) * r.range(0.05, 0.08)
                    lobes.append((ax, anvilY + r.range(-1.5, 1.5), rr))
                    ax += rr * 0.9
                }
            }
        }
        // Each pixel keeps the best light of the lobes over it.
        let n = spriteW * h
        lightBuf.update(repeating: -.infinity, count: n)
        for (cx, cy, rr) in lobes where rr > 0.5 {
            let ya = max(0, Int(cy - rr)), yb = min(h - 1, Int(cy + rr)), xa = max(0, Int(cx - rr)), xb = min(w - 1, Int(cx + rr))
            guard ya <= yb, xa <= xb else { continue }
            for y in ya...yb {
                let py = Double(y) + 0.5
                guard py <= base + 0.5 else { continue }
                let dy = (py - cy) / rr
                for x in xa...xb {
                    let dx = (Double(x) + 0.5 - cx) / rr
                    guard dx * dx + dy * dy <= 1 else { continue }
                    let v = Float(-0.45 * dx - 0.85 * dy)
                    if v > lightBuf[y * spriteW + x] { lightBuf[y * spriteW + x] = v }
                }
            }
        }
        for y in 0..<h {
            let py = Double(y) + 0.5
            for x in 0..<w {
                let v = lightBuf[y * spriteW + x]
                guard v > -.infinity else { continue }
                let best = v + (hcBayer(x, y) - 0.5) * 0.35
                let ink: UInt8 = base - py < 1.6 ? shade : (best > 0.28 ? lit : (best > -0.3 ? mid : shade))
                buf[y * spriteW + x] = ink
            }
        }
    }

    /// The clouds, far to near, over the open sky (a far cloud slips behind the summits).
    func draw(_ f: HCFrame, kind: UnsafeMutablePointer<UInt8>) {
        let W = geo.width, H = geo.height
        for c in clouds {
            let buf = sprites + c.slot * spriteW * spriteH
            let ox = Int(c.x.rounded()), oy = Int(c.base.rounded()) - c.height
            for y in 0..<c.height {
                let ty = oy + y
                guard ty >= 0, ty < H else { continue }
                let row = buf + y * spriteW
                let frow = ty * W
                for x in 0..<c.width where row[x] != 0 {
                    let tx = ox + x
                    guard tx >= 0, tx < W, kind[frow + tx] == HLayer.sky else { continue }
                    f.ink[frow + tx] = row[x]
                }
            }
        }
    }

    /// The clouds' shadows sliding over the land while the sun is up (`sunlight` 0…1): a far cloud's
    /// over the peaks, a near one's over the meadow. A dither, never a stain.
    func drawShadows(_ f: HCFrame, kind: UnsafeMutablePointer<UInt8>, sunlight: Double, sunX: Double) {
        guard sunlight > 0.05 else { return }
        let W = geo.width, H = Double(geo.height)
        for c in clouds {
            let cx = c.x + Double(c.width) * 0.5 + (Double(W) * 0.5 - sunX) * 0.08
            // (Tall: from the peaks down the longer meadow.)
            let yg = geo.tall ? geo.far(0.14) + (H * 0.96 - geo.far(0.14)) * pow(c.depth, 1.15) : H * 0.14 + H * 0.82 * pow(c.depth, 1.15)
            // On the steep far faces a shadow stands tall; on the near meadow it lies long and flat.
            // (Tall: at most 0.35 of the frame's width each way, or the thunderhead's lies across the whole
            // width like a band.)
            var rx = Double(c.width) * (c.storm > 0 ? 0.6 : 0.42) * (0.7 + 0.5 * c.depth)
            if geo.tall { rx = min(rx, Double(W) * 0.35) }
            let ry = max(2, rx * (c.depth < 0.5 ? 0.42 - 0.5 * c.depth : 0.07 + 0.2 * c.depth))
            let wobSeed = Double(c.slot) * 1.7
            let ya = max(0, Int(yg - ry)), yb = min(geo.height - 1, Int(yg + ry))
            guard ya <= yb else { continue }
            for y in ya...yb {
                let dy = (Double(y) + 0.5 - yg) / ry
                let span = rx * max(0, 1 - dy * dy).squareRoot()
                let xa = max(0, Int(cx - span)), xb = min(W - 1, Int(cx + span))
                guard xa <= xb else { continue }
                let row = y * W
                let ox = Int(c.x.rounded())
                for x in xa...xb {
                    let b = hcBayer(x - ox, y)
                    if Double(b) > sunlight * 0.62 { continue }
                    let dx = (Double(x) + 0.5 - cx) / rx
                    // A broken, cloud-like edge, not a lens.
                    let edge = 1 - 0.3 * Double(b) - 0.22 * sin(dx * 5.3 + wobSeed) * cos(dy * 4.1 - wobSeed)
                    if dx * dx + dy * dy > edge { continue }
                    if kind[row + x] != HLayer.sky { f.ink[row + x] = HInk.shaded[Int(f.ink[row + x])] }
                }
            }
        }
    }

    // MARK: Lightning, the bow, spindrift

    func strike(from a: Vec2, to b: Vec2) {
        bolt.removeAll(keepingCapacity: true)
        var p = a
        let n = 12
        for k in 1...n {
            let t = Double(k) / Double(n)
            var q = Vec2.lerp(a, b, t)
            if k < n { q.x += rng.range(-9, 9) * geo.unit; q.y += rng.range(-3, 3) * geo.unit }
            bolt.append((p, q, true))
            if k > 2, k < n - 1, rng.chance(0.4) {
                var fp = q
                for _ in 0..<rng.int(2, 4) {
                    let fq = fp + Vec2(rng.range(-14, 14) * geo.unit, rng.range(5, 13) * geo.unit)
                    bolt.append((fp, fq, false)); fp = fq
                }
            }
            p = q
        }
        strikeAt = b
        boltLeft = 0.28
    }

    func drawBolt(_ f: HCFrame) {
        guard boltLeft > 0 else { return }
        for (a, b, main) in bolt {
            if !main, boltLeft < 0.12 { continue }
            f.line(a, b, HInk.flash)
            if main { f.line(a + Vec2(1, 0), b + Vec2(1, 0), HInk.flash) }
        }
        // Where it struck, a bloom of light on the ridge.
        f.disc(strikeAt, (2 + boltLeft * 14) * geo.unit, HInk.flash)
    }

    func drawBow(_ f: HCFrame, kind: UnsafeMutablePointer<UInt8>) {
        guard bow > 0.03 else { return }
        let u = geo.unit, W = geo.width, H = geo.height
        // (Tall: the design's own bow at the one scale, so it spans the range and the sky over it.)
        let R = geo.tall ? 0.4 * 576 * u : Double(W) * 0.40
        let band = max(1.2, 1.7 * u)
        let steps = Int(R * 3.6)
        for s in 0...steps {
            let a = Double.pi * Double(s) / Double(steps)
            let ca = cos(a), sa = sin(a)
            for k in 0..<6 {
                var r = R - Double(k) * band
                while r > R - Double(k + 1) * band {
                    let x = Int(bowCenter.x + ca * r), y = Int(bowCenter.y - sa * r)
                    r -= 0.7
                    guard x >= 0, y >= 0, x < W, y < H else { continue }
                    let i = y * W + x
                    guard kind[i] <= HLayer.hill, f.ink[i] < HInk.cloudLit || f.ink[i] > HInk.cloudDark else { continue }
                    if Double(hcBayer(x, y)) < bow * (kind[i] == HLayer.sky ? 0.9 : 0.6) { f.ink[i] = HInk.bow0 + UInt8(k) }
                }
            }
        }
    }

    /// Snow blown off the summits in long plumes, downwind.
    func drawSpindrift(_ f: HCFrame, amount: Double, wind: Double, time: Double) {
        guard amount > 0.05 else { return }
        let u = geo.unit
        let dir: Double = wind >= 0 ? 1 : -1
        for (k, p) in geo.peaks.enumerated() {
            let top = Vec2(p.x, Double(geo.peakTop[clamp(Int(p.x), 0, geo.width - 1)]))
            let len = (26 + 34 * amount) * u * (0.6 + 0.4 * Noise.smooth(time * 0.4 + Double(k) * 3, seed: 91))
            let n = Int(len * 2.2)
            for s in 0..<n {
                let t = Double(s) / Double(n)
                let spread = (1 + 5 * t) * u
                let wob = sin(t * 9 - time * 2.6 + Double(k)) * spread * 0.5
                let x = Int(top.x + dir * t * len), y = Int(top.y - 1 - t * len * 0.16 + wob)
                let h = Noise.hash(s, Int(time * 7) &+ k, 92)
                if h < amount * (1 - t) * 1.1 {
                    f.plotSky(x, y, HInk.cloudLit)
                    if h < 0.3 { f.plotSky(x, y + Int(h * spread * 3) - 1, HInk.cloudMid) }
                }
            }
        }
    }
}
