import Foundation

// The overcast's own light. A snowy night under cloud is not black: the cloud gives back the light of the
// snow below it, palest toward the horizon, in soft patches that drift with the cloud. The stand stands
// dark against it — tier on tier, trunk and all — which is what makes the pines read as pines while the
// moon is hidden, which is most of the time. As the sky breaks, the glow stays only in the cloud that is
// left and the gaps go dark and starry. It is dots of the scene's slid grain, fixed to the sky: every dot
// comes and goes with the grain's turn, and the patches drift on, so nothing in it stays lit (rail 8).

extension SnowPines {
    final class SkyGlow {
        /// The glow is worked out at the corners of cells this many pixels across, and blended between.
        static let cell = 16
        let width: Int, height: Int
        let cols: Int, rows: Int
        /// The lowest row (land y) the sky shows in anywhere: below it the land covers it.
        let bottom: Int
        /// Per canvas row, how much the glow gathers toward the horizon (0…1).
        let fall: [Float]
        /// This frame's glow at each cell corner.
        let grid: UnsafeMutableBufferPointer<Float>

        init(size: PixelSize, land: Land) {
            width = size.width
            height = size.height
            cols = size.width / SkyGlow.cell + 2
            rows = size.height / SkyGlow.cell + 2
            bottom = land.top.max() ?? size.height
            let h = Double(size.height)
            let horizon = 0.66 * h
            fall = (0..<(size.height + SkyGlow.cell)).map { y in
                let up = max(0, horizon - Double(y)) / h
                return Float(0.08 + 0.92 * exp(-up / 0.26))
            }
            grid = .allocate(capacity: cols * rows)
            grid.initialize(repeating: 0)
        }

        deinit { grid.deallocate() }

        /// Lights the sky's dots over what is already drawn (it only ever adds light). `strength` is the
        /// overcast's light at the horizon; the cloud's cover (and its own finer texture) shapes it.
        func draw(into canvas: Canvas, strength: Float, clouds: CloudField, clearness: Double, shiftY: Int,
                  thresholds: UnsafeMutableBufferPointer<Float>, phase: Float) {
            guard strength > 0.004 else { return }
            let w = width
            let last = min(height, bottom + shiftY + 1)
            guard last > 0 else { return }
            let c = SkyGlow.cell
            // Only the corners above the land are needed (one row below the last sky row, to blend toward).
            let used = min(rows, (last - 1) / c + 2)
            var vmax: Float = 0
            for gy in 0..<used {
                let y = Double(gy * c)
                let f = fall[min(gy * c, fall.count - 1)] * strength
                for gx in 0..<cols {
                    let x = Double(gx * c)
                    let cover = Float(clouds.cover(x, y, clearness: clearness))
                    var v: Float = 0
                    if cover > 0.01 {
                        let n = Float(clouds.texture(x, y))
                        v = f * cover * (0.4 + 1.1 * n * n)
                    }
                    grid[gy * cols + gx] = v
                    vmax = max(vmax, v)
                }
            }
            guard vmax > 0.002 else { return }

            let n = Grain.side * Grain.side
            let p = phase
            let px = canvas.pixels.baseAddress!
            let thr = thresholds.baseAddress!
            let g = grid.baseAddress!
            let inv = 1 / Float(c)
            let per = Grain.side / c
            Grain.order.withUnsafeBufferPointer { order in
                for ty in stride(from: 0, to: last, by: Grain.side) {
                    for tx in stride(from: 0, to: w, by: Grain.side) {
                        // The brightest glow over this tile of the grain: only its pixels whose slid
                        // threshold is under it can light — two runs of the ranked order (the slide wraps).
                        var top: Float = 0
                        for gy in (ty / c)...min(used - 1, ty / c + per) {
                            for gx in (tx / c)...min(cols - 1, tx / c + per) { top = max(top, g[gy * cols + gx]) }
                        }
                        guard top > 0 else { continue }
                        let hi1 = clamp(Int(((top - p) * Float(n)).rounded(.up)) + 1, 0, n)
                        let lo2 = max(hi1, clamp(Int(((1 - p) * Float(n)).rounded(.down)) - 1, 0, n))
                        let hi2 = clamp(Int(((1 - p + top) * Float(n)).rounded(.up)) + 1, 0, n)
                        for run in 0..<2 {
                            let a = run == 0 ? 0 : lo2, b = run == 0 ? hi1 : hi2
                            guard a < b else { continue }
                            for r in a..<b {
                                let i = Int(order[r])
                                let x = tx + (i & Grain.mask), y = ty + (i >> 6)
                                guard x < w, y < last else { continue }
                                let t = thr[i]
                                let cx = x / c, cy = y / c
                                let ux = Float(x - cx * c) * inv, uy = Float(y - cy * c) * inv
                                let k = cy * cols + cx
                                let up = g[k] + (g[k + 1] - g[k]) * ux
                                let down = g[k + cols] + (g[k + cols + 1] - g[k + cols]) * ux
                                if up + (down - up) * uy > t { px[y * w + x] = 1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
