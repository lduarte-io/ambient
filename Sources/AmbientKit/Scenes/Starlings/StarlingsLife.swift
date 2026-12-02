import Foundation

// The wetland's other life, in charge while the flock is away and keeping the night: ducks and a swan
// on the pool (asleep after dark), a heron fishing at the reeds' edge, a deer at the far side of the
// bed, a marsh harrier quartering the reeds, dragonflies, small parties of starlings crossing by day;
// bats at dusk, a barn owl and a fox along the bank at night. A click sends the ducks, the swan and the
// heron up off the water and the deer away, and drops a ring on the water where it lands. Every list
// here is a fixed size (`fowl` 7, `bugs` 10, `parties` 3, `rings` 12 — the oldest ring makes room).

struct StarlingSprite {
    let w: Int, h: Int
    let cells: [UInt8]

    /// Rows of letters: `.` clear, `a`… the sprite's inks 1….
    init(_ rows: [String]) {
        h = rows.count
        w = rows.map(\.utf8.count).max() ?? 0
        var c = [UInt8](repeating: 0, count: w * h)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.utf8.enumerated() where ch != 46 { c[y * w + x] = ch &- 96 }
        }
        cells = c
    }

    static let duck = StarlingSprite(["....aab", "cccca..", "dccccc."])
    static let asleep = StarlingSprite([".caac..", "dccccc."])
    static let swan = StarlingSprite([".......aa.", ".......a.b", ".......a..", "..cccc.a..", ".cccccccc.", "dcccccccc."])
    static let flyUp = StarlingSprite(["..aa...", ".aa....", "ccccccb"])
    static let flyDown = StarlingSprite(["ccccccb", ".aa....", "..aa..."])
    static let heron = StarlingSprite(["..aab.", "..a...", "..a...", ".ca...", ".ccc..", ".cccc.", ".ccdd.", "..cd..", "..e...", "..e...", "..e..."])
    static let strike = StarlingSprite(["......", "......", "......", ".caa..", ".ccca.", ".cccca", ".ccddb", "..cd..", "..e...", "..e...", "..e..."])
    static let deer = StarlingSprite([".......aa", "......aa.", ".bbbbbba.", "bbbbbbb..", ".bbbbbb..", ".c....c..", ".c....c.."])
    static let grazing = StarlingSprite([".........", ".........", ".bbbbbb..", "bbbbbbba.", ".bbbbbbaa", ".c....caa", ".c....c.."])
    static let fox = StarlingSprite([".........a.", "cb.aaaaaaaa", ".bbaaaaaa..", "...d...d...", "...d...d..."])
    static let fox2 = StarlingSprite([".........a.", "cb.aaaaaaaa", ".bbaaaaaa..", "..d.....d..", ".d.......d."])
    static let glide = StarlingSprite(["a.......a", ".aa...aa.", "..abbba..", "....b...."])
    static let glide2 = StarlingSprite([".........", "aaa...aaa", "...bbb...", "....b...."])
}

final class StarlingsLife {
    struct Fowl { var x = 0.0, y = 0.0, vx = 0.0, kind = 0, state = 0, t = 0.0, home = Vec2.zero, fy = 0.0 }
    struct Passer { var on = false, x = 0.0, y = 0.0, vx = 0.0, t = 0.0, wait = 0.0 }
    struct Bug { var x = 0.0, y = 0.0, tx = 0.0, ty = 0.0, t = 0.0, hue = 0 }
    struct Ring { var x = 0.0, y = 0.0, age = 99.0 }
    struct Party { var on = false, x = 0.0, y = 0.0, vx = 0.0, t = 0.0, wait = 0.0, count = 0 }

    let W: Int, H: Int
    let w: Double, h: Double, unit: Double
    let scale: Int
    var rng: SplitMix64
    var fowl = [Fowl](repeating: Fowl(), count: 7)
    /// The heron: 0 standing, 1 striking, 2 flying off, 3 away.
    var heron = Fowl()
    /// The deer: 0 grazing, 1 head up, 2 bounding off, 3 away.
    var deer = Fowl()
    var harrier = Passer(), owl = Passer(), fox = Passer()
    var parties = [Party](repeating: Party(), count: 3)
    var dragonflies = [Bug](repeating: Bug(), count: 5)
    var bats = [Bug](repeating: Bug(), count: 5)
    var rings = [Ring](repeating: Ring(), count: 12)
    var nextRing = 0
    var raining = 0.0
    var lut = [UInt32](repeating: 0, count: 8)
    let seed: UInt64

    init(size: PixelSize, unit: Double, land: StarlingsLand, seed: UInt64) {
        W = size.width
        H = size.height
        w = Double(W)
        h = Double(H)
        self.unit = unit
        scale = max(1, Int((unit * 1.4).rounded()))
        rng = SplitMix64(seed: seed)
        self.seed = seed
        let top = Double(land.waterY) + 7 * unit, bottom = Double(land.poolEnd) - 9 * unit
        for i in 0..<fowl.count {
            let home = Vec2(rng.range(0.06, 0.94) * w, rng.range(top, max(top + 1, bottom)))
            fowl[i] = Fowl(x: home.x, y: home.y, vx: (rng.chance(0.5) ? 1 : -1) * rng.range(1.5, 4) * unit,
                           kind: i == 0 ? 2 : (i % 2), state: 0, t: rng.range(0, 10), home: home, fy: 0)
        }
        let hx = Int(rng.range(0.3, 0.42) * w)
        heron.home = Vec2(Double(hx), Double(land.bedTop[clamp(hx, 0, W - 1)]) + 1)
        heron.x = heron.home.x; heron.y = heron.home.y; heron.t = rng.range(4, 10)
        let dx = Int(rng.range(0.7, 0.76) * w)
        deer.home = Vec2(Double(dx), Double(land.bedTop[clamp(dx, 0, W - 1)]) + 2)
        deer.x = deer.home.x; deer.y = deer.home.y; deer.state = 3; deer.t = 0
        harrier.wait = rng.range(5, 20); owl.wait = rng.range(10, 30); fox.wait = rng.range(20, 50)
        for i in 0..<parties.count { parties[i].wait = rng.range(2, 14) + Double(i) * 9 }
        for i in 0..<dragonflies.count {
            dragonflies[i] = Bug(x: rng.range(0, w), y: rng.range(0.78, 0.95) * h, tx: rng.range(0, w), ty: rng.range(0.78, 0.95) * h, t: 0, hue: i % 3)
        }
        for i in 0..<bats.count {
            bats[i] = Bug(x: rng.range(0, w), y: rng.range(0.3, 0.6) * h, tx: rng.range(0, w), ty: rng.range(0.3, 0.6) * h, t: 0, hue: 0)
        }
    }

    /// A click: everything on the water goes up; a ring spreads where it landed.
    func startle(x: Double, y: Double, onWater: Bool) {
        for i in 0..<fowl.count where fowl[i].state == 0 {
            fowl[i].state = 1
            fowl[i].t = 0
            fowl[i].vx = (fowl[i].x >= x ? 1 : -1) * rng.range(34, 52) * unit
        }
        if heron.state < 2 { heron.state = 2; heron.t = 0; heron.vx = (heron.x >= x ? 1 : -1) * 26 * unit }
        if deer.state < 2 { deer.state = 2; deer.t = 0; deer.vx = (deer.x >= x ? 1 : -1) * 40 * unit }
        if onWater { ring(x: x, y: y) }
    }

    func ring(x: Double, y: Double) {
        rings[nextRing] = Ring(x: x, y: y, age: 0)
        nextRing = (nextRing + 1) % rings.count
    }

    func update(dt: Double, phase p: Double, land: StarlingsLand, wind: Double) {
        let night = p >= 0.7 || p < 0.03
        let top = Double(land.waterY) + 6 * unit, bottom = Double(land.poolEnd) - 8 * unit
        for i in 0..<fowl.count {
            var d = fowl[i]
            d.t += dt
            switch d.state {
            case 0:
                if !night {
                    d.x += d.vx * dt
                    d.y = clamp(d.y + sin(d.t * 0.21 + Double(i)) * 0.6 * unit * dt, top, max(top, bottom))
                    if d.x < 0.03 * w { d.vx = abs(d.vx) } else if d.x > 0.97 * w { d.vx = -abs(d.vx) }
                    if rng.chance(dt * 0.03) { d.vx = -d.vx }
                }
            case 1:
                // Up and away, climbing.
                d.x += d.vx * dt
                d.fy += (18 + 14 * min(1.5, d.t)) * unit * dt
                if d.x < -20 * unit || d.x > w + 20 * unit || d.fy > h {
                    d.state = 2
                    d.t = 0
                    d.vx = rng.range(14, 30)
                }
            case 2:
                // Away a while (`vx` holds how long), then gliding back in to where it was.
                if d.t > d.vx {
                    d.state = 3
                    d.t = 0
                    d.x = d.home.x + (rng.chance(0.5) ? -1 : 1) * 0.5 * w
                    d.fy = 0.3 * h
                }
            default:
                d.x += (d.home.x - d.x) * approach(dt, 1.6)
                d.fy = max(0, d.fy - 22 * unit * dt)
                if d.fy <= 0, abs(d.home.x - d.x) < 3 * unit {
                    d.state = 0
                    d.y = d.home.y
                    d.vx = (rng.chance(0.5) ? 1 : -1) * rng.range(1.5, 4) * unit
                    ring(x: d.x, y: d.y)
                }
            }
            fowl[i] = d
        }

        // The heron: there from sunrise to dusk; strikes now and then.
        heron.t += dt
        let heronHours = p >= 0.07 && p < 0.62
        switch heron.state {
        case 0: if heron.t > 9 { heron.state = rng.chance(0.5) ? 1 : 0; heron.t = 0 }
            if !heronHours { heron.state = 2; heron.t = 0; heron.vx = 22 * unit }
        case 1: if heron.t > 0.7 { heron.state = 0; heron.t = rng.range(-6, 0); ring(x: heron.x + 5 * unit, y: heron.y + 2) }
        case 2:
            heron.x += heron.vx * dt
            heron.fy += 13 * unit * dt
            if heron.x < -30 * unit || heron.x > w + 30 * unit { heron.state = 3; heron.t = 0 }
        default:
            if heronHours, heron.t > 30 { heron.state = 0; heron.t = 0; heron.x = heron.home.x; heron.fy = 0 }
        }
        // The deer: at the edge of the reeds in the early morning and the late afternoon.
        deer.t += dt
        let deerHours = (p >= 0.09 && p < 0.2) || (p >= 0.34 && p < 0.5)
        switch deer.state {
        case 0, 1:
            if deer.t > 5 { deer.state = rng.chance(0.35) ? 1 : 0; deer.t = 0; deer.x += (rng.chance(0.5) ? 2 : -2) * unit }
            if !deerHours { deer.state = 2; deer.t = 0; deer.vx = 16 * unit }
        case 2:
            deer.x += deer.vx * dt
            if deer.x < -20 * unit || deer.x > w + 20 * unit { deer.state = 3; deer.t = 0 }
        default:
            if deerHours, deer.t > 40 { deer.state = 0; deer.t = 0; deer.x = deer.home.x }
        }

        pass(&harrier, dt, on: p >= 0.19 && p < 0.44, speed: 30, gap: (18, 45), y: Double(land.poolEnd) - h * rng.range(0.03, 0.09))
        pass(&owl, dt, on: p >= 0.74 && p < 0.98, speed: 26, gap: (30, 70), y: Double(land.poolEnd) - h * rng.range(0.02, 0.1))
        pass(&fox, dt, on: p >= 0.76 && p < 0.97, speed: 15, gap: (45, 110), y: 0)
        if fox.on { fox.y = Double(land.bedTop[clamp(Int(fox.x), 0, W - 1)]) + 1 }
        let partyHours = p >= 0.2 && p < 0.425
        for i in 0..<parties.count {
            var q = parties[i]
            if q.on {
                q.t += dt
                q.x += q.vx * dt
                if q.x < -40 * unit || q.x > w + 40 * unit { q.on = false; q.wait = rng.range(6, 26) }
            } else if partyHours {
                q.wait -= dt
                if q.wait <= 0 {
                    let fromLeft = rng.chance(0.5)
                    q = Party(on: true, x: fromLeft ? -30 * unit : w + 30 * unit, y: rng.range(0.12, 0.5) * h,
                              vx: (fromLeft ? 1 : -1) * rng.range(34, 48) * unit, t: rng.range(0, 100), wait: 0, count: rng.int(7, 16))
                }
            }
            parties[i] = q
        }
        flit(&dragonflies, dt, speed: 60, top: 0.74, bottom: 0.96, linger: (0.4, 2.2))
        flit(&bats, dt, speed: 85, top: 0.22, bottom: 0.66, linger: (0.05, 0.35))
        for i in 0..<rings.count where rings[i].age < 90 { rings[i].age += dt }
    }

    private func pass(_ q: inout Passer, _ dt: Double, on: Bool, speed: Double, gap: (Double, Double), y: Double) {
        if q.on {
            q.t += dt
            q.x += q.vx * dt
            if q.x < -24 * unit || q.x > w + 24 * unit { q.on = false; q.wait = rng.range(gap.0, gap.1) }
        } else if on {
            q.wait -= dt
            if q.wait <= 0 {
                let fromLeft = rng.chance(0.5)
                q.on = true
                q.t = 0
                q.x = fromLeft ? -20 * unit : w + 20 * unit
                q.vx = (fromLeft ? 1 : -1) * speed * unit
                q.y = y
            }
        }
    }

    private func flit(_ bugs: inout [Bug], _ dt: Double, speed: Double, top: Double, bottom: Double, linger: (Double, Double)) {
        for i in 0..<bugs.count {
            var b = bugs[i]
            b.t -= dt
            let d = Vec2(b.tx - b.x, b.ty - b.y)
            let l = d.length
            if l > 1.5 {
                let step = min(l, speed * unit * dt)
                b.x += d.x / l * step
                b.y += d.y / l * step
            } else if b.t <= 0 {
                b.tx = clamp(b.x + rng.range(-0.22, 0.22) * w, 4, w - 4)
                b.ty = rng.range(top, bottom) * h
                b.t = rng.range(linger.0, linger.1)
            }
            bugs[i] = b
        }
    }
}

extension Starlings {
    /// One sprite, its top-left at (x, y), in the inks set in `life.lut`.
    func stamp(_ sp: StarlingSprite, _ x: Int, _ y: Int, flip: Bool, into out: UnsafeMutablePointer<UInt32>) {
        let s = life.scale
        for cy in 0..<sp.h {
            for cx in 0..<sp.w {
                let c = Int(sp.cells[cy * sp.w + (flip ? sp.w - 1 - cx : cx)])
                guard c != 0 else { continue }
                let ink = life.lut[c]
                for yy in (y + cy * s)..<(y + cy * s + s) where yy >= 0 && yy < H {
                    for xx in (x + cx * s)..<(x + cx * s + s) where xx >= 0 && xx < W { out[yy * W + xx] = ink }
                }
            }
        }
    }

    /// A colour as the hour lights it.
    @inline(__always)
    func lit(_ hex: UInt32) -> UInt32 {
        starlingMix(0xFF00_0000 | hex, 0xFF0A_1020, UInt32((1 - palette.light) * 190))
    }

    /// The life on the water and at its edge: behind the reed heads and the flock.
    func drawWaterLife(into out: UnsafeMutablePointer<UInt32>, phase p: Double) {
        let L = life
        let s = L.scale
        let mat = land.mat
        let night = p >= 0.7 || p < 0.03
        // Rings: from a click, a landing, a heron's strike, the rain.
        let ringInk = palette[.horizon].mixed(palette[.sun], 0.4).packed
        for ring in L.rings where ring.age < 3.2 {
            let r = (3 + ring.age * 13) * unit
            let a = UInt32(170 * (1 - ring.age / 3.2))
            let n = max(12, Int(r * 3))
            for k in 0..<n {
                let th = Double(k) / Double(n) * 2 * .pi
                let x = Int(ring.x + cos(th) * r), y = Int(ring.y + sin(th) * r * 0.32)
                guard x >= 0, x < W, y >= 0, y < H, mat[y * W + x] == StarlingsLand.M.water else { continue }
                out[y * W + x] = starlingMix(out[y * W + x], ringInk, a)
            }
        }
        let shade = palette[.water].mixed(.black, 0.5).packed
        for (i, d) in L.fowl.enumerated() where d.state != 2 {
            let flying = d.state == 1 || (d.state == 3 && d.fy > 0)
            let swan = d.kind == 2
            if swan {
                L.lut[1] = lit(0xF0F0E8); L.lut[2] = lit(0xE08030); L.lut[3] = lit(0xF0F0E8); L.lut[4] = lit(0xC4C8D0)
            } else if d.kind == 1 {
                L.lut[1] = lit(0x1F6A46); L.lut[2] = lit(0xE8C040); L.lut[3] = lit(0xA8AAB0); L.lut[4] = lit(0x2A2A30)
            } else {
                L.lut[1] = lit(0x6A5238); L.lut[2] = lit(0xD89A30); L.lut[3] = lit(0x8A6E4A); L.lut[4] = lit(0x4A3A28)
            }
            let right = d.vx >= 0
            if flying {
                let sp = sin(d.t * 16 + Double(i)) > 0 ? StarlingSprite.flyUp : StarlingSprite.flyDown
                stamp(sp, Int(d.x) - sp.w * s / 2, Int(d.y - d.fy) - sp.h * s, flip: !right, into: out)
            } else {
                let sp = swan ? StarlingSprite.swan : (night ? StarlingSprite.asleep : StarlingSprite.duck)
                let bob = sin(d.t * 1.3 + Double(i)) > 0.6 ? 1 : 0
                let x0 = Int(d.x) - sp.w * s / 2, y0 = Int(d.y) - sp.h * s + bob
                stamp(sp, x0, y0, flip: !right, into: out)
                // Its shadow on the water, and the wake behind it.
                let yy = Int(d.y) + bob
                if yy < H {
                    for xx in (x0 + s)..<(x0 + (sp.w - 1) * s) where xx >= 0 && xx < W && (xx + yy) & 1 == 0 && mat[yy * W + xx] == StarlingsLand.M.water {
                        out[yy * W + xx] = shade
                    }
                    if !night {
                        let back = right ? x0 - 1 : x0 + sp.w * s
                        for k in 0..<(3 + Int(abs(d.vx) / unit)) where (k + Int(d.t * 3)) % 3 != 0 {
                            let xx = back + (right ? -k : k)
                            if xx >= 0, xx < W, mat[yy * W + xx] == StarlingsLand.M.water { out[yy * W + xx] = starlingMix(out[yy * W + xx], ringInk, 110) }
                        }
                    }
                }
            }
        }
        // The heron and the deer, at the top of the reed bed.
        let hr = L.heron
        if hr.state < 3 {
            L.lut[1] = lit(0xC8CCD4); L.lut[2] = lit(0xE0B030); L.lut[3] = lit(0x8A94A4); L.lut[4] = lit(0x4A5060); L.lut[5] = lit(0x6A6048)
            if hr.state == 2 {
                L.lut[2] = L.lut[4]
                let sp = sin(hr.t * 7) > 0 ? StarlingSprite.glide : StarlingSprite.glide2
                stamp(sp, Int(hr.x) - sp.w * s / 2, Int(hr.y - hr.fy) - 11 * s, flip: hr.vx < 0, into: out)
            } else {
                let sp = hr.state == 1 ? StarlingSprite.strike : StarlingSprite.heron
                stamp(sp, Int(hr.x) - sp.w * s / 2, Int(hr.y) - sp.h * s, flip: false, into: out)
            }
        }
        let de = L.deer
        if de.state < 3 {
            L.lut[1] = lit(0x9A6E4A); L.lut[2] = lit(0x8A6244); L.lut[3] = lit(0x5A3E2C)
            let sp = de.state == 0 ? StarlingSprite.grazing : StarlingSprite.deer
            let hop = de.state == 2 ? Int(abs(sin(de.t * 9)) * 3 * unit) : 0
            stamp(sp, Int(de.x) - sp.w * s / 2, Int(de.y) - sp.h * s - hop, flip: de.state == 2 && de.vx < 0, into: out)
        }
        if L.fox.on {
            L.lut[1] = lit(0xC86A30); L.lut[2] = lit(0xB05A28); L.lut[3] = lit(0xF0F0E0); L.lut[4] = lit(0x3A2A20)
            let sp = sin(L.fox.t * 9) > 0 ? StarlingSprite.fox : StarlingSprite.fox2
            stamp(sp, Int(L.fox.x) - sp.w * s / 2, Int(L.fox.y) - sp.h * s, flip: L.fox.vx < 0, into: out)
        }
    }

    /// The life in the air: the harrier, the owl, the day's small parties of starlings, bats, dragonflies.
    func drawAirLife(into out: UnsafeMutablePointer<UInt32>, phase p: Double) {
        let L = life
        let s = L.scale
        if L.harrier.on {
            L.lut[1] = lit(0x7A5A3A); L.lut[2] = lit(0x4A3626)
            let q = L.harrier
            let sp = sin(q.t * 1.1) > -0.3 ? StarlingSprite.glide : StarlingSprite.glide2
            stamp(sp, Int(q.x) - sp.w * s / 2, Int(q.y + sin(q.t * 0.8) * 4 * unit), flip: q.vx < 0, into: out)
        }
        if L.owl.on {
            L.lut[1] = RGB(hex: 0xE8E0C8).mixed(palette[.zenith], 0.35).packed
            L.lut[2] = RGB(hex: 0xC8B890).mixed(palette[.zenith], 0.35).packed
            let q = L.owl
            let sp = sin(q.t * 5) > 0 ? StarlingSprite.glide : StarlingSprite.glide2
            stamp(sp, Int(q.x) - sp.w * s / 2, Int(q.y + sin(q.t * 0.6) * 6 * unit), flip: q.vx < 0, into: out)
        }
        let dark = palette[.bird].packed
        for q in L.parties where q.on {
            for k in 0..<q.count {
                let ph = Double(k) * 2.4 + q.t
                let x = Int(q.x + (Noise.smooth(ph * 0.31, seed: L.seed &+ UInt64(k)) - 0.5) * 46 * unit - Double(k) * 1.2 * unit * (q.vx > 0 ? 1 : -1))
                let y = Int(q.y + (Noise.smooth(ph * 0.27 + 50, seed: L.seed &+ UInt64(k)) - 0.5) * 30 * unit + sin(q.t * 0.4) * 9 * unit)
                guard x >= 1, x < W - 1, y >= 1, y < H else { continue }
                out[y * W + x] = starlingMix(out[y * W + x], dark, 220)
                let fx = q.vx > 0 ? -1 : 1
                out[y * W + x + fx] = starlingMix(out[y * W + x + fx], dark, 190)
                if sin(ph * 9 + q.t * 14) > 0.1 {
                    out[(y - 1) * W + x + fx] = starlingMix(out[(y - 1) * W + x + fx], dark, 170)
                }
            }
        }
        if p >= 0.64 || p < 0.02 {
            for b in L.bats {
                let x = Int(b.x), y = Int(b.y)
                guard x >= 1, x < W - 1, y >= 1, y < H else { continue }
                let up = sin(time * 22 + b.x) > 0
                out[y * W + x] = starlingMix(out[y * W + x], dark, 230)
                out[(up ? y - 1 : y) * W + x - 1] = starlingMix(out[(up ? y - 1 : y) * W + x - 1], dark, 200)
                out[(up ? y - 1 : y) * W + x + 1] = starlingMix(out[(up ? y - 1 : y) * W + x + 1], dark, 200)
            }
        }
    }

    /// Dragonflies, in front of the near reeds.
    func drawDragonflies(into out: UnsafeMutablePointer<UInt32>, phase p: Double) {
        guard p >= 0.17, p < 0.5 else { return }
        let wing = RGB(hex: 0xE8F4FF).packed
        for b in life.dragonflies {
            let x = Int(b.x), y = Int(b.y)
            guard x >= 2, x < W - 2, y >= 1, y < H - 1 else { continue }
            let body = lit(b.hue == 0 ? 0x30C8D8 : (b.hue == 1 ? 0xE04838 : 0x58D048))
            let right = b.tx >= b.x
            out[y * W + x] = body
            out[y * W + x + (right ? -1 : 1)] = body
            out[y * W + x + (right ? -2 : 2)] = body
            if sin(time * 40 + b.x) > 0 {
                out[(y - 1) * W + x] = starlingMix(out[(y - 1) * W + x], wing, 170)
                out[(y + 1) * W + x] = starlingMix(out[(y + 1) * W + x], wing, 110)
            }
        }
    }
}
