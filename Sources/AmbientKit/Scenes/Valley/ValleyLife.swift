import Foundation

// The valley's living things. Small birds that sit in the lone tree, hop between its limbs, and lift off
// when something comes near (the pointer, a shake, now and then nothing at all), circle the valley as
// flapping `v`s and come back to their perches. Swallows over the summer meadow, skimming the pond.
// Geese crossing in a V in autumn (and back north in spring). Fireflies over the meadow on summer nights,
// doubled in the pond. A fox trotting across the winter meadow, mousing in the snow, leaving tracks that
// the next snow fills. And the pointer's own small stand-in: a butterfly by day, a moth's glow at night,
// a big snowflake in winter.

final class ValleyLife {
    struct TreeBird {
        enum State { case perched, flying, landing }
        var perch: Int
        var state: State = .perched
        var p = Vec2.zero
        var v = Vec2.zero
        var flap: Double
        var away = 0.0
        var facing: Double = 1
        var hopIn: Double
    }
    struct Swallow { var p: Vec2; var v: Vec2; var seed: UInt64; var dip: Double }
    struct Goose { var offset: Vec2; var flap: Double }
    struct Firefly { var p: Vec2; var home: Vec2; var period: Double; var phase: Double; var seed: UInt64 }
    struct Track { var p: Vec2; var age: Double }

    let geo: ValleyGeometry
    var rng: SplitMix64
    var birds: [TreeBird] = []
    var swallows: [Swallow] = []
    var geese: [Goose] = []
    var geeseLead = Vec2.zero
    var geeseActive = false
    var geeseFlights = 0
    var nextGeese: Double
    var fireflies: [Firefly] = []
    var tracks: [Track] = []

    // The fox.
    var foxActive = false
    var foxX = 0.0
    var foxY = 0.0
    var foxDir = 1.0
    var foxPause = 0.0
    var foxPounce = -1.0
    var foxStep = 0.0
    var foxLastPrint = 0.0
    var nextFox: Double

    // The pointer's stand-in.
    var hand: Vec2?
    var handShown = Vec2.zero
    var handFade = 0.0
    var handFlap = 0.0

    init(geo: ValleyGeometry, tree: ValleyTree, seed: UInt64) {
        self.geo = geo
        rng = SplitMix64(seed: seed)
        nextGeese = rng.range(20, 60)
        nextFox = rng.range(15, 50)
        let n = min(tree.perches.count, 6)
        var used = Set<Int>()
        for _ in 0..<n {
            var k = rng.int(0, tree.perches.count - 1)
            for _ in 0..<6 where used.contains(k) { k = rng.int(0, tree.perches.count - 1) }
            used.insert(k)
            birds.append(TreeBird(perch: k, flap: rng.range(0, 6), facing: rng.chance(0.5) ? 1 : -1, hopIn: rng.range(4, 20)))
        }
        for _ in 0..<3 {
            swallows.append(Swallow(p: Vec2(rng.range(0, Double(geo.width)), Double(geo.height) * rng.range(0.4, 0.7)),
                                    v: Vec2(rng.range(-60, 60), rng.range(-10, 10)), seed: rng.next(), dip: -1))
        }
        for _ in 0..<56 {
            let x = rng.range(0, Double(geo.width))
            let xi = clamp(Int(x), 0, geo.width - 1)
            let top = Double(geo.riseTop[xi])
            let y = top + (Double(geo.height) - top) * rng.range(0.05, 0.9)
            fireflies.append(Firefly(p: Vec2(x, y), home: Vec2(x, y), period: rng.range(2.2, 4.5), phase: rng.unit(), seed: rng.next()))
        }
        geese.reserveCapacity(13)
        tracks.reserveCapacity(220)
    }

    /// How many of the tree's birds are about in this season (0 spring … 3 winter).
    static let birdsBySeason = [5, 4, 5, 2]
    static func birdsIn(_ season: Int) -> Int { birdsBySeason[clamp(season, 0, 3)] }

    // MARK: The tree's birds

    /// They lift off together (something came near).
    func startle(from p: Vec2, tree: ValleyTree) {
        for i in birds.indices where birds[i].state == .perched {
            let at = tree.canvasPoint(tree.perches[birds[i].perch])
            let away = (at - p).normalized
            var dir = Vec2(away.x * 0.6 + rng.range(-0.4, 0.4), -0.85 + rng.range(-0.15, 0.15))
            if dir.length < 0.1 { dir = Vec2(0, -1) }
            birds[i].p = at
            birds[i].v = dir.normalized * rng.range(42, 60) * geo.unit
            birds[i].state = .flying
            birds[i].away = rng.range(10, 22)
        }
    }

    func updateBirds(dt: Double, time: Double, tree: ValleyTree, season: Int, handNearTree: Bool) {
        let u = geo.unit
        let present = Self.birdsIn(season)
        for i in birds.indices {
            var b = birds[i]
            b.flap += dt * (b.state == .perched ? 0 : 11)
            switch b.state {
            case .perched:
                guard i < present else { break }
                b.hopIn -= dt
                if b.hopIn <= 0 {
                    b.hopIn = rng.range(6, 24)
                    if rng.chance(0.25) {
                        // A short flight to another perch.
                        b.p = tree.canvasPoint(tree.perches[b.perch])
                        b.perch = rng.int(0, tree.perches.count - 1)
                        b.state = .landing
                        b.v = Vec2(0, -20 * u)
                    } else {
                        b.facing = -b.facing
                    }
                }
            case .flying:
                // A loose circle over the valley, then home.
                b.away -= dt
                // Each its own loose circle, so they scatter across the sky rather than queue.
                let center = Vec2(tree.canvasPoint(tree.perches[b.perch]).x + (40 + 30 * cos(Double(i) * 1.3)) * u,
                                  Double(geo.height) * 0.22 + 12 * sin(Double(i) * 1.7) * u)
                let toC = center - b.p
                var want: Vec2
                if toC.length < 12 * u {
                    want = b.v.normalized * 50 * u
                } else {
                    let tangent = toC.perpendicular.normalized * (i % 2 == 0 ? 1 : -1)
                    want = (toC.normalized * 0.35 + tangent * 0.9).normalized * 50 * u
                }
                b.v += (want - b.v) * approach(dt, 1.4)
                b.v.y += sin(time * 2 + Double(i)) * 6 * u * dt
                // A bird in flight never hangs still.
                let sp = b.v.length
                if sp < 30 * u { b.v = (sp > 1e-6 ? b.v * (1 / sp) : Vec2(0, -1)) * 30 * u }
                b.p += b.v * dt
                if b.away <= 0, !handNearTree { b.state = .landing }
            case .landing:
                let target = tree.canvasPoint(tree.perches[b.perch])
                let d = target - b.p
                let dist = d.length
                let speed = min(46 * u, max(10 * u, dist * 1.6))
                b.v += (d.normalized * speed - b.v) * approach(dt, 0.35)
                b.p += b.v * dt
                if dist < 1.5 * u { b.state = .perched; b.facing = b.v.x >= 0 ? 1 : -1 }
                if handNearTree { b.state = .flying; b.away = rng.range(4, 9) }
            }
            if abs(b.v.x) > 1, b.state != .perched { b.facing = b.v.x > 0 ? 1 : -1 }
            birds[i] = b
        }
    }

    func drawBirds(_ f: ValleyFrame, tree: ValleyTree, season: Int) {
        let present = Self.birdsIn(season)
        for (i, b) in birds.enumerated() where i < present || b.state != .perched {
            if b.state == .perched {
                let p = tree.canvasPoint(tree.perches[b.perch])
                let x = Int(p.x), y = Int(p.y)
                // A round little bird on the limb: body, head toward where it faces, a tail.
                f.plot(x, y, VInk.bird); f.plot(x + 1, y, VInk.bird)
                f.plot(x, y - 1, VInk.bird); f.plot(x + 1, y - 1, VInk.bird)
                let hx = b.facing > 0 ? x + 2 : x - 1
                f.plot(hx, y - 1, VInk.bird)
                f.plot(b.facing > 0 ? x - 1 : x + 2, y + (season == 3 ? 0 : 1), VInk.bird)
            } else {
                let k = Int(b.flap) % 3
                let g: VGlyph = k == 0 ? .vee : (k == 1 ? .dash : .caret)
                f.glyph(g, large: false, Int(b.p.x) - 1, Int(b.p.y) - 1, VInk.bird)
            }
        }
    }

    // MARK: Swallows, geese

    func updateSwallows(dt: Double, time: Double, pond: ValleyPond) {
        let u = geo.unit
        let W = Double(geo.width), H = Double(geo.height)
        for i in swallows.indices {
            var s = swallows[i]
            let t = time * 0.35
            let tx = W * (0.5 + 0.55 * (Noise.smooth(t + Double(i) * 9, seed: s.seed) - 0.5) * 2)
            var ty = H * (0.38 + 0.36 * Noise.smooth(t * 1.3 + 4, seed: s.seed &+ 1))
            if s.dip > 0 {
                s.dip -= dt
                ty = geo.pondCenter.y
                if s.dip <= 0 {
                    if geo.inPond(Int(s.p.x), Int(s.p.y + 2)) { pond.ring(at: s.p + Vec2(0, 2), size: 7 * u, strength: 0.6, life: 1.6) }
                    s.dip = -rng.range(8, 20)
                }
            } else {
                s.dip += dt
                if s.dip >= 0 { s.dip = 1.6 }
            }
            let want = (Vec2(tx, ty) - s.p).normalized * 85 * u
            s.v += (want - s.v) * approach(dt, 0.7)
            s.p += s.v * dt
            swallows[i] = s
        }
    }

    func drawSwallows(_ f: ValleyFrame, time: Double) {
        for s in swallows {
            let x = Int(s.p.x), y = Int(s.p.y)
            let beat = sin(time * 14 + Double(s.seed % 7)) > 0
            // A forked sickle: swept wings and a split tail.
            f.plot(x, y, VInk.bird)
            f.plot(x - 1, y - (beat ? 1 : 0), VInk.bird); f.plot(x + 1, y - (beat ? 1 : 0), VInk.bird)
            f.plot(x - 2, y - (beat ? 2 : 0), VInk.bird); f.plot(x + 2, y - (beat ? 2 : 0), VInk.bird)
            let back = s.v.x >= 0 ? -1 : 1
            f.plot(x + back, y + 1, VInk.bird); f.plot(x + 2 * back, y + 2, VInk.bird)
        }
    }

    func launchGeese(northward: Bool) {
        geese.removeAll(keepingCapacity: true)
        let u = geo.unit
        let n = rng.int(7, 11)
        for k in 0..<n {
            let side = k % 2 == 0 ? 1.0 : -1.0
            let rank = Double((k + 1) / 2)
            geese.append(Goose(offset: Vec2(rank * 7 * u, side * rank * 4 * u), flap: rng.range(0, 3)))
        }
        // Autumn: south-west, right to left; spring: back the other way.
        let dir = northward ? 1.0 : -1.0
        geeseLead = Vec2(dir > 0 ? -30 : Double(geo.width) + 30, Double(geo.height) * rng.range(0.1, 0.24))
        geeseActive = true
        geeseFlights += 1
        geeseDir = dir
    }
    var geeseDir = -1.0

    func updateGeese(dt: Double, time: Double) {
        guard geeseActive else { return }
        let u = geo.unit
        geeseLead.x += geeseDir * 34 * u * dt
        geeseLead.y += sin(time * 0.5) * 2 * u * dt
        for i in geese.indices { geese[i].flap += dt * (3.2 + 0.2 * Double(i % 3)) }
        if geeseLead.x < -140 * u || geeseLead.x > Double(geo.width) + 140 * u { geeseActive = false }
    }

    func drawGeese(_ f: ValleyFrame) {
        guard geeseActive else { return }
        for g in geese {
            // Behind the leader, on either arm of the V.
            let p = geeseLead + Vec2(-geeseDir * g.offset.x, g.offset.y)
            let k = Int(g.flap) % 3
            let glyph: VGlyph = k == 0 ? .vee : (k == 1 ? .dash : .caret)
            // In front of the clouds (they fly lower), and mirrored in the pond with the sky.
            f.glyph(glyph, large: false, Int(p.x) - 1, Int(p.y) - 1, VInk.bird)
        }
    }

    // MARK: Fireflies

    func updateFireflies(dt: Double, time: Double) {
        let u = geo.unit
        for i in fireflies.indices {
            var fl = fireflies[i]
            let t = time * 0.12
            let target = fl.home + Vec2(Noise.wander(t + Double(i), seed: fl.seed) * 26 * u, Noise.wander(t + Double(i) + 50, seed: fl.seed) * 9 * u)
            fl.p += (target - fl.p) * approach(dt, 2)
            fireflies[i] = fl
        }
    }

    func drawFireflies(_ f: ValleyFrame, time: Double, amount: Double) {
        guard amount > 0.02 else { return }
        for (i, fl) in fireflies.enumerated() where Double(i) < amount * Double(fireflies.count) {
            let ph = (time / fl.period + fl.phase).truncatingRemainder(dividingBy: 1)
            guard ph < 0.3 else { continue }
            let x = Int(fl.p.x), y = Int(fl.p.y)
            let bright = ph < 0.16
            f.plot(x, y, bright ? VInk.glowCore : VInk.glow)
            if bright {
                f.plot(x - 1, y, VInk.glow); f.plot(x + 1, y, VInk.glow)
                f.plot(x, y - 1, VInk.glow); f.plot(x, y + 1, VInk.glow)
            }
            // Doubled in the pond, when it hovers over the water.
            let ground = fl.p.y + 6 * geo.unit
            let ry = Int(2 * ground - fl.p.y)
            if geo.inPond(x, Int(ground)), geo.inPond(x, ry) { f.plot(x, ry, VInk.glow) }
        }
    }

    // MARK: The fox

    static let foxArt = [
        ".........d.d..",
        ".........oooo.",
        "...oooooooooed",
        "wooooooooooo..",
        ".oo.oooooo....",
    ]
    static let foxLegs = ["....d.d..d.d..", ".....d.d..d.d."]
    /// The fox as pixels (x, y, ink), parsed once: the body, then each stride of the legs.
    static func parseFox(_ rows: [String], top: Int) -> [(Int8, Int8, UInt8)] {
        var out: [(Int8, Int8, UInt8)] = []
        for (y, row) in rows.enumerated() {
            for (x, c) in row.enumerated() {
                let ink: UInt8
                switch c {
                case "o": ink = VInk.fox
                case "d", "e": ink = VInk.foxDark
                case "w": ink = VInk.flower2
                default: continue
                }
                out.append((Int8(x), Int8(y + top), ink))
            }
        }
        return out
    }
    static let foxBody = parseFox(foxArt, top: 0)
    static let foxStride = foxLegs.map { parseFox([$0], top: foxArt.count) }

    func updateFox(dt: Double, time: Double, season: Int, snow: Double, snowing: Double, night: Double) {
        let u = geo.unit
        nextFox -= dt
        if !foxActive, nextFox <= 0 {
            nextFox = rng.range(50, 130)
            if season == 3 || (season == 2 && rng.chance(0.4)) || (season == 0 && snow > 0.3) {
                foxActive = true
                foxDir = rng.chance(0.5) ? 1 : -1
                foxX = foxDir > 0 ? -20 : Double(geo.width) + 20
                foxY = Double(geo.height) * rng.range(0.86, 0.95)
                foxPause = rng.range(3, 8)
                foxPounce = -1
            }
        }
        for i in tracks.indices { tracks[i].age += dt * (1 + 6 * snowing) + (snow < 0.2 ? dt * 0.5 : 0) }
        tracks.removeAll { $0.age > 70 }
        guard foxActive else { return }
        if foxPounce >= 0 {
            foxPounce += dt
            foxX += foxDir * 26 * u * dt
            if foxPounce > 0.9 {
                foxPounce = -1
                foxPause = rng.range(1.5, 3)
                if snow > 0.25, tracks.count < 210 { tracks.append(Track(p: Vec2(foxX, foxY + 1), age: -10)) }
            }
        } else if foxPause > 0 {
            foxPause -= dt
            if foxPause <= 0 {
                foxPause = -rng.range(4, 12)
                if rng.chance(0.35) { foxPounce = 0 }
            }
        } else {
            foxPause += dt
            if foxPause >= 0 { foxPause = rng.range(1, 4) }
            foxX += foxDir * 15 * u * dt
            foxStep += dt * 7
            if snow > 0.25, abs(foxX - foxLastPrint) > 3 * u, tracks.count < 210 {
                foxLastPrint = foxX
                let k = Double(Int(foxStep) % 2)
                tracks.append(Track(p: Vec2(foxX + foxDir * 3, foxY + 5 + k), age: 0))
            }
        }
        if foxX < -40 || foxX > Double(geo.width) + 40 { foxActive = false }
    }

    func drawTracks(_ f: ValleyFrame) {
        for t in tracks {
            let x = Int(t.p.x), y = Int(t.p.y)
            guard Double(valleyBayer(x, y)) > t.age / 70 else { continue }
            let i = y * f.width + x
            guard x >= 0, y >= 0, x < f.width, y < f.height else { continue }
            if f.ink[i] == VInk.snow || f.ink[i] == VInk.snowShade { f.ink[i] = t.age < 0 ? VInk.iceShade : VInk.snowShade }
            if t.age < 0, x + 1 < f.width { f.plot(x + 1, y, VInk.iceShade); f.plot(x - 1, y, VInk.snowShade) }
        }
    }

    func drawFox(_ f: ValleyFrame) {
        guard foxActive else { return }
        let lift = foxPounce >= 0 ? Int(sin(.pi * foxPounce / 0.9) * 9 * geo.unit) : 0
        let ox = Int(foxX) - 7, oy = Int(foxY) - lift
        let legs = Self.foxStride[foxPause > 0 || foxPounce >= 0 ? 0 : Int(foxStep) % 2]
        for (x, y, ink) in Self.foxBody { f.plot(foxDir > 0 ? ox + Int(x) : ox + 13 - Int(x), oy + Int(y), ink) }
        for (x, y, ink) in legs { f.plot(foxDir > 0 ? ox + Int(x) : ox + 13 - Int(x), oy + Int(y), ink) }
    }

    // MARK: The pointer's stand-in

    /// The butterfly's wings round its body (dx, dy, edge?).
    static let wingsOpen: [(Int, Int, Bool)] = [(-2, -2, true), (-1, -2, false), (1, -2, false), (2, -2, true),
                                                (-2, -1, false), (-1, -1, false), (1, -1, false), (2, -1, false),
                                                (-1, 0, false), (1, 0, false), (-2, 1, true), (-1, 1, false), (1, 1, false), (2, 1, true)]
    static let wingsHalf: [(Int, Int, Bool)] = [(-1, -2, true), (1, -2, true), (-1, -1, false), (1, -1, false),
                                                (-1, 0, false), (1, 0, false), (-1, 1, true), (1, 1, true)]
    static let wingsShut: [(Int, Int, Bool)] = [(0, -3, true), (-1, -2, false), (0, -2, false), (1, -2, false)]

    func updateHand(dt: Double, time: Double) {
        if let h = hand {
            handFade = min(1, handFade + dt * 3)
            let flutter = Vec2(sin(time * 3.1) * 3, sin(time * 4.3) * 2 - 2) * geo.unit
            handShown += (h + flutter - handShown) * approach(dt, 0.25)
        } else {
            handFade = max(0, handFade - dt * 1.5)
            handShown += Vec2(8, -14) * geo.unit * dt
        }
        handFlap += dt * 9
    }

    func drawHand(_ f: ValleyFrame, season: Int, night: Double, wintry: Bool) {
        guard handFade > 0.05 else { return }
        let x = Int(handShown.x), y = Int(handShown.y)
        if Double(valleyBayer(x, y)) > handFade { return }
        if night > 0.6 {
            f.plot(x, y, VInk.glowCore)
            if sin(handFlap * 0.7) > -0.2 { f.plot(x - 1, y, VInk.glow); f.plot(x + 1, y, VInk.glow) }
        } else if wintry {
            f.glyph(.star, large: geo.unit > 0.8, x - 2, y - 2, VInk.snow)
        } else {
            // A butterfly: a cabbage white in spring, a brimstone in summer, a comma in autumn; wings
            // open, half, closed as it flaps.
            let wing: UInt8 = season == 0 ? VInk.flower2 : (season == 1 ? VInk.flower : VInk.gold1)
            let edge: UInt8 = season == 0 ? VInk.snowShade : (season == 1 ? VInk.gold2 : VInk.gold0)
            let beat = sin(handFlap)
            let wings = beat > 0.35 ? Self.wingsOpen : (beat > -0.35 ? Self.wingsHalf : Self.wingsShut)
            for (dx, dy, e) in wings { f.plot(x + dx, y + dy, e ? edge : wing) }
            f.plot(x, y - 1, VInk.bird); f.plot(x, y, VInk.bird); f.plot(x, y + 1, VInk.bird)
        }
    }
}
