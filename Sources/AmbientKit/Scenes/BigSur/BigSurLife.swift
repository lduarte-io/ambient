import Foundation

// big-sur — what lives on this coast. Most of it is a schedule read off the scene's time (so it costs
// nothing to keep and is the same every run): the otter's round of cracking, rolling and floating; the
// seals, one flopping in; the pelicans' pass along a swell, one folding to dive; the whale, the
// dolphins, the surfer, the ship, the car on the bridge. The gulls wander on noise and veer from the
// hand; the otter looks up at it, the seals lift their heads.

enum BArt {
    static let map: [Character: UInt8] = [
        "K": BInk.outline, "B": BInk.otter0, "T": BInk.otter1, "S": BInk.seal0, "D": BInk.seal1, "P": BInk.sealSpot,
        "W": BInk.birdW, "G": BInk.birdG, "k": BInk.birdK, "p": BInk.pelican, "y": BInk.beak,
        "h": BInk.hawk0, "c": BInk.hawk1, "r": BInk.hawkTail, "w": BInk.whale, "d": BInk.dolphin,
        "s": BInk.skin, "b": BInk.board, "x": BInk.wetsuit, "1": BInk.ship0, "2": BInk.ship1, "3": BInk.ship2,
        "L": BInk.lamp, "o": BInk.sail,
    ]
    static func make(_ rows: [String]) -> BSprite { BSprite(rows, map) }

    // The otter on its back: a pale grizzled head raised at the left, paws on its chest, hind feet up.
    static let otterFloat = make([
        ".KKK..............", "KTTTK.......K..K..", "KTkTTK.KKK.KBKKBK.",
        ".KTTTKKTPTKKBBBBK.", "..KBBBBBBBBBBBBBK.", "...KKKKKKKKKKKKK..",
    ])
    static let otterCrack = make([
        ".KKK.....KK.......", "KTTTK...KTK..K..K.", "KTkTTK.KTK.KBKKBK.",
        ".KTTTKKBPBKKBBBBK.", "..KBBBBBBBBBBBBBK.", "...KKKKKKKKKKKKK..",
    ])
    static let otterLook = make([
        ".KKK..............", "KTkTK.........K...", "KTTTTK......KBKKK.",
        ".KTTTKKKKKKKBBBBK.", "..KBBBBBBBBBBBBBK.", "...KKKKKKKKKKKKK..",
    ])
    static let otterRoll = make([
        "..................", "..................", "......KKKKKK......",
        "...KKKBBBBBBKKK...", "..KBBBBBBBBBBBBK..", "...KKKKKKKKKKKK...",
    ])
    // Harbour seals hauled out: a long mottled body, head down or lifted, the hind flippers raised.
    static let sealRest = make([
        "................", ".KKK............", "KSSSKKKKKKKK..KK",
        "KSkSSSSSSSSSKKSK", ".KSSPSSSPSSSSSK.", "..KKKKKKKKKKKKK.",
    ])
    static let sealUp = make([
        "KKK.............", "KSkK............", "KSSSKKKKKKKK..KK",
        ".KSSSSSSSSSSKKSK", ".KSSPSSSPSSSSSK.", "..KKKKKKKKKKKKK.",
    ])
    static let sealDark = make([
        "................", ".KKK............", "KDDDKKKKKKKK..KK",
        "KDkDDDDDDDDDKKDK", ".KDDSDDDSDDDDDK.", "..KKKKKKKKKKKKK.",
    ])
    static let sealDarkUp = make([
        "KKK.............", "KDkK............", "KDDDKKKKKKKK..KK",
        ".KDDDDDDDDDDKKDK", ".KDDSDDDSDDDDDK.", "..KKKKKKKKKKKKK.",
    ])
    static let pelicanGlide = make(["KKK....KKK.", "..KKppKK...", "yyKpppK....", "...KKK....."])
    static let pelicanFlap = make(["...........", "yyKpppK....", "KKKpppKKKK.", "..KKKKK...."])
    static let pelicanDive = make(["..K..", ".KpK.", ".KpK.", "KKpKK", "..y..", "..y.."])
    static let pelicanSit = make(["..KK...", "yyKpKK.", ".KppppK", "..KKKK."])
    static let gullA = make(["GW...WG", "..WWW..", "...W..."])
    static let gullB = make(["..WWW..", "GW.W.WG", "......."])
    static let cormorantSpread = make(["..kk...", "..k....", "k.kk..k", "kkkkkkk", "..kkk..", "..k.k.."])
    static let cormorantFold = make(["..kk...", "..k....", "..kk...", ".kkkk..", "..kkk..", "..k.k.."])
    // A red-tailed hawk on the post: dark hood, pale breast with a belly band, the rufous tail.
    static let hawkSit = make([
        "..KKK..", ".KhhkKy", ".KhhhK.", "KhcccK.", "KhcchhK", "KhchhhK",
        "KhchhhK", ".KhhhK.", ".KrrrK.", ".KrrK..", "..y.y..",
    ])
    static let condorWide = make(["kk...........kk", ".kkkkkkkkkkkkk.", "......kkk......"])
    static let condorBank = make(["kk.......", ".kkkk....", "...kkkkk.", "......kkk"])
    static let condorEdge = make(["k...k", ".kkk.", "..k.."])
    static let whaleBack = make(["....wwwwww.....", "..wwwwwwwwwww..", "wwwwwwwwwwwwwww"])
    static let whaleFluke = make(["ww.....ww", "www...www", ".wwwwwww.", "...www...", "...www..."])
    static let dolphinUp = make(["....Kd", "..KKdd", ".Kddd.", "Kdd..."])
    static let dolphinTop = make(["..KKK..", ".KdddK.", "Kdd.ddK", "d.....d"])
    static let surferRide = make([".s..", "xxs.", ".x..", ".xx.", "bbbb"])
    static let surferWait = make(["..s..", ".xx..", "bbbbb"])
    static let ship = make(["....2233223322.....1...", "....3322332233....111..", "11111111111111111111111", ".111111111111111111111."])
    static let sailboat = make(["..o..", "..oo.", ".ooo.", ".oooo", "..1..", "11111", ".111."])
}

final class BigSurLife {
    let land: BigSurLand
    let sea: BigSurSea
    let W: Int, H: Int, k: Double
    let seed: UInt64
    private var rng: SplitMix64

    struct Gull { var seedX: Double; var seedY: Double; var push: Vec2; var p: Vec2 }
    private(set) var gulls: [Gull] = []
    /// The otter: where it floats, how long it stays under after a dive.
    private(set) var otterHome: Vec2
    private(set) var otterUnder = 0.0
    private(set) var otterLooks = false
    private(set) var sealsAlert = false
    private(set) var pelicanPush = 0.0
    let otterSpots: [Vec2]
    private var otterSpot = 0
    private var cormorantPerches: [(x: Int, y: Int)] = []
    let sealSpots: [Vec2]

    init(land: BigSurLand, sea: BigSurSea, seed: UInt64) {
        self.land = land; self.sea = sea
        W = land.W; H = land.H; k = land.k
        self.seed = seed
        rng = SplitMix64(seed: seed)
        let Wd = Double(W), Hd = Double(H)
        for _ in 0..<6 { gulls.append(Gull(seedX: rng.range(0, 90), seedY: rng.range(0, 90), push: .zero, p: Vec2(Wd / 2, Hd / 3))) }
        otterSpots = [Vec2(0.40 * Wd, 0.772 * Hd), Vec2(0.46 * Wd, 0.785 * Hd), Vec2(0.345 * Wd, 0.762 * Hd), Vec2(0.52 * Wd, 0.775 * Hd)]
        otterHome = otterSpots[0]
        let sr = land.sealRock
        sealSpots = [Vec2(sr.cx - sr.halfW * 0.62, sr.baseY - sr.height), Vec2(sr.cx - sr.halfW * 0.1, sr.baseY - sr.height * 1.1), Vec2(sr.cx + sr.halfW * 0.36, sr.baseY - sr.height * 0.9)]
        // Cormorants keep the tops of the stacks and the arch rock.
        for fx in [land.stackB.cx, land.archRock.cx + land.archRock.halfW * 0.3, land.archRock.cx + land.archRock.halfW * 0.55] {
            let x = clamp(Int(fx), 0, W - 1)
            var y = 0
            while y < H - 1, land.depth[y * W + x] != 6 { y += 1 }
            cormorantPerches.append((x, y))
        }
    }

    func update(dt: Double, time: Double, pointer: Vec2?, wind: Double) {
        let Wd = Double(W), Hd = Double(H)
        for i in 0..<gulls.count {
            let g = gulls[i]
            let home = Vec2(Wd * (0.04 + 0.92 * Noise.smooth(time * 0.021 + g.seedX, seed: seed)),
                            Hd * (0.06 + 0.62 * Noise.smooth(time * 0.027 + g.seedY, seed: seed &+ 1)))
            var push = g.push * (1 - min(1, dt * 0.9))
            if let p = pointer {
                let away = (home + push) - p
                let d = away.length
                if d < 70 * k { push += away.normalized * ((70 * k - d) * 5 * dt) }
            }
            gulls[i].push = push
            gulls[i].p = home + push
        }
        otterUnder = max(0, otterUnder - dt)
        if let p = pointer {
            otterLooks = p.distance(to: otterHome) < 85 * k
            sealsAlert = p.distance(to: Vec2(land.sealRock.cx, land.sealRock.baseY)) < 90 * k
            let py = Hd * 0.6
            pelicanPush += ((abs(p.y - py) < 60 * k ? (p.y > py ? -1.0 : 1.0) : 0) * 14 * k - pelicanPush) * min(1, dt * 2)
        } else {
            otterLooks = false; sealsAlert = false
            pelicanPush -= pelicanPush * min(1, dt * 2)
        }
        // The pelican's dive and the seal's flop land with a splash.
        if crossed(time, dt, Self.pelicanPeriod, Self.pelicanDiveAt + 0.75), let c = pelicanDivePoint(time: time) {
            sea.splash(at: c)
            sea.burst(at: c + Vec2(-3, 0), width: 6, power: 0.25, wind: wind)
        }
        if crossed(time, dt, Self.sealPeriod, 3.4) {
            sea.splash(at: Vec2(land.sealRock.cx + land.sealRock.halfW * 1.05, land.sealRock.baseY + 3))
        }
    }

    /// Whether a moment `at` seconds into each `period` fell inside this step.
    private func crossed(_ time: Double, _ dt: Double, _ period: Double, _ at: Double) -> Bool {
        let t1 = time.truncatingRemainder(dividingBy: period), t0 = t1 - dt
        return t0 < at && t1 >= at
    }

    /// A click: the gulls scatter from it.
    func scatter(from c: Vec2) {
        for i in 0..<gulls.count {
            let away = gulls[i].p - c
            gulls[i].push += away.normalized * (60 * k * max(0.25, 1 - away.length / (260 * k)))
        }
    }

    /// A click near the otter: it dives, and comes up somewhere else in the kelp. True if it did.
    func startleOtter(at c: Vec2) -> Bool {
        guard otterUnder <= 0, c.distance(to: otterHome) < 34 * k else { return false }
        sea.splash(at: otterHome)
        otterSpot = (otterSpot + 1 + rng.int(0, otterSpots.count - 2)) % otterSpots.count
        otterHome = otterSpots[otterSpot]
        otterUnder = 3.2
        return true
    }

    // MARK: Schedules

    static let pelicanPeriod = 83.0, pelicanDiveAt = 9.5, pelicanCross = 24.0
    static let sealPeriod = 131.0

    private func pelicanLine(time: Double) -> (x: Double, y: Double, pass: Int)? {
        let pass = Int((time / Self.pelicanPeriod).rounded(.down))
        let t = time - Double(pass) * Self.pelicanPeriod
        guard t < Self.pelicanCross + 6 else { return nil }
        let u = t / Self.pelicanCross
        let Wd = Double(W)
        // Low along a swell: they ride the lift off its face.
        let y = sea.swellRow(0.5 + 0.1 * BHash.unit(pass, 3), Wd * 0.5) - 7 * k + sin(u * 9) * 3 * k + pelicanPush
        return (Wd + 20 - u * (Wd + 140 * k), y, pass)
    }

    private func pelicanDivePoint(time: Double) -> Vec2? {
        let pass = Int((time / Self.pelicanPeriod).rounded(.down))
        guard pass % 2 == 0 else { return nil }
        let t0 = Double(pass) * Self.pelicanPeriod + Self.pelicanDiveAt
        guard let l = pelicanLine(time: t0) else { return nil }
        return Vec2(l.x + 3 * 15 * k, l.y + 16 * k)
    }

    // MARK: Drawing

    func drawFar(_ s: BSurf, time: Double, night: Double, whales: Bool, storm: Double) {
        let Wd = Double(W), Hd = Double(H)
        let hz = land.hz
        // A ship on the horizon: a container ship one crossing, a sail nearer in the next.
        let cross = 430.0
        let n = Int((time / cross).rounded(.down)), u = time / cross - Double(n)
        if n % 2 == 0 {
            let sp = BArt.ship
            let x = Int(-30 + u * Wd * 0.75)
            s.draw(sp, x: x, y: hz - sp.h + 1, maxDepth: 1)
            if night > 0.4 { s.putBehind(x + sp.w - 4, hz - sp.h, BInk.lamp, 1); s.putBehind(x + 2, hz - 2, BInk.lamp, 1) }
        } else if storm < 0.3 {
            let sp = BArt.sailboat
            let x = Int(Wd * 0.5 - u * Wd * 0.62), y = hz + Int(0.045 * Hd) + Int(sin(time * 1.1) * 1.2)
            s.draw(sp, x: x, y: y - sp.h, flip: true, maxDepth: 5)
            if night > 0.4 { s.putBehind(x + 2, y - sp.h - 1, BInk.lamp, 5) }
        }
        // The whale, in season: a spout that hangs, the arc of a back, the flukes.
        if whales, night < 0.6 {
            let period = 97.0
            let w = Int((time / period).rounded(.down)), t = time - Double(w) * period
            let wx = Int((0.05 + 0.22 * BHash.unit(w, 11)) * Wd), wy = hz + Int((0.035 + 0.05 * BHash.unit(w, 13)) * Hd)
            for b in 0..<2 where t > Double(b) * 7 && t < Double(b) * 7 + 3.2 {
                let blow = Double(b) * 7
                let a = t - blow
                let h = Int(min(1, a / 0.5) * 9 * k)
                for r in 0..<h {
                    let fade = a > 1.4 ? (a - 1.4) / 1.8 : 0
                    for dx in -(r / 3)...(r / 3) where BHash.dither(wx + dx, wy - r) > fade {
                        s.putBehind(wx + dx + Int(a * 1.5), wy - 1 - r, BInk.spout, 5)
                    }
                }
            }
            if t > 2.5, t < 6.5 { let sp = BArt.whaleBack; s.draw(sp, x: wx - 8 + Int((t - 2.5) * 2), y: wy - Int(sin((t - 2.5) / 4 * .pi) * 3), maxDepth: 5) }
            if t > 12, t < 15.5 {
                let sp = BArt.whaleFluke, a = (t - 12) / 3.5
                let rise = Int(sin(a * .pi) * Double(sp.h))
                for r in 0..<min(rise, sp.h) { for c in 0..<sp.w where sp.cells[r * sp.w + c] != 0 { s.putBehind(wx + 8 + c, wy - rise + r, BInk.whale, 5) } }
                s.putBehind(wx + 7, wy, BInk.foam, 5); s.putBehind(wx + 17, wy, BInk.foam, 5)
            }
        }
        // A car crossing the bridge on the coast highway.
        let b = land.bridge
        let carPeriod = 19.0
        let c = Int((time / carPeriod).rounded(.down)), ct = (time - Double(c) * carPeriod) / 6.5
        if ct < 1, BHash.unit(c, 21) < 0.8 {
            let south = BHash.unit(c, 22) < 0.5
            let x = south ? b.x0 + Int(Double(b.x1 - b.x0) * ct) : b.x1 - Int(Double(b.x1 - b.x0) * ct)
            let ink: UInt8 = BHash.unit(c, 23) < 0.4 ? BInk.car : BHash.unit(c, 23) < 0.7 ? BInk.concrete : BInk.ship2
            s.putBehind(x, b.deckY - 1, ink, 4); s.putBehind(x + 1, b.deckY - 1, ink, 4)
            if night > 0.3 { s.putBehind(south ? x + 2 : x - 1, b.deckY - 1, BInk.lamp, 4) }
        }
    }

    func draw(_ s: BSurf, time: Double, night: Double, storm: Double, daylight: Bool) {
        let Wd = Double(W), Hd = Double(H)
        // Cormorants drying their wings.
        for (i, p) in cormorantPerches.enumerated() {
            let spread = Noise.smooth(time * 0.05 + Double(i) * 9, seed: seed &+ 4) > 0.42 && night < 0.5
            let sp = spread ? BArt.cormorantSpread : BArt.cormorantFold
            s.draw(sp, x: p.x - 3, y: p.y - sp.h + 1, flip: i == 1)
        }
        // Seals hauled out; the third flops in now and then and is gone a while.
        let st = time.truncatingRemainder(dividingBy: Self.sealPeriod)
        for (i, at) in sealSpots.enumerated() {
            var p = at
            var up = sealsAlert || Noise.smooth(time * 0.08 + Double(i) * 5, seed: seed &+ 6) > 0.7
            if i == 2 {
                if st > 3.4, st < 42 { continue }
                if st > 1.2, st <= 3.4 { let a = (st - 1.2) / 2.2; p += Vec2(a * 10 * k, a * a * 9 * k); up = true }
                if st >= 42, st < 45 { let a = 1 - (st - 42) / 3; p += Vec2(a * 10 * k, a * 7 * k); up = true }
            }
            let sp = i == 1 ? (up ? BArt.sealDarkUp : BArt.sealDark) : (up ? BArt.sealUp : BArt.sealRest)
            s.draw(sp, x: Int(p.x) - sp.w / 2, y: Int(p.y) - sp.h + 2, flip: i == 2)
        }
        // The otter in the kelp.
        if otterUnder <= 0 {
            let cyc = time.truncatingRemainder(dividingBy: 31)
            let bob = sin(time * 2 * .pi / BigSurSea.period - otterHome.y * 0.21 / k) * 1.6 * k
            var sp = BArt.otterFloat
            if otterLooks { sp = BArt.otterLook }
            else if cyc > 19, cyc < 21.2 { sp = Int(cyc * 4) & 1 == 0 ? BArt.otterRoll : BArt.otterFloat }
            else if cyc < 15, Int(cyc / 2.5) & 1 == 0, Int(time * 7) & 1 == 0 { sp = BArt.otterCrack }
            let x = Int(otterHome.x + sin(time * 0.23) * 4 * k) - sp.w / 2, y = Int(otterHome.y + bob) - sp.h / 2
            s.draw(sp, x: x, y: y)
            if cyc > 19, cyc < 21.2 { s.putWater(x - 2, y + 4, BInk.foam); s.putWater(x + sp.w + 1, y + 3, BInk.foam); s.putWater(x + 5, y + 5, BInk.foamShade) }
        }
        // Dolphins riding a swell, leaping one after another.
        let dPeriod = 143.0
        let dn = Int((time / dPeriod).rounded(.down)), dt = time - Double(dn) * dPeriod
        if dt > 30, dt < 44, night < 0.7 {
            let u = (dt - 30) / 14
            for i in 0..<3 {
                let ph = (dt * 0.75 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
                guard ph < 0.62 else { continue }
                let a = ph / 0.62
                let x = Wd * (0.06 + 0.42 * u) + Double(i) * 17 * k, y = Hd * 0.55 + Double(i) * 2 - sin(a * .pi) * 8 * k
                if a < 0.33 { s.draw(BArt.dolphinUp, x: Int(x), y: Int(y), maxDepth: 5) }
                else if a < 0.66 { s.draw(BArt.dolphinTop, x: Int(x), y: Int(y), maxDepth: 5) }
                else { s.draw(BArt.dolphinUp, x: Int(x) + 2, y: Int(y), flip: true, maxDepth: 5) }
                if a < 0.12 || a > 0.88 { s.putSea(Int(x) + 2, Int(Hd * 0.55) + i * 2 + 3, BInk.foam); s.putSea(Int(x) + 4, Int(Hd * 0.55) + i * 2 + 4, BInk.foam) }
            }
        }
        // Pelicans in a line along the swell; one folds and dives.
        if let l = pelicanLine(time: time), night < 0.8 {
            let t = time - Double(l.pass) * Self.pelicanPeriod
            for i in 0..<6 {
                var x = l.x + Double(i) * 15 * k, y = l.y + Double(i) * 1.5 + sin(time * 1.3 + Double(i)) * 1.2
                var sp = Int(time * 3 + Double(i) * 0.6) % 9 < 2 ? BArt.pelicanFlap : BArt.pelicanGlide
                if i == 3, l.pass % 2 == 0, t > Self.pelicanDiveAt {
                    let a = t - Self.pelicanDiveAt
                    if a < 0.75 { sp = BArt.pelicanDive; x = l.x + 45 * k + (t - a - Self.pelicanDiveAt) ; y = l.y + a / 0.75 * 16 * k
                        if let c = pelicanDivePoint(time: time) { x = c.x; y = c.y - 16 * k + a / 0.75 * 14 * k }
                    } else if a < 2 { continue } else if a < 14, let c = pelicanDivePoint(time: time) { sp = BArt.pelicanSit; x = c.x; y = c.y - 2 + sin(time * 2) } else { continue }
                }
                s.draw(sp, x: Int(x), y: Int(y) - sp.h / 2, maxDepth: 8)
            }
        }
        // The surfer in the cove, some waves, by day.
        if daylight, storm < 0.3 { drawSurfer(s, time: time) }
        // A condor (or a red-tail) turning on the updraft over the cliffs.
        let ca = time * 2 * .pi / 17
        let cc = Vec2(Wd * (0.78 + 0.07 * Noise.wander(time * 0.01, seed: seed &+ 8)), Hd * (0.14 + 0.05 * Noise.wander(time * 0.013, seed: seed &+ 9)))
        let cp = cc + Vec2(cos(ca) * 0.085 * Wd, sin(ca) * 0.045 * Hd)
        let facing = abs(sin(ca))
        if night < 0.75 {
            let sp = facing > 0.8 ? BArt.condorWide : facing > 0.35 ? BArt.condorBank : BArt.condorEdge
            s.draw(sp, x: Int(cp.x) - sp.w / 2, y: Int(cp.y) - 1, flip: cos(ca) < 0)
        }
        // The hawk on its post, looking about.
        let hk = BArt.hawkSit
        let look = Noise.smooth(time * 0.3, seed: seed &+ 10) > 0.5
        s.draw(hk, x: land.post.x - (look ? 2 : 1), y: land.post.top - hk.h, flip: look)
        // Gulls.
        for (i, g) in gulls.enumerated() where night < 0.85 {
            let sp = Int(time * 4 + Double(i) * 1.7) & 3 < 2 ? BArt.gullA : BArt.gullB
            s.draw(sp, x: Int(g.p.x) - 3, y: Int(g.p.y) - 1)
        }
    }

    private func drawSurfer(_ s: BSurf, time: Double) {
        let T = BigSurSea.period
        let m = Int((time / T).rounded(.down)), q = time / T - Double(m)
        let rides = BHash.unit(m, 31) < 0.3
        let span = Double(W - land.coveX0)
        let wait = Vec2(Double(land.coveX0) + 0.2 * span, land.shore[min(W - 1, land.coveX0 + Int(0.2 * span))] + 0.12 * Double(H))
        guard rides, q > 0.5 else {
            if BHash.unit(m / 9, 33) < 0.6 { s.draw(BArt.surferWait, x: Int(wait.x), y: Int(wait.y + sin(time * 1.2) * 1.5)) }
            return
        }
        // Riding just ahead of the curl as it peels along the beach.
        let broke = max(0, (q - 0.66) / 0.34)
        let t = clamp((broke / 0.85 - 0.08) / 0.72 + 0.06, 0.02, 0.9)
        let x = land.coveX0 + Int(t * span)
        let y = land.shore[min(W - 1, x)] + 0.135 * Double(H) * pow(1 - q, 1.15)
        let sp = BArt.surferRide
        s.draw(sp, x: x, y: Int(y) - sp.h + 1)
        s.putWater(x - 1, Int(y) + 1, BInk.foam); s.putWater(x - 2, Int(y), BInk.foam)
    }
}
