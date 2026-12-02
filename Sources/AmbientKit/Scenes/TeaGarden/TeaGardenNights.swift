import Foundation

// The year's lights and its days of note: fireflies over the pond on early-summer nights (and round the
// hand's light), the one festival night of high summer — paper lanterns set floating on the pond and
// fireworks far off over the hills — and the carp streamers flying from a pole behind the wall in late
// spring. All of it is drawn straight from the clock: nothing is kept, so nothing can pile up.

extension TGCreatures {
    /// How many fireflies are about at this point of the year (0…1).
    static func fireflySeason(_ yp: Double) -> Double { tgRamp(yp, 0.29, 0.325) * (1 - tgRamp(yp, 0.415, 0.45)) }
    /// The carp streamers fly for the few days around Children's Day.
    static func streamersUp(_ yp: Double) -> Bool { yp > 0.188 && yp < 0.246 }
    static let lanternCount = 9, burstCount = 7

    @inline(__always) private func behind(_ f: TGFrame, _ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < geo.W, y < geo.H else { return }
        let i = y * geo.W + x
        if garden.kind[i] <= TGKind.hill { f.ink[i] = c }
    }

    func drawFireflies(_ f: TGFrame, time: Double, yp: Double, light: Double, rain: Double) {
        let amount = Self.fireflySeason(yp) * clamp((light - 0.8) / 0.6, 0, 1) * (1 - 0.7 * rain)
        guard amount > 0.02 else { return }
        let g = geo, u = g.u
        let n = Int(48 * g.Wd / 576)
        for k in 0..<n where tgUnit(k, 401) < amount {
            // Each keeps to its own patch over the pond and its banks, low down.
            var p = Vec2(g.x(0.07 + 0.8 * tgUnit(k, 402)) + Noise.wander(time / 9 + Double(k) * 3.1, seed: 405) * 22 * u,
                         g.pondY(0.5 + 0.38 * tgUnit(k, 403)) + Noise.wander(time / 7 + Double(k) * 1.7, seed: 406) * 12 * u)
            if gather > 0.01, let h = hand, k % 2 == 0 {
                let orbit = h + Vec2(cos(time * 0.9 + Double(k)) * 10 * u, sin(time * 1.3 + Double(k)) * 6 * u)
                p = Vec2.lerp(p, orbit, gather * 0.85)
            }
            // A slow pulse: dark, swelling, bright, fading.
            let ph = (time / (2.2 + 1.6 * tgUnit(k, 407)) + tgUnit(k, 408)).truncatingRemainder(dividingBy: 1)
            guard ph >= 0, ph < 0.42 else { continue }
            let glow = sin(ph / 0.42 * .pi)
            let x = Int(p.x), y = Int(p.y)
            f.plot(x, y, glow > 0.4 ? TG.glowCore : TG.glow)
            if glow > 0.55 { f.plot(x - 1, y, TG.glow); f.plot(x + 1, y, TG.glow); f.plot(x, y - 1, TG.glow); f.plot(x, y + 1, TG.glow) }
            if glow > 0.85 { f.plot(x - 2, y, TG.glow); f.plot(x + 2, y, TG.glow); f.plot(x - 1, y - 1, TG.glow); f.plot(x + 1, y + 1, TG.glow) }
            // Its light in the water below it.
            let ry = y + Int((9 + 14 * tgUnit(k, 409)) * u)
            if glow > 0.45, water.inPond(x, ry), f.ink[ry * g.W + x] != TG.ice0, f.ink[ry * g.W + x] != TG.ice1 { f.ink[ry * g.W + x] = TG.glow }
        }
    }

    /// The festival night's floating lanterns: set on the water one after another from the near-left
    /// bank, drifting right on the night air until they gather against the far shore.
    func drawLanterns(_ f: TGFrame, since: Double, time: Double) {
        let u = geo.u
        for (k, lane) in lanes.enumerated() {
            let age = since - (1.5 + 4.2 * Double(k))
            guard age > 0 else { continue }
            let x = lane.x + lane.reach * (1 - exp(-age / 22)) + sin(time * 0.5 + Double(k)) * 1.2 * u
            let y = lane.y + sin(time * 0.7 + Double(k) * 2) * 1.2 * u
            let xi = Int(x), yi = Int(y)
            guard water.inPond(xi, yi) else { continue }
            // Its light lying on the water under it, broken.
            for d in 1...max(2, Int(6 * u)) where (yi + d) & 1 == 0 {
                let rx = xi + Int((sin(Double(yi + d) * 0.9 + time * 2.1) * 1.4 * u).rounded())
                if water.inPond(rx, yi + d) { f.ink[(yi + d) * geo.W + rx] = d < 3 ? TG.lampGlow : TG.paperWarm }
            }
            f.stamp(TGSprite.toro, xi, yi, scale: sc, flip: false)
        }
    }

    /// Fireworks far off over the hills: a rising spark, a burst that blooms, sags and thins.
    func drawFireworks(_ f: TGFrame, since: Double) {
        let g = geo, u = g.u
        for k in 0..<Self.burstCount {
            let a = since - (7 + 5.5 * Double(k) + 2 * tgUnit(k, 420))
            guard a > -0.9, a < 2.1 else { continue }
            let c = Vec2(g.x(0.16 + 0.66 * tgUnit(k, 421)), g.y(0.07 + 0.11 * tgUnit(k, 422), .far))
            if a < 0 {
                let y = c.y + (-a) / 0.9 * g.h(0.13)
                behind(f, Int(c.x), Int(y), TG.fire1); behind(f, Int(c.x), Int(y) + 1, TG.glow)
                continue
            }
            let R = (13 + 12 * tgUnit(k, 423)) * u
            let r = R * (1 - exp(-a * 3.2))
            let ink = k % 3 == 0 ? TG.fire0 : (k % 3 == 1 ? TG.fire1 : TG.fire2)
            let sparks = 26
            for j in 0..<sparks {
                if Double(tgHash(j, k, 424)) < (a - 0.6) / 1.5 { continue }
                let ang = Double(j) / Double(sparks) * 2 * .pi + Double(k)
                let p = c + Vec2(cos(ang), sin(ang) * 0.9) * r + Vec2(0, 5 * u * a * a)
                behind(f, Int(p.x), Int(p.y), a < 0.25 ? TG.glowCore : ink)
                if a < 1.1 {
                    let q = c + Vec2(cos(ang), sin(ang) * 0.9) * (r * 0.8) + Vec2(0, 5 * u * a * a)
                    behind(f, Int(q.x), Int(q.y), ink)
                }
            }
        }
    }

    /// Carp streamers (koinobori) on a pole behind the wall: a black carp, a red, a blue, swimming in the
    /// wind, hanging when it drops; the arrow wheel at the top spins.
    func drawStreamers(_ f: TGFrame, yp: Double, time: Double, wind: Double, gust: Double) {
        guard Self.streamersUp(yp) else { return }
        let g = geo, u = g.u
        let px = Int(g.x(0.618, .persimmon)), top = Int(g.y(0.058, .persimmon))
        for y in top..<g.wallTop { behind(f, px, y, TG.wood1); behind(f, px + 1, y, TG.wood0) }
        let spin = time * 5
        for r in 1...max(2, Int(3 * u)) {
            let d = Vec2(cos(spin), sin(spin) * 0.45) * Double(r)
            behind(f, px + Int(d.x), top + Int(d.y), TG.gold); behind(f, px - Int(d.x), top - Int(d.y), TG.gold)
        }
        behind(f, px, top - 1, TG.goldLight)
        let strength = clamp(0.2 + abs(wind) * 1.1 + abs(gust) * 1.6, 0, 1)
        let carp: [(fy: Double, len: Double, body: UInt8, belly: UInt8)] = Self.carpRows
        for (k, c) in carp.enumerated() {
            var p = Vec2(Double(px) + 1.5, g.y(c.fy, .persimmon))
            let n = Int(c.len * u)
            for i in 0..<n {
                let t = Double(i) / Double(n)
                let ang = (1 - strength) * 1.3 * t + 0.1 + sin(time * 7 - Double(i) * 0.45 / u + Double(k)) * 0.24 * strength * t
                let d = Vec2(windDir * cos(ang), sin(ang))
                p += d
                let half = (3.1 - 1.6 * t) * u
                let nrm = Vec2(-d.y, d.x)
                let flip = nrm.y < 0 ? -1.0 : 1.0
                let hi = max(1, Int(half.rounded()))
                for s in -hi...hi {
                    if t > 0.88, abs(s) < hi { continue }            // the forked tail
                    let q = p + nrm * Double(s)
                    let side = Double(s) * flip                      // > 0: the belly
                    let ink: UInt8
                    if abs(s) == hi { ink = TG.outline }
                    else if i == Int(2 * u) && side < 0 && abs(s) == 1 { ink = TG.birdWhite }
                    else if side > 0 { ink = c.belly }
                    else { ink = (i / max(2, Int(3 * u))) % 2 == 0 && side < -0.5 ? TG.outline : c.body }
                    behind(f, Int(q.x.rounded()), Int(q.y.rounded()), ink)
                }
            }
        }
    }

    static let carpRows: [(fy: Double, len: Double, body: UInt8, belly: UInt8)] = [
        (0.082, 34, TG.koiBlack, TG.koiGold), (0.124, 28, TG.streamRed, TG.birdWhite), (0.162, 23, TG.streamBlue, TG.birdWhite),
    ]
}
