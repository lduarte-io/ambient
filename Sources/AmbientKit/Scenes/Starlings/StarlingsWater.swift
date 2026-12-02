import Foundation

// What moves in the land every frame: the water (the sky's mirror, row by row, each row slid sideways
// by the ripples and now and then broken to a row further up the sky), the glints and dark dashes that
// ride it, the mist lying in the low ground, the feathery heads along the reed bed and the near reeds
// swaying in front of everything.

extension Starlings {
    func drawWater(into out: UnsafeMutablePointer<UInt32>) {
        let t = time
        let waterY = land.waterY
        let span = Double(max(1, H - waterY))
        let blow = 0.6 + 0.9 * abs(wind)
        let scale = max(1, unit)
        land.runs.withUnsafeBufferPointer { runs in
            for y in waterY..<H {
                let depth = Double(y - waterY) / span
                let fy = Double(y)
                let amp = (0.45 + 2.4 * depth) * blow * scale
                let dx = Int((amp * (0.6 * sin(fy * 0.83 + t * 2.1) + 0.4 * sin(fy * 0.31 - t * 1.3))).rounded())
                rowDX[y] = dx
                // A broken row: the ripple's far face shows the sky a little further up.
                let wob = sin(fy * 0.57 - t * 1.7 + 1.3 * sin(fy * 0.11 + t * 0.4))
                let row = max(0, land.mirrorSrc[y] - (wob > 0.7 ? 1 + Int(3 * depth) : 0))
                let src = mirror + row * W
                let dst = out + y * W
                var k = Int(land.runIndex[y])
                let end = Int(land.runIndex[y + 1])
                while k < end {
                    let x0 = Int(runs[k]), x1 = Int(runs[k + 1])
                    k += 2
                    let a = max(x0, -dx), b = min(x1, W - dx)
                    var x = x0
                    while x < a { dst[x] = src[0]; x += 1 }
                    while x < b { dst[x] = src[x + dx]; x += 1 }
                    while x < x1 { dst[x] = src[W - 1]; x += 1 }
                }
            }
        }

        // Glints and dark dashes riding the ripples: the water is never a still sheet.
        let mat = land.mat
        let lightInk = palette[.horizon].mixed(palette[.sun], 0.3).packed
        let darkInk = palette[.water].mixed(.black, 0.45).packed
        let count = max(40, W * 2 / 3)
        let rowsOfWater = H - waterY
        for k in 0..<count {
            let hsh = starlingHash(k, 91)
            let life = sin(t * (0.5 + Double(hsh & 7) * 0.12) + Double(k) * 1.7)
            guard life > 0.15 else { continue }
            let fr = Double((hsh >> 4) & 0xFFF) / 4096
            let y = waterY + min(rowsOfWater - 1, Int(fr * fr * Double(rowsOfWater)) + 1)
            let depth = Double(y - waterY) / span
            let x0 = (Int((hsh >> 16) & 0x3FF) * W / 1024 + Int(t * (2 + 6 * depth) * wind) + rowDX[y]) % W
            let len = 2 + Int(depth * 7 * life)
            let ink = (hsh >> 27) & 1 == 0 ? lightInk : darkInk
            let a: UInt32 = (hsh >> 27) & 1 == 0 ? 120 : 90
            let row = y * W
            for x in x0..<(x0 + len) {
                let xx = x < 0 ? x + W : (x >= W ? x - W : x)
                guard xx >= 0, xx < W, mat[row + xx] == StarlingsLand.M.water else { continue }
                out[row + xx] = starlingMix(out[row + xx], ink, a)
            }
        }

        // The sun's path on the water, or the moon's: a scatter of glints under it, widening toward us.
        let path: Vec2? = sky.sunShown && sky.sun.y > 0.3 * Double(waterY) ? sky.sun : (sky.moonShown ? sky.moon : nil)
        if let path {
            let ink = sky.sunShown && sky.sun.y > 0.3 * Double(waterY) ? palette[.sun].packed : RGB(hex: 0xD8DCE8).packed
            let n = max(30, W / 4)
            for k in 0..<n {
                let hsh = starlingHash(k, 733)
                guard sin(t * (2 + Double(hsh & 7) * 0.4) + Double(k) * 2.1) > -0.2 else { continue }
                let fr = Double((hsh >> 4) & 0xFFF) / 4096
                let y = waterY + 1 + Int(fr * Double(rowsOfWater - 2))
                let depth = Double(y - waterY) / span
                let spread = (Double((hsh >> 16) & 0xFF) + Double((hsh >> 24) & 0xFF) - 255) / 255
                let x = Int(path.x + spread * (5 + 60 * depth) * unit) + rowDX[y]
                let len = 1 + Int(depth * 5)
                let row = y * W
                for xx in x..<(x + len) where xx >= 0 && xx < W && mat[row + xx] == StarlingsLand.M.water {
                    out[row + xx] = starlingMix(out[row + xx], ink, 150)
                }
            }
        }

        // The fence posts' reflections, wobbling.
        let postInk = palette[.reedDark].mixed(.black, 0.2).packed
        for post in land.posts {
            for k in 1...max(1, post.tall * 3 / 4) {
                let y = post.y + k
                guard y < H else { break }
                let x = post.x + rowDX[y]
                guard x >= 0, x < W, mat[y * W + x] == StarlingsLand.M.water, (k + Int(t * 5)) % 4 != 0 else { continue }
                out[y * W + x] = starlingMix(out[y * W + x], postInk, 150)
            }
        }
    }

    /// Mist lying over the far shore and along the top of the reed bed: soft drifting patches, thick at dawn.
    func drawMist(into out: UnsafeMutablePointer<UInt32>) {
        let amount = min(1.6, palette.mist + Float(fog) * 1.3)
        guard amount > 0.04 else { return }
        let ink = palette[.mist].packed
        let drift = time * (1.5 + 3 * wind) * unit
        mistBand(into: out, centre: land.waterY - Int(1.5 * unit), half: Int(7 * unit), amount: amount, ink: ink, drift: drift, seed: windSeed &+ 5)
        mistBand(into: out, centre: land.poolEnd + Int(2 * unit), half: Int(6 * unit), amount: amount * 0.7, ink: ink, drift: drift * 1.6, seed: windSeed &+ 6)
        if fog > 0.05 {
            // A fog morning: the whole low ground, and up into the sky.
            mistBand(into: out, centre: land.waterY - Int(10 * unit), half: Int(34 * unit), amount: Float(fog) * 1.1, ink: ink, drift: drift * 0.7, seed: windSeed &+ 7)
            mistBand(into: out, centre: land.poolEnd + Int(20 * unit), half: Int(40 * unit), amount: Float(fog) * 0.8, ink: ink, drift: drift * 1.3, seed: windSeed &+ 8)
        }
    }

    /// One lying bank of mist: soft drifting patches, wide and low, in three steps of thickness (banded,
    /// never a ramp, and never a dotted row) — thickest along `centre`, thinning above and below it.
    private func mistBand(into out: UnsafeMutablePointer<UInt32>, centre: Int, half: Int, amount: Float, ink: UInt32,
                          drift: Double, seed: UInt64) {
        let half = max(2, half)
        // Noise texels per pixel: patches about sixty pixels long and seven tall (at 280 rows).
        let sx = 16 / (60 * unit), sy = 16 / (7 * unit)
        let oy = Double(seed & 0x7F)
        let steps: (UInt32, UInt32, UInt32) = (44, 86, 124)
        for y in max(0, centre - half)..<min(H, centre + half + 1) {
            let v = Float(y - centre) / Float(half + 1)
            let fall = 1 - v * v
            let dens = amount * fall
            guard dens > 0.12 else { continue }
            let row = out + y * W
            let ny = Double(y) * sy + oy
            // The whole bank drifts as one (each bank at its own pace): rows sliding apart would shear the
            // patches into lines.
            var x = 0
            while x < W {
                let n = mistNoise.sample((Double(x) + drift) * sx, ny)
                let d = dens * (n * 2.1 - 0.62)
                if d > 0.2 {
                    let a = d > 0.62 ? steps.2 : (d > 0.4 ? steps.1 : steps.0)
                    row[x] = starlingMix(row[x], ink, a)
                }
                x += 1
            }
        }
    }

    /// The feathery heads along the top of the reed bed, leaning with the wind.
    func drawHeads(into out: UnsafeMutablePointer<UInt32>) {
        let t = time
        let stemInk = palette[.reedMid].packed
        let headInk = palette[.reedLight].mixed(palette[.mist], 0.18).packed
        for head in land.heads {
            let x = Double(head.x), tall = Double(head.tall)
            let gust = wind * 0.9 + 0.35 * sin(t * 1.6 + x * 0.045 + Double(head.phase))
            let lean = gust * tall * 0.55
            let n = max(2, Int(tall))
            var px = 0, py = 0
            for s in 0...n {
                let f = Double(s) / Double(n)
                px = Int((x + lean * f * f).rounded())
                py = Int(head.y) - s
                guard px >= 0, px < W, py >= 0 else { continue }
                out[py * W + px] = s >= n - 1 ? headInk : stemInk
            }
            let side = gust >= 0 ? 1 : -1
            let hx = px + side
            if hx >= 0, hx < W, py + 1 >= 0, py + 1 < H { out[(py + 1) * W + hx] = headInk }
        }
    }

    /// The near reeds: dark stems rising from the bottom edge, tall at the sides, each with a drooping plume.
    func drawStems(into out: UnsafeMutablePointer<UInt32>) {
        let t = time
        let dark = palette[.reedDark].mixed(.black, 0.35).packed
        let mid = palette[.reedMid].mixed(palette[.reedDark], 0.4).packed
        let plume = palette[.reedLight].mixed(palette[.reedMid], 0.35).packed
        for stem in land.stems {
            let gust = wind * 0.3 + 0.1 * sin(t * 1.25 + stem.phase + stem.x * 0.02) + 0.04 * sin(t * 3.1 + stem.phase * 2)
            let lean = gust * stem.tall
            let n = max(3, Int(stem.tall))
            let ink = stem.light ? mid : dark
            var px = 0, py = 0
            for s in 0...n {
                let f = Double(s) / Double(n)
                px = Int((stem.x + lean * f * f).rounded())
                py = H - 1 - s
                guard px >= 0, px < W, py >= 0 else { continue }
                out[py * W + px] = ink
                // A blade leaving the stem part-way up.
                if s == n / 2 || s == n / 3 {
                    let side = (s == n / 2) == (gust >= 0) ? 1 : -1
                    for k in 1...3 {
                        let bx = px + side * k, by = py - k / 2
                        if bx >= 0, bx < W, by >= 0 { out[by * W + bx] = ink }
                    }
                }
            }
            let side = gust >= 0 ? 1 : -1
            for k in 0..<stem.plume {
                let x = px + side * (k / 2), y = py + k
                guard x >= 0, x < W, y >= 0, y < H else { continue }
                out[y * W + x] = plume
                if k > 0, k < stem.plume - 1, x + side >= 0, x + side < W { out[y * W + x + side] = plume }
            }
        }
    }
}
