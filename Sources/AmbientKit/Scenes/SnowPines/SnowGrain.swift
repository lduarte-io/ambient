import Foundation

// The grain every lit pixel of the snow is decided against: one 64×64 tile of blue-noise thresholds,
// fully ranked (each pixel's rank is the order it lights in as the light rises), so whatever fraction is
// lit is evenly spread — sparse dots far apart, never a grid. The scene slides every threshold on with
// the clock (`slid`), so each pixel's turn to light comes round once a cycle: a lightly lit stretch of
// snow glitters slowly and no grain of it stays lit (rail 8).

extension SnowPines {
    enum Grain {
        static let side = 64
        static let mask = 63
        /// Seconds for the grain to turn over once.
        static let cycle = 150.0
        static let tile: [Float] = build()
        /// The tile's pixels in the order they light as the light rises (rank → index), so a pass that
        /// lights only a few per cent of a wide area can visit just the pixels that could light.
        static let order: [UInt16] = {
            var o = [UInt16](repeating: 0, count: side * side)
            for (i, t) in tile.enumerated() { o[clamp(Int(t * Float(side * side)), 0, side * side - 1)] = UInt16(i) }
            return o
        }()

        /// Void-and-cluster ranking: each next pixel is the one farthest from everything ranked before it
        /// (lowest energy under a Gaussian kernel, wrapped at the tile's edges).
        static func build() -> [Float] {
            let n = side, count = n * n, reach = 8
            let span = 2 * reach + 1
            var kernel = [Double](repeating: 0, count: span * span)
            for dy in -reach...reach {
                for dx in -reach...reach {
                    let d2 = Double(dx * dx + dy * dy)
                    kernel[(dy + reach) * span + dx + reach] = exp(-d2 / 4.2) + 0.05 * exp(-d2 / 36)
                }
            }
            var energy = [Double](repeating: 0, count: count)
            for i in 0..<count { energy[i] = Noise.hash(i, 57, 0x5A0F_9E11) * 1e-6 }
            var out = [Float](repeating: 0, count: count)
            energy.withUnsafeMutableBufferPointer { e in
                kernel.withUnsafeBufferPointer { k in
                    out.withUnsafeMutableBufferPointer { o in
                        for rank in 0..<count {
                            var best = 0
                            var bestE = Double.infinity
                            for i in 0..<count where e[i] < bestE {
                                bestE = e[i]
                                best = i
                            }
                            o[best] = (Float(rank) + 0.5) / Float(count)
                            e[best] = .infinity
                            let bx = best % n, by = best / n
                            for dy in -reach...reach {
                                let row = ((by + dy) & (n - 1)) * n
                                let krow = (dy + reach) * span + reach
                                for dx in -reach...reach { e[row + ((bx + dx) & (n - 1))] += k[krow + dx] }
                            }
                        }
                    }
                }
            }
            return out
        }

        /// The tile slid on by `phase` (0…1): every threshold rises by it and wraps.
        static func slid(_ phase: Float, into out: UnsafeMutableBufferPointer<Float>) {
            tile.withUnsafeBufferPointer { t in
                for i in 0..<(side * side) {
                    var v = t[i] + phase
                    if v >= 1 { v -= 1 }
                    out[i] = v
                }
            }
        }
    }
}
