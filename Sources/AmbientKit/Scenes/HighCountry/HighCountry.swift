import Foundation

// SCENE — seasons in the high country (VX-1035 plan §6 row N2): the valley's successor, set in Colorado.
//
// STATUS (keep current in every commit — a fresh agent adopts the branch from this block)
// Design: indexed pixel art like the valley (HCInk: inks into a byte frame, HCPalette: one LUT pass,
//   the hour handed over by ordered dither). The year is 1200 s and the day 90 s, both pure functions of
//   accumulated dt (`time`); tests place the year with init(size:seed:year:day:).
//   HCLand: the place far to near (peaks with couloirs fanning from the summits, snow by the calendar,
//     forested ridge with aspen stands, foothills, meadow, creek, beaver pond), cached and re-settled only
//     when a snow level (1/96 steps), the drifts' phase or a leaf level moves a step. HCTrees: what stands
//     on it (cabin, willow thickets, lodge, boulder, aspen grove, spruce, the cottonwood, the fence).
//   HCSky: stars and the Milky Way wheeling through the night, sun, moon (and the harvest moon), clouds as
//     sprites with shadows crossing the land, the thunderhead, lightning, rainbow, spindrift.
//   HCWeather: climate, events by season (the summer storm builds late morning, breaks, clears with the
//     sun low), snow, ice, frost, the particle pool (bounded, oldest out). HCCreek: creek, the pond that
//     mirrors the range, ice, rings, cracks, the beaver. HCMeadow: grass, flowers, litter, mist and steam.
//   HCLife + HCSprites: fox, elk, marmot, hawk, the tree's birds, robins, owl, hare, hummingbird,
//     bluebird, the hand's stand-in. HCLiving: the per-frame glue, the pointer, the clicks by place.
// STATE (an Opus successor, 2026-11-22): finished to the bar and looked at (the gallery, the zoo of
//   close-ups and the storm series in HighCountryTests: HC_GALLERY=dir [HC_ONLY=storm], HC_ZOOM=dir).
//   Its own tests green; burn-in year 51%, each season under 60% (deep winter 47%); bench ~0.2-0.4
//   ms/frame at 1x, ~0.6-0.8 at 16x, update under 0.01 ms. The record: notes/vx-1035/high-country-handoff.md.
//   At the merge (not this branch's files): ambient.json's order and DirectorOrderTests' 16-scene pins
//   must name high-country (seasons, after bonsai).

public final class HighCountry: AmbientScene {
    public static let name = "high-country"
    public static let summary = "A year in the Colorado high country: peaks, aspens, a creek, elk and a fox; the seasons and the days"
    public static let isColor = true
    public static let group = SceneGroup.seasons
    public static let title = "Seasons in the high country"

    let size: PixelSize
    let geo: HCGeometry
    var rng: SplitMix64
    let land: HCLand
    let sky: HCSky
    let weather: HCWeather
    let water: HCWater
    let meadow: HCMeadow
    let life: HCLife
    let frame: HCFrame
    /// The cottonwood shaken by a click (1 … 0).
    var shake = 0.0

    /// Seconds the scene has run: the year and the day are pure functions of it.
    var time = 0.0
    let yearStart: Double
    let dayStart: Double
    let moonStart: Double

    static let yearLength = 1200.0
    static let dayLength = 90.0
    static let lunarDays = 7.3

    let lutDay: UnsafeMutablePointer<UInt32>
    let lutDusk: UnsafeMutablePointer<UInt32>
    let lutNight: UnsafeMutablePointer<UInt32>
    let luts: UnsafeMutablePointer<UInt32>
    static let steps = 16
    var lutKey = -1
    var flashLeft = 0.0
    var bowLeft = 0.0
    var leafLevels = [UInt8](repeating: 0, count: 8)

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `year` and `day` place the opening moment (0 = the first day of spring; 0.5 = noon; nil = the seed's
    /// own): `SeasonalScene`'s door, which the rebuild, the tests and the renders use to stand in any season
    /// at any hour.
    init(size: PixelSize, seed: UInt64, year: Double?, day: Double?) {
        self.size = size
        rng = SplitMix64(seed: seed)
        geo = HCGeometry(size: size, seed: rng.next())
        land = HCLand(geo: geo, seed: rng.next())
        sky = HCSky(geo: geo, seed: rng.next())
        weather = HCWeather(geo: geo, seed: rng.next())
        water = HCWater(geo: geo, seed: rng.next())
        meadow = HCMeadow(geo: geo, land: land, seed: rng.next())
        life = HCLife(geo: geo, land: land, seed: rng.next())
        frame = HCFrame(width: geo.width, height: geo.height)
        let y0 = rng.unit(), d0 = rng.range(0.32, 0.6), m0 = rng.unit()
        yearStart = year ?? y0
        dayStart = day ?? d0
        moonStart = m0
        lutDay = .allocate(capacity: 256); lutDay.initialize(repeating: 0xFF00_0000, count: 256)
        lutDusk = .allocate(capacity: 256); lutDusk.initialize(repeating: 0xFF00_0000, count: 256)
        lutNight = .allocate(capacity: 256); lutNight.initialize(repeating: 0xFF00_0000, count: 256)
        luts = .allocate(capacity: 256 * (Self.steps + 1)); luts.initialize(repeating: 0xFF00_0000, count: 256 * (Self.steps + 1))

        // Warm up: two minutes of weather before zero, from what the calendar says should lie.
        let warm = 120.0
        time = -warm
        let p0 = yearPhase
        let deep = p0 > 0.8 || p0 < 0.07 ? 1.0 : (p0 >= 0.74 ? (p0 - 0.74) / 0.06 : (p0 < 0.12 ? (0.12 - p0) / 0.05 : 0))
        weather.snowCover = 0.85 * deep
        weather.ice = deep
        for _ in 0..<4 { sky.spawn(x: rng.range(0, Double(geo.width)), depth: rng.unit()) }
        weather.warming = true
        while time < 0 { update(dt: 0.25) }
        weather.warming = false
        weather.particles.removeAll(keepingCapacity: true)
        weather.cursor = 0
    }

    deinit {
        lutDay.deallocate(); lutDusk.deallocate(); lutNight.deallocate(); luts.deallocate()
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
    var season: Int { HCWeather.season(yearPhase) }

    /// The share of the day that is daylight: long in summer, short in winter; under half on the year,
    /// so the sky and the snow are bright less than half the time (rail 8).
    var dayFraction: Double { 0.43 + 0.09 * cos(2 * .pi * (yearPhase - 0.375)) }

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

    var sunArc: Double? {
        let df = dayFraction
        let u = (dayPhase - (0.5 - df / 2)) / df
        return u > -0.08 && u < 1.08 ? u : nil
    }

    func sunPosition(_ u: Double) -> Vec2 {
        let W = Double(geo.width), H = Double(geo.height)
        // (Tall: the arc set down with the range, its top lifted into the deeper sky.)
        let eye = geo.tall ? geo.far(0.5) : H * 0.5
        let top = geo.tall ? geo.far(0.13 - 0.085 * cos(2 * .pi * (yearPhase - 0.375))) - geo.drop * 0.55
            : H * (0.13 - 0.085 * cos(2 * .pi * (yearPhase - 0.375)))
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
        let W = Double(geo.width), H = Double(geo.height)
        if geo.tall {
            let eye = geo.far(0.5), top = geo.far(0.06) - geo.drop * 0.55
            return Vec2(-0.04 * W + 1.08 * W * u, eye - (eye - top) * sin(.pi * u))
        }
        return Vec2(-0.04 * W + 1.08 * W * u, H * 0.5 - (H * 0.5 - H * 0.06) * sin(.pi * u))
    }

    var moonlight: Double {
        guard let u = moonArc, night > 0 else { return 0 }
        return (1 - cos(2 * .pi * moonAge)) / 2 * sin(.pi * u) * night
    }

    /// The season's palette as (from, to, t): each is itself at its middle and hands over across the turn.
    var seasonMix: (Int, Int, Float) {
        var s = (yearPhase - 0.125) * 4
        s = s.truncatingRemainder(dividingBy: 4)
        if s < 0 { s += 4 }
        let i = Int(s)
        let t = smoothstep(0.2, 0.8, s - Double(i))
        return (i % 4, (i + 1) % 4, Float(t))
    }

    var summerness: Double { max(0, cos(2 * .pi * (yearPhase - 0.375))) }

    /// How far the leaves are out, by stand (0…3 the aspens, 4 the cottonwood): 0 bare … 1 full.
    func leafOut(_ group: Int) -> Double {
        let yp = yearPhase
        if group == 4 { return min(smoothstep(0.17, 0.245, yp), 1 - smoothstep(0.645, 0.735, yp)) }
        let o = HCPalette.aspenOffsets[group]
        return min(smoothstep(0.155 + o / 2, 0.225 + o / 2, yp), 1 - smoothstep(0.59 + o, 0.66 + o, yp))
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        let yp = yearPhase, dp = dayPhase
        let sunUp = light < 0.9
        let days = (dayStart + time / Self.dayLength).rounded(.down)
        let years = (yearStart + time / Self.yearLength).rounded(.down)
        weather.update(dt: dt, time: time, year: yp, day: dp, dayIndex: Int(days), yearIndex: Int(years), sunUp: sunUp, light: light)
        sky.update(dt: dt, wind: weather.wind, target: weather.cloudTarget)
        updateStorm(dt: dt)
        if weather.rainbowWanted {
            weather.rainbowWanted = false
            if sunArc != nil, light < 0.6 { bowLeft = rng.range(14, 22) }
        }
        if bowLeft > 0 {
            bowLeft -= dt
            sky.bow = min(1, sky.bow + dt / 3) * (bowLeft < 4 ? max(0, bowLeft / 4) : 1)
            if let u = sunArc {
                let s = sunPosition(u)
                sky.bowCenter = geo.tall ? Vec2(Double(geo.width) - s.x, geo.far(0.62) + (geo.far(0.5) - s.y) * 0.5)
                    : Vec2(Double(geo.width) - s.x, Double(geo.height) * 0.62 + (Double(geo.height) * 0.5 - s.y) * 0.5)
            }
            if light > 0.7 { bowLeft = min(bowLeft, 2) }
        } else { sky.bow = 0 }
        flashLeft = max(0, flashLeft - dt)
        sky.boltLeft = max(0, sky.boltLeft - dt)
        updateLiving(dt: dt)
    }

    /// The thunderhead rises over the peaks while a storm builds; its lightning strikes a far ridge.
    private func updateStorm(dt: Double) {
        let g = weather.stormGrowth
        guard g > 0 else {
            // Spent: what is left of it drifts off east with the ordinary clouds.
            for i in sky.clouds.indices where sky.clouds[i].storm > 0.02 { sky.clouds[i].storm = 0.02 }
            return
        }
        if !sky.clouds.contains(where: { $0.storm > 0 }) {
            if sky.freeSlot() == nil, let far = sky.clouds.indices.min(by: { sky.clouds[$0].depth < sky.clouds[$1].depth }) {
                sky.clouds.remove(at: far)
            }
            sky.spawn(x: Double(geo.width) * rng.range(0.2, 0.46), depth: 0.5, storm: true)
        }
        guard let i = sky.clouds.firstIndex(where: { $0.storm > 0 }) else { return }
        // It towers while the storm builds and slumps as it passes; then it drifts off east.
        sky.growStorm(i, to: g)
        if weather.stormBuilt, weather.nextBolt <= 0 {
            // Out of the cloud deck overhead, down to the forested ridge under the peaks.
            weather.nextBolt = rng.range(1.2, 4.5)
            let c = sky.clouds[i]
            let W = Double(geo.width)
            let fx = clamp(c.x + Double(c.width) * rng.range(0.15, 0.85), 8, W - 9)
            let from = Vec2(fx, geo.far(rng.range(0.06, 0.2)))
            let tx = clamp(fx + rng.range(-50, 50) * geo.unit, 4, W - 5)
            sky.strike(from: from, to: Vec2(tx, Double(geo.ridgeTop[Int(tx)]) + rng.range(1, 8) * geo.unit))
            flashLeft = 0.14
        }
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let f = frame
        let L = light, nt = night
        let snowy = weather.snowCover > 0.02 || weather.peaks(yearPhase) > 0.05
        for g in 0..<5 { leafLevels[g] = UInt8(clamp(Int(leafOut(g) * 51) * 5, 0, 255)) }
        // Snow settles in steps of 1/96 (a full re-settle of the land is a pass over every pixel).
        let cover = (weather.snowCover * 96).rounded() / 96
        land.settle(land: cover, peaks: weather.peaks(yearPhase), phase: snowy ? UInt8(truncatingIfNeeded: Int(time / 1.6)) : 0, leaves: leafLevels)
        f.copy(from: land.layer)

        let clear = 1 - weather.overcast
        // The sky wheels west through the night: midnight puts it in the middle of its arc.
        let nightT = (dayPhase + 0.5).truncatingRemainder(dividingBy: 1)
        sky.drawStars(f, amount: nt * clear * clear, milkyAmount: nt * clear * clear * (0.55 + 0.45 * summerness) * (1 - 0.6 * moonlight),
                      time: time, turn: (nightT - 0.5) * 34 * geo.unit)
        if let u = moonArc, L > 0.45, weather.overcast < 0.5 {
            // The harvest moon: a full moon near the autumn equinox, swollen and amber while it is low.
            let full = max(0, 1 - abs(moonAge - 0.5) * 6), low = max(0, 1 - sin(.pi * u) * 2.2)
            let autumn = smoothstep(0.48, 0.53, yearPhase) * (1 - smoothstep(0.66, 0.72, yearPhase))
            sky.drawMoon(f, at: moonPosition(u), age: moonAge, harvest: full * low * autumn)
        }
        var sunX = Double(geo.width) / 2
        if let u = sunArc, L < 1.4, weather.overcast < 0.55 {
            let s = sunPosition(u)
            sunX = s.x
            sky.drawSun(f, at: s, low: 1 - sin(.pi * clamp(u, 0, 1)))
        }
        sky.drawSpindrift(f, amount: (season == 3 || yearPhase < 0.05 ? 1 : 0) * clamp(weather.wind / 14 + weather.gust * 0.5, 0, 1), wind: weather.wind, time: time)
        sky.draw(f, kind: land.kind)
        sky.drawShadows(f, kind: land.kind, sunlight: 1 - min(1, L), sunX: sunX)
        if let c = weather.curtain, weather.rain > 0.15 { curtainShadow(f, at: c, rain: weather.rain) }
        sky.drawBow(f, kind: land.kind)
        drawLiving(f)
        weather.draw(f, time: time)
        sky.drawBolt(f)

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

    /// Under the rain curtain the land is a shade darker, a soft-edged band moving with it.
    private func curtainShadow(_ f: HCFrame, at c: Double, rain: Double) {
        let W = geo.width, half = Double(W) * 0.26
        let xa = max(0, Int(c - half)), xb = min(W - 1, Int(c + half))
        guard xa <= xb else { return }
        let top = max(0, geo.ridgeTop[clamp(Int(c), 0, W - 1)] - 4)
        for y in top..<geo.height {
            let row = y * W
            for x in xa...xb {
                let e = abs(Double(x) - c) / half
                guard Double(hcBayer(x, y)) < rain * 0.7 * (1 - e * e), land.kind[row + x] != HLayer.sky else { continue }
                f.ink[row + x] = HInk.shaded[Int(f.ink[row + x])]
            }
        }
    }

    func refreshPalette() {
        let s = seasonMix
        let o = weather.overcast, mo = moonlight, fr = weather.frost
        let flash = flashLeft > 0
        var key = Int(yearPhase * 1500)
        key = key &* 31 &+ Int(o * 20)
        key = key &* 31 &+ Int(mo * 10)
        key = key &* 31 &+ Int(fr * 12)
        key = key &* 2 &+ (flash ? 1 : 0)
        guard key != lutKey else { return }
        lutKey = key
        HCPalette.build(year: yearPhase, season: s, overcast: Float(Int(o * 20)) / 20, moon: Float(Int(mo * 10)) / 10,
                        frost: Float(Int(fr * 12)) / 12, flash: flash, day: lutDay, dusk: lutDusk, night: lutNight)
        let half = Self.steps / 2
        for k in 0...Self.steps {
            let (from, to, t): (UnsafeMutablePointer<UInt32>, UnsafeMutablePointer<UInt32>, Float) =
                k <= half ? (lutDay, lutDusk, Float(k) / Float(half)) : (lutDusk, lutNight, Float(k - half) / Float(half))
            let out = luts + k * 256
            let skyT = k > half ? t.squareRoot() : t
            for i in 0..<HInk.count {
                out[i] = RGB(packed: from[i]).mixed(RGB(packed: to[i]), i <= Int(HInk.sky7) ? skyT : t).packed
            }
        }
    }
}

/// Its year and its day, as the rebuild and the web read them (SceneYear.swift).
extension HighCountry: SeasonalScene {
    static var yearSeconds: Double { yearLength }
    var sceneYear: Double { yearPhase }
    var sceneDay: Double? { dayPhase }
}
