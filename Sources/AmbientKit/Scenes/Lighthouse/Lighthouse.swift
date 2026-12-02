import Foundation

// STATUS (VX-1035 S4, the rework — keep this block current in every commit)
// DESIGN  A night coast a child could name: a dark rocky headland on one side (mirrored for half the
//         seeds) with a tall WHITE-AND-RED banded tower, outlined, and the keeper's red-roofed cottage with
//         one lit window; open sea to a clear horizon. The beam is the star: a long warm banded shaft from
//         the lamp that runs out of the frame, sweeps round, lights fog, spray and crests, and flares as
//         it faces the viewer. Fog is BANKS behind the headland (flat fills, billowing rims, ordered
//         dither), never noise over the picture. Indexed inks (CoastInk), one palette pass at the end.
//         The pointer is a small boat's lantern on the swell; a click sounds the horn — the lamp flares
//         three times, the gulls lift and cry, the seal slips off its rock (no interface rings).
// DONE    palette with real contrast; tower/cottage repaint (static sprite, repainted only when the moon
//         changes side); long shaft; horn as light and birds; fishing boat; spray cap; the sea in layers
//         (far swell lines, swell and wind-sea crest lips a couple of rows thick at any distance, a
//         glittering moon path); the Milky Way on clear moonless nights; lightning in a squall; the
//         click-storm pin (aStormOfClicksLeavesTheHornAnswering); the lamp room and window under the
//         burn-in line. Then the Opus successor: fog banks LAYERED — a darker far wall (ink fog0), rims
//         only where a bank meets the sky or a bank of another tone, never a line through its own tone;
//         near mist as drifting lenses (solid core, dithered fringe), not scanlines; a steep near swell's
//         lit back capped below the pale inks (it was a slab of glint); the beam's light on the near water
//         blue-first (litNear; it was a brown smear), the far water's warm path kept; the seal an outlined
//         sprite paler than its rock.
//         PERF (VX-1002): the tower is part of the static sprite, the land blits row by row, whitecap
//         noise is tabled, the beam's light test has no trigonometry, the fog banks fill whole rows; the
//         march samples near rows every 2nd–4th row (`rowKeep`, about a metre apart); nothing allocates
//         in a frame (the ship's lights are a kept scratch). The numbers: the handoff's §0.
// NEXT    Nothing owed in code; see the handoff §0 for what is doubted.
//
// SCENE — a lighthouse on a night coast, in colour pixel art (plan §6 row 10).
//
// A rocky headland runs in from one side out to a point, the lighthouse on its knoll and the keeper's
// cottage behind; the open sea runs to the horizon in deep blues. Swells roll in from the horizon in sets,
// steepen and break white on the rocks, peeling along the foot of the headland, the white water surging
// up the face and draining, spray thrown up to hang and fall (CoastSea.swift). The beam — the one warm
// light — sweeps round: a shaft through the haze across the sky, lighting the crests, the foam, the spray
// and the fog it passes over, swinging out toward the viewer as a brief flare (CoastBeam.swift). The lamp
// room pulses with it; the tower is white with red bands, its walls lit from the moon's side.
//
// Slow cycles keep it alive for hours: dusk deepening to night and back (gulls wheel at dusk and roost on
// the rocks at night), the moon rising out of the sea, laying a broken path on the water, setting and
// changing phase, stars, a ship's lights crossing the horizon now and then, fog banks drifting in on calm
// nights (the foghorn sounds on its own then), weather building to a squall — overcast, wind, heavier
// seas, whitecaps, rain — and clearing; the keeper's window lit some nights, smoke from the chimney.
//
// The hand: the pointer is a small boat's lantern bobbing on the swell where the pointer is, riding the
// waves (its light on the water and in the fog); a click sounds the foghorn — the lamp flares three times,
// the shaft brightening with each, the gulls answer (the sitting ones lift off the rocks, the wheeling
// ones climb, flapping hard) and the seal slips off its skerry with a splash.
//
// Painting is indexed (CoastInk.swift): one byte frame of inks, turned into the moment's palette at the
// end, mirrored for half the seeds so the headland stands on either side.

public final class LighthouseCoast: AmbientScene {
    public static let name = "lighthouse"
    public static let summary = "A night coast: swells break on the point as the beam sweeps; the pointer is a boat's lantern, a click sounds the foghorn"
    public static let isColor = true
    public static let group = SceneGroup.water

    let size: PixelSize
    let cam: CoastCamera
    /// The headland stands on the left (the frame is drawn for the right and mirrored at the end).
    let mirrored: Bool
    var rng: SplitMix64
    var time = 0.0
    let land: CoastLand
    let sea: CoastSea
    let sky: CoastSky
    let beam: CoastBeam
    let spray: CoastSpray
    let gulls: CoastGulls
    let rain: CoastRain
    let seal: CoastSeal
    let trawler: CoastTrawler
    let smoke: CoastSmoke
    let fog: CoastFog
    let frame: CoastFrame
    let cycleSeed: UInt64

    // The night.
    var nightPhase: Double
    static let nightCycle = 24.0 * 60

    // The weather: clear spells, a squall building, blowing, clearing.
    enum Weather { case clear, building, squall, clearing }
    var weather = Weather.clear
    var weatherLeft: Double
    var weatherSpan: Double
    private(set) var squalls = 0
    /// Tests may hold the weather or the fog at a level.
    var forcedStorm: Double?
    var forcedFog: Double?

    // Lightning, in a squall: a flash of the whole palette and a bolt down to the sea.
    var flash = 0.0
    var flashIn: Double
    private(set) var bolts = 0
    private var boltX: [Int32] = []
    private var boltTop = 0

    // The foghorn.
    var hornPulses = 0
    var hornClock = 0.0
    var autoHornIn: Double
    private(set) var hornsSounded = 0
    private(set) var answers = 0

    // The hand's boat (in the unmirrored frame): where the pointer asks it to be, where it is.
    var boatTarget: Vec2?
    var boat = Vec2.zero
    var boatFade = 0.0
    var handLeft = true
    private(set) var lantern: Vec2?

    // The palette as it stands.
    let lut: UnsafeMutablePointer<UInt32>
    var lutKey = -1
    private(set) var palette: [RGB] = []

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        cam = CoastCamera(size: size)
        rng = SplitMix64(seed: seed)
        mirrored = rng.chance(0.5)
        land = CoastLand(cam: cam, seed: rng.next())
        sea = CoastSea(cam: cam, seed: rng.next())
        sky = CoastSky(cam: cam, seed: rng.next())
        beam = CoastBeam(cam: cam, land: land, seed: rng.next())
        spray = CoastSpray(seed: rng.next())
        gulls = CoastGulls(cam: cam, land: land, seed: rng.next())
        rain = CoastRain(cam: cam, seed: rng.next())
        seal = CoastSeal(spot: land.sealRock, unit: cam.unit, seed: rng.next())
        trawler = CoastTrawler(cam: cam, seed: rng.next())
        smoke = CoastSmoke(seed: rng.next())
        fog = CoastFog(cam: cam, seed: rng.next())
        frame = CoastFrame(width: cam.width, height: cam.height)
        cycleSeed = rng.next()
        nightPhase = rng.range(0.02, 0.12)
        weatherLeft = rng.range(300, 1300)
        weatherSpan = weatherLeft
        autoHornIn = rng.range(20, 50)
        flashIn = rng.range(8, 25)
        boltX = [Int32](repeating: 0, count: cam.height)
        lut = .allocate(capacity: 256)
        lut.initialize(repeating: 0xFF00_0000, count: 256)
        palette.reserveCapacity(CoastInk.count)
    }

    deinit { lut.deallocate() }

    // MARK: Cycles

    /// 0 dusk … 1 full night; it lingers at both ends.
    var night: Double { smoothstep(0.08, 0.92, 0.5 - 0.5 * cos(2 * .pi * nightPhase)) }

    /// 0 clear … 1 the height of a squall.
    var storm: Double {
        if let forcedStorm { return forcedStorm }
        let p = clamp(1 - weatherLeft / max(1, weatherSpan), 0, 1)
        switch weather {
        case .clear: return 0
        case .building: return smoothstep(0, 1, p)
        case .squall: return 1
        case .clearing: return 1 - smoothstep(0, 1, p)
        }
    }

    var rainAmount: Double { smoothstep(0.55, 0.95, storm) }
    var wind: Double { clamp(0.18 + 0.28 * Noise.smooth(time / 80, seed: cycleSeed &+ 3) + 0.6 * storm, 0, 1) }
    var cover: Double { clamp(0.16 + 0.24 * Noise.smooth(time / 300, seed: cycleSeed &+ 4) + 0.7 * storm, 0, 1) }

    /// How thick the fog is, 0 … 1: banks come on calm nights and lift again.
    var fogLevel: Double {
        if let forcedFog { return forcedFog }
        let n = Noise.smooth(time / 410 + 3, seed: cycleSeed &+ 5) * 0.8 + Noise.smooth(time / 97, seed: cycleSeed &+ 6) * 0.2
        return smoothstep(0.45, 0.8, n) * pow(1 - storm, 2)
    }

    /// The keeper is in some nights: the window lit from dusk, out late in the night, lit again toward
    /// morning.
    var keeperLit: Bool {
        let k = Int(nightPhase.rounded(.down))
        let home = Noise.hash(k, 1, cycleSeed) < 0.7
        let frac = nightPhase - nightPhase.rounded(.down)
        let off = 0.3 + 0.25 * Noise.hash(k, 2, cycleSeed), on = 0.78 + 0.12 * Noise.hash(k, 3, cycleSeed)
        return home && (frac < off || frac > on)
    }

    var moonOnWater: Double {
        guard sky.moonUp else { return 0 }
        return sky.moonLight * (1 - 0.9 * storm) * (1 - 0.7 * fogLevel) * (1 - 0.35 * max(0, cover - 0.3))
    }

    // MARK: The hand

    func toScene(_ x: Double) -> Double { mirrored ? Double(cam.width - 1) - x : x }

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        boatTarget = seaSpot(x: toScene(x), y: y)
        if handLeft || boatFade <= 0.01 { boat = boatTarget! }
        handLeft = false
    }

    public func pointerLeft() {
        handLeft = true
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerMoved(x: x, y: y)
        soundFoghorn()
    }

    /// The nearest place on the open water to a point: below the horizon, clear of the headland.
    func seaSpot(x: Double, y: Double) -> Vec2 {
        let u = cam.unit
        let row = clamp(y, Double(cam.horizon) + 5 * u, Double(cam.height) - 3)
        let limit = Double(land.seaLimitX[Int(row)]) - 9 * u
        return Vec2(clamp(x, 4 * u, max(4 * u, limit)), row)
    }

    /// The horn: three pulses of the lamp, the first at once (so every click answers on the next frame,
    /// however many came before it); the gulls and the seal hear it.
    func soundFoghorn() {
        hornPulses = 2
        hornClock = 1.1
        beam.pulse = 1
        hornsSounded += 1
        gulls.startle(blast: hornsSounded, from: hornAt)
        seal.dive()
    }

    var hornAt: Vec2 { Vec2(land.towerX, Double(land.galleryY) + 2 * cam.unit) }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        nightPhase += dt / Self.nightCycle * (0.85 + 0.3 * Noise.smooth(time / 300, seed: cycleSeed &+ 2))
        updateWeather(dt)
        let w = wind, st = storm, fg = fogLevel
        sea.swell = 0.4 + 0.2 * Noise.smooth(time / 650, seed: cycleSeed &+ 7) + 0.32 * st
        sea.windSea = 0.13 + 0.2 * w
        sea.whitecaps = 0.07 + 0.16 * w + 0.6 * st
        sea.update(dt: dt, land: land)
        for imp in sea.impacts where imp.x & 1 == 0 && imp.energy > 0.08 {
            let y = sea.seaTop[imp.x] < cam.height ? sea.seaTop[imp.x] : land.footY[imp.x]
            spray.burst(x: imp.x, y: y, z: land.zFoot[imp.x], energy: imp.energy, cam: cam, wind: (w - 0.3) * 1.2)
        }
        spray.update(dt: dt, wind: (w - 0.3) * 1.2)
        sky.update(dt: dt, wind: w, fog: fg)
        beam.update(dt: dt)
        beam.haze = clamp(0.4 + 0.55 * fg + 0.4 * rainAmount, 0, 1)
        rain.update(dt: dt, wind: w)
        fog.update(dt: dt, wind: w)
        smoke.update(dt: dt, from: land.chimney, on: keeperLit, wind: w, unit: cam.unit)

        // Lightning at the height of a squall.
        flash = max(0, flash - dt)
        if rainAmount > 0.45 {
            flashIn -= dt
            if flashIn <= 0 {
                flashIn = rng.range(7, 30)
                strike()
            }
        }

        // The foghorn: three slow pulses a blast; on its own in thick fog.
        if hornPulses > 0 {
            hornClock -= dt
            if hornClock <= 0 {
                beam.pulse = 1
                hornPulses -= 1
                hornClock = 1.1
            }
        }
        if fg > 0.55 {
            autoHornIn -= dt
            if autoHornIn <= 0 {
                autoHornIn = rng.range(35, 60)
                soundFoghorn()
            }
        }
        gulls.update(dt: dt, time: time, night: night, wind: w) { _, _ in answers += 1 }
        seal.update(dt: dt)
        if seal.splashed {
            seal.splashed = false
            let x = Int(seal.spot.x) - Int(6 * cam.unit)
            for k in 0..<5 where x + k >= 0 && x + k < cam.width {
                spray.burst(x: x + k, y: Int(seal.spot.y) + Int(3 * cam.unit), z: land.lighthouseZ, energy: 0.5, cam: cam, wind: 0)
            }
        }
        trawler.update(dt: dt) { [land, cam] row in land.seaLimitX[clamp(row, 0, cam.height - 1)] }

        // The boat follows the hand; once the hand has gone it fades into the dark.
        if let t = boatTarget {
            boat += (t - boat) * approach(dt, 0.12)
        }
        if handLeft { boatFade = max(0, boatFade - dt / 2.5) } else if boatTarget != nil { boatFade = min(1, boatFade + dt / 0.3) }
    }

    /// A bolt from the overcast down to the far water, out over the open sea; the sky flashes with it.
    func strike() {
        flash = 0.42
        bolts += 1
        let hz = cam.horizon
        boltTop = Int(Double(hz) * rng.range(0.05, 0.3))
        var x = Double(rng.int(cam.width / 12, max(cam.width / 12 + 1, land.xTip - cam.width / 8)))
        var lean = rng.range(-0.6, 0.6)
        for y in boltTop..<hz {
            if rng.chance(0.18) { lean = rng.range(-1.4, 1.4) }
            x += lean
            boltX[y] = Int32(x)
        }
    }

    func drawBolt() {
        guard flash > 0.2 else { return }
        let hz = cam.horizon
        let ink: UInt8 = flash > 0.3 ? CoastInk.glint : CoastInk.foamDim
        var last = Int(boltX[boltTop])
        for y in boltTop..<hz {
            let x = Int(boltX[y])
            for xx in min(last, x)...max(last, x) { frame.plot(xx, y, ink) }
            last = x
        }
    }

    func updateWeather(_ dt: Double) {
        weatherLeft -= dt
        guard weatherLeft <= 0 else { return }
        switch weather {
        case .clear: weather = .building; weatherSpan = rng.range(150, 240); squalls += 1
        case .building: weather = .squall; weatherSpan = rng.range(120, 260)
        case .squall: weather = .clearing; weatherSpan = rng.range(180, 300)
        case .clearing: weather = .clear; weatherSpan = rng.range(700, 1600)
        }
        weatherLeft = weatherSpan
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let n = night, st = storm, fg = fogLevel
        sea.moonX = sky.moonCenter.x
        sea.moonGlow = moonOnWater
        sea.moonWidth = (7 + 10 * sky.moonFullness) * cam.unit
        sky.draw(into: frame, time: time, night: n, cover: cover, storm: st, fog: fg)
        let W = cam.width, hz = cam.horizon
        // A clear horizon: one dark row of far water under the sky's glow.
        for x in 0..<W { frame.ink[hz * W + x] = CoastInk.sea(1) }
        sea.draw(into: frame, land: land)
        sky.drawShip(into: frame, time: time, haze: fg)
        drawBolt()
        fog.drawFar(into: frame, level: fg)
        // The walls are lit from the moon's side (from the open sea when there is none).
        land.paintWalls(litSide: sky.moonUp && sky.moonCenter.x > land.towerX ? 1 : -1)
        land.blit(into: frame, seaTop: sea.seaTop)
        drawWindow()
        sea.drawSurf(into: frame, land: land)
        seal.draw(into: frame)
        beam.drawLamp(into: frame)
        smoke.draw(into: frame, unit: cam.unit)
        trawler.draw(into: frame, sea: sea, time: time)
        gulls.draw(into: frame, beam: beam, time: time)
        spray.draw(into: frame, beam: beam)
        drawBoat()
        fog.drawNear(into: frame, level: fg)
        rain.draw(into: frame, amount: rainAmount, wind: wind)
        beam.drawOnWater(into: frame)
        beam.drawShaft(into: frame)
        beam.drawFlare(into: frame)
        drawLantern()

        refreshPalette(night: n, moon: sky.moonLight * (1 - 0.6 * fg), storm: st)
        let src = frame.ink, dst = canvas.pixels
        let H = min(cam.height, canvas.height), CW = min(W, canvas.width)
        if mirrored {
            for y in 0..<H {
                let row = y * W, out = y * canvas.width
                for x in 0..<CW { dst[out + x] = lut[Int(src[row + W - 1 - x])] }
            }
        } else {
            for i in 0..<min(frame.count, size.count) { dst[i] = lut[Int(src[i])] }
        }
    }

    /// The keeper's window: a warm glow when he is in, the fire in it flickering.
    func drawWindow() {
        let lit = keeperLit
        let flick = Noise.smooth(time * 1.7, seed: cycleSeed &+ 11)
        let n = land.windowPixels.count
        for (k, i) in land.windowPixels.enumerated() {
            frame.ink[i] = !lit ? CoastInk.iron : (k < n / 2 && flick > 0.66 ? CoastInk.warm3 : CoastInk.warm2)
        }
    }

    // MARK: The boat

    /// The boat's hull and its lantern's reflection: before the fog, so the fog lies over them.
    func drawBoat() {
        lantern = nil
        guard boatFade > 0.01 else { return }
        let u = cam.unit
        let z = cam.z(atRow: boat.y)
        let X = cam.worldX(boat.x, z: z)
        let s = sea.surface(X: X, z: z)
        let pm = cam.pxPerMeter(atZ: z)
        let k = clamp(pm / 18, 0.55, 1.5)
        let y = boat.y - s.height * pm - 1
        let slope = clamp(s.roll * 4 + sin(time * 1.3 + boat.x * 0.05) * 0.06, -0.32, 0.32)
        let half = (4.5 * k) * u
        let bx = boat.x
        // The hull: a dark crescent with a raised bow, rocking with the water.
        if boatFade > 0.25 {
            let rows = max(1, Int((1.8 * k * u).rounded()))
            for r in 0..<rows {
                let inset = Double(r) * 1.2
                for xi in Int(bx - half + inset)...Int(bx + half - inset) {
                    let dx = Double(xi) - bx
                    var yy = Int((y + dx * slope).rounded()) + r
                    if r == 0, dx > half - 1.5 { yy -= 1 }
                    frame.plot(xi, yy, r == 0 ? CoastInk.tower : CoastInk.iron)
                }
            }
        }
        // The lantern on its pole at the stern, its reflection broken by the swell below the boat.
        let poleX = bx - half * 0.55
        let poleH = (3.5 + 3 * k) * u
        let baseY = y + (poleX - bx) * slope
        if boatFade > 0.25 {
            for dy in 0..<Int(poleH) { frame.plot(Int(poleX), Int(baseY) - dy, CoastInk.iron) }
        }
        let lx = poleX + sin(time * 2.1) * 0.6 * k
        let ly = baseY - poleH
        lantern = Vec2(lx, ly)
        let len = Int((7 + 12 * k) * u * boatFade)
        for dy in stride(from: 2, to: len, by: 1) {
            if Noise.hash(dy / max(1, Int(u)), Int(time * 6), 17) < 0.35 { continue }
            let wob = sin(time * 2.9 + Double(dy) * 0.8) * (0.6 + Double(dy) * 0.06)
            let ink: UInt8 = dy < len / 3 ? CoastInk.warm3 : dy < len * 2 / 3 ? CoastInk.warm2 : CoastInk.warm1
            frame.plot(Int(lx + wob), Int(y) + dy, ink)
        }
    }

    /// The lantern's light, after the fog (it warms the fog and the water round it), and the flame.
    func drawLantern() {
        guard let p = lantern, boatFade > 0.01 else { return }
        let u = cam.unit
        let flicker = Noise.smooth(time * 8, seed: cycleSeed &+ 9)
        let R = (2.6 + 3.4 * boatFade + flicker * 0.8) * u
        let ri = Int(R.rounded(.up))
        for dy in -ri...ri {
            for dx in -ri...ri {
                let d = (Double(dx * dx + dy * dy)).squareRoot() / R
                guard d < 1 else { continue }
                let x = Int(p.x) + dx, y = Int(p.y) + dy
                // A warm glow of its own, dithered out to nothing: whatever it lies over.
                let v = boatFade * (1 - d) * (1 - d) * 3.2 + Double(CoastInk.bayer(x, y)) - 0.5
                if v >= 2 { frame.plot(x, y, CoastInk.warm3) }
                else if v >= 1 { frame.plot(x, y, CoastInk.warm2) }
                else if v >= 0.45 { frame.map(x, y, CoastInk.litBy[1]) }
            }
        }
        let core: UInt8 = boatFade > 0.6 ? (flicker > 0.3 ? CoastInk.warm5 : CoastInk.warm4) : CoastInk.warm3
        frame.plot(Int(p.x), Int(p.y), core)
        if u > 1.2 { frame.plot(Int(p.x), Int(p.y) + 1, CoastInk.warm4) }
        frame.plot(Int(p.x), Int(p.y) - 1 - (u > 1.2 ? 1 : 0), CoastInk.iron)
    }

    /// Where the lantern is on screen (after mirroring), while the boat is out.
    var lanternOnScreen: Vec2? {
        guard let p = lantern else { return nil }
        return Vec2(toScene(p.x), p.y)
    }

    func refreshPalette(night: Double, moon: Double, storm: Double) {
        // Lightning: two steps of a pale flash over everything but the warm lights.
        let lit = flash > 0.3 ? 2 : flash > 0.12 ? 1 : 0
        let key = (Int(night * 40) * 10_000 + Int(moon * 20) * 100 + Int(storm * 30)) * 4 + lit
        guard key != lutKey else { return }
        lutKey = key
        CoastPalette.colors(night: Float(Int(night * 40)) / 40, moon: Float(Int(moon * 20)) / 20,
                            storm: Float(Int(storm * 30)) / 30, into: &palette)
        if lit > 0 {
            let pale = RGB(hex: 0xA8B4E0)
            for i in 0..<CoastInk.count where !(UInt8(i) >= CoastInk.warm1 && UInt8(i) <= CoastInk.warm5) {
                palette[i] = palette[i].mixed(pale, lit == 2 ? 0.42 : 0.18)
            }
        }
        for i in 0..<CoastInk.count { lut[i] = palette[i].packed }
    }
}
