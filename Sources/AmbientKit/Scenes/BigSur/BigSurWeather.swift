import Foundation

// big-sur — the weather that crosses the view: fair-weather clouds, the marine layer (a fog bank lying
// on the water, spilling over the headlands, the bridge showing and vanishing in it), a storm's rain
// squalls, and the far light on the point. Clouds and fog are soft shapes built once as density masks
// and laid down by ordered dither — hard pixels, never a blend — so they thin out grain by grain.

final class BigSurWeather {
    let land: BigSurLand
    let W: Int, H: Int, k: Double
    let seed: UInt64

    struct Mask { let w: Int; let h: Int; let d: [UInt8] } // density 0…16
    private var puffMasks: [Mask] = []
    private var cloudMasks: [Mask] = []
    struct Puff { var x: Double; var y: Double; var mask: Int; var speed: Double; var threshold: Double; var maxDepth: UInt8; var spill: Bool }
    private var puffs: [Puff] = []
    struct Cloud { var x: Double; var y: Double; var mask: Int; var speed: Double; var stormOnly: Bool }
    private var clouds: [Cloud] = []
    /// The bank's billowing top along the horizon (0…1 per column, wrapping), and how far it has drifted.
    private var bankTop: [Float] = []
    private var bankDrift = 0.0

    init(land: BigSurLand, seed: UInt64) {
        self.land = land
        W = land.W; H = land.H; k = land.k
        self.seed = seed
        var rng = SplitMix64(seed: seed)
        let Wd = Double(W), Hd = Double(H)
        func mask(w: Int, h: Int, lumps: Int, flatBottom: Bool) -> Mask {
            var d = [UInt8](repeating: 0, count: w * h)
            var discs: [(Double, Double, Double)] = []
            for i in 0..<lumps {
                let fx = (Double(i) + rng.range(0.3, 0.7)) / Double(lumps)
                let mid = 1 - 0.55 * abs(fx - 0.5) * 2
                if flatBottom {
                    // A cumulus: heaped in the middle, flat underneath.
                    let r = Double(h) * rng.range(0.5, 0.72) * mid
                    discs.append((fx * Double(w), Double(h) - r * 0.85, r))
                } else {
                    let r = Double(h) * rng.range(0.3, 0.55) * (0.6 + 0.4 * mid)
                    discs.append((fx * Double(w), Double(h) * rng.range(0.38, 0.7), r))
                }
            }
            for y in 0..<h {
                for x in 0..<w {
                    var v = 0.0
                    for c in discs {
                        let dx = (Double(x) - c.0) / (c.2 * 2.3), dy = (Double(y) - c.1) / c.2
                        v = max(v, 1 - (dx * dx + dy * dy))
                    }
                    if flatBottom, y >= h - 1 { v = 0 }
                    // Fade to nothing toward the mask's own box, so no lump is cut off by its edge in
                    // a straight line (at the large sizes the puffs read as rectangles).
                    let ex = min(Double(x) + 0.5, Double(w) - 0.5 - Double(x)) / max(2, Double(w) * 0.14)
                    let ey = flatBottom ? (Double(y) + 0.5) / max(2, Double(h) * 0.25)
                                        : min(Double(y) + 0.5, Double(h) - 0.5 - Double(y)) / max(2, Double(h) * 0.3)
                    v *= min(1, ex) * min(1, ey)
                    d[y * w + x] = UInt8(clamp(v * (flatBottom ? 40 : 17), 0, 16))
                }
            }
            return Mask(w: w, h: h, d: d)
        }
        for _ in 0..<4 { puffMasks.append(mask(w: Int(rng.range(90, 150) * k), h: Int(rng.range(16, 28) * k), lumps: 7, flatBottom: false)) }
        for _ in 0..<4 { cloudMasks.append(mask(w: Int(rng.range(36, 78) * k), h: Int(rng.range(9, 16) * k), lumps: 6, flatBottom: true)) }
        // The bank on the water, thickest along the horizon…
        for i in 0..<16 {
            let row = i % 4
            puffs.append(Puff(x: rng.range(0, Wd), y: Double(land.hz) + (Double(row) * 0.034 - 0.075) * Hd + rng.range(-3, 3) * k, mask: rng.int(0, 3),
                              speed: rng.range(1.2, 3.2) * k, threshold: 0.12 + 0.2 * Double(row) + rng.range(0, 0.1), maxDepth: row == 3 ? 6 : 5, spill: false))
        }
        // …and spilling over the ridges, across the bridge and down toward the sea.
        for i in 0..<8 {
            puffs.append(Puff(x: rng.range(0.4, 1.0) * Wd, y: rng.range(0.16, 0.34) * Hd, mask: rng.int(0, 3), speed: rng.range(2.5, 5) * k,
                              threshold: 0.25 + 0.07 * Double(i), maxDepth: i < 5 ? 4 : 7, spill: true))
        }
        for i in 0..<11 {
            clouds.append(Cloud(x: rng.range(0, Wd), y: rng.range(0.03, 0.3) * Hd * (i < 5 ? 1 : 0.8), mask: rng.int(0, 3), speed: rng.range(0.8, 2.2) * k, stormOnly: i >= 5))
        }
        bankTop = (0..<W).map { x in
            let t = Double(x) / Wd
            func n(_ xx: Double, _ f: Double, _ salt: UInt64) -> Double { Noise.smooth(xx / k * f, seed: seed &+ salt) }
            // Wrapped (a blend of the noise at x and at x − W), so the drifting bank has no seam.
            let a = 0.65 * n(Double(x), 0.03, 141) + 0.35 * n(Double(x), 0.09, 142)
            let b = 0.65 * n(Double(x) - Wd, 0.03, 141) + 0.35 * n(Double(x) - Wd, 0.09, 142)
            return Float(a * (1 - t) + b * t)
        }
    }

    func update(dt: Double, wind: Double) {
        let Wd = Double(W)
        bankDrift = (bankDrift + dt * (1.2 + wind) * k).truncatingRemainder(dividingBy: Wd)
        for i in 0..<puffs.count {
            let m = puffMasks[puffs[i].mask]
            if puffs[i].spill {
                // Pouring seaward off the ridge, sinking as it goes.
                puffs[i].x -= puffs[i].speed * dt
                puffs[i].y += puffs[i].speed * 0.3 * dt
                if puffs[i].x < 0.3 * Wd || puffs[i].y > 0.5 * Double(H) {
                    puffs[i].x = Wd + Double(i * 13 % 40)
                    puffs[i].y = (0.12 + 0.02 * Double(i % 5)) * Double(H)
                }
            } else {
                puffs[i].x += puffs[i].speed * (0.4 + wind) * dt
                if puffs[i].x > Wd { puffs[i].x = -Double(m.w) }
            }
        }
        for i in 0..<clouds.count {
            clouds[i].x += clouds[i].speed * (0.5 + wind * 1.5) * dt
            if clouds[i].x > Wd { clouds[i].x = -Double(cloudMasks[clouds[i].mask].w) }
        }
    }

    func drawClouds(_ s: BSurf, storm: Double, fog: Double) {
        if storm > 0.06 { drawOvercast(s, storm: storm) }
        for (i, c) in clouds.enumerated() {
            let amount = c.stormOnly ? storm * 1.5 - Double(i - 5) * 0.12 : (1 - fog * 0.6) * (1 - storm * 0.85)
            guard amount > 0.05 else { continue }
            let m = cloudMasks[c.mask]
            let x0 = Int(c.x), y0 = Int(c.y)
            let gain = min(1.0, amount)
            for y in 0..<m.h {
                let yy = y0 + y
                guard yy >= 0, yy < land.hz else { continue }
                for x in 0..<m.w {
                    let d = Double(m.d[y * m.w + x])
                    guard d > 0, d * gain > BHash.dither(x0 + x, yy) * 16 else { continue }
                    s.putSky(x0 + x, yy, y >= m.h * 2 / 3 || (c.stormOnly && y > m.h / 3) ? BInk.cloud1 : BInk.cloud0)
                }
            }
        }
    }

    /// A storm's overcast: a dark deck lowering over the sky as the storm builds, its ragged belly
    /// drifting with the wind, the fair-weather clouds still showing through its gaps.
    private func drawOvercast(_ s: BSurf, storm: Double) {
        let hz = Double(land.hz)
        let drift = Int(bankDrift * 2.5)
        let edge = 7 * k + 2
        for x in 0..<W {
            var xa = x + drift + W / 2; while xa >= W { xa -= W }
            let belly = hz * (0.2 + 0.4 * storm) + Double(bankTop[xa]) * hz * 0.3 * storm
            let yEnd = min(land.hz - 1, Int(belly))
            guard yEnd >= 0 else { continue }
            for y in 0...yEnd {
                let d = min(1, storm * 1.3) * min(1, (belly - Double(y)) / edge)
                guard d > BHash.dither(x, y) else { continue }
                s.putSky(x, y, BInk.stormCloud)
            }
        }
    }

    /// The marine layer. `fog` 0…1 decides how many puffs stand and how thick each is.
    func drawFog(_ s: BSurf, fog: Double) {
        guard fog > 0.04 else { return }
        drawBank(s, fog: fog)
        for p in puffs {
            let gain = clamp((fog - p.threshold) * 3.5, 0, 1)
            guard gain > 0 else { continue }
            let m = puffMasks[p.mask]
            let x0 = Int(p.x), y0 = Int(p.y)
            for y in 0..<m.h {
                let yy = y0 + y
                guard yy >= 0, yy < H else { continue }
                let lower = y > m.h * 3 / 5
                for x in 0..<m.w {
                    let d = Double(m.d[y * m.w + x])
                    guard d > 0 else { continue }
                    let xx = x0 + x
                    guard xx >= 0, xx < W, d * gain > BHash.dither(xx, yy) * 15 else { continue }
                    s.putBehind(xx, yy, lower ? BInk.fog1 : BInk.fog0, p.maxDepth)
                }
            }
        }
    }

    /// The marine layer's bank: a band lying on the water along the horizon, its top billowing and
    /// drifting, thick enough in a full fog to swallow the far points and, where a billow rises, the
    /// bridge; it thins grain by grain as the fog burns off.
    private func drawBank(_ s: BSurf, fog: Double) {
        let hz = Double(land.hz)
        let bankH = pow(fog, 1.2) * 0.105 * Double(H)
        guard bankH > 1.5 else { return }
        let gain = min(1, fog * 1.35)
        let drift = Int(bankDrift), drift2 = Int(bankDrift * 1.7)
        let edgeTop = 2.5 * k + 1, edgeBottom = bankH * 0.45 + 1
        for x in 0..<W {
            var xa = x + drift; if xa >= W { xa -= W }
            var xb = x + drift2 + W / 3; while xb >= W { xb -= W }
            let rise = Double(bankTop[xa])
            let top = hz - bankH * (0.3 + 0.75 * rise)
            let bottom = hz + bankH * (0.55 + 0.35 * Double(bankTop[xb]))
            let y0 = max(0, Int(top)), y1 = min(H - 1, Int(bottom))
            guard y0 <= y1 else { continue }
            // The billows' lit tops: a cap whose depth swells and thins along the bank (a smooth line,
            // never a column switching ink).
            let cap = top + 2 * k + Double(bankTop[xb]) * bankH * 0.6
            for y in y0...y1 {
                let yd = Double(y)
                let d = min(1, (yd - top) / edgeTop) * min(1, (bottom - yd) / edgeBottom) * gain
                guard d > BHash.dither(x, y) else { continue }
                let ink: UInt8 = yd < min(cap, hz) || (yd < cap + 1.5 && BHash.dither(y, x) < 0.5) ? BInk.fog0 : BInk.fog1
                s.putBehind(x, y, ink, 4)
            }
        }
    }

    /// Rain squalls crossing with a storm swell: slanted streaks in two bands.
    func drawRain(_ s: BSurf, time: Double, storm: Double) {
        guard storm > 0.2 else { return }
        let Wd = Double(W), Hd = Double(H)
        let count = Int(storm * 190 * Wd / 576)
        for b in 0..<2 {
            let centre = ((time * 0.045 + Double(b) * 0.55).truncatingRemainder(dividingBy: 1.4) - 0.2) * Wd
            let half = 0.2 * Wd
            for i in 0..<count {
                let fall = (time * (1.6 + BHash.unit(i, 9) * 0.7) + BHash.unit(i, b)).truncatingRemainder(dividingBy: 1)
                let x = centre + (BHash.unit(i * 3, b + 5) * 2 - 1) * half + fall * 26 * k
                let y = fall * Hd * 0.86
                let len = 3 + (i & 1)
                for t in 0..<len { s.put(Int(x) + t / 2, Int(y) + t, BInk.rain) }
            }
        }
    }

    /// The light on the far point: a slow flash and a short beam, from dusk through the night.
    func drawLighthouse(_ s: BSurf, time: Double, night: Double) {
        guard night > 0.15 else { return }
        let l = land.lighthouse
        // One flash every 7.3 s (a period of its own, so nothing samples it in step).
        let ph = (time / 7.3).truncatingRemainder(dividingBy: 1)
        // The lamp burns only in its flash: between flashes the lantern is dark (burn-in).
        guard ph < 0.12 else { return }
        s.put(l.x, l.y, BInk.lamp)
        s.put(l.x, l.y - 1, BInk.beam); s.put(l.x - 1, l.y, BInk.beam); s.put(l.x + 1, l.y, BInk.beam)
        let reach = Int((10 + 18 * sin(ph / 0.12 * .pi)) * k)
        for t in 2..<reach where (t + Int(time * 30)) % 3 != 0 {
            s.putBehind(l.x - t, l.y, BInk.beam, 2)
            s.putBehind(l.x + t, l.y, BInk.beam, 2)
        }
    }
}
