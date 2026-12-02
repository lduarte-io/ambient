import Foundation

// Everything above the land: the sun on its arc (higher in summer, low in winter), the moon changing
// phase from night to night, stars that come out by dither as the night deepens, clouds — streaks far
// off, cumulus nearer, now and then a thunderhead that towers — each with its shadow sliding over the
// hills beneath it (faster over the near meadow than the far hills), the rainbow after a shower, and the
// lightning.

struct ValleyCloud {
    var x: Double
    /// 0 far (near the horizon, small, slow) … 1 near (high, big, quick).
    var depth: Double
    var width: Int
    var height: Int
    var slot: Int
    /// A thunderhead: 0 an ordinary cloud; it grows 0 → 1 while the storm builds.
    var storm: Double
    var stormDrawn: Int
    var alive: Bool
    /// A shower's cloud: dark-bellied and wide, the rain hanging under it.
    var rainy = false
}

final class ValleySky {
    struct Star { var x: Double; var y: Int; var threshold: Float; var phase: Double; var rate: Double; var big: Bool }

    let geo: ValleyGeometry
    var rng: SplitMix64
    var stars: [Star] = []
    var clouds: [ValleyCloud] = []
    /// Cloud sprites: one reusable ink buffer per slot.
    let spriteW: Int
    let spriteH: Int
    let sprites: UnsafeMutablePointer<UInt8>
    static let slots = 11

    var moonAge = 0.3
    let sunRadius: Double
    let moonRadius: Double

    // The rainbow.
    var bow = 0.0
    var bowCenter = Vec2.zero
    // Lightning.
    var bolt: [Vec2] = []
    var boltBranch: [Vec2] = []
    var boltLeft = 0.0

    init(geo: ValleyGeometry, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        let u = geo.unit
        sunRadius = max(3, 9 * u)
        moonRadius = max(2.5, 6.5 * u)
        spriteW = max(16, Int(Double(geo.width) * 0.52))
        spriteH = max(8, Int(Double(geo.height) * 0.36))
        sprites = .allocate(capacity: spriteW * spriteH * Self.slots)
        sprites.initialize(repeating: 0, count: spriteW * spriteH * Self.slots)
        let w = Double(geo.width), eye = Double(geo.eye)
        for _ in 0..<max(12, Int(w * eye / 420)) {
            stars.append(Star(x: rng.range(0, w), y: Int(eye * 0.86 * pow(rng.unit(), 1.15)),
                              threshold: Float(rng.unit()), phase: rng.range(0, 2 * .pi),
                              rate: rng.range(1.2, 4), big: rng.chance(0.07)))
        }
        clouds.reserveCapacity(Self.slots)
        bolt.reserveCapacity(64)
        boltBranch.reserveCapacity(32)
    }

    deinit { sprites.deallocate() }

    // MARK: Clouds

    /// The row a cloud's base sits on, by depth.
    func baseY(_ depth: Double) -> Double { Double(geo.eye) - Double(geo.height) * (0.115 + 0.26 * depth) }

    func freeSlot() -> Int? {
        (0..<Self.slots).first { s in !clouds.contains { $0.alive && $0.slot == s } }
    }

    /// A new cloud entering from the windward edge (or anywhere, at the start).
    @discardableResult
    func spawn(depth: Double, x: Double?, wind: Double, storm: Bool = false, rainy: Bool = false, width: Int? = nil) -> Bool {
        guard let slot = freeSlot() else { return false }
        let u = geo.unit
        var w = Int((36 + 150 * depth) * u * rng.range(0.7, 1.25))
        var h = Int(Double(w) * (depth < 0.28 ? 0.14 : rng.range(0.3, 0.42)))
        if storm { w = Int(Double(spriteW) * 0.92); h = spriteH - 1 }
        if let width { w = width; h = Int(Double(w) * 0.3) }
        w = min(w, spriteW); h = max(4, min(h, spriteH))
        let startX = x ?? (wind >= 0 ? -Double(w) - rng.range(0, 30) : Double(geo.width) + rng.range(0, 30))
        let c = ValleyCloud(x: startX, depth: storm ? 0.62 : depth, width: w, height: h, slot: slot,
                            storm: storm ? 0.02 : 0, stormDrawn: -1, alive: true, rainy: rainy)
        // Kept far-to-near, the order they are drawn in.
        let at = clouds.firstIndex { $0.depth > c.depth } ?? clouds.count
        clouds.insert(c, at: at)
        paintSprite(at)
        return true
    }

    /// Paint cloud `i` into its slot's sprite: lobes over a flat base, lit from above-left; a streak far
    /// off; a thunderhead's tower and anvil as it grows.
    func paintSprite(_ i: Int) {
        let c = clouds[i]
        let buf = sprites + c.slot * spriteW * spriteH
        buf.update(repeating: 0, count: spriteW * spriteH)
        var r = SplitMix64(seed: UInt64(c.slot) &* 7919 &+ UInt64(bitPattern: Int64(c.width * 31 + c.height)))
        let w = c.width, h = c.height
        let storm = c.storm > 0 || c.rainy
        let lit = storm ? VInk.cloudMid : VInk.cloudLit
        let mid = storm ? VInk.cloudShade : VInk.cloudMid
        let shade = storm ? VInk.cloudDark : VInk.cloudShade
        if c.depth < 0.28 && !storm {
            // A streak: a few long dithered runs.
            let rows = max(1, h)
            for y in 0..<rows {
                let f = (Double(y) + 0.5) / Double(rows)
                let len = Int(Double(w) * (0.45 + 0.55 * sin(.pi * pow(f, 0.8))) * r.range(0.7, 1))
                let x0 = r.int(0, max(0, w - len))
                for x in x0..<min(w, x0 + len) {
                    let edge = min(x - x0, x0 + len - 1 - x)
                    if edge < 2 && valleyBayer(x, y) < 0.5 { continue }
                    buf[y * spriteW + x] = y == rows - 1 ? mid : lit
                }
            }
            return
        }
        // A cumulus: two or three big domes clustered off-centre, smaller shoulders toward the ends,
        // a puff or two riding on top, all on one flat base. A thunderhead stacks a tower on that and
        // spreads an anvil over the top.
        let base = Double(h) - 1.5
        var lobes: [(Double, Double, Double)] = []
        let grow = storm ? max(0.25, c.storm) : 1
        let hh = Double(storm ? h / 3 : h)
        let centre = Double(w) * r.range(0.4, 0.6)
        for _ in 0..<r.int(2, 3) {
            let rr = hh * r.range(0.36, 0.5)
            lobes.append((centre + r.range(-0.18, 0.18) * Double(w), base - rr * r.range(0.45, 0.65), rr))
        }
        if c.rainy {
            // A shower cloud: one long dark-bellied mass of big overlapping domes.
            let n = max(3, Int(Double(w) / (hh * 0.55)))
            for k in 0..<n {
                let f = (Double(k) + 0.5) / Double(n)
                let rr = hh * r.range(0.42, 0.62) * (0.75 + 0.35 * sin(.pi * f))
                lobes.append((Double(w) * (0.08 + 0.84 * f) + r.range(-2, 2), base - rr * r.range(0.25, 0.45), rr))
            }
        }
        let shoulders = c.rainy ? 0 : max(2, Int(Double(w) / max(8, hh * 0.9)))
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
            let towerH = Double(h) * 0.82 * grow
            let cxT = Double(w) * 0.5
            var y = base - hh * 0.5
            var drift = 0.0
            while y > base - towerH {
                let f = (base - y) / max(1, towerH)
                let width = Double(h) * (0.2 - 0.07 * f)
                drift += r.range(-0.25, 0.25) * width
                for _ in 0..<3 {
                    let rr = width * r.range(0.55, 0.85)
                    lobes.append((cxT + drift + r.range(-0.6, 0.6) * width, y + r.range(-0.3, 0.3) * rr, rr))
                }
                y -= width * 0.45
            }
            if grow > 0.6 {
                // The anvil: a flat, wide shelf sheared downwind.
                let anvilY = base - towerH + Double(h) * 0.05
                let spread = Double(w) * 0.42 * (grow - 0.6) / 0.4
                var ax = cxT + drift - spread * 0.6
                while ax < cxT + drift + spread * 1.2 {
                    let rr = Double(h) * r.range(0.05, 0.08)
                    lobes.append((ax, anvilY + r.range(-1.5, 1.5), rr))
                    ax += rr * 0.9
                }
            }
        }
        for y in 0..<h {
            let py = Double(y) + 0.5
            guard py <= base + 0.5 else { continue }
            for x in 0..<w {
                let px = Double(x) + 0.5
                var inside = false, best = -Double.infinity
                for (cx, cy, rr) in lobes {
                    let dx = (px - cx) / rr, dy = (py - cy) / rr
                    guard dx * dx + dy * dy <= 1 else { continue }
                    inside = true
                    // How lit: up and to the left is toward the light.
                    best = max(best, -0.45 * dx - 0.85 * dy + Double(valleyBayer(x, y) - 0.5) * 0.35)
                }
                guard inside else { continue }
                let ink: UInt8
                if base - py < 1.6 { ink = shade }
                else if best > 0.28 { ink = lit }
                else if best > -0.3 { ink = mid }
                else { ink = shade }
                buf[y * spriteW + x] = ink
            }
        }
    }

    func updateClouds(dt: Double, wind: Double, target: Int) {
        let u = geo.unit
        for i in clouds.indices where clouds[i].alive {
            // A thunderhead hangs over the valley while it builds and breaks, drifting slowly.
            let speed = clouds[i].storm > 0 ? 0.12 : (0.25 + 0.95 * clouds[i].depth)
            clouds[i].x += wind * speed * u * dt
            let c = clouds[i]
            if c.x > Double(geo.width) + 40 || c.x < -Double(c.width) - 40 { clouds[i].alive = false }
        }
        clouds.removeAll { !$0.alive }
        if clouds.count < target, rng.chance(dt * 0.5) {
            spawn(depth: pow(rng.unit(), 0.8), x: nil, wind: wind)
        }
    }

    // MARK: Drawing

    func drawStars(_ f: ValleyFrame, night: Double, time: Double) {
        guard night > 0.02 else { return }
        let w = Double(geo.width)
        for s in stars where s.threshold < Float(night) {
            var x = (s.x + time * 0.6 * geo.unit).truncatingRemainder(dividingBy: w)
            if x < 0 { x += w }
            let tw = sin(time * s.rate + s.phase)
            let ix = Int(x)
            if s.big {
                f.plotSky(ix, s.y, tw > -0.3 ? VInk.starBright : VInk.star)
                if tw > 0.55 {
                    f.plotSky(ix - 1, s.y, VInk.star); f.plotSky(ix + 1, s.y, VInk.star)
                    f.plotSky(ix, s.y - 1, VInk.star); f.plotSky(ix, s.y + 1, VInk.star)
                }
            } else if tw > -0.75 {
                f.plotSky(ix, s.y, tw > 0.6 && s.threshold < 0.35 ? VInk.starBright : VInk.star)
            }
        }
    }

    func drawSun(_ f: ValleyFrame, at p: Vec2, low: Double) {
        let r = sunRadius * (1 + 0.25 * low)
        let ya = ifloor(p.y - r - 3), yb = ifloor(p.y + r + 3)
        let xa = ifloor(p.x - r - 3), xb = ifloor(p.x + r + 3)
        guard yb >= 0, ya < geo.height, xb >= 0, xa < geo.width else { return }
        for y in max(0, ya)...min(geo.height - 1, yb) {
            for x in max(0, xa)...min(geo.width - 1, xb) {
                let dx = Double(x) + 0.5 - p.x, dy = Double(y) + 0.5 - p.y
                let d = (dx * dx + dy * dy).squareRoot()
                if d <= r - 1.2 { f.plotSky(x, y, VInk.sun) }
                else if d <= r { f.plotSky(x, y, VInk.sunHalo) }
                else if d <= r + 2.6, valleyBayer(x, y) < Float(0.5 - (d - r) / 6) { f.plotSky(x, y, VInk.sunHalo) }
            }
        }
    }

    func drawMoon(_ f: ValleyFrame, at p: Vec2) {
        let r = moonRadius
        let phi = 2 * Double.pi * moonAge
        let waxing = moonAge < 0.5
        let ya = max(0, ifloor(p.y - r)), yb = min(geo.height - 1, ifloor(p.y + r))
        let xa = max(0, ifloor(p.x - r)), xb = min(geo.width - 1, ifloor(p.x + r))
        guard ya <= yb, xa <= xb else { return }
        for y in ya...yb {
            for x in xa...xb {
                let dx = (Double(x) + 0.5 - p.x) / r, dy = (Double(y) + 0.5 - p.y) / r
                let q = dx * dx + dy * dy
                guard q <= 1 else { continue }
                let rim = (1 - dy * dy).squareRoot()
                let lit = waxing ? dx > cos(phi) * rim : dx < -cos(phi) * rim
                if lit {
                    // A mare or two.
                    // The seas: one broad one, faint, a little left of centre — never a pair of eyes.
                    let sea = (dx + 0.22) * (dx + 0.22) * 1.4 + (dy - 0.05) * (dy - 0.05) < 0.16
                    let mare = sea && valleyBayer(x, y) < 0.5
                    f.plotSky(x, y, mare ? VInk.moonShade : VInk.moon)
                } else if valleyBayer(x, y) < 0.2 {
                    f.plotSky(x, y, VInk.moonShade) // earthshine
                }
            }
        }
    }

    func drawClouds(_ f: ValleyFrame) {
        // Far first.
        for c in clouds {
            let buf = sprites + c.slot * spriteW * spriteH
            let ox = Int(c.x.rounded()), oy = Int(baseY(c.depth).rounded()) - c.height
            for y in 0..<c.height {
                let ty = oy + y
                guard ty >= 0, ty < geo.height else { continue }
                let row = buf + y * spriteW
                for x in 0..<c.width where row[x] != 0 {
                    f.plotSky(ox + x, ty, row[x])
                }
            }
        }
    }

    /// The clouds' shadows on the land, while the sun is up (`sunlight` 0…1, by dither density).
    func drawShadows(_ f: ValleyFrame, sunlight: Double, sunX: Double) {
        guard sunlight > 0.05 else { return }
        let H = Double(geo.height), eye = Double(geo.eye)
        let W = geo.width
        for c in clouds {
            let cx = c.x + Double(c.width) * 0.5 + (Double(W) * 0.5 - sunX) * 0.06
            let yg = eye - 0.035 * H + (H - eye) * pow(c.depth, 1.25) * 0.98
            let rx = Double(c.width) * (c.storm > 0 ? 0.6 : 0.42) * (0.7 + 0.5 * c.depth)
            let ry = max(1.5, rx * (0.05 + 0.2 * c.depth))
            let ya = max(0, Int(yg - ry)), yb = min(geo.height - 1, Int(yg + ry))
            guard ya <= yb else { continue }
            for y in ya...yb {
                let dy = (Double(y) + 0.5 - yg) / ry
                let span = rx * max(0, 1 - dy * dy).squareRoot()
                let xa = max(0, Int(cx - span)), xb = min(W - 1, Int(cx + span))
                guard xa <= xb else { continue }
                let row = f.ink + y * W
                for x in xa...xb {
                    let b = valleyBayer(x, y)
                    // A cloud's shadow is a dither, not a stain: the land shows through it.
                    if Double(b) > sunlight * 0.6 { continue }
                    // A soft edge, dithered.
                    let dx = (Double(x) + 0.5 - cx) / rx
                    if dx * dx + dy * dy > 1 - 0.3 * Double(b) { continue }
                    let i = Int(row[x])
                    if VInk.isLand[i] { row[x] = VInk.shaded[i] }
                }
            }
        }
    }

    func drawBow(_ f: ValleyFrame) {
        guard bow > 0.03 else { return }
        let R = Double(geo.height) * 0.6
        let band = max(1.2, 1.9 * geo.unit)
        let outer = R, inner = R - band * 6
        let c = bowCenter
        let ya = max(0, Int(c.y - outer)), yb = min(geo.eye, geo.height - 1)
        guard ya <= yb else { return }
        for y in ya...yb {
            let dy = Double(y) + 0.5 - c.y
            guard abs(dy) < outer else { continue }
            let xo = (outer * outer - dy * dy).squareRoot()
            let xi = abs(dy) < inner ? (inner * inner - dy * dy).squareRoot() : 0
            // The bow fades toward its feet and at its crown.
            let foot = clamp((c.y - Double(y)) / (0.5 * R), 0, 1)
            let strength = bow * (0.3 + 0.7 * foot) * (1 - 0.35 * pow(foot, 6))
            for s in 0..<2 {
                let side = s == 0 ? -1.0 : 1.0
                let a = Int(c.x + side * xi), b = Int(c.x + side * xo)
                let lo = max(0, min(a, b)), hi = min(geo.width - 1, max(a, b))
                guard lo <= hi else { continue }
                for x in lo...hi {
                    let dx = Double(x) + 0.5 - c.x
                    let d = (dx * dx + dy * dy).squareRoot()
                    let k = Int((outer - d) / band)
                    guard k >= 0, k < 6 else { continue }
                    if Double(valleyBayer(x, y)) < strength { f.plotSky(x, y, VInk.bow0 + UInt8(k)) }
                }
            }
        }
    }

    func strike(from top: Vec2, to groundY: Double) {
        bolt.removeAll(keepingCapacity: true)
        boltBranch.removeAll(keepingCapacity: true)
        var p = top
        bolt.append(p)
        let u = geo.unit
        while p.y < groundY, bolt.count < 60 {
            p = p + Vec2(rng.range(-5, 5) * u, rng.range(3, 8) * u)
            bolt.append(p)
        }
        if bolt.count > 4 {
            var q = bolt[bolt.count / 3]
            let dir = rng.chance(0.5) ? 1.0 : -1.0
            boltBranch.append(q)
            for _ in 0..<rng.int(3, 6) {
                q = q + Vec2(dir * rng.range(2, 6) * u, rng.range(2, 6) * u)
                boltBranch.append(q)
            }
        }
        boltLeft = 0.22
    }

    func drawBolt(_ f: ValleyFrame) {
        guard boltLeft > 0, bolt.count > 1 else { return }
        for k in 1..<bolt.count { f.line(bolt[k - 1], bolt[k], VInk.flash) }
        if boltBranch.count > 1 { for k in 1..<boltBranch.count { f.line(boltBranch[k - 1], boltBranch[k], VInk.flash) } }
    }
}
