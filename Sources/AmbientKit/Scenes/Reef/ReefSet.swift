import Foundation

// The set: everything on the reef that does not move, painted once as inks into one layer — the banded
// water, two far reefs in the blue, the sand with its ripple marks, the rock that runs along the bottom
// third and climbs one side, and the corals that stand on it and grow on its face — plus the places the
// living things use (where the fans root, the anemones, the clam, the eel's hole, the vent, the eels'
// patch of sand). A second, sparse layer holds the near rocks that stand in front of everything.

struct ReefAnchor {
    var x: Double, y: Double
    var size: Double
    var tint: Int
}

final class ReefSet {
    let W: Int, H: Int
    /// The scene's unit: 1 at the Pro's 373 rows.
    let u: Double
    /// True when the tall reef stands on the left.
    let flipped: Bool
    /// The painted inks, row-major.
    private(set) var art: [UInt8]
    /// The near layer, in front of every animal: pixel indices and their inks.
    private(set) var nearAt: [Int32] = []
    private(set) var nearInk: [UInt8] = []
    /// The rock's top edge per column (the sand line where there is no rock), and the sand line.
    private(set) var top: [Int]
    private(set) var sand: [Int]
    /// The first row the caustic net reaches.
    private(set) var solidTop = 0

    var fans: [ReefAnchor] = [], whips: [ReefAnchor] = [], anemones: [ReefAnchor] = []
    var grass: [ReefAnchor] = [], kelp: [ReefAnchor] = [], nibbles: [ReefAnchor] = []
    var clam = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)
    var eelHole = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)
    var vent = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)
    var crevice = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)
    var eelPatch = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)
    var starfish = ReefAnchor(x: 0, y: 0, size: 1, tint: 0)

    static let pairs: [(UInt8, UInt8)] = [
        (ReefInk.of("1"), ReefInk.of("2")), (ReefInk.of("3"), ReefInk.of("4")), (ReefInk.of("5"), ReefInk.of("6")),
        (ReefInk.of("7"), ReefInk.of("8")), (ReefInk.of("9"), ReefInk.of("0")), (ReefInk.of("d"), ReefInk.of("D")),
        (ReefInk.of("x"), ReefInk.of("X")),
    ]
    static let k = ReefInk.of("k")

    init(size: PixelSize, rng: inout SplitMix64) {
        W = size.width; H = size.height
        u = Double(size.height) / 373
        flipped = rng.chance(0.5)
        art = [UInt8](repeating: ReefInk.water0, count: size.count)
        top = [Int](repeating: size.height, count: size.width)
        sand = [Int](repeating: size.height, count: size.width)
        let seed = rng.next()
        paintWater()
        paintFarReefs(seed)
        paintFloorAndRock(seed)
        plantCorals(&rng)
        placeLife(&rng)
        paintNear(&rng, seed)
        if flipped { mirror() }
        solidTop = (0..<H).first { y in (0..<W).contains { ReefInk.isSolid(art[y * W + $0]) } } ?? H
    }

    // MARK: Painting

    @inline(__always) private func put(_ x: Int, _ y: Int, _ i: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        art[y * W + x] = i
    }
    @inline(__always) func ink(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < W, y < H else { return ReefInk.water0 }
        return art[y * W + x]
    }
    private func stamp(_ s: ReefStamp, footX: Int, footY: Int) {
        let x0 = footX - s.w / 2, y0 = footY - s.h + 1
        for y in 0..<s.h {
            for x in 0..<s.w {
                let v = s.cells[y * s.w + x]
                if v != 0 { put(x0 + x, y0 + y, v) }
            }
        }
    }

    /// The band of water at a row, dithered into its neighbours.
    func waterBand(_ x: Int, _ y: Int) -> Int {
        let t = Double(y) / (Double(H) * 0.82) * Double(ReefInk.waterBands)
        let d = Double(Dither.bayer4[((y & 3) << 2) | (x & 3)]) - 0.5
        return clamp(Int((t + d * 0.7).rounded(.down)), 0, ReefInk.waterBands - 1)
    }

    private func paintWater() {
        for y in 0..<H {
            for x in 0..<W { art[y * W + x] = ReefInk.water0 + UInt8(waterBand(x, y)) }
        }
    }

    /// Two ridges of reef far off: each is the water one (then two) bands deeper, with pinnacles, tables
    /// and branching heads along its crest.
    private func paintFarReefs(_ seed: UInt64) {
        for layer in 0..<2 {
            let base = Double(H) * (layer == 0 ? 0.6 : 0.69)
            let amp = Double(H) * (layer == 0 ? 0.13 : 0.1)
            let s = seed &+ UInt64(layer * 977)
            var crest = [Int](repeating: 0, count: W)
            for x in 0..<W {
                let fx = Double(x) / u
                let n = Noise.smooth(fx / 90, seed: s) * 0.65 + Noise.smooth(fx / 23, seed: s &+ 3) * 0.35
                // Rounded heads along the crest.
                let head = max(0, Noise.smooth(fx / 6, seed: s &+ 9) - 0.45) * 9 * u
                crest[x] = Int(base - amp * n - head)
            }
            // Bommies (rounded domes) and pinnacles standing on the crest.
            var x = Int(Double(10 + ReefHash.u32(layer, 5) % 30) * u)
            var n = 0
            while x < W - 4 {
                let r = ReefHash.unit(x, layer + 40)
                let tall = Int((6 + r * 14) * u)
                let wide = max(2, Int((5 + ReefHash.unit(x, layer + 41) * 12) * u))
                let c0 = crest[x]
                if n % 3 == 0 {
                    // A bommie: a dome, a little lumpy.
                    for dx in -wide...wide where x + dx >= 0 && x + dx < W {
                        let f = Double(dx) / Double(wide)
                        let lift = Double(tall) * (1 - f * f).squareRoot() * (0.85 + 0.15 * cos(Double(dx) * 1.3))
                        crest[x + dx] = min(crest[x + dx], c0 - Int(lift))
                    }
                } else {
                    // A pinnacle.
                    let half = wide / 2 + 1
                    for dx in -half...half where x + dx >= 0 && x + dx < W {
                        let lift = Int(Double(tall) * (1 - Double(abs(dx)) / Double(half)))
                        crest[x + dx] = min(crest[x + dx], c0 - lift)
                    }
                }
                n += 1
                x += Int((26 + ReefHash.unit(x, layer + 42) * 60) * u)
            }
            let floor = Int(Double(H) * 0.82)
            for x in 0..<W {
                var y = max(0, crest[x])
                while y < floor {
                    let band = waterBand(x, y)
                    put(x, y, ReefInk.water0 + UInt8(min(band + 1 + layer, ReefInk.waterBands + 2)))
                    y += 1
                }
            }
        }
    }

    /// The sand line, the far sand behind it, and the rock.
    private func paintFloorAndRock(_ seed: UInt64) {
        let s = ReefInk.of("s"), S = ReefInk.of("S"), far = ReefInk.of("u")
        let h = ReefInk.of("h"), Hh = ReefInk.of("H"), hi = ReefInk.of("i"), T = ReefInk.of("T")
        var rockTop = [Int](repeating: H, count: W)
        var foot = [Int](repeating: H, count: W)
        for x in 0..<W {
            let fx = Double(x) / Double(W), px = Double(x) / u
            let line = Double(H) * 0.8 + 2.5 * u * Noise.wander(px / 70, seed: seed &+ 11)
            sand[x] = Int(line)
            // The tall wall (canonically on the right), a mound on the other side, a head between, and a
            // low ridge of rubble that runs the whole way with gaps of sand.
            let wall = pow(smoothstep(0.52, 0.97, fx), 0.75) * 0.43
            let mound = exp(-pow((fx - 0.13) / 0.11, 2)) * 0.2
            let head = exp(-pow((fx - 0.37) / 0.045, 2)) * 0.1
            let ridge = max(0, Noise.smooth(px / 46, seed: seed &+ 21) - 0.34) * 0.14
            var hgt = (wall + mound + head + ridge) * Double(H)
            hgt += (Noise.smooth(px / 17, seed: seed &+ 31) - 0.5) * 9 * u * min(1, hgt / (12 * u))
            hgt += (Noise.smooth(px / 5, seed: seed &+ 41) - 0.5) * 3 * u * min(1, hgt / (8 * u))
            // Ledges: the rock steps rather than slopes.
            hgt = (hgt / (2 * u)).rounded(.down) * 2 * u
            if hgt >= 3 * u {
                rockTop[x] = Int(line - hgt)
                foot[x] = Int(line + (3 + 3 * Noise.smooth(px / 13, seed: seed &+ 51)) * u)
            }
        }
        // The far sand: a pale band behind the rock, dithered up into the water.
        for x in 0..<W {
            let from = sand[x] - Int(22 * u)
            for y in max(0, from)..<min(H, sand[x]) {
                let t = Double(y - from) / Double(max(1, sand[x] - from))
                if Double(Dither.bayer4[((y & 3) << 2) | (x & 3)]) < t * 1.15 - 0.1 { put(x, y, far) }
            }
        }
        // The sand, with ripple marks that follow a slow wave and a few pebbles.
        for x in 0..<W {
            for y in max(0, sand[x])..<H {
                let depth = y - sand[x]
                let row = Int(Double(depth) / (4.5 * u))
                let wave = Int(2.2 * u * sin(Double(x) / (11 * u) + Double(row) * 1.7))
                var c = s
                if depth > 2, (depth + wave) % max(3, Int(5 * u)) == 0, ReefHash.unit(x / 7, row + 60) > 0.3 { c = S }
                if ReefHash.unit(x, y + 7000) > 0.994 { c = S }
                if ReefHash.unit(x / 2, y / 2 + 9000) > 0.9975 { c = T }
                put(x, y, c)
            }
        }
        // The rock: a lit top edge, dark pockets, a dark outline wherever it meets the water.
        for x in 0..<W where rockTop[x] < H {
            for y in max(0, rockTop[x])..<min(H, foot[x]) {
                let n = Noise.smooth(Double(x) / (9 * u), Double(y) / (6 * u), seed: seed &+ 61)
                var c = h
                if y - rockTop[x] < Int(2 * u) + 1 { c = hi } else if n > 0.63 { c = Hh } else if n < 0.2 { c = hi }
                put(x, y, c)
            }
            // The foot's shadow on the sand.
            if foot[x] < H { put(x, foot[x], S) }
        }
        for x in 0..<W where rockTop[x] < H {
            let left = x > 0 ? rockTop[x - 1] : rockTop[x], right = x < W - 1 ? rockTop[x + 1] : rockTop[x]
            let lowest = min(foot[x], max(left, right, rockTop[x] + 1))
            for y in rockTop[x]..<max(rockTop[x] + 1, lowest) { put(x, y, ReefSet.k) }
        }
        for x in 0..<W { top[x] = min(rockTop[x], sand[x]) }
    }

    // MARK: Corals

    static func coral(_ kind: Int, size: Double, tint: Int, rng: inout SplitMix64) -> ReefStamp {
        let (base, shade) = pairs[tint % pairs.count]
        switch kind {
        case 0: // Brain coral: a dome grooved like a maze.
            let rx = (6 + size * 7).rounded(), ry = (4 + size * 5).rounded()
            var s = ReefStamp(w: Int(rx) * 2 + 3, h: Int(ry) + 2)
            let cx = Double(s.w) / 2, by = Double(s.h)
            s.ellipse(cx, by, rx, ry, base)
            let ph = rng.range(0, 6)
            for y in 0..<s.h {
                for x in 0..<s.w where s.get(x, y) != 0 {
                    let v = sin(Double(x) * 1.05 + sin(Double(y) * 0.9 + ph) * 1.9)
                    if v > 0.35 { s.set(x, y, shade) }
                }
            }
            return s.outlined(k)
        case 1, 2: // Staghorn (thin, upright) and elkhorn (thick, spreading).
            let elk = kind == 2
            let reach = (elk ? 13 : 12) + size * (elk ? 12 : 14)
            var s = ReefStamp(w: Int(reach * 2.4) + 6, h: Int(reach * (elk ? 1.1 : 1.45)) + 4)
            let bx = Double(s.w) / 2, by = Double(s.h) - 1
            func grow(_ x: Double, _ y: Double, _ a: Double, _ len: Double, _ depth: Int, _ s: inout ReefStamp, _ rng: inout SplitMix64) {
                let ex = x + cos(a) * len, ey = y - sin(a) * len
                s.line(x, y, ex, ey, base, thick: elk ? (depth > 0 ? 3.4 : 2.6) : (depth > 1 ? 2.4 : 1.6))
                guard depth > 0 else { return }
                let spread = elk ? rng.range(0.5, 0.85) : rng.range(0.3, 0.55)
                grow(ex, ey, a + spread, len * rng.range(0.6, 0.8), depth - 1, &s, &rng)
                grow(ex, ey, a - spread * rng.range(0.7, 1.1), len * rng.range(0.6, 0.8), depth - 1, &s, &rng)
            }
            let stems = elk ? 2 : 3
            for i in 0..<stems {
                let a = Double.pi / 2 + (Double(i) - Double(stems - 1) / 2) * (elk ? 0.95 : 0.6) + rng.range(-0.12, 0.12)
                grow(bx + (Double(i) - Double(stems - 1) / 2) * 2, by, a, reach * (elk ? 0.42 : 0.5), 2, &s, &rng)
            }
            shadeRight(&s, base, shade)
            return s.outlined(k)
        case 3: // Table coral: a short stalk under a wide plate.
            let rx = (9 + size * 11).rounded(), stalk = (4 + size * 5).rounded()
            var s = ReefStamp(w: Int(rx) * 2 + 3, h: Int(stalk) + 7)
            let cx = Double(s.w) / 2
            for y in 4..<s.h { for x in Int(cx) - 2...Int(cx) + 1 { s.set(x, y, shade) } }
            s.ellipse(cx, 3.5, rx, 2.6, base)
            for x in 0..<s.w {
                if s.get(x, 4) != 0 { s.set(x, 4, shade) }
                if s.get(x, 5) != 0 { s.set(x, 5, shade) }
                if x % 3 == 1, s.get(x, 2) != 0 { s.set(x, 2, shade) }
            }
            return s.outlined(k)
        case 4: // Tube sponges: a cluster of open pipes.
            let n = 3 + Int(size * 3)
            var s = ReefStamp(w: n * 6 + 4, h: Int(13 + size * 12) + 3)
            for i in 0..<n {
                let tall = Int(Double(s.h - 3) * rng.range(0.5, 1))
                let wide = 3 + Int(rng.range(0, 2.4))
                let x0 = 2 + i * 5 + Int(rng.range(0, 2))
                for y in (s.h - tall)..<s.h {
                    for x in x0..<(x0 + wide) { s.set(x, y, x == x0 + wide - 1 ? shade : base) }
                }
                for x in x0..<(x0 + wide) { s.set(x, s.h - tall, k) }
                for x in (x0 + 1)..<(x0 + wide - 1) { s.set(x, s.h - tall + 1, shade) }
            }
            return s.outlined(k)
        case 5: // Pillar coral: rounded columns.
            let n = 3 + Int(size * 4)
            var s = ReefStamp(w: n * 4 + 4, h: Int(12 + size * 16) + 3)
            for i in 0..<n {
                let tall = Double(s.h - 3) * (0.45 + 0.55 * sin(Double(i + 1) / Double(n + 1) * .pi)) * rng.range(0.8, 1)
                let x = 3.5 + Double(i) * 3.6
                s.line(x, Double(s.h), x, Double(s.h) - tall, base, thick: 3.2)
                s.line(x + 1, Double(s.h), x + 1, Double(s.h) - tall + 2, shade, thick: 1)
            }
            return s.outlined(k)
        case 6: // Lettuce coral: stacked scalloped shelves.
            let rx = (7 + size * 8).rounded()
            var s = ReefStamp(w: Int(rx) * 2 + 3, h: 12 + Int(size * 6))
            let cx = Double(s.w) / 2
            var y = Double(s.h) - 2, r = rx
            while y > 2, r > 3 {
                s.ellipse(cx + rng.range(-2, 2), y, r, 2.2, base)
                for x in 0..<s.w where s.get(x, Int(y) + 1) == base { s.set(x, Int(y) + 1, shade) }
                y -= 3; r *= 0.78
            }
            return s.outlined(k)
        case 8: // A barrel sponge: a ridged vase, its open mouth dark.
            let tall = Int(10 + size * 15), wide = 4 + size * 5
            var s = ReefStamp(w: Int(wide * 2) + 6, h: tall + 2)
            let cx = Double(s.w) / 2
            for y in 0..<tall {
                let t = Double(y) / Double(max(1, tall - 1))
                let half = wide * (1 - 0.28 * t) + (y == 0 ? 0.6 : 0)
                let y0 = s.h - tall + y
                for x in ifloor(cx - half)...ifloor(cx + half - 0.01) {
                    let inside = y < 2 && Double(x) > cx - half + 1 && Double(x) < cx + half - 2
                    s.set(x, y0, inside ? k : (y % 3 == 2 || Double(x) > cx + half - 2 ? shade : base))
                }
            }
            return s.outlined(k)
        case 9: // A soft coral: a little tree, each branch ending in a separate puff.
            let r = 2.4 + size * 3.5
            var s = ReefStamp(w: Int(r * 6) + 7, h: Int(r * 4.6) + 5)
            let cx = Double(s.w) / 2, by = Double(s.h) - 1
            let fork = by - r * 1.3
            s.line(cx, by, cx, fork, shade, thick: 2.2)
            let branches = 3 + Int(size * 3)
            for i in 0..<branches {
                let a = Double.pi * (0.12 + 0.76 * Double(i) / Double(branches - 1)) + rng.range(-0.1, 0.1)
                let len = r * rng.range(1.5, 2.1)
                let ex = cx + cos(a) * len, ey = fork - sin(a) * len
                s.line(cx, fork, ex, ey, shade, thick: 1.4)
                s.ellipse(ex, ey - r * 0.25, r * 0.72, r * 0.6, base)
                s.set(ifloor(ex + r * 0.3), ifloor(ey), shade)
            }
            shadeRight(&s, base, shade)
            return s.outlined(k)
        default: // A boulder coral: a small spotted dome.
            let r = (4 + size * 5).rounded()
            var s = ReefStamp(w: Int(r) * 2 + 3, h: Int(r * 0.8) + 2)
            s.ellipse(Double(s.w) / 2, Double(s.h), r, r * 0.8, base)
            for y in 0..<s.h {
                for x in 0..<s.w where s.get(x, y) != 0 && (x + y * 2) % 4 == 0 { s.set(x, y, shade) }
            }
            return s.outlined(k)
        }
    }

    /// Volume the cheap way: the right-hand edge of every shape takes the shade.
    static func shadeRight(_ s: inout ReefStamp, _ base: UInt8, _ shade: UInt8) {
        for y in 0..<s.h {
            for x in 0..<s.w where s.get(x, y) == base && s.get(x + 1, y) == 0 { s.set(x, y, shade) }
        }
    }

    private func plantCorals(_ rng: inout SplitMix64) {
        let h = ReefInk.of("h"), Hh = ReefInk.of("H"), hi = ReefInk.of("i")
        func isRock(_ x: Int, _ y: Int) -> Bool { let v = ink(x, y); return v == h || v == Hh || v == hi }
        // On the rock's face: domes, shelves, sponges, low and many.
        let faces = W * H / max(1, Int(1500 * u * u))
        var placed: [(Int, Int, ReefStamp)] = []
        for _ in 0..<(faces * 6) where placed.count < faces {
            let x = rng.int(4, W - 5), y = rng.int(Int(Double(H) * 0.3), H - 1)
            guard isRock(x, y), isRock(x, y - Int(5 * u)), y < sand[x] + 2 else { continue }
            let kind = [0, 7, 0, 7, 4, 5, 1, 8, 9, 9][rng.int(0, 9)]
            placed.append((x, y, ReefSet.coral(kind, size: rng.range(0, 0.55) * u, tint: rng.int(0, 6), rng: &rng)))
        }
        // Along the crest: the tall ones, against the water.
        var x = Int(8 * u)
        var n = rng.int(0, 7)
        while x < W - Int(6 * u) {
            if top[x] < sand[x] - Int(3 * u) {
                let y = top[x] + 2
                let slot = n % 9
                let size = rng.range(0.25, 1) * u
                let tint = rng.int(0, 6)
                switch slot {
                case 2: fans.append(ReefAnchor(x: Double(x), y: Double(y), size: size, tint: tint))
                case 5: whips.append(ReefAnchor(x: Double(x), y: Double(y), size: size, tint: tint))
                case 7 where anemones.count < 3:
                    anemones.append(ReefAnchor(x: Double(x), y: Double(y), size: size, tint: 1))
                default:
                    let kind = [1, 8, 2, 5, 0, 1, 4, 3, 9][slot]
                    placed.append((x, y, ReefSet.coral(kind, size: size, tint: tint, rng: &rng)))
                    nibbles.append(ReefAnchor(x: Double(x), y: Double(y) - 8 * u, size: size, tint: tint))
                }
                n += 1
            }
            x += Int(rng.range(13, 24) * u)
        }
        placed.sort { $0.1 < $1.1 }
        for (px, py, s) in placed { stamp(s, footX: px, footY: py) }
    }

    /// Where the dwellers live. Canonical: the wall is on the right.
    private func placeLife(_ rng: inout SplitMix64) {
        func crest(_ fx: Double) -> ReefAnchor {
            let x = clamp(Int(fx * Double(W)), 2, W - 3)
            return ReefAnchor(x: Double(x), y: Double(top[x]), size: u, tint: 0)
        }
        if fans.count < 3 {
            for fx in [0.72, 0.9, 0.16] { var a = crest(fx); a.tint = rng.int(0, 6); a.size = rng.range(0.7, 1) * u; fans.append(a) }
        }
        if whips.count < 2 { for fx in [0.82, 0.3] { var a = crest(fx); a.tint = rng.int(0, 6); whips.append(a) } }
        // The clownfish's anemone, low on the wall where it can be seen; one more on the mound.
        if anemones.isEmpty { anemones.append(crest(0.63)) }
        if anemones.count < 2 { anemones.append(crest(0.2)) }
        anemones.sort { abs($0.x / Double(W) - 0.62) < abs($1.x / Double(W) - 0.62) }
        anemones[0].size = 1.35 * u
        // The clam at the foot of the wall; the eel's hole in its face; a crevice for the lobster.
        let cx = Int(0.55 * Double(W))
        clam = ReefAnchor(x: Double(cx), y: Double(sand[cx] + Int(5 * u)), size: u, tint: 0)
        let ex = Int(0.8 * Double(W))
        let ey = min(sand[ex] - Int(14 * u), top[ex] + Int(34 * u))
        eelHole = ReefAnchor(x: Double(ex), y: Double(ey), size: u, tint: 0)
        let n = ReefInk.of("n")
        /// A dark opening in the rock, ringed in the outline ink: an oval, or (`arch`) its upper half.
        func opening(_ cx: Int, _ cy: Int, _ rx: Double, _ ry: Double, arch: Bool) {
            for dy in -Int(ry + 2)...(arch ? 0 : Int(ry + 2)) {
                for dx in -Int(rx + 2)...Int(rx + 2) {
                    let e = pow(Double(dx) / rx, 2) + pow(Double(dy) / ry, 2)
                    if e <= 1 { put(cx + dx, cy + dy, n) } else if e <= 1.45, dy < 0 || !arch { put(cx + dx, cy + dy, ReefSet.k) }
                }
            }
        }
        opening(ex, ey, 7 * u + 2, 5 * u + 1.5, arch: false)
        let lx = Int(0.69 * Double(W))
        crevice = ReefAnchor(x: Double(lx), y: Double(sand[lx] + Int(2 * u)), size: u, tint: 0)
        opening(lx, sand[lx] + Int(2 * u), 8 * u + 2, 6 * u + 2, arch: true)
        vent = crest(0.12)
        let sx = Int(0.6 * Double(W))
        starfish = ReefAnchor(x: Double(sx), y: Double(min(sand[sx] - Int(4 * u), top[sx] + Int(12 * u))), size: u, tint: 0)
        eelPatch = ReefAnchor(x: 0.44 * Double(W), y: Double(H) * 0.9, size: u, tint: 0)
        // Sea grass on the sand, kelp at the picture's lower corners.
        for i in 0..<max(4, W / Int(80 * u)) {
            let fx = (Double(i) + rng.range(0.15, 0.85)) / Double(max(4, W / Int(80 * u)))
            let gx = Int(fx * Double(W))
            guard gx > 1, gx < W - 2 else { continue }
            grass.append(ReefAnchor(x: Double(gx), y: Double(sand[gx]) + rng.range(4, 22) * u, size: rng.range(0.6, 1.1) * u, tint: i))
        }
        for fx in [0.035, 0.1, 0.955] {
            kelp.append(ReefAnchor(x: fx * Double(W), y: Double(H) + 2, size: rng.range(0.38, 0.56) * Double(H), tint: 0))
        }
    }

    /// Rocks and coral heads at the picture's lower corners, in front of everything, in deep shades.
    private func paintNear(_ rng: inout SplitMix64, _ seed: UInt64) {
        var layer = [Int: UInt8]()
        let Hh = ReefInk.of("H"), h = ReefInk.of("h")
        func mound(_ cx: Double, _ wide: Double, _ tall: Double) {
            for x in max(0, Int(cx - wide))...min(W - 1, Int(cx + wide)) {
                let t = (Double(x) - cx) / wide
                let n = Noise.smooth(Double(x) / (8 * u), seed: seed &+ 77)
                let hgt = tall * (1 - t * t) * (0.75 + 0.5 * n)
                let y0 = H - Int(hgt)
                guard y0 < H else { continue }
                for y in max(0, y0)..<H {
                    let v = Noise.smooth(Double(x) / (7 * u), Double(y) / (5 * u), seed: seed &+ 78)
                    layer[y * W + x] = y == y0 ? ReefSet.k : (v > 0.6 ? h : Hh)
                }
            }
        }
        mound(Double(W) * 0.06, Double(W) * 0.13, Double(H) * 0.1)
        mound(Double(W) * 0.97, Double(W) * 0.09, Double(H) * 0.075)
        // A few dark coral heads standing on them.
        for (fx, kind) in [(0.03, 0), (0.12, 1), (0.95, 4)] {
            let x = Int(fx * Double(W))
            let y0 = (0..<H).first { layer[$0 * W + x] != nil } ?? H
            let s = ReefSet.coral(kind, size: 0.7 * u, tint: rng.int(0, 6), rng: &rng)
            let x0 = x - s.w / 2, top = y0 + 2 - s.h
            for sy in 0..<s.h {
                for sx in 0..<s.w {
                    let v = s.cells[sy * s.w + sx]
                    let xx = x0 + sx, yy = top + sy
                    guard v != 0, xx >= 0, xx < W, yy >= 0, yy < H else { continue }
                    // The near heads take only the shade inks: they stand in their own shadow.
                    let shaded = ReefSet.pairs.first { $0.0 == v }?.1 ?? v
                    layer[yy * W + xx] = shaded
                }
            }
        }
        for (at, v) in layer.sorted(by: { $0.key < $1.key }) {
            nearAt.append(Int32(at)); nearInk.append(v)
        }
    }

    private func mirror() {
        for y in 0..<H {
            art.withUnsafeMutableBufferPointer { p in
                var a = y * W, b = y * W + W - 1
                while a < b { p.swapAt(a, b); a += 1; b -= 1 }
            }
        }
        top.reverse(); sand.reverse()
        let w = Double(W - 1)
        func m(_ a: inout ReefAnchor) { a.x = w - a.x }
        for i in fans.indices { m(&fans[i]) }
        for i in whips.indices { m(&whips[i]) }
        for i in anemones.indices { m(&anemones[i]) }
        for i in grass.indices { m(&grass[i]) }
        for i in kelp.indices { m(&kelp[i]) }
        for i in nibbles.indices { m(&nibbles[i]) }
        m(&clam); m(&eelHole); m(&vent); m(&crevice); m(&eelPatch); m(&starfish)
        var pairs = zip(nearAt, nearInk).map { (at, v) -> (Int32, UInt8) in
            let y = Int(at) / W, x = Int(at) % W
            return (Int32(y * W + (W - 1 - x)), v)
        }
        pairs.sort { $0.0 < $1.0 }
        nearAt = pairs.map(\.0); nearInk = pairs.map(\.1)
    }
}
