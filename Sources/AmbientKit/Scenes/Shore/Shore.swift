import Foundation

// STATUS (VX-1035 unit S5, the rework; keep this block current in every commit)
//   DESIGN  The waves are the scene. ShoreSea: waves are objects (a front per column) that come in SETS
//           (3–5 building to a biggest, then a lull of small ones), each at its own angle, each PEELING
//           (`brk`: it breaks first at one end); a swell is a light back + a dark face that grow as it
//           shoals, its crest feathers white, it breaks into a THICK band of white water (the foam field,
//           which fades to lace), runs up the sand as a sheet with a white lacy front, stops, drains in
//           threads, and leaves glassy sand (the `sheen` ink: the sky's reflection, bright for a second or
//           two) that goes dark-wet, damp, dry. The bed has a bar with a gap, a channel and rolling
//           contours; caustic webs in the shallows. ShoreLife: sandpipers, crab, wrack, a shoal of fish,
//           kelp, small crisp gull sprites with matching shadows (some land), splash rings, footprints, a
//           sandcastle somebody builds for the tide. Shore.swift: the clock's light, weather (wind's
//           whitecaps, rain's dimples; cloud only greys the palette — the cloud SHADOWS are gone), the hand.
//   DONE    (first implementer) all of the above. (Successor, adopting) merged main (the engine's second
//           edition; `group` is .water); the break now SPREADS along the crest and a bore runs only a
//           little ahead of a swell, so no column steps out of line (the old picture had vertical walls in
//           the white water and the sheets); along-beach shapes use a Catmull-Rom noise (`ShoreSea.along`)
//           and the swash's lobes are scallops with seaward cusps (the drying sand had trapezoid
//           "mountains"); the swash is coloured as one sheet to its edge (no column bands); the white water
//           fades through a raft-and-patch `froth` texture (it was a chicken-wire net); weed BEDS (dithered
//           blots with fronds) instead of loose sprigs; a WRACK LINE carried up by the sheets; a crab
//           sprite; no array built per frame; the clock read once per frame at any speed.
//           Pins: `noColumnStepsOutOfLine` (red on 95355c8), `aClickStormLeavesItAnswering` (noon and
//           night), the wrack line in `leftAloneTheShoreLives`. Bench 0.85 ms/frame, 0.11 ms/update.
//   STATE   CLOSED by the successor; the record is `notes/vx-1035/shore-handoff.md` (its first section).
//   NEXT    (optional) the caustic web's scale at the smallest pane sizes; whitecaps judged up close;
//           the live look on the real screen.
//
// SCENE — waves on a shore, in colour pixel art (plan §6 row 16; reworked as VX-1035's S5).
//
// Seen from above at a slant: deep water at the top, the turquoise shallows over a sandbar with the rippled
// sand showing through, the swash zone, and wet and dry sand at the bottom of the frame. Sets of waves roll
// in, steepen, feather and break from one end; the white water tumbles in and runs up the beach as a sheet
// with a lacy front — every one to its own height — stops, and drains back in threads, leaving the sand
// glassy for a moment, then dark, drying pale over a minute (ShoreSea.swift). The tide creeps in and out
// over about half an hour. Sandpipers chase each draining sheet and flee each new one; a crab sidles and
// digs in; gulls cross over their shadows and now and then one lands; a shoal of fish moves over the sandy
// bottom; the sea leaves shells, weed and pebbles and takes them back (ShoreLife.swift).
//
// The light follows the real time of day (`AmbientEnvironment.now`): a pale dawn, noon with the sun's
// glitter on the water, a gold evening with long shadows, a deep-blue moonlit night where the foam glows
// with phosphorescence and the moon lays a path of silver. Weather comes and goes: an onshore wind with
// whitecaps, light rain dimpling the water and the wet sand under a greyer light.
//
// The hand: the pointer is a gull, gliding after it over its shadow (circling a still one); the sandpipers
// scatter from it and the shoal darts away. A click on the sand leaves a footprint the next wave to reach
// it washes away; a click on the water is the gull diving — a splash and a spreading ring.
//
// Painting is indexed (ShoreInk.swift): one byte frame of inks, turned into the moment's palette at the end.

public final class ShoreScene: AmbientScene {
    public static let name = "shore"
    public static let summary = "Sets of waves breaking and running up a beach at the real time of day: sandpipers, a crab, gulls; the pointer is a gull, a click leaves a footprint or a splash"
    public static let isColor = true
    public static let group = SceneGroup.water

    let size: PixelSize
    let environment: AmbientEnvironment
    let timeZone: TimeZone
    let unit: Double
    var rng: SplitMix64
    var time = 0.0
    let sea: ShoreSea
    let life: ShoreLife
    let frame: ShoreFrame
    let skySeed: UInt64
    private(set) var clock = ShoreClock()

    // The light of the moment.
    private(set) var daylight = 1.0
    private(set) var moon = 0.0
    private(set) var shadow: Vec2?
    /// Overcast, 0 clear … 1: it greys the light (there are no cloud shadows on the picture).
    var cloudCover = 0.0
    /// An onshore wind (whitecaps out on the deep water) and light rain, each 0 … 1.
    private(set) var wind = 0.0
    private(set) var rain = 0.0
    /// Tests may hold the weather.
    var forcedCloud: Double?
    var forcedWind: Double?
    var forcedRain: Double?

    // The hand.
    var hand: Vec2?
    var sinceMove = 1e6
    var handLeft = true

    // The palette as it stands.
    let lut: UnsafeMutablePointer<UInt32>
    private(set) var palette: [RGB] = []

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, environment: .shared, timeZone: .current)
    }

    /// A test hands in its own clock and time zone, so nothing it sees depends on the machine or another
    /// test.
    init(size: PixelSize, seed: UInt64, environment: AmbientEnvironment, timeZone: TimeZone) {
        self.size = size
        self.environment = environment
        self.timeZone = timeZone
        unit = Double(size.height) / 373
        rng = SplitMix64(seed: seed)
        sea = ShoreSea(width: size.width, height: size.height, seed: rng.next())
        frame = ShoreFrame(width: size.width, height: size.height)
        skySeed = rng.next()
        lut = .allocate(capacity: 256)
        lut.initialize(repeating: 0xFF00_0000, count: 256)
        palette.reserveCapacity(ShoreInk.count)
        // A little while in, so the first frame already has waves on the way and sheets on the sand.
        var warm = SplitMix64(seed: rng.next())
        for _ in 0..<260 { sea.update(dt: 0.1, rng: &warm) }
        life = ShoreLife(width: size.width, height: size.height, unit: unit, seed: rng.next(), sea: sea)
        readClock()
    }

    deinit { lut.deallocate() }

    // MARK: The light

    /// The wall-clock instant the light was last worked out for: at a high speed `update` runs many times a
    /// frame while the host moves the clock once, so the light is worked out once a frame, not per call.
    private var clockReadAt = Double.nan
    /// The zone's offsets, looked up at most once a minute of the scenes' clock.
    private var zoneAt = Double.nan
    private var zoneGMT = 0
    private var zoneDST: TimeInterval = 0

    func readClock() {
        let now = environment.now
        let t = now.timeIntervalSince1970
        guard t != clockReadAt else { return }
        clockReadAt = t
        if !(abs(t - zoneAt) < 60) {
            zoneAt = t
            zoneGMT = timeZone.secondsFromGMT(for: now)
            zoneDST = timeZone.daylightSavingTimeOffset(for: now)
        }
        clock = ShoreClock(date: now, secondsFromGMT: zoneGMT, daylightSaving: zoneDST)
        let e = clock.sunElevation
        daylight = smoothstep(-6, 10, e)
        moon = clock.moonLight * (1 - daylight)
        if e > 1 {
            // Rising on the left, out over the sea at noon, setting on the right; the shadow falls away from it.
            let theta = clock.sunAzimuth * 1.75
            let length = min(6.5, 1 / tan(max(6, e) * .pi / 180))
            shadow = Vec2(-sin(theta), cos(theta) * 0.8) * length
        } else if moon > 0.25 {
            let theta = clock.moonAzimuth * 1.6
            shadow = Vec2(-sin(theta), cos(theta) * 0.8) * 1.4
        } else {
            shadow = nil
        }
    }

    /// How much sun reaches the water and sand now, 0 … 1 (cloud dims it a little).
    var sunOnWater: Double { daylight * (1 - 0.55 * cloudCover) }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width) - 1), clamp(y, 0, Double(size.height) - 1))
        if let h = hand, h.distance(to: p) < 0.5, !handLeft { return }
        hand = p
        sinceMove = 0
        handLeft = false
    }

    public func pointerLeft() {
        handLeft = true
        hand = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerMoved(x: x, y: y)
        let p = Vec2(clamp(x, 0, Double(size.width) - 1), clamp(y, 0, Double(size.height) - 1))
        let col = clamp(Int(p.x), 0, size.width - 1)
        let edge = Double(sea.edge[col])
        if p.y > edge + 1.5 * unit {
            // On the sand: a footprint, which the next wave to reach it washes away.
            life.footprint(at: p, time: time)
            life.scare(at: p, reach: 50 * unit, fly: true, sea: sea)
        } else {
            // On the water: the gull dives — a splash of foam and a ring that spreads.
            life.handGullDive = 0.45
            life.splash(at: p)
            let r = 2.5 * unit
            for dx in -Int(r)...Int(r) {
                let h = (r * r - Double(dx * dx)).squareRoot()
                sea.writeFoam(col + dx, Float(p.y - h * 0.7), Float(p.y + h * 0.7), 255, max: true)
            }
            life.scare(at: p, reach: 30 * unit, fly: false, sea: sea)
            if p.distance(to: life.shoalP) < 40 * unit { life.dartShoal(from: p) }
        }
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        readClock()
        // The weather: spells of an onshore wind, of light rain, of a greyer sky.
        let n = Noise.smooth(time / 260, seed: skySeed) * 0.75 + Noise.smooth(time / 70 + 9, seed: skySeed &+ 1) * 0.25
        wind = forcedWind ?? smoothstep(0.6, 0.82, Noise.smooth(time / 210 + 3, seed: skySeed &+ 2))
        rain = forcedRain ?? smoothstep(0.72, 0.9, Noise.smooth(time / 280 + 7, seed: skySeed &+ 3))
        cloudCover = forcedCloud ?? max(rain * 0.9, smoothstep(0.5, 0.9, n) * 0.5)
        sea.caustic = Float(sunOnWater)
        sea.dryRate = 2.6 + 1.0 * daylight
        sea.update(dt: dt, rng: &rng)
        life.deposit(sea)
        sinceMove += dt
        let moving = hand != nil && sinceMove < 0.6
        life.update(dt: dt, sea: sea, hand: hand, handMoving: moving, daylight: daylight, time: time)
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        sea.drawBase(into: frame)
        life.drawUnderwater(into: frame, time: time)
        sea.drawWaves(into: frame)
        sea.drawFilm(into: frame)
        life.drawGround(into: frame, sea: sea, shadow: shadow)
        sea.drawFoam(into: frame)
        sea.drawSpray(into: frame)
        life.drawRings(into: frame)
        drawWeather()
        drawGlitter()
        life.drawCreatures(into: frame, shadow: shadow)
        life.drawGulls(into: frame, shadow: shadow)

        refreshPalette()
        let n = min(frame.count, size.count)
        let src = frame.ink, dst = canvas.pixels
        for i in 0..<n { dst[i] = lut[Int(src[i])] }
    }

    /// The weather on the picture: whitecaps out on the deep water under an onshore wind — each a short
    /// dash of white that lengthens, rides toward the beach and breaks up — and rain's dimples: a dot and
    /// then a small ring on the water, a dark spot on the sand.
    func drawWeather() {
        let W = size.width, H = size.height
        if wind > 0.03 {
            let count = Int(wind * 44 * unit)
            let yMax = max(8.0, sea.meanShore + sea.tide - 0.17 * Double(H))
            for k in 0..<count {
                let ph = time * 0.85 + Double(k) * 0.618
                let bucket = ph.rounded(.down)
                let f = ph - bucket
                var h = (UInt64(bucket) &* 0x9E37_79B9_7F4A_7C15) ^ (UInt64(k) &* 0xBF58_476D_1CE4_E5B9) ^ skySeed
                h = (h ^ (h >> 31)) &* 0x94D0_49BB_1331_11EB
                h ^= h >> 29
                let x = Int(Double(h & 0xFFFF) / 65536 * Double(W))
                let y0 = Double((h >> 16) & 0xFFFF) / 65536 * yMax
                let y = Int(y0 + f * (2 + 4 * y0 / yMax) * unit)
                let len = f < 0.45 ? 2 + Int(f * 12) : max(2, 7 - Int((f - 0.45) * 9))
                let ink: UInt8 = f < 0.5 ? ShoreInk.foam : f < 0.78 ? ShoreInk.foamMid : ShoreInk.lace
                guard y >= 2, y < H else { continue }
                for dx in 0..<len {
                    let px = x + dx - len / 2
                    guard px >= 0, px < W else { continue }
                    // It breaks up raggedly as it spends itself, leaving a wisp of lace behind it.
                    let bit = (h >> UInt64(34 + dx)) & 1
                    if f > 0.6, bit == 0 { continue }
                    if ShoreInk.isSea(frame.ink[y * W + px]) { frame.ink[y * W + px] = ink }
                    if dx > 0, dx < len - 1, f > 0.2, ShoreInk.isSea(frame.ink[(y - 1) * W + px]) {
                        frame.ink[(y - 1) * W + px] = f < 0.5 && bit == 1 ? ShoreInk.foamMid : ShoreInk.lace
                    }
                    if f > 0.4, bit == 1, ShoreInk.isSea(frame.ink[(y - 2) * W + px]) { frame.ink[(y - 2) * W + px] = ShoreInk.lace }
                }
            }
        }
        if rain > 0.03 {
            let count = Int(rain * 80 * unit * unit)
            let fc = UInt64(truncatingIfNeeded: sea.frameCount >> 1)
            let ring = sea.frameCount & 1 == 1
            let lifted = ShoreTables.lifted
            for k in 0..<count {
                var h = (fc &* 0xD6E8_FEB8_6659_FD93) ^ (UInt64(k) &* 0x9E37_79B9_7F4A_7C15) ^ (skySeed &+ 77)
                h = (h ^ (h >> 32)) &* 0xD6E8_FEB8_6659_FD93
                h ^= h >> 29
                let x = 1 + Int(h & 0xFFFF) % max(1, W - 2), y = 1 + Int((h >> 16) & 0xFFFF) % max(1, H - 2)
                let i = y * W + x
                let here = frame.ink[i]
                if ShoreInk.isSea(here) || here == ShoreInk.film0 || here == ShoreInk.film1 {
                    if ring {
                        // The ring: its four neighbours lifted a shade (no array literal in this loop: it
                        // runs every frame).
                        if ShoreInk.isSea(frame.ink[i - 1]) { frame.ink[i - 1] = lifted[Int(frame.ink[i - 1])] }
                        if ShoreInk.isSea(frame.ink[i + 1]) { frame.ink[i + 1] = lifted[Int(frame.ink[i + 1])] }
                        if ShoreInk.isSea(frame.ink[i - W]) { frame.ink[i - W] = lifted[Int(frame.ink[i - W])] }
                        if ShoreInk.isSea(frame.ink[i + W]) { frame.ink[i + W] = lifted[Int(frame.ink[i + W])] }
                    } else {
                        frame.ink[i] = ShoreInk.glintDim
                    }
                } else if here == ShoreInk.wet || here == ShoreInk.damp || here == ShoreInk.sheenDim {
                    // On wet sand: a dimple, and the ring of water it throws.
                    if ring {
                        if ShoreInk.isSand(frame.ink[i - 1]) { frame.ink[i - 1] = ShoreInk.sheenDim }
                        if ShoreInk.isSand(frame.ink[i + 1]) { frame.ink[i + 1] = ShoreInk.sheenDim }
                    } else {
                        frame.ink[i] = ShoreInk.wetShade
                    }
                } else if here == ShoreInk.dry || here == ShoreInk.dryDark {
                    frame.ink[i] = ShoreInk.damp
                }
            }
        }
    }

    /// The sun's glitter on the water (by day, where its reflection lies: a broad scatter at noon, a path
    /// toward it when it is low), the moon's silver path by night. Each sparkle lasts a frame or two.
    func drawGlitter() {
        let W = Double(size.width), H = Double(size.height)
        let sun = sunOnWater
        var amount: Double, cx: Double, cy: Double, sx: Double, sy: Double
        if sun > 0.05 {
            let e = clamp(clock.sunElevation / 55, 0, 1)
            // A low sun lays a long bright path toward it; a high one a broad scatter.
            amount = sun * (0.75 + 0.25 * e) * (e < 0.3 ? 1.35 : 1)
            cx = W / 2 + clock.sunAzimuth * W * 0.3
            cy = H * (0.07 + 0.22 * e)
            sx = W * (0.035 + 0.13 * e)
            sy = H * (0.22 - 0.1 * e)
        } else if moon > 0.05 {
            amount = moon * 0.7
            cx = W / 2 + clock.moonAzimuth * W * 0.4
            cy = H * 0.18
            sx = W * 0.035
            sy = H * 0.24
        } else { return }
        let count = Int(amount * 900 * unit * unit)
        guard count > 0 else { return }
        let f = UInt64(truncatingIfNeeded: sea.frameCount >> 1)
        let bright = ShoreInk.glint
        for k in 0..<count {
            var h = (f &* 0x9E37_79B9_7F4A_7C15) ^ (UInt64(k) &* 0xBF58_476D_1CE4_E5B9) ^ skySeed
            h = (h ^ (h >> 31)) &* 0x94D0_49BB_1331_11EB
            h ^= h >> 29
            let hh = h // a constant for the little function below to read (a captured var may be boxed)
            func unit16(_ shift: UInt64) -> Double { Double((hh >> shift) & 0xFFFF) / 65535 }
            // Thickest at the reflection's heart, thinning out round it.
            let gx = (unit16(0) + unit16(16) + unit16(8) - 1.5) * 1.15
            let gy = (unit16(32) + unit16(48) + unit16(40) - 1.5) * 1.15
            let x = Int(cx + sx * gx)
            let y = Int(cy + sy * gy)
            guard x >= 1, y >= 1, x < size.width - 1, y < size.height - 1 else { continue }
            let i = y * size.width + x
            guard ShoreInk.isSea(frame.ink[i]) else { continue }
            // The light catches the slopes that face it: mostly on a crest (lighter than the water below
            // it), seldom in a trough.
            let below = frame.ink[min(size.count - 1, i + 2 * size.width)]
            if frame.ink[i] <= below, (h >> 60) > 3 { continue }
            // A glint on a wave's facet: a short dash along the crests, now and then a star.
            let r = Double((h >> 7) & 0xFF) / 255
            let W = size.width
            if r < 0.02 {
                // A star: its four arms dimmer.
                frame.ink[i] = bright
                if ShoreInk.isSea(frame.ink[i + 1]) { frame.ink[i + 1] = ShoreInk.glintDim }
                if ShoreInk.isSea(frame.ink[i - 1]) { frame.ink[i - 1] = ShoreInk.glintDim }
                if ShoreInk.isSea(frame.ink[i + W]) { frame.ink[i + W] = ShoreInk.glintDim }
                if ShoreInk.isSea(frame.ink[i - W]) { frame.ink[i - W] = ShoreInk.glintDim }
            } else if r < 0.5 {
                frame.ink[i] = bright
                if ShoreInk.isSea(frame.ink[i + 1]) { frame.ink[i + 1] = ShoreInk.glintDim }
                if r < 0.25, ShoreInk.isSea(frame.ink[i - 1]) { frame.ink[i - 1] = ShoreInk.glintDim }
            } else {
                frame.ink[i] = ShoreInk.glintDim
                if r > 0.8, ShoreInk.isSea(frame.ink[i + 1]) { frame.ink[i + 1] = ShoreInk.glintDim }
            }
        }
    }

    func refreshPalette() {
        ShorePalette.colors(clock, moon: Float(moon), into: &palette)
        if cloudCover > 0.02 {
            // Under cloud the light goes grey and a little darker; nothing else about the picture changes.
            let k = Float(cloudCover)
            for i in 0..<ShoreInk.count {
                let c = palette[i]
                let l = UInt8(clamp(c.luminance * 235, 0, 255))
                palette[i] = c.mixed(RGB(l, l, UInt8(min(255, Int(l) + 8))), 0.42 * k).mixed(.black, 0.1 * k)
            }
        }
        for i in 0..<ShoreInk.count { lut[i] = palette[i].packed }
    }
}
