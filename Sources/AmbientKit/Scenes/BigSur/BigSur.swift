import Foundation

// SCENE — big-sur: the California coast from a bluff, looking up the shore (VX-1035 plan §6 row N5; her
// words: "the waves washing up on shore video - there could also be a california coast esque one").
//
// STATUS (keep this current in every commit — a fresh agent adopts the branch from here)
// Design: every pixel is an INK (BigSurPalette); the land is painted once as inks + a depth per pixel
//   (BigSurLand) and each frame is one table pass through the hour's colours, then the moving things on
//   top: the sky (BigSurSky), the sea (BigSurSea), the plants (BigSurFlora), the animals (BigSurLife).
//   The scene's own day is 20 minutes, a pure function of accumulated dt (`clock`); tests place the hour
//   with `place(dayPhase:day:)`. Each day draws its own fog, storm, whales and green flash from its index.
// Done: the palette's six keys; the land (three headlands, the bridge, the near cliff, the cove's sand,
//   the waterfall, stacks, arch rock, seal rock, the bluff, the cypress trunk, the post); the sea (swells,
//   bending round rocks, spray, whitecaps, glitter, kelp, the cove's breaking wave + swash + sheen, the
//   eddy's foam, the arch's surge, click rings); the sun, moon and wheeling stars.
//   Weather (BigSurWeather): clouds, the fog bank and its spill over the ridges, rain squalls, the far light.
//   Flora (BigSurFlora): the cypress crown, pampas, poppies, lupine, petals, butterflies. Life (BigSurLife):
//   otter, seals, cormorants, pelicans (one dives), gulls, whale, dolphins, condor, the post's hawk, surfer,
//   ship/sailboat, the bridge's car. Pointer: gulls and pelicans veer, the otter looks up, seals lift their
//   heads; click: water = splash ring (near the otter it dives), cypress = a gust, bluff = petals + butterfly,
//   cliffs = pebbles tumble, sky = the gulls scatter (and at night a shooting star).
// Look: noon blue with swells that stand and fade along their length and wind chop between; the marine
//   layer's bank lying on the water at dawn, billows lit along their tops, swallowing the far points and
//   the bridge, burning off; a storm's dark overcast and rain; the long golden hour and the sun into the
//   sea with its glitter path; dusk with the far light flashing every 7.3 s; moonlit nights, surf glowing.
// The cove's wave: the swell's dark line comes in, breaks from the point and peels along the beach with a
//   fizzing bore of white water, which lingers off the sand while the lace runs up and slides back.
// Record: notes/vx-1035/big-sur-handoff.md (the brief verbatim, the design, the state, what is left).
// Tests: Tests/AmbientKitTests/BigSurTests.swift, 14 pins, all green (the full suite too, but for the
//   engine's DirectorOrderTests pins that list the registered scenes — big-sur joins ambient.json's order,
//   in the water group, and those lists at the merge). Burn-in 57% (bar 60%; the swash's
//   corner and the bridge are the brightest — the test prints when in the day its worst pixels are lit).
// Click storm pin: aClickStormLeavesItWorking (pools: drops 320, rings 16, petals 90, butterflies 6,
//   meteors 4; 6 gulls). Bench at 576×373 ≈ 0.33–0.53 ms/frame, ≈ 0.001 ms/update.

public final class BigSur: AmbientScene {
    public static let name = "big-sur"
    public static let summary = "The California coast from a bluff: swells breaking in a cove, fog burning off, a long golden sunset"
    public static let isColor = true
    public static let group = SceneGroup.water
    public static let title = "Big Sur"

    /// The scene's own day, in seconds.
    static let dayLength = 1200.0

    let size: PixelSize
    let land: BigSurLand
    let sea: BigSurSea
    let sky: BigSurSky
    let weather: BigSurWeather
    let flora: BigSurFlora
    let life: BigSurLife
    let palette = BigSurPalette()
    let lut: UnsafeMutablePointer<UInt32>
    let seed: UInt64
    var rng: SplitMix64

    /// Seconds since the first day began: the whole day and its weather are a function of this.
    private(set) var clock: Double
    /// Seconds the scene has run.
    private(set) var time = 0.0
    var pointer: Vec2?
    /// The hand's stand-in (a monarch by day, a moth by night) trails the pointer.
    private(set) var hand = Vec2.zero
    private(set) var handShown = 0.0
    /// Shooting stars (a click in the night sky): a fixed pool, the oldest making room.
    struct Meteor { var p: Vec2; var v: Vec2; var life: Double }
    static let meteorCap = 4
    private(set) var meteors = [Meteor](repeating: Meteor(p: .zero, v: .zero, life: 0), count: BigSur.meteorCap)
    private var nextMeteor = 0
    /// For the tests: hold the weather still (nil = the day's own).
    var fogOverride: Double?
    var stormOverride: Double?

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        self.seed = seed
        rng = SplitMix64(seed: seed)
        land = BigSurLand(size: size, seed: rng.next())
        sea = BigSurSea(land: land, seed: rng.next())
        sky = BigSurSky(land: land, seed: rng.next())
        weather = BigSurWeather(land: land, seed: rng.next())
        flora = BigSurFlora(land: land, seed: rng.next())
        life = BigSurLife(land: land, sea: sea, seed: rng.next())
        lut = .allocate(capacity: 256); lut.initialize(repeating: 0xFF00_0000, count: 256)
        // It opens somewhere between the fog burning off and the afternoon.
        clock = (Double(rng.int(0, 5)) + rng.range(0.15, 0.5)) * Self.dayLength
        // Warm the sea up so spray is already in the air.
        for _ in 0..<60 { update(dt: 1.0 / 15) }
        time = 0
    }

    deinit { lut.deallocate() }

    // MARK: The clock and the day's weather

    var dayPhase: Double { let p = (clock / Self.dayLength).truncatingRemainder(dividingBy: 1); return p < 0 ? p + 1 : p }
    var dayIndex: Int { Int((clock / Self.dayLength).rounded(.down)) }

    /// Put the scene at an hour of its day (0 midnight-ish dawn … 0.3 midday … 0.63 sunset … 0.85 deep
    /// night), optionally on a given day.
    func place(dayPhase d: Double, day: Int? = nil) {
        clock = (Double(day ?? dayIndex) + d) * Self.dayLength
    }

    func dayRoll(_ n: Int, _ salt: Int) -> Double { BHash.unit(n &* 7919 &+ salt, Int(truncatingIfNeeded: seed >> 8)) }
    func fogStrength(_ n: Int) -> Double { 0.62 + 0.38 * dayRoll(n, 1) }
    func nightFog(_ n: Int) -> Bool { dayRoll(n, 2) < 0.45 }
    func stormDay(_ n: Int) -> Bool { dayRoll(n, 3) < 0.22 }
    func whaleDay(_ n: Int) -> Bool { dayRoll(n, 4) < 0.6 }
    func greenFlashDay(_ n: Int) -> Bool { dayRoll(n, 5) < 0.4 }

    /// The marine layer: on the water every morning, burning off; some nights it comes back.
    var fog: Double {
        if let f = fogOverride { return f }
        let d = dayPhase, n = dayIndex
        let morning = fogStrength(n) * (1 - smoothstep(0.16, 0.255, d))
        let before = fogStrength(n + 1) * smoothstep(0.9, 1.0, d)
        let night = nightFog(n) ? 0.75 * smoothstep(0.78, 0.86, d) : 0
        return max(morning, max(before, night))
    }

    /// A winter storm swell, some afternoons.
    var storm: Double {
        if let s = stormOverride { return s }
        guard stormDay(dayIndex) else { return 0 }
        let d = dayPhase
        return smoothstep(0.29, 0.35, d) * (1 - smoothstep(0.5, 0.56, d))
    }

    var wind: Double {
        let d = dayPhase
        let afternoon = smoothstep(0.36, 0.42, d) * (1 - smoothstep(0.52, 0.6, d))
        return 0.22 + 0.16 * Noise.wander(time * 0.02, seed: seed) + 0.5 * afternoon + 0.5 * storm
    }

    var swellSize: Double { 0.95 + 0.9 * storm + 0.12 * Noise.wander(time * 0.008, seed: seed &+ 3) }

    /// How much of the night the light is in: 0 by day, 1 in full night.
    var night: Double {
        let m = BigSurPalette.mix(at: dayPhase)
        func share(_ key: Int) -> Double { (m.a == key ? Double(1 - m.t) : 0) + (m.b == key ? Double(m.t) : 0) }
        return share(BigSurPalette.night) + 0.55 * share(BigSurPalette.dusk)
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        clock += dt
        sea.update(dt: dt, time: time, size: swellSize, wind: wind)
        sky.update(dt: dt, time: time, wind: wind)
        let w = wind
        weather.update(dt: dt, wind: w)
        flora.update(dt: dt, time: time, wind: w)
        life.update(dt: dt, time: time, pointer: pointer, wind: w)
        for i in 0..<meteors.count where meteors[i].life > 0 {
            meteors[i].life -= dt
            meteors[i].p += meteors[i].v * dt
        }
        if let p = pointer {
            if handShown <= 0 { hand = p }
            hand += (p + Vec2(sin(time * 3.1) * 5, cos(time * 2.3) * 4 - 6) * land.k - hand) * approach(dt, 0.25)
            handShown = min(1, handShown + dt * 4)
        } else {
            handShown = max(0, handShown - dt * 1.5)
            hand += Vec2(14, -22) * (land.k * dt)
        }
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        guard canvas.width == size.width, canvas.height == size.height, let px = canvas.pixels.baseAddress else { return }
        let d = dayPhase
        let m = BigSurPalette.mix(at: d)
        let fog = self.fog, storm = self.storm
        let moonLight = sky.moonlight(dayPhase: d, day: dayIndex)
        palette.fill(lut, a: m.a, b: m.b, t: m.t, fog: Float(fog), storm: Float(storm), moon: Float(moonLight))
        let base = land.base
        for i in 0..<(size.width * size.height) { px[i] = lut[Int(base[i])] }
        let s = BSurf(px: px, base: land.base, depth: land.depth, lut: lut, W: size.width, H: size.height)

        sky.draw(s, time: time, dayPhase: d, day: dayIndex, night: night, fog: fog, storm: storm, greenFlash: greenFlashDay(dayIndex))
        // The glitter path lies under the low sun, or under the moon.
        var glitterX: Double?, glitter = 0.0
        if let sun = sky.sunPosition(dayPhase: d), fog < 0.7 {
            let low = 1 - clamp((Double(land.hz) - sun.y) / (Double(land.hz) * 0.75), 0, 1)
            glitterX = sun.x; glitter = (0.25 + 0.75 * low) * (1 - fog) * (1 - storm)
        } else if let moon = sky.moonPosition(dayPhase: d), moonLight > 0.15 {
            glitterX = moon.x; glitter = 0.5 * moonLight * (1 - fog)
        }
        let night = self.night, w = wind
        for m in meteors where m.life > 0 {
            let dir = m.v.normalized
            for t in 0..<Int(11 * land.k * min(1, m.life * 2.5)) {
                s.putSky(Int(m.p.x - dir.x * Double(t)), Int(m.p.y - dir.y * Double(t)), t < 3 ? BInk.star : BInk.starDim)
            }
        }
        weather.drawClouds(s, storm: storm, fog: fog)
        life.drawFar(s, time: time, night: night, whales: whaleDay(dayIndex), storm: storm)
        weather.drawLighthouse(s, time: time, night: night)
        sea.draw(s, time: time, size: swellSize, wind: w, glitterX: glitterX, glitterStrength: glitter, night: night)
        drawFall(s)
        weather.drawFog(s, fog: fog)
        life.draw(s, time: time, night: night, storm: storm, daylight: night < 0.2)
        flora.draw(s, time: time, wind: w, closed: night > 0.5 || fog > 0.6)
        weather.drawRain(s, time: time, storm: storm)
        if handShown > 0 { BigSurFlora.drawButterfly(s, at: hand, time: time, moth: night > 0.5) }
    }

    /// The creek's waterfall onto the beach, and its run to the sea.
    private func drawFall(_ s: BSurf) {
        let f = land.fall
        let w = max(2, Int(2.5 * land.k))
        let step = Int(time * 26)
        let mistH = max(3, Int(5 * land.k))
        for y in f.top..<(f.bottom - mistH / 2) {
            for dx in 0..<w {
                // White streaks falling down the dark cleft (the gaps show the rock: no pixel stays lit).
                let v = (y * 3 - step + dx * 2) % 7
                if (v + 7) % 7 < 3 { s.put(f.x - w / 2 + dx, y, BInk.fall) }
            }
        }
        // Mist where it lands, thrown wide and thin (so no pixel of the foot is white for long).
        let mistW = max(7.0, 12 * land.k)
        for i in 0..<5 {
            let h = BHash.unit(i, Int(time * 8))
            let g = BHash.unit(i * 5, Int(time * 8) + 2)
            s.put(f.x + Int((h - 0.5) * mistW), f.bottom - Int(g * Double(mistH)), i < 2 ? BInk.fall : BInk.foamShade)
        }
        for (i, c) in land.creek.enumerated() where (i + Int(time * 6)) % 5 == 0 { s.put(Int(c.x), Int(c.y), BInk.sheen) }
    }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) { pointer = Vec2(x, y) }
    public func pointerLeft() { pointer = nil }

    public func pointerClicked(x: Double, y: Double) {
        let xi = clamp(Int(x), 0, size.width - 1), yi = clamp(Int(y), 0, size.height - 1)
        let ink = land.base[yi * size.width + xi]
        let p = Vec2(x, y)
        if flora.hitsCypress(p) {
            flora.shakeCypress()
        } else if land.depth[yi * size.width + xi] == 9 {
            flora.puff(at: p)
        } else if BInk.isWater(ink) {
            if !life.startleOtter(at: p) { sea.splash(at: p) }
        } else {
            life.scatter(from: p)
            if BInk.isSky(ink) {
                if night > 0.4 { // a shooting star
                    meteors[nextMeteor] = Meteor(p: p, v: Vec2(-(70 + rng.range(0, 50)), 38 + rng.range(0, 30)) * land.k, life: 0.9)
                    nextMeteor = (nextMeteor + 1) % Self.meteorCap
                }
            } else {
                flora.tumble(at: p) // pebbles off the cliff
            }
        }
    }
}
