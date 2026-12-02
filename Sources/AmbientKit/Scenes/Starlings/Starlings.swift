import Foundation

// STATUS (VX-1035, N6 — keep this current in every commit, so a fresh agent can adopt the branch cold)
// DESIGN  The murmuration in colour over a wetland whose day passes in 20 minutes (`dayLength`), a pure
//         function of accumulated dt (`clock`). THE FLOCK IS THE 1-BIT SCENE'S: `sim` is a whole
//         `Murmuration` built from the same seed, stepped by `stepFlock` (its own `update`, call for call,
//         less the 1-bit sky's repaint). Nothing in Scenes/Murmuration is edited; copied: the hawk's
//         outline and Plumage's per-bird pixel rules (StarlingsFlock.swift, repainted in colour). This
//         scene only (a) directs the sim's mood by the hour through `sim.moodLeft` (`direct`), and
//         (b) paints: birds over the sky, their mirror in the water, the peregrine at the pointer.
//         By day the flock is away: its seven parties (slices of the body) are painted sliding in from
//         every side in the late afternoon and away after dawn (`partyDX/DY`), never moved in the sim.
// FILES   Starlings.swift (this: clock, direction, weather, the backdrop cache, draw order) ·
//         StarlingsPalette (16 inks × 11 moments) · StarlingsSky (bands, clouds, sun, moon, stars, the
//         Milky Way; twinkles and shooting stars) · StarlingsLand (the material map, mirror rows, reeds,
//         trees, posts) · StarlingsWater (the mirror, ripples, mist, swaying reeds) · StarlingsFlock
//         (birds, reflections, the hawk) · StarlingsLife (other life).
// DAY     phase 0 first light · .045 the roost erupts · .085 sunrise · .105–.19 parties leave ·
//         .19–.42 day (other life in charge) · .425–.52 parties arrive · .54–.61 sunset · .69 the
//         funnel into the reeds · .75–1 night. The scene opens at .47 (the parties arriving, gold light).
//         Tests place the hour with `init(size:seed:phase:)` and `setPhase`; `forcedWeather` the weather.
// LIFE    StarlingsLife: ducks, a swan, a heron, a deer, a harrier, day parties, dragonflies; bats, an
//         owl and a fox by night; rings on the water. A click: sim.pointerClicked (the roost up, the
//         flock burst) + life.startle (everything off the water, a ring where it landed).
// WEATHER `weather`: by the day's number — clear (always the first day), windy, an overcast with rain
//         rings, a fog morning. Clear nights clear further; the moon waxes and wanes night by night.
// PERF    The backdrop (sky, hills, reeds) is a cache: a sixteenth of its rows repainted a frame at 1x
//         (more at higher speeds, all of it from 16x), and the patch round the sun and moon; the water
//         is row copies from the tinted sky cache.
// STATE   2026-11-22, the successor (Opus): builds without warnings; StarlingsTests green (11 pins);
//         burn-in 53%; looked at every hour, every weather, 245x160 and 864x559, and a day at 16x.
//         The record is notes/vx-1035/starlings-handoff.md.
// NOT BUILT  wind flattening the flock's shapes (it would mean touching the sim, or painting birds away
//         from where the hawk acts on them); the hawk's mirror in the water.

public final class Starlings: AmbientScene {
    public static let name = "starlings"
    public static let summary = "Starlings over a wetland through a whole day: the roost lifts at dawn, the great murmuration folds in the dusk sky and its mirror; the pointer is a peregrine"
    public static let isColor = true
    public static let group = SceneGroup.places
    public static let title = "Starlings at dusk"

    /// The scene's own day, in seconds of accumulated `dt`.
    static let dayLength = 1200.0
    static let openingPhase = 0.47
    static let parties = 7

    let size: PixelSize
    let W: Int, H: Int
    let w: Double, h: Double
    let unit: Double

    /// The 1-bit scene itself, same seed: its flock, guide and hawk are this scene's.
    let sim: Murmuration
    /// When false the day does not direct the flock and no party is away: the sim runs exactly as the
    /// 1-bit scene does (the shared-motion pin).
    var directs = true

    var rng: SplitMix64
    var time = 0.0
    /// Seconds since the first light of the first day.
    var clock: Double
    var lastPhase: Double
    /// Seconds a startled roost may stay up when the hour wants it down.
    var stir = 0.0

    let palette = StarlingsPalette()
    let land: StarlingsLand
    let sky: StarlingsSky
    let life: StarlingsLife
    /// The backdrop cache (sky, hills, reeds) and the same sky tinted for the mirror.
    let bg: UnsafeMutablePointer<UInt32>
    let mirror: UnsafeMutablePointer<UInt32>
    var fresh = false
    var cursor = 0
    /// `clock` at the last draw: how far the hour moved since decides how much of the backdrop to refresh.
    var lastDrawClock = 0.0
    var landInk = [UInt32](repeating: 0, count: StarlingsLand.M.count)
    var rowDX: [Int]

    /// Wind, −1…1 (signed: which way the reeds lean and the clouds go), and how grey the day is.
    var wind = 0.2
    var gloom: Float = 0
    var fog = 0.0
    var rain = 0.0
    var rainLeft = 0.0
    let windSeed: UInt64
    /// Tests and looks: 0 clear, 1 windy, 2 grey with rain, 3 a fog morning, whatever the day.
    var forcedWeather: Int?
    /// The texture the mist's patches are cut from.
    let mistNoise: TileNoise
    /// A shooting star: how long it has flown, how long it lives, where from, which way.
    var meteorAge = 99.0, meteorLife = 1.0, meteorWait = 20.0
    var meteorFrom = Vec2.zero, meteorDir = Vec2(0, 1)

    /// Which party each bird flies with (a slice of the body, head to tail), and each party's turn.
    let party: [UInt8]
    let partyOrder: [Int]
    let partyDir: [Vec2]
    var partyDX = [Double](repeating: 0, count: Starlings.parties)
    var partyDY = [Double](repeating: 0, count: Starlings.parties)
    var partyShown = [Bool](repeating: true, count: Starlings.parties)

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, phase: Starlings.openingPhase)
    }

    init(size: PixelSize, seed: UInt64, phase: Double) {
        self.size = size
        W = size.width
        H = size.height
        w = Double(size.width)
        h = Double(size.height)
        unit = h / 280
        sim = Murmuration(size: size, seed: seed)
        var r = SplitMix64(seed: seed ^ 0x57A2_11E5_0D05_C0DE)
        land = StarlingsLand(size: size, unit: unit, seed: r.next())
        sky = StarlingsSky(width: size.width, rows: land.waterY, unit: unit, seed: r.next())
        windSeed = r.next()
        mistNoise = TileNoise(size: 128, period: 8, seed: windSeed &+ 77)
        life = StarlingsLife(size: size, unit: unit, land: land, seed: r.next())
        bg = .allocate(capacity: size.count)
        bg.initialize(repeating: 0xFF00_0000, count: size.count)
        mirror = .allocate(capacity: size.count)
        mirror.initialize(repeating: 0xFF00_0000, count: size.count)
        rowDX = [Int](repeating: 0, count: size.height)
        clock = phase * Starlings.dayLength
        lastPhase = phase

        let n = sim.flock.count
        var p = [UInt8](repeating: 0, count: n)
        for i in 0..<n { p[i] = UInt8(min(Starlings.parties - 1, Int(sim.flock.lag[i] * Double(Starlings.parties)))) }
        party = p
        var order = Array(0..<Starlings.parties)
        for k in stride(from: order.count - 1, to: 0, by: -1) { order.swapAt(k, r.int(0, k)) }
        partyOrder = order
        let angles = [3.3, -0.2, -2.5, -0.6, 2.95, 0.25, -2.0]
        partyDir = angles.map { Vec2.angle($0 + r.range(-0.12, 0.12)) }
        rng = r
        sky.drift = r.range(0, 4000)
    }

    deinit {
        bg.deallocate()
        mirror.deallocate()
    }

    /// Where in the day: 0 first light … 1.
    var phase: Double {
        let d = clock / Starlings.dayLength
        return d - d.rounded(.down)
    }

    /// Places the time of day (tests and renders), and lets the flock catch up with the hour.
    func setPhase(_ p: Double) {
        let day = (clock / Starlings.dayLength).rounded(.down)
        clock = (day + clamp(p, 0, 0.9999)) * Starlings.dayLength
        lastPhase = phase
        fresh = false
        // Up to a minute and a half for the roost to lift or come down, with the clock held.
        for _ in 0..<(12 * 90) {
            let aloft = wantsAloft(phase)
            if aloft ? (sim.mood == .aloft && sim.aloftCount > sim.flock.count * 9 / 10) : sim.mood == .perched { break }
            direct(1.0 / 12, phase)
            stepFlock(1.0 / 12)
        }
    }

    // MARK: Pointer

    public func pointerMoved(x: Double, y: Double) {
        sim.pointerMoved(x: x, y: y)
    }

    public func pointerLeft() {
        sim.pointerLeft()
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        sim.pointerClicked(x: x, y: y)
        stir = 26
        let cx = clamp(Int(x), 0, W - 1), cy = clamp(Int(y), 0, H - 1)
        life.startle(x: x, y: y, onWater: land.mat[cy * W + cx] == StarlingsLand.M.water)
    }

    // MARK: Update

    public func update(dt: Double) {
        guard dt > 0, dt.isFinite else { return }
        time += dt
        clock += dt
        let p = phase
        weather(dt, p)
        sky.drift += dt * (1.2 + 5 * wind) * unit
        life.update(dt: dt, phase: p, land: land, wind: wind)
        updateMeteor(dt, p)
        if directs { direct(dt, p) }
        lastPhase = p
        stepFlock(dt)
    }

    /// One step of the 1-bit scene's own simulation: its `update(dt:)`, call for call, but for the
    /// repaint of its 1-bit sky, which this scene never shows (it is a large share of that scene's
    /// update, and at 16x the update runs twenty times a frame). The pin
    /// `theFlockFliesAsTheOneBitScenesDoes` holds this, bird for bird, to a bare `Murmuration` stepped
    /// by its own `update`: if that ever changes, the pin goes red here.
    func stepFlock(_ dt: Double) {
        guard dt > 0, dt.isFinite else { return }
        let m = sim
        m.time += dt
        m.moodTime += dt
        m.wires.update(dt: dt, time: m.time)
        m.updateMood(dt)
        m.flyGuide(dt, at: m.time)
        m.hawk.update(dt: dt, unit: m.unit, bounds: Vec2(m.w, m.h), quarry: m.centre)
        m.sinceSteer += dt
        if m.sinceSteer >= 0.04 {
            m.steer(min(m.sinceSteer, 0.2))
            m.sinceSteer = 0
        }
        m.integrate(dt)
    }

    /// Whether the hour wants the flock in the air: from the dawn eruption until the parties have gone,
    /// and from the afternoon's arrivals until the funnel into the reeds.
    func wantsAloft(_ p: Double) -> Bool {
        (p >= 0.045 && p < 0.195) || (p >= 0.415 && p < 0.69)
    }

    /// The day's hand on the flock: only ever the sim's own clock for its mood (`moodLeft`) — it lifts,
    /// flies, comes down and sits by its own rules, when the hour says.
    func direct(_ dt: Double, _ p: Double) {
        stir = max(0, stir - dt)
        if wantsAloft(p) {
            switch sim.mood {
            case .aloft: sim.moodLeft = max(sim.moodLeft, 20)
            case .perched:
                if p >= 0.045, p < 0.075 {
                    // Dawn: the roost erupts from the reeds in three waves, rolling from one end.
                    sim.startle(originX: rng.chance(0.5) ? 0.08 * w : 0.92 * w, waveSpeed: 80 * unit)
                    let f = sim.flock
                    for i in 0..<f.count where f.state[i] == Flock.waiting { f.timer[i] += Double(i % 3) * 2.8 }
                    sim.moodLeft = 120
                } else {
                    sim.moodLeft = min(sim.moodLeft, 0.4)
                }
            case .settling: break
            }
        } else {
            switch sim.mood {
            case .aloft: sim.moodLeft = min(sim.moodLeft, max(2, stir))
            case .perched: sim.moodLeft = max(sim.moodLeft, 30)
            case .settling: break
            }
            // No wild hawk comes for a flock that is not there.
            sim.nextHunt = max(sim.nextHunt, 40)
        }
    }

    /// How much of party `k` is here, 0 away … 1 in the flock.
    func partyPresence(_ k: Int, _ p: Double) -> Double {
        guard directs else { return 1 }
        let turn = Double(partyOrder[k]) / Double(Starlings.parties)
        if p < 0.105 || p >= 0.52 { return 1 }
        if p < 0.2 {
            let s = 0.105 + 0.05 * turn
            return 1 - smoothstep(s, s + 0.034, p)
        }
        if p >= 0.425 {
            let s = 0.428 + 0.052 * turn
            return smoothstep(s, s + 0.036, p)
        }
        return 0
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        guard canvas.width == W, canvas.height == H, let out = canvas.pixels.baseAddress else { return }
        let p = phase
        palette.set(phase: p, gloom: gloom)
        // The moon waxes and wanes from one night to the next (a night belongs to the evening it began).
        let evening = Int((clock / Starlings.dayLength - 0.3).rounded(.down))
        let lunar = Double(((evening + 3) % 8 + 8) % 8)
        sky.moonPhase = 1 - abs(lunar - 4) / 4 * 0.85
        sky.prepare(palette: palette, phase: p, time: clock)
        refreshBackdrop()
        out.update(from: bg, count: W * H)
        drawNightSky(into: out)
        drawWater(into: out)
        drawWaterLife(into: out, phase: p)
        drawMist(into: out)
        drawHeads(into: out)
        drawAirLife(into: out, phase: p)
        for k in 0..<Starlings.parties {
            let away = 1 - partyPresence(k, p)
            partyShown[k] = away < 0.999
            partyDX[k] = partyDir[k].x * away * 1.45 * w
            partyDY[k] = partyDir[k].y * away * 1.45 * w
        }
        paintFlock(into: out)
        paintHawk(into: canvas)
        drawStems(into: out)
        drawDragonflies(into: out, phase: p)
        drawRain(into: out)
    }

    /// The day's weather, picked by the day: most days clear and still; some windy (the reeds bend, the
    /// flock's shapes are flattened by nothing here — the sim is not touched — but the clouds race), some
    /// grey with rain rings on the pools, some with a fog morning. It eases in and out with the hours.
    func weather(_ dt: Double, _ p: Double) {
        let day = Int((clock / Starlings.dayLength).rounded(.down))
        let roll = Double(starlingHash(day, Int(truncatingIfNeeded: windSeed)) & 0xFFFF) / 65536
        // The first day is always the clear, flaming one.
        let kind = forcedWeather ?? (day == 0 ? 0 : (roll < 0.45 ? 0 : (roll < 0.63 ? 1 : (roll < 0.83 ? 2 : 3))))
        let gust = Noise.wander(clock * 0.011, seed: windSeed)
        let wantWind = (kind == 1 ? 0.75 : 0.22) + (kind == 1 ? 0.25 : 0.4) * gust
        // Clear nights clear further, so the stars and the Milky Way have the sky.
        let night = p >= 0.5 ? smoothstep(0.69, 0.79, p) : 1 - smoothstep(0.0, 0.05, p)
        let wantCover = kind == 2 ? 1.22 : (kind == 1 ? 0.55 : 0.34 + 0.12 * Noise.wander(clock * 0.004, seed: windSeed &+ 3)) * (1 - 0.5 * night)
        // A grey day is grey from mid-morning to the edge of night; fog lies from dawn into the morning.
        let grey = kind == 2 ? smoothstep(0.1, 0.2, p) * (1 - smoothstep(0.7, 0.78, p)) : 0
        let foggy = kind == 3 ? smoothstep(0.0, 0.03, p) * (1 - smoothstep(0.16, 0.24, p)) : 0
        let k = approach(dt, 20)
        wind += (wantWind - wind) * k
        sky.cover += (wantCover - sky.cover) * k
        gloom += (Float(grey) - gloom) * Float(k)
        fog += (foggy - fog) * k
        rain = kind == 2 ? smoothstep(0.35, 0.5, Noise.smooth(clock * 0.012, seed: windSeed &+ 9)) * grey : 0
        if rain > 0.05 {
            // Rain rings on the pools.
            rainLeft -= dt
            while rainLeft <= 0 {
                rainLeft += 0.12 / rain
                let x = rng.range(0, w), y = rng.range(Double(land.waterY) + 2, h - 1)
                if land.mat[Int(y) * W + clamp(Int(x), 0, W - 1)] == StarlingsLand.M.water { life.ring(x: x, y: y) }
            }
        }
    }

    /// Rain: short slanting strokes, when it rains.
    func drawRain(into out: UnsafeMutablePointer<UInt32>) {
        guard rain > 0.05 else { return }
        let ink = palette[.mist].mixed(palette[.horizon], 0.5).packed
        let n = Int(rain * Double(W) * 0.5)
        let fall = time * 190 * unit
        for k in 0..<n {
            let hsh = starlingHash(k, 517)
            let x0 = Int(hsh & 0xFFFF) * W / 65536
            let y0 = (Int((hsh >> 16) & 0xFFFF) * H / 65536 + Int(fall * (0.8 + Double(k & 7) * 0.05))) % H
            for j in 0..<4 {
                let x = x0 - Int(Double(j) * (0.4 + wind)), y = y0 + j
                guard x >= 0, x < W, y < H else { continue }
                out[y * W + x] = starlingMix(out[y * W + x], ink, 90)
            }
        }
    }

    /// Repaints part of the backdrop cache: every row the first time, then a sixteenth of the rows a
    /// frame (interleaved, so there is no scan line to see) and the patch round the sun and the moon.
    func refreshBackdrop() {
        let M = StarlingsLand.M.self
        landInk[Int(M.hillFar)] = palette[.hillFar].packed
        landInk[Int(M.hillNear)] = palette[.hillNear].packed
        landInk[Int(M.tower)] = palette[.hillNear].mixed(.black, 0.25).packed
        landInk[Int(M.window)] = palette[.hillNear].mixed(RGB(hex: 0xFFC860), palette.lamp).packed
        landInk[Int(M.reedDark)] = palette[.reedDark].packed
        landInk[Int(M.reedMid)] = palette[.reedMid].packed
        landInk[Int(M.reedLight)] = palette[.reedLight].packed
        landInk[Int(M.mud)] = palette[.reedDark].mixed(.black, 0.4).packed
        landInk[Int(M.tree)] = palette[.reedDark].mixed(.black, 0.3).packed
        landInk[Int(M.post)] = palette[.reedDark].mixed(.black, 0.2).packed
        let lag = clock - lastDrawClock
        lastDrawClock = clock
        if !fresh || lag < 0 {
            for y in 0..<H { refreshRow(y, 0, W) }
            fresh = true
            return
        }
        // At a high speed the hour moves on a long way between frames: more of the rows are refreshed
        // each frame, so no two neighbouring rows show hours (or clouds) far apart.
        let stride = lag < 0.15 ? 16 : (lag < 0.3 ? 8 : (lag < 0.6 ? 4 : (lag < 1.2 ? 2 : 1)))
        cursor = (cursor + 1) % stride
        var y = cursor
        while y < H {
            refreshRow(y, 0, W)
            y += stride
        }
        if sky.sunShown { refreshPatch(sky.sun, sky.sunR + 3 * unit) }
        if sky.moonShown { refreshPatch(sky.moon, sky.moonR + 3 * unit) }
    }

    private func refreshPatch(_ c: Vec2, _ r: Double) {
        let x0 = max(0, ifloor(c.x - r)), x1 = min(W, ifloor(c.x + r) + 1)
        guard x0 < x1 else { return }
        for y in max(0, ifloor(c.y - r))..<max(0, min(land.waterY, ifloor(c.y + r) + 1)) { refreshRow(y, x0, x1) }
    }

    private func refreshRow(_ y: Int, _ x0: Int, _ x1: Int) {
        let row = bg + y * W
        let mat = land.mat + y * W
        if y < land.waterY {
            sky.paintRow(y, x0, x1, into: row)
            let mir = mirror + y * W
            let water = palette[.water].packed
            let t = UInt32(palette.waterMix * 256)
            for x in x0..<x1 {
                var c = row[x]
                let m = Int(mat[x])
                if m > 1 { c = landInk[m]; row[x] = c }
                mir[x] = starlingMix(c, water, t)
            }
        } else {
            for x in x0..<x1 {
                let m = Int(mat[x])
                if m > 1 { row[x] = landInk[m] }
            }
        }
    }
}
