import Foundation

// What sways: sea fans and sea whips on the crest, the anemones' tentacles, sea grass on the sand, kelp
// at the picture's lower corners, and the giant clam that opens slowly and snaps shut. One surge runs
// through all of them, a slow wave that crosses the reef, so they bend together and never stand still.

/// A sea fan's lattice, built once: where each pixel sits about the root, and its ink.
struct ReefFan {
    var dx: [Int8] = [], dy: [Int8] = [], ink: [UInt8] = []
    var radius = 1.0

    init(radius r: Double, tint: Int) {
        radius = max(4, r)
        let (base, shade) = ReefSet.pairs[tint % ReefSet.pairs.count]
        var cells = [Int: UInt8]()
        func put(_ x: Double, _ y: Double, _ v: UInt8, over: Bool) {
            let key = (ifloor(y) + 64) * 256 + ifloor(x) + 128
            if over || cells[key] == nil { cells[key] = v }
        }
        let ribs = 7
        var reach = [Double](repeating: 0, count: ribs)
        for i in 0..<ribs {
            let a = -1.15 + 2.3 * Double(i) / Double(ribs - 1)
            reach[i] = radius * (0.72 + 0.28 * cos(a * 1.2))
            var d = 0.0
            while d <= reach[i] {
                put(sin(a) * d, -cos(a) * d, base, over: true)
                d += 0.5
            }
        }
        // The cross-links between the ribs.
        var ring = 4.0
        while ring < radius {
            var a = -1.15
            while a <= 1.15 {
                let i = min(ribs - 1, max(0, Int(((a + 1.15) / 2.3 * Double(ribs - 1)).rounded())))
                if ring <= reach[i] { put(sin(a) * ring, -cos(a) * ring, shade, over: false) }
                a += 0.5 / ring
            }
            ring += 3
        }
        for (key, v) in cells.sorted(by: { $0.key < $1.key }) {
            dx.append(Int8(clamping: key % 256 - 128)); dy.append(Int8(clamping: key / 256 - 64)); ink.append(v)
        }
    }
}

struct ReefClam {
    /// 0 shut … 1 gaping.
    var open = 0.6
    var shutFor = 0.0
    var untilSnap = 20.0
}

extension ReefScene {
    /// The surge at a column: about −1.4 … 1.4.
    func surge(_ x: Double) -> Double {
        sin(time * 0.85 - x * 0.011 / u) + 0.42 * sin(time * 0.33 + x * 0.004 / u + 1.3)
    }

    /// How far a fan's pixel at height `up` above its root leans.
    func fanLean(_ fan: ReefAnchor, radius: Double, up: Double) -> Double {
        surge(fan.x) * 3.2 * u * pow(clamp(up / radius, 0, 1), 1.5)
    }

    func buildPlants() {
        fans = set.fans.map { ReefFan(radius: min(60, (13 + $0.size * 9)), tint: $0.tint) }
    }

    func updateClam(_ dt: Double) {
        let at = Vec2(set.clam.x, set.clam.y - 6 * u)
        var startled = false
        for t in threats where t.p.distance(to: at) < t.radius + 8 * u { startled = true }
        if let p = pointerNow, p.distance(to: at) < 22 * u { startled = true }
        for r in rovers where r.p.distance(to: at) < 14 * u { startled = true }
        clam.untilSnap -= dt
        if clam.shutFor > 0 {
            clam.shutFor -= dt
            clam.open *= 1 - approach(dt, 0.05)
        } else {
            clam.open += (1 - clam.open) * approach(dt, 2.6)
            if (startled && clam.open > 0.5) || clam.untilSnap <= 0 {
                clam.shutFor = rng.range(2.5, 6)
                clam.untilSnap = rng.range(18, 50)
                for _ in 0..<5 {
                    motes.add(at + Vec2(rng.range(-8, 8) * u, 4 * u), Vec2(rng.range(-12, 12), rng.range(-10, -2)),
                              life: rng.range(0.6, 1.3), kind: .sand)
                }
                motes.add(at, Vec2(0, -10), life: 5, kind: .bubble, size: 1)
            }
        }
    }

    // MARK: Drawing

    func drawFans(_ p: ReefPen) {
        for (i, f) in fans.enumerated() where i < set.fans.count {
            let a = set.fans[i]
            let bx = ifloor(a.x), by = ifloor(a.y)
            let lean = surge(a.x) * 3.2 * u
            for j in 0..<f.dx.count {
                let up = Double(-Int(f.dy[j])) / f.radius
                let ox = Int((lean * up * up.squareRoot()).rounded())
                p.plot(bx + Int(f.dx[j]) + ox, by + Int(f.dy[j]), f.ink[j])
            }
        }
    }

    func drawWhips(_ p: ReefPen) {
        for a in set.whips {
            let (base, shade) = ReefSet.pairs[a.tint % ReefSet.pairs.count]
            let s = surge(a.x)
            for i in 0..<4 {
                let tall = Int((16 + Double((i * 7 + a.tint * 3) % 5) * 4) * u)
                let bx = a.x + Double(i - 2) * 3 * u
                for k in 0..<tall {
                    let t = Double(k) / Double(tall)
                    let x = bx + s * 6 * u * t * t + sin(time * 1.6 + Double(i) * 1.7 + t * 3.2) * 1.4 * t
                    p.plot(ifloor(x), ifloor(a.y) - k, k % 3 == 2 ? shade : base)
                }
            }
        }
    }

    /// The anemones: a stub of column and a crown of tentacles with pale bulb tips.
    func drawAnemone(_ p: ReefPen, _ a: ReefAnchor) {
        let column = ReefInk.of("P"), body = ReefInk.of("3"), shade = ReefInk.of("4")
        // Fat tips in the body's pink by day (a pale bulb on every tentacle made a bright band that never
        // moved far: burn-in); by night they glow a dim teal.
        let tip = dark > 0.6 ? ReefInk.of("d") : body
        let k = ReefInk.of("k")
        let n = Int(9 + 5 * a.size / u), half = Double(n - 1) / 2
        let bx = ifloor(a.x), by = ifloor(a.y)
        let wide = Int(3 * a.size) + 2
        p.rect(bx - wide, by - 3, wide * 2 + 1, 4, column)
        p.rect(bx - wide - 1, by - 3, 1, 4, k); p.rect(bx + wide + 1, by - 3, 1, 4, k)
        let s = surge(a.x)
        for j in 0..<n {
            let off = Double(j) - half
            let len = Int((7 + 4 * Noise.hash(j, 3, 9)) * a.size) + 2
            let root = a.x + off * Double(wide) / half * 0.95
            for kk in 0...len {
                let t = Double(kk) / Double(len)
                let x = root + off * 0.55 * t * a.size / u + s * 2.6 * u * t + sin(time * 2.1 + Double(j) * 1.7) * 1.6 * t
                let xi = ifloor(x), yi = by - 4 - kk
                if kk >= len - 1 {
                    p.plot(xi, yi, tip); p.plot(xi + 1, yi, tip)
                } else {
                    p.plot(xi, yi, body); p.plot(xi + 1, yi, shade)
                }
            }
        }
    }

    func drawGrass(_ p: ReefPen) {
        // No bright ink in the grass: a blade sways only a few pixels, so a pale tip stays put (burn-in).
        let L = ReefInk.of("L"), G = ReefInk.of("G"), l = ReefInk.of("L")
        for a in set.grass {
            let s = surge(a.x)
            let n = 6 + a.tint % 4
            for i in 0..<n {
                let h1 = Noise.hash(i, a.tint, 31), h2 = Noise.hash(i, a.tint, 32)
                let tall = Int((6 + 9 * h1) * a.size) + 2
                let bx = a.x + (Double(i) - Double(n) / 2) * 2.2 + h2 * 2
                let lean = (s * 4.5 + (h2 - 0.5) * 5) * u
                for k in 0..<tall {
                    let t = Double(k) / Double(tall)
                    p.plot(ifloor(bx + lean * t * t), ifloor(a.y) - k, k >= tall - 2 ? l : (i & 1 == 0 ? L : G))
                }
            }
        }
    }

    /// Kelp, in front of everything: a stipe that bends with the surge and blades down both its sides.
    func drawKelp(_ p: ReefPen) {
        let G = ReefInk.of("G"), deep = ReefInk.of("8"), k = ReefInk.of("k"), L = ReefInk.of("L")
        for (ki, a) in set.kelp.enumerated() {
            let s = surge(a.x) * 0.7 + 0.5 * sin(time * 0.45 + Double(ki) * 2.1)
            let tall = Int(a.size)
            guard tall > 4 else { continue }
            var k2 = 0
            while k2 < tall {
                let t = Double(k2) / Double(tall)
                let x = a.x + s * 11 * u * pow(t, 1.4) + sin(time * 0.7 + t * 5 + Double(ki)) * 2.5 * u * t
                let xi = ifloor(x), yi = ifloor(a.y) - k2
                p.plot(xi, yi, G); p.plot(xi + 1, yi, deep); p.plot(xi - 1, yi, k)
                // A blade every few rows, on alternate sides, drooping with the bend.
                let every = max(5, Int(7 * u))
                if k2 % every == 0, k2 > 6 {
                    let side = (k2 / every) & 1 == 0 ? 1 : -1
                    let len = Int((7 + 5 * Noise.hash(k2, ki, 5)) * u) + 2
                    let flutter = sin(time * 1.3 + Double(k2) * 0.4)
                    for j in 1...len {
                        let jt = Double(j) / Double(len)
                        let bx = xi + side * j
                        let by = yi - Int((2.5 * u * sin(jt * .pi) + flutter * 1.5 * jt).rounded()) + Int(jt * 3 * u)
                        p.plot(bx, by, j == len ? L : G)
                        if j < len - 1 { p.plot(bx, by + 1, deep) }
                        if j < len { p.plot(bx, by - 1, k) }
                    }
                }
                k2 += 1
            }
        }
    }

    /// The giant clam, side-on: two grey valves whose wavy edges interlock when it shuts, and between
    /// them the mantle — mottled blues and violets with bright spots that drift — overflowing the shell
    /// while it gapes.
    func drawClam(_ p: ReefPen) {
        let shell = ReefInk.of("E"), rib = ReefInk.of("K"), k = ReefInk.of("k")
        let m1 = ReefInk.of("B"), m2 = ReefInk.of("V"), m3 = ReefInk.of("d")
        let spot = dark > 0.6 ? ReefInk.of("q") : ReefInk.of("c")
        let half = Int(11 * u) + 2
        let cx = ifloor(set.clam.x), by = ifloor(set.clam.y)
        let gap = Int((clam.open * 6 * u).rounded())
        let dome = Int(5 * u) + 3
        let lipY = by - dome
        /// The valves' wavy edge: big folds, three pixels deep.
        func fold(_ dx: Int) -> Int { abs((dx + 600) % 6 - 3) - 1 }
        let drift = Int(time * 1.6)
        // The mantle, between the valves and spilling a pixel past them.
        if gap > 0 {
            for dx in -(half + 1)...(half + 1) {
                let t = Double(dx) / Double(half + 1)
                let wob = sin(time * 2.2 + Double(dx) * 0.8)
                let lo = lipY + fold(dx), hi = lipY - gap + fold(dx) - Int((wob * 0.9 + 0.4 * (1 - t * t)).rounded())
                guard hi <= lo else { continue }
                for y in hi...lo {
                    let h = (dx * 3 + y * 5 + drift + 700) % 9
                    let v: UInt8 = h == 0 ? spot : (h < 3 ? m3 : (h < 6 ? m1 : m2))
                    p.plot(cx + dx, y, v)
                }
                p.plot(cx + dx, hi - 1, k)
            }
        }
        // The lower valve: a bowl, its ribs running into the folds.
        for dx in -half...half {
            let t = Double(dx) / Double(half)
            let edge = lipY + fold(dx)
            let bottom = by - Int((1 - (1 - t * t).squareRoot()) * Double(dome) * 0.7)
            guard edge <= bottom else { continue }
            for y in edge...bottom {
                p.plot(cx + dx, y, y == bottom || y == edge ? k : ((dx + 600) % 6 == 3 ? rib : shell))
            }
        }
        // The upper valve: a lower dome, lifted by the gape.
        for dx in -half...half {
            let t = Double(dx) / Double(half)
            let edge = lipY - gap + fold(dx)
            let crown = lipY - gap - Int((Double(dome) * 0.75 * (1 - t * t).squareRoot()).rounded())
            guard crown <= edge else { continue }
            for y in crown...edge {
                p.plot(cx + dx, y, y == crown || y == edge ? k : ((dx + 600) % 6 == 3 ? rib : shell))
            }
        }
    }
}
