import Foundation

// The place: a wide wetland. Far hills with a church tower and a barn on the far shore; a broad pool
// that mirrors the sky; below it the reed bed the starlings roost in, cut by two channels and a small
// pool that mirror the higher sky; bare willows and an alder standing in the reeds; a line of old fence
// posts running out into the water. All of it is a material per pixel, made once from the seed; the
// colours come from the hour (StarlingsPalette). The water and whatever sways are drawn every frame.

final class StarlingsLand {
    enum M {
        static let sky: UInt8 = 0, water: UInt8 = 1, hillFar: UInt8 = 2, hillNear: UInt8 = 3
        static let tower: UInt8 = 4, window: UInt8 = 5, reedDark: UInt8 = 6, reedMid: UInt8 = 7
        static let reedLight: UInt8 = 8, mud: UInt8 = 9, tree: UInt8 = 10, post: UInt8 = 11
        static let count = 12
    }

    struct Head { var x: Int32, y: Int32, tall: Float, phase: Float }
    struct Stem { var x: Double, tall: Double, phase: Double, light: Bool, plume: Int }
    struct Post { var x: Int, y: Int, tall: Int }

    let W: Int, H: Int
    let unit: Double
    /// The far shore: the mirror's axis. Rows above it are sky and hills.
    let waterY: Int
    /// Where the broad pool gives way to the reed bed (the mirror's knee).
    let poolEnd: Int
    let mat: UnsafeMutablePointer<UInt8>
    /// Per row from `waterY` down: the sky row it mirrors.
    private(set) var mirrorSrc: [Int]
    /// The runs of water on each row: `runs[runIndex[y] ..< runIndex[y + 1]]`, as x0, x1 (exclusive) pairs.
    private(set) var runs: [Int32] = []
    private(set) var runIndex: [Int32] = []
    /// Per column: the first row of reed below the pool (`H` where a channel runs to the bottom).
    private(set) var bedTop: [Int]
    private(set) var heads: [Head] = []
    private(set) var stems: [Stem] = []
    private(set) var posts: [Post] = []
    /// Where the church tower's window is.
    private(set) var lampAt = (x: 0, y: 0)

    init(size: PixelSize, unit: Double, seed: UInt64) {
        W = size.width
        H = size.height
        self.unit = unit
        let w = Double(W), h = Double(H)
        waterY = max(4, Int(0.565 * h))
        poolEnd = min(H - 2, max(waterY + 2, Int(0.735 * h)))
        mat = .allocate(capacity: W * H)
        mat.initialize(repeating: M.sky, count: W * H)
        mirrorSrc = [Int](repeating: 0, count: H)
        bedTop = [Int](repeating: H, count: W)
        var r = SplitMix64(seed: seed)
        let s1 = r.next(), s2 = r.next(), s3 = r.next(), s4 = r.next()
        let shift = r.range(0, 1000)
        let ph1 = r.range(0, 6.28), ph2 = r.range(0, 6.28)

        // Far hills, the far shore's trees, and the water under them.
        for x in 0..<W {
            let fx = Double(x) / unit + shift
            let far = Double(waterY) - h * (0.028 + 0.055 * Noise.smooth(fx / 110, seed: s1)
                + 0.012 * Noise.smooth(fx / 19, seed: s1 &+ 1))
            let n = Noise.smooth(fx / 31, seed: s2)
            let trees = pow(max(0, n - 0.38) / 0.62, 1.2) * 9 * unit * (0.6 + 0.4 * Noise.smooth(fx / 3.5, seed: s2 &+ 1))
            let near = Double(waterY) - 1.6 * unit - trees
            for y in 0..<H {
                let m: UInt8
                if y >= waterY { m = M.water }
                else if Double(y) >= near { m = M.hillNear }
                else if Double(y) >= far { m = M.hillFar }
                else { m = M.sky }
                mat[y * W + x] = m
            }
        }

        // The church: a tower with a pyramid cap and a nave; and a barn, further along.
        let base = waterY - Int(1.6 * unit)
        let tx = Int(w * r.range(0.6, 0.72))
        let tw = max(3, Int(3.6 * unit)), th = max(8, Int(15 * unit))
        fill(tx, base - th, tw, th, M.tower)
        let cap = max(2, Int(3.4 * unit))
        for k in 0..<cap {
            let inset = (k * tw) / (2 * cap)
            fill(tx + inset, base - th - cap + k, max(1, tw - 2 * inset), 1, M.tower)
        }
        let nw = max(6, Int(11 * unit)), nh = max(3, Int(5 * unit))
        fill(tx + tw, base - nh, nw, nh, M.tower)
        for k in 0..<max(1, Int(2 * unit)) { fill(tx + tw, base - nh - k - 1, max(1, nw - 2 * k - 1), 1, M.tower) }
        lampAt = (tx + tw / 2, base - th + max(2, th / 3))
        fill(lampAt.x, lampAt.y, 1, max(1, Int(1.5 * unit)), M.window)
        let bx = Int(w * r.range(0.16, 0.3))
        let bw = max(5, Int(9 * unit)), bh = max(2, Int(3.4 * unit))
        fill(bx, base - bh, bw, bh, M.tower)
        for k in 0..<max(1, Int(2.4 * unit)) { fill(bx + k, base - bh - k - 1, max(1, bw - 2 * k), 1, M.tower) }

        // The reed bed, with its channels and its pool.
        let bedBase = 0.72 * h
        for x in 0..<W {
            let fx = Double(x) / unit + shift
            let bedY = h * (0.745 + 0.024 * Noise.wander(fx / 85, seed: s3)) - 2.4 * unit * Noise.smooth(fx / 2.3, seed: s3 &+ 2)
            var top = -1
            for y in max(waterY + 1, Int(bedY))..<H {
                let t = max(0, (Double(y) - bedBase) / (h - bedBase))
                let rag = (Noise.smooth(Double(y) / 2.6 + Double(x) * 0.13, seed: s4) - 0.5) * 3.2 * unit
                let ax = w * (0.45 - 0.17 * t + 0.025 * sin(t * 6 + ph1))
                let aw = unit * (4 + 42 * pow(t, 1.25)) + rag
                let cx = w * (0.8 + 0.1 * t + 0.02 * sin(t * 8 + ph2))
                let cw = unit * (2 + 16 * pow(t, 1.3)) + rag
                let ex = (Double(x) - 0.15 * w) / (0.075 * w), ey = (Double(y) - 0.875 * h) / (0.03 * h)
                let open = abs(Double(x) - ax) < aw || abs(Double(x) - cx) < cw || ex * ex + ey * ey < 1 + rag * 0.05
                guard !open else { top = -1; continue }
                if top < 0 { top = y }
                let d = y - top
                let hsh = starlingHash(x, (y + Int(starlingHash(x, 7) & 7)) / 5)
                let u = Double(hsh & 0xFF) / 255
                let deep = Double(y - Int(bedBase)) / Double(max(1, H - Int(bedBase)))
                var m = M.reedMid
                if u < 0.22 + 0.4 * deep { m = M.reedDark }
                else if (u > 0.78 - 0.1 * deep && Double(d) < 24 * unit) || (d < 2 && u > 0.4) { m = M.reedLight }
                mat[y * W + x] = m
            }
        }
        // A dark waterline under every stand of reed that has water below it.
        for y in waterY..<(H - 1) {
            for x in 0..<W where mat[y * W + x] >= M.reedDark && mat[y * W + x] <= M.reedLight && mat[(y + 1) * W + x] == M.water {
                mat[y * W + x] = M.mud
            }
        }

        // Bare trees standing in the reeds: a willow on the left, an alder on the right, a small one between.
        for x in 0..<W {
            var y = waterY + 1
            while y < H, !(mat[y * W + x] >= M.reedDark && mat[y * W + x] <= M.reedLight) { y += 1 }
            bedTop[x] = y
        }
        func rooted(_ fx: Double) -> Vec2 {
            let x = clamp(Int(fx * w), 0, W - 1)
            var best = x
            for k in -Int(12 * unit)...Int(12 * unit) where x + k >= 0 && x + k < W && bedTop[x + k] < bedTop[best] { best = x + k }
            return Vec2(Double(best), Double(min(H - 1, bedTop[best] + 2)))
        }
        tree(at: rooted(r.range(0.07, 0.15)), tall: 0.15 * h, droop: 0.9, rng: &r)
        tree(at: rooted(r.range(0.87, 0.94)), tall: 0.13 * h, droop: 0.15, rng: &r)
        tree(at: rooted(r.range(0.55, 0.64)), tall: 0.07 * h, droop: 0.5, rng: &r)

        // The old fence: posts running out from the reeds into the pool, the far ones shorter.
        let count = 6
        let px0 = w * r.range(0.55, 0.62)
        for k in 0..<count {
            let f = Double(k) / Double(count - 1)
            let x = Int(px0 + w * 0.03 * Double(k) + r.range(-1, 1) * unit)
            let y = Int(h * (0.655 + 0.075 * f))
            let tall = max(3, Int((3.5 + 4 * f) * unit))
            guard x >= 1, x < W - 1, y < H, mat[y * W + x] == M.water else { continue }
            fill(x, y - tall, f > 0.6 && unit > 1.1 ? 2 : 1, tall, M.post)
            posts.append(Post(x: x, y: y, tall: tall))
        }

        // The mirror: the broad pool takes the lower three fifths of the sky, the channels the rest.
        let pool = Double(poolEnd - waterY)
        for y in waterY..<H {
            let src: Double
            if y <= poolEnd {
                src = Double(waterY - 1) - Double(y - waterY) / pool * 0.6 * Double(waterY)
            } else {
                src = (0.4 * Double(waterY) - 1) * (1 - Double(y - poolEnd) / Double(max(1, H - 1 - poolEnd)))
            }
            mirrorSrc[y] = clamp(Int(src), 0, waterY - 1)
        }
        runIndex = [Int32](repeating: 0, count: H + 1)
        for y in 0..<H {
            runIndex[y] = Int32(runs.count)
            guard y >= waterY else { continue }
            var x = 0
            while x < W {
                if mat[y * W + x] == M.water {
                    let x0 = x
                    while x < W, mat[y * W + x] == M.water { x += 1 }
                    runs.append(Int32(x0)); runs.append(Int32(x))
                } else {
                    x += 1
                }
            }
        }
        runIndex[H] = Int32(runs.count)

        // The feathery heads along the top of the bed, and the near reeds in front of everything.
        for x in 0..<W where bedTop[x] < H && starlingHash(x, 3) % 3 != 0 {
            heads.append(Head(x: Int32(x), y: Int32(bedTop[x]), tall: Float(r.range(2.5, 6.5) * unit), phase: Float(r.range(0, 6.28))))
        }
        let stemCount = max(30, W * 2 / 5)
        stems.reserveCapacity(stemCount)
        for _ in 0..<stemCount {
            let x = r.range(-4, w + 4)
            let edge = pow(abs(x / w - 0.5) * 2, 1.7)
            let tall = h * (0.05 + 0.07 * r.unit() + 0.3 * edge * r.range(0.4, 1))
            stems.append(Stem(x: x, tall: tall, phase: r.range(0, 6.28), light: r.chance(0.3), plume: r.int(3, 6)))
        }
    }

    deinit { mat.deallocate() }

    private func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ m: UInt8) {
        for yy in max(0, y)..<max(0, min(H, y + h)) {
            for xx in max(0, x)..<max(0, min(W, x + w)) { mat[yy * W + xx] = m }
        }
    }

    private func stroke(from a: Vec2, to b: Vec2, thick: Bool) {
        let d = b - a
        let steps = max(1, Int(max(abs(d.x), abs(d.y)) * 1.5))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            let x = ifloor(p.x), y = ifloor(p.y)
            guard x >= 0, x < W, y >= 0, y < H else { continue }
            mat[y * W + x] = M.tree
            if thick, x + 1 < W { mat[y * W + x + 1] = M.tree }
        }
    }

    /// A bare tree: a trunk that forks, each fork shorter and finer; `droop` bends the twigs over (a willow).
    private func tree(at root: Vec2, tall: Double, droop: Double, rng: inout SplitMix64) {
        var stack: [(p: Vec2, a: Double, len: Double, depth: Int)] = [(root, -.pi / 2 + rng.range(-0.12, 0.12), tall * 0.42, 5)]
        while let s = stack.popLast() {
            let q = s.p + Vec2.angle(s.a) * s.len
            stroke(from: s.p, to: q, thick: s.depth >= 4 && unit > 0.9)
            guard s.depth > 0 else { continue }
            let forks = s.depth > 3 ? 2 : (rng.chance(0.55) ? 3 : 2)
            for _ in 0..<forks {
                var a = s.a + rng.range(-0.75, 0.75)
                if s.depth <= 2 { a += droop * angleDelta(from: a, to: a > -.pi / 2 ? 0.9 : .pi - 0.9) * 0.6 }
                stack.append((q, a, s.len * rng.range(0.6, 0.78), s.depth - 1))
            }
        }
    }

    /// The row of water a thing at sky row `y` is mirrored on (the inverse of `mirrorSrc`).
    @inline(__always)
    func reflect(_ y: Double) -> Int {
        let wy = Double(waterY)
        let knee = max(1, 0.4 * wy - 1)
        if y >= knee {
            return waterY + Int((wy - 1 - y) / (0.6 * wy) * Double(poolEnd - waterY))
        }
        return poolEnd + Int((1 - y / knee) * Double(H - 1 - poolEnd))
    }
}
