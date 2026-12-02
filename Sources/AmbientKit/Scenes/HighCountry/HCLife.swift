import Foundation

// The living things: the cottonwood's birds (they lift when the hand comes near), the fox that trots the
// fence line and pounces head-first into the snow, the elk crossing in autumn and the bull's bugle, the
// marmot on its boulder, the hawk's circle, the owl, the hare, the hummingbird, the bluebird on the fence,
// and their tracks in the snow. Every list is bounded; the oldest makes room.

final class HCLife {
    let geo: HCGeometry
    var rng: SplitMix64
    var hand: Vec2?
    var handShown = Vec2.zero
    var handAlpha = 0.0

    struct Bird { var p: Vec2; var v: Vec2; var perch: Int; var air: Double; var seed: Double }
    var birds: [Bird] = []
    var perches: [Vec2] = []

    enum FoxState { case away, trot, listen, leap, dive, rise }
    var foxState = FoxState.away
    var fox = Vec2.zero
    var foxDir = 1.0
    var foxClock = 0.0
    var foxNext = 20.0
    var foxLeapFrom = Vec2.zero
    var foxStep = 0.0
    /// How long this listen lasts, chosen once as it sits (never re-rolled per step).
    var foxListen = 2.0

    struct Track { var x: Int16; var y: Int16; var age: Float }
    var tracks: [Track] = []
    static let maxTracks = 240
    var trackCursor = 0

    struct Elk { var x: Double; var y: Double; var bull: Bool; var pause: Double; var phase: Double; var headUp: Double }
    var elk: [Elk] = []
    var elkNext = 12.0
    var bugle = 0.0
    struct Puff { var p: Vec2; var age: Double; var life: Double; var smoke: Bool; var seed: Double }
    var puffs: [Puff] = []
    static let maxPuffs = 40

    var marmotUp = 0.0       // > 0 while sitting up
    var marmotHidden = 0.0   // > 0 while down its hole
    var hawkPhase = 0.0
    var owlTurn = 0.0
    var owlPerch = 0
    var hare: Vec2?
    var hareDir = 1.0
    var hareNext = 30.0
    var hareHop = 0.0
    var hummer = Vec2.zero
    var hummerTarget = Vec2.zero
    var hummerStay = 0.0
    var bluePost = 0
    var blue = Vec2.zero
    var blueAir = 0.0
    var blueNext = 6.0
    /// Robins working the near grass in spring and summer: a hop or two, a stop, a pull at a worm.
    struct Robin { var p: Vec2; var dir: Double; var hop: Double; var rest: Double; var peck: Double; var air: Double; var v: Vec2 }
    var robins: [Robin] = []
    struct Flushed { var p: Vec2; var v: Vec2; var age: Double }
    var flushed: [Flushed] = []
    static let maxFlushed = 12

    init(geo: HCGeometry, land: HCLand, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        // (Tall: the crown may reach past the frame's edge; the birds keep to the boughs inside it.)
        perches = geo.tall ? land.perches.filter { $0.x >= 3 && $0.x < Double(geo.width) - 3 && $0.y >= 3 } : land.perches
        if perches.isEmpty { perches = [geo.treeBase + Vec2(0, -geo.treeHeight * 0.6)] }
        for k in 0..<6 {
            let i = (k * 3) % perches.count
            birds.append(Bird(p: perches[i], v: .zero, perch: i, air: 0, seed: rng.range(0, 6.28)))
        }
        tracks.reserveCapacity(Self.maxTracks)
        puffs.reserveCapacity(Self.maxPuffs + 1)
        flushed.reserveCapacity(Self.maxFlushed + 1)
        elk.reserveCapacity(8)
        hummer = geo.rock + Vec2(30 * geo.unit, 20 * geo.unit); hummerTarget = hummer
        for _ in 0..<3 { robins.append(Robin(p: robinSpot(), dir: rng.chance(0.5) ? 1 : -1, hop: 0, rest: rng.range(0, 2), peck: 0, air: 0, v: .zero)) }
        bluePost = land.fencePosts.count / 2
        if !land.fencePosts.isEmpty { blue = land.fencePosts[bluePost] }
    }

    // MARK: Birds of the tree

    func startle(from p: Vec2) {
        for i in birds.indices where birds[i].air <= 0 {
            let away = (birds[i].p - p).normalized
            birds[i].v = Vec2(away.x * 30 + rng.range(-20, 20), -rng.range(18, 40)) * geo.unit
            birds[i].air = rng.range(3.5, 8)
        }
    }

    func updateBirds(dt: Double, time: Double) {
        for i in birds.indices {
            var b = birds[i]
            if b.air > 0 {
                b.air -= dt
                let home = perches[b.perch]
                // (Tall: the tree stands near the right edge; the birds' circle keeps inside the frame.)
                var c = geo.treeBase + Vec2(0, -geo.treeHeight * 0.95)
                if geo.tall { c.x = min(c.x, Double(geo.width) - 72 * geo.unit) }
                let goal = b.air < 1.6 ? home : c + Vec2(cos(time * 1.3 + b.seed) * 70, sin(time * 1.9 + b.seed) * 26 - 30) * geo.unit
                let want = (goal - b.p).normalized * (46 * geo.unit)
                b.v = b.v + (want - b.v) * approach(dt, 0.5)
                b.p += b.v * dt
                if b.air <= 0 { b.p = home; b.v = .zero; b.perch = rng.int(0, perches.count - 1) }
                if b.air <= 0 { b.p = perches[b.perch] }
            } else if rng.chance(dt / 40) {
                b.perch = rng.int(0, perches.count - 1); b.air = 2.2; b.v = Vec2(0, -12 * geo.unit)
            }
            birds[i] = b
        }
    }

    func drawBirds(_ f: HCFrame, time: Double, winter: Bool, night: Double = 0) {
        for (k, b) in birds.enumerated() where b.air > 0 || night < 0.6 {
            let x = Int(b.p.x), y = Int(b.p.y)
            let body: UInt8 = winter ? HInk.chick : (k % 3 == 0 ? HInk.bluebird : HInk.bird)
            let breast: UInt8 = winter ? HInk.fWhite : (k % 3 == 0 ? HInk.robin : HInk.robin)
            if b.air > 0 {
                let up = sin(time * 16 + b.seed) > 0
                f.plot(x, y, body); f.plot(x - 1, y + (up ? -1 : 1), body); f.plot(x + 1, y + (up ? -1 : 1), body)
                f.plot(x - 2, y + (up ? -2 : 0), body); f.plot(x + 2, y + (up ? -2 : 0), body)
            } else {
                f.plot(x, y - 2, winter ? HInk.bird : body); f.plot(x, y - 1, body); f.plot(x - 1, y - 1, body); f.plot(x + 1, y - 1, breast); f.plot(x - 2, y, body)
            }
        }
    }

    // MARK: The fox and the tracks

    func track(_ p: Vec2) {
        let t = Track(x: Int16(clamp(p.x, 0, 30000)), y: Int16(clamp(p.y, 0, 30000)), age: 0)
        if tracks.count < Self.maxTracks { tracks.append(t) } else { tracks[trackCursor] = t; trackCursor = (trackCursor + 1) % Self.maxTracks }
    }

    func updateFox(dt: Double, time: Double, wintry: Bool, snowing: Double, weather: HCWeather, light: Double = 0) {
        for i in tracks.indices { tracks[i].age += Float(dt * (1 + 7 * snowing)) }
        let u = geo.unit, W = Double(geo.width)
        foxClock += dt
        switch foxState {
        case .away:
            foxNext -= dt
            if wintry, foxNext <= 0, light < 1.3 {
                foxDir = rng.chance(0.5) ? 1 : -1
                fox.x = foxDir > 0 ? -14 * u : W + 14 * u
                foxState = .trot; foxClock = 0; foxStep = rng.range(4, 9)
            }
        case .trot:
            fox.x += foxDir * 27 * u * dt
            fox.y = geo.fenceY(fox.x) + 5 * u
            if Int(fox.x / (5 * u)) != Int((fox.x - foxDir * 27 * u * dt) / (5 * u)) { track(fox + Vec2(0, 1)) }
            foxStep -= dt
            if let h = hand, abs(h.x - fox.x) < 70 * u, abs(h.y - fox.y) < 60 * u { foxState = .listen; foxClock = -1.2; foxDir = h.x > fox.x ? 1 : -1; foxListen = rng.range(1.6, 2.4) }
            else if foxStep <= 0, fox.x > 30 * u, fox.x < W - 40 * u { foxState = .listen; foxClock = 0; foxListen = rng.range(1.6, 2.4) }
            if fox.x < -20 * u || fox.x > W + 20 * u { foxState = .away; foxNext = wintry ? rng.range(14, 36) : 60 }
        case .listen:
            if foxClock > foxListen {
                if wintry { foxState = .leap; foxClock = 0; foxLeapFrom = fox } else { foxState = .trot; foxStep = rng.range(5, 10) }
            }
        case .leap:
            let t = foxClock / 0.75
            fox = foxLeapFrom + Vec2(foxDir * 15 * u * t, -22 * u * t * (1 - t) * 2.2)
            if t >= 1 {
                foxState = .dive; foxClock = 0
                for _ in 0..<16 {
                    weather.emit(HCParticle(kind: .spray, p: fox + Vec2(foxDir * 6 * u, 0), v: Vec2(rng.range(-22, 22), -rng.range(20, 55)) * u,
                                            landY: fox.y + 3, ink: HInk.snow, phase: 0, life: 0.9))
                }
                track(fox + Vec2(foxDir * 5 * u, 1)); track(fox + Vec2(foxDir * 7 * u, 2))
            }
        case .dive:
            if foxClock > 1.5 { foxState = .rise; foxClock = 0 }
        case .rise:
            if foxClock > 0.9 { foxState = .trot; foxStep = rng.range(5, 11); fox.x += foxDir * 6 * u }
        }
    }

    func drawTracks(_ f: HCFrame) {
        for t in tracks where t.age < 70 {
            let x = Int(t.x), y = Int(t.y)
            guard x < geo.width, y < geo.height else { continue }
            let ink = f.ink[y * geo.width + x]
            guard ink == HInk.snow || ink == HInk.snowShade else { continue }
            if t.age > 45, hcBayer(x, y) < (t.age - 45) / 25 { continue }
            f.ink[y * geo.width + x] = HInk.track
        }
    }

    func drawFox(_ f: HCFrame, time: Double) {
        guard foxState != .away else { return }
        let x = Int(fox.x), y = Int(fox.y)
        let flip = foxDir < 0
        let s = geo.unit > 1.4 ? 2 : 1
        switch foxState {
        case .trot: (Int(time * 7) & 1 == 0 ? HCSprite.foxTrot1 : HCSprite.foxTrot2).draw(f, x: x, y: y, flip: flip, scale: s)
        case .listen: HCSprite.foxSit.draw(f, x: x, y: y, flip: flip, scale: s)
        case .leap: HCSprite.foxLeap.draw(f, x: x, y: y, flip: flip, scale: s)
        case .dive:
            // Head-first: only the hindquarters and the brush show above the snow.
            let sink = Int(min(1, foxClock / 0.25) * 2) * s
            HCSprite.foxDive.draw(f, x: x + Int(foxDir * 6 * geo.unit), y: y + sink + 1, flip: flip, scale: s, clipY: y)
        case .rise: HCSprite.foxSit.draw(f, x: x + Int(foxDir * 6 * geo.unit), y: y, flip: flip, scale: s)
        case .away: break
        }
    }

    // MARK: Elk

    func updateElk(dt: Double, time: Double, season: Bool, cold: Bool, sunUp: Bool) {
        let u = geo.unit, W = Double(geo.width)
        if elk.isEmpty {
            elkNext -= dt
            if season, elkNext <= 0 {
                let n = rng.int(4, 6)
                for k in 0..<n {
                    // (Tall: across the meadow below the grove, behind the pond. The draws keep their order.)
                    let x = W + (10 + Double(k) * rng.range(20, 30)) * u
                    let y = geo.tall ? geo.band(rng.range(0.6, 0.7)) : Double(geo.height) * rng.range(0.695, 0.745)
                    elk.append(Elk(x: x, y: y, bull: k == 1,
                                   pause: rng.range(3, 14), phase: rng.range(0, 6), headUp: 0))
                }
                elk.sort { $0.y < $1.y }
            }
            return
        }
        bugle = max(0, bugle - dt)
        for i in elk.indices {
            var e = elk[i]
            e.headUp = max(0, e.headUp - dt)
            if let h = hand, abs(h.x - e.x) < 90 * u, abs(h.y - e.y) < 70 * u { e.headUp = 1.5 }
            e.pause -= dt
            let grazing = e.pause < 0 && e.pause > -5 && !e.bull
            let bugling = e.bull && bugle > 0
            if !grazing && !bugling && e.headUp <= 0.01 { e.x -= 8.5 * u * dt }
            if e.pause < -5 { e.pause = rng.range(5, 16) }
            if e.bull, e.pause < 0, bugle <= 0, e.x > 0.15 * W, e.x < 0.85 * W {
                bugle = 3.2; e.pause = rng.range(9, 18)
            }
            if bugling, cold, rng.chance(dt * 9) {
                puff(at: Vec2(e.x - 12 * u, e.y - 15 * u), smoke: false)
            }
            elk[i] = e
        }
        if elk.allSatisfy({ $0.x < -30 * u }) { elk.removeAll(keepingCapacity: true); elkNext = rng.range(25, 60) }
    }

    func puff(at p: Vec2, smoke: Bool) {
        if puffs.count >= Self.maxPuffs { puffs.removeFirst() }
        puffs.append(Puff(p: p, age: 0, life: smoke ? 5.5 : 1.6, smoke: smoke, seed: rng.range(0, 6.28)))
    }

    func updatePuffs(dt: Double, wind: Double) {
        var i = 0
        while i < puffs.count {
            var q = puffs[i]
            q.age += dt
            if q.smoke {
                // Smoke climbs from the chimney, then the air takes it and it curls away downwind.
                let bend = min(1, q.age / 2.4)
                q.p += Vec2(wind * 0.75 * bend + sin(q.age * 1.5 + q.seed) * 3.2, -(7.5 - 4 * bend)) * (dt * geo.unit)
            } else {
                q.p += Vec2(wind * 0.5 - 4, -3) * (dt * geo.unit)
            }
            puffs[i] = q
            if q.age >= q.life { puffs.remove(at: i) } else { i += 1 }
        }
    }

    func drawPuffs(_ f: HCFrame) {
        for q in puffs {
            let t = q.age / q.life
            let r = (q.smoke ? 0.9 + 3.6 * t : 1 + 2.4 * t) * geo.unit
            let ri = Int(r) + 1
            for dy in -ri...ri {
                for dx in -ri...ri where Double(dx * dx + dy * dy) <= r * r {
                    let x = Int(q.p.x) + dx, y = Int(q.p.y) + dy
                    if Double(hcBayer(x, y)) > t * 1.05 - 0.05 { f.plot(x, y, q.smoke ? HInk.smoke : HInk.breath) }
                }
            }
        }
    }

    func drawElk(_ f: HCFrame, time: Double) {
        let s = geo.unit > 1.4 ? 2 : 1
        for e in elk {
            let x = Int(e.x), y = Int(e.y)
            let moving = !(e.pause < 0 && e.pause > -5) && e.headUp <= 0.01
            if e.bull {
                if bugle > 0 { HCSprite.bullBugle.draw(f, x: x, y: y, flip: true, scale: s) }
                else { (moving && Int(time * 3 + e.phase) & 1 == 0 ? HCSprite.bull2 : HCSprite.bull1).draw(f, x: x, y: y, flip: true, scale: s) }
            } else if e.pause < 0, e.pause > -5, e.headUp <= 0.01 {
                HCSprite.elkGraze.draw(f, x: x, y: y, flip: true, scale: s)
            } else {
                (moving && Int(time * 3 + e.phase) & 1 == 0 ? HCSprite.elkCow2 : HCSprite.elkCow1).draw(f, x: x, y: y, flip: true, scale: s)
            }
        }
    }

    // MARK: The small ones

    func updateSmall(dt: Double, time: Double, summer: Bool, winter: Bool, night: Double, posts: [Vec2], spring: Bool) {
        let u = geo.unit, W = Double(geo.width)
        marmotUp = max(0, marmotUp - dt)
        marmotHidden = max(0, marmotHidden - dt)
        if marmotHidden <= 0, marmotUp <= 0, rng.chance(dt / 9) { marmotUp = rng.range(2, 5) }
        if let h = hand, h.distance(to: geo.rock) < 34 * u, marmotHidden <= 0 { marmotHidden = rng.range(7, 13) }
        hawkPhase += dt * 0.33
        owlTurn -= dt
        // By day the owl is away; each night it comes to a bough of its own choosing.
        if night < 0.3 { owlPerch = rng.int(0, max(0, perches.count - 1)) }
        if owlTurn < -4 { owlTurn = rng.range(1, 2.5) }
        // The hare crosses on winter nights.
        if var h = hare {
            hareHop += dt * 3.2
            let hop = hareHop.truncatingRemainder(dividingBy: 1)
            if hop < 0.55 { h.x += hareDir * 34 * u * dt }
            if Int(hareHop) != Int(hareHop - dt * 3.2) { track(h + Vec2(0, 1)); track(h + Vec2(hareDir * 2, 0)) }
            hare = h.x < -12 * u || h.x > W + 12 * u ? nil : h
        } else {
            hareNext -= dt
            if winter, hareNext <= 0 {
                hareNext = rng.range(35, 80)
                hareDir = rng.chance(0.5) ? 1 : -1
                // (Tall: across the meadow below the grove, behind the pond.)
                hare = Vec2(hareDir > 0 ? -8 * u : W + 8 * u, geo.tall ? geo.band(rng.range(0.52, 0.62)) : Double(geo.height) * rng.range(0.74, 0.8))
            }
        }
        // The hummingbird works the near flowers.
        if summer {
            hummerStay -= dt
            if hummerStay <= 0 {
                hummerStay = rng.range(1.4, 3.2)
                hummerTarget = geo.tall ? Vec2(W * rng.range(0.3, 0.72), geo.band(rng.range(0.5, 0.75)))
                    : Vec2(W * rng.range(0.3, 0.72), Double(geo.height) * rng.range(0.84, 0.95))
            }
            hummer = hummer + (hummerTarget - hummer) * approach(dt, 0.18)
        }
        // The bluebird keeps to the fence.
        if !posts.isEmpty {
            blueNext -= dt
            let home = posts[min(bluePost, posts.count - 1)] + Vec2(1, -1)
            var lift = blueNext <= 0
            if let h = hand, h.distance(to: blue) < 30 * u, blueAir <= 0 { lift = true }
            if lift, blueAir <= 0 { blueNext = rng.range(5, 12); bluePost = rng.int(0, posts.count - 1); blueAir = 1 }
            if blueAir > 0 {
                blueAir = max(0, blueAir - dt / 1.4)
                let t = 1 - blueAir
                blue = Vec2.lerp(blue, home, min(1, t * 1.2 * dt * 9)) + Vec2(0, -sin(t * .pi) * 22 * u * dt)
                if blueAir <= 0 { blue = home }
            } else { blue = home }
        }
        var i = 0
        while i < flushed.count {
            flushed[i].age += dt
            flushed[i].p += flushed[i].v * dt
            if flushed[i].age > 5 || flushed[i].p.y < -5 { flushed.remove(at: i) } else { i += 1 }
        }
    }

    func robinSpot() -> Vec2 {
        // (Tall: the meadow between the grove and the pond.)
        if geo.tall { return Vec2(Double(geo.width) * rng.range(0.22, 0.74), geo.band(rng.range(0.5, 0.72))) }
        return Vec2(Double(geo.width) * rng.range(0.22, 0.74), Double(geo.height) * rng.range(0.83, 0.95))
    }

    func updateRobins(dt: Double, out: Bool) {
        let u = geo.unit, W = Double(geo.width)
        for i in robins.indices {
            var r = robins[i]
            if r.air > 0 {
                r.air -= dt
                r.p += r.v * dt
                if r.air <= 0 { r.p = robinSpot(); r.rest = rng.range(1, 3); r.hop = 0 }
            } else if out {
                if let h = hand, h.distance(to: r.p) < 28 * u {
                    let away = (r.p - h).normalized
                    r.v = Vec2((away.x >= 0 ? 1 : -1) * rng.range(50, 75), -rng.range(35, 55)) * u
                    r.air = rng.range(5, 10); r.dir = r.v.x > 0 ? 1 : -1
                } else if r.hop > 0 {
                    r.hop -= dt
                    r.p.x += r.dir * 20 * u * dt
                    if r.p.x < W * 0.18 || r.p.x > W * 0.8 { r.dir = -r.dir }
                } else {
                    r.peck = max(0, r.peck - dt)
                    r.rest -= dt
                    if r.rest <= 0 {
                        let pick = rng.unit()
                        if pick < 0.55 { r.hop = rng.range(0.2, 0.55) }
                        else if pick < 0.88 { r.peck = rng.range(0.5, 1.3) }
                        else { r.dir = -r.dir }
                        r.rest = rng.range(0.5, 1.8)
                    }
                }
            }
            robins[i] = r
        }
    }

    func drawRobins(_ f: HCFrame, time: Double) {
        for r in robins {
            let x = Int(r.p.x), y = Int(r.p.y)
            if r.air > 0 {
                let up = sin(time * 20 + r.p.x) > 0
                f.plot(x, y, HInk.bird); f.plot(x - 1, y + (up ? -1 : 1), HInk.bird); f.plot(x + 1, y + (up ? -1 : 1), HInk.bird); f.plot(x, y + 1, HInk.robin)
            } else {
                let lift = r.hop > 0 ? Int(abs(sin(r.hop * 18)) * 1.6) : 0
                (r.peck > 0 ? HCSprite.robinPeck : HCSprite.robin).draw(f, x: x, y: y - lift, flip: r.dir < 0)
            }
        }
    }

    /// Where the hawk is on its wide circle over the meadow.
    func hawkSpot(_ geo: HCGeometry) -> Vec2 {
        // (Tall: its circle and its wander are a large share of the narrower frame, so its middle keeps to
        // the frame's middle and the whole circle stays inside.)
        let c = geo.tall ? Vec2(Double(geo.width) * (0.5 + 0.15 * sin(hawkPhase * 0.31)), geo.far(0.17))
            : Vec2(Double(geo.width) * 0.33 + sin(hawkPhase * 0.31) * Double(geo.width) * 0.18, Double(geo.height) * 0.17)
        return c + Vec2(cos(hawkPhase) * 64 * geo.unit, sin(hawkPhase) * 20 * geo.unit)
    }

    /// A bird bursts out of the grass where she clicked; the oldest in the air makes room.
    func flush(at p: Vec2) {
        if flushed.count >= Self.maxFlushed { flushed.removeFirst() }
        flushed.append(Flushed(p: p, v: Vec2(rng.range(-45, 45), -rng.range(38, 62)) * geo.unit, age: 0))
    }

    func drawSmall(_ f: HCFrame, time: Double, summer: Bool, spring: Bool, sunUp: Bool, night: Double, wintry: Bool, marmotOut: Bool, hawkOut: Bool, owlOut: Bool) {
        let u = geo.unit
        let s = u > 1.4 ? 2 : 1
        if marmotOut, marmotHidden <= 0 {
            let top = Vec2(geo.rock.x - 1 * u, geo.rock.y - 5.5 * u)
            (marmotUp > 0 ? HCSprite.marmotSit : HCSprite.marmotLie).draw(f, x: Int(top.x), y: Int(top.y), flip: Int(time / 13) & 1 == 0, scale: s)
        }
        if hawkOut {
            let p = hawkSpot(geo)
            (abs(sin(hawkPhase)) > 0.7 ? HCSprite.hawk2 : HCSprite.hawk1).draw(f, x: Int(p.x), y: Int(p.y), flip: sin(hawkPhase) > 0, scale: s)
        }
        if owlOut, !perches.isEmpty {
            let perch = perches[owlPerch % perches.count]
            (owlTurn > 0 && owlTurn < 0.25 ? HCSprite.owlBlink : HCSprite.owl).draw(f, x: Int(perch.x), y: Int(perch.y) - 1, flip: owlTurn > 0, scale: s)
        }
        if let h = hare {
            let hop = hareHop.truncatingRemainder(dividingBy: 1)
            (hop < 0.55 ? HCSprite.hareHop : HCSprite.hareSit).draw(f, x: Int(h.x), y: Int(h.y - (hop < 0.55 ? sin(hop / 0.55 * .pi) * 4 * u : 0)), flip: hareDir < 0, scale: s)
        }
        if summer, sunUp {
            let x = Int(hummer.x), y = Int(hummer.y + sin(time * 5) * 1.2)
            f.plot(x, y, HInk.hummer); f.plot(x + 1, y, HInk.hummerThroat); f.plot(x + 2, y, HInk.bird); f.plot(x + 3, y, HInk.bird); f.plot(x - 1, y + 1, HInk.hummer)
            let wing: UInt8 = HInk.fWhite
            if Int(time * 24) & 1 == 0 { f.plot(x, y - 1, wing); f.plot(x - 1, y - 2, wing) } else { f.plot(x - 1, y - 1, wing); f.plot(x, y + 1, wing) }
        }
        if spring || summer, sunUp {
            let x = Int(blue.x), y = Int(blue.y)
            if blueAir > 0 {
                let up = sin(time * 18) > 0
                f.plot(x, y, HInk.bluebird); f.plot(x - 1, y + (up ? -1 : 1), HInk.bluebird); f.plot(x + 1, y + (up ? -1 : 1), HInk.bluebird)
            } else {
                f.plot(x, y - 2, HInk.bluebird); f.plot(x, y - 1, HInk.bluebird); f.plot(x + 1, y - 1, HInk.robin); f.plot(x - 1, y - 1, HInk.bluebird); f.plot(x - 2, y, HInk.bluebird)
                f.plot(x + 1, y - 2, HInk.bird)
            }
        }
        for b in flushed {
            let x = Int(b.p.x), y = Int(b.p.y)
            let up = sin(b.age * 22) > 0
            f.plot(x, y, HInk.bird); f.plot(x - 1, y + (up ? -1 : 1), HInk.bird); f.plot(x + 1, y + (up ? -1 : 1), HInk.bird)
            f.plot(x - 2, y + (up ? -2 : 0), HInk.bird); f.plot(x + 2, y + (up ? -2 : 0), HInk.bird)
        }
    }

    // MARK: The hand

    func updateHand(dt: Double) {
        if let h = hand { handShown = handShown + (h - handShown) * approach(dt, 0.25); handAlpha = min(1, handAlpha + dt * 4) }
        else { handAlpha = max(0, handAlpha - dt * 1.5) }
    }

    /// The pointer's stand-in: a butterfly by day, a moth's glow at night, a big snowflake in winter.
    func drawHand(_ f: HCFrame, time: Double, night: Double, wintry: Bool) {
        guard handAlpha > 0.2 else { return }
        let x = Int(handShown.x + sin(time * 2.1) * 2), y = Int(handShown.y + cos(time * 2.7) * 2)
        if wintry {
            for d in -2...2 { f.plot(x + d, y, HInk.snowGlint); f.plot(x, y + d, HInk.snowGlint) }
            f.plot(x - 1, y - 1, HInk.snowShade); f.plot(x + 1, y + 1, HInk.snowShade); f.plot(x + 1, y - 1, HInk.snowShade); f.plot(x - 1, y + 1, HInk.snowShade)
        } else if night > 0.5 {
            f.plot(x, y, HInk.glow); f.plot(x - 1, y, HInk.glow); f.plot(x + 1, y, HInk.glow); f.plot(x, y - 1, HInk.glow); f.plot(x, y + 1, HInk.glow)
            f.plot(x, y, HInk.fWhite)
        } else {
            let open = sin(time * 11) > 0
            f.plot(x, y, HInk.hand1); f.plot(x, y + 1, HInk.hand1)
            if open {
                f.plot(x - 1, y - 1, HInk.hand0); f.plot(x - 2, y - 1, HInk.hand0); f.plot(x - 1, y, HInk.hand0); f.plot(x - 2, y, HInk.hand0); f.plot(x - 1, y + 1, HInk.hand0)
                f.plot(x + 1, y - 1, HInk.hand0); f.plot(x + 2, y - 1, HInk.hand0); f.plot(x + 1, y, HInk.hand0); f.plot(x + 2, y, HInk.hand0); f.plot(x + 1, y + 1, HInk.hand0)
            } else {
                f.plot(x - 1, y - 1, HInk.hand0); f.plot(x - 1, y, HInk.hand0); f.plot(x + 1, y - 1, HInk.hand0); f.plot(x + 1, y, HInk.hand0)
            }
        }
    }
}
