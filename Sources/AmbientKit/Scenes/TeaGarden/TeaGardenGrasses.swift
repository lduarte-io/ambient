import Foundation

// The swaying things, drawn each frame: the bamboo stand, the irises along the water, the pampas grass,
// and the pine's winter rope cones (yukitsuri).

extension TGPlants {
    /// The bamboo at the garden's left edge: jointed canes that lean with the wind, leaves in tufts.
    func drawBamboo(_ f: TGFrame, time: Double, wind: Double, gust: Double, snow: Double) {
        let g = geo, u = g.u
        let canes = 9
        for k in 0..<canes {
            let bx = g.x(0.004 + 0.0088 * Double(k), .bamboo) + tgUnit(k, 201) * 3 * u
            let by = g.y(0.60 - tgUnit(k, 202) * 0.03, .bamboo)
            let top = g.y(0.035 + tgUnit(k, 203) * 0.13, .bamboo)
            let sway = (wind * 0.5 + gust * 0.9 + sin(time * (0.7 + tgUnit(k, 204) * 0.5) + Double(k) * 1.9) * 0.35) * 9 * u
            let joints = max(4, Int((by - top) / (11 * u)))
            var prev = Vec2(bx, by)
            let dark = k % 3 == 0
            for j in 1...joints {
                let t = Double(j) / Double(joints)
                let p = Vec2(bx + sway * t * t + (1 - t) * 0, by - (by - top) * t)
                let w = max(1, (2.6 - 1.4 * t) * u)
                f.stroke(prev, p, width: w, fill: dark ? TG.bamboo0 : TG.bamboo1, edge: TG.outline)
                if !dark, w >= 2 { f.line(prev + Vec2(-w / 2 + 0.5, 0), p + Vec2(-w / 2 + 0.5, 0), TG.bamboo2) }
                f.plot(Int(p.x), Int(p.y), TG.outline); f.plot(Int(p.x) + 1, Int(p.y), TG.outline)
                // Leaves in the upper canes: short blades, drooping.
                if t > 0.35 {
                    for l in 0..<3 {
                        let side: Double = (j + l + k) % 2 == 0 ? 1 : -1
                        let len = (5 + tgUnit(k * 31 + j * 7 + l, 205) * 6) * u
                        let droop = sin(time * 1.3 + Double(j + l) + Double(k)) * 1.2 * u
                        let e = p + Vec2(side * len + sway * 0.15, len * 0.45 + droop - Double(l) * 2 * u)
                        f.line(p, e, (j + l) % 3 == 0 ? TG.bamboo2 : TG.bamboo1)
                        if snow > 0.4, l == 0 { f.plot(Int(e.x), Int(e.y) - 1, TG.snow1); f.plot(Int((p.x + e.x) / 2), Int((p.y + e.y) / 2) - 1, TG.snow1) }
                    }
                }
                prev = p
            }
        }
    }

    /// The irises along the near water: sword leaves from spring to autumn, purple flags in early summer.
    func drawIris(_ f: TGFrame, yp: Double, time: Double, wind: Double) {
        let g = geo, u = g.u
        let grown = tgRamp(yp, 0.05, 0.16) * (1 - tgRamp(yp, 0.62, 0.74))
        guard grown > 0.05 else { return }
        let flags = tgRamp(yp, 0.235, 0.26) * (1 - tgRamp(yp, 0.32, 0.345))
        let n = 26
        for k in 0..<n {
            let t = Double(k) / Double(n - 1)
            // Along the pond's near-left rim.
            let a = 2.05 + t * 0.75
            let base = Vec2(g.pondC.x + cos(a) * g.pondR.x * 1.03, g.pondC.y + sin(a) * g.pondR.y * 1.06 + tgUnit(k, 211) * 4 * u)
            let h = (9 + tgUnit(k, 212) * 9) * u * grown
            let lean = (tgUnit(k, 213) - 0.5) * 7 * u + (wind * 1.5 + sin(time * 1.1 + Double(k)) * 0.7) * u
            let tip = base + Vec2(lean, -h)
            f.line(base + Vec2(1, 0), tip + Vec2(1, 1), TG.leaf0)
            f.line(base, tip, k % 2 == 0 ? TG.leaf2 : TG.leaf1)
            if flags > 0.2, k % 3 == 1, tgUnit(k, 214) < flags {
                let x = Int(tip.x), y = Int(tip.y)
                f.plot(x, y - 2, TG.irisLight); f.plot(x - 1, y - 1, TG.iris); f.plot(x, y - 1, TG.yellow); f.plot(x + 1, y - 1, TG.iris)
                f.plot(x - 2, y, TG.iris); f.plot(x, y, TG.iris); f.plot(x + 2, y, TG.iris); f.plot(x - 1, y, TG.irisLight); f.plot(x + 1, y, TG.irisLight)
            }
        }
    }

    /// The pampas grass at the garden's near-left corner: stubble in winter, a green fountain in summer,
    /// tall pale plumes that toss in autumn.
    func drawPampas(_ f: TGFrame, yp: Double, time: Double, wind: Double, gust: Double) {
        let g = geo, u = g.u
        let grown = 0.22 + 0.78 * tgRamp(yp, 0.14, 0.42) * (1 - tgRamp(yp, 0.80, 0.84))
        let plumes = tgRamp(yp, 0.47, 0.53) * (1 - tgRamp(yp, 0.79, 0.83))
        let dry = tgRamp(yp, 0.56, 0.7)
        let base = g.pampas
        let n = 22
        for k in 0..<n {
            let spread = (Double(k) / Double(n - 1) - 0.5) * 2
            let h = (26 + tgUnit(k, 221) * 22) * u * grown
            let bend = spread * (13 + 8 * tgUnit(k, 222)) * u * grown + (wind * 2.5 + gust * 5 + sin(time * 0.9 + Double(k) * 0.7) * 1.2) * u * grown
            let b = base + Vec2(spread * 5 * u, tgUnit(k, 223) * 3 * u)
            let mid = b + Vec2(bend * 0.35, -h * 0.6)
            let tip = b + Vec2(bend, -h + abs(spread) * h * 0.25)
            let ink: UInt8 = dry > tgUnit(k, 224) ? TG.straw : (k % 2 == 0 ? TG.leaf1 : TG.leaf2)
            f.line(b, mid, ink); f.line(mid, tip, ink)
            f.line(b + Vec2(1, 0), mid + Vec2(1, 0), TG.leaf0)
            if plumes > 0.2, k % 3 == 0 {
                // A plume: a feathery spindle at the tip.
                let stem = tip + Vec2(bend * 0.12, -9 * u * plumes)
                f.line(tip, stem, TG.straw)
                for s in 0..<Int(8 * u * plumes) {
                    let q = Vec2.lerp(tip, stem, Double(s) / max(1, 8 * u * plumes))
                    let w = Int((1.5 * u * sin(.pi * Double(s) / max(1, 8 * u * plumes))).rounded())
                    for dx in -w...w { f.plot(Int(q.x) + dx, Int(q.y), (dx + s) % 2 == 0 ? TG.straw : TG.gravel2) }
                }
            }
        }
    }

    /// Yukitsuri: a pole above the pine and straw ropes down to every bough, against the weight of snow.
    func drawYukitsuri(_ f: TGFrame, yp: Double) {
        let up = yp > 0.5 ? tgRamp(yp, 0.735, 0.75) : 1 - tgRamp(yp, 0.0, 0.012)
        let down = yp > 0.5 ? 1 - tgRamp(yp, 0.985, 0.998) : 0
        guard yp > 0.5 ? up * down > 0.5 : false else { return }
        let g = geo
        let top = g.p(Self.pineTop.0, Self.pineTop.1 - 0.045, .pine)
        f.line(top, g.p(Self.pineTop.0, Self.pineTop.1 + 0.05, .pine), TG.wood1)
        for p in Self.pinePads {
            for k in 0..<4 {
                let s = k == 0 ? -0.85 : (k == 1 ? -0.3 : (k == 2 ? 0.3 : 0.85))
                let end = Vec2(g.x(p.0 + s * p.2, .pine), g.y(p.1, .pine) - (1 - abs(s)) * g.h(p.3) * 0.5)
                let d = end - top
                let steps = max(1, Int(max(abs(d.x), abs(d.y))))
                for k in 0...steps where k % 3 != 2 {
                    let q = top + d * (Double(k) / Double(steps))
                    f.plot(Int(q.x), Int(q.y), TG.straw)
                }
            }
        }
        f.plot(Int(top.x), Int(top.y) - 1, TG.straw); f.plot(Int(top.x) - 1, Int(top.y), TG.straw); f.plot(Int(top.x) + 1, Int(top.y), TG.straw)
    }
}
