import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// VX-997 — `city`, the pixel city. Every rig carries its own clock and temperature (never the shared
// environment, which other tests and the renders pin), a fixed time zone and a fixed clock style, so a
// frame depends on nothing but the seed, the clock and the hand.

/// One city with its own clock, stepped as the Director steps it (1/15 s, then the rest of 1/12).
final class CityRig {
    static let zone = TimeZone(identifier: "America/Denver")!
    let size: PixelSize
    let env = AmbientEnvironment()
    let scene: CityScene
    let canvas: ColorCanvas

    /// `year` places the city's own year (0 the first day of spring; 0.71 is a mid-November, the real
    /// date the rig's clock is pinned to); `hold` keeps that day of the year still while all else runs.
    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64, at hm: (Int, Int),
         temperature: String? = "54°F", twelveHour: Bool = true, year: Double? = 0.71, hold: Bool = false,
         keepClear: SceneBox? = nil) {
        self.size = size
        env.now = CityRig.date(hm)
        env.temperatureText = temperature
        env.keepClear = keepClear
        scene = CityScene(size: size, seed: seed, environment: env, timeZone: CityRig.zone, twelveHour: twelveHour,
                          yearPhase: year)
        if hold { scene.year.rate = 0 }
        canvas = ColorCanvas(size: size)
    }

    /// 2026-11-15 (a Sunday) at hh:mm in Denver.
    static func date(_ hm: (Int, Int)) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: hm.0, minute: hm.1))!
    }

    func step() {
        env.now = env.now.addingTimeInterval(1.0 / 12)
        scene.update(dt: 1.0 / 15)
        scene.update(dt: 1.0 / 12 - 1.0 / 15)
    }

    func run(_ seconds: Double, each: ((Int) -> Void)? = nil) {
        for f in 0..<Int((seconds * 12).rounded()) {
            step()
            each?(f)
        }
    }

    /// Clear weather that stays clear (nothing falls across what a test reads).
    func clearSkies() {
        scene.weather.kind = .clear
        scene.weather.left = 1e9
        scene.weather.rain = 0
        scene.weather.snow = 0
        scene.weather.gloom = 0
        scene.weather.fog = 0
        for i in scene.sky.drops.indices { scene.sky.drops[i].y = -1 }
        for i in scene.sky.flakes.indices { scene.sky.flakes[i].y = -1 }
    }

    func render() {
        canvas.clear(.black)
        scene.draw(into: canvas)
    }

    func hash() -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for v in canvas.pixels { h = (h ^ UInt64(v)) &* 0x100_0000_01b3 }
        return h
    }

    func pixel(_ x: Int, _ y: Int) -> RGB { canvas.color(x, y) }

    /// Drive the scene's pointer methods from a scripted hand for one frame.
    func drive(_ hand: inout WanderPointer) {
        hand.advance(dt: 1.0 / 12) { event in
            switch event {
            case let .moved(x, y): scene.pointerMoved(x: x, y: y)
            case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
            case .left: scene.pointerLeft()
            }
        }
    }
}

@Suite struct CityTests {
    // MARK: Registered, in colour

    @Test func theCityIsRegisteredAndPlaysInColourThroughTheDirector() {
        #expect(SceneRegistry.type(named: "city") == CityScene.self)
        #expect(CityScene.isColor)
        let size = PixelSize(width: 490, height: 319)
        let d = Director(size: size, config: AmbientConfig(), seed: 5, start: "city", stay: true)
        #expect(d.currentName == "city")
        for _ in 0..<24 { d.step(dt: 1.0 / 12) }
        var colours = Set<UInt32>()
        for i in stride(from: 0, to: size.count, by: 7) { colours.insert(d.frame32[i]) }
        #expect(colours.count > 40, "a colour scene paints many colours, not a dithered two")
        d.pointerMoved(x: 100, y: 100)
        d.pointerClicked(x: 100, y: 100)
        d.step(dt: 1.0 / 12)
    }

    // MARK: The same seed, the same clock, the same hand

    @Test func theSameSeedClockAndHandRenderTheSameFrames() {
        let a = CityRig(seed: 42, at: (18, 5)), b = CityRig(seed: 42, at: (18, 5))
        var ha = WanderPointer(size: a.size, seed: 9), hb = WanderPointer(size: b.size, seed: 9)
        for second in 0..<60 {
            for _ in 0..<12 {
                a.drive(&ha); a.step()
                b.drive(&hb); b.step()
            }
            if second % 12 == 5 {
                a.render(); b.render()
                #expect(a.hash() == b.hash(), "frames differ at \(second) s")
            }
        }
        let other = CityRig(seed: 43, at: (18, 5))
        other.run(60)
        other.render()
        a.render()
        #expect(other.hash() != a.hash(), "a different seed should build a different city")
    }

    // MARK: The sky follows the clock

    @Test func theSkyAndTheLightFollowTheClock() {
        func look(_ hm: (Int, Int)) -> (sky: RGB, light: CityLight) {
            let r = CityRig(seed: 5, at: hm)
            r.clearSkies()
            r.run(1)
            r.render()
            return (r.pixel(2, 1), r.scene.light)
        }
        let noon = look((12, 0)), dusk = look((17, 15)), night = look((22, 30)), dawn = look((6, 40))
        #expect(noon.light == CityLight.day)
        #expect(noon.sky.luminance > night.sky.luminance + 0.15)
        #expect(night.light.stars == 1 && night.light.lamps == 1)
        #expect(noon.light.lamps == 0 && noon.light.stars == 0)
        // Dusk and dawn sit between: some lamps, some stars, warmer than the night.
        #expect(dusk.light.lamps > 0.3 && dusk.light.stars < 1)
        #expect(dawn.light.lamps > 0 && dawn.light.lamps < 1)
        #expect(dusk.sky.r > night.sky.r)
    }

    @Test func theClockIsReadByHand() {
        let c = CityClock(date: CityRig.date((16, 41)), timeZone: CityRig.zone)
        #expect(c.hour == 16 && c.minute == 41)
        #expect(c.year == 2026 && c.month == 11 && c.day == 15 && c.weekday == 0)
        #expect(c.sunrise > 6 && c.sunrise < 8 && c.sunset > 16 && c.sunset < 18)
        #expect(CityBillboard.timeText(c, twelveHour: true) == ("4:41", "PM"))
        #expect(CityBillboard.timeText(c, twelveHour: false) == ("16:41", nil))
        #expect(CityBillboard.dateText(c) == "SUN NOV 15")
    }

    // MARK: The billboard

    /// Advance until the board shows `panel` with its scroll finished.
    static func until(_ r: CityRig, shows panel: CityBillboard.Panel, limit: Double = 90) -> Bool {
        var t = 0.0
        while t < limit {
            let b = r.scene.billboard
            if b.panel(hasTemperature: r.scene.boardText.temperature != nil) == panel,
               b.slotAge > CityBillboard.scrollSeconds + 0.1, b.slotAge < 2.5 { return true }
            r.step()
            t += 1.0 / 12
        }
        return false
    }

    /// The board's main line, read off the frame: every pixel of the line's box is lit exactly where
    /// the text's glyphs are.
    static func reads(_ r: CityRig, _ text: String) -> Bool {
        r.render()
        let face = r.scene.layout.face
        guard let line = r.scene.billboard.mainLine(r.scene.boardText, face: face), line.text == text else { return false }
        let led = CityBillboard.leds[r.scene.billboard.colour % 4]
        let w = CityFont.big.width(of: text, scale: line.scale), h = 7 * line.scale
        var lit = 0
        for y in line.y..<(line.y + h) {
            for x in line.x..<(line.x + w) {
                let on = CityFont.big.isOn(text, x: line.x, y: line.y, scale: line.scale, at: x, y)
                if on != (r.pixel(x, y) == led) { return false }
                if on { lit += 1 }
            }
        }
        return lit > 20 && face.contains(line.x, line.y) && face.contains(line.x + w - 1, line.y + h - 1)
    }

    @Test func theBillboardShowsThePinnedTimeAndTheTemperature() {
        let r = CityRig(seed: 7, at: (16, 41), temperature: "54°F")
        r.clearSkies()
        #expect(CityTests.until(r, shows: .time))
        #expect(CityTests.reads(r, "4:41"))
        #expect(CityTests.until(r, shows: .temperature))
        #expect(CityTests.reads(r, "54°F"))
        // The host's news reaches the board at once.
        r.env.temperatureText = "-3°C"
        r.run(0.2)
        #expect(CityTests.until(r, shows: .temperature))
        #expect(CityTests.reads(r, "-3°C"))
    }

    /// The billboard is a clock face: it says the TRUE time (`realNow`) at any speed, while the sky, the
    /// lamps and the street follow the scenes' clock (`now`), which runs ahead at a speed above 1×
    /// (ladder round 1, M1: at 8× for a minute the board read seven minutes ahead; at 32× for an hour,
    /// the wrong day — and every sped-up clip showed the same). Each case: the true time T, the scenes'
    /// clock three hours on, and two twins of the same seed with both clocks at T and at T + 3 h.
    @Test(arguments: [(22, 30, "10:30", "SUN NOV 15", "NIGHT"), (15, 0, "3:00", "SUN NOV 15", "AFTERNOON")])
    func theBillboardSaysTheTrueTimeWhileTheSkyFollowsTheScenesClock(hour: Int, minute: Int, time: String,
                                                                     date: String, greeting: String) {
        let real = CityRig.date((hour, minute))
        let ahead = real.addingTimeInterval(3 * 3600)
        func rig(real r: Date?, now n: Date) -> CityRig {
            let x = CityRig(seed: 7, at: (hour, minute))
            if let r { x.env.realNow = r }
            x.env.now = n // pinning `now` alone pins both clocks (the twins)
            x.clearSkies()
            x.run(1)
            return x
        }
        let sped = rig(real: real, now: ahead)
        let atReal = rig(real: nil, now: real), atAhead = rig(real: nil, now: ahead)
        // The board: the true time's words, not the scenes' clock's.
        #expect(sped.scene.boardText.time == time && sped.scene.boardText.ampm == (hour < 12 ? "AM" : "PM"))
        #expect(sped.scene.boardText.date == date && sped.scene.boardText.greeting == greeting)
        #expect(sped.scene.boardText == atReal.scene.boardText)
        #expect(sped.scene.boardText != atAhead.scene.boardText, "the twins tell the two clocks apart")
        // The sky, the lamps and the street: the scenes' clock's hour (and day: 22:30 + 3 h is Monday 1:30).
        let later = CityClock(date: ahead, timeZone: CityRig.zone)
        #expect(sped.scene.clock.hour == later.hour && sped.scene.clock.day == later.day)
        #expect(sped.scene.light == atAhead.scene.light)
        if hour == 15 { #expect(sped.scene.light != atReal.scene.light, "3 pm is day, 6 pm in November is not") }
        // And the frame itself shows the true time.
        #expect(CityTests.until(sped, shows: .time))
        #expect(CityTests.reads(sped, time))
    }

    @Test func withoutATemperatureTheBoardShowsTheTimeAndRotatesAds() {
        let r = CityRig(seed: 8, at: (21, 7), temperature: nil, twelveHour: false)
        r.clearSkies()
        var panels = Set<String>()
        var sawTemperature = false
        r.run(120) { _ in
            let p = r.scene.billboard.panel(hasTemperature: false)
            switch p {
            case .temperature: sawTemperature = true
            case .ad(let n): panels.insert("ad\(n)")
            default: panels.insert("\(p)")
            }
        }
        #expect(!sawTemperature)
        #expect(panels.contains("time") && panels.contains("date"))
        #expect(panels.filter { $0.hasPrefix("ad") }.count >= 4, "\(panels)")
        #expect(CityTests.until(r, shows: .time))
        #expect(CityTests.reads(r, "21:09") || CityTests.reads(r, "21:10") || CityTests.reads(r, "21:11"))
    }

    @Test func theTimeNeverShowsTwiceRunningInOnePlace() {
        let r = CityRig(seed: 11, at: (9, 0))
        var spots: [(Int, Int)] = []
        for _ in 0..<8 {
            #expect(CityTests.until(r, shows: .time))
            let line = r.scene.billboard.mainLine(r.scene.boardText, face: r.scene.layout.face)!
            spots.append((line.x, line.y))
            r.run(3)
        }
        for i in 1..<spots.count { #expect(spots[i] != spots[i - 1]) }
    }

    // MARK: Burn-in

    /// Rail 8 for colour: sampled every 5 s for 20 minutes, no pixel is bright (luminance over 0.5) in
    /// more than 60% of the samples — at noon, at dusk and at night, in clear weather and in rain under
    /// a low deck of cloud.
    @Test(arguments: SoakLength.some([(12, 0, "clear"), (12, 0, "rain"), (17, 20, "fair"), (21, 30, "clear"), (21, 30, "storm"), (3, 0, "cloudy")]))
    func nothingBrightStaysStill(hour: Int, minute: Int, weather: String) {
        let r = CityRig(size: PixelSize(width: 480, height: 310), seed: 3, at: (hour, minute))
        let kinds: [String: CityWeather.Kind] = ["clear": .clear, "fair": .fair, "cloudy": .cloudy, "rain": .rain, "storm": .storm]
        r.scene.weather.kind = kinds[weather]!
        r.scene.weather.left = 1e9
        var lit = [Int](repeating: 0, count: r.size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            r.run(5)
            r.render()
            for i in 0..<lit.count where RGB(packed: r.canvas.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] }!
        let share = Double(lit[worst]) / Double(samples)
        print("city nothingBrightStaysStill \(hour):\(minute) \(weather): worst pixel bright in \(Int(share * 100))% of samples at (\(worst % r.size.width), \(worst / r.size.width))")
        if SoakLength.provesBars { #expect(share < 0.6, "pixel (\(worst % r.size.width), \(worst / r.size.width)) bright in \(Int(share * 100))% of samples") }
    }

    // MARK: The pointer

    @Test func aClickTogglesAWindowsLight() {
        let r = CityRig(seed: 4, at: (21, 0))
        r.run(2)
        r.clearSkies()
        let i = r.scene.layout.windows.indices.first {
            let w = r.scene.layout.windows[$0]
            return !r.scene.windowLit($0) && !w.office && w.kind == 0 && w.x > 0 && Int(w.x) + Int(w.w) < r.size.width
        }!
        let w = r.scene.layout.windows[i]
        let cx = Double(w.x) + Double(w.w) / 2, cy = Double(w.y) + Double(w.h) / 2
        r.render()
        let before = r.pixel(Int(cx), Int(cy)).luminance
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(1)
        #expect(r.scene.windowLit(i))
        r.render()
        let after = r.pixel(Int(cx), Int(cy)).luminance
        #expect(after > before + 0.2, "the window should light: \(before) → \(after)")
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(1)
        #expect(!r.scene.windowLit(i))
        // A clicked window keeps its new state for a while, then goes back to its own schedule.
        r.scene.pointerClicked(x: cx, y: cy)
        r.run(120)
        #expect(r.scene.windowLit(i))
        r.run(40)
        #expect(r.scene.windowOverride[i] == 0 || r.scene.overrideUntil[i] <= r.scene.time)
    }

    @Test func clickingTheCatMakesItLookAtYou() {
        let r = CityRig(seed: 6, at: (13, 0))
        r.run(1)
        let (s, sx, sy) = r.scene.roof.cat.sprite(ledge: r.scene.layout.ledgeY)
        r.scene.pointerClicked(x: Double(sx + s.w / 2), y: Double(sy + s.h / 2))
        r.run(0.5)
        #expect(r.scene.roof.cat.pose == .look)
        // It faces you: the front sprite is what is drawn, eyes and all.
        let (front, fx, fy) = r.scene.roof.cat.sprite(ledge: r.scene.layout.ledgeY)
        #expect(front.w == CityArt.catFront.w && front.h == CityArt.catFront.h)
        r.render()
        let eye = r.pixel(fx + 1, fy + 3)
        #expect(eye != r.scene.backdrop.color(fx + 1, fy + 3), "the cat should be drawn where it looks from")
        // A few seconds later it goes back to its own business.
        r.run(10)
        #expect(r.scene.roof.cat.pose != .look)
    }

    @Test func aMovingPointerIsAMothThatFliesOffWhenItLeaves() {
        let r = CityRig(seed: 2, at: (22, 0))
        let plain = CityRig(seed: 2, at: (22, 0))
        r.run(1); plain.run(1)
        let p = Vec2(200, 120)
        for _ in 0..<24 {
            r.scene.pointerMoved(x: p.x, y: p.y)
            r.step(); plain.step()
        }
        let m = r.scene.moth!
        #expect(m.distance(to: p) < 8)
        r.render(); plain.render()
        var differs = 0
        for dy in -4...4 { for dx in -4...4 where r.pixel(Int(m.x) + dx, Int(m.y) + dy) != plain.pixel(Int(m.x) + dx, Int(m.y) + dy) { differs += 1 } }
        #expect(differs >= 4, "the moth should be drawn by the pointer")
        r.scene.pointerLeft()
        r.run(3)
        #expect(r.scene.moth == nil)
    }

    @Test func theCatWatchesTheMothAndPigeonsStartFromIt() {
        let r = CityRig(seed: 12, at: (11, 0))
        r.clearSkies()
        // A pigeon perched on the billboard.
        let perch = Vec2(Double(r.scene.layout.billboard.x + 30), Double(r.scene.layout.billboard.y - 1))
        r.scene.roof.birds = [CityBird(state: .perched, p: perch, v: .zero, perch: perch, left: 500, seed: 1)]
        r.scene.roof.cat.pose = .sit
        r.scene.roof.cat.left = 100
        var watched = false
        for k in 0..<240 {
            let t = Double(k) / 240
            r.scene.pointerMoved(x: perch.x + 60 - 60 * t, y: perch.y - 10)
            r.step()
            if r.scene.roof.cat.pose == .watch { watched = true }
        }
        #expect(watched, "the cat should watch the bird or the moth")
        #expect(r.scene.roof.birds.allSatisfy { $0.state != .perched }, "the pigeon should start from the moth")
    }

    @Test func aClickOnTheBillboardTurnsToItsNextPanel() {
        let r = CityRig(seed: 13, at: (10, 0))
        r.run(1)
        let slot = r.scene.billboard.slot
        let b = r.scene.layout.billboard
        r.scene.pointerClicked(x: Double(b.x + b.w / 2), y: Double(b.y + b.h / 2))
        #expect(r.scene.billboard.slot == slot + 1)
    }

    // MARK: Any size, any hour, for hours

    @Test(arguments: [(480, 310), (490, 319), (576, 373), (600, 400)])
    func theCityFitsAndRunsAtEverySize(w: Int, h: Int) {
        for seed in SoakLength.some([UInt64(1), 2, 3, 77]) {
            let r = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (7, 30))
            let L = r.scene.layout
            #expect(L.billboard.x >= 0 && L.billboard.maxX <= w && L.billboard.y > 4, "seed \(seed): billboard \(L.billboard)")
            #expect(L.ledgeMin < L.ledgeMax - 10 && L.ledgeMin > 0 && L.ledgeMax < w, "seed \(seed): ledge")
            #expect(L.trackY > L.skyBottom - 40 && L.trackY < L.groundY - 60)
            #expect(L.buildings.first!.x <= 0 && L.buildings.last!.x + L.buildings.last!.w >= w)
            #expect(L.windows.count > 100)
            r.run(SoakLength.seconds(180))
            r.render()
            #expect(r.scene.street.vehicles.count <= 16 && r.scene.street.walkers.count <= 14)
        }
    }

    /// VX-1100: summer's shimmer over the asphalt shifts whole rows of the canvas through a raw pointer (no
    /// bounds check, debug or release). On the shortest pictures the web page shows (64 … 67 rows) its band,
    /// `groundY + 9 ..< roadTop + 9`, ran one or two rows past the bottom: it read and wrote memory after the
    /// canvas — in the WebAssembly module the next block's header, so a later `free` trapped, or a show
    /// hung, or an array read out of range. Drawn here into a canvas four rows taller than the picture, the
    /// rows past the picture carry a pattern a one-pixel shift would change, and must stay as they were.
    @Test func theSummerShimmerStaysInsideThePictureAtTheShortestHeights() {
        for (w, h) in [(240, 64), (240, 65), (240, 66), (240, 67), (240, 68), (96, 64), (432, 66), (864, 64), (240, 80)] {
            let r = CityTests.held(0.38, at: (13, 0), weather: .clear, seed: 5, size: PixelSize(width: w, height: h))
            let tall = ColorCanvas(size: PixelSize(width: w, height: h + 4))
            func sentinel(_ x: Int, _ y: Int) -> UInt32 { RGB(UInt8(truncatingIfNeeded: x * 7), UInt8(truncatingIfNeeded: y * 13), 77).packed }
            var shimmered = false, spilled = 0
            for _ in 0..<24 {
                r.step()
                for y in 0..<(h + 4) { for x in 0..<w { tall.pixels[y * w + x] = sentinel(x, y) } }
                r.scene.drawShimmer(tall)
                for y in 0..<(h + 4) { for x in 0..<w where tall.pixels[y * w + x] != sentinel(x, y) {
                    if y < h { shimmered = true } else { spilled += 1 }
                } }
            }
            #expect(shimmered, "\(w) × \(h): the shimmer runs (a hot, clear summer noon), so the pin bites")
            #expect(spilled == 0, "\(w) × \(h): \(spilled) pixels written past the picture's last row")
        }
    }

    /// VX-1100: the billboard's neighbour on the side away from the cat is kept below the billboard —
    /// `billboardH + rng.int(-14, 4)` rows — and on a ground under 42 rows (pictures of 69 rows and less, the
    /// web page's shortest shows) the billboard's own building is under 14 rows, so that neighbour came out
    /// with a negative height: its top below the street, and its wall's rows (`top ..< groundY`) a range
    /// turned inside out, which traps the first time the backdrop is painted. No building stands below the
    /// street, at any size from the smallest show up, for any seed.
    @Test func noBuildingStandsBelowTheStreetAtTheShortestHeights() {
        var shortest = Int.max
        for h in [64, 65, 66, 67, 68, 69, 70, 80] {
            for w in [64, 96, 240, 280, 320, 432, 864] {
                for seed in UInt64(1)...400 {
                    var rng = SplitMix64(seed: seed)
                    let L = CityLayout(size: PixelSize(width: w, height: h), rng: &rng)
                    for b in L.buildings { shortest = min(shortest, L.groundY - b.top) }
                    #expect(L.buildings.allSatisfy { $0.top <= L.groundY }, "\(w) × \(h) seed \(seed)")
                    if L.buildings.contains(where: { $0.top > L.groundY }) { return }
                }
            }
        }
        #expect(shortest == 0, "some neighbour is pressed flat at these sizes (\(shortest)), so the pin bites")
    }

    // MARK: The billboard: whole in the picture, and clear of a box it is given (VX-1100)

    /// The city's seed for a show of it made with `seed` (the Director's first draw: what the page and the
    /// comparison harness build).
    static func showSeed(_ seed: UInt64) -> UInt64 { var d = SplitMix64(seed: seed); return d.next() }

    static func layout(_ w: Int, _ h: Int, seed: UInt64, show: Bool, keepClear: SceneBox? = nil) -> CityLayout {
        var rng = SplitMix64(seed: show ? showSeed(seed) : seed)
        return CityLayout(size: PixelSize(width: w, height: h), rng: &rng, keepClear: keepClear)
    }

    /// The pair still a pair: the cat's building and the billboard's side by side. (The cat's own roof may
    /// run a few pixels past the edge of a 240-wide picture, as it always could — the city's seeds 2 and 15
    /// there, the billboard whole; that is not the billboard's rule's to change.)
    static func pairTogether(_ L: CityLayout) -> Bool {
        let c = L.buildings[L.catBuilding], b = L.buildings[L.billboardBuilding]
        return c.x + c.w == b.x || b.x + b.w == c.x
    }

    /// The architect's look at a 250-wide phone (VX-1100): the billboard ran off the right edge, a third of
    /// it lost. The pair starts a share of the way across (0.24 … 0.36 of the width) and is 150 … 182
    /// pixels wide whatever the width, so on a narrow picture, the cat first, the billboard runs off the
    /// right. From the narrowest show the page makes (240) up, for the seeds a show of the city is made
    /// with and for the city's own seeds, it stands whole — and the cat's roof still beside it.
    @Test func theBillboardStandsWholeInThePictureFromTheNarrowestShowUp() {
        var off: [String] = []
        for (w, h) in [(240, 480), (250, 445), (258, 560), (270, 600), (288, 187), (293, 633), (320, 568), (390, 844),
                       (240, 64), (480, 300), (576, 373), (864, 560)] {
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show)
                    if L.billboard.x < 0 || L.billboard.maxX > w { off.append("\(w) × \(h) \(show ? "show" : "city") seed \(seed): \(L.billboard.x) … \(L.billboard.maxX)") }
                    #expect(CityTests.pairTogether(L), "\(w) × \(h) seed \(seed): the pair")
                }
            }
        }
        #expect(off.isEmpty, "the billboard runs off the picture: \(off)")
    }

    /// The box the web page's title takes over a picture (src/scripts/playground/title-pixels.ts's
    /// `titleBounds`, near enough): `share` of the width and a fifth of the height (with its slack),
    /// centred across, its middle 0.42 of the way down.
    static func titleBox(_ w: Int, _ h: Int, share: Double) -> SceneBox {
        let bw = share * 1.07 * Double(w) + 4, bh = 0.2 * 1.07 * Double(h) + 4
        return SceneBox(x: (Double(w) - bw) / 2, y: 0.42 * Double(h) - bh / 2, width: bw, height: bh)
    }

    /// Her words (2026-11-28): "when title is on, the city should ensure that the billboard isn't
    /// underneath the title", and "agreed the billboard should move, not the title". With a box to keep
    /// clear the billboard's whole box lies outside it: a laptop's title (half the width) at 576 × 373 and
    /// 480 × 300, a phone's (84 % of it) at 293 × 633 and at the smaller phones, and a short, wide window
    /// where the least of it is left under the box; the cat's roof still beside it; seeds 1 … 20.
    @Test func theBillboardStaysOutFromUnderTheTitle() {
        var report: [String] = []
        for (w, h, share) in [(576, 373, 0.5), (480, 300, 0.5), (864, 560, 0.5), (293, 633, 0.84), (250, 445, 0.84),
                              (258, 560, 0.84), (270, 600, 0.84), (240, 480, 0.84)] {
            let box = CityTests.titleBox(w, h, share: share)
            let k = CityRect(x: Int(box.x.rounded(.down)), y: Int(box.y.rounded(.down)),
                             w: Int((box.x + box.width).rounded(.up)) - Int(box.x.rounded(.down)),
                             h: Int((box.y + box.height).rounded(.up)) - Int(box.y.rounded(.down)))
            var lowered = 0, moved = 0
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let plain = CityTests.layout(w, h, seed: seed, show: show)
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    #expect(!L.billboard.overlaps(k), "\(w) × \(h) seed \(seed): the billboard \(L.billboard) under the title \(k)")
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w, "\(w) × \(h) seed \(seed): whole in the picture")
                    #expect(CityTests.pairTogether(L), "\(w) × \(h) seed \(seed): the pair")
                    #expect(L.billboard.y >= plain.billboard.y, "never raised where lower or aside clears it")
                    if L.billboard.x != plain.billboard.x { moved += 1 } else if L.billboard.y != plain.billboard.y { lowered += 1 }
                    // the same seed, size and box: the same city
                    let again = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    #expect(again.billboard == L.billboard && again.buildings.map(\.x) == L.buildings.map(\.x))
                }
            }
            report.append("\(w)×\(h): \(moved) moved aside, \(lowered) lowered of 40")
        }
        print("city billboard and the title: \(report.joined(separator: "; "))")
        // Short, wide windows. At 576 × 120 (1728 × 360 at 2×) the pair goes to one side, clear. At 288 × 80
        // the billboard's building is under 20 rows, its board half above the picture, and the title spans
        // nearly the width: no place lower or aside clears it, and since ladder round 2 (R-RV-4) it goes above
        // the title with the frame's top cutting 21 of its rows (U4's and round 1's code left the least of it
        // under the title there).
        for (w, h, share) in [(576, 120, 0.5), (288, 80, 0.84)] {
            let box = CityTests.titleBox(w, h, share: share)
            var under: [Int] = []
            for seed in UInt64(1)...20 {
                let L = CityTests.layout(w, h, seed: seed, show: true, keepClear: box)
                #expect(L.billboard.x >= 0 && L.billboard.maxX <= w && CityTests.pairTogether(L), "\(w) × \(h) seed \(seed)")
                let plain = CityTests.layout(w, h, seed: seed, show: true)
                let k = CityRect(x: Int(box.x), y: Int(box.y), w: Int(box.width), h: Int(box.height))
                #expect(L.billboard.overlap(k) <= plain.billboard.overlap(k), "\(w) × \(h) seed \(seed): no more under it than before")
                under.append(L.billboard.overlap(k))
            }
            #expect(under.allSatisfy { $0 == 0 }, "\(w) × \(h): clear (576 × 120 to one side, 288 × 80 above): \(under)")
            print("city billboard under the title at \(w) × \(h), pixels of 3920, seeds 1 … 20: \(under)")
        }
    }

    /// The rule itself, against every placement it could choose (U4's 1 500 random frames): whole from side to
    /// side; the part of the billboard the picture shows (it stands above the street, so only the picture's top
    /// and sides cut it) never under the box with the rule's margin (ladder round 2, R-RV-4: while a box is given
    /// there is no least overlap); raised only above the box, and exactly when no placement lower (down to the
    /// cat's roof or the lowest it goes, whichever is lower) or aside clears it (R-U4-1, R-RV-1) — then where it
    /// stood, by the least height that puts its bottom margin on the box's top, with no cap on the rows the frame's
    /// top cuts, and where the box reaches the frame's top, just out of the picture (its bottom on row 0); the road
    /// named for where its top stands.
    @Test func thePairsPlacementIsClearOfTheBoxAndRaisedOnlyWhereNothingElseIs() {
        var rng = SplitMix64(seed: 1100)
        var raised = 0, cutPastTen = 0, wholly = 0
        for _ in 0..<1500 {
            let W = rng.int(102, 900), groundY = rng.int(40, 600)
            let catW = rng.int(80, 96), bw = rng.int(70, 86)
            let boardH = rng.int(10, max(11, groundY * 2 / 5)), catH = rng.int(0, boardH + 10)
            let drawn = CityPairPlacement(start: rng.int(0, max(1, W - catW - bw)), boardFirst: rng.chance(0.5), boardHeight: boardH)
            let box = SceneBox(x: rng.range(-50, Double(W)), y: rng.range(-50, Double(groundY)), width: rng.range(1, Double(W)),
                               height: rng.range(1, Double(groundY) * 0.6))
            let p = CityLayout.placePair(drawn, width: W, groundY: groundY, catWidth: catW, boardBuildingWidth: bw, catHeight: catH,
                                         keepClear: box)
            func rect(_ q: CityPairPlacement) -> CityRect { CityLayout.board(q, catWidth: catW, boardBuildingWidth: bw, groundY: groundY) }
            let m = CityLayout.clearMargin
            let K = CityRect(x: Int(box.x.rounded(.down)) - m, y: Int(box.y.rounded(.down)) - m,
                             w: Int((box.x + box.width).rounded(.up)) + m - (Int(box.x.rounded(.down)) - m),
                             h: Int((box.y + box.height).rounded(.up)) + m - (Int(box.y.rounded(.down)) - m))
            let r = rect(p)
            let here = "W \(W) G \(groundY) drawn \(drawn) box \(box)"
            #expect(r.x >= 0 && r.maxX <= W, "\(here): whole in the picture")
            #expect(CityTests.visible(r, W, groundY).overlap(K) == 0, "\(here): \(r) under the box")
            // every placement lower or aside it could choose, judged whole (as the roads before the raise judge them)
            let floor = min(drawn.boardHeight, CityLayout.lowestBoardBuilding)
            let framed = CityLayout.placePair(drawn, width: W, groundY: groundY, catWidth: catW, boardBuildingWidth: bw,
                                              catHeight: catH, keepClear: nil)
            var lowerOrAside = Int.max
            for x in 2...(W - 100) {
                for first in [true, false] {
                    let q = CityPairPlacement(start: x - (bw / 2 - 49) - (first ? 0 : catW), boardFirst: first, boardHeight: drawn.boardHeight)
                    lowerOrAside = min(lowerOrAside, rect(q).overlap(K))
                }
            }
            for h in max(0, min(catH, floor))...drawn.boardHeight {
                lowerOrAside = min(lowerOrAside, rect(CityPairPlacement(start: framed.start, boardFirst: drawn.boardFirst, boardHeight: h)).overlap(K))
            }
            let road = CityLayout.placing(drawn, width: W, groundY: groundY, catWidth: catW, boardBuildingWidth: bw, catHeight: catH,
                                          keepClear: box).road
            if p.boardHeight > drawn.boardHeight {
                raised += 1
                let top = max(K.y, 0) // the box's top, or the frame's where the box reaches past it
                if r.y < -10 { cutPastTen += 1 }
                if r.maxY <= 0 { wholly += 1 }
                let named: CityPairRoad = r.y >= CityLayout.roomOverBoard ? .above : r.y >= 0 ? .aboveWithoutRoom : .aboveCut
                #expect(lowerOrAside > 0 && p.boardHeight == groundY - 7 - top && r.maxY == top
                        && p.start == framed.start && p.boardFirst == framed.boardFirst && road == named,
                        "\(here): raised to \(p.boardHeight), \(road)")
            } else if lowerOrAside > 0 {
                Issue.record("\(here): nothing lower or aside clears it, yet not above it")
            } else {
                #expect(!road.isAbove, "\(here): \(road) but not raised")
            }
        }
        #expect(raised > 50 && cutPastTen > 0 && wholly > 0, "raised \(raised), cut past ten \(cutPastTen), wholly above \(wholly) of 1 500")
        print("the rule's random frames: raised \(raised) of 1 500, the frame's top cutting more than ten rows in \(cutPastTen), wholly above it in \(wholly)")
    }

    /// With no box the city is exactly the one it always was: the layouts of the shows the page and the
    /// harness make at 576 × 373 and 293 × 633 (the billboard whole in every one) are main's, digest for
    /// digest (taken from main's code, VX-1100); and a box clear of the billboard changes nothing.
    @Test func withNoBoxTheCityIsTheOneItAlwaysWas() {
        let digest = CityTests.layoutDigest
        let main: [(Int, Int, [UInt64])] = [
            (576, 373, [11412236781165002463, 17922228168799243172, 3547192216920285060, 698776413973811799,
                        13667621952213190501, 1271116832658919, 14870194894097932334, 16359463667546407912,
                        10991811733062920160, 1369723793210136440, 1126404362304136279, 9131651839124317760,
                        17869419154065313479, 12647053988966818162, 944850542755596587, 11461663344008136353,
                        14110874960510507235, 17868517302468404750, 17102234135427216309, 6172784219061464586]),
            (293, 633, [11889029997067973817, 17324867612518995042, 9892287873693752446, 6371684945649697286,
                        11433837485535480162, 9731840664148670801, 8398226013938744140, 11478574085189880125,
                        9947919088184565997, 4210780273727442094, 15283675294470818976, 12163275118798584456,
                        14608315645090593166, 6362802267218411384, 5680793745853986570, 17933577939424948153,
                        3586096914391833814, 2223350201204874403, 7038316601368460733, 5440566377937203911]),
        ]
        for (w, h, digests) in main {
            for (i, want) in digests.enumerated() {
                let seed = UInt64(i + 1)
                let L = CityTests.layout(w, h, seed: seed, show: true)
                #expect(digest(L) == want, "\(w) × \(h) show seed \(seed)")
                // a box that does not touch the billboard (the picture's top-left corner) changes nothing
                let away = CityTests.layout(w, h, seed: seed, show: true, keepClear: SceneBox(x: 0, y: 0, width: 4, height: 4))
                #expect(digest(away) == want, "\(w) × \(h) show seed \(seed), a box away from it")
            }
        }
    }

    /// Moving the pair (clear of a box, or in from the edge of a narrow picture) moves the pair: the row is
    /// filled anew round it, and everything else is the seed's city as it was — its year, its weather, its
    /// far skyline, the street's first traffic.
    @Test func aMovedPairLeavesTheRestOfTheSeedsCityAsItWas() {
        var moved = 0
        for (w, h, box) in [(576, 373, CityTests.titleBox(576, 373, share: 0.5) as SceneBox?), (293, 633, CityTests.titleBox(293, 633, share: 0.84)),
                            (250, 445, nil), (240, 480, nil),
                            (394, 258, CityTests.pageBoxes.first { $0.window == "1181 × 774 @2" }!.box), // R-U4-1: above
                            (342, 167, CityTests.pageBoxes.first { $0.window == "1024 × 500 @2" }!.box), // R-RV-1: no room over it
                            (282, 130, CityTests.pageBoxes.first { $0.window == "844 × 390 @3" }!.box)] { // R-RV-1: cut
            for seed in UInt64(1)...20 {
                let a = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: nil)
                let b = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: nil, keepClear: box)
                var r = SplitMix64(seed: seed)
                let drawn = CityLayout(size: PixelSize(width: w, height: h), rng: &r, placing: false)
                guard b.scene.layout.pairMoved else { continue }
                moved += 1
                #expect(b.scene.year.phase == a.scene.year.phase && b.scene.weather.kind == a.scene.weather.kind,
                        "\(w) × \(h) seed \(seed): the same year and weather")
                #expect(b.scene.layout.farA == drawn.farA && b.scene.layout.farB == drawn.farB && b.scene.layout.spire == drawn.spire,
                        "\(w) × \(h) seed \(seed): the same far skyline")
                if box != nil {
                    #expect(b.scene.street.vehicles.map(\.x) == a.scene.street.vehicles.map(\.x), "\(w) × \(h) seed \(seed): the same traffic")
                }
            }
        }
        #expect(moved >= 30, "pairs moved: \(moved)")
    }

    /// Ladder round 1, F5: the layout hands back the stream the city as its seed drew it leaves — the one a
    /// whole second layout with the pair as drawn leaves, which `CityScene.init` built until then to find it —
    /// at every size and box the pins use, wherever the pair moved (in from the edge of a narrow picture, or
    /// clear of a box on any road); where it did not, its own.
    @Test func theLayoutHandsBackTheStreamTheCityAsDrawnLeaves() {
        var sets: [(Int, Int, SceneBox?)] = [(250, 445, nil), (240, 480, nil), (195, 422, nil), (270, 600, nil)]
        for (w, h, share) in [(576, 373, 0.5), (480, 300, 0.5), (293, 633, 0.84), (250, 445, 0.84), (240, 480, 0.84),
                              (576, 120, 0.5), (288, 80, 0.84)] { sets.append((w, h, CityTests.titleBox(w, h, share: share))) }
        for (_, w, h, box) in CityTests.pageBoxes { sets.append((w, h, box)) }
        var moved = 0, checked = 0
        for (w, h, box) in sets {
            for seed in UInt64(1)...20 {
                for s in [seed, CityTests.showSeed(seed)] {
                    let size = PixelSize(width: w, height: h)
                    var handed = SplitMix64(seed: s)
                    let L = CityLayout(size: size, rng: &handed, keepClear: box)
                    var drawn = SplitMix64(seed: s)
                    _ = L.pairMoved ? CityLayout(size: size, rng: &drawn, placing: false) : CityLayout(size: size, rng: &drawn, keepClear: box)
                    #expect(handed.next() == drawn.next(), "\(w) × \(h) seed \(s) \(L.pairRoad)")
                    if L.pairMoved { moved += 1 }
                    checked += 1
                }
            }
        }
        #expect(moved > 500, "pairs moved: \(moved) of \(checked)")
    }

    /// A season change rebuilds the city from its seed (the web glue's fresh seek): with the same box, the
    /// billboard stands where it stood.
    @Test func aSeasonChangeLeavesTheBillboardWhereItWas() {
        for (w, h, share) in [(576, 373, 0.5), (293, 633, 0.84)] {
            let box = CityTests.titleBox(w, h, share: share)
            for seed in UInt64(1)...6 {
                let spring = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.09, keepClear: box)
                let winter = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.82, keepClear: box)
                #expect(spring.scene.layout.billboard == winter.scene.layout.billboard, "\(w) × \(h) seed \(seed)")
                #expect(spring.scene.layout.buildings.map(\.x) == winter.scene.layout.buildings.map(\.x))
            }
        }
    }

    // MARK: Where nothing else clears, the billboard goes above the title (R-U4-1, VX-1100)

    /// The boxes the page keeps clear, from the site's own functions (`fitScene`, `titleBounds`,
    /// `cssBoxToScene`; pixelPoints 3, minSide 64): a window (CSS px and its pixel ratio), the show's size,
    /// and the title's largest box over it in scene pixels.
    static let pageBoxes: [(window: String, w: Int, h: Int, box: SceneBox)] = [
        ("1024 × 768 @1", 342, 256, SceneBox(x: 77, y: 77.52, width: 187.33333333333331, height: 60)),
        ("1024 × 768 @2", 342, 256, SceneBox(x: 77.16666666666666, y: 77.68666666666667, width: 187, height: 59.666666666666664)),
        ("1181 × 774 @1", 394, 258, SceneBox(x: 89.16666666666666, y: 78.35999999999999, width: 215.33333333333331, height: 60)),
        ("1181 × 774 @2", 394, 258, SceneBox(x: 89.33333333333333, y: 78.52666666666666, width: 215, height: 59.666666666666664)),
        ("1280 × 699 @2", 427, 233, SceneBox(x: 96.83333333333333, y: 70.69333333333333, width: 233, height: 54.33333333333333)),
        ("1280 × 700 @1", 427, 234, SceneBox(x: 96.66666666666666, y: 70.66666666666666, width: 233.33333333333331, height: 54.666666666666664)),
        ("1280 × 700 @2", 427, 234, SceneBox(x: 96.83333333333333, y: 70.83333333333333, width: 233, height: 54.33333333333333)),
        ("1280 × 800 @1", 427, 267, SceneBox(x: 96.66666666666666, y: 81, width: 233.33333333333331, height: 62)),
        ("1280 × 800 @2", 427, 267, SceneBox(x: 96.83333333333333, y: 81.16666666666666, width: 233, height: 61.666666666666664)),
        ("1440 × 900 @1", 480, 300, SceneBox(x: 109, y: 91.33333333333333, width: 262, height: 69.33333333333333)),
        ("1440 × 900 @2", 480, 300, SceneBox(x: 109.16666666666666, y: 91.5, width: 261.66666666666663, height: 69)),
        ("1728 × 1117 @1", 576, 373, SceneBox(x: 131.33333333333331, y: 114.04666666666665, width: 313.3333333333333, height: 84.66666666666666)),
        ("1728 × 1117 @2", 576, 373, SceneBox(x: 131.5, y: 114.21333333333332, width: 313, height: 84.33333333333333)),
        ("390 × 844 @3", 293, 633, SceneBox(x: 12.125, y: 195.48499999999999, width: 268.25, height: 140.75)),
        ("375 × 667 @2", 250, 445, SceneBox(x: 10, y: 136.76, width: 230, height: 100)),
        // Ladder round 1's two (VX-1100, R-RV-1): a phone held sideways, and a short laptop window. No whole
        // board clears the title in either; above it, the frame's top cuts the first by 6 rows, and the second
        // stands with 5 rows over it.
        ("844 × 390 @3", 282, 130, SceneBox(x: 47.888888888888886, y: 38.48888888888888, width: 185.55555555555554, height: 32.22222222222222)),
        ("1024 × 500 @2", 342, 167, SceneBox(x: 77.16666666666666, y: 49.83333333333333, width: 187, height: 40.33333333333333)),
    ]

    /// The page's box rule, ported from the site (`src/scripts/playground/fit.ts` `fitScene`,
    /// `title-pixels.ts` `titleWidthShare`, `titleAsk`, `titleBounds` and `cssBoxToScene`), operation for
    /// operation in the same order so the doubles are the same: a window of `vw` × `vh` CSS px at pixel ratio
    /// `dpr`, its show's size (pixelPoints 3, the engine's 64), and the title's box over it in scene pixels.
    /// The show is fitted to the stage's full height `vh` (`.pg-stage`, 100lvh); the title's box is placed on
    /// `titleHeight`, `vh` when not given — which is the page's own rule since ladder round 3 (R-RV-6: the title
    /// laid out on the stage's own box, `title-pixels.ts` `stageKeepClear`). A `titleHeight` less than `vh` is
    /// the window's present height while a phone's browser bar shows, where the page placed the title before
    /// R-RV-6 (ladder round 2, G1): kept as boxes the city must clear too. Held to `pageBoxes` and `pageBarBoxes`,
    /// which the site's own functions printed.
    static func pageWindow(_ vw: Double, _ vh: Double, dpr: Double, titleHeight: Double? = nil) -> (w: Int, h: Int, box: SceneBox) {
        let f = CityTests.pageFit(vw, vh, dpr: dpr)
        return (f.w, f.h, CityTests.sceneBox(CityTests.pageTitle(vw, titleHeight ?? vh, dpr: dpr, k: f.k), k: f.k, dpr: dpr))
    }

    /// The box `/playground` handed a show in ladder round 2 (R-RV-5: the site's `titleSpanBounds`, then
    /// `cssBoxToScene`; the site retired both in round 3 for R-RV-6, the title laid out on the stage's own box),
    /// ported the same way: the title's box on the window's present height (`windowHeight`) and on the stage's
    /// full height (`vh`), and the span between; with one height, the title's own box. Kept: it is taller than
    /// the box the page hands now, so the city clearing it is a harder check than the page needs.
    static func pageSpanWindow(_ vw: Double, _ vh: Double, dpr: Double, windowHeight: Double) -> (w: Int, h: Int, box: SceneBox) {
        let f = CityTests.pageFit(vw, vh, dpr: dpr)
        let here = CityTests.pageTitle(vw, windowHeight, dpr: dpr, k: f.k)
        guard vh != windowHeight else { return (f.w, f.h, CityTests.sceneBox(here, k: f.k, dpr: dpr)) }
        let full = CityTests.pageTitle(vw, vh, dpr: dpr, k: f.k)
        let left = min(here.left, full.left), top = min(here.top, full.top)
        let right = max(here.left + here.width, full.left + full.width), bottom = max(here.top + here.height, full.top + full.height)
        return (f.w, f.h, CityTests.sceneBox((left, top, right - left, bottom - top), k: f.k, dpr: dpr))
    }

    /// `fitScene({ boxWidth: vw, boxHeight: vh, devicePixelRatio: dpr, pixelPoints: 3, minSide: 64 })`.
    static func pageFit(_ vw: Double, _ vh: Double, dpr: Double) -> (w: Int, h: Int, k: Double) {
        func jsRound(_ v: Double) -> Double { let f = v.rounded(.down); return v - f >= 0.5 ? f + 1 : f } // Math.round
        let minSide = 64.0, minW = 240.0, maxW = 864.0, maxH = 864.0
        let bw = max(1, (vw * dpr - 1e-6).rounded(.up)), bh = max(1, (vh * dpr - 1e-6).rounded(.up))
        let floorK = max(1, (min(bw, bh) / minSide).rounded(.down))
        let ideal = max(1, jsRound(3 * dpr))
        var lo = max(1, (bw / maxW).rounded(.up))
        let hi = max(lo, (bw / minW).rounded(.down))
        lo = min(hi, max(lo, (bh / maxH).rounded(.up)))
        let k = min(hi, max(lo, ideal), floorK)
        return (Int(max(minSide, (bw / k).rounded(.up))), Int(max(minSide, (bh / k).rounded(.up))), k)
    }

    /// `titleBounds({ k, devicePixelRatio: dpr, viewportWidth: vw, viewportHeight: vh })`, CSS px.
    static func pageTitle(_ vw: Double, _ vh: Double, dpr: Double, k: Double) -> (left: Double, top: Double, width: Double, height: Double) {
        func jsRound(_ v: Double) -> Double { let f = v.rounded(.down); return v - f >= 0.5 ? f + 1 : f } // Math.round
        let tp = max(1, jsRound((k * 2) / 3))
        let share = vw <= 480 ? 0.84 : vw >= 1000 ? 0.5 : 0.84 - ((vw - 480) / 520) * 0.34
        let wantWidth = max(40, jsRound((share * vw * dpr) / tp))
        let maxHeight = max(16, jsRound((0.2 * vh * dpr) / tp))
        let w = (wantWidth * 1.07).rounded(.up) + 2 * 2 + 2, h = (maxHeight * 1.07).rounded(.up) + 2 * 2 + 2
        let cssWidth = (w * tp) / dpr, cssHeight = (h * tp) / dpr
        let left = (vw - cssWidth) / 2 - 1 / dpr
        let top = vh * 0.42 - cssHeight / 2 - 1 / dpr
        return (left, top, cssWidth + 2 / dpr, cssHeight + 2 / dpr)
    }

    /// `cssBoxToScene(css, k, dpr)`.
    static func sceneBox(_ b: (left: Double, top: Double, width: Double, height: Double), k: Double, dpr: Double) -> SceneBox {
        let s = dpr / k
        return SceneBox(x: b.left * s, y: b.top * s, width: b.width * s, height: b.height * s)
    }

    /// Boxes the site's own functions printed (ladder round 2): a window (CSS px and its pixel ratio), the window's
    /// present height, the show's size, the title's box on that height alone (`titleBounds`, what the page handed
    /// before R-RV-5), and the span it handed under R-RV-5 (`titleSpanBounds` with the stage's full height; retired
    /// in round 3 for R-RV-6, whose box is the title's on the stage's full height: `pageWindow` with no `titleHeight`).
    static let pageBarBoxes: [(window: String, windowHeight: Double, w: Int, h: Int, title: SceneBox, span: SceneBox)] = [
        ("844 × 390 @3", 334, 282, 130, SceneBox(x: 47.888888888888886, y: 32.64888888888889, width: 185.55555555555554, height: 28.22222222222222), SceneBox(x: 47.888888888888886, y: 32.64888888888889, width: 185.55555555555554, height: 38.06222222222222)),
        ("800 × 360 @3", 316, 267, 120, SceneBox(x: 41.22222222222222, y: 30.462222222222223, width: 184.2222222222222, height: 27.555555555555557), SceneBox(x: 41.22222222222222, y: 30.462222222222223, width: 184.2222222222222, height: 35.04888888888888)),
        ("915 × 388 @2.625", 332, 301, 128, SceneBox(x: 58.74218750000001, y: 31.878750000000004, width: 182.75, height: 27.75), SceneBox(x: 58.74218750000001, y: 31.878750000000004, width: 182.75, height: 37.3425)),
        ("800 × 336 @3", 316, 267, 112, SceneBox(x: 41.22222222222222, y: 30.462222222222223, width: 184.2222222222222, height: 27.555555555555557), SceneBox(x: 41.22222222222222, y: 30.462222222222223, width: 184.2222222222222, height: 31.022222222222226)),
        ("390 × 844 @3", 788, 293, 633, SceneBox(x: 12.125, y: 181.96999999999997, width: 268.25, height: 132.5), SceneBox(x: 12.125, y: 181.96999999999997, width: 268.25, height: 154.265)),
        ("1280 × 300 @2", 300, 427, 100, SceneBox(x: 96.83333333333333, y: 28.833333333333332, width: 233, height: 26.333333333333332), SceneBox(x: 96.83333333333333, y: 28.833333333333332, width: 233, height: 26.333333333333332)),
        ("720 × 192 @1", 192, 240, 64, SceneBox(x: 29.666666666666664, y: 17.546666666666667, width: 180.66666666666666, height: 18.666666666666664), SceneBox(x: 29.666666666666664, y: 17.546666666666667, width: 180.66666666666666, height: 18.666666666666664)),
    ]

    /// The port gives the site's own boxes, to the last bit, at every window `pageBoxes` and `pageBarBoxes` hold.
    @Test func thePortOfThePagesBoxRuleGivesTheSitesOwnBoxes() {
        func parse(_ window: String) -> (Double, Double, Double) {
            let parts = window.split(separator: " ")
            return (Double(parts[0])!, Double(parts[2])!, Double(parts[3].dropFirst())!)
        }
        for (window, w, h, box) in CityTests.pageBoxes {
            let (vw, vh, dpr) = parse(window)
            let p = CityTests.pageWindow(vw, vh, dpr: dpr)
            #expect(p.w == w && p.h == h && p.box == box, "\(window): \(p) against \((w, h, box))")
        }
        for (window, windowHeight, w, h, title, span) in CityTests.pageBarBoxes {
            let (vw, vh, dpr) = parse(window)
            let p = CityTests.pageWindow(vw, vh, dpr: dpr, titleHeight: windowHeight)
            #expect(p.w == w && p.h == h && p.box == title, "\(window) the title on \(windowHeight): \(p) against \(title)")
            let q = CityTests.pageSpanWindow(vw, vh, dpr: dpr, windowHeight: windowHeight)
            #expect(q.w == w && q.h == h && q.box == span, "\(window) the span with \(windowHeight): \(q) against \(span)")
        }
    }

    /// The phones held sideways ladder round 2's review named (VX-1100, G1): the five of round 1's grid, 852 × 393
    /// @3, and three Android phones held sideways (915 × 388 @2.625, 851 × 369 @2.75, 800 × 336 @3).
    static let sidewaysPhones: [(String, Double, Double, Double)] = [
        ("844 × 390 @3", 844, 390, 3), ("667 × 375 @2", 667, 375, 2), ("932 × 430 @3", 932, 430, 3),
        ("800 × 360 @3", 800, 360, 3), ("740 × 360 @3", 740, 360, 3), ("852 × 393 @3", 852, 393, 3),
        ("915 × 388 @2.625", 915, 388, 2.625), ("851 × 369 @2.75", 851, 369, 2.75), ("800 × 336 @3", 800, 336, 3),
    ]

    /// Every phone of `sidewaysPhones` with its browser's bar 0, 20, 44 or 56 CSS px tall (56: Chrome on Android's
    /// toolbar; Safari's held sideways is not documented): the show on the stage's full height, and the box the
    /// page handed before R-RV-5 (the title's box on the window's present height, the full height less the bar)
    /// and, with a bar, the span it handed under R-RV-5 (`pageSpanWindow`). Since R-RV-6 (ladder round 3) the page
    /// hands the bar-0 box whatever the bar does; the others are kept as boxes the city must clear too.
    static func barSets() -> [(name: String, w: Int, h: Int, box: SceneBox)] {
        var sets: [(String, Int, Int, SceneBox)] = []
        for (window, vw, vh, dpr) in CityTests.sidewaysPhones {
            for bar in [0.0, 20, 44, 56] {
                let title = CityTests.pageWindow(vw, vh, dpr: dpr, titleHeight: vh - bar)
                sets.append(("\(window) bar \(Int(bar)) title", title.w, title.h, title.box))
                if bar > 0 {
                    let span = CityTests.pageSpanWindow(vw, vh, dpr: dpr, windowHeight: vh - bar)
                    sets.append(("\(window) bar \(Int(bar)) span", span.w, span.h, span.box))
                }
            }
        }
        return sets
    }

    /// Ladder round 2, G1 (VX-1100, R-RV-4): the show is fitted to the stage's full height (100lvh) while the title
    /// was placed on the window's present height, which a phone's browser bar makes shorter, and the show is not
    /// remade when the bar comes or goes — so on round 1's code a phone held sideways with its bar showing still
    /// put the board under the title. (Since round 3's R-RV-6 the site lays the title out on the stage's own box,
    /// so a bar no longer moves it; these boxes are kept: the city's rule clears any box, these included.)
    /// At every phone and bar of `barSets` (the title's box alone, and the span),
    /// seeds 1 … 20, a show's seeds and the city's own: the part of the billboard the picture shows and the box
    /// with the rule's margin never meet; whole from side to side; the pair together; and no layout takes the
    /// least overlap (since R-RV-4 there is no such road while a box is given; the pin names it by its printed
    /// name, so the same pin runs on the code before).
    @Test func theBillboardIsNotUnderTheTitleWithABrowsersBarShowing() {
        var under: [String] = [], least = 0, layouts = 0, roads: [String: Int] = [:], pastTen = 0, noneShowing = 0
        for (name, w, h, box) in CityTests.barSets() {
            let K = CityTests.marginBox(box)
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    layouts += 1
                    roads["\(L.pairRoad)", default: 0] += 1
                    if "\(L.pairRoad)" == "leastUnder" { least += 1 }
                    let seen = CityTests.visible(L.billboard, w, h)
                    if seen.overlaps(K) { under.append("\(name) (\(w) × \(h)) \(show ? "show" : "city") seed \(seed): \(seen.overlap(K)) px, \(L.pairRoad)") }
                    if L.billboard.y < -10 { pastTen += 1 }
                    if seen.w == 0 || seen.h == 0 { noneShowing += 1 }
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w, "\(name) seed \(seed): whole from side to side \(L.billboard)")
                    #expect(CityTests.pairTogether(L), "\(name) seed \(seed): the pair")
                }
            }
        }
        #expect(under.isEmpty, "under the title: \(under.count) of \(layouts): \(under.prefix(10))")
        #expect(least == 0, "\(least) of \(layouts) layouts take the least overlap")
        print("the phones with a bar: \(layouts) layouts; roads \(roads.sorted { $0.key < $1.key }); the frame's top cutting more than ten rows in \(pastTen); no row showing in \(noneShowing)")
    }

    /// A box rounded outward to whole pixels (what the billboard must not touch).
    static func pixels(_ b: SceneBox) -> CityRect {
        let x0 = Int(b.x.rounded(.down)), y0 = Int(b.y.rounded(.down))
        return CityRect(x: x0, y: y0, w: Int((b.x + b.width).rounded(.up)) - x0, h: Int((b.y + b.height).rounded(.up)) - y0)
    }

    /// The same with the rule's own margin round it (`CityLayout.placing`'s K): what the billboard keeps out of.
    static func marginBox(_ b: SceneBox) -> CityRect {
        let m = CityLayout.clearMargin, p = CityTests.pixels(b)
        return CityRect(x: p.x - m, y: p.y - m, w: p.w + 2 * m, h: p.h + 2 * m)
    }

    /// The part of `r` a picture `w` × `h` shows.
    static func visible(_ r: CityRect, _ w: Int, _ h: Int) -> CityRect {
        let x0 = max(0, r.x), y0 = max(0, r.y)
        return CityRect(x: x0, y: y0, w: max(0, min(w, r.maxX) - x0), h: max(0, min(h, r.maxY) - y0))
    }

    /// The reviewer's grid (ladder round 1, VX-1100): with the box the page gives (`pageWindow`, the site's own
    /// rule), windows of 600 to 2560 CSS px wide and 300 to 1500 tall at 1× and 2×, and the five phones held
    /// sideways; a show's seeds and the city's own. The part of the billboard the picture shows lies outside the
    /// title's box with the rule's margin round it, whole from side to side, the pair together — at every window
    /// of it, since ladder round 2 (R-RV-4) the shortest too: the shows of 100 rows, 760 … 1320 wide, where round
    /// 1's code still fell to the least overlap (640 layouts of the full grid). On the code before R-RV-1 the phones
    /// held sideways and every window under about 510 CSS px tall left part of it under the box. No layout takes
    /// the least overlap (named by its printed name, so the pin runs on the code before).
    ///
    /// What it covers, and what it costs (ladder round 2, G6): the full grid, every 80 px across and 60 down
    /// (1 055 windows, 42 200 layouts, 41.6 s of the suite's 43.6), is thinned to what it needs — the five phones,
    /// seeds 1 … 20; the shortest rows, 300 and 360 CSS px tall (shows of 100 and 120 rows), every 160 px from 600 to
    /// 2560 wide, seeds 1 … 20; and both sides of every edge where the full grid's roads change, mapped on it at its
    /// full step after R-RV-4 (a throwaway probe, never committed): the roads change across at 680 | 760 and 1320 |
    /// 1400 at every height, so the widths 600, 680, 760, 1320, 1400 and 2560; and down at the heights on either side
    /// of each change, at 1× 420 … 660, 960 … 1140 and 1380 … 1500, at 2× 420 … 540, 780, 840, 960, 1020 and 1380 …
    /// 1500 — seeds 1 … 10 there: 189 windows, 4 920 layouts, 5.2 s alone (release). The shortest row holds 8 of the 16
    /// windows where round 1's code fell (760, 920, 1080 and 1240 wide, at 1× and 2×).
    @Test func theBillboardIsNotUnderTheTitleAtAnyWindowOfTheGrid() {
        var windows: [(String, Double, Double, Double, UInt64)] = [("844 × 390 @3", 844, 390, 3, 20), ("667 × 375 @2", 667, 375, 2, 20),
                                                                   ("932 × 430 @3", 932, 430, 3, 20), ("800 × 360 @3", 800, 360, 3, 20),
                                                                   ("740 × 360 @3", 740, 360, 3, 20)]
        let edges: [Double: [Double]] = [1: [420, 480, 540, 600, 660, 960, 1020, 1080, 1140, 1380, 1440, 1500],
                                         2: [420, 480, 540, 780, 840, 960, 1020, 1380, 1440, 1500]]
        for dpr in [1.0, 2.0] {
            for vh in [300.0, 360] {
                for vw in stride(from: 600.0, through: 2560, by: 160) { windows.append(("\(Int(vw)) × \(Int(vh)) @\(Int(dpr))", vw, vh, dpr, 20)) }
            }
            for vh in edges[dpr]! {
                for vw in [600.0, 680, 760, 1320, 1400, 2560] { windows.append(("\(Int(vw)) × \(Int(vh)) @\(Int(dpr))", vw, vh, dpr, 10)) }
            }
        }
        var under: [String] = [], least = 0, roads: [String: Int] = [:], layouts = 0
        for (window, vw, vh, dpr, seeds) in windows {
            let (w, h, box) = CityTests.pageWindow(vw, vh, dpr: dpr)
            let K = CityTests.marginBox(box)
            for seed in UInt64(1)...seeds {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    layouts += 1
                    roads["\(L.pairRoad)", default: 0] += 1
                    if "\(L.pairRoad)" == "leastUnder" { least += 1 }
                    let seen = CityTests.visible(L.billboard, w, h)
                    if seen.overlaps(K) { under.append("\(window) (\(w) × \(h)) \(show ? "show" : "city") seed \(seed): \(seen.overlap(K)) px, \(L.pairRoad)") }
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w, "\(window) seed \(seed): whole from side to side \(L.billboard)")
                    #expect(CityTests.pairTogether(L), "\(window) seed \(seed): the pair")
                }
            }
        }
        #expect(under.isEmpty, "under the title: \(under.count) of \(layouts): \(under.prefix(10))")
        #expect(least == 0, "\(least) of \(layouts) layouts take the least overlap")
        // thinned, it still takes every road there is (ladder round 3, H5: this was a print, now it is expected)
        let missing = CityTests.everyPairRoad.subtracting(roads.keys)
        #expect(missing.isEmpty, "roads the thinned grid no longer takes: \(missing.sorted()); taken \(roads.sorted { $0.key < $1.key })")
        print("the grid: \(windows.count) windows, \(layouts) layouts; roads \(roads.sorted { $0.key < $1.key })")
    }

    /// Every road the billboard's pair can take, by its printed name. The switch has no default, so a road added
    /// to `CityPairRoad` stops this file compiling until the switch's case list names it; the list `all` above it is
    /// kept in step by hand (the compiler does not check it).
    static let everyPairRoad: Set<String> = {
        let all: [CityPairRoad] = [.asDrawn, .lower, .aside, .lowerStill, .above, .aboveWithoutRoom, .aboveCut]
        for road in all {
            switch road {
            case .asDrawn, .lower, .aside, .lowerStill, .above, .aboveWithoutRoom, .aboveCut: break
            }
        }
        return Set(all.map { "\($0)" })
    }()

    /// A laptop window under about 1 380 CSS px wide (a show under 460 scene pixels) leaves too little
    /// beside the title for the billboard and too few rows under it: no lower or side placement clears it.
    /// There its building is taller and the billboard stands above the title: its box clear of the title's,
    /// whole in the picture, the cat's roof beside it as drawn; a season change leaves it where it is.
    /// The four laptop windows at 2× (1280 × 699 is 427 × 233, 1280 × 700 is 427 × 234), seeds 1 … 20.
    @Test func whereNothingElseClearsTheBillboardGoesAboveTheTitle() {
        var under: [String] = []
        for (window, w, h, box) in CityTests.pageBoxes where ["1181 × 774 @2", "1280 × 699 @2", "1280 × 700 @2", "1024 × 768 @2"].contains(window) {
            let k = CityTests.pixels(box)
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    if L.billboard.overlaps(k) { under.append("\(window) \(show ? "show" : "city") seed \(seed): \(L.billboard.overlap(k)) px") }
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w && L.billboard.y >= 0 && L.billboard.maxY <= h,
                            "\(window) seed \(seed): whole in the picture \(L.billboard)")
                    #expect(L.pairRoad == .above, "\(window) seed \(seed): the road \(L.pairRoad)")
                    #expect(L.billboard.y >= CityLayout.roomOverBoard && L.billboard.maxY + CityLayout.clearMargin <= k.y,
                            "\(window) seed \(seed): above the title with room over it \(L.billboard) \(k)")
                    let bb = L.buildings[L.billboardBuilding]
                    #expect(L.billboard == CityLayout.board(onBuildingAt: bb.x, width: bb.w, top: bb.top), "on its own roof")
                    #expect(CityTests.pairTogether(L), "\(window) seed \(seed): the pair")
                    let plain = CityTests.layout(w, h, seed: seed, show: show)
                    #expect(L.buildings[L.catBuilding].top == plain.buildings[plain.catBuilding].top, "\(window) seed \(seed): the cat's roof as drawn")
                }
            }
            for seed in UInt64(1)...4 {
                let spring = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.09, keepClear: box)
                let winter = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.82, keepClear: box)
                #expect(spring.scene.layout.billboard == winter.scene.layout.billboard, "\(window) seed \(seed): a season change")
                #expect(!spring.scene.layout.billboard.overlaps(k), "\(window) seed \(seed): the scene's own billboard")
            }
        }
        #expect(under.isEmpty, "under the title: \(under.count) of 160: \(under.prefix(8))")
    }

    /// R-RV-1 (ladder round 1, VX-1100) and R-RV-4 (round 2): where no whole board with room over it clears the
    /// title — a phone held sideways, a short laptop window — the board still goes above it, on the same raised
    /// building: first giving up the rows of room over it, then with the frame's top cutting it by as few rows
    /// as it must (its bottom margin exactly on the title's box) — since round 2 however many that is, with no
    /// cap. Whole from side to side; on its own roof; the pair together; the cat's roof as drawn; the part the
    /// picture shows clear of the title; a season change leaves it where it is. The windows and the rows over or
    /// above the frame: 1024 × 500 at 2× (342 × 167: 5 rows over it), 932 × 430 at 3× (311 × 144: cut by 2),
    /// 844 × 390 at 3× (282 × 130: cut by 6), 800 × 360 and 740 × 360 at 3× (267 × 120, 247 × 120: cut by 9); and
    /// past round 1's ten: 844 × 390 at 3× with the window 334 tall (a 56 CSS px bar: cut by 12, the span the
    /// page handed under R-RV-5, ladder round 2; since round 3's R-RV-6 the page hands the title's box on the stage's
    /// own box, which a bar does not change, so this is a taller box than the page now hands: a harder case kept),
    /// 1280 × 300 at 2× (427 × 100, a show of round 1's least overlap: cut by 16),
    /// 720 × 192 at 1× (240 × 64, the shortest show: cut by 27, 13 of its 40 rows showing).
    @Test func whereNoWholeBoardClearsTheTitleTheFramesTopCutsIt() {
        let windows: [(String, (w: Int, h: Int, box: SceneBox), CityPairRoad, Int)] = [
            ("1024 × 500 @2", CityTests.pageWindow(1024, 500, dpr: 2), .aboveWithoutRoom, 5),
            ("932 × 430 @3", CityTests.pageWindow(932, 430, dpr: 3), .aboveCut, -2),
            ("844 × 390 @3", CityTests.pageWindow(844, 390, dpr: 3), .aboveCut, -6),
            ("800 × 360 @3", CityTests.pageWindow(800, 360, dpr: 3), .aboveCut, -9),
            ("740 × 360 @3", CityTests.pageWindow(740, 360, dpr: 3), .aboveCut, -9),
            ("844 × 390 @3, the window 334 tall", CityTests.pageSpanWindow(844, 390, dpr: 3, windowHeight: 334), .aboveCut, -12),
            ("1280 × 300 @2", CityTests.pageWindow(1280, 300, dpr: 2), .aboveCut, -16),
            ("720 × 192 @1", CityTests.pageWindow(720, 192, dpr: 1), .aboveCut, -27),
        ]
        for (window, (w, h, box), road, top) in windows {
            let K = CityTests.marginBox(box), k = CityTests.pixels(box)
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    #expect(L.pairRoad == road && L.boardAtTheTop, "\(window) seed \(seed): the road \(L.pairRoad)")
                    #expect(L.billboard.y == top && L.billboard.maxY == K.y,
                            "\(window) seed \(seed): as few rows as it must \(L.billboard) \(K)")
                    // what rests on it minds the frame: the roofline's snow lies on its real top across its columns,
                    // and no pigeon perches on it unless one stands whole in the picture
                    #expect((max(0, L.billboard.x)..<min(w, L.billboard.maxX)).allSatisfy { Int(L.snowTop[$0]) == L.billboard.y },
                            "\(window) seed \(seed): the snow line on the board's real top")
                    var dice = SplitMix64(seed: seed)
                    for _ in 0..<100 {
                        let p = CityRoof.perch(L, rng: &dice)
                        #expect(Int(p.y) != L.billboard.y - 1 || L.billboard.y >= CityArt.birdPerched.h, "\(window) seed \(seed): a perch on it at \(p)")
                    }
                    #expect(!CityTests.visible(L.billboard, w, h).overlaps(k), "\(window) seed \(seed): clear of the title")
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w, "\(window) seed \(seed): whole from side to side")
                    let bb = L.buildings[L.billboardBuilding]
                    #expect(L.billboard == CityLayout.board(onBuildingAt: bb.x, width: bb.w, top: bb.top), "on its own roof")
                    #expect(bb.top > 0 && L.buildings.allSatisfy { $0.top <= L.groundY }, "\(window) seed \(seed): its building")
                    #expect(CityTests.pairTogether(L), "\(window) seed \(seed): the pair")
                    let plain = CityTests.layout(w, h, seed: seed, show: show)
                    #expect(L.buildings[L.catBuilding].top == plain.buildings[plain.catBuilding].top, "\(window) seed \(seed): the cat's roof as drawn")
                }
            }
            for seed in UInt64(1)...4 {
                let spring = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.09, keepClear: box)
                let winter = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.82, keepClear: box)
                #expect(spring.scene.layout.billboard == winter.scene.layout.billboard, "\(window) seed \(seed): a season change")
                #expect(!CityTests.visible(spring.scene.layout.billboard, w, h).overlaps(k), "\(window) seed \(seed): the scene's own billboard")
            }
        }
    }

    /// What rests on a billboard raised to the picture's top minds the frame (R-RV-1). A pigeon picks the
    /// board's top only where it stands whole in the picture (`CityArt.birdPerched`, its feet on the row above
    /// the board): never on a board cut by the frame, still on 1024 × 500's with 5 rows over it. The snow on
    /// its top lies on its real top: with snow lying deep, nothing of the roofline's snow is drawn over the
    /// part of the board the picture shows (held down to row 4, as every other roof's is, it lay across the
    /// board's frame and face). Since ladder round 2 (R-RV-4) also where the frame's top cuts more than ten of its
    /// rows: 1280 × 300 at 2× (427 × 100, by 16). (On so short a picture a water tower's cone can stand above the
    /// frame, and a pigeon perched on it with it, with or without a box, as on `main`: not the board's, so not
    /// counted here. The shortest show is pinned in `whereNoWholeBoardClearsTheTitleTheFramesTopCutsIt`.)
    @Test func whatRestsOnARaisedBillboardStaysInThePicture() {
        for window in ["1024 × 500 @2", "844 × 390 @3"] + ["800 × 360 @3", "932 × 430 @3"] + ["1280 × 300 @2"] {
            let parts = window.split(separator: " ")
            let (w, h, box) = CityTests.pageWindow(Double(parts[0])!, Double(parts[2])!, dpr: Double(parts[3].dropFirst())!)
            var onBoard = 0, outside = 0, snowOnBoard = 0, snow = 0
            for seed in UInt64(1)...6 {
                let r = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: 0.86, hold: true, keepClear: box)
                let L = r.scene.layout
                #expect(L.boardAtTheTop, "\(window) seed \(seed): \(L.pairRoad)")
                var dice = SplitMix64(seed: seed &* 977)
                for _ in 0..<400 {
                    let p = CityRoof.perch(L, rng: &dice)
                    let onTower = L.waterTowers.contains { Int(p.y) == $0.y + 1 }
                    if Int(p.y) - CityArt.birdPerched.h + 1 < 0, !onTower { outside += 1 }
                    if Int(p.y) == L.billboard.y - 1 { onBoard += 1 }
                }
                r.scene.snow.depth = 1
                let c = ColorCanvas(size: PixelSize(width: w, height: h))
                c.clear(RGB(hex: 0x123456))
                r.scene.drawRoofSnow(c)
                let seen = CityTests.visible(L.billboard, w, h)
                for y in 0..<h { for x in 0..<w where c.color(x, y) != RGB(hex: 0x123456) {
                    snow += 1
                    if seen.contains(x, y) { snowOnBoard += 1 }
                } }
            }
            #expect(outside == 0, "\(window): \(outside) pigeons perched outside the picture")
            #expect(snowOnBoard == 0, "\(window): \(snowOnBoard) pixels of snow over the billboard")
            #expect(snow > 500, "\(window): the snow lies (\(snow) pixels), so the pin bites")
            if window == "1024 × 500 @2" { #expect(onBoard > 200, "a board with room for a pigeon is still a perch: \(onBoard)") }
            else { #expect(onBoard == 0, "\(window): \(onBoard) perches on a board the frame cuts") }
        }
    }

    /// Ladder round 2 (R-RV-4): where the box reaches the frame's top no row of a board can show above it, and none
    /// does: the board stands just out of the picture (its bottom on row 0), its building's roof 7 rows under the
    /// frame's top, the cat's roof as drawn, every building's top in the picture. The page never hands such a box
    /// (its title is never that near the top), so one is made: at 282 × 130 (844 × 390 at 3×) and 240 × 64 (the
    /// shortest show), seeds 1 … 6, in deep winter and high summer. The snow line lies on the board's real top, out of
    /// the picture; no pigeon perches outside the picture but on a water tower's cone above the frame (the shortest
    /// show's own, with or without a box, as on `main`); a click anywhere on the rows over its roof never turns it;
    /// and twenty seconds of the city draw with it so.
    @Test func aBoxAtTheFramesTopLeavesNoRowOfTheBoardShowing() {
        for (w, h) in [(282, 130), (240, 64)] {
            let box = SceneBox(x: Double(w) * 0.17, y: 2, width: Double(w) * 0.66, height: Double(h) * 0.4)
            for seed in UInt64(1)...6 {
                for year in [0.86, 0.38] {
                    let r = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: (12, 0), year: year, keepClear: box)
                    let L = r.scene.layout, bb = L.buildings[L.billboardBuilding]
                    let plain = CityTests.layout(w, h, seed: seed, show: false)
                    #expect(L.pairRoad == .aboveCut && L.boardAtTheTop && L.billboard.maxY == 0 && bb.top == 7,
                            "\(w) × \(h) seed \(seed): \(L.pairRoad) \(L.billboard), its roof at \(bb.top)")
                    #expect(L.billboard.x >= 0 && L.billboard.maxX <= w && CityTests.pairTogether(L), "\(w) × \(h) seed \(seed)")
                    #expect(L.buildings.allSatisfy { $0.top >= 0 && $0.top <= L.groundY }, "\(w) × \(h) seed \(seed): every building in the picture")
                    #expect(L.buildings[L.catBuilding].top == plain.buildings[plain.catBuilding].top, "\(w) × \(h) seed \(seed): the cat's roof as drawn")
                    #expect((max(0, L.billboard.x)..<min(w, L.billboard.maxX)).allSatisfy { Int(L.snowTop[$0]) == L.billboard.y },
                            "\(w) × \(h) seed \(seed): the snow line on the board's real top, out of the picture")
                    var dice = SplitMix64(seed: seed &* 977)
                    for _ in 0..<200 {
                        let p = CityRoof.perch(L, rng: &dice)
                        let onTower = L.waterTowers.contains { Int(p.y) == $0.y + 1 } // a cone above the frame: as with no box
                        #expect(Int(p.y) - CityArt.birdPerched.h + 1 >= 0 || onTower, "\(w) × \(h) seed \(seed): a perch at \(p)")
                    }
                    let slot = r.scene.billboard.slot
                    for y in 0..<bb.top { for x in stride(from: L.billboard.x, to: L.billboard.maxX, by: 3) { r.scene.pointerClicked(x: Double(x), y: Double(y)) } }
                    #expect(r.scene.billboard.slot == slot, "\(w) × \(h) seed \(seed): a click turned a board out of the picture")
                    r.run(20) { _ in r.render() }
                }
            }
        }
    }

    /// With no box, the frame's top may cut the board on a short picture, as it always could (ladder round
    /// 1, F2): the street takes the bottom 62 rows, and the billboard's building, a share of the ground, is
    /// too low for its board to stand whole under a picture's top. At 267 × 120 (a phone held sideways at 3×)
    /// it runs off the top in 12 of 20 cities; whole from side to side in every one. And with no box these
    /// short pictures' layouts are the ones the code before R-RV-1 made, digest for digest.
    @Test func withNoBoxTheFramesTopMayCutTheBoardOnAShortPicture() {
        var cut = 0
        for seed in UInt64(1)...20 {
            for show in [true, false] {
                let L = CityTests.layout(267, 120, seed: seed, show: show)
                #expect(L.pairRoad == .asDrawn && !L.boardAtTheTop && L.billboard.x >= 0 && L.billboard.maxX <= 267, "seed \(seed)")
                if show, L.billboard.y < 0 { cut += 1 }
            }
        }
        #expect(cut == 12, "the frame's top cuts \(cut) of 20 boards at 267 × 120")
        let before: [(Int, Int, [UInt64])] = [
            (267, 120, [11866468098900160422, 6493345921598122106, 911513512367991155, 7859299259235739085, 9565096561212662780,
                        13354591415588457713, 9078368057487073493, 10668348039621103720, 10565993754594187199, 4792789998864746830,
                        13982058314342620656, 7602278972438797189, 8479362923121613393, 17012446347105443689, 2569347099886632893,
                        7816669874051478909, 17000765275577806387, 319178687727292787, 4716938908548841181, 13589377744435247268]),
            (282, 130, [11936315522750014217, 2039486032428103137, 4946077856787320197, 10763762652102914179, 8597639184554725414,
                        1602411041451931077, 13542887818051227677, 7723643962245444669, 647581109327086024, 9167160928781807944,
                        2160543899892899814, 5209889372198039739, 5994367083288540324, 15030448641552960883, 4554544040769275453,
                        12512598273601498558, 12055274635939002493, 8734012072206856924, 6527675718711081600, 3615348088338005009]),
            (342, 167, [1533737356070691827, 5029828227766857239, 4039105299416031247, 2142923950677392964, 4103394790252625018,
                        11205538911321652535, 13580894241956167727, 3450081686032888650, 11806959989325358213, 4252813686571635548,
                        3505185030735867956, 14721221647984867386, 5612092558703723105, 2336835972044219833, 2819523053505541577,
                        9237801313336645469, 1737755550090380965, 11057809156806681397, 14629219958788082828, 10497572765469184727]),
        ]
        for (w, h, digests) in before {
            for (i, want) in digests.enumerated() {
                #expect(CityTests.layoutDigest(CityTests.layout(w, h, seed: UInt64(i + 1), show: true)) == want, "\(w) × \(h) show seed \(i + 1)")
            }
        }
    }

    /// The sizes and boxes the digest pin holds: U4's title-like boxes at its ten sizes and the page's own
    /// windows (`pageBoxes`), each its own set; and the phones with a browser's bar (`barSets`, ladder round 2),
    /// together.
    static func digestSets() -> (each: [(name: String, w: Int, h: Int, box: SceneBox)], bars: [(name: String, w: Int, h: Int, box: SceneBox)]) {
        var sets: [(String, Int, Int, SceneBox)] = []
        for (w, h, share) in [(576, 373, 0.5), (480, 300, 0.5), (864, 560, 0.5), (293, 633, 0.84), (250, 445, 0.84),
                              (258, 560, 0.84), (270, 600, 0.84), (240, 480, 0.84), (576, 120, 0.5), (288, 80, 0.84)] {
            sets.append(("\(w)×\(h) titleBox", w, h, CityTests.titleBox(w, h, share: share)))
        }
        for (window, w, h, box) in CityTests.pageBoxes { sets.append((window, w, h, box)) }
        return (sets, CityTests.barSets())
    }

    /// A set's layouts, seeds 1 … 20, both kinds of seed, by road. `earlier`: the digest of those the roads
    /// before the raised one place (as drawn, lower, aside, lower still); `raised`: how many go above the box;
    /// `kept`: the digest of every one but those the frame's top cuts by more than ten rows; `deep`: how many it
    /// cuts so (ladder round 2, R-RV-4: on round 1's code, the least of the billboard under the box).
    static func digests(of sets: [(name: String, w: Int, h: Int, box: SceneBox)]) -> (earlier: UInt64, raised: Int, kept: UInt64, deep: Int) {
        var earlier: UInt64 = 0xcbf2_9ce4_8422_2325, kept: UInt64 = 0xcbf2_9ce4_8422_2325, raised = 0, deep = 0
        for (_, w, h, box) in sets {
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    let d = CityTests.layoutDigest(L)
                    if L.pairRoad.isAbove { raised += 1 } else { earlier = (earlier ^ d) &* 0x100_0000_01b3 }
                    if L.pairRoad == .aboveCut && L.billboard.y < -10 { deep += 1 } else { kept = (kept ^ d) &* 0x100_0000_01b3 }
                }
            }
        }
        return (earlier, raised, kept, deep)
    }

    /// R-U4-1, R-RV-1 and R-RV-4 move only what had no clear placement. With a box, at every size the pins use:
    /// the layouts the roads before the raised one place are digest for digest the ones before R-U4-1 (`earlier`,
    /// the values the code before R-U4-1 printed with that criterion — there the billboard still under the box,
    /// the least-under road, was what no earlier road had cleared; before R-RV-1 for the two windows ladder round
    /// 1 added); as many go above the box as had no clear placement then; and since ladder round 2, every layout
    /// but those the frame's top now cuts by more than ten rows is digest for digest round 1's (`kept`: round 1's
    /// code printed it over every layout but its least-under ones), and as many are cut so as round 1 left under
    /// the box (`deep`) — so round 1's raised boards, cut by ten rows or fewer, stand where they stood. The phones
    /// with a browser's bar are held together. With no box nothing changes at all
    /// (`withNoBoxTheCityIsTheOneItAlwaysWas`, `withNoBoxTheFramesTopMayCutTheBoardOnAShortPicture`).
    @Test func theRaisedRoadsMoveOnlyWhatHadNoClearPlacement() {
        let before: [(String, UInt64, Int, UInt64, Int)] = [
            // name, earlier (before R-U4-1), raised, kept (round 1), deep
            ("576×373 titleBox", 16563175712779422319, 0, 16563175712779422319, 0),
            ("480×300 titleBox", 12319068494338190703, 0, 12319068494338190703, 0),
            ("864×560 titleBox", 1740860398848561457, 0, 1740860398848561457, 0),
            ("293×633 titleBox", 18160863643776677269, 0, 18160863643776677269, 0),
            ("250×445 titleBox", 13816577355790603820, 0, 13816577355790603820, 0),
            ("258×560 titleBox", 13609914100849620409, 0, 13609914100849620409, 0),
            ("270×600 titleBox", 15745560561866633245, 0, 15745560561866633245, 0),
            ("240×480 titleBox", 17324856454941857494, 0, 17324856454941857494, 0),
            ("576×120 titleBox", 16119434713878613849, 0, 16119434713878613849, 0),
            ("288×80 titleBox", 14695981039346656037, 40, 14695981039346656037, 40),
            ("1024 × 768 @1", 14695981039346656037, 40, 12518073216679116689, 0),
            ("1024 × 768 @2", 14695981039346656037, 40, 12518073216679116689, 0),
            ("1181 × 774 @1", 14695981039346656037, 40, 5628653305520060723, 0),
            ("1181 × 774 @2", 14695981039346656037, 40, 5628653305520060723, 0),
            ("1280 × 699 @2", 14695981039346656037, 40, 9229348991090345391, 0),
            ("1280 × 700 @1", 14695981039346656037, 40, 2259194930676104686, 0),
            ("1280 × 700 @2", 14695981039346656037, 40, 2259194930676104686, 0),
            ("1280 × 800 @1", 14695981039346656037, 40, 6253216145158200564, 0),
            ("1280 × 800 @2", 14695981039346656037, 40, 6253216145158200564, 0),
            ("1440 × 900 @1", 12319068494338190703, 0, 12319068494338190703, 0),
            ("1440 × 900 @2", 12319068494338190703, 0, 12319068494338190703, 0),
            ("1728 × 1117 @1", 16563175712779422319, 0, 16563175712779422319, 0),
            ("1728 × 1117 @2", 16563175712779422319, 0, 16563175712779422319, 0),
            ("390 × 844 @3", 2657606457642421192, 0, 2657606457642421192, 0),
            ("375 × 667 @2", 13816577355790603820, 0, 13816577355790603820, 0),
            ("844 × 390 @3", 14695981039346656037, 40, 15499361269436727896, 0),
            ("1024 × 500 @2", 14695981039346656037, 40, 10133694761126293190, 0),
        ]
        let (each, bars) = CityTests.digestSets()
        #expect(each.count == before.count)
        var raisedAt: [String] = []
        for (name, earlier, raised, kept, deep) in before {
            guard let set = each.first(where: { $0.name == name }) else { Issue.record("\(name): missing"); continue }
            let n = CityTests.digests(of: [set])
            #expect(n.earlier == earlier, "\(name): a layout an earlier road places changed")
            #expect(n.raised == raised, "\(name): \(n.raised) above the box, \(raised) without a clear placement before")
            #expect(n.kept == kept, "\(name): a layout round 1 placed clear of the box changed")
            #expect(n.deep == deep, "\(name): \(n.deep) cut past ten rows, \(deep) under the box on round 1's code")
            if n.raised > 0 { raisedAt.append("\(name) \(n.raised) (\(n.deep) past ten)") }
        }
        let b = CityTests.digests(of: bars)
        // round 1's code: none placed by an earlier road, every one without a clear placement, and 1 320 of the
        // 2 520 left under the title (the least overlap) — the frame's top now cuts those by more than ten rows
        #expect(b.earlier == 14695981039346656037 && b.raised == 2520 && b.kept == 16029312743236311121 && b.deep == 1320,
                "the phones with a bar: \(b)")
        print("raised above the title, of 40 a size: \(raisedAt.joined(separator: "; ")); the phones with a bar: \(b.raised) of \(bars.count * 40) raised, \(b.deep) past ten rows")
    }

    /// Which road the pair takes at the page's own windows (the boxes `pageBoxes` holds), seeds 1 … 20, both
    /// kinds of seed: wherever it goes (since ladder round 2 there is no least of it under the title) the part of its
    /// billboard the picture shows is clear of the title's box, the board whole from side to side. The table
    /// is printed for the record. (Since ladder round 1 the windows include a phone held sideways, where the
    /// frame's top cuts the board, and a short laptop window, where it stands with less room over it.)
    @Test func theRoadAtEachOfThePagesWindows() {
        var table: [String] = []
        for (window, w, h, box) in CityTests.pageBoxes {
            let k = CityTests.pixels(box)
            var roads: [String: Int] = [:]
            for seed in UInt64(1)...20 {
                for show in [true, false] {
                    let L = CityTests.layout(w, h, seed: seed, show: show, keepClear: box)
                    roads["\(L.pairRoad)", default: 0] += 1
                    #expect(!CityTests.visible(L.billboard, w, h).overlaps(k) && L.billboard.x >= 0 && L.billboard.maxX <= w,
                            "\(window) seed \(seed): \(L.billboard) and the title \(k)")
                }
            }
            table.append("\(window) (\(w) × \(h)): " + roads.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
        }
        print("the pair's road at the page's windows:\n" + table.joined(separator: "\n"))
    }

    /// A layout's digest: its buildings, billboard, windows, signs, trees, the cat's roof (VX-1100).
    static func layoutDigest(_ L: CityLayout) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ v: Int) { h = (h ^ UInt64(bitPattern: Int64(v))) &* 0x100_0000_01b3 }
        for b in L.buildings { mix(b.x); mix(b.w); mix(b.top); mix(b.cols); mix(b.rows); mix(b.gridX); mix(b.gridY); mix(b.shop) }
        mix(L.billboard.x); mix(L.billboard.y); mix(L.windows.count); mix(L.signs.count)
        for t in L.trees { mix(t.x) }
        for w in L.windows { mix(Int(w.x)); mix(Int(w.y)); mix(Int(w.seed)) }
        mix(L.ledgeY); mix(L.ledgeMin); mix(L.bulkhead.x); mix(L.vent.x); mix(L.festiveX); mix(L.farA.count)
        return h
    }

    @Test func aLongRunStaysAliveAndBounded() {
        let r = CityRig(seed: 21, at: (15, 0))
        var trains = 0, busStops = 0, birdVisits = 0, poses = Set<String>(), weathers = Set<String>()
        var hadTrain = false, maxBirds = 0
        r.run(SoakLength.seconds(3600)) { _ in
            let s = r.scene
            if s.train != nil, !hadTrain { trains += 1 }
            hadTrain = s.train != nil
            if s.street.vehicles.contains(where: { $0.kind == .bus && $0.dwell > 0 && $0.dwell < 0.09 }) { busStops += 1 }
            if s.roof.birds.count > maxBirds { birdVisits += 1 }
            maxBirds = max(maxBirds, s.roof.birds.count)
            poses.insert("\(s.roof.cat.pose)")
            weathers.insert("\(s.weather.kind)")
        }
        if SoakLength.provesBars { // what an hour brings: release's
            #expect(trains >= 8, "trains: \(trains)")
            #expect(busStops >= 1, "bus stops: \(busStops)")
            #expect(birdVisits >= 1)
            #expect(poses.count >= 4, "cat poses: \(poses)")
            #expect(weathers.count >= 2, "weathers: \(weathers)")
        }
        let s = r.scene
        #expect(s.street.vehicles.allSatisfy { $0.x.isFinite && $0.x > -100 && $0.x < Double(r.size.width) + 100 })
        #expect(s.roof.cat.x >= Double(s.layout.ledgeMin) && s.roof.cat.x <= Double(s.layout.ledgeMax))
    }

    // MARK: The year

    @Test func theYearIsAPureFunctionOfTheTimeItIsGiven() {
        // The same seconds, however they are sliced, are the same day of the year — and no clock moves it.
        let a = CityRig(seed: 9, at: (12, 0), year: 0.2), b = CityRig(seed: 9, at: (12, 0), year: 0.2)
        for _ in 0..<600 { a.scene.update(dt: 1.0 / 15) }
        for _ in 0..<2400 { b.scene.update(dt: 1.0 / 60) }
        #expect(abs(a.scene.year.phase - b.scene.year.phase) < 1e-9)
        #expect(abs(a.scene.year.phase - (0.2 + 40.0 / CityYear.length)) < 1e-9)
        b.env.now = b.env.now.addingTimeInterval(86400 * 90)
        b.scene.update(dt: 0)
        #expect(abs(a.scene.year.phase - b.scene.year.phase) < 1e-9, "the wall clock does not move the year")
        // Unplaced, the seed chooses where the year opens; a year is twenty minutes.
        let s1 = CityRig(seed: 1, at: (12, 0), year: nil), s2 = CityRig(seed: 2, at: (12, 0), year: nil)
        let s1b = CityRig(seed: 1, at: (12, 0), year: nil)
        #expect(s1.scene.year.phase == s1b.scene.year.phase && s1.scene.year.phase != s2.scene.year.phase)
        var y = CityYear(start: 0.9)
        y.advance(CityYear.length * 0.35)
        #expect(abs(y.phase - 0.25) < 1e-9 && y.season == 1)
        y.rate = 0
        y.advance(500)
        #expect(abs(y.phase - 0.25) < 1e-9, "a held year stays where it is")
    }

    /// What the street trees are wearing: the share of crown pixels painted as leaf-green, as blossom,
    /// as turned leaf, and left bare.
    static func crowns(_ r: CityRig) -> (green: Double, pink: Double, warm: Double, bare: Double) {
        r.clearSkies()
        r.run(0.5)
        r.render()
        var green = 0, pink = 0, warm = 0, bare = 0, all = 0
        for t in r.scene.layout.trees {
            for ly in 0..<t.h { for lx in 0..<t.w where t.shade[ly * t.w + lx] >= 2 {
                let x = t.ox + lx, y = t.oy + ly
                guard x >= 0, x < r.size.width else { continue }
                let p = r.pixel(x, y)
                all += 1
                let rr = Int(p.r), g = Int(p.g), b = Int(p.b)
                if g > rr + 12, g > b + 12 { green += 1 }
                else if rr > g + 30, b > g + 10 { pink += 1 }
                else if rr > g + 8, g > b + 20 { warm += 1 }
                else { bare += 1 }
            } }
        }
        let n = Double(max(1, all))
        return (Double(green) / n, Double(pink) / n, Double(warm) / n, Double(bare) / n)
    }

    @Test func theStreetTreesGoThroughTheirYear() {
        func at(_ yp: Double) -> (green: Double, pink: Double, warm: Double, bare: Double) {
            CityTests.crowns(CityRig(seed: 5, at: (12, 0), year: yp, hold: true))
        }
        let winter = at(0.88), blossom = at(0.115), summer = at(0.38), turning = at(0.62), late = at(0.7)
        print("city trees: winter \(winter) blossom \(blossom) summer \(summer) turning \(turning) late \(late) between \(at(0.565)) leafing \(at(0.16))")
        #expect(winter.green < 0.03 && winter.pink < 0.03 && winter.warm < 0.2, "bare in deep winter: \(winter)")
        #expect(blossom.pink > 0.12, "the cherries blossom in spring: \(blossom)")
        #expect(summer.green > 0.7, "full green in summer: \(summer)")
        #expect(turning.warm > 0.45 && turning.green < 0.2, "gold and rust in autumn: \(turning)")
        #expect(late.warm < turning.warm - 0.15, "the crowns thin as autumn ends: \(late) after \(turning)")
        // The turns are gradual: between summer and the full turning the street is part green, part gold.
        let between = at(0.565)
        #expect(between.green > 0.15 && between.warm > 0.15, "turning in stages: \(between)")
        let leafing = at(0.16)
        #expect(leafing.green > 0.2 && leafing.green < summer.green - 0.1, "new leaf fills in: \(leafing)")
    }

    @Test func theDaysAreLongInSummerAndShortInWinter() {
        func lamps(_ yp: Double, _ hm: (Int, Int)) -> Float {
            let r = CityRig(seed: 5, at: hm, year: yp, hold: true)
            r.clearSkies()
            r.run(1)
            return r.scene.light.lamps
        }
        // The same real hour, 17:30: broad day in the city's summer, lamps lit in its winter.
        #expect(lamps(0.33, (17, 30)) == 0)
        #expect(lamps(0.83, (17, 30)) == 1)
        #expect(CityYear.halfDay(0.33) > CityYear.halfDay(0.58) && CityYear.halfDay(0.58) > CityYear.halfDay(0.83))
    }

    // MARK: Each season its own world

    /// A rig with the year held at `yp` and one kind of weather that stays.
    static func held(_ yp: Double, at hm: (Int, Int), weather: CityWeather.Kind? = nil, seed: UInt64 = 5,
                     size: PixelSize = PixelSize(width: 576, height: 373)) -> CityRig {
        let r = CityRig(size: size, seed: seed, at: hm, year: yp, hold: true)
        if let weather {
            r.scene.weather.kind = weather
            r.scene.weather.left = 1e9
            if weather == .clear { r.clearSkies() }
        }
        return r
    }

    @Test func springBlossomBlowsDownTheStreetAndPilesInTheGutter() {
        let r = CityTests.held(0.12, at: (12, 0), weather: .fair)
        var aloft = 0
        r.run(90) { _ in aloft = max(aloft, r.scene.events.flecks.filter { $0.petal && $0.state == 0 }.count) }
        let piled = r.scene.events.petalPile.reduce(0, +)
        #expect(aloft >= 4, "petals in the air: \(aloft)")
        #expect(piled > 1, "petals against the kerb: \(piled)")
        // The window boxes are coming into flower and the sparrows are building.
        #expect(CityYear.bump(0.12, 0.015, 0.03, 0.3, 0.34) > 0.9 && r.scene.layout.nest != nil)
    }

    @Test func aSpringShowerPutsUpUmbrellasAndLeavesPuddles() {
        let r = CityTests.held(0.1, at: (12, 0), weather: .rain)
        r.run(40)
        let walkers = r.scene.street.walkers
        #expect(walkers.contains { $0.umbrella != nil && $0.open > 0.6 }, "umbrellas up")
        #expect(r.scene.weather.wet > 0.6)
        r.render()
        let plain = CityTests.held(0.1, at: (12, 0), weather: .clear)
        plain.run(40); plain.render()
        let p = r.scene.layout.puddles[0]
        var differs = 0
        for x in p.x..<(p.x + p.w) where r.pixel(x, p.y + p.h / 2) != plain.pixel(x, p.y + p.h / 2) { differs += 1 }
        #expect(differs > p.w / 3, "a puddle stands where the rain fell")
    }

    @Test func summerIsHotTheHydrantRunsAndTheWalkersAreInShorts() {
        let r = CityTests.held(0.37, at: (13, 0), weather: .clear)
        var opened = false, shorts = false, sunning = false, cart = 0.0, washing = 0.0
        r.run(300) { _ in
            let s = r.scene
            if s.spray > 0.5 { opened = true }
            if s.street.walkers.contains(where: { $0.outfit & 4 != 0 }) { shorts = true }
            if s.roof.cat.pose == .sun { sunning = true }
            cart = max(cart, s.cart); washing = max(washing, s.washing)
        }
        #expect(opened, "the hydrant opens on a hot afternoon")
        #expect(shorts, "walkers in shorts")
        #expect(cart > 0.9 && washing > 0.9, "the ice-cream cart is out and the washing is up: \(cart) \(washing)")
        #expect(sunning, "the cat stretches out in the sun")
        #expect(!r.scene.street.walkers.contains { $0.outfit & (1 | 2 | 8) != 0 && $0.outfit & 4 != 0 })
    }

    @Test func aSummerStormBuildsBeforeItBreaksAndLightsTheStreet() {
        let r = CityTests.held(0.38, at: (15, 0))
        r.scene.weather.kind = .storm
        r.scene.weather.length = 90
        r.scene.weather.left = 90
        r.scene.weather.age = 0
        r.scene.weather.nextFlash = 1
        var firstBolt: Double?, gloomAtBolt = 0.0, rainBeforeBolt = 0.0, sheet = false
        var t = 0.0
        while t < 85 {
            r.step(); t += 1.0 / 12
            let w = r.scene.weather
            if w.flash > 0, w.bolt == 0 { sheet = true }
            if firstBolt == nil {
                rainBeforeBolt = max(rainBeforeBolt, t < 25 ? w.rain : 0)
                if w.flash > 0, w.bolt != 0 {
                    firstBolt = t; gloomAtBolt = w.gloom
                    // The bolt's instant: the whole street throws the light back.
                    let y = r.scene.layout.groundY + 4
                    r.render()
                    let lit = r.pixel(10, y).luminance
                    r.scene.weather.flash = 0
                    r.render()
                    #expect(lit > r.pixel(10, y).luminance + 0.05, "the flash lights the street")
                    r.scene.weather = w
                }
            }
        }
        #expect(sheet, "far-off sheet lightning while it builds")
        #expect(rainBeforeBolt < 0.1, "it darkens before it pours: \(rainBeforeBolt)")
        print("city storm: first bolt at \(String(describing: firstBolt)) s, gloom \(gloomAtBolt)")
        #expect((firstBolt ?? 0) > 25 && gloomAtBolt > 0.6, "the first bolt after the build-up: \(String(describing: firstBolt)), \(gloomAtBolt)")
    }

    @Test func autumnLeavesComeDownAndPileAgainstTheKerbAndTheWalkersWrapUp() {
        let r = CityTests.held(0.64, at: (12, 0), weather: .fair)
        var coats = false
        r.run(120) { _ in if r.scene.street.walkers.contains(where: { $0.outfit & (1 | 8) != 0 }) { coats = true } }
        let piled = r.scene.events.leafPile.reduce(0, +)
        #expect(piled > 2, "leaves against the kerb: \(piled)")
        #expect(coats, "coats and scarves")
        #expect(!r.scene.street.walkers.contains { $0.outfit & 4 != 0 }, "nobody in shorts")
        // The pumpkins are out on the stoops, and the dusk comes early.
        #expect(CityYear.bump(0.64, 0.515, 0.545, 0.72, 0.745) > 0.9)
        #expect(CityYear.halfDay(0.64) < CityYear.halfDay(0.4) - 0.8)
    }

    @Test func winterSnowSettlesIsPloughedAndMeltsInTheThaw() {
        let r = CityTests.held(0.84, at: (11, 0), weather: .snow)
        r.scene.snow = CitySnow()
        r.scene.weather.intensity = 1
        var ploughed = false, deepest = 0.0
        r.run(200) { _ in
            deepest = max(deepest, r.scene.snow.depth)
            if r.scene.street.vehicles.contains(where: { $0.kind == .plough }) { ploughed = true }
        }
        #expect(deepest > 0.6, "snow settles and builds: \(deepest)")
        #expect(ploughed, "the plough comes through")
        #expect(r.scene.snow.bank.max()! > 0.2, "banks along the kerbs")
        #expect(r.scene.street.walkers.contains { $0.outfit & (1 | 2 | 8) != 0 })
        // Snow on the roofline: the row just above a roof's edge is snow-coloured now.
        r.render()
        let L = r.scene.layout
        let x = L.buildings[L.catBuilding].x + 3
        let top = Int(L.snowTop[x])
        let p = r.pixel(x, top - 2)
        #expect(p.b > p.r && p.luminance > 0.3, "snow on the roof at (\(x), \(top - 2)): \(p)")
        // The thaw: the year moves past the frost and it goes, the eaves dripping.
        r.scene.year = CityYear(start: 0.035)
        r.scene.year.rate = 0
        r.scene.weather.kind = .fair
        var dripping = false
        r.run(150) { _ in if r.scene.snow.drips.contains(where: { $0.y >= 0 }) { dripping = true } }
        #expect(r.scene.snow.depth < 0.05, "melted: \(r.scene.snow.depth)")
        #expect(dripping, "the eaves drip in the thaw")
    }

    @Test func winterNightsHaveTheirLightsAndTheCatNapsByTheVent() {
        // The lit fir stands on the pavement through the weeks of the lights, and not in autumn.
        func firGreen(_ yp: Double) -> Int {
            let r = CityTests.held(yp, at: (12, 0), weather: .cloudy)
            r.run(0.5)
            r.render()
            let L = r.scene.layout
            var n = 0
            for y in (L.groundY - 10)..<(L.groundY + 10) {
                for x in (L.festiveX - 8)...(L.festiveX + 9) {
                    let p = r.pixel(x, y)
                    if Int(p.g) > Int(p.r) + 12, Int(p.g) > Int(p.b) + 4 { n += 1 }
                }
            }
            return n
        }
        let winterFir = firGreen(0.86), autumnFir = firGreen(0.6)
        #expect(winterFir > 40 && autumnFir < 8, "the lit tree: \(winterFir) green in winter, \(autumnFir) in autumn")
        // Strings of lights, lit at night, between the lamps.
        let r = CityTests.held(0.86, at: (21, 30), weather: .cloudy)
        let L = r.scene.layout
        r.render()
        var bulbs = 0
        if L.lamps.count >= 2 {
            for x in (L.lamps[0] + 2)..<L.lamps[1] {
                for y in (L.lampHeadY + 1)...(L.lampHeadY + 13) where CityScene.bulbs.contains(r.canvas.pixels[y * r.size.width + x] & 0xFFFFFF) { bulbs += 1 }
            }
            #expect(bulbs >= 4, "lit bulbs along the string: \(bulbs)")
        }
        var byVent = false
        let spot = CityRoof.ventSpot(L)
        r.run(900) { _ in
            let c = r.scene.roof.cat
            if c.pose == .sleep, abs(c.x - spot) < 2 { byVent = true }
        }
        #expect(byVent, "the cat curls up by the warm vent")
    }

    @Test func theSeasonsTurnGraduallyAsTheYearRuns() {
        // From late autumn into winter, unheld: the frost comes on by degrees, never in a jump, and the
        // season reads 2 then 3.
        let r = CityRig(seed: 5, at: (12, 0), year: 0.7)
        var last = CityYear.frost(r.scene.year.phase), seasons = Set<Int>(), biggest = 0.0
        r.run(240) { _ in
            let f = CityYear.frost(r.scene.year.phase)
            biggest = max(biggest, abs(f - last)); last = f
            seasons.insert(r.scene.year.season)
        }
        #expect(seasons == [2, 3])
        #expect(biggest < 0.01, "the frost comes on gradually: \(biggest) a step")
        #expect(CityYear.frost(r.scene.year.phase) > 0.9)
        // The curves are continuous through the turn of the year.
        for k in 0..<1000 {
            let a = Double(k) / 1000, b = a + 0.001
            for f in [CityYear.frost, CityYear.leaf, CityYear.blossom, CityYear.heat, CityYear.festive, CityYear.temperature] {
                #expect(abs(f(CityYear.wrap(b)) - f(a)) < 0.12, "a seam at \(a)")
            }
        }
    }

    @Test func anAutumnFogDrawsItsWispsAcrossAndOffTheStreet() {
        // Every wisp's whole round, on and off both sides: the old drawing trapped (a range turned
        // inside out) as a wisp's edge rows slid off the right of the street.
        let r = CityTests.held(0.6, at: (8, 0), weather: .fog)
        r.scene.weather.fog = 1
        var drawn = false
        for _ in 0..<(12 * 120) {
            r.step()
            r.render()
            drawn = drawn || r.scene.weather.fog > 0.9
        }
        #expect(drawn)
        // The same frame without the fog: the wisps lie across the street.
        r.render()
        let foggy = Array(r.canvas.pixels)
        r.scene.weather.fog = 0
        r.render()
        let differs = zip(foggy, r.canvas.pixels).filter { $0 != $1 }.count
        #expect(differs > 2000, "fog over \(differs) pixels")
    }

    // MARK: Burn-in, season by season

    /// Rail 8 with the year held in each season (deep winter on its own, at noon in the sun with the
    /// snow kept lying, and at night under its lights).
    @Test(arguments: SoakLength.some([(0.12, 12, "fair"), (0.37, 13, "clear"), (0.37, 21, "storm"), (0.63, 12, "fair"),
                                      (0.86, 12, "sunsnow"), (0.86, 21, "clear"), (0.86, 12, "snow")]))
    func nothingBrightStaysStillInAnySeason(year: Double, hour: Int, weather: String) {
        let kinds: [String: CityWeather.Kind] = ["clear": .clear, "fair": .fair, "storm": .storm, "snow": .snow, "sunsnow": .clear]
        let r = CityTests.held(year, at: (hour, 0), weather: kinds[weather]!, seed: 3, size: PixelSize(width: 480, height: 310))
        let keepSnow = weather == "sunsnow"
        if keepSnow { r.scene.snow.depth = 0.85 }
        var lit = [Int](repeating: 0, count: r.size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            r.run(5)
            if keepSnow { r.scene.snow.depth = max(r.scene.snow.depth, 0.85) }
            r.render()
            for i in 0..<lit.count where RGB(packed: r.canvas.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] }!
        let share = Double(lit[worst]) / Double(samples)
        print("city burn-in year \(year) \(hour):00 \(weather): worst pixel bright in \(Int(share * 100))% at (\(worst % r.size.width), \(worst / r.size.width))")
        if let dir = ProcessInfo.processInfo.environment["CITY_BURN"] {
            // A dev aid: the last frame with every pixel bright in over 45% of samples painted red.
            for i in lit.indices where Double(lit[i]) / Double(samples) > 0.45 { r.canvas.pixels[i] = RGB(255, 0, 0).packed }
            if let image = FrameImage.rgb(r.canvas.pixels, size: r.size, scale: 2),
               let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: dir).appendingPathComponent("burn-\(year)-\(hour)-\(weather).png") as CFURL,
                                                          UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, image, nil)
                CGImageDestinationFinalize(dest)
            }
        }
        if SoakLength.provesBars { #expect(share < 0.6, "pixel (\(worst % r.size.width), \(worst / r.size.width)) bright in \(Int(share * 100))% of samples") }
    }

    // MARK: A storm of clicks

    /// Plan §5: 400 clicks at scattered points over 20 simulated seconds (every fourth one on a tree, the
    /// hydrant, the cat or the billboard, so each answer is worked), in high summer and in deep winter;
    /// after a settle one more click still answers — the frames after it differ from the same run without
    /// it — and every list stays inside its cap: flecks 150, drips 26, prints 40, drops 240, flakes 260,
    /// splashes 48, walkers 16, vehicles 16, birds 12, fireworks 12.
    @Test(arguments: SoakLength.some([0.37, 0.86]))
    func aClickStormLeavesTheCityAnswering(year: Double) {
        let a = CityTests.held(year, at: (13, 0), weather: year < 0.5 ? .clear : .snow, seed: 14)
        let b = CityTests.held(year, at: (13, 0), weather: year < 0.5 ? .clear : .snow, seed: 14)
        let L = a.scene.layout
        var pick = SplitMix64(seed: 77)
        var targets: [(Double, Double)] = L.trees.map { (Double($0.x), Double($0.crownY)) }
        targets.append((Double(L.hydrantX + 2), Double(L.groundY + 9)))
        targets.append((Double(L.billboard.x + 20), Double(L.billboard.y + 10)))
        func bounded(_ r: CityRig) {
            let s = r.scene
            #expect(s.events.flecks.count <= CityEvents.maxFlecks)
            #expect(s.snow.drips.count == 26 && s.snow.prints.count == 40)
            #expect(s.sky.drops.count == 240 && s.sky.flakes.count == 260 && s.sky.splashes.count == 48)
            #expect(s.street.walkers.count <= 16 && s.street.vehicles.count <= 16)
            #expect(s.roof.birds.count <= 12 && s.events.fireworks.count <= 12)
            #expect(s.treeShake.count == L.trees.count && s.windowOverride.count == L.windows.count)
        }
        var clicks = 0
        for step in 0..<240 {
            let due = (step + 1) * 400 / 240
            while clicks < due {
                var p = (pick.range(0, Double(a.size.width)), pick.range(0, Double(a.size.height)))
                if clicks % 4 == 0 {
                    let (cs, sx, sy) = a.scene.roof.cat.sprite(ledge: L.ledgeY)
                    let k = pick.int(0, targets.count)
                    p = k == targets.count ? (Double(sx + cs.w / 2), Double(sy + cs.h / 2)) : targets[k]
                }
                a.scene.pointerClicked(x: p.0, y: p.1)
                b.scene.pointerClicked(x: p.0, y: p.1)
                clicks += 1
            }
            a.step(); b.step()
        }
        #expect(clicks == 400)
        bounded(a)
        a.run(8); b.run(8)
        // One more, on a tree: it sways and lets go of what it holds.
        let t = L.trees[L.trees.count / 2]
        a.scene.pointerClicked(x: Double(t.x), y: Double(t.crownY))
        a.run(0.4); b.run(0.4)
        a.render(); b.render()
        var differs = 0
        for y in max(0, t.oy)..<min(a.size.height, L.groundY + 16) {
            for x in max(0, t.ox)..<min(a.size.width, t.ox + t.w) where a.pixel(x, y) != b.pixel(x, y) { differs += 1 }
        }
        #expect(a.scene.treeShake[L.trees.count / 2] > 0)
        #expect(differs > 20, "the shaken tree answers after the storm: \(differs) pixels")
        // And a window still lights or darkens.
        let i = L.windows.indices.first { !L.windows[$0].office && L.windows[$0].x > 4 && Int(L.windows[$0].x) + 8 < a.size.width && a.scene.treeAt(Int(L.windows[$0].x) + 2, Int(L.windows[$0].y) + 3) == nil }!
        let was = a.scene.windowLit(i)
        a.scene.pointerClicked(x: Double(L.windows[i].x) + 2, y: Double(L.windows[i].y) + 3)
        #expect(a.scene.windowLit(i) != was)
        a.run(20)
        bounded(a)
    }

    @Test func aShakenTreeAtTheCapStillShowsItsFall() {
        // The flecks are full of lying leaves: a shake makes room by sending the oldest away.
        let r = CityTests.held(0.64, at: (12, 0), weather: .fair)
        let t = r.scene.layout.trees[0]
        for _ in 0..<CityEvents.maxFlecks {
            r.scene.events.shed(from: t, petal: false, layout: r.scene.layout, wind: 0, rng: &r.scene.rng)
        }
        for i in r.scene.events.flecks.indices { r.scene.events.flecks[i].state = 1; r.scene.events.flecks[i].life = 500 }
        #expect(r.scene.events.flecks.count == CityEvents.maxFlecks)
        r.scene.shakeTree(0)
        let falling = r.scene.events.flecks.filter { $0.state == 0 }.count
        #expect(falling >= 10, "the shake shows: \(falling) leaves falling")
        #expect(r.scene.events.flecks.count == CityEvents.maxFlecks)
    }

    @Test func aClickOnTheHydrantOnAWarmDayOpensItAndAgainShutsIt() {
        let r = CityTests.held(0.3, at: (11, 0), weather: .clear)
        r.run(1)
        let L = r.scene.layout
        #expect(r.scene.spray < 0.1)
        r.scene.pointerClicked(x: Double(L.hydrantX + 2), y: Double(L.groundY + 9))
        r.run(4)
        #expect(r.scene.spray > 0.9)
        r.scene.pointerClicked(x: Double(L.hydrantX + 2), y: Double(L.groundY + 9))
        r.run(5)
        #expect(r.scene.spray < 0.1)
        // In the cold it is only a hydrant.
        let w = CityTests.held(0.86, at: (11, 0), weather: .clear)
        w.scene.pointerClicked(x: Double(L.hydrantX + 2), y: Double(L.groundY + 9))
        #expect(w.scene.sprayLeft == 0)
    }

    @Test(arguments: [(480, 310), (490, 319), (576, 373), (600, 400)])
    func everySeasonFitsEverySize(w: Int, h: Int) {
        for (yp, seed) in [(0.1, UInt64(1)), (0.37, 2), (0.63, 3), (0.86, 77)] {
            for hm in [(12, 0), (21, 0)] {
                let r = CityRig(size: PixelSize(width: w, height: h), seed: seed, at: hm, year: yp)
                let L = r.scene.layout
                #expect(L.festiveX > 12 && L.festiveX < w - 12)
                #expect(L.vent.x > 0 && L.vent.x + 4 < w && L.vent.y > 0)
                if let line = L.washLine { #expect(line.x0 >= 0 && line.x1 < w && line.y > 0) }
                if let nest = L.nest { #expect(nest.x > 0 && nest.x < w && nest.y > 0) }
                #expect(L.trees.count >= 3, "seed \(seed): \(L.trees.count) street trees")
                #expect(r.scene.sunCol.count >= w + h * 3 / 2)
                var hand = WanderPointer(size: r.size, seed: seed)
                for _ in 0..<240 { r.drive(&hand); r.step() }
                r.render()
            }
        }
    }

    // MARK: Looking at it

    /// A dev aid, off unless CITY_SHEET names a folder: the only headless way to LOOK at a placed day of
    /// the year. `CITY_SHEET=dir [CITY_SHEET_SPEC="0.10@12:00,0.88@21:30+90"] swift test -c release
    /// --filter cityContactSheet` writes one PNG per entry — year phase @ real hour, after `+seconds` of
    /// running (30 unless said), with `!` to hold the year still meanwhile.
    @Test func cityContactSheet() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["CITY_SHEET"] else { return }
        let spec = env["CITY_SHEET_SPEC"] ?? "0.03@12:00,0.11@12:00,0.20@12:00,0.36@12:00,0.47@12:00,0.56@12:00,0.63@12:00,0.70@12:00,0.80@12:00,0.90@12:00,0.99@12:00"
        let seed = UInt64(env["CITY_SHEET_SEED"] ?? "5") ?? 5
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for entry in spec.split(separator: ",") {
            var text = String(entry)
            // `~kind` sets the weather for the frame: clear, fair, cloudy, rain, storm, snow, fog — or
            // `bow` (a rainbow after a shower) or `bolt` (a storm's lightning at the instant of the frame).
            var sky: String?
            if let tilde = text.firstIndex(of: "~") {
                sky = String(text[text.index(after: tilde)...])
                text = String(text[..<tilde])
            }
            let hold = text.hasSuffix("!")
            if hold { text.removeLast() }
            var seconds = 30.0
            if let plus = text.firstIndex(of: "+") {
                seconds = Double(text[text.index(after: plus)...]) ?? 30
                text = String(text[..<plus])
            }
            let parts = text.split(separator: "@")
            guard parts.count == 2, let yp = Double(parts[0]) else { continue }
            let hm = parts[1].split(separator: ":").compactMap { Int($0) }
            guard hm.count == 2 else { continue }
            let r = CityRig(seed: seed, at: (hm[0], hm[1]), year: yp, hold: hold)
            let kinds: [String: CityWeather.Kind] = ["clear": .clear, "fair": .fair, "cloudy": .cloudy, "rain": .rain,
                                                     "storm": .storm, "snow": .snow, "fog": .fog, "bow": .fair, "bolt": .storm]
            if let sky, let kind = kinds[sky] {
                r.scene.weather.kind = kind
                r.scene.weather.left = 1e9
                if sky == "bolt" { r.scene.weather.length = 200; r.scene.weather.age = 100 }
            }
            r.run(seconds) { _ in if sky == "bow" { r.scene.weather.bowLeft = max(r.scene.weather.bowLeft, 20) } }
            if sky == "bolt" { r.scene.weather.flash = 0.2; r.scene.weather.bolt = 0x5A17_3B29 }
            r.render()
            guard let image = FrameImage.rgb(r.canvas.pixels, size: r.size, scale: 2) else { continue }
            let name = String(format: "y%.3f_%02d%02d_%04d", yp, hm[0], hm[1], Int(seconds)) + (sky.map { "_" + $0 } ?? "") + ".png"
            let url = URL(fileURLWithPath: dir).appendingPathComponent(name)
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}
