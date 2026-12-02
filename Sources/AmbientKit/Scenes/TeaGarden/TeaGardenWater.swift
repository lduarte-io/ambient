import Foundation

// The pond: a mirror that wobbles, ice that grows in from the rim, koi as moving colour under the surface,
// rings, cracks, what floats, the lotus, the bridge and its reflection, and the bamboo spout that fills,
// tips with a splash and rocks back.

struct TGRing { var c: Vec2; var r: Double; var grow: Double; var age: Double; var life: Double }
struct TGKoi { var p: Vec2; var heading: Double; var speed: Double; var seed: UInt64; var body: UInt8; var patch: UInt8; var len: Double; var rise: Double; var dodge = 0.0 }
struct TGCrack { var a: Vec2; var b: Vec2; var age: Double }
struct TGFloater { var p: Vec2; var ink: UInt8; var age: Double; var life: Double; var big: Bool }
struct TGPad { var p: Vec2; var r: Double; var flower: Bool; var seed: Double }

final class TGWater {
    let geo: TGGeo
    let garden: TGGarden
    var rng: SplitMix64
    var koi: [TGKoi] = []
    /// Bounded lists, each a ring: a new one takes the oldest's place.
    var rings: [TGRing] = []
    var clickRings: [TGRing] = []
    var cracks: [TGCrack] = []
    var floaters: [TGFloater] = []
    private var ringNext = 0, clickNext = 0, crackNext = 0, floatNext = 0
    static let ringCap = 28, clickRingCap = 14, crackCap = 96, floaterCap = 150
    var pads: [TGPad] = []
    var hand: Vec2?

    /// The spout: how full (0…1), and its arm's angle (positive = mouth raised).
    var spoutFill = 0.0
    var spoutAngle = 0.45
    var spoutPhase = 0   // 0 filling, 1 tipping, 2 pouring, 3 rocking back
    var spoutClock = 0.0
    var tips = 0
    static let spoutRest = 0.42, spoutDown = -0.5, spoutLength = 38.0
    /// Where the pour meets the pond.
    var spoutSplash: Vec2 {
        let a = Self.spoutDown
        return geo.spout + Vec2(-cos(a), -sin(a)) * (Self.spoutLength * geo.u * 0.62) + Vec2(-1.5 * geo.u, 4 * geo.u)
    }

    init(geo: TGGeo, garden: TGGarden, seed: UInt64) {
        self.geo = geo
        self.garden = garden
        rng = SplitMix64(seed: seed)
        let bodies: [(UInt8, UInt8)] = [(TG.koiRed, TG.koiWhite), (TG.koiWhite, TG.koiRed), (TG.koiGold, 0), (TG.koiWhite, TG.koiBlack),
                                        (TG.koiRed, 0), (TG.koiBlack, TG.koiGold), (TG.koiWhite, TG.koiGold), (TG.koiGold, TG.koiWhite)]
        let n = geo.W < 330 ? 5 : 8
        for k in 0..<n {
            let p = randomPondPoint(maxRim: 170)
            koi.append(TGKoi(p: p, heading: rng.range(0, 2 * .pi), speed: rng.range(7, 13) * geo.u, seed: rng.next(),
                             body: bodies[k % bodies.count].0, patch: bodies[k % bodies.count].1, len: rng.range(13, 19) * geo.u, rise: 0))
        }
        for k in 0..<11 {
            var p = randomPondPoint(maxRim: 205)
            // Keep the pads to the near water, clear of the bridge.
            var tries = 0
            while (p.y < geo.pondC.y - 2 * geo.u || p.x < geo.bridgeX1 - 10 * geo.u) && tries < 30 { p = randomPondPoint(maxRim: 205); tries += 1 }
            pads.append(TGPad(p: p, r: rng.range(3.2, 5.6) * geo.u, flower: k % 3 == 0, seed: rng.unit()))
        }
    }

    @inline(__always) func inPond(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < geo.W && y < geo.H && garden.kind[y * geo.W + x] == TGKind.pond
    }
    @inline(__always) func rimAt(_ p: Vec2) -> Int {
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < geo.W, y < geo.H else { return 255 }
        return garden.kind[y * geo.W + x] == TGKind.pond ? Int(garden.rim[y * geo.W + x]) : 255
    }

    func randomPondPoint(maxRim: Int) -> Vec2 {
        for _ in 0..<60 {
            let p = Vec2(geo.pondC.x + rng.range(-1, 1) * geo.pondR.x, geo.pondC.y + rng.range(-1, 1) * geo.pondR.y)
            if rimAt(p) <= maxRim { return p }
        }
        return Vec2(geo.pondC.x + geo.pondR.x * 0.3, geo.pondC.y + geo.pondR.y * 0.45)
    }

    private func push<T>(_ a: inout [T], _ v: T, cap: Int, next: inout Int) {
        if a.count < cap { a.append(v) } else { a[next % cap] = v; next = (next + 1) % cap }
    }

    func rainRing(at p: Vec2) {
        push(&rings, TGRing(c: p, r: 0.5, grow: 9 * geo.u, age: 0, life: 0.9), cap: Self.ringCap, next: &ringNext)
    }
    func ring(at p: Vec2, size: Double, life: Double) {
        push(&rings, TGRing(c: p, r: 0.5, grow: size / life, age: 0, life: life), cap: Self.ringCap, next: &ringNext)
    }
    /// A pebble: three rings, one after another.
    func drop(at p: Vec2) {
        for k in 0..<3 {
            push(&clickRings, TGRing(c: p, r: 0.5, grow: 16 * geo.u, age: -0.35 * Double(k), life: 2.6), cap: Self.clickRingCap, next: &clickNext)
        }
    }
    /// A crack in the ice: a star of jagged lines that refreezes.
    func crack(at p: Vec2) {
        let arms = 5
        let a0 = rng.range(0, 2 * .pi)
        for k in 0..<arms {
            var q = p
            var a = a0 + Double(k) * 2 * .pi / Double(arms) + rng.range(-0.3, 0.3)
            for _ in 0..<2 {
                let n = q + Vec2(cos(a), sin(a) * 0.5) * (rng.range(5, 11) * geo.u)
                push(&cracks, TGCrack(a: q, b: n, age: 0), cap: Self.crackCap, next: &crackNext)
                q = n; a += rng.range(-0.7, 0.7)
            }
        }
    }
    func float(_ p: Vec2, ink: UInt8, big: Bool) {
        push(&floaters, TGFloater(p: p, ink: ink, age: 0, life: rng.range(70, 130), big: big), cap: Self.floaterCap, next: &floatNext)
    }
    func tipSpout() {
        if spoutPhase == 0 || spoutPhase == 3 { spoutPhase = 1; spoutClock = 0 }
    }

    // MARK: Update

    func update(dt: Double, time: Double, wind: Double, ice: Double, rain: Double, cold: Double) {
        for i in rings.indices { rings[i].age += dt; rings[i].r += rings[i].grow * dt }
        for i in clickRings.indices where clickRings[i].age < clickRings[i].life {
            clickRings[i].age += dt
            if clickRings[i].age > 0 { clickRings[i].r += clickRings[i].grow * dt }
        }
        for i in cracks.indices { cracks[i].age += dt }

        // The koi: wander, keep off the rim, come to the hand; slow shadows under winter's ice.
        let slow = 1 - 0.72 * ice
        for i in koi.indices {
            var k = koi[i]
            k.heading += Noise.wander(time * 0.21, seed: k.seed) * 1.1 * dt
            let dir = Vec2.angle(k.heading)
            let ahead = k.p + Vec2(dir.x, dir.y * 0.5) * (14 * geo.u)
            k.dodge = max(0, k.dodge - dt)
            if k.dodge > 0 {
                // Swimming clear of something it met (the islet, a stone): no steering for a moment.
            } else if rimAt(ahead) > 200 {
                let home = (geo.pondC + Vec2(geo.pondR.x * 0.25 * sin(Double(i)), geo.pondR.y * 0.3)) - k.p
                k.heading += angleDelta(from: k.heading, to: Vec2(home.x, home.y * 2).heading) * min(1, 3.2 * dt)
            } else if let h = hand, rimAt(h) < 250 || h.distance(to: geo.pondC) < geo.pondR.x {
                let to = h - k.p
                if to.length > 7 * geo.u {
                    k.heading += angleDelta(from: k.heading, to: Vec2(to.x, to.y * 2).heading) * min(1, 1.9 * dt)
                }
            }
            let sp = k.speed * slow * (hand != nil && ice < 0.3 ? 1.5 : 1)
            let n = k.p + Vec2(dir.x, dir.y * 0.5) * (sp * dt)
            if rimAt(n) < 252 { k.p = n } else if k.dodge <= 0 {
                // Blocked: turn well away and swim on that way a moment, so no koi is caught behind the islet.
                k.heading += .pi * rng.range(0.55, 0.95) * (rng.chance(0.5) ? 1 : -1)
                k.dodge = rng.range(1.0, 2.2)
            } else { k.heading += 2.4 * dt }
            k.rise = max(0, k.rise - dt)
            if ice < 0.3, rng.chance(dt / 26) {
                k.rise = 1.2
                ring(at: k.p + Vec2(dir.x, dir.y * 0.5) * (2 * geo.u), size: 7 * geo.u, life: 1.4)
            }
            koi[i] = k
        }

        // What floats slides on the wind and rafts up against the lee shore; the hand's breath parts it.
        for i in floaters.indices where floaters[i].age < floaters[i].life {
            var fl = floaters[i]
            fl.age += dt
            var v = Vec2(wind * 3.2 * geo.u, sin(time * 0.3 + Double(i)) * 0.5 * geo.u)
            if let h = hand {
                let d = fl.p - h
                let l = d.length
                if l < 26 * geo.u, l > 0.01 { v += d * (1 / l) * (26 * geo.u - l) * 1.6 }
            }
            let nx = Vec2(fl.p.x + v.x * dt, fl.p.y)
            if rimAt(nx) < 250 { fl.p = nx }
            let ny = Vec2(fl.p.x, fl.p.y + v.y * dt)
            if rimAt(ny) < 250 { fl.p = ny }
            floaters[i] = fl
        }

        // The spout.
        spoutClock += dt
        switch spoutPhase {
        case 0:
            spoutFill += dt / (9.5 - 4 * rain) * (1 - 0.85 * cold)
            spoutAngle += (Self.spoutRest - spoutAngle) * approach(dt, 0.2)
            if spoutFill >= 1 { spoutPhase = 1; spoutClock = 0 }
        case 1:
            spoutAngle -= 4.2 * dt
            if spoutAngle <= Self.spoutDown {
                spoutAngle = Self.spoutDown; spoutPhase = 2; spoutClock = 0; tips += 1
                ring(at: spoutSplash, size: 13 * geo.u, life: 1.7)
                ring(at: spoutSplash + Vec2(-5 * geo.u, 2 * geo.u), size: 8 * geo.u, life: 1.2)
            }
        case 2:
            spoutFill = max(0, spoutFill - dt * 2.5)
            if spoutClock > 0.55 { spoutPhase = 3; spoutClock = 0; spoutFill = 0 }
        default:
            // Rocks back past rest and settles.
            let t = spoutClock
            spoutAngle = Self.spoutRest + (Self.spoutDown - Self.spoutRest) * exp(-t * 3.2) * cos(t * 7.5)
            if t > 1.6 { spoutPhase = 0; spoutClock = 0 }
        }
    }

    // MARK: Draw

    /// The mirror: each row of water shows the garden above it, a shade deeper, slid sideways by the
    /// ripple; ice grows in from the rim over it.
    func drawMirror(_ f: TGFrame, time: Double, ice: Double) {
        let W = geo.W, ink = f.ink, rim = garden.rim
        let my = geo.mirrorY
        let depth = Float(max(1, geo.H - my))
        let ripple = geo.u * (1 - 0.8 * ice)
        let iceCut = ice > 0.02 ? Int((1 - ice * 0.62) * 254) : 999
        TG.reflected.withUnsafeBufferPointer { refl in
            for s in garden.pondSpans {
                let y = Int(s.y)
                let d = max(1, y - my)
                let src = my - Int(Double(d) * 1.45)
                let wob = Int(((sin(Double(y) * 0.55 + time * 1.7) * 1.3 + sin(Double(y) * 0.21 - time * 0.9) * 1.2) * ripple).rounded())
                // The reflection lies in horizontal dashes (water's own grain), thinning toward the viewer.
                let near = Float(d) / depth
                let rowOn = near < 0.2 ? y % 3 != 2 : (near < 0.42 ? (y & 1) == 0 : y % 3 == 0)
                let row = y * W, srow = max(0, src) * W
                let slide = y &* 5 &+ Int(time * 2.5)
                for x in Int(s.x0)..<Int(s.x1) {
                    let i = row + x
                    let r = Int(rim[i])
                    if r + ((x &* 7 &+ y &* 13) & 15) > iceCut {
                        ink[i] = r > 238 ? TG.snow0 : (r < iceCut + 10 || (x &* 31 &+ y &* 17) % 29 == 0 ? TG.ice0 : TG.ice1)
                    } else if rowOn, src >= 0, (x &+ slide) % 19 < 15 {
                        ink[i] = refl[Int(ink[srow + min(W - 1, max(0, x + wob))])]
                    }
                }
            }
        }
    }

    @inline(__always) private func wet(_ f: TGFrame, _ x: Int, _ y: Int, _ c: UInt8) {
        if inPond(x, y) { f.ink[y * geo.W + x] = c }
    }
    @inline(__always) private func isOpen(_ f: TGFrame, _ x: Int, _ y: Int) -> Bool {
        inPond(x, y) && f.ink[y * geo.W + x] != TG.ice0 && f.ink[y * geo.W + x] != TG.ice1
    }

    func drawLife(_ f: TGFrame, time: Double, ice: Double, yp: Double, light: Double) {
        let u = geo.u
        // Glints of the sun: short bright dashes that slide (by day and at dusk only).
        if ice < 0.9, light < 1.2 {
            for k in 0..<Int(22 * geo.Wd / 576) {
                let y = Int(geo.pondC.y + (tgUnit(k, 5) * 2 - 1) * geo.pondR.y)
                let x = Int(geo.pondC.x + sin(time * (0.05 + 0.04 * tgUnit(k, 6)) + Double(k) * 1.7) * geo.pondR.x)
                if sin(time * 1.3 + Double(k) * 2.1) > 0.2 {
                    for d in 0..<max(2, Int(3 * u)) where isOpen(f, x + d, y) { f.ink[y * geo.W + x + d] = TG.water2 }
                }
            }
        }
        // The koi.
        for k in koi {
            let dir = Vec2.angle(k.heading)
            let under = !isOpen(f, Int(k.p.x), Int(k.p.y))
            for pass in 0..<2 {
                for s in 0..<6 {
                    let t = Double(s) / 5
                    let wig = sin(time * 5 * (0.4 + k.speed / (12 * u)) * (1 - 0.6 * ice) + t * 3.2 + Double(k.seed & 15)) * t * 1.6 * u
                    let c = k.p - Vec2(dir.x, dir.y * 0.5) * (t * k.len) + Vec2(-dir.y, dir.x * 0.5) * wig
                    let r = (s == 5 ? 1.5 : (2.3 - abs(t - 0.3) * 1.9)) * u * (k.len / (15 * u))
                    let body: UInt8 = under ? TG.water0 : (pass == 0 ? TG.koiBlack : ((s == 1 || s == 3) && k.patch != 0 ? k.patch : k.body))
                    let o = pass == 0 ? 1.0 : 0.0
                    let ri = max(0, Int((r + (pass == 0 ? 0.4 : 0)).rounded()))
                    for dy in -ri...ri {
                        for dx in -ri...ri where dx * dx + dy * dy <= ri * ri + 1 {
                            let x = Int(c.x + o) + dx, y = Int(c.y + o * 0.6) + dy / 2
                            if under { if ((x + y) & 1) == 0, inPond(x, y) { f.ink[y * geo.W + x] = TG.iceCrack } }
                            else { wet(f, x, y, body) }
                        }
                    }
                }
                if under { break }
            }
            if k.rise > 0.6, !under { wet(f, Int(k.p.x + dir.x * 2 * u), Int(k.p.y + dir.y * u), TG.koiWhite) }
        }
        // Lotus and lily pads; the lotus opens by day.
        let padAmount = tgRamp(yp, 0.20, 0.30) * (1 - tgRamp(yp, 0.58, 0.68))
        if padAmount > 0.05 {
            let flowers = tgRamp(yp, 0.31, 0.345) * (1 - tgRamp(yp, 0.47, 0.50))
            for (k, p) in pads.enumerated() where Double(k) / Double(pads.count) < padAmount * 1.2 {
                let bob = Vec2(sin(time * 0.4 + p.seed * 9) * 1.2 * u, 0)
                let c = p.p + bob
                let rx = p.r * min(1, padAmount * 1.3), ry = rx * 0.5
                for y in ifloor(c.y - ry - 1)...ifloor(c.y + ry + 1) {
                    for x in ifloor(c.x - rx - 1)...ifloor(c.x + rx + 1) {
                        let dx = (Double(x) + 0.5 - c.x) / rx, dy = (Double(y) + 0.5 - c.y) / ry
                        let d = dx * dx + dy * dy
                        if d > 1.25 || !inPond(x, y) { continue }
                        if dx > 0.2, abs(dy) < 0.18 { continue } // the notch
                        f.ink[y * geo.W + x] = d > 1 ? TG.outline : (dx + dy < -0.3 ? TG.pad1 : TG.pad0)
                    }
                }
                if p.flower, flowers > 0.3 {
                    let openNow = light < 0.9
                    let fx = Int(c.x), fy = Int(c.y - ry)
                    if openNow {
                        for dx in -2...2 { f.plot(fx + dx, fy - 1 - (abs(dx) == 2 ? 1 : 0), abs(dx) == 1 ? TG.bloom1 : TG.lotus) }
                        f.plot(fx - 1, fy - 2, TG.lotus); f.plot(fx + 1, fy - 2, TG.lotus); f.plot(fx, fy - 3, TG.bloom1)
                        f.plot(fx, fy - 2, TG.yellow)
                    } else {
                        f.plot(fx, fy - 1, TG.bloom1); f.plot(fx, fy - 2, TG.lotus); f.plot(fx, fy - 3, TG.bloom0)
                    }
                }
            }
        }
        // What floats.
        for fl in floaters where fl.age < fl.life {
            let x = Int(fl.p.x), y = Int(fl.p.y)
            guard inPond(x, y) else { continue }
            f.ink[y * geo.W + x] = fl.ink
            if fl.big, inPond(x + 1, y) { f.ink[y * geo.W + x + 1] = fl.ink }
        }
        // Rings (open water), cracks (ice).
        for r in rings where r.age < r.life { drawRing(f, r, bright: false) }
        for r in clickRings where r.age > 0 && r.age < r.life { drawRing(f, r, bright: true) }
        for c in cracks where c.age < 14 {
            let d = c.b - c.a
            let steps = max(1, Int(max(abs(d.x), abs(d.y)) * 1.5))
            for k in 0...steps {
                let p = c.a + d * (Double(k) / Double(steps))
                let x = Int(p.x), y = Int(p.y)
                guard inPond(x, y) else { continue }
                // Refreezing: the line thins out before it goes.
                if c.age > 9, tgHash(x, y, 77) < Float((c.age - 9) / 5) { continue }
                f.ink[y * geo.W + x] = c.age < 0.5 ? TG.snow1 : TG.iceCrack
            }
        }
    }

    private func drawRing(_ f: TGFrame, _ r: TGRing, bright: Bool) {
        let fade = r.age / r.life
        let n = max(12, Int(r.r * 5))
        for k in 0..<n {
            if fade > 0.55, (k & 1) == 0 { continue }
            if fade > 0.8, (k & 3) != 1 { continue }
            let a = Double(k) / Double(n) * 2 * .pi
            let x = Int(r.c.x + cos(a) * r.r), y = Int(r.c.y + sin(a) * r.r * 0.45)
            guard inPond(x, y) else { continue }
            let i = y * geo.W + x
            if f.ink[i] == TG.ice0 || f.ink[i] == TG.ice1 { continue }
            f.ink[i] = bright && fade < 0.5 ? TG.snow1 : TG.water2
        }
    }

    /// The bridge, and under it its own reflection, broken by the ripple.
    func drawBridge(_ f: TGFrame, time: Double, snow: Double, ice: Double) {
        let W = geo.W, foot = Int(geo.bridgeFootY)
        let snowy = snow > 0.25
        for b in garden.bridge where b.ink != TG.outline {
            let y = Int(b.y), x = Int(b.x)
            let ry = foot + Int(Double(foot - y) * 0.62) + 2
            let wob = Int((sin(Double(ry) * 0.6 + time * 1.7) * 1.6 * geo.u * (1 - 0.8 * ice)).rounded())
            let rx = x + wob
            if ((rx + ry) & 1) == 0, inPond(rx, ry), f.ink[ry * W + rx] != TG.ice1, f.ink[ry * W + rx] != TG.ice0 {
                f.ink[ry * W + rx] = b.ink == TG.verm2 ? TG.verm1 : TG.verm0
            }
        }
        for b in garden.bridge {
            f.ink[Int(b.y) * W + Int(b.x)] = snowy && b.top == 1 ? TG.snow1 : b.ink
            if snowy, b.top == 1, snow > 0.5, b.y > 0 { f.ink[(Int(b.y) - 1) * W + Int(b.x)] = TG.snow1 }
        }
    }

    /// The bamboo spout (shishi-odoshi): a feed pipe on its post trickles into a jointed bamboo arm that
    /// pivots between two posts; full, it tips and pours into the pond, then rocks back and its tail
    /// knocks the stone under it.
    func drawSpout(_ f: TGFrame, time: Double, cold: Double) {
        let u = geo.u, P = geo.spout
        let thick = max(2.5, 4.6 * u)
        let L = Self.spoutLength * u
        // The knocker stone the tail strikes.
        let knock = P + Vec2(13 * u, 8 * u)
        f.blob(knock.x, knock.y, 4.5 * u, 2.6 * u, dark: TG.stone0, mid: TG.stone1, light: TG.stone2, rim: TG.outline, seed: 65, flatBase: true)
        // The far post; the feed pipe on its own post, and the trickle from it.
        let postW = max(1.5, 2.6 * u)
        f.stroke(P + Vec2(-1.4 * u, -4 * u), P + Vec2(-1.4 * u, 11 * u), width: postW, fill: TG.wood0, edge: TG.outline)
        let feedPost = P + Vec2(22 * u, -17 * u)
        f.stroke(feedPost, feedPost + Vec2(0, 29 * u), width: postW, fill: TG.bamboo1, edge: TG.outline)
        let feedEnd = P + Vec2(-20 * u, -15 * u)
        f.stroke(feedPost + Vec2(2 * u, 0), feedEnd, width: max(1.5, 2.6 * u), fill: TG.bamboo1, edge: TG.outline)
        f.line(feedPost + Vec2(2 * u, -1), feedEnd + Vec2(1, -1), TG.bamboo2)
        let a = spoutAngle
        let dir = Vec2(-cos(a), -sin(a))
        let mouth = P + dir * (L * 0.62)
        let tail = P - dir * (L * 0.38)
        if spoutPhase == 0 || spoutPhase == 3 {
            let top = Int(feedEnd.y) + 2, bottom = Int(mouth.y) - 2
            if bottom > top {
                for y in top...bottom where cold < 0.5 || (y + Int(time * 9)) % 7 == 0 {
                    f.plot(Int(feedEnd.x) + (((y + Int(time * 14)) & 3) == 0 ? 1 : 0), y, TG.water2)
                }
            }
        }
        // The arm: a thick bamboo tube, lit along its top, joints ringed dark, the mouth cut open.
        f.stroke(tail, mouth, width: thick, fill: TG.bamboo1, edge: TG.outline)
        let n = dir.perpendicular
        f.line(tail + n * (thick * 0.25), mouth + n * (thick * 0.25), TG.bamboo2)
        for j in stride(from: 0.18, through: 0.81, by: 0.31) {
            let q = Vec2.lerp(tail, mouth, j)
            f.line(q + n * (thick * 0.5), q - n * (thick * 0.5), TG.bamboo0)
        }
        f.disc(mouth.x, mouth.y, max(1, thick * 0.45), TG.outline)
        f.plot(Int(mouth.x), Int(mouth.y), TG.bamboo0)
        // The near post and the pin it turns on.
        f.stroke(P + Vec2(1.6 * u, -3 * u), P + Vec2(1.6 * u, 12 * u), width: postW, fill: TG.wood1, edge: TG.outline)
        f.disc(P.x + 0.5 * u, P.y, max(1, 1.2 * u), TG.wood0)
        // The pour into the pond, and its spray.
        if spoutPhase == 2 || (spoutPhase == 1 && spoutAngle < -0.2) {
            let splash = spoutSplash
            let drop = max(2, Int(splash.y - mouth.y))
            for k in 0..<drop {
                let q = mouth + Vec2(-Double(k) * 0.25 - 0.5 * u, Double(k))
                f.plot(Int(q.x), Int(q.y), TG.water2)
                if k % 2 == 0 { f.plot(Int(q.x) - 1, Int(q.y), TG.snow1) }
            }
            for k in 0..<7 {
                let sp = splash + Vec2((tgUnit(k + Int(time * 20), 9) - 0.5) * 14 * u, -tgUnit(k + Int(time * 20), 10) * 6 * u)
                if inPond(Int(sp.x), Int(sp.y)) || k < 3 { f.plot(Int(sp.x), Int(sp.y), TG.snow1) }
            }
        }
    }
}
