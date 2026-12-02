import Foundation

// The pines. Each is a spire of drooping tiers, dark against the snow, picked out by the snow lying on its
// boughs. Every tier is two boughs, one either side, and each bough carries its own load: snow builds on
// it while it falls, the bough bends under it, and when it can hold no more — or a gust catches it, or a
// lump from the bough above lands on it — it lets go: the snow slides off in a small cascade of lumps and
// powder, and the bough springs back up and bobs. Lumps that land on a lower bough add to it, and may set
// it off in turn.

extension SnowPines {
    /// One tier of boughs, in rows below the tree's tip and pixels out from its trunk.
    struct Tier {
        /// Where the tier's boughs leave the trunk.
        let top: Double
        /// Where its drooping tips hang.
        let bottom: Double
        /// How far out the tips reach.
        let width: Double
        /// How far the underside rises from the tips back to the trunk.
        let under: Double
        /// How far the bough bends under a full load (at its tip, pixels).
        let maxSag: Double
        /// How deep a full load lies on it (pixels).
        let depth: Double
    }

    /// Snow lying across a bough's face, out on its twigs: where along the bough (0 trunk … 1 tip), how far
    /// either side, and how far down the face.
    struct Clump {
        let u: Double
        let half: Double
        let down: Double
    }

    struct Bough {
        /// 0…1+: how much snow lies on it.
        var load: Double
        /// The load it lets go at.
        var capacity: Double
        /// How far its tip is bent down (pixels; negative while it springs up past rest), and how fast.
        var sag = 0.0
        var sagV = 0.0
        var sinceShed = 99.0
        /// Seconds until a shed already set off happens (a lump landed, it is past its capacity); < 0 none.
        var pending = -1.0
        /// How much of the falling snow reaches it (the top of the tree catches the most).
        let exposure: Double
        let clumps: [Clump]
        let seed: UInt64
    }

    /// Shapes along a bough, indexed by u = distance from the trunk over the tier's reach, in 64ths.
    enum BoughShape {
        static let steps = 64
        /// The upper surface's fall from where it leaves the trunk to the tip (0…1).
        static let upper: [Double] = (0...steps).map { pow(Double($0) / Double(steps), 0.72) }
        /// The underside's rise toward the trunk (0 at the tip … 1 at the trunk).
        static let under: [Double] = (0...steps).map { pow(1 - Double($0) / Double(steps), 1.5) }
        /// How much of the bend reaches this far out.
        static let bend: [Double] = (0...steps).map { let u = Double($0) / Double(steps); return u * sqrt(u) }
        /// How deep the snow lies along the bough: thin at the trunk, deepest two-thirds out, a lump at the tip.
        static let snow: [Double] = (0...steps).map {
            let u = Double($0) / Double(steps)
            return 0.3 + 0.7 * sin(.pi * (0.08 + 0.84 * u))
        }
        /// One pillow's profile across its span: round on top, a notch at either end.
        static let mound: [Double] = (0...steps).map { sin(.pi * Double($0) / Double(steps)).squareRoot() }
        @inline(__always) static func index(_ u: Double) -> Int { clamp(Int(u * Double(steps) + 0.5), 0, steps) }
    }

    final class Pine {
        let x: Double
        let foot: Double
        let height: Double
        /// 0 the nearest … 1 the farthest.
        let z: Double
        let tiers: [Tier]
        var boughs: [Bough]
        /// The top's sideways lean in the wind (pixels), and how fast it is moving.
        var sway = 0.0
        var swayV = 0.0
        let trunkHalf: Double
        /// How far apart the pillows of snow along a bough are (pixels).
        let pillowSpan: Double
        let seed: UInt64

        init(x: Double, foot: Double, height: Double, half: Double, z: Double, unit: Double, rng: inout SplitMix64) {
            self.x = x
            self.foot = foot
            self.height = height
            self.z = z
            seed = rng.next()
            trunkHalf = max(0.5, height * 0.012)
            pillowSpan = max(4, 6.5 * unit)
            let n = clamp(Int((height / (22 * unit)).rounded()), 3, 10)
            var tiers: [Tier] = []
            var boughs: [Bough] = []
            // The lowest tier's tips hang a little above the foot, leaving a stub of trunk.
            let skirt = height * rng.range(0.86, 0.93)
            var lastBottom = 0.0
            for k in 0..<n {
                let f = Double(k + 1) / Double(n)
                let bottom = skirt * pow(f, 0.92) * rng.range(0.97, 1.03)
                let span = bottom - lastBottom
                let width = max(1.5, half * pow(bottom / skirt, 0.95) * rng.range(0.82, 1.08))
                // The boughs reach out more than they fall, so each tier is a shelf the snow can lie on.
                let top = k == 0 ? 0 : bottom - clamp(width * rng.range(0.55, 0.68), span * 1.05, span * 1.5)
                let tierH = bottom - top
                tiers.append(Tier(top: top, bottom: bottom, width: width, under: tierH * rng.range(0.2, 0.3),
                                  maxSag: clamp(width * 0.11, 0.7, 4.2),
                                  depth: max(2.4, min(6.5, 1.8 + width * 0.12)) * max(0.65, unit)))
                for _ in 0..<2 {
                    var clumps: [Clump] = []
                    if width > 4 * unit {
                        let count = width > 14 * unit ? rng.int(2, 3) : 1
                        for _ in 0..<count {
                            clumps.append(Clump(u: rng.range(0.45, 0.92), half: rng.range(0.07, 0.15), down: rng.range(0.6, 0.85)))
                        }
                    }
                    let exposure = (k == 0 ? 1.0 : 0.62 + 0.38 * pow(1 - f, 0.6)) * rng.range(0.8, 1.15)
                    boughs.append(Bough(load: 0, capacity: rng.range(0.72, 1.0), exposure: exposure,
                                        clumps: clumps, seed: rng.next()))
                }
                lastBottom = bottom
            }
            self.tiers = tiers
            self.boughs = boughs
        }

        var tip: Double { foot - height }

        /// The tier's sideways shift with the tree's lean: the top moves most.
        @inline(__always) func swayAt(_ k: Int) -> Double {
            let f = 1 - tiers[k].bottom / height
            return sway * f * f
        }

        /// The half-width of the tree's outline `h` pixels up from its foot (for its shadow).
        func halfWidth(up h: Double) -> Double {
            let below = height - h
            guard below >= 0 else { return 0 }
            var hw = below < tiers.last!.bottom ? 0 : trunkHalf
            for t in tiers where below >= t.top && below <= t.bottom + 0.5 {
                let f = (below - t.top) / max(1, t.bottom - t.top)
                hw = max(hw, t.width * (0.25 + 0.75 * f))
            }
            return hw
        }

        /// The top of the snow on a bough at `u` (0…1), in land coordinates, and how deep it lies there.
        func snowLine(bough j: Int, u: Double) -> (x: Double, y: Double, depth: Double) {
            let k = j / 2, side: Double = j % 2 == 0 ? -1 : 1
            let t = tiers[k], b = boughs[j]
            let i = BoughShape.index(u)
            let yUp = tip + t.top + (t.bottom - t.top) * BoughShape.upper[i] + b.sag * BoughShape.bend[i]
            let depth = Pine.lying(b.load) * t.depth * BoughShape.snow[i] * pillow(u * t.width, j)
            return (x + swayAt(k) + side * u * t.width, yUp - depth, depth)
        }

        /// Snow lies in pillows along a bough, not an even line: rounded mounds of their own sizes with a
        /// notch between each and the next, 0.3…1.4 of its depth, `d` pixels out.
        @inline(__always) func pillow(_ d: Double, _ j: Int) -> Double {
            let p = d / pillowSpan + Double(j) * 0.37
            let i = p.rounded(.down)
            let size = 0.6 + 0.6 * Noise.hash(Int(i), j, seed)
            return 0.3 + 0.95 * size * BoughShape.mound[min(BoughShape.steps, Int((p - i) * Double(BoughShape.steps)))]
        }

        /// How deep a load lies, as a share of a full one: even a light load shows as a pillow.
        @inline(__always) static func lying(_ load: Double) -> Double { pow(max(0, load), 0.6) }

        // MARK: Drawing

        /// Draws the tree: each tier from the bottom up, so a tier's dark skirt covers the inner part of the
        /// one below it and only the snow on its open shoulders shows. `snowTop` and `snowIn` are how
        /// brightly the top of the snow and the snow under it are lit, per side (left, right); `tierLight`
        /// is the light passing over each tier (the cloud's patches drifting across the stand).
        func draw(into canvas: Canvas, shift: (x: Int, y: Int), thresholds: UnsafeMutableBufferPointer<Float>,
                  snowTop: (Float, Float), snowIn: (Float, Float), tierLight: UnsafeMutableBufferPointer<Float>) {
            let w = canvas.width, h = canvas.height
            let px = canvas.pixels.baseAddress!
            let thr = thresholds.baseAddress!
            let gm = Grain.mask
            let sx = Double(shift.x), sy = Double(shift.y)
            let tipY = tip + sy
            @inline(__always) func put(_ x: Int, _ y: Int, _ v: Float) {
                let t = thr[((y - shift.y) & gm) << 6 | ((x - shift.x) & gm)]
                px[y * w + x] = v > t ? 1 : 0
            }

            // The trunk below the lowest tier, and a little snow banked round its foot.
            let last = tiers[tiers.count - 1]
            let tx = x + sx + swayAt(tiers.count - 1) * 0.3
            let trunkTop = Int((tipY + last.bottom - last.under * 0.6).rounded())
            let footY = Int((foot + sy).rounded())
            let ta = max(0, ifloor(tx - trunkHalf + 0.5)), tb = min(w - 1, max(ifloor(tx - trunkHalf + 0.5), ifloor(tx + trunkHalf - 0.5)))
            let ya = max(0, trunkTop), yb = min(h - 1, footY)
            if ta <= tb, ya <= yb {
                for y in ya...yb {
                    for x in ta...tb { px[y * w + x] = 0 }
                }
            }

            for k in stride(from: tiers.count - 1, through: 0, by: -1) {
                let t = tiers[k]
                let cx = x + sx + swayAt(k)
                let left = boughs[2 * k], right = boughs[2 * k + 1]
                let lyingL = Pine.lying(left.load), lyingR = Pine.lying(right.load)
                let tl = tierLight[k]
                let topL = snowTop.0 * tl, topR = snowTop.1 * tl, inL = snowIn.0 * tl, inR = snowIn.1 * tl
                let x0 = max(0, ifloor(cx - t.width - 1)), x1 = min(w - 1, ifloor(cx + t.width + 1))
                guard x0 <= x1 else { continue }
                let topRow = tipY + t.top, fall = t.bottom - t.top
                for col in x0...x1 {
                    let dc = Double(col) + 0.5 - cx
                    let isLeft = dc < 0
                    let d = abs(dc)
                    guard d <= t.width + 0.5 else { continue }
                    let u = min(1, d / t.width)
                    let i = BoughShape.index(u)
                    let b = isLeft ? left : right
                    let lying = isLeft ? lyingL : lyingR
                    let bend = b.sag * BoughShape.bend[i]
                    let yUp = topRow + fall * BoughShape.upper[i] + bend
                    // The underside, ragged where the twigs end.
                    let ragged = Noise.hash(Int(d), k * 2 + (isLeft ? 0 : 1), seed) * 1.4
                    let yDn = tipY + t.bottom + 0.6 - t.under * BoughShape.under[i] + bend + ragged * u
                    let r0 = max(0, Int((yUp - 0.5).rounded(.up))), r1 = min(h - 1, Int((yDn - 0.5).rounded(.down)))
                    if r0 <= r1 {
                        for r in r0...r1 { px[r * w + col] = 0 }
                    }
                    // The snow on top of the bough.
                    let lt = isLeft ? topL : topR, li = isLeft ? inL : inR
                    let depth = lying * t.depth * BoughShape.snow[i] * pillow(d, 2 * k + (isLeft ? 0 : 1))
                    if depth > 0.35 {
                        let s0 = max(0, Int((yUp - depth - 0.5).rounded(.up))), s1 = min(h - 1, Int((yUp + 0.1).rounded(.down)))
                        if s0 <= s1 {
                            for r in s0...s1 { put(col, r, r == s0 ? lt : r == s0 + 1 ? lt * 0.92 : li) }
                        }
                    }
                    // Snow lying out on the twigs across the bough's face.
                    for c in b.clumps {
                        let off = (u - c.u) / c.half
                        guard abs(off) < 1 else { continue }
                        let face = yUp + (yDn - yUp) * c.down + off * off * 1.2
                        let cd = lying * t.depth * 0.75 * (1 - off * off)
                        guard cd > 0.4 else { continue }
                        let s0 = max(0, Int((face - cd - 0.5).rounded(.up))), s1 = min(h - 1, Int((face - 0.5).rounded(.down)))
                        if s0 <= s1 {
                            for r in s0...s1 { put(col, r, r == s0 ? lt * 0.85 : li * 0.8) }
                        }
                    }
                }
            }
            // The leader at the very top, and the snow caught on it.
            let lx = Int((x + sx + sway).rounded(.down)), ly = Int((tipY - 0.5).rounded())
            if lx >= 0, lx < w {
                let a = max(0, ly - 2), b = min(h - 1, ly)
                if a <= b { for y in a...b { px[y * w + lx] = 0 } }
                if boughs[0].load + boughs[1].load > 0.6, ly - 3 >= 0, ly - 3 < h { put(lx, ly - 3, snowTop.0 * tierLight[0] * 0.9) }
            }
        }
    }

    /// A lump of snow falling off a bough.
    struct Lump {
        var x: Double, y: Double
        var vx: Double, vy: Double
        var mass: Double
        /// Its pine (by draw order), and the lowest tier it has passed.
        var pine: Int
        var tier: Int
        var size: Int
    }

    /// A speck of powder, smoke or spindrift: it drifts, and is gone at the end of its life.
    struct Puff {
        var x: Float, y: Float
        var vx: Float, vy: Float
        var age: Float
        var life: Float
        /// Drawn with this pine (by draw order); `-1` in front of everything, `-2` the cabin's smoke.
        var group: Int16
        /// How much the wind carries it (smoke and powder less than spindrift).
        var carry: Float
    }
}
