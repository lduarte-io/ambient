import Foundation

// What stands on the skyline, cut black out of the glow: a village church with a tower and spire at one
// end of the view, a barn and its silo at the other, and between them a line of telegraph poles walking
// away along a lane to the horizon — each pole a post and a crossarm, smaller and closer together as they
// go, two thin wires dipping between them — until the hills or the copse hide the farthest. Nothing here
// is lit, so nothing here can burn in; it reads because the glow is densest just above the land.
//
// None of it is land to the flock: the roost (the copse) and the lines the starlings sit on are the
// scene's own, untouched; this is only the picture behind them (`DuskSky.landTop` is unchanged, so the
// birds fly and settle exactly as before).

struct Horizon {
    /// Canvas pixel indices cut black after the glow is laid.
    private(set) var cut: [Int32] = []
    let width: Int, height: Int

    /// `hill`: the bare ground line per column (no trees); `land`: the first land row per column.
    /// `ends`: the columns where the flock's own stretch of land begins and ends; the church and the barn
    /// stand outside it, on the bare ground.
    init(width: Int, height: Int, unit u: Double, hill: [Double], land: [Int], ends: (Int, Int),
         rng: inout SplitMix64) {
        self.width = width
        self.height = height
        let w = Double(width)
        // The church stands to one side, the barn and the poles to the other.
        let flip = rng.chance(0.5)
        @inline(__always) func fx(_ x: Double) -> Double { flip ? w - 1 - x : x }
        let dir: Double = flip ? -1 : 1

        var mask = [Bool](repeating: false, count: width * height)
        func column(_ x: Int, from top: Int) {
            guard x >= 0, x < width else { return }
            let bottom = min(height - 1, land[x])
            guard top <= bottom else { return }
            for y in max(0, top)...bottom { mask[y * width + x] = true }
        }
        func dot(_ x: Int, _ y: Int) {
            guard x >= 0, x < width, y >= 0, y < height, y < land[x] else { return }
            mask[y * width + x] = true
        }
        func ground(_ x: Double) -> Double { hill[clamp(Int(x), 0, width - 1)] }

        // The church: a square tower with corner pinnacles and a spire, the nave running off it under
        // its ridge, a lower chancel at the far end.
        // Each end's width (the same both sides): the church fills one, the barn the other.
        let end = Double(max(8, min(ends.0, width - 1 - ends.1)))
        let cx = fx(end * rng.range(0.26, 0.32))
        let base = ground(cx) + 2
        let towerHalf = max(2.2, 3.4 * u)
        let towerTop = base - 24 * u
        let spire = 19 * u
        for x in Int((cx - towerHalf).rounded(.down))...Int((cx + towerHalf).rounded(.up)) {
            let d = abs(Double(x) - cx)
            guard d <= towerHalf + 0.01 else { continue }
            var top = towerTop - spire * max(0, 1 - d / towerHalf)
            if d > towerHalf - 1 { top = min(top, towerTop - max(2, 2.2 * u)) }   // pinnacles
            column(x, from: Int(top.rounded()))
        }
        let naveFrom = cx + dir * towerHalf, naveLen = 19 * u
        let ridge = base - 13 * u
        for k in 0...Int(naveLen + 9 * u) {
            let x = naveFrom + dir * Double(k)
            let along = Double(k)
            var top: Double
            if along <= naveLen - 4 * u {
                top = ridge
            } else if along <= naveLen {
                top = ridge + (along - (naveLen - 4 * u)) * 1.1          // the gable's slope
            } else {
                top = base - 6.5 * u                                       // the chancel, lower
                if along > naveLen + 7 * u { top += (along - naveLen - 7 * u) * 1.2 }
            }
            column(Int(x.rounded()), from: Int(max(top, ridge).rounded()))
        }

        // The barn, end on (a house shape with a little cupola on the ridge), and its silo.
        let bx = fx(w - 1 - end * rng.range(0.42, 0.5))
        let barnBase = ground(bx) + 2
        let barnHalf = 10.5 * u, wall = 10 * u, apex = 20 * u
        for k in Int(-barnHalf)...Int(barnHalf) {
            let d = abs(Double(k))
            var top = barnBase - wall - (apex - wall) * (1 - d / barnHalf)
            if d <= max(0.6, 1.0 * u) { top -= 2.4 * u }                     // the cupola
            column(Int((bx + Double(k)).rounded()), from: Int(top.rounded()))
        }
        let sx = bx + dir * (barnHalf + 4.5 * u), siloHalf = max(1.6, 2.6 * u)
        let siloTop = ground(sx) + 2 - 19 * u
        for k in Int(-siloHalf.rounded(.up))...Int(siloHalf.rounded(.up)) {
            let d = abs(Double(k)) / siloHalf
            guard d <= 1 else { continue }
            let dome = siloHalf * (1 - (1 - d * d).squareRoot())
            column(Int((sx + Double(k)).rounded()), from: Int((siloTop + dome).rounded()))
        }

        // The poles: from near the barn's edge of the view toward a vanishing point on the skyline.
        let nearX = fx(w - 1 - end * rng.range(0.9, 1.0))
        let vanishX = fx(w * rng.range(0.42, 0.55))
        let vanishY = ground(vanishX) - 1
        let nearTop = vanishY - 19 * u
        var arms: [(x: Double, y: Double, half: Double)] = []
        var k = 0
        while true {
            let r = 1 / (1 + 0.55 * Double(k))
            let x = vanishX + (nearX - vanishX) * r
            let top = vanishY - (vanishY - nearTop) * r
            let tall = vanishY - top
            if tall < 2.5 { break }
            let half = max(1, 4.2 * u * r)
            let px = Int(x.rounded())
            column(px, from: Int(top.rounded()))
            if r > 0.5 { column(px + 1, from: Int(top.rounded())) }          // the near ones are thicker
            let armY = top + max(1, 1.4 * u * r)
            for a in Int((x - half).rounded())...Int((x + half).rounded()) { dot(a, Int(armY.rounded())) }
            arms.append((x, armY, half))
            k += 1
        }
        // Two wires along the line, from each crossarm's ends, dipping a little between each pair.
        for j in 0..<max(0, arms.count - 1) {
            let a = arms[j], b = arms[j + 1]
            let sag = max(0.6, 2.2 * u * (a.half / (4.2 * u)))
            for side in [-1.0, 1.0] {
                let x0 = a.x + side * a.half * 0.8, x1 = b.x + side * b.half * 0.8
                let lo = Int(min(x0, x1).rounded()), hi = Int(max(x0, x1).rounded())
                guard hi > lo else { continue }
                for x in lo...hi {
                    let t = (Double(x) - x0) / (x1 - x0)
                    let y = a.y + (b.y - a.y) * t + sag * 4 * t * (1 - t)
                    dot(x, Int(y.rounded()))
                }
            }
        }

        var out: [Int32] = []
        for i in 0..<mask.count where mask[i] { out.append(Int32(i)) }
        cut = out
    }

    func draw(into p: UnsafeMutablePointer<Float>) {
        for i in cut { p[Int(i)] = 0 }
    }
}
