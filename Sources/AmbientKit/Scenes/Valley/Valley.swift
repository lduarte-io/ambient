import Foundation

// SCENE — a year in a valley, in colour pixel art (plan §6 row 5; her idea: "Hills, a lone tree and a
// pond, all in characters. A year passes in about 20 minutes … Day and night show as dither density").
//
// Layered hills recede into blue haze; a lone tree stands on the near knoll; a pond in the hollow mirrors
// the sky. A year passes in twenty minutes and a day in a minute and a half, so days and nights cross the
// valley three or four times a season, under a sun whose arc is high in summer and low in winter, a moon
// that changes phase night to night, and stars that come out by dither as the dark deepens. Each season
// has its palette and its events: spring's blossom and petals on the wind, its showers and a rainbow
// after; summer's deep greens, heat shimmer, swallows, fireflies, a thunderstorm building and breaking;
// autumn's turning and shedding, leaves on the pond, mist in the hollows, geese in a V; winter's snow
// settling into drifts, the pond freezing, a fox's tracks, and the thaw. The land is textured in a small
// type drawn in code (grass `, ' "`, water `~`, snow `* .`, reeds `|`).
//
// The hand: a butterfly by day (a moth's glow at night, a big snowflake in winter); the tree's birds lift
// when it comes near. A click on the pond drops a stone — or cracks the ice; a click on the tree shakes
// down petals, leaves or snow.

public final class Valley: AmbientScene {
    public static let name = "valley"
    public static let summary = "A year in a valley: a lone tree, a pond, the seasons and the days; birds lift as you come near"
    public static let isColor = true
    public static let group = SceneGroup.seasons

    let size: PixelSize
    let geo: ValleyGeometry
    var rng: SplitMix64
    let land: ValleyLand
    let sky: ValleySky
    let tree: ValleyTree
    let weather: ValleyWeather
    let pond: ValleyPond
    let life: ValleyLife
    let frame: ValleyFrame
    let mistTexture: TileNoise
    let windSeed: UInt64

    /// Seconds the scene has run (it warms up from before zero, so it opens mid-season, mid-day).
    var time = 0.0
    /// Where in the year and the day it opened.
    let yearStart: Double
    let dayStart: Double
    let moonStart: Double

    static let yearLength = 1200.0
    static let dayLength = 90.0
    static let lunarDays = 7.3

    // The palettes as they stand: day, dusk and night as built, and the hour's nine steps between them
    // (day … dusk … night by quarters). A frame dithers between the two steps either side of the hour,
    // so each hand-over is a small one — the change itself is the dither's density.
    let lutDay: UnsafeMutablePointer<UInt32>
    let lutDusk: UnsafeMutablePointer<UInt32>
    let lutNight: UnsafeMutablePointer<UInt32>
    let luts: UnsafeMutablePointer<UInt32>
    static let steps = 8
    var lutKey = -1
    var flashLeft = 0.0
    var bowLeft = 0.0
    let rowBuffer: UnsafeMutablePointer<UInt8>

    /// Foreground grass, swaying: a cell per glyph.
    struct Tuft { var x: Int32; var y: Int32; var light: Bool; var large: Bool; var flower: Float; var seed: UInt16 }
    var tufts: [Tuft] = []
    /// Litter round the tree's foot and across the meadow: petals in spring, leaves in autumn.
    var litterSpots: [(x: Int32, y: Int32)] = []
    /// The nearest grass, tall at her feet, thickest at the corners: it frames the valley.
    struct Blade { var x: Double; var base: Double; var height: Double; var lean: Double; var phase: Double; var dark: Bool; var head: Bool }
    var blades: [Blade] = []

    var handNearTree = false

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `year` and `day` place the opening (0 = the first day of spring; 0.5 = noon; nil = the seed's own):
    /// `SeasonalScene`'s door. Every draw is made whether or not it is placed, so the rest of the valley is
    /// the seed's own either way.
    init(size: PixelSize, seed: UInt64, year: Double?, day: Double?) {
        self.size = size
        rng = SplitMix64(seed: seed)
        geo = ValleyGeometry(size: size, seed: rng.next())
        land = ValleyLand(geo: geo, seed: rng.next())
        sky = ValleySky(geo: geo, seed: rng.next())
        tree = ValleyTree(geo: geo, seed: rng.next())
        weather = ValleyWeather(geo: geo, seed: rng.next())
        pond = ValleyPond(geo: geo, land: land, seed: rng.next())
        life = ValleyLife(geo: geo, tree: tree, seed: rng.next())
        frame = ValleyFrame(width: geo.width, height: geo.height)
        mistTexture = TileNoise(size: 64, period: 4, seed: rng.next())
        windSeed = rng.next()
        let y0 = rng.unit(), d0 = rng.range(0.3, 0.62) // the seed's own: it opens by day
        yearStart = year ?? y0
        dayStart = day ?? d0
        moonStart = rng.unit()
        lutDay = .allocate(capacity: 256); lutDay.initialize(repeating: 0xFF00_0000, count: 256)
        lutDusk = .allocate(capacity: 256); lutDusk.initialize(repeating: 0xFF00_0000, count: 256)
        lutNight = .allocate(capacity: 256); lutNight.initialize(repeating: 0xFF00_0000, count: 256)
        luts = .allocate(capacity: 256 * (Self.steps + 1)); luts.initialize(repeating: 0xFF00_0000, count: 256 * (Self.steps + 1))
        rowBuffer = .allocate(capacity: geo.width + 8); rowBuffer.initialize(repeating: 0, count: geo.width + 8)

        // The foreground grass: cells over the near meadow, larger toward her feet.
        let u = geo.unit
        var y = Double(geo.height) * 0.62
        while y < Double(geo.height) {
            let depth = geo.meadowDepth(y)
            let step = (5 + 7 * depth) * u
            var x = rng.range(0, step)
            while x < Double(geo.width) {
                let xi = Int(x), yi = Int(y + rng.range(-1.5, 1.5) * u)
                if xi < geo.width, yi < geo.height, yi > geo.riseTop[xi] + 2, !geo.inPond(xi, yi), !geo.inPond(xi, yi + 4),
                   !geo.inPond(xi, yi - 2), land.kind[yi * geo.width + xi] >= VLayer.rise {
                    tufts.append(Tuft(x: Int32(xi), y: Int32(yi), light: rng.chance(0.5), large: depth > 0.55,
                                      flower: Float(rng.unit()), seed: UInt16(rng.int(0, 65535))))
                }
                x += step * rng.range(0.7, 1.4)
            }
            y += max(2, (3 + 5 * depth) * u)
        }
        var bx = 0.0
        let Wd = Double(geo.width), Hd = Double(geo.height)
        while bx < Wd {
            let edge = clamp(max(1 - bx / (0.3 * Wd), (bx - 0.68 * Wd) / (0.32 * Wd)), 0, 1)
            if rng.chance(0.22 + 0.78 * edge) {
                blades.append(Blade(x: bx, base: Hd + 2 - rng.range(0, 5) * u,
                                    height: (6 + (10 + 22 * edge) * rng.unit()) * u, lean: rng.range(-0.35, 0.35),
                                    phase: rng.range(0, 6.28), dark: rng.chance(0.7), head: rng.chance(0.18)))
            }
            bx += rng.range(1.2, 3.6) * u
        }
        let base = geo.treeBase
        for _ in 0..<160 {
            let a = rng.range(0, 2 * .pi), r = pow(rng.unit(), 0.6) * tree.height * 0.9
            let x = Int(base.x + cos(a) * r * 1.3), y = Int(base.y + abs(sin(a)) * r * 0.25 + rng.range(-1, 3) * u)
            if x >= 0, x < geo.width, y > geo.riseTop[clamp(x, 0, geo.width - 1)], y < geo.height, !geo.inPond(x, y) {
                litterSpots.append((Int32(x), Int32(y)))
            }
        }

        // A sky to open under, then warm the valley up: four minutes of weather and year before zero, so
        // the snow, the ice and the crown are what the season makes them.
        for _ in 0..<5 { sky.spawn(depth: pow(rng.unit(), 0.8), x: rng.range(0, Double(geo.width)), wind: 1) }
        let warm = 240.0
        time = -warm
        _ = tree.advance(yearPhase: yearPhase)
        weather.warming = true
        while time < 0 { update(dt: 0.25) }
        weather.warming = false
        weather.particles.removeAll(keepingCapacity: true)
    }

    deinit {
        lutDay.deallocate(); lutDusk.deallocate(); lutNight.deallocate(); luts.deallocate()
        rowBuffer.deallocate()
    }

    // MARK: The clock

    var yearPhase: Double {
        let p = (yearStart + time / Self.yearLength).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }
    var dayPhase: Double {
        let p = (dayStart + time / Self.dayLength).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }
    var season: Int { ValleyWeather.season(yearPhase) }

    /// The share of the day that is daylight: long in summer, short in winter. A touch under half on
    /// the year, so the brightest things (a clear sky, snow) are out less than half the time (rail 8).
    var dayFraction: Double { 0.455 + 0.1 * cos(2 * .pi * (yearPhase - 0.375)) }

    /// How far into the light change: 0 full day, 1 dusk (or dawn), 2 full night.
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

    /// The sun's place along its arc (0 rising … 1 setting), nil while it is well below.
    var sunArc: Double? {
        let df = dayFraction
        let u = (dayPhase - (0.5 - df / 2)) / df
        return u > -0.08 && u < 1.08 ? u : nil
    }

    func sunPosition(_ u: Double) -> Vec2 {
        let W = Double(geo.width), H = Double(geo.height), eye = Double(geo.eye)
        let top = H * (0.16 - 0.09 * cos(2 * .pi * (yearPhase - 0.375)))
        return Vec2(-0.04 * W + 1.08 * W * u, eye - (eye - top) * sin(.pi * u))
    }

    var moonAge: Double {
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
        let W = Double(geo.width), H = Double(geo.height), eye = Double(geo.eye)
        return Vec2(-0.04 * W + 1.08 * W * u, eye - (eye - H * 0.11) * sin(.pi * u))
    }

    var moonlight: Double {
        guard let u = moonArc, night > 0 else { return 0 }
        return (1 - cos(2 * .pi * moonAge)) / 2 * sin(.pi * u) * night
    }

    /// The season's palette as (from, to, t).
    var seasonMix: (Int, Int, Float) {
        var s = (yearPhase - 0.125) * 4
        s = s.truncatingRemainder(dividingBy: 4)
        if s < 0 { s += 4 }
        let i = Int(s)
        let t = smoothstep(0.25, 0.75, s - Double(i))
        return (i % 4, (i + 1) % 4, Float(t))
    }

    var summerness: Double { max(0, cos(2 * .pi * (yearPhase - 0.375))) }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        let yp = yearPhase, dp = dayPhase
        let sunUp = light < 0.9
        let season = self.season
        weather.update(dt: dt, time: time, year: yp, day: dp, sunUp: sunUp)

        // The sky.
        sky.updateClouds(dt: dt, wind: weather.wind, target: weather.cloudTarget)
        updateStorm(dt: dt)
        updateShower()
        if weather.rainbowWanted {
            weather.rainbowWanted = false
            if sunArc != nil, light < 0.6 { bowLeft = rng.range(16, 26) }
        }
        if bowLeft > 0 {
            bowLeft -= dt
            sky.bow = min(1, sky.bow + dt / 3) * (bowLeft < 4 ? max(0, bowLeft / 4) : 1)
            if let u = sunArc {
                let s = sunPosition(u)
                sky.bowCenter = Vec2(Double(geo.width) - s.x, Double(geo.eye) + (Double(geo.eye) - s.y) * 0.55 + Double(geo.height) * 0.12)
            }
            if light > 0.8 { bowLeft = min(bowLeft, 3) }
        } else { sky.bow = 0 }
        flashLeft = max(0, flashLeft - dt)
        sky.boltLeft = max(0, sky.boltLeft - dt)

        // The tree: its year, the wind in it, what it lets go.
        let (petals, leaves) = tree.advance(yearPhase: yp)
        tree.sway += ((weather.gust * 1.3 + weather.wind / 12) * (0.6 + 0.4 * sin(time * 1.1)) - tree.sway) * approach(dt, 0.6)
        tree.shake = max(0, tree.shake - dt * 1.6)
        tree.snowOn = weather.snowCover > 0.15 ? min(1, weather.snowCover * 1.1) * (tree.clumps.contains { $0.leaves > 0.3 } ? 0 : 1) : 0
        let bloomNow = tree.clumps.reduce(0) { $0 + $1.bloom } / Double(max(1, tree.clumps.count))
        var nPetals = petals / 26 + bloomNow * (0.4 + 3 * weather.gust) * dt
        var nLeaves = leaves / 34 + (season == 1 ? 0.02 * dt : 0)
        if tree.shake > 0.5 { nPetals += bloomNow * 30 * dt; nLeaves += tree.clumps.reduce(0) { $0 + $1.leaves } / Double(max(1, tree.clumps.count)) * 30 * dt }
        emit(&nPetals, bloom: true)
        emit(&nLeaves, bloom: false)

        // What came down on the pond.
        for s in weather.splashes { pond.ring(at: s, size: 3.5 * geo.unit, strength: 0.5, life: 0.7) }
        for fl in weather.floaters { pond.float(fl.p, ink: fl.ink) }
        weather.floaters.removeAll(keepingCapacity: true)
        let summerEvening = season == 1 && light > 0.5 && light < 1.6
        pond.update(dt: dt, time: time, wind: weather.wind, gust: weather.gust, ice: weather.ice, summerEvening: summerEvening)

        // The living things.
        life.updateBirds(dt: dt, time: time, tree: tree, season: season, handNearTree: handNearTree)
        if rng.chance(dt / 200) { life.startle(from: tree.canvasPoint(Vec2(Double(tree.sw) / 2, 0)) + Vec2(0, -50), tree: tree) }
        if swallowsOut { life.updateSwallows(dt: dt, time: time, pond: pond) }
        life.nextGeese -= dt
        if !life.geeseActive, life.nextGeese <= 0 {
            life.nextGeese = rng.range(60, 140)
            let autumn = yp > 0.5 && yp < 0.72, spring = yp > 0.06 && yp < 0.2
            if (autumn || spring) && light < 1.2 { life.launchGeese(northward: spring) }
        }
        life.updateGeese(dt: dt, time: time)
        if fireflyAmount > 0 { life.updateFireflies(dt: dt, time: time) }
        life.updateFox(dt: dt, time: time, season: season, snow: weather.snowCover, snowing: weather.snowfall, night: night)
        life.updateHand(dt: dt, time: time)
    }

    var swallowsOut: Bool { yearPhase > 0.2 && yearPhase < 0.52 && light < 0.85 && weather.rain < 0.3 }
    var fireflyAmount: Double {
        let yp = yearPhase
        let season = smoothstep(0.2, 0.28, yp) * (1 - smoothstep(0.44, 0.5, yp))
        return season * night * (1 - weather.rain)
    }

    private func emit(_ count: inout Double, bloom: Bool) {
        while count > 0 {
            if count < 1, !rng.chance(count) { break }
            count -= 1
            guard let p = tree.pointInCrown(&rng, wantBloom: bloom) else { break }
            let ink: UInt8
            if bloom { ink = rng.chance(0.6) ? VInk.bloom1 : VInk.bloom0 }
            else {
                let turned = ValleyTree.turned(yearPhase, rng.unit())
                ink = rng.chance(turned) ? VInk.gold0 + UInt8(rng.int(0, 2)) : VInk.leaf1
            }
            weather.emit(ValleyParticle(kind: bloom ? .petal : .leaf, p: p, v: Vec2(0, 2), landY: weather.landingRow(p.x + 30 * geo.unit),
                                        size: 0, ink: ink, phase: rng.range(0, 6.28)))
        }
    }

    /// A shower comes with its own cloud, the rain hanging under it as it crosses the valley.
    private func updateShower() {
        guard weather.event == .shower, let c = weather.curtain else { return }
        if let i = sky.clouds.firstIndex(where: { $0.rainy }) {
            let cl = sky.clouds[i]
            weather.curtain = (cl.x + Double(cl.width) / 2, Double(cl.width) * 0.42)
            weather.curtainTop = sky.baseY(cl.depth) - 1
        } else if weather.eventAge < 1 {
            if sky.freeSlot() == nil, let far = sky.clouds.indices.min(by: { sky.clouds[$0].depth < sky.clouds[$1].depth }) {
                sky.clouds.remove(at: far)
            }
            let w = min(sky.spriteW, Int(c.half * 2.3))
            sky.spawn(depth: 0.66, x: c.center - Double(w) / 2, wind: weather.wind, rainy: true, width: w)
        }
    }

    /// The thunderhead: one rises while a storm builds, towering and spreading its anvil, then drifts
    /// off; its lightning.
    private func updateStorm(dt: Double) {
        let g = weather.stormGrowth
        if g > 0 {
            if !sky.clouds.contains(where: { $0.storm > 0 }) {
                let w = Double(geo.width)
                if sky.freeSlot() == nil, let far = sky.clouds.indices.min(by: { sky.clouds[$0].depth < sky.clouds[$1].depth }) {
                    sky.clouds.remove(at: far)
                }
                sky.spawn(depth: 0.6, x: w * rng.range(-0.1, 0.25), wind: weather.wind, storm: true)
            }
            if let i = sky.clouds.firstIndex(where: { $0.storm > 0 }) {
                sky.clouds[i].storm = max(0.02, g)
                let key = Int(g * 14)
                if key != sky.clouds[i].stormDrawn {
                    sky.clouds[i].stormDrawn = key
                    sky.paintSprite(i)
                }
                // Lightning.
                if weather.stormBuilt, weather.nextBolt <= 0 {
                    weather.nextBolt = rng.range(1.5, 5.5)
                    let c = sky.clouds[i]
                    let top = Vec2(c.x + Double(c.width) * rng.range(0.3, 0.7), sky.baseY(c.depth) - 2)
                    sky.strike(from: top, to: Double(geo.midTop[clamp(Int(top.x), 0, geo.width - 1)]) + rng.range(0, 20) * geo.unit)
                    flashLeft = 0.12
                }
            }
        }
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        if life.hand == nil { life.handShown = p }
        life.hand = p
        let b = tree.crownBounds
        let m = 24 * geo.unit
        handNearTree = p.x > b.min.x - m && p.x < b.max.x + m && p.y > b.min.y - m && p.y < Double(geo.treeBase.y) + m
        if handNearTree { life.startle(from: p, tree: tree) }
    }

    public func pointerLeft() {
        life.hand = nil
        handNearTree = false
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        let xi = Int(p.x), yi = Int(p.y)
        if geo.inPond(xi, yi) || geo.inPond(xi, yi + 2) || geo.inPond(xi, yi - 2) {
            let i = clamp(yi, 0, geo.height - 1) * geo.width + xi
            let frozen = land.iceAt[i] < UInt8(clamp(Int(weather.ice * 1.08 * 254), 0, 255))
            if frozen { pond.crack(at: p) } else { pond.drop(at: p) }
            return
        }
        let b = tree.crownBounds
        if p.x > b.min.x, p.x < b.max.x, p.y > b.min.y, p.y < geo.treeBase.y {
            tree.shake = 1
            life.startle(from: p, tree: tree)
            if tree.snowOn > 0.1 {
                for _ in 0..<40 {
                    let q = Vec2(rng.range(b.min.x, b.max.x), rng.range(b.min.y, b.max.y))
                    weather.emit(ValleyParticle(kind: .snow, p: q, v: Vec2(0, 22 * geo.unit), landY: geo.treeBase.y + rng.range(0, 8),
                                                size: rng.chance(0.3) ? 1 : 0, ink: VInk.snow, phase: rng.range(0, 6)))
                }
            }
        }
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let f = frame
        let L = light, nt = night
        land.settle(land: weather.snowCover, peaks: ValleyWeather.peaks(yearPhase))
        f.copy(from: land.layer)

        // The sky.
        // Overcast thins the stars and hides the moon.
        let clear = 1 - weather.overcast
        sky.drawStars(f, night: nt * clear * clear, time: time)
        if let u = moonArc, L > 0.45, weather.overcast < 0.45 {
            sky.moonAge = moonAge
            sky.drawMoon(f, at: moonPosition(u))
        }
        var sunX = Double(geo.width) / 2
        if let u = sunArc, L < 1.4 {
            let s = sunPosition(u)
            sunX = s.x
            sky.drawSun(f, at: s, low: 1 - sin(.pi * clamp(u, 0, 1)))
        }
        drawClouds()
        sky.drawBow(f)
        life.drawGeese(f)

        // The land: cloud shadows, the grass, litter, tracks.
        sky.drawShadows(f, sunlight: 1 - min(1, L), sunX: sunX)
        drawGrass()
        drawLitter()
        life.drawTracks(f)

        // The tree, its birds, the pond (which mirrors all of it), the reeds.
        tree.prepareSway(time: time)
        tree.paint(yearPhase: yearPhase)
        tree.stamp(into: f)
        pond.draw(f, tree: tree, time: time, gust: weather.gust, ice: weather.ice, snow: weather.snowCover, night: nt)
        pond.drawReeds(f, time: time, gust: weather.gust, dry: dryReeds, ice: weather.ice)
        life.drawBirds(f, tree: tree, season: season)
        drawMist()

        // Things in the air.
        life.drawFox(f)
        if swallowsOut { life.drawSwallows(f, time: time) }
        life.drawFireflies(f, time: time, amount: fireflyAmount)
        drawBlades()
        weather.drawParticles(f)
        sky.drawBolt(f)
        life.drawHand(f, season: season, night: nt, wintry: season == 3 || weather.snowCover > 0.4)
        shimmer()

        // Inks to colours: the season's palette, the hour by dither density.
        refreshPalette()
        let W = geo.width, H = geo.height
        let src = f.ink, dst = canvas.pixels
        let level = clamp(L, 0, 2) * Double(Self.steps) / 2
        let k = min(Self.steps - 1, Int(level))
        let a = luts + k * 256, b = luts + (k + 1) * 256
        let t = Float(level - Double(k))
        if t <= 0.001 || t >= 0.999 {
            let lut = t >= 0.999 ? b : a
            for i in 0..<(W * H) { dst[i] = lut[Int(src[i])] }
        } else {
            for y in 0..<H {
                let row = y * W
                let by = (y & 3) << 2
                let m0 = Dither.bayer4[by] < t, m1 = Dither.bayer4[by | 1] < t
                let m2 = Dither.bayer4[by | 2] < t, m3 = Dither.bayer4[by | 3] < t
                for x in 0..<W {
                    let m: Bool
                    switch x & 3 { case 0: m = m0; case 1: m = m1; case 2: m = m2; default: m = m3 }
                    let ink = Int(src[row + x])
                    dst[row + x] = m ? b[ink] : a[ink]
                }
            }
        }
    }

    var dryReeds: Double {
        let yp = yearPhase
        return yp > 0.5 ? smoothstep(0.6, 0.72, yp) : 1 - smoothstep(0.1, 0.2, yp)
    }

    private func drawClouds() {
        let f = frame
        let kind = land.kind
        let W = geo.width
        for c in sky.clouds {
            let buf = sky.sprites + c.slot * sky.spriteW * sky.spriteH
            let ox = Int(c.x.rounded()), oy = Int(sky.baseY(c.depth).rounded()) - c.height
            for y in 0..<c.height {
                let ty = oy + y
                guard ty >= 0, ty < geo.height else { continue }
                let row = buf + y * sky.spriteW
                for x in 0..<c.width where row[x] != 0 {
                    let tx = ox + x
                    guard tx >= 0, tx < W else { continue }
                    let i = ty * W + tx
                    if kind[i] == VLayer.sky { f.ink[i] = row[x] }
                }
            }
        }
    }

    /// The near meadow's grass in its small type, bending as gusts cross it; flowers in spring and
    /// summer; under snow, a sparkle of `*` and `.`.
    private func drawGrass() {
        let f = frame
        let W = Double(geo.width)
        let yp = yearPhase
        let flowers = yp < 0.5 ? smoothstep(0.1, 0.18, yp) * (1 - smoothstep(0.38, 0.48, yp)) * 0.16 : 0
        let snowLevel = UInt8(clamp(Int(weather.snowCover * 1.12 * 254), 0, 255))
        let gustPhase = time * 0.42
        let dry = yp > 0.5 && yp < 0.76
        for t in tufts {
            let x = Int(t.x), y = Int(t.y)
            let i = y * geo.width + x
            if land.snowAt[i] < snowLevel {
                // Snow: now and then a glint of `*`.
                let tw = sin(time * 1.7 + Double(t.seed))
                if t.flower < 0.12, tw > 0.75 { f.glyph(.star, large: false, x - 1, y - 1, VInk.snowShade) }
                else if t.flower < 0.3, tw > 0.2 { f.plot(x, y, VInk.snowShade) }
                continue
            }
            let base = f.ink[i]
            if Double(t.flower) < flowers {
                let ink = t.seed & 1 == 0 ? VInk.flower : VInk.flower2
                f.glyph(t.seed & 2 == 0 ? .star : .dot, large: false, x - 1, y - 1, ink)
                f.plot(x, y + 2, VInk.grass1)
                continue
            }
            let g = Noise.smooth(Double(x) / W * 3.2 - gustPhase, seed: windSeed) * weather.gust * 1.6
            let glyph: VGlyph
            if g > 0.55 { glyph = .comma }
            else if g > 0.35 { glyph = t.seed & 4 == 0 ? .grave : .tick }
            else { glyph = dry ? (t.seed & 3 == 0 ? .comma : .dot) : (t.seed & 1 == 0 ? .tick : .quote) }
            let light = t.light ? (base >= VInk.grass3 ? VInk.grass2 : min(VInk.grass3, base &+ 1)) : max(VInk.grass0, base &- 1)
            guard base >= VInk.grass0, base <= VInk.grass3 else { continue }
            f.glyph(glyph, large: t.large, x, y, light)
        }
    }

    /// The near grass: tall blades that bend as each gust comes through, seed heads on some; straw in
    /// autumn, dry stalks standing out of the snow in winter.
    private func drawBlades() {
        let f = frame
        let yp = yearPhase
        let wintry = weather.snowCover > 0.35
        let straw = yp > 0.55 && yp < 0.8
        let g = weather.gust, w = weather.wind
        for b in blades {
            let bend = b.lean + g * (0.45 + 0.35 * sin(time * 1.5 + b.phase)) + w * 0.012
            let stalk: UInt8 = wintry ? VInk.barkLight : (straw ? (b.dark ? VInk.grass1 : VInk.grass2) : (b.dark ? VInk.grass0 : VInk.grass1))
            let tip: UInt8 = wintry ? VInk.bark : (straw ? VInk.grass3 : VInk.grass2)
            let h = b.height * (wintry ? 0.7 : 1)
            let n = Int(h)
            guard n > 1 else { continue }
            var tx = 0, ty = 0
            for k in 0..<n {
                let t = Double(k) / h
                let x = Int((b.x + bend * t * t * h * 0.55).rounded())
                let y = Int(b.base) - k
                f.plot(x, y, k > n * 2 / 3 ? tip : stalk)
                tx = x; ty = y
            }
            if b.head {
                let head: UInt8 = wintry ? VInk.snow : (straw ? VInk.gold2 : VInk.grass3)
                f.plot(tx, ty - 1, head); f.plot(tx + 1, ty, head); f.plot(tx - 1, ty, head)
                f.plot(tx, ty - 2, head)
            }
        }
    }

    private func drawLitter() {
        let p = weather.petalLitter, l = weather.leafLitter
        guard p > 0.02 || l > 0.02 else { return }
        let n = litterSpots.count
        let petals = Int(Double(n) * min(1, p)), leaves = Int(Double(n) * min(1, l))
        for (k, s) in litterSpots.enumerated() {
            let x = Int(s.x), y = Int(s.y)
            let i = y * geo.width + x
            guard VInk.isLand[Int(frame.ink[i])], frame.ink[i] != VInk.snow, frame.ink[i] != VInk.snowShade else { continue }
            if k < petals { frame.ink[i] = k & 1 == 0 ? VInk.bloom1 : VInk.bloom0 }
            else if n - k <= leaves { frame.ink[i] = k % 3 == 0 ? VInk.gold0 : (k % 3 == 1 ? VInk.gold1 : VInk.gold2) }
        }
    }

    /// Mist in the low ground: long streaks drifting with the air, solid at their heart, dithered at
    /// their edges.
    private func drawMist() {
        let m = weather.mist
        guard m > 0.03 else { return }
        let f = frame
        let W = geo.width
        let u = geo.unit
        let kx = 0.022 / u, ky = 0.33 / u
        let drift = time * 0.06 + weather.wind * time * 0.004
        for cell in land.mistCells {
            let i = Int(cell.index)
            let x = i % W, y = i / W
            let n = Double(mistTexture.sample(Double(x) * kx + drift, Double(y) * ky))
            let d = m * Double(cell.depth) / 255 * (0.15 + 1.5 * n * n)
            let ink = f.ink[i]
            guard VInk.isLand[Int(ink)] || land.kind[i] == VLayer.pond else { continue }
            if d > 0.8 || Double(valleyBayer(x, y)) < d * 1.1 { f.ink[i] = VInk.mist }
        }
    }

    /// Summer heat shimmer: the air over the far hills wavers at midday.
    private func shimmer() {
        guard let u = sunArc else { return }
        let amount = summerness * (1 - weather.overcast) * sin(.pi * clamp(u, 0, 1)) * (light < 0.5 ? 1 : 0)
        guard amount > 0.25 else { return }
        let W = geo.width
        let top = max(0, (geo.mountainTop.min() ?? geo.eye) - 2), bottom = min(geo.height, geo.eye + Int(0.035 * Double(geo.height)))
        for y in top..<bottom {
            let s = sin(Double(y) * 1.9 + time * 9) + sin(Double(y) * 0.7 - time * 5.3)
            let off = Int((s * 0.5 * amount * 1.4).rounded())
            guard off != 0 else { continue }
            let row = frame.ink + y * W
            rowBuffer.update(from: row, count: W)
            for x in 0..<W { row[x] = rowBuffer[clamp(x - off, 0, W - 1)] }
        }
    }

    func refreshPalette() {
        let s = seasonMix
        let o = weather.overcast, mo = moonlight
        let flash = flashLeft > 0
        let key = s.0 &* 100_000 &+ Int(s.2 * 40) &* 1000 &+ Int(o * 20) &* 30 &+ Int(mo * 10) &* 2 &+ (flash ? 1 : 0)
        guard key != lutKey else { return }
        lutKey = key
        ValleyPalette.build(season: (s.0, s.1, Float(Int(s.2 * 40)) / 40), overcast: Float(Int(o * 20)) / 20,
                            moon: Float(Int(mo * 10)) / 10, flash: flash, day: lutDay, dusk: lutDusk, night: lutNight)
        let half = Self.steps / 2
        for k in 0...Self.steps {
            let (from, to, t): (UnsafeMutablePointer<UInt32>, UnsafeMutablePointer<UInt32>, Float) =
                k <= half ? (lutDay, lutDusk, Float(k) / Float(half)) : (lutDusk, lutNight, Float(k - half) / Float(half))
            let out = luts + k * 256
            // The sky lets go of the afterglow quickly once the sun is down (it keeps the golden band
            // at dusk itself, but no bright sky lingers into the night — rail 8).
            let skyT = k > half ? t.squareRoot() : t
            for i in 0..<VInk.count {
                out[i] = RGB(packed: from[i]).mixed(RGB(packed: to[i]), i <= Int(VInk.sky6) ? skyT : t).packed
            }
        }
    }
}

/// Its year and its day, as the rebuild and the web read them (SceneYear.swift).
extension Valley: SeasonalScene {
    static var yearSeconds: Double { yearLength }
    var sceneYear: Double { yearPhase }
    var sceneDay: Double? { dayPhase }
}
