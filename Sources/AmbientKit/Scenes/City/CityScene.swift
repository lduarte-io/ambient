import Foundation

// SCENE `city` — a pixel city through all four seasons, side-on at street level with the rooftops above.
//
// STATUS (VX-1035 S7) — ADOPTED by an Opus successor 2026-11-22; the record is
//   `notes/vx-1035/city-handoff.md` (the brief verbatim, the design, what was looked at, the pins).
// DESIGN: three clocks. The SCENES' clock (`environment.now`, the true time at 1× and the show's speed
//   otherwise — ShowClock) gives the hour: the sky, the lamps, the lit windows, the traffic. The TRUE
//   time (`environment.realNow`) is what the billboard says — its time, its date and its greeting — so
//   a clock face never runs fast, at any speed and in any sped-up clip (ladder round 1, M1). The city's
//   OWN YEAR (`CityYear`, 1200 s, a pure function of the summed `dt`, starting at a seed-chosen phase;
//   0 spring · 0.25 summer · 0.5 autumn · 0.75 winter) gives the season: the day's length, the trees,
//   the weather, the snow, what is on the street. Every seasonal thing asks a smooth curve in
//   `CityYear`. Tests place the year with `init(… yearPhase:)` and hold it with `year.rate = 0`.
// CLICKS: the cat looks at you; the billboard turns; a tree shakes down petals, leaves or snow; the
//   hydrant opens on a warm day (and shuts); a window lights or darkens.
// DONE (2026-11-22): every season built, looked at (noon, dusk, night, the turns, a year at 16×) and
//   pinned — a signature per season, the turns, burn-in per season held (deep winter on its own), the
//   click storm in summer and deep winter, every size; 0.14–0.25 ms a frame. At the merge the city's
//   `group` meets `ambient.json`'s order and two DirectorOrderTests (the record's §5a).
// LOOK: `CITY_SHEET=dir CITY_SHEET_SPEC="0.86@12:00+140!,…" swift test -c release --filter cityContactSheet`.
//
// Cars, taxis, vans and a bus pass in two lanes; people walk the sidewalk (umbrellas up in the rain); a
// cat lives on a low roof beside a billboard that tells the time and the temperature outside; pigeons
// visit; windows light and go dark; neon signs flicker and spell themselves out; a train crosses the
// elevated line now and then. The sky follows the time of day on the scenes' clock (the real time at
// 1×) — dawn, day, golden hour, dusk, night with stars and the moon in its true phase — while the
// billboard keeps the true time whatever the speed. The pointer is a little moth: the
// cat watches it, pigeons start from it; a click lights or darkens a window, makes the cat look at you,
// or turns the billboard to its next panel.

public final class CityScene: AmbientScene {
    public static let name = "city"
    public static let summary = "A pixel city through the year — blossom, summer storms, falling leaves, snow and its lights — with traffic, walkers, a rooftop cat and the time on a billboard"
    public static let isColor = true
    public static let group = SceneGroup.seasons

    let size: PixelSize
    let W: Int, H: Int
    var rng: SplitMix64
    var time = 0.0
    /// Where the clocks and the temperature come from (a test hands in its own).
    let environment: AmbientEnvironment
    let timeZone: TimeZone
    let twelveHour: Bool

    let layout: CityLayout
    /// The scenes' clock (`environment.now`): the hour the sky, the lamps and the street follow.
    var clock = CityClock()
    /// The true time (`environment.realNow`): what the billboard says.
    var boardClock = CityClock()
    var light = CityLight.day
    var officeShare: Float = 0
    var weather: CityWeather
    var street: CityStreet
    var roof: CityRoof
    var sky: CitySky
    var billboard: CityBillboard
    var boardText = CityBoardText()
    var boardKey = -1
    var temperatureSeen: String?
    var cold = false
    /// The city's own year (the season), beside the real clock (the hour).
    var year: CityYear
    var snow = CitySnow()
    /// Per column, whether a patch of sun lies there this frame (what makes settled snow blaze).
    var sunCol: [UInt8]
    var sunAny = false
    /// The light before the snow's "exposure" darkens the street (what the snow itself is painted in).
    var openLight = CityLight.day
    /// Summer's props, each 0 … 1 as it comes and goes: the open hydrant, the ice-cream cart, the washing.
    var spray = 0.0, sprayLeft = 0.0, nextSpray = 12.0
    /// The hydrant was opened by a click (it stays open on any warm day, not only the hottest).
    var sprayByHand = false
    /// Per street tree, how long it goes on swaying from a click.
    var treeShake: [Double]
    var cart = 0.0, washing = 0.0
    var rowBuffer: [UInt32]

    var events: CityEvents
    var train: (x: Double, dir: Double, cars: Int, seed: UInt32, stripe: RGB)?
    var nextTrain: Double

    /// A clicked window keeps its new state for a while: 1 lit, 2 dark, until `overrideUntil`.
    var windowOverride: [UInt8]
    var overrideUntil: [Double]

    /// The pointer, as the scene's moth sees it.
    var pointer: Vec2?
    var moth: Vec2?
    var mothLeaving = 0.0

    /// The still city through the current light, repainted when the light moves a notch.
    let backdrop: ColorCanvas
    var backdropLight: CityLight?
    /// Reused palettes, so drawing allocates nothing.
    var pal = [RGB](repeating: .black, count: 10)

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, year: nil, day: nil)
    }

    /// `SeasonalScene`'s door: the city on the host's environment, its year placed at `year` (nil: the seed's
    /// own). The city keeps no day of its own (its sky is the scenes' clock), so `day` is not read.
    convenience init(size: PixelSize, seed: UInt64, year: Double?, day: Double?) {
        self.init(size: size, seed: seed, environment: .shared, timeZone: AmbientEnvironment.shared.timeZone, twelveHour: nil,
                  yearPhase: year)
    }

    /// A test hands in its own clock and temperature, time zone and clock style, so nothing it sees
    /// depends on the machine it runs on or on another test.
    /// `yearPhase` places the city's year (0 the first day of spring … 1); nil lets the seed choose.
    init(size: PixelSize, seed: UInt64, environment: AmbientEnvironment, timeZone: TimeZone, twelveHour: Bool?,
         yearPhase: Double? = nil) {
        self.environment = environment
        self.timeZone = timeZone
        self.size = size
        W = size.width
        H = size.height
        rng = SplitMix64(seed: seed)
        // The billboard stays out from under a box the host keeps clear (the web page's title; never on the
        // Mac), read here, as the city is built, and only here (VX-1100). Where its pair had to move (that, or
        // its billboard ran off a narrow picture), the layout leaves the stream where the city as its seed drew
        // it leaves it, so everything drawn after the layout — the year, the weather, the street's life — draws
        // as for the pair as drawn: the same city, the billboard moved.
        layout = CityLayout(size: size, rng: &rng, keepClear: environment.keepClear)
        treeShake = [Double](repeating: 0, count: layout.trees.count)
        self.twelveHour = twelveHour ?? environment.twelveHourClock
        let seeded = rng.unit()
        year = CityYear(start: yearPhase ?? seeded)
        cold = CityYear.frost(year.phase) > 0.5
        street = CityStreet(rng: &rng)
        street.chill = max(CityYear.frost(year.phase), CityYear.temperature(year.phase) < 5 ? 0.3 : 0)
        street.heat = CityYear.heat(year.phase)
        street.autumn = year.phase > 0.52 && year.phase < 0.75
        roof = CityRoof(layout: layout, rng: &rng)
        let frost = CityYear.frost(year.phase)
        weather = CityWeather(rng: &rng, season: year.season, frost: frost)
        sunCol = [UInt8](repeating: 0, count: size.width + size.height * 3 / 2 + 2)
        rowBuffer = [UInt32](repeating: 0, count: size.width)
        // It opens with the season already lived in: winter's snow lying, a bank along each kerb.
        if frost > 0.6 {
            snow.depth = rng.range(0.45, 0.85) * frost
            snow.bank = [snow.depth * 0.6, snow.depth * 0.5]
            snow.road = [snow.depth * 0.45, snow.depth * 0.3]
            snow.slush = [0.4, 0.6]
            snow.icicles = 0.7
        }
        sky = CitySky(layout: layout, cloudiness: weather.cloudiness, rng: &rng)
        billboard = CityBillboard(rng: &rng)
        billboard.season = year.season
        billboard.festive = CityYear.festive(year.phase) > 0.3
        events = CityEvents(width: size.width, rng: &rng)
        nextTrain = rng.range(15, 70)
        windowOverride = [UInt8](repeating: 0, count: layout.windows.count)
        overrideUntil = [Double](repeating: 0, count: layout.windows.count)
        backdrop = ColorCanvas(size: size)
        // Start mid-life: a few cars and walkers already about.
        for _ in 0..<3 {
            for lane in 0..<2 where rng.chance(0.7) {
                street.spawnVehicle(lane: lane, W: Double(W), rng: &rng)
                if let i = street.vehicles.indices.last { street.vehicles[i].x = rng.range(0, Double(W) - 40) }
            }
        }
        for _ in 0..<5 {
            street.spawnWalker(W: Double(W), raining: weather.rain, rng: &rng)
            if let i = street.walkers.indices.last { street.walkers[i].x = rng.range(10, Double(W) - 10) }
        }
        street.vehicles.sort { $0.x < $1.x }
        readEnvironment()
    }

    // MARK: Update

    func readEnvironment() {
        clock = CityClock(date: environment.now, timeZone: timeZone)
        // The billboard's clock is always built from the true time, never shared with the scenes' clock;
        // the board reads only its time and date from it, never a light field (sunrise, sunset).
        let real = environment.realNow
        boardClock = CityClock(date: real, timeZone: timeZone)
        // The hour is the real one; the day's length is the season's, and so is the clocks' summer time
        // (an hour on noon from early spring to mid-autumn, eased in and out over a few days).
        let yp = year.phase
        let noon = 11.75 + CityYear.summerTime(yp)
        let half = (CityYear.halfDay(yp) * 60).rounded() / 60
        clock.sunrise = noon - half
        clock.sunset = noon + half
        cold = CityYear.frost(yp) > 0.5
        let temp = environment.temperatureText
        if temp != temperatureSeen {
            temperatureSeen = temp
            boardKey = -1
        }
        // What the billboard says is the true time's, never the scenes' sped-up clock's.
        let key = boardClock.hour * 60 + boardClock.minute + boardClock.day * 1440
        if key != boardKey {
            boardKey = key
            boardText = CityBoardText(clock: boardClock, twelveHour: twelveHour, temperature: temperatureSeen)
        }
        light = CityLight.at(clock, gloom: weather.gloom)
        // The season's air: a pale cold sky through the frost, a warm haze over a summer's day.
        let dayness = Double(1 - light.lamps)
        light.season(pale: CityYear.frost(yp) * (0.4 + 0.6 * dayness), haze: CityYear.heat(yp) * dayness * (1 - weather.gloom),
                     fog: weather.fog)
        openLight = light
        // Under snow the eye sets itself by the white, and everything else falls a stop darker and cooler.
        let cover = Float((min(1, snow.depth * 1.6) * 8).rounded() / 8)
        if cover > 0 {
            let k = 1 - 0.22 * cover
            light.tintR *= k * 0.95; light.tintG *= k * 0.98; light.tintB *= k * 1.03
        }
        let h = clock.hours
        var office: Float = h >= 7.5 && h < 18.5 ? 0.95 : h >= 18.5 && h < 21 ? 0.5 : 0.12
        if clock.weekday == 0 || clock.weekday == 6 { office *= 0.4 }
        officeShare = office
    }

    public func update(dt: Double) {
        time += dt
        year.advance(dt)
        readEnvironment()
        weather.update(dt, time: time, season: year.season, frost: CityYear.frost(year.phase), day: light.lamps < 0.3,
                       heat: CityYear.heat(year.phase), rng: &rng)
        let night = light.stars > 0.3
        let daylight = clock.hours > clock.sunrise + 0.2 && clock.hours < clock.sunset - 0.1 && weather.rain < 0.5
        let yp = year.phase
        street.chill = max(CityYear.frost(yp), CityYear.temperature(yp) < 5 ? 0.3 : 0)
        street.heat = CityYear.heat(yp)
        street.autumn = yp > 0.52 && yp < 0.75
        street.update(dt, layout: layout, hour: clock.hours, raining: max(weather.rain, weather.snow * 0.6), rng: &rng)
        let sunny = light.lamps < 0.2 && weather.gloom < 0.15
        roof.update(dt, layout: layout, daylight: daylight, moth: moth, hot: CityYear.heat(yp) > 0.3 && sunny,
                    cold: CityYear.temperature(yp) < 6, rng: &rng)
        billboard.season = year.season
        billboard.festive = CityYear.festive(yp) > 0.3
        for i in treeShake.indices where treeShake[i] > 0 { treeShake[i] = max(0, treeShake[i] - dt) }
        sky.update(dt, layout: layout, weather: weather, night: night, rng: &rng)
        billboard.update(dt, hasTemperature: boardText.temperature != nil, rng: &rng)
        events.update(dt, layout: layout, petalFall: CityYear.petalFall(yp), leafFall: CityYear.leafFall(yp),
                      wind: weather.wind, gust: weather.gust, rain: weather.rain, vehicles: street.vehicles,
                      night: light.lamps > 0.8,
                      clearSky: weather.cloudiness < 0.6 && weather.rain < 0.05,
                      weekend: clock.weekday == 5 || clock.weekday == 6, rng: &rng)
        updateSnow(dt)
        updateSeasonProps(dt)
        updateTrain(dt)
        updateMoth(dt)
    }

    func updateTrain(_ dt: Double) {
        if var t = train {
            t.x += t.dir * 48 * dt
            let len = Double(t.cars * (CityTrain.carLength + 2))
            train = (t.dir > 0 && t.x > Double(W) + 4) || (t.dir < 0 && t.x + len < -4) ? nil : t
        } else {
            nextTrain -= dt
            if nextTrain <= 0 {
                nextTrain = rng.range(70, 220) / max(0.35, CityStreet.traffic(clock.hours))
                let dir = rng.chance(0.5) ? 1.0 : -1.0
                let cars = rng.int(3, 5)
                let len = Double(cars * (CityTrain.carLength + 2))
                let stripes: [UInt32] = [0xC8302A, 0x2A6AC8, 0x2A9A5A, 0xE89A2A, 0x8A3AA8]
                train = (dir > 0 ? -len - 2 : Double(W) + 2, dir, cars, UInt32(truncatingIfNeeded: rng.next()),
                         RGB(hex: stripes[rng.int(0, stripes.count - 1)]))
            }
        }
    }

    func updateMoth(_ dt: Double) {
        if let p = pointer {
            var m = moth ?? p
            // It flutters about the pointer, never quite on it.
            let wobble = Vec2(Noise.wander(time * 1.7, seed: 41) * 4, Noise.wander(time * 1.9, seed: 43) * 3 - 3)
            m += (p + wobble - m) * approach(dt, 0.18)
            moth = m
        } else if var m = moth {
            mothLeaving += dt
            m += Vec2(Noise.wander(time * 2, seed: 47) * 20, -26) * dt
            moth = mothLeaving > 2.5 || m.y < -6 ? nil : m
        }
    }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) {
        pointer = Vec2(x, y)
        mothLeaving = 0
    }

    public func pointerLeft() {
        pointer = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        let px = Int(x.rounded(.down)), py = Int(y.rounded(.down))
        // The cat, generously.
        let (s, sx, sy) = roof.cat.sprite(ledge: layout.ledgeY)
        if px >= sx - 4, px < sx + s.w + 4, py >= sy - 5, py <= layout.ledgeY + 2 {
            roof.lookAtYou(&rng)
            return
        }
        if layout.billboard.contains(px, py) {
            billboard.advance(&rng)
            return
        }
        if onHydrant(px, py), clickHydrant() { return }
        if let t = treeAt(px, py) {
            shakeTree(t)
            return
        }
        for (i, w) in layout.windows.enumerated() {
            let r = CityRect(x: Int(w.x) - 1, y: Int(w.y) - 1, w: Int(w.w) + 2, h: Int(w.h) + 2)
            if r.contains(px, py) {
                let lit = windowLit(i)
                windowOverride[i] = lit ? 2 : 1
                overrideUntil[i] = time + 150
                return
            }
        }
    }

    // MARK: Windows

    /// Whether window `i` is lit now: its own schedule under the hour's share, unless it was clicked.
    func windowLit(_ i: Int) -> Bool {
        if windowOverride[i] != 0 {
            if overrideUntil[i] > time { return windowOverride[i] == 1 }
            windowOverride[i] = 0
        }
        let w = layout.windows[i]
        // At night the cleaners work through each tower a floor at a time.
        if w.office, officeShare < 0.2, Int(w.row) == cleaningFloor(Int(w.building)) { return true }
        let share = w.office ? officeShare : light.windowShare
        guard share > 0.001 else { return false }
        let t = Float(time) + w.phase
        let cycles = t / w.period
        let cycle = cycles.rounded(.down)
        // Some evenings a window stays dark (nobody home).
        if CityHash.unit(w.seed, UInt32(truncatingIfNeeded: Int(cycle))) > 0.8 { return false }
        return cycles - cycle < w.duty * min(1, share)
    }

    /// The floor the cleaners are on in building `b` (-1: none), a few minutes a floor, top to bottom.
    func cleaningFloor(_ b: Int) -> Int {
        let rows = layout.buildings[b].rows
        guard rows > 0 else { return -1 }
        let shift = Int((time + Double(b) * 97) / 170)
        // Now and then they take a break.
        if CityHash.unit(UInt32(b), UInt32(truncatingIfNeeded: shift)) < 0.25 { return -1 }
        return (shift * 3 + b) % rows
    }

    // MARK: Draw

    public func draw(into c: ColorCanvas) {
        if backdropLight != light {
            backdrop.clear(.black)
            layout.paintBackdrop(into: backdrop, light: light)
            backdropLight = light
        }
        c.pixels.baseAddress!.update(from: backdrop.pixels.baseAddress!, count: size.count)
        markSun()
        drawSky(c)
        drawFireworks(c)
        drawFarLights(c)
        drawTrain(c)
        drawWindows(c)
        drawOpenWindows(c)
        drawFireEscapes(c)
        drawShops(c)
        drawSigns(c)
        billboard.draw(into: c, face: layout.face, text: boardText, weather: weather.kind, time: time)
        drawAutumnAndSpring(c)
        drawGarden(c)
        drawRoofSnow(c)
        drawRoof(c)
        drawVentSteam(c)
        drawPuddles(c)
        drawStreetSnow(c)
        drawSummer(c)
        drawTrees(c)
        drawFestive(c)
        drawStreetLight(c)
        drawLampMoths(c)
        drawLeaves(c)
        drawWalkers(c)
        drawVehicles(c)
        drawShimmer(c)
        drawFog(c)
        drawFlash(c)
        drawWeather(c)
        drawMoth(c)
    }
}

/// Its year, as the rebuild and the web read it (SceneYear.swift); its hour is the scenes' clock, not its own.
extension CityScene: SeasonalScene {
    static var yearSeconds: Double { CityYear.length }
    var sceneYear: Double { year.phase }
    var sceneDay: Double? { nil }
}
