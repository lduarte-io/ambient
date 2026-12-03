import Foundation

// SCENE — a traditional Japanese tea garden through the four seasons, in colour pixel art (VX-1035 plan
// §6 row N3; her words: "a traditional japanese garden going through the seasons might make a nice
// seasonal addition").
//
// STATUS (kept current in every commit, for whoever adopts this branch cold)
// DESIGN: one garden from a low veranda's eye. INDEXED pixel art, the valley's idiom: every layer paints
//   inks (TeaGardenInk) into a byte frame; one LUT pass at the end makes colours, so a season is a palette
//   and the hour is a palette (TeaGardenPalette). The year is 1200 s and a day 96 s, both pure functions
//   of accumulated dt (`yearPhase`, `dayPhase`); tests place the year with `init(size:seed:year:day:)`.
//   - TeaGardenLayout / TeaGardenBuilt: proportions (TGGeo) and the BACKDROP painted once; the lantern's
//     snow hat; the bridge. TeaGardenPlants / TeaGardenGrasses: every crown's year, cell by cell.
//   - TeaGardenWater: mirror, ice, koi, rings, cracks, floaters, lotus, bridge reflection, the spout.
//   - TeaGardenWeather: weather from time + year; rain, snow, motes, litter, mist, cloud shadow, stars.
//   - TeaGardenLife: the lamps, the lit shoji and the guest at tea, the paper lantern, the chime, the hand.
//   - TeaGardenSprites / TeaGardenCreatures / TeaGardenNights: the creatures (egret, frog, crow, wagtail,
//     warbler, dragonflies) as sprites and small state machines; fireflies, the festival night's floating
//     lanterns and fireworks, the carp streamers — drawn from the clock.
// DONE (second agent, adopting): main merged, group/title declared; every season looked at by day, dusk
//   and night, each turn, three sizes, twelve frames a minute apart; creatures and nights built and
//   pinned; a koi caught behind the islet freed (pinned, red on old); the mist made a haze; burn-in 47%
//   over the year, 56% worst season; bench about 0.4-0.65 ms a frame at 576x373, update under 0.01 ms.
// THE TALL FRAME (VX-1100 U2): a frame taller than wide (a phone upright) has a composition of its own,
//   every part at one scale both ways and set back in depth (TeaGardenLayout's header, `TGGeo.tall`); a wide
//   or square frame is laid out exactly as before (pinned: TeaGardenTests' tall-frame section, the layout's
//   digest against main's).
// AT MERGE (not this branch's files): ambient.json's order and DirectorOrderTests (16 scenes, the
//   committed order) must take "tea-garden" in the seasons group; until then those 3 tests fail.
// NEXT, if anyone returns: see notes/vx-1035/tea-garden-handoff.md ("Successor's record", "Left open").

public final class TeaGarden: AmbientScene {
    public static let name = "tea-garden"
    public static let summary = "A Japanese tea garden through the four seasons: koi under a red bridge, blossom, maples, snow on the lantern"
    public static let isColor = true
    public static let group = SceneGroup.seasons
    public static let title = "Tea garden"

    let size: PixelSize
    let geo: TGGeo
    let plants: TGPlants
    let garden: TGGarden
    let water: TGWater
    let weather: TGWeather
    let life: TGLife
    let creatures: TGCreatures
    let frame: TGFrame
    /// The backdrop with the snow that lies on it: rebuilt only when the cover changes.
    let settled: TGFrame
    var settledKey = -1
    let lut: UnsafeMutablePointer<UInt32>
    var rng: SplitMix64

    /// Seconds the scene has run. The year and the day are pure functions of it.
    var time = 0.0
    let yearStart: Double
    let dayStart: Double
    let moonStart: Double
    static let yearLength = 1200.0
    static let dayLength = 96.0
    static let lunarDays = 6.0

    /// The rake: where its unseen sweep has reached (nil between sweeps), and when the last one ended.
    var rakeFront: Double?
    var lastRake = -80.0
    var nextRake = 50.0
    /// Marks a click leaves in the gravel until the rake smooths them: a ring, the oldest making room.
    var marks: [(c: Vec2, born: Double)] = []
    private var markNext = 0
    static let markCap = 16
    var shakeMaple = 0.0, shakeCherry = 0.0
    private var lastHand: Vec2?
    private var camelliaClock = 20.0

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `year` and `day` place the opening (0…1 each; nil = the seed's own): `SeasonalScene`'s door, which the
    /// rebuild, the tests and the renders use.
    init(size: PixelSize, seed: UInt64, year: Double?, day: Double?) {
        self.size = size
        rng = SplitMix64(seed: seed)
        let ys = rng.unit(), ds = rng.range(0.34, 0.6), ms = rng.unit()
        yearStart = year ?? ys
        dayStart = day ?? ds
        moonStart = ms
        geo = TGGeo(size: size, seed: rng.next())
        plants = TGPlants(geo: geo)
        garden = TGGarden(geo: geo, plants: plants)
        water = TGWater(geo: geo, garden: garden, seed: rng.next())
        weather = TGWeather(geo: geo, seed: rng.next())
        life = TGLife(geo: geo, garden: garden, seed: rng.next())
        creatures = TGCreatures(geo: geo, garden: garden, plants: plants, water: water, seed: rng.next())
        frame = TGFrame(width: geo.W, height: geo.H)
        settled = TGFrame(width: geo.W, height: geo.H)
        lut = .allocate(capacity: 256)
        lut.initialize(repeating: 0xFF00_0000, count: 256)
        plants.clip(to: garden)
        // Open on a garden the season has already been at work in: a minute before zero.
        let warm = 60.0
        time = -warm
        weather.settle(yp: yearPhase)
        while time < -1e-9 { update(dt: min(0.2, -time)) }
        time = 0
        creatures.begin(yp: yearPhase, day: light < 0.85)
    }

    deinit { lut.deallocate() }

    // MARK: The clock

    var yearPhase: Double {
        let p = (yearStart + time / Self.yearLength).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }
    var dayPhase: Double {
        let p = (dayStart + time / Self.dayLength).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }
    /// 0 spring, 1 summer, 2 autumn, 3 winter.
    var season: Int { min(3, Int(yearPhase * 4)) }

    /// The share of the day that is daylight: under half all year (rail 8: the bright sky, the white
    /// gravel and the snow are out less than half the time), longest in summer.
    var dayFraction: Double { 0.40 + 0.07 * cos(2 * .pi * (yearPhase - 0.375)) }

    /// 0 full day, 1 dusk or dawn, 2 full night.
    var light: Double {
        let dp = dayPhase, df = dayFraction
        let rise = 0.5 - df / 2, set = 0.5 + df / 2
        let e: Double
        if dp >= rise && dp <= set { e = -min(dp - rise, set - dp) }
        else if dp > set { e = min(dp - set, 1 - dp + rise) }
        else { e = min(dp + 1 - set, rise - dp) }
        let w1 = 0.05, w0 = 0.012, w2 = 0.07
        if e <= -w1 { return 0 }
        if e < w0 { return (e + w1) / (w1 + w0) }
        if e < w0 + w2 { return 1 + (e - w0) / w2 }
        return 2
    }
    var night: Double { clamp((light - 1.1) / 0.75, 0, 1) }
    /// 1 just after sunrise, fading through the morning.
    var morning: Double {
        let d = dayPhase - (0.5 - dayFraction / 2)
        return d > -0.03 ? 1 - smoothstep(0.05, 0.15, d) : 0
    }
    /// How far through the night it is (0 at sunset … 1 at sunrise); the lamps burn the first part of it.
    var nightProgress: Double {
        let df = dayFraction, set = 0.5 + df / 2
        var d = dayPhase - set
        if d < 0 { d += 1 }
        return d / (1 - df)
    }
    var lampsLit: Double { light > 0.7 && nightProgress < 0.56 ? clamp((light - 0.7) / 0.3, 0, 1) : 0 }

    var sunArc: Double? {
        let df = dayFraction
        let u = (dayPhase - (0.5 - df / 2)) / df
        return u > -0.06 && u < 1.06 ? u : nil
    }
    func sunPosition(_ u: Double) -> Vec2 {
        let horizon = geo.y(0.36, .far)
        let top = sky(0.10 - 0.05 * cos(2 * .pi * (yearPhase - 0.375)), horizon: horizon)
        return Vec2(-0.04 * geo.Wd + 1.08 * geo.Wd * u, horizon - (horizon - top) * sin(.pi * u))
    }
    /// The height an arc across the sky climbs to, as the design's share: on a tall frame the same share of
    /// its taller sky (the horizon is the wall's top there as here).
    private func sky(_ f: Double, horizon: Double) -> Double { geo.tall ? horizon * f / 0.36 : geo.y(f) }
    /// The harvest moon: for a few nights early in autumn the moon is full and large.
    var harvest: Double { tgRamp(yearPhase, 0.535, 0.55) * (1 - tgRamp(yearPhase, 0.60, 0.615)) }
    var moonAge: Double {
        if harvest > 0.5 { return 0.5 }
        let a = (moonStart + time / (Self.dayLength * Self.lunarDays)).truncatingRemainder(dividingBy: 1)
        return a < 0 ? a + 1 : a
    }
    var moonArc: Double? {
        let transit = (0.5 + moonAge).truncatingRemainder(dividingBy: 1)
        var u = (dayPhase - (transit - 0.27)).truncatingRemainder(dividingBy: 1)
        if u < 0 { u += 1 }
        u /= 0.54
        return u <= 1 ? u : nil
    }
    func moonPosition(_ u: Double) -> Vec2 {
        let horizon = geo.y(0.36, .far)
        return Vec2(-0.04 * geo.Wd + 1.08 * geo.Wd * u, horizon - (horizon - sky(0.075, horizon: horizon)) * sin(.pi * u))
    }
    var moonlight: Double {
        guard let u = moonArc, night > 0 else { return 0 }
        return (1 - cos(2 * .pi * moonAge)) / 2 * sin(.pi * u) * night
    }
    /// The festival night of high summer: seconds since its sunset while it lasts (the night that falls
    /// in the first day after `yearPhase` 0.42), else nil.
    var festivalSince: Double? {
        let df = dayFraction, set = 0.5 + df / 2
        var since = dayPhase - set
        if since < 0 { since += 1 }
        guard since < 1 - df + 0.03 else { return nil }
        var atSet = yearPhase - since * Self.dayLength / Self.yearLength
        if atSet < 0 { atSet += 1 }
        guard atSet >= 0.42, atSet < 0.42 + Self.dayLength / Self.yearLength else { return nil }
        return since * Self.dayLength
    }
    var seasonMix: (Int, Int, Float) {
        var s = (yearPhase - 0.125) * 4
        s = s.truncatingRemainder(dividingBy: 4)
        if s < 0 { s += 4 }
        let i = Int(s)
        return (i % 4, (i + 1) % 4, Float(smoothstep(0.25, 0.75, s - Double(i))))
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        let yp = yearPhase
        weather.update(dt: dt, time: time, yp: yp, morning: morning)
        let w = weather
        water.update(dt: dt, time: time, wind: w.wind, ice: w.ice, rain: w.rain, cold: w.cold)
        life.update(dt: dt, time: time, wind: w.wind, gust: w.gust)
        creatures.hand = life.hand
        creatures.update(dt: dt, time: time, yp: yp, day: light < 0.85, snow: w.snowCover, wind: w.wind)
        // The guest at tea: on some nights, through the first part of the lamp's hours.
        let nightNo = Int((dayStart + time / Self.dayLength - 0.75).rounded(.down))
        let np = nightProgress
        life.guest = lampsLit > 0.5 && np > 0.02 && np < 0.46 && tgUnit(nightNo & 0xFFFF, 301) < 0.62 ? 1 : 0
        life.drinking = (time / 11.5).truncatingRemainder(dividingBy: 1) < 0.28

        // Rain rings the pond.
        if w.rain > 0.05, w.ice < 0.5 {
            var n = w.rain * 16 * dt
            while n > 0 { if n >= 1 || rng.chance(n) { water.rainRing(at: water.randomPondPoint(maxRim: 240)) }; n -= 1 }
        }

        // What the trees let go: petals in spring, leaves in autumn, more in a gust, a burst when shaken.
        shakeMaple = max(0, shakeMaple - dt * 1.4)
        shakeCherry = max(0, shakeCherry - dt * 1.4)
        let gusty = 0.5 + 3.5 * abs(w.gust)
        let bloom = TGPlants.cherryBloom(yp)
        var petals = (bloom > 0.3 ? bloom * gusty * 0.9 : 0) + tgRamp(yp, 0.17, 0.185) * (1 - tgRamp(yp, 0.215, 0.235)) * 7
        petals += shakeCherry * bloom * 60
        shed(petals * dt, from: plants.cherry, kind: 0) { r in r.chance(0.55) ? TG.bloom1 : TG.bloom2 }
        let plumFall = yp < 0.09 ? TGPlants.plumBloom(yp) * tgRamp(yp, 0.02, 0.04) * 2.2 : 0
        shed(plumFall * dt, from: plants.plum, kind: 0) { _ in TG.plum }
        let leaf = TGPlants.mapleLeaf(yp), turn = TGPlants.mapleTurn(yp)
        var leaves = (turn > 0.15 && leaf > 0.05 ? turn * gusty * 0.7 : 0) + tgRamp(yp, 0.65, 0.67) * (1 - tgRamp(yp, 0.76, 0.78)) * 6
        leaves += shakeMaple * leaf * 60
        shed(leaves * dt, from: plants.maple, kind: 1) { r in
            if turn < 0.1 { return TG.leaf1 }
            let v = r.unit()
            return turn > 0.8 ? (v < 0.7 ? TG.crimson1 : TG.orange) : (v < 0.4 ? TG.gold : (v < 0.75 ? TG.orange : TG.crimson1))
        }
        let cherryLeaves = yp > 0.56 ? TGPlants.cherryLeaf(yp) * gusty * 0.35 + shakeCherry * TGPlants.cherryLeaf(yp) * 40 : shakeCherry * TGPlants.cherryLeaf(yp) * 30
        shed(cherryLeaves * dt, from: plants.cherry, kind: 1) { r in yp > 0.56 ? (r.chance(0.6) ? TG.gold : TG.orange) : TG.leaf1 }
        if w.snowCover > 0.3 {
            shed(shakeMaple * 70 * dt, from: plants.maple, kind: 2) { _ in TG.snow1 }
            shed(shakeCherry * 70 * dt, from: plants.cherry, kind: 2) { _ in TG.snow1 }
        }
        // The camellia lets one whole flower fall.
        if TGPlants.camelliaBloom(yp) > 0.6 {
            camelliaClock -= dt
            if camelliaClock <= 0, !plants.camellias.isEmpty {
                camelliaClock = rng.range(26, 48)
                let from = plants.camellias[rng.int(0, plants.camellias.count - 1)]
                weather.emit(TGMote(p: from, v: Vec2(0, 10), ink: TG.camellia, kind: 3, phase: 0,
                                    land: geo.camellia.y + rng.range(2, 9) * geo.u, alive: true))
            }
        }
        // Where they came down: on the water they float, on the ground they lie.
        for (p, ink, kind) in w.landed {
            let x = Int(p.x), y = Int(p.y)
            guard x >= 0, y >= 0, x < geo.W, y < geo.H, kind != 2 else { continue }
            let k = garden.kind[y * geo.W + x]
            if k == TGKind.pond {
                if w.ice < 0.4 || garden.rim[y * geo.W + x] < 100 { water.float(p, ink: ink, big: kind == 1) }
                else { weather.lay(p, ink: ink, time: time, big: kind == 1) }
            } else if k == TGKind.ground || k == TGKind.gravel || k == TGKind.stone {
                weather.lay(p, ink: ink, time: time, big: kind != 0)
            }
        }

        // The rake's unseen sweep renews the lines and smooths what was left in the gravel.
        nextRake -= dt
        if rakeFront == nil, nextRake <= 0 { rakeFront = geo.gravelC.x - geo.gravelR.x }
        if let fr = rakeFront {
            let nf = fr + geo.Wd * 0.04 * dt
            rakeFront = nf
            let W = geo.W
            for i in weather.litter.indices {
                let l = weather.litter[i]
                if Double(Int(l.i) % W) < nf, garden.kind[Int(l.i)] == TGKind.gravel { weather.litter[i].born = -1e9 }
            }
            for i in marks.indices where marks[i].c.x < nf { marks[i].born = -1e9 }
            if nf > geo.Wd + 2 { rakeFront = nil; lastRake = time; nextRake = rng.range(110, 190) }
        }

        // The hand's breath.
        if let h = life.hand {
            if let l = lastHand {
                let v = (h - l) * (1 / max(dt, 1e-3))
                if v.length > 4 { weather.stir(at: h, by: Vec2(clamp(v.x, -60, 60), clamp(v.y, -60, 60))) }
            }
            lastHand = h
        } else { lastHand = nil }
    }

    /// Lets `count` motes (a fraction is a chance) go from a crown.
    private func shed(_ count: Double, from cells: [TGCell], kind: UInt8, ink: (inout SplitMix64) -> UInt8) {
        var n = count
        while n > 0 {
            if n < 1, !rng.chance(n) { break }
            n -= 1
            guard let p = plants.point(in: cells, &rng) else { break }
            weather.emit(TGMote(p: p, v: Vec2(0, 4), ink: ink(&rng), kind: kind, phase: rng.range(0, 6.28),
                                land: kind == 2 ? p.y + rng.range(30, 90) * geo.u : rng.range(geo.pondY(0.56), geo.y(0.99)), alive: true))
        }
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        if life.hand == nil { life.handShown = p }
        life.hand = p
        water.hand = p
    }

    public func pointerLeft() {
        life.hand = nil
        water.hand = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        let xi = Int(p.x), yi = Int(p.y)
        let i = yi * geo.W + xi
        // A creature near it takes fright, whatever else the click does.
        creatures.startle(at: p)
        // The spout tips.
        if p.distance(to: geo.spout + Vec2(-4 * geo.u, 2 * geo.u)) < 20 * geo.u { water.tipSpout(); return }
        let k = garden.kind[i]
        if k == TGKind.pond {
            let frozen = weather.ice > 0.02 && Double(garden.rim[i]) > (1 - weather.ice * 0.62) * 254
            if frozen { water.crack(at: p) } else { water.drop(at: p) }
            return
        }
        if k == TGKind.gravel {
            if marks.count < Self.markCap { marks.append((p, time)) } else { marks[markNext] = (p, time); markNext = (markNext + 1) % Self.markCap }
            return
        }
        let m = plants.mapleBox, c = plants.cherryBox
        if p.x >= m.min.x, p.x <= m.max.x, p.y >= m.min.y, p.y <= m.max.y { shakeMaple = 1; return }
        if p.x >= c.min.x, p.x <= c.max.x, p.y >= c.min.y, p.y <= c.max.y { shakeCherry = 1; return }
        // Anywhere else: a breath that sets the chime going.
        life.ringChime(p.x < geo.chime.x ? 3.5 : -3.5)
    }

    // MARK: Draw

    private func settle() {
        let key = Int(weather.snowCover * 96)
        guard key != settledKey else { return }
        settledKey = key
        let n = geo.W * geo.H
        settled.ink.update(from: garden.base.ink, count: n)
        guard key > 0 else { return }
        let cover = UInt8(clamp(weather.snowCover * 255, 0, 255))
        defer { garden.paintLanternSnow(settled, cover: weather.snowCover) }
        let at = garden.snowAt, ink = settled.ink, W = geo.W
        let kind = garden.kind
        for i in W..<n where at[i] != 0 && at[i] <= cover {
            if TGKind.caps(kind[i]) {
                // A cap reads against the white ground by its blue-grey upper edge.
                let above = kind[i - W]
                ink[i] = above == TGKind.ground || above == TGKind.gravel ? TG.snow0 : TG.snow1
            } else {
                ink[i] = Int(at[i]) + 30 > Int(cover) || garden.snowShade[i] != 0 ? TG.snow0 : TG.snow1
            }
        }
    }

    public func draw(into canvas: ColorCanvas) {
        let f = frame, g = geo, w = weather
        let yp = yearPhase, L = light, nt = night
        settle()
        f.ink.update(from: settled.ink, count: g.W * g.H)

        // The sky.
        w.drawSky(f, kind: garden.kind, night: nt, sun: sunArc.map(sunPosition), moon: L > 0.4 ? moonArc.map(moonPosition) : nil,
                  moonAge: moonAge, moonSize: 6.5 + 3 * harvest, time: time)
        let festival = festivalSince
        if let festival { creatures.drawFireworks(f, since: festival) }

        // The planting, back to front.
        plants.drawBehindWall(f, yp: yp, kind: garden.kind)
        creatures.drawStreamers(f, yp: yp, time: time, wind: w.wind, gust: w.gust)
        creatures.drawBehind(f)
        plants.drawBamboo(f, time: time, wind: w.wind, gust: w.gust, snow: w.snowCover)
        plants.draw(f, yp: yp)
        plants.drawYukitsuri(f, yp: yp)
        creatures.drawPerched(f, time: time)

        // The gravel: the rake's lines (crisp where the sweep has just been), a click's ripple marks.
        drawGravel(f)
        w.drawLitter(f, kind: garden.kind, time: time)
        w.drawShadows(f, time: time, strength: (1 - w.overcast) * (L < 1.2 ? 1 : 0))

        // The pond.
        water.drawMirror(f, time: time, ice: w.ice)
        drawMoonPath(f)
        water.drawLife(f, time: time, ice: w.ice, yp: yp, light: L)
        if let festival { creatures.drawLanterns(f, since: festival, time: time) }
        water.drawBridge(f, time: time, snow: w.snowCover, ice: w.ice)
        life.drawLamps(f, time: time, lit: lampsLit, ice: w.ice)
        creatures.drawWaterside(f, time: time)
        creatures.drawGround(f, time: time, snow: w.snowCover)

        // The near things.
        plants.drawIris(f, yp: yp, time: time, wind: w.wind)
        plants.drawPampas(f, yp: yp, time: time, wind: w.wind, gust: w.gust)
        water.drawSpout(f, time: time, cold: w.cold)
        life.drawHangings(f, time: time, lit: lampsLit, snow: w.snowCover)
        w.drawMist(f, time: time)
        w.drawFalling(f, kind: garden.kind, time: time)
        creatures.drawFlying(f, time: time, autumn: yp > 0.48)
        creatures.drawFireflies(f, time: time, yp: yp, light: L, rain: w.rain)
        life.drawHand(f, time: time, night: nt, cold: w.cold)

        // Inks to colours.
        TeaGardenPalette.build(into: lut, season: seasonMix, light: Float(L), overcast: Float(w.overcast), moon: Float(moonlight))
        let out = canvas.pixels, ink = f.ink
        let n = min(canvas.size.count, g.W * g.H)
        for i in 0..<n { out[i] = lut[Int(ink[i])] }
    }

    private func drawGravel(_ f: TGFrame) {
        let W = geo.W, ink = f.ink
        let old = max(0.5, 1 - (time - lastRake) / 240 * 0.5)
        let front = rakeFront ?? -1
        let oldCut = Int(old * 255)
        for l in garden.rakeLines {
            let i = Int(l.i)
            let fresh = Double(i % W) < front
            // A groove in shade, the ridge raked up beside it catching the light.
            if (fresh || Int(l.h) < oldCut), ink[i] == TG.gravel1 || ink[i] == TG.gravel2 {
                ink[i] = TG.gravel0
                if i >= W, ink[i - W] == TG.gravel1 { ink[i - W] = TG.gravel2 }
            }
        }
        for m in marks where time - m.born < 90 {
            for k in 0..<2 {
                let rr = (k == 0 ? 3.5 : 7.0) * geo.u
                let n = max(10, Int(rr * 5))
                for s in 0..<n {
                    let a = Double(s) / Double(n) * 2 * .pi
                    let x = Int(m.c.x + cos(a) * rr), y = Int(m.c.y + sin(a) * rr * 0.5)
                    guard x >= 0, y >= 0, x < W, y < geo.H, garden.kind[y * W + x] == TGKind.gravel else { continue }
                    ink[y * W + x] = k == 0 ? TG.stone0 : TG.gravel0
                    if y + 1 < geo.H, garden.kind[(y + 1) * W + x] == TGKind.gravel { ink[(y + 1) * W + x] = TG.gravel2 }
                }
            }
        }
    }

    /// The moon's road on the water: broken dashes under it, wide for the harvest moon.
    private func drawMoonPath(_ f: TGFrame) {
        guard let u = moonArc, night > 0.3, weather.overcast < 0.5 else { return }
        let lit = (1 - cos(2 * .pi * moonAge)) / 2
        guard lit > 0.3 else { return }
        let m = moonPosition(u)
        let W = geo.W
        let half = Int((2 + 4 * harvest + 2 * lit) * geo.u)
        let y0 = Int(geo.pondC.y - geo.pondR.y), y1 = Int(geo.pondC.y + geo.pondR.y)
        for y in y0...y1 where y >= 0 && y < geo.H {
            let wob = Int((sin(Double(y) * 0.8 + time * 1.9) * 2 * geo.u * (1 - weather.ice)).rounded())
            let wide = half * (y - y0 + 6) / max(1, y1 - y0 + 6) + 1
            if (y + Int(time * 2.5)) % 3 == 0 { continue }
            for x in (Int(m.x) + wob - wide)...(Int(m.x) + wob + wide) where x >= 0 && x < W {
                let i = y * W + x
                if garden.kind[i] == TGKind.pond, f.ink[i] != TG.ice0, f.ink[i] != TG.ice1, ((x + y) & 1) == 0 || harvest > 0.5 { f.ink[i] = TG.moon }
            }
        }
    }
}

/// Its year and its day, as the rebuild and the web read them (SceneYear.swift).
extension TeaGarden: SeasonalScene {
    static var yearSeconds: Double { yearLength }
    var sceneYear: Double { yearPhase }
    var sceneDay: Double? { dayPhase }
}
