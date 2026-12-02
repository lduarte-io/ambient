import Foundation

// STATUS (VX-1099, VX-1100 — keep this block true in every commit; a fresh agent adopts from here)
// Design: PlanetsScene owns the parts and the clock of events. PlanetsSky = the drifting nebula and three
//   layers of stars; PlanetsConstellations = figures in the sky that draw themselves; PlanetsGiant = the
//   ringed planet (band map, ring texture, the per-pixel survey, the shading sweep); PlanetsMoons = the two
//   moons; PlanetsVisitors = shooting stars, the comet, the rocket, stardust, lightning. Everything paints
//   inks (PlanetsInk, 73 of them) into one byte canvas, turned into colours at the end.
// VX-1100, her secret (PlanetsSecret.swift): five clicks in one place (10 scene px of the run's first, each
//   within 2.5 s of the scene's time of the last) and a hand-made figure forms there, or in the nearest
//   clear sky off the giant, whole in the frame, held 18 s, faded in 5, sized by the frame's short side
//   (`summonUnit`: on a wide frame exactly the scene's scale, on a phone about 1.5×; R-U1-2), its lines a
//   step brighter than the sky's own figures' (starMid, never white; R-U1-3); ten and a rocket of its own
//   drawing, twice the passing one's length (`PlanetsSprites.liftOff`, R-U1-5), lifts off from the place,
//   fast, a trail of exhaust behind it, and the count starts over. Every click still does what it did.
//   No run of five, no change: the run draws no number and touches nothing else; what it summons uses
//   its own dice (`secretDice`). Frames with no pointer and with the wandering one are byte-identical to
//   VX-1099's (`AmbientRender --frames`). A frame with nothing summoned does the same work as before;
//   `--bench` on the plain release build reads about 2% more since R-U1-3 (0.248 against 0.243 ms), and
//   the same within 0.001 ms with every function's start aligned: code placement (notes/vx-1100.md).
// STATE: release build green; registered; `ambient.json` plays it first of Places (after lighthouse — the
//   grouped default order is pinned, so it cannot sit right after koi-color, which is Water). LOOKED AT:
//   576×373 on six seeds across the sun's whole swing, 288×187, 195×422, 245×160, 864×559, every visitor
//   and click up close. BURN-IN is what shaped the palette: every ink that can sit still (a band's mid and
//   lit, a ringlet's lit, the nebula) is under luminance 0.5; only the highlight step is bright, and it is
//   a small cap (λ ≥ 0.935) where the sun stands, swung by a 15-minute triangle wave (α −115°…−25°) and a
//   21-minute sine (β 13°…33°) — worst pixel 38–39% of samples (bar 60%). 32-bit clean: hashes on UInt64,
//   own dice (`PlanetsDice`, no `1 << 53`), no `Int(_:)` of anything that grows with time unwrapped.
// PERF: `AmbientRender --bench` 0.25 ms a frame at 576×373 (update alone 0.001 ms); the face's shading
//   is re-found a twelfth of the pixels a frame; the nebula a column at a time as it drifts in.
// TESTS: PlanetsTests, 16 (determinism, palette, twelve sizes from 1×1 to 1000×90, thirty hours, burn-in
//   at two shapes and with the hand, alive over minutes and forty minutes, the hand, the clicks, the
//   storm, the frame's cost); the whole suite 754 green in release. VX-1100 adds 15 for the secret (five,
//   four, spread, the quiet spell, the first click's radius, ten and starting over, never the same figure,
//   the giant and the corners, keeping to itself, the storm, every size from 1×1 and 64×64 up, the
//   figure larger on a tall frame, its lines a step brighter, the rocket's own longer drawing).
//
// SCENE — "Planets", for stargazing.tech: a small bright solar system in colour pixel art. A banded giant
// with rings hangs right of centre, turning (each latitude zone at its own pace, so its storms slide past
// one another); an icy moon goes round wide, behind the top of the giant and across its lower face, and a
// small ember moon crosses the face every minute, each casting a round shadow on the bands and going dark
// in the giant's shadow. The sun swings slowly (from a crescent-lit giant to a nearly full one and back
// every fifteen minutes, rising and sinking over the rings every twenty-one), so the terminator, the warm
// sunlit cap, the rings' shadow on the bands and the giant's shadow on the rings creep over minutes. Behind it the sky drifts sideways —
// nebula in violet and teal, three layers of twinkling stars — and constellations draw themselves now and
// then. Visitors: shooting stars, a meteor shower every quarter hour or so, a comet with two tails every
// several minutes, a little rocket, white storms erupting on the giant, lightning on its night side, an
// aurora at its north pole that waxes and wanes.
//
// The hand: a moving pointer is a small four-pointed star trailing stardust, and the stars around it
// brighten; bring it near a constellation and the figure draws itself. A click on the sky sends a
// shooting star from that point; on the giant, lightning flashes in its clouds there; on the rings, light
// runs both ways round the ringlet. And a secret (VX-1100, `PlanetsSecret.swift`), told nowhere on screen.

public final class PlanetsScene: AmbientScene {
    public static let name = "planets"
    public static let title = "Planets"
    public static let summary = "A ringed giant, its moons and a drifting sky in colour pixel art; constellations draw themselves near the pointer, a click sends a shooting star"
    public static let isColor = true
    public static let group = SceneGroup.places

    let size: PixelSize
    let bounds: Vec2
    let unit: Double
    var dice: PlanetsDice
    let canvas: PlanetsCanvas
    let sky: PlanetsSky
    let figures: PlanetsConstellations
    let giant: PlanetsGiant
    let moons: [PlanetsMoon]
    let visitors: PlanetsVisitors

    /// Seconds simulated so far.
    private(set) var time = 0.0

    // The sun: its azimuth swings between a giant lit from behind and to the left (a fat crescent) and
    // one lit nearly from the front (nearly full), its height above the ring plane on a longer cycle of
    // its own.
    let alphaPhase: Double
    let betaPhase: Double
    static let alphaPeriod = 900.0
    static let betaPeriod = 1270.0

    // The hand.
    var hand: Vec2?
    var sinceMove = 1e6
    private var travelled = 0.0

    // The secret clicks (VX-1100, `PlanetsSecret.swift`): the run of clicks in one place, and the dice
    // for what it summons — its own, so the scene's dice never know it is there.
    var run = PlanetsClickRun()
    var secretDice: PlanetsDice

    // The clock of events: seconds to the next of each.
    var nextShootingStar: Double
    var nextComet: Double
    var nextRocket: Double
    var nextShower: Double
    var showerLeft = 0.0
    var showerRadiant = Vec2.zero
    var nextShowerStar = 0.0
    var nextFigure: Double
    var nextEruption: Double
    var nextLightning: Double
    /// Showers so far, and eruptions.
    var showers = 0
    var eruptions = 0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        let w = Double(size.width), h = Double(size.height)
        bounds = Vec2(w, h)
        unit = max(0.15, min(w / 576, h / 373))
        dice = PlanetsDice(seed: seed ^ 0x91A7_E7_5)
        secretDice = PlanetsDice(seed: Self.secretSeed(seed))
        canvas = PlanetsCanvas(width: size.width, height: size.height)
        sky = PlanetsSky(size: size, unit: unit, seed: dice.next())
        figures = PlanetsConstellations(size: size, unit: unit, seed: dice.next())
        // The giant: right of centre on a wide picture, centred and a little low on a tall one.
        let wide = w / h > 1.15
        let radius = max(3, min(0.25 * h, (wide ? 0.2 : 0.232) * w))
        let centre = wide ? Vec2(w * 0.57, h * 0.53) : Vec2(w * 0.5, h * 0.58)
        let roll = (14 + dice.range(-4, 4)) * Double.pi / 180
        let opening = (22 + dice.range(-2.5, 2.5)) * Double.pi / 180
        giant = PlanetsGiant(size: size, center: centre, radius: radius, roll: roll, opening: opening, seed: dice.next())
        moons = [
            PlanetsMoon(kind: .ice, orbit: radius * 2.62, radius: radius * 0.115, period: 230,
                        opening: opening - 6 * Double.pi / 180, angle: dice.range(0, 2 * Double.pi), seed: dice.next()),
            PlanetsMoon(kind: .ember, orbit: radius * 1.15, radius: radius * 0.062, period: 52,
                        opening: opening, angle: dice.range(0, 2 * Double.pi), seed: dice.next()),
        ]
        visitors = PlanetsVisitors(size: size, unit: unit)
        alphaPhase = dice.range(0, 2 * Double.pi)
        betaPhase = dice.range(0, 2 * Double.pi)
        nextShootingStar = dice.range(6, 20)
        nextComet = dice.range(90, 240)
        nextRocket = dice.range(45, 140)
        nextShower = dice.range(500, 800)
        nextFigure = dice.range(12, 30)
        nextEruption = dice.range(200, 420)
        nextLightning = dice.range(1, 4)
        updateLight()
    }

    // MARK: Light

    /// The sun now, in the giant's roll frame.
    var sunAngles: (alpha: Double, beta: Double) {
        // A triangle wave: the same pace across the whole swing, so the sunlit cap lingers nowhere.
        let swing = 2 / Double.pi * asin(sin(2 * Double.pi * time / Self.alphaPeriod + alphaPhase))
        let a = (-70 + 45 * swing) * Double.pi / 180
        let b = (23 + 10 * sin(2 * Double.pi * time / Self.betaPeriod + betaPhase)) * Double.pi / 180
        return (a, b)
    }

    private func updateLight() {
        let (a, b) = sunAngles
        let sB = giant.sinB, cB = giant.cosB
        // cos β (sin α e1 + cos α e2) + sin β n, with e1 = (1,0,0), e2 = (0,−sin B, cos B), n = (0, cos B, sin B).
        let ca = cos(b) * sin(a), cb = cos(b) * cos(a), up = sin(b)
        giant.setLight(PlanetsVec3(ca, -cb * sB + up * cB, cb * cB + up * sB))
    }

    /// Away from the sun, on screen (the comet's tails point this way).
    var sunAway: Vec2 {
        let L = giant.light
        return giant.screenDirection(-L.x, -L.y).normalized
    }

    // MARK: Time

    public func update(dt rawDT: Double) {
        guard rawDT.isFinite, rawDT > 0 else { return }
        let dt = min(rawDT, 0.5)
        time += dt
        sky.update(dt: dt)
        giant.update(dt: dt, time: time)
        for m in moons { m.update(dt: dt) }
        figures.update(dt: dt)
        visitors.update(dt: dt, dice: &dice)
        visitors.updateLiftOffs(dt: dt, dice: &secretDice)
        run.pass(dt)
        updateLight()
        // The aurora waxes and wanes on its own slow weather.
        let storm = Noise.smooth(time / 140, seed: 0xA0_20A) * 0.7 + Noise.smooth(time / 37 + 5, seed: 0xA0_20B) * 0.3
        giant.aurora = smoothstep(0.42, 0.72, storm)
        updateHand(dt: dt)
        updateEvents(dt: dt)
    }

    private func updateHand(dt: Double) {
        sinceMove += dt
        let present = hand != nil && sinceMove < Director.pointerRestSeconds + 0.5
        sky.handGlow += ((present ? 1 : 0) - sky.handGlow) * approach(dt, present ? 0.25 : 0.9)
        if !present, sky.handGlow < 0.02 { sky.hand = nil }
        guard let hand, present else { return }
        // A figure near the pointer draws itself.
        let margin = 18 * unit
        for slot in figures.visibleSlots(pan: sky.panMid) where !figures.isDrawing(slot) {
            let box = figures.screenBox(slot: slot, pan: sky.panMid)
            guard hand.x > box.min.x - margin, hand.x < box.max.x + margin,
                  hand.y > box.min.y - margin, hand.y < box.max.y + margin else { continue }
            guard !figures.wasRecent(slot, now: time, within: 20) else { continue }
            figures.begin(slot: slot, now: time, byHand: true)
        }
    }

    private func updateEvents(dt: Double) {
        let w = bounds.x, h = bounds.y
        nextShootingStar -= dt
        if nextShootingStar <= 0 {
            nextShootingStar = dice.range(14, 45)
            let p = Vec2(dice.range(0.05, 0.95) * w, dice.range(0.04, 0.5) * h)
            let a = dice.range(0.35, 0.75) * Double.pi * (dice.chance(0.5) ? 1 : -1)
            let dir = Vec2(cos(a) * (a > 0 ? 1 : -1), abs(sin(a)) * 0.6 + 0.2).normalized
            visitors.shoot(from: p, direction: dir, dice: &dice)
        }
        nextShower -= dt
        if nextShower <= 0 {
            nextShower = dice.range(900, 1500)
            showerLeft = dice.range(45, 70)
            showerRadiant = Vec2(dice.range(0.1, 0.9) * w, dice.range(0.0, 0.25) * h)
            showers += 1
        }
        if showerLeft > 0 {
            showerLeft -= dt
            nextShowerStar -= dt
            if nextShowerStar <= 0 {
                nextShowerStar = dice.range(0.5, 2.2)
                let a = dice.range(0.15, 0.85) * Double.pi
                let dir = Vec2(cos(a), sin(a))
                let p = showerRadiant + dir * dice.range(10, 80) * unit
                visitors.shoot(from: p, direction: dir, dice: &dice, bright: dice.chance(0.4))
            }
        }
        nextComet -= dt
        if nextComet <= 0, visitors.comet == nil {
            nextComet = dice.range(300, 560)
            visitors.launchComet(dice: &dice)
        }
        nextRocket -= dt
        if nextRocket <= 0, visitors.rocket == nil {
            nextRocket = dice.range(200, 420)
            visitors.launchRocket(dice: &dice)
        }
        nextFigure -= dt
        if nextFigure <= 0 {
            // None in view clear of the giant: look again soon, as the sky drifts.
            nextFigure = autoFigure() ? dice.range(55, 110) : dice.range(6, 12)
        }
        nextEruption -= dt
        if nextEruption <= 0 {
            nextEruption = dice.range(560, 960)
            giant.erupt(dice: &dice)
            eruptions += 1
        }
        nextLightning -= dt
        if nextLightning <= 0 {
            nextLightning = dice.range(1.2, 5)
            nightLightning()
        }
    }

    /// Draw a figure that is wholly in view and (all but a star of it) clear of the giant, not drawn lately.
    @discardableResult
    func autoFigure() -> Bool {
        let slots = Array(figures.visibleSlots(pan: sky.panMid))
        guard !slots.isEmpty else { return false }
        let start = dice.int(0, slots.count - 1)
        let x0 = Double(Int(sky.panMid.rounded(.down)))
        for k in 0..<slots.count {
            let slot = slots[(start + k) % slots.count]
            guard !figures.isDrawing(slot), !figures.wasRecent(slot, now: time, within: 240) else { continue }
            let pts = figures.stars(slot: slot).points
            var inView = true, behind = 0
            for p in pts {
                let x = Int(p.x - x0), y = Int(p.y)
                if !(x > 3 && y > 3 && x < size.width - 3 && y < size.height - 3) { inView = false; break }
                if giant.pixel(at: x, y) != nil { behind += 1 }
            }
            guard inView, behind <= 1 else { continue }
            figures.begin(slot: slot, now: time, byHand: false)
            return true
        }
        return false
    }

    /// A flicker of lightning somewhere on the night side (found from the light itself, so it never
    /// waits on a draw).
    private func nightLightning() {
        guard giant.n > 0 else { return }
        let L = giant.light
        for _ in 0..<12 {
            let i = dice.int(0, giant.n - 1)
            guard giant.pFlag[i] & (PlanetsPixel.disc | PlanetsPixel.anyRing | PlanetsPixel.limb) == PlanetsPixel.disc else { continue }
            let lam = Double(giant.pN[i * 3]) * L.x + Double(giant.pN[i * 3 + 1]) * L.y + Double(giant.pN[i * 3 + 2]) * L.z
            guard lam < 0.02 else { continue }
            visitors.flash(at: Vec2(Double(giant.pX[i]) + 0.5, Double(giant.pY[i]) + 0.5), big: false, dice: &dice)
            return
        }
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x - 0.01), clamp(y, 0, bounds.y - 0.01))
        if let last = hand, sinceMove < 1 {
            travelled += last.distance(to: p)
            let step = 4 * unit
            var k = 0
            while travelled > step, k < 6 {
                travelled -= step
                k += 1
                visitors.emit(PlanetsMote(p: p + Vec2(dice.range(-1.5, 1.5), dice.range(-1.5, 1.5)),
                                          v: Vec2(dice.range(-6, 6), dice.range(2, 9)) * unit,
                                          life: dice.range(0.5, 1.1), ink: PlanetsVisitors.dustInks[dice.int(0, 3)]))
            }
        } else {
            travelled = 0
        }
        hand = p
        sinceMove = 0
        sky.hand = p
    }

    public func pointerLeft() {
        hand = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerMoved(x: x, y: y)
        let p = Vec2(clamp(x, 0, bounds.x - 0.01), clamp(y, 0, bounds.y - 0.01))
        let px = ifloor(p.x), py = ifloor(p.y)
        if giant.faceShows(px, py) {
            // Lightning in the clouds where she touched.
            visitors.flash(at: p, big: true, dice: &dice)
            visitors.burst(at: p, count: 5, speed: 14, dice: &dice)
        } else if let i = giant.pixel(at: px, py), giant.pFlag[i] & PlanetsPixel.ring != 0 {
            // Light runs round the ringlet she touched.
            giant.pluck(bin: Int(giant.pRB[i]), theta: Int(giant.pTB[i]))
            visitors.burst(at: p, count: 6, speed: 16, dice: &dice)
        } else {
            // A shooting star from the point, falling on a diagonal, sideways away from the giant.
            let side: Double = p.x < giant.center.x ? -1 : 1
            let dir = Vec2(side * 0.82, 0.57).rotated(by: dice.range(-0.3, 0.3) * side)
            visitors.shoot(from: p, direction: dir, dice: &dice)
            visitors.burst(at: p, count: 10, speed: 22, dice: &dice)
        }
        // The secret, on top of all that: five here, a figure forms; ten, a rocket lifts off.
        switch run.click(at: p) {
        case let .figure(at): summonFigure(at: at)
        case let .rocket(at): summonRocket(at: at)
        case .nothing: break
        }
    }

    // MARK: Drawing

    public func draw(into out: ColorCanvas) {
        let c = canvas
        giant.sweep()
        sky.drawNebula(into: c)
        sky.drawStars(into: c, time: time)
        figures.draw(into: c, pan: sky.panMid, time: time)
        visitors.drawFar(into: c, time: time, sunAway: sunAway)
        for m in moons where !m.isNear { m.draw(into: c, giant: giant) }
        var shadows = 0
        for m in moons {
            guard let (at, r) = m.shadow(on: giant), shadows < giant.shadowX.count else { continue }
            giant.shadowX[shadows] = at.x
            giant.shadowY[shadows] = at.y
            giant.shadowR[shadows] = r
            shadows += 1
        }
        giant.shadowCount = shadows
        giant.render(into: c)
        visitors.drawFlashes(into: c, giant: giant)
        for m in moons where m.isNear { m.draw(into: c, giant: giant) }
        visitors.drawNear(into: c, time: time)
        if let hand, sinceMove < 1.6 {
            let x = ifloor(hand.x), y = ifloor(hand.y)
            c.sparkle(x, y, core: PlanetsInk.white, arm: sinceMove < 0.8 ? PlanetsInk.gold : PlanetsInk.starMid,
                      reach: 2, tip: PlanetsInk.pink)
        }
        // Inks to colours.
        let n = min(out.size.count, c.count)
        let src = c.px
        PlanetsInk.packed.withUnsafeBufferPointer { lut in
            for i in 0..<n { out.pixels[i] = lut[Int(src[i])] }
        }
    }
}
