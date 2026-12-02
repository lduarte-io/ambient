import Foundation

// big-sur — the sky and the weather: the sun's long fall into the Pacific, the moon and its phase, the
// stars wheeling round the pole (she looks north up the coast), the first star at dusk, clouds, the
// marine layer's fog bank lying on the water and spilling over the headlands, rain squalls, and the
// far light on the point.

final class BigSurSky {
    let land: BigSurLand
    let W: Int, H: Int, k: Double
    let seed: UInt64
    struct Star { var r: Double; var a: Double; var mag: Double; var twinkle: Double }
    private var stars: [Star] = []
    let pole: Vec2

    init(land: BigSurLand, seed: UInt64) {
        self.land = land
        W = land.W; H = land.H; k = land.k
        self.seed = seed
        var rng = SplitMix64(seed: seed)
        pole = Vec2(0.68 * Double(W), 0.09 * Double(H))
        let reach = Double(W) * 0.8
        for _ in 0..<Int(170 * Double(W) / 576) {
            stars.append(Star(r: rng.unit().squareRoot() * reach, a: rng.range(0, 2 * .pi), mag: pow(rng.unit(), 0.7), twinkle: rng.range(0, 6.28)))
        }
    }

    func update(dt: Double, time: Double, wind: Double) {}

    // MARK: The sun and the moon

    /// The sun's centre, or nil while it is down. It rises behind the land on the right and sets into
    /// the sea on the left: `s` runs 0 (rise) … 1 (its centre on the horizon).
    func sunArc(dayPhase d: Double) -> Double? {
        let s = (d - 0.03) / 0.602
        return s > -0.03 && s < 1.05 ? s : nil
    }

    func sunPosition(dayPhase d: Double) -> Vec2? {
        guard let s = sunArc(dayPhase: d) else { return nil }
        let hz = Double(land.hz)
        return Vec2(Double(W) * (1.02 - 0.85 * s), hz - hz * 0.93 * sin(.pi * min(1.06, max(-0.05, s))) * (s > 1 ? 1.6 : 1))
    }

    func moonArc(dayPhase d: Double) -> Double? {
        let u = (d >= 0.5 ? d - 0.69 : d + 1 - 0.69) / 0.37
        return u > 0 && u < 1.03 ? u : nil
    }

    func moonPosition(dayPhase d: Double) -> Vec2? {
        guard let u = moonArc(dayPhase: d) else { return nil }
        let hz = Double(land.hz)
        return Vec2(Double(W) * (0.97 - 0.74 * u), hz - hz * 0.8 * sin(.pi * min(1.05, u)) * (u > 1 ? 1.6 : 1))
    }

    /// The lit share of the moon tonight, 0…1 (it waxes and wanes over eight days).
    func moonPhase(day: Int) -> Double { (1 - cos(2 * .pi * (Double(((day % 8) + 8) % 8) + 2) / 8)) / 2 }

    func moonlight(dayPhase d: Double, day: Int) -> Double {
        guard let u = moonArc(dayPhase: d) else { return 0 }
        let nightDay = d < 0.5 ? day - 1 : day
        return moonPhase(day: nightDay) * sin(.pi * min(1, u))
    }

    // MARK: Drawing

    func draw(_ s: BSurf, time: Double, dayPhase d: Double, day: Int, night: Double, fog: Double, storm: Double, greenFlash: Bool) {
        if night > 0.05, fog < 0.8 { drawStars(s, time: time, clock: (Double(day) + d), night: night * (1 - fog)) }
        if let c = sunPosition(dayPhase: d), let arc = sunArc(dayPhase: d) { drawSun(s, at: c, arc: arc, time: time, veiled: max(fog, storm), greenFlash: greenFlash) }
        if let c = moonPosition(dayPhase: d) { drawMoon(s, at: c, lit: moonPhase(day: d < 0.5 ? day - 1 : day)) }
    }

    private func drawStars(_ s: BSurf, time: Double, clock: Double, night: Double) {
        let turn = clock * 2 * .pi // once round the pole a day
        for (i, st) in stars.enumerated() {
            guard night > 0.12 + st.mag * 0.8 else { continue }
            let a = st.a - turn
            let x = Int(pole.x + cos(a) * st.r), y = Int(pole.y + sin(a) * st.r * 0.92)
            guard y >= 0, y < land.hz, x >= 0, x < W else { continue }
            let tw = sin(time * (1.3 + st.mag) + st.twinkle)
            let ink = st.mag < 0.3 ? (tw > -0.75 ? BInk.star : BInk.starDim) : (tw > 0.2 ? BInk.star : BInk.starDim)
            s.putSky(x, y, ink)
            if st.mag < 0.07, tw > 0 { s.putSky(x + 1, y, BInk.starDim); s.putSky(x - 1, y, BInk.starDim); s.putSky(x, y - 1, BInk.starDim); s.putSky(x, y + 1, BInk.starDim) }
            _ = i
        }
        // The evening star, first out over the sea.
        if night > 0.1 {
            let x = Int(0.27 * Double(W)), y = Int(0.2 * Double(H) + clock.truncatingRemainder(dividingBy: 1) * 0.12 * Double(H))
            s.putSky(x, y, BInk.star)
            if sin(time * 2.1) > -0.3 { s.putSky(x + 1, y, BInk.starDim); s.putSky(x - 1, y, BInk.starDim); s.putSky(x, y + 1, BInk.starDim); s.putSky(x, y - 1, BInk.starDim) }
        }
    }

    private func drawSun(_ s: BSurf, at c: Vec2, arc: Double, time: Double, veiled: Double, greenFlash: Bool) {
        let r = (6.5 + 3 * smoothstep(0.75, 1, arc)) * k
        let hz = land.hz
        let cx = Int(c.x), cy = Int(c.y)
        let ri = Int(r) + 1
        // Through the marine layer it is a pale coin; at the horizon it sinks behind the sea in slices.
        for dy in -ri...ri {
            let y = cy + dy
            guard y < hz else { continue }
            for dx in -ri...ri {
                let d2 = Double(dx * dx + dy * dy)
                guard d2 <= r * r else { continue }
                if veiled > 0.5, BHash.dither(cx + dx, y) < (veiled - 0.5) * 1.7 { continue }
                // Low on the horizon the disc is cut by thin bands of haze.
                if arc > 0.9, dy > 0, (y + Int(time * 0.8)) % 4 == 0, dy > Int(r * 0.25) { continue }
                s.putSky(cx + dx, y, d2 <= r * r * 0.42 ? BInk.sunCore : BInk.sun)
            }
        }
        // Rays: short pixel spokes that turn slowly, by day in a clear sky.
        if veiled < 0.4, arc > 0.08, arc < 0.9 {
            for i in 0..<8 {
                let a = Double(i) / 8 * 2 * .pi + time * 0.15
                let len = (i & 1 == 0 ? 4.0 : 2.5) * k
                for t in stride(from: r + 2, to: r + 2 + len, by: 1) {
                    s.putSky(Int(c.x + cos(a) * t), Int(c.y + sin(a) * t), BInk.sun)
                }
            }
        }
        // The green flash, the instant the last edge goes, if you are lucky.
        if greenFlash, arc > 1.012, arc < 1.03 {
            for dx in -Int(3 * k)...Int(3 * k) { s.putSky(cx + dx, hz - 1, BInk.green); if abs(dx) < 2 { s.putSky(cx + dx, hz - 2, BInk.green) } }
        }
    }

    private func drawMoon(_ s: BSurf, at c: Vec2, lit: Double) {
        let r = 5.5 * k
        let ri = Int(r) + 1
        let cx = Int(c.x), cy = Int(c.y)
        // The terminator: an ellipse sliding across the disc.
        let edge = (1 - 2 * lit) * r
        for dy in -ri...ri {
            let y = cy + dy
            guard y < land.hz else { continue }
            for dx in -ri...ri {
                let d2 = Double(dx * dx + dy * dy)
                guard d2 <= r * r else { continue }
                let chord = (r * r - Double(dy * dy)).squareRoot()
                let litHere = Double(dx) > edge * chord / r
                if litHere {
                    let mare = BHash.unit((dx + 9) / 2, (dy + 9) / 2) < 0.22
                    s.putSky(cx + dx, y, mare ? BInk.moonShade : BInk.moon)
                }
            }
        }
    }
}
