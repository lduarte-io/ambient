import Foundation

// SCENE — snow settling on pines at night. A stand of pines on a slope, dark tiered spires standing
// against the overcast's glow and in the snow's own light, each tier a shelf with snow lying on it in
// rounded pillows; beyond them on the low side a far ridge with its own small forest and a cabin whose
// window is lit, smoke leaning from the chimney. Flakes of several sizes at several
// depths drift down on a wind that wanders, gusts, now and then squalls and changes its mind. Snow builds
// on the boughs, bough by bough, each bending under it until it lets go — a small cascade of lumps and
// powder, sometimes setting off the bough below — and springs back. Drift lines grow across the open
// snow and are slowly swept along by the wind. Now and then the cloud thins and breaks, the snow stops,
// and the moon lights the whole stand and lays the trees' shadows across the snow; then it closes in and
// snows again. Once in a while a hare or a fox crosses the open snow and leaves tracks the snow fills in.
//
// The pointer is a breath of wind: flakes near it are carried along and swirl round it, the powder
// stirs, and a heavily laden bough it passes may let go; a small curl of air shows where it is. A click
// knocks the snow off the nearest bough.
//
// Rail 8: settled snow is bright and still, so it is dithered against a grain that slides with the clock
// (the snow glitters, slowly), the camera sweeps slowly to and fro across its reach so the snow on the
// boughs never sits on the same pixels for long, the overcast's patches, the moonlight and the cloud's
// shadows move over it, and the snow on the boughs sheds and settles again.

public final class SnowPines: AmbientScene {
    public static let name = "snow-pines"
    public static let summary = "Snow settling on pines at night: boughs load, shed and spring back; drifts; the moon through thinning cloud; a hare or a fox"

    static let flakesAtFull = 1000
    static let lumpCap = 220
    static let puffCap = 700
    static let printCap = 260

    let size: PixelSize
    let W: Int, H: Int
    /// Scene pixels per design pixel (designed at 373 rows).
    let unit: Double
    /// This canvas's area over the design's, so snow falls as thickly at any size.
    let areaScale: Double
    var time = 0.0
    /// The night's own dice: weather, the moon, the visitors.
    var rng: SplitMix64
    /// The snow's dice: flakes, sheds, lumps, powder (the pointer plays with these, never the night's).
    var fxRNG: SplitMix64
    let cameraSeed: UInt64
    let driftSeed: UInt64

    let land: Land
    var weather: Weather
    var moon: Moon
    var clouds: CloudField
    var stars: [Star] = []
    /// Far to near (the draw order).
    var pines: [Pine] = []
    var flakes: [Flake] = []
    var lumps: [Lump] = []
    var puffs: [Puff] = []
    var prints: [Print] = []
    var cabin: Cabin
    /// The overcast's light behind the stand.
    let glow: SkyGlow
    var visitor: Visitor?
    /// Where a visitor's shapes are laid before it is drawn.
    let sprite = SpriteMask()
    var nextVisitor: Double
    var breath = Breath()
    /// The camera's slow drift, whole pixels: where the land sits this frame.
    var shift = (x: 0, y: 0)
    /// The wind per 8-pixel column band this step.
    var windBands: [Double]
    var spawnDebt = 0.0
    /// How far the drift lines have been swept along (land pixels), and how deep they have grown (0…1).
    var driftShift = 0.0
    var driftDepth: Double
    /// Where the moon was when the trees' shadows were last laid, and whether any are laid.
    var shadowMoon = Vec2(-1e9, -1e9)
    var shadowsLaid = false
    /// Sheds so far (for the tests).
    var sheds = 0

    /// This frame's grain, slid on by the clock.
    let thresholds: UnsafeMutableBufferPointer<Float>
    /// The cloud's shadow on the land, per 8-pixel cell (canvas), when the sky is broken.
    let cloudShade: UnsafeMutableBufferPointer<Float>
    let cloudCols: Int, cloudRows: Int
    /// The light over each tier of the pine being drawn (scratch, refilled per pine).
    let tierLight: UnsafeMutableBufferPointer<Float>

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        W = size.width
        H = size.height
        unit = Double(size.height) / 373
        areaScale = Double(size.count) / (576 * 373)
        rng = SplitMix64(seed: seed)
        fxRNG = SplitMix64(seed: seed ^ 0x5_0F7_5A0B)
        cameraSeed = rng.next()
        driftSeed = rng.next()
        land = Land(size: size, unit: unit, rng: &rng)
        weather = Weather(rng: &rng)
        moon = Moon(size: size, unit: unit, rng: &rng)
        clouds = CloudField(unit: unit, rng: &rng)
        cabin = Cabin(x: land.cabinX, y: land.cabinY, unit: unit, rng: &rng)
        glow = SkyGlow(size: size, land: land)
        nextVisitor = rng.range(25, 110)
        driftDepth = rng.range(0.35, 0.7)
        windBands = [Double](repeating: 0, count: size.width / 8 + 4)
        thresholds = .allocate(capacity: Grain.side * Grain.side)
        thresholds.initialize(repeating: 0.5)
        cloudCols = size.width / 8 + 1
        cloudRows = size.height / 8 + 1
        cloudShade = .allocate(capacity: cloudCols * cloudRows)
        cloudShade.initialize(repeating: 1)
        tierLight = .allocate(capacity: 16)
        tierLight.initialize(repeating: 1)

        let starCount = Int(120 * areaScale)
        for _ in 0..<starCount {
            let r = rng.unit()
            stars.append(Star(x: rng.range(0, Double(size.width)), y: rng.range(2, 0.62 * Double(size.height)),
                              kind: r < 0.55 ? 0 : r < 0.93 ? 1 : 2, seed: rng.next()))
        }
        plantStand()
        flakes.reserveCapacity(Int(Double(SnowPines.flakesAtFull) * areaScale) + 16)
        lumps.reserveCapacity(SnowPines.lumpCap)
        puffs.reserveCapacity(SnowPines.puffCap)
        prints.reserveCapacity(SnowPines.printCap)

        // It has been snowing a while: the boughs carry snow already, and the air is full.
        for pine in pines {
            for j in pine.boughs.indices {
                pine.boughs[j].load = fxRNG.range(0.25, 0.85) * pine.boughs[j].capacity
                pine.boughs[j].sag = pine.boughs[j].load * pine.tiers[j / 2].maxSag
            }
        }
        placeCamera()
        updateWind()
        let target = Int((Double(SnowPines.flakesAtFull) * areaScale * weather.snowfall).rounded())
        for _ in 0..<target { flakes.append(makeFlake(anywhere: true)) }
        moon.veil = clouds.cover(moon.position.x, moon.position.y, clearness: weather.clearness)
    }

    deinit {
        thresholds.deallocate()
        cloudShade.deallocate()
        tierLight.deallocate()
    }

    /// The stand: a big pine near the edge on the high side and another cropped at the low edge; a few on
    /// the open slope; a stand along the crest; maybe a young one in the foreground. Each is as tall as
    /// its distance allows (its foot's row below the horizon), so the slope reads in depth.
    private func plantStand() {
        let w = Double(W), h = Double(H)
        let horizon = 0.4 * h
        func xAt(_ u: Double) -> Double { land.rising ? u * w : (1 - u) * w }
        var placed: [(x: Double, half: Double, foot: Double)] = []
        func plant(u: Double, foot: Double, tall: Double, slim: Double = 0.22) {
            let x = xAt(u)
            let height = tall * (foot - horizon)
            let half = height * slim * rng.range(0.92, 1.08)
            let top = Double(land.nearTop(Int(x)))
            let z = 1 - clamp((foot - top) / max(1, h + 10 - top), 0, 1)
            pines.append(Pine(x: x, foot: foot, height: height, half: half, z: z, unit: unit, rng: &rng))
            placed.append((x, half, foot))
        }
        func clear(_ x: Double, _ half: Double, _ foot: Double, gap: Double) -> Bool {
            placed.allSatisfy { abs($0.x - x) > ($0.half + half) * gap || abs($0.foot - foot) > 60 * unit }
        }

        plant(u: rng.range(0.8, 0.9), foot: h + 8 * unit, tall: rng.range(1.55, 1.75), slim: 0.2)
        plant(u: rng.range(-0.03, 0.03), foot: h + 5 * unit, tall: rng.range(1.05, 1.25), slim: 0.21)

        // The stand up the slope: old trees and young, the ones lower down the slope nearer and bigger.
        var u = rng.range(0.46, 0.54)
        while u < 1.06 {
            let x = xAt(u)
            let top = Double(land.nearTop(Int(x)))
            let q = rng.chance(0.55) ? rng.range(0, 0.04) : rng.range(0.04, 0.16)
            let foot = top + 2 * unit + q * (h - top)
            let height = h * (rng.chance(0.25) ? rng.range(0.1, 0.17) : rng.range(0.18, 0.33)) * (1 + 2.2 * q)
            plant(u: u, foot: foot, tall: height / (foot - horizon), slim: rng.range(0.19, 0.25))
            u += rng.range(0.05, 0.1) * (rng.chance(0.18) ? 2 : 1)
        }
        // A few out on the open slope, clear of one another.
        var tries = 0, mid = 0
        let want = rng.int(2, 3)
        while mid < want, tries < 40 {
            tries += 1
            let u = rng.range(0.38, 0.74)
            let x = xAt(u)
            let top = Double(land.nearTop(Int(x)))
            let foot = top + rng.range(0.22, 0.5) * (h - top)
            let tall = rng.range(0.95, 1.35)
            let half = tall * (foot - horizon) * 0.22
            guard clear(x, half, foot, gap: 0.9) else { continue }
            plant(u: u, foot: foot, tall: tall)
            mid += 1
        }
        // A young one out in front, sometimes.
        if rng.chance(0.6) {
            for _ in 0..<12 {
                let u = rng.range(0.28, 0.62)
                let x = xAt(u)
                let foot = h - rng.range(4, 18) * unit
                if clear(x, 12 * unit, foot, gap: 1.1) {
                    plant(u: u, foot: foot, tall: rng.range(0.18, 0.26), slim: 0.3)
                    break
                }
            }
        }
        pines.sort { $0.z > $1.z }
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        moon.update(dt: dt, rng: &rng)
        weather.update(dt: dt, time: time, moonRisesIn: moon.risesIn, rng: &rng)
        clouds.drift += clouds.aloft * dt
        moon.veil = moon.isUp ? clouds.cover(moon.position.x, moon.position.y, clearness: weather.clearness) : 1
        placeCamera()
        breath.update(dt: dt)
        updateWind()
        updateFlakes(dt)
        updateBoughs(dt)
        breathOnBoughs()
        updateLumps(dt)
        updateSpindrift(dt)
        updatePuffs(dt)
        cabin.update(dt: dt, rng: &rng)
        updateSmoke(dt)
        updateVisitors(dt)
        updateDrifts(dt)
        updateShadows()
    }

    /// The camera's slow drift: mostly two slow swings (so it spends as long at the ends of its reach as
    /// in the middle, and the snow on the boughs never sits on the same pixels for long), a little wander.
    private func placeCamera() {
        let reachX = Double(land.mx - 1), reachY = Double(land.my - 1)
        let phase = Double(cameraSeed % 4096) / 4096 * 2 * .pi
        let sx = 0.8 * sin(2 * .pi * time / 233 + phase) + 0.2 * Noise.wander(time * 0.011, seed: cameraSeed)
        let sy = 0.8 * sin(2 * .pi * time / 167 + 2.3 * phase) + 0.2 * Noise.wander(time * 0.0097 + 50, seed: cameraSeed &+ 1)
        let x = clamp(max(8, 14 * unit) * sx, -reachX, reachX)
        let y = clamp(max(6, 8 * unit) * sy, -reachY, reachY)
        shift = (Int(x.rounded()), Int(y.rounded()))
    }

    private func updateDrifts(_ dt: Double) {
        let mid = weather.gust(atX: Double(W) / 2, width: Double(W), unit: unit, time: time)
        driftShift += weather.windSign * (0.12 + 0.5 * mid) * unit * dt
        driftDepth = clamp(driftDepth + dt * weather.snowfall / 700 - dt * max(0, mid - 1.2) / 90, 0.2, 1)
    }

    /// Lays the trees' shadows when the moon is out and has moved; clears them when it has gone.
    private func updateShadows() {
        guard moon.light > 0.01 else {
            if shadowsLaid { land.clearShade(); shadowsLaid = false; shadowMoon = Vec2(-1e9, -1e9) }
            return
        }
        let m = moon.position - Vec2(Double(shift.x), Double(shift.y))
        guard m.distance(to: shadowMoon) > 1.5 * unit || !shadowsLaid else { return }
        shadowMoon = m
        shadowsLaid = true
        land.clearShade()
        let alt = moon.altitude
        for pine in pines {
            // Away from the moon across the slope, toward us down it; longer the lower the moon.
            let a = clamp((pine.x - m.x) / (0.8 * Double(W)), -0.95, 0.95)
            let toward = (1 - a * a).squareRoot()
            let length = 0.9 + 2.3 * (1 - alt)
            let dir = Vec2(a * length, toward * length * 0.42)
            let across = Vec2(-toward, a * 0.42)
            land.castShadow(foot: Vec2(pine.x, pine.foot), height: pine.height, dir: dir, across: across) {
                pine.halfWidth(up: $0)
            }
        }
    }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        breath.moved(to: Vec2(clamp(x, 0, Double(W - 1)), clamp(y, 0, Double(H - 1))))
    }

    public func pointerLeft() {
        breath.present = false
    }

    /// A click knocks the snow off the nearest bough, and puffs the flakes round it away.
    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let q = Vec2(clamp(x, 0, Double(W - 1)), clamp(y, 0, Double(H - 1)))
        if let hit = nearestBough(to: q) {
            shed(pine: hit.pine, bough: hit.bough, kick: 1)
            // The knock shakes the boughs above and below it a little too.
            let pine = pines[hit.pine]
            if hit.bough >= 2 { pine.boughs[hit.bough - 2].sagV += 4 }
            if hit.bough + 2 < pine.boughs.count { pine.boughs[hit.bough + 2].sagV += 4 }
        }
        let reach = Float(30 * unit)
        for i in flakes.indices {
            let dx = flakes[i].x - Float(q.x), dy = flakes[i].y - Float(q.y)
            let d = (dx * dx + dy * dy).squareRoot()
            guard d < reach, d > 0.1 else { continue }
            let k = (1 - d / reach) * Float(70 * unit)
            flakes[i].px += dx / d * k
            flakes[i].py += dy / d * k
        }
    }

    // MARK: Draw

    /// How much of the far ridge shows through the falling snow.
    var visibility: Float { Float(1 - 0.62 * weather.snowfall) }

    public func draw(into canvas: Canvas) {
        let phase = Float((time / Grain.cycle).truncatingRemainder(dividingBy: 1))
        Grain.slid(phase, into: thresholds)
        let ml = Float(moon.light)
        let vis = visibility

        drawSky(into: canvas, phase: phase)

        // Under cloud the snow takes the overcast's light back (a lit band the trunks stand in); under a
        // clear sky only the moon lights it.
        let overcast = Float(1 - weather.clearness)
        let light = GroundLight(ambient: 0.03 + 0.042 * overcast + 0.012 * Float(moon.isUp ? moon.illumination * moon.veil : 0),
                                moon: ml * 0.3, far: (0.5 + 0.4 * ml) * vis, rim: 0.22 + 0.4 * ml,
                                drift: 0.42 + 0.55 * ml, moonAt: moon.position,
                                farHaze: glowStrength * 0.2 * Float(weather.snowfall) * overcast)
        let broken = ml > 0.01 && weather.clearness > 0.02 && weather.clearness < 0.995
        if broken { layCloudShade() }
        land.draw(into: canvas, shift: shift, light: light, thresholds: thresholds,
                  cloud: broken ? cloudShade : nil, cloudCols: cloudCols,
                  driftShift: driftShift, driftDepth: Float(driftDepth), driftSeed: driftSeed)

        cabin.draw(into: canvas, shift: shift, thresholds: thresholds, roofLight: (0.42 + 0.45 * ml) * vis, visibility: vis)
        drawPuffs(group: -2, into: canvas, visibility: vis)
        drawFlakes(layer: 0, into: canvas, thresholds: thresholds)
        drawPrints(into: canvas, rim: 0.2 + ml)

        // Snow on the boughs: the side toward the moon the brighter.
        let moonLeft = moon.isUp && ml > 0.01
        let vz = visitorDepth
        var midDone = false, nearDone = false, visitorDone = visitor == nil
        for p in pines.indices {
            let pine = pines[p]
            if !midDone, pine.z < 0.55 { drawFlakes(layer: 1, into: canvas, thresholds: thresholds); midDone = true }
            if !visitorDone, pine.z < vz { drawVisitor(into: canvas); visitorDone = true }
            if !nearDone, pine.z < 0.2 { drawFlakes(layer: 2, into: canvas, thresholds: thresholds); nearDone = true }
            var lf: Float = 1, rf: Float = 1
            if moonLeft {
                // Only a moon that really lights the stand lights one side more: under cloud the light is even.
                let k = Float(smoothstep(0.05, 0.4, moon.light))
                let toward = moon.position.x < pine.x + Double(shift.x)
                lf = 1 + (toward ? 0.15 : -0.2) * k
                rf = 1 + (toward ? -0.2 : 0.15) * k
            }
            // Through falling snow the far trees' snow is dimmer: the near stand stands out from the far.
            let haze = 1 - 0.4 * Float(pine.z * weather.snowfall)
            let top = (0.95 + 0.05 * ml) * haze, inner = (0.66 + 0.22 * ml) * haze
            lightTiers(of: pine)
            pine.draw(into: canvas, shift: shift, thresholds: thresholds,
                      snowTop: (top * lf, top * rf), snowIn: (inner * lf, inner * rf), tierLight: tierLight)
            drawLumps(pine: p, into: canvas)
            drawPuffs(group: Int16(p), into: canvas, visibility: 1)
        }
        if !midDone { drawFlakes(layer: 1, into: canvas, thresholds: thresholds) }
        if !visitorDone { drawVisitor(into: canvas) }
        if !nearDone { drawFlakes(layer: 2, into: canvas, thresholds: thresholds) }
        drawPuffs(group: -1, into: canvas, visibility: 1)
        drawFlakes(layer: 3, into: canvas, thresholds: thresholds)
        drawBreath(into: canvas)
    }

    /// How brightly the overcast glows at the horizon: more in heavier snow, more with a moon above it.
    var glowStrength: Float {
        Float(0.105 + 0.05 * weather.snowfall + (moon.isUp ? 0.035 * moon.illumination : 0))
    }

    /// The light over each tier of a pine: under cloud, the overcast's brighter and duller patches drifting
    /// across the stand; under a broken sky, the cloud's shadows passing over the moonlit snow. (As the
    /// land's cloud shade, the sky's cloud seen from below.)
    private func lightTiers(of pine: Pine) {
        let clear = weather.clearness
        let moonShade = moon.light > 0.01 ? 0.4 * clear : 0
        let x = (pine.x + Double(shift.x)) * 0.8 + 140
        for k in pine.tiers.indices {
            let t = pine.tiers[k]
            let y = (pine.tip + (t.top + t.bottom) / 2 + Double(shift.y)) * 0.45 - 20
            let cover = clouds.cover(x, y, clearness: clear)
            let n = clouds.texture(x, y)
            tierLight[k] = Float(max(0.4, 1 - 0.4 * cover * (1 - n) - moonShade * cover))
        }
    }

    /// The visitor's depth, as a pine's: 0 nearest … 1 farthest.
    var visitorDepth: Double {
        guard let v = visitor else { return 0 }
        let top = Double(land.nearTop(Int(v.x)))
        return 1 - clamp((v.y - top) / max(1, Double(H) + 10 - top), 0, 1)
    }

    /// The cloud's shadow on the land, cell by cell: patches drifting over the stand as the sky breaks.
    private func layCloudShade() {
        for cy in 0..<cloudRows {
            for cx in 0..<cloudCols {
                let x = Double(cx * 8 + 4), y = Double(cy * 8 + 4)
                let c = clouds.cover(x * 0.8 + 140, y * 0.45 - 20, clearness: weather.clearness)
                cloudShade[cy * cloudCols + cx] = Float(1 - 0.85 * c)
            }
        }
    }

    /// The sky: stars where it is clear, the moon, cloud lit round the moon (and its glow through a
    /// closed sky).
    private func drawSky(into canvas: Canvas, phase: Float) {
        let w = Double(W)
        let thr = thresholds.baseAddress!
        let gm = Grain.mask
        let clear = weather.clearness
        if clear > 0.05 {
            let turn = time * 0.035
            for s in stars {
                var x = (s.x + turn).truncatingRemainder(dividingBy: w + 20)
                if x > w { x -= w + 20 }
                let y = s.y + Double(shift.y) * 0.3
                if clouds.cover(x, y, clearness: clear) > 0.3 { continue }
                if moon.isUp, moon.veil < 0.5 {
                    let d = Vec2(x, y).distance(to: moon.position)
                    if d < moon.radius * (s.kind == 0 ? 7 : 3.5) { continue }
                }
                // Faint ones come and go.
                if s.kind == 0, Noise.smooth(time * 0.4, seed: s.seed) < 0.35 { continue }
                let ix = ifloor(x), iy = ifloor(y)
                canvas.plot(ix, iy, 1)
                if s.kind == 2 {
                    canvas.plot(ix - 1, iy, 1); canvas.plot(ix + 1, iy, 1)
                    canvas.plot(ix, iy - 1, 1); canvas.plot(ix, iy + 1, 1)
                }
            }
        }
        if moon.isUp { moon.draw(into: canvas, thresholds: thresholds) }
        glow.draw(into: canvas, strength: glowStrength, clouds: clouds, clearness: clear, shiftY: shift.y,
                  thresholds: thresholds, phase: phase)
        guard moon.isUp else { return }
        // Cloud round the moon: silver where it is thin and close, a dim mottled glow through a closed sky.
        let r = moon.radius, c = moon.position
        let outer = r * 6.5
        guard let ys = canvas.clipped(c.y - outer, c.y + outer, limit: canvas.height),
              let xs = canvas.clipped(c.x - outer, c.x + outer, limit: canvas.width) else { return }
        let illum = Float(moon.illumination)
        let dx0 = Int(clouds.drift.rounded(.down))
        for y in ys {
            let fy = Double(y) + 0.5
            for x in xs {
                let fx = Double(x) + 0.5
                let d = ((fx - c.x) * (fx - c.x) + (fy - c.y) * (fy - c.y)).squareRoot()
                guard d < outer else { continue }
                let cov = clouds.cover(fx, fy, clearness: clear)
                guard cov > 0.02 else { continue }
                // Lit close round the moon, fading to nothing well before the edge of this patch.
                let near = exp(-max(0, d - r) / (1.6 * r)) * smoothstep(outer, outer * 0.55, d)
                let n = Float(clouds.tile.sample((fx - clouds.drift) * clouds.sx * 2.6, fy * clouds.sy * 2.6))
                let mottle = Float(smoothstep(0.35, 0.75, Double(n)))
                // The thin edge of a cloud near the moon is its brightest part.
                let edge = Float(cov * (1 - cov) * 4)
                let l = illum * Float(near) * Float(cov) * (clear > 0 ? 0.04 + 0.3 * mottle + 0.4 * edge : 0.06 * mottle * mottle)
                if l > thr[(y & gm) << 6 | ((x - dx0) & gm)] { canvas.plot(x, y, 1) }
            }
        }
    }
}
