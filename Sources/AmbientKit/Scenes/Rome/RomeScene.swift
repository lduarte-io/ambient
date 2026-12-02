import Foundation

// SCENE `rome` — a memory of living in Rome, by feel rather than landmark.
//
// STATUS (keep this current in every commit; a fresh agent adopts the branch from here)
// DESIGN: three layers and our own window, all pixel art drawn in code. FAR: a banded sky, a hill of
//   umbrella pines and cypress, a distant roofline, bell towers, small domes and one great ribbed dome
//   (RomeSkyline). MIDDLE: a back row of roofs, then palazzi in ochre/sienna/rose/cream with tile roofs,
//   terraces, shutters, shops, a church with a clock and a bell-cote, an ivy wall (RomeBuildings). NEAR:
//   sampietrini, the fountain, a nasone, café tables, a newsstand, a bench, fenced ruins with a broken
//   column (RomePiazza). NEAREST: the ends of our sill with geraniums and basil, a morning espresso
//   (RomeNear). The static town is painted through the hour's light into `backdrop` and repainted only
//   when the light moves a notch (`RomeBackdropKey`); a window repaints its own patch when it changes.
//   The day is RomeDay: 20 minutes, a pure function of accumulated dt (`dayOffset + time`); the seed
//   picks the starting hour. Tests place the hour with `place(hour:)` and the weather with
//   `place(weather:)`. Sizes of 440 rows and up are drawn at half size and doubled (`scale`).
// RECORD: notes/vx-1035/rome-handoff.md §0 (the successor's), then the first implementer's §1–§7.
// VERIFIED (Opus successor, 2026-11-22): release build clean; every RomeTests pin green; all ten
//   stations looked at at 576×373, 245×160 and 864×559; bench 0.16 ms/frame and 0.005 ms/update at
//   576×373 (0.43 at 16×, 0.49 at 864×559); burn-in worst 55–57% (the daylit low sky).
// OWED AT THE MERGE (engine-owned files, not this branch's): `ambient.json` order and
//   DirectorOrderTests (count 17, "rome": .places, committedOrder) name the new scene.
// NEXT, if anyone polishes: the church's relief, the ruins at small sizes, a far tram.

public final class RomeScene: AmbientScene {
    public static let name = "rome"
    public static let summary = "Rome from a first-floor window: domes and pines, ochre walls, a piazza alive through a golden day"
    public static let isColor = true
    public static let group = SceneGroup.places
    public static let title = "Rome"

    let size: PixelSize
    /// 2 when the canvas is large: the scene is drawn at half size and doubled, so its pixels stay chunky.
    let scale: Int
    let layout: RomeLayout
    var rng: SplitMix64
    var time = 0.0
    /// The second of the scene's day at which it began.
    var dayOffset: Double
    var hour = 12.0
    var light = RomeLight.midday
    var gloom = 0.0, haze = 0.0

    // The sun's geometry, in whole pixels, so the cached town repaints only when an edge moves.
    var sunSide = 0, shadowPx = 0, shadowSlope = 2, eavePx = 2
    var groundShadeY = 1 << 20, groundShadeSlope = 0
    var sunTrack = 0.5

    var shutters: [UInt8]
    var windowLit: [Bool]
    /// A clicked window keeps what the click asked for until this time.
    var shutterHold: [Double]
    var shutterWant: [UInt8]
    var windowTick = 0.0
    var shrine: (Int, Int)?

    var vehicles: [RomeVehicle] = []
    var nextVehicle = 3.0
    var walkers: [RomeWalker] = []
    var nextWalker = 1.0
    var waiter = RomeWaiter()
    /// A table someone clicked: the waiter goes there next.
    var waiterCall: Int?
    var windowAct: (window: Int, kind: Int, t0: Double)?
    var nextWindowAct = 12.0
    /// Whoever a click brought to a window, until they go back in.
    var lookers: [(window: Int, until: Double)] = []
    var pigeons: [RomePigeon] = []
    var crumbs: [(x: Double, y: Double, t: Double)] = []
    var ruinCat = RomeCat()
    var nightCat: (x: Double, dir: Double, y: Int)?
    var nextNightCat = 30.0
    /// The cooler months: starlings in the evening instead of swifts, and autumn's low light — the sun's
    /// arc lower, the shadows longer, the golden light coming about an hour sooner.
    let starlingSeason: Bool
    var weather = RomeWeather()
    var raining = 0.0
    var flash = 0.0
    var butterfly: Vec2?
    var butterflyLeaving = 0.0
    /// Coins in the air: from, to, when thrown.
    var coins: [(from: Vec2, to: Vec2, t: Double)] = []

    var pointer: Vec2?
    /// Coins tossed into the fountain: where, and when.
    var rings: [(x: Double, y: Double, t: Double)] = []
    /// Seconds of ringing left.
    var bellRing = 0.0
    var lastBellHour = -1

    let backdrop: ColorCanvas
    let inner: ColorCanvas?
    var backdropKey: RomeBackdropKey?
    /// 1 where the sky shows (the sun, the moon, the stars and the clouds are drawn only there).
    var skyMask: [UInt8]
    var pal = [RGB](repeating: .black, count: 16)
    /// How wet the cobbles are (0 dry … 1 running).
    var rainWet = 0.0

    static let startHours: [Double] = [6.2, 17.2, 9.0, 18.6, 12.0, 19.6, 15.5, 21.0]

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        scale = size.height >= 440 ? 2 : 1
        let innerSize = PixelSize(width: max(40, (size.width + scale - 1) / scale), height: max(40, (size.height + scale - 1) / scale))
        rng = SplitMix64(seed: seed)
        layout = RomeLayout(size: innerSize, rng: &rng)
        dayOffset = RomeDay.seconds(forHour: RomeScene.startHours[Int(seed % 8)])
        shutters = [UInt8](repeating: 2, count: layout.windows.count)
        shutterWant = shutters
        windowLit = [Bool](repeating: false, count: layout.windows.count)
        shutterHold = [Double](repeating: 0, count: layout.windows.count)
        backdrop = ColorCanvas(size: innerSize)
        inner = scale == 1 && innerSize.width == size.width && innerSize.height == size.height ? nil : ColorCanvas(size: innerSize)
        skyMask = [UInt8](repeating: 0, count: innerSize.count)
        starlingSeason = (seed >> 3) % 3 == 1
        weather.left = rng.range(140, 380)
        ruinCat.x = Double(layout.ruinsX + 10)
        readDay()
        buildSkyMask()
        settleWindows()
        makePigeons()
        let home = waiterHome()
        waiter.x = home.x; waiter.y = home.y; waiter.idleX = home.x
        // Begin mid-life: people already about.
        for _ in 0..<crowd() * 2 / 3 { spawnWalker(atEdge: false) }
    }

    /// Tests and renders place the hour of the scene's day (0 ..< 24) here.
    func place(hour h: Double) {
        dayOffset = RomeDay.seconds(forHour: h) - time
        readDay()
        settleWindows()
    }

    // MARK: The day

    func readDay() {
        hour = RomeDay.hour(at: dayOffset + time)
        light = RomeLight.at(hour: hour, gloom: gloom, haze: haze, autumn: starlingSeason)
        let L = layout
        let t = (hour - RomeDay.sunrise) / (RomeDay.sunset - RomeDay.sunrise)
        sunTrack = t
        let up = t > 0.015 && t < 0.985
        let g = Double(L.groundH)
        let extra = max(2, Int(g * 0.22))
        groundShadeSlope = 0
        var k = 1.0
        if up, gloom < 0.5 {
            sunSide = t < 0.5 ? -1 : 1
            let low = starlingSeason ? min(1, abs(cos(.pi * t)) * 0.65 + 0.35) : abs(cos(.pi * t))
            shadowPx = Int((low * Double(L.bayW) * 1.15).rounded())
            shadowSlope = 1 + Int((1 - low) * 3)
            eavePx = 2 + Int(((1 - low) * 3).rounded())
            k = t < 0.5 ? 1 - smoothstep(0.02, 0.27, t) : smoothstep(0.60, 0.99, t)
        } else {
            sunSide = 0; shadowPx = 0; eavePx = 2
            k = up ? (t < 0.5 ? 1 - smoothstep(0.02, 0.27, t) : smoothstep(0.60, 0.99, t)) : 1
        }
        groundShadeSlope = (t < 0.5 ? 1 : -1) * max(1, extra * 16 / max(16, L.W))
        let lo = Double(L.H + extra + 2), hi = Double(L.groundY - 2 - extra)
        groundShadeY = Int((lo + (hi - lo) * k).rounded())
    }

    public func update(dt: Double) {
        time += dt
        updateWeather(dt)
        readDay()
        updateBells(dt)
        updateWindows(dt)
        updateVehicles(dt)
        updatePeople(dt)
        updatePigeons(dt)
        updateCats(dt)
        updateButterfly(dt)
        // A coin that has landed becomes a ring.
        while let c = coins.first, time - c.t > 0.6 {
            coins.removeFirst()
            if rings.count >= 12 { rings.removeFirst() }
            rings.append((c.to.x, c.to.y, time))
        }
        if let r = rings.first, time - r.t > 2.4 { rings.removeFirst() }
    }

    /// The bells mark the hours from seven in the morning to ten at night: the bell swings, the pigeons
    /// go up.
    func updateBells(_ dt: Double) {
        if bellRing > 0 { bellRing -= dt }
        let h = Int(hour.rounded(.down))
        if lastBellHour < 0 { lastBellHour = h }
        if h != lastBellHour {
            lastBellHour = h
            if h >= 7, h <= 22 { ringBell() }
        }
    }

    func ringBell() {
        bellRing = 3.6
        flushPigeons()
    }

    // MARK: Windows

    /// What window `i` should be doing at this hour: its shutters (0 closed, 2 open) and its lamp.
    func windowPlan(_ i: Int) -> (shutter: UInt8, lit: Bool) {
        let s = layout.windows[i].seed
        let h = hour
        let openAt = 6.2 + Double(RomeHash.unit(s, 1)) * 2.3
        let rests = RomeHash.unit(s, 2) < 0.62
        let restFrom = 12.9 + Double(RomeHash.unit(s, 3)), restTo = 15.6 + Double(RomeHash.unit(s, 4)) * 1.2
        let closeAt = 21.2 + Double(RomeHash.unit(s, 5)) * 2.4
        let open = h >= openAt && h < closeAt && !(rests && h >= restFrom && h < restTo) && !(gloom > 0.6 && RomeHash.unit(s, 8) < 0.5)
        var litNow = false
        if light.windows > 0.01 {
            let period = 70 + Double(RomeHash.unit(s, 6)) * 90
            let cycle = ((time + dayOffset) / period + Double(RomeHash.unit(s, 7))).rounded(.down)
            litNow = RomeHash.unit(s, UInt32(truncatingIfNeeded: Int(cycle)) &+ 50) < light.windows * 0.85
        }
        return (open ? 2 : 0, litNow)
    }

    /// Every window straight to where its plan has it (at the start, and when a test moves the hour).
    func settleWindows() {
        for i in layout.windows.indices {
            let p = windowPlan(i)
            shutters[i] = p.shutter
            shutterWant[i] = p.shutter
            windowLit[i] = p.lit
            shutterHold[i] = 0
        }
        backdropKey = nil
    }

    func updateWindows(_ dt: Double) {
        windowTick += dt
        guard windowTick >= 0.22 else { return }
        windowTick = 0
        for i in layout.windows.indices {
            let p = windowPlan(i)
            if shutterHold[i] <= time { shutterWant[i] = p.shutter }
            var changed = false
            if shutters[i] != shutterWant[i] {
                shutters[i] = shutters[i] < shutterWant[i] ? shutters[i] + 1 : shutters[i] - 1
                changed = true
            }
            if windowLit[i] != p.lit { windowLit[i] = p.lit; changed = true }
            if changed, backdropKey != nil { paintWindow(backdrop, i) }
        }
    }

    // MARK: The cached town

    func paintTown(_ c: ColorCanvas, sky: Bool) {
        if sky { paintSky(c) }
        paintFar(c)
        paintBackRow(c)
        paintFrontRow(c)
        paintGround(c)
        paintFurniture(c)
    }

    func buildSkyMask() {
        let sentinel = RGB(255, 0, 255)
        backdrop.clear(sentinel)
        paintTown(backdrop, sky: false)
        for i in 0..<skyMask.count { skyMask[i] = backdrop.pixels[i] == sentinel.packed ? 1 : 0 }
        backdropKey = nil
    }

    func ensureBackdrop() {
        let key = RomeBackdropKey(light: light, sunSide: sunSide, shadowPx: shadowPx, shadowSlope: shadowSlope, eavePx: eavePx,
                                  groundShadeY: groundShadeY, groundShadeSlope: groundShadeSlope)
        guard key != backdropKey else { return }
        paintTown(backdrop, sky: true)
        backdropKey = key
    }

    // MARK: Draw

    public func draw(into c: ColorCanvas) {
        let t = inner ?? c
        ensureBackdrop()
        t.pixels.baseAddress!.update(from: backdrop.pixels.baseAddress!, count: min(t.size.count, backdrop.size.count))
        drawSky(t)
        drawClouds(t)
        drawBirds(t)
        drawTownLife(t)
        drawLaundry(t)
        drawWindowPeople(t)
        // Behind the fountain and the tables: whoever walks by the houses, the children at the wall.
        drawRegulars(t, front: false)
        for w in walkers where w.band == 0 { drawWalker(t, w) }
        paintTables(t)
        drawSeated(t)
        drawTrattoria(t)
        if waiter.y < Double(layout.fountainY) { drawWaiter(t) }
        for w in walkers where w.band == 2 { drawWalker(t, w) }
        paintFountain(t)
        drawFountain(t)
        drawCats(t)
        drawRegulars(t, front: true)
        drawPigeons(t, flying: false)
        for w in walkers where w.band == 1 { drawWalker(t, w) }
        drawVehicles(t)
        drawLamps(t)
        drawCoins(t)
        drawPigeons(t, flying: true)
        drawSill(t)
        drawWeather(t)
        drawPointer(t)
        if let inner {
            // Doubled up to the canvas.
            let iw = inner.width, ih = inner.height
            for y in 0..<c.height {
                let sy = min(ih - 1, y / scale) * iw, row = y * c.width
                for x in 0..<c.width { c.pixels[row + x] = inner.pixels[sy + min(iw - 1, x / scale)] }
            }
        }
    }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointer = Vec2(x / Double(scale), y / Double(scale))
    }

    public func pointerLeft() { pointer = nil }

    /// A click: a coin into the fountain, a window's shutters, the pigeons up, the waiter to a table, the
    /// bell; anywhere else on the cobbles, a crumb the pigeons come to.
    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let L = layout
        let p = Vec2(x / Double(scale), y / Double(scale))
        let px = Int(p.x.rounded(.down)), py = Int(p.y.rounded(.down))
        // The fountain: its pool, its stem and bowl.
        let fx = Double(L.fountainX), fy = Double(L.fountainY), rx = Double(L.fountainRX), ry = Double(L.fountainRY)
        let ex = (p.x - fx) / (rx + 2), ey = (p.y - fy) / (ry + 3)
        let onStem = abs(p.x - fx) < rx * 0.5 && p.y < fy && p.y > fy - rx * 0.5 - 12
        if ex * ex + ey * ey <= 1 || onStem {
            // The coin lands in the water, wherever on the fountain the click fell.
            var tx = p.x, ty = onStem ? fy + ry * 0.4 : p.y
            let k = ((tx - fx) / (rx - 4)) * ((tx - fx) / (rx - 4)) + ((ty - fy) / max(1, ry - 2)) * ((ty - fy) / max(1, ry - 2))
            if k > 1 { let s = 1 / k.squareRoot(); tx = fx + (tx - fx) * s; ty = fy + (ty - fy) * s }
            if coins.count >= 8 { coins.removeFirst() }
            coins.append((Vec2(p.x + (p.x < fx ? -14 : 14), min(Double(L.H - 2), fy + ry + 18)), Vec2(tx, ty), time))
            return
        }
        // The bell: the bell-cote, the pediment, the clock.
        let cb = L.front[L.church]
        if px >= cb.x, px < cb.x + cb.w, py < cb.roofY + L.floorH * 2, py >= L.bellY - 10 {
            ringBell()
            return
        }
        // A window: its shutters, and someone looks out.
        for (i, w) in L.windows.enumerated() {
            let sw = max(2, w.w / 2 + 1)
            if px >= w.x - 1 - sw, px <= w.x + w.w + sw, py >= w.y - 2, py <= w.y + w.h + 2 {
                let opening = shutterWant[i] == 0
                shutterWant[i] = opening ? 2 : 0
                shutterHold[i] = time + 40
                lookers.removeAll { $0.window == i }
                if opening {
                    if lookers.count >= 6 { lookers.removeFirst() }
                    lookers.append((i, time + 7))
                }
                return
            }
        }
        // A café table: the waiter comes.
        for (k, t) in L.tables.enumerated() where px >= t.x - 5 && px <= t.x + 17 && py >= t.y - 22 && py <= t.y + 3 {
            waiterCall = k
            return
        }
        // The pigeons.
        if pigeons.contains(where: { $0.state == 0 && abs($0.x - p.x) < 14 && abs($0.y - p.y) < 10 }) {
            flushPigeons(from: p)
            return
        }
        // The cobbles: a crumb.
        if py > L.groundY + 3 {
            if crumbs.count >= 6 { crumbs.removeFirst() }
            crumbs.append((p.x, p.y, time))
        }
    }
}

struct RomeBackdropKey: Equatable {
    var light: RomeLight
    var sunSide: Int, shadowPx: Int, shadowSlope: Int, eavePx: Int
    var groundShadeY: Int, groundShadeSlope: Int
}
