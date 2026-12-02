import Foundation

// SCENE — the night sky over a hill. The real northern sky wheels round the pole star once in twelve
// minutes (a night at about 120× speed): the Dippers, Cassiopeia, Cygnus and the rest, only the real
// bright stars glinting, and the Milky Way as a patchy band of faint ones. The moon rises behind the
// hill, crosses and sets, a little further through its phases each night; its light washes out the faint
// stars and silvers the grass, and near new moon it stays away and the sky is at its deepest. Thin cloud
// comes in spells, veiling the moon and the stars. Meteors now and then, sometimes a shower, rarely a
// fireball whose train bends in the high wind; a satellite; an owl that visits the pines. On the ridge,
// an observatory dome turns to follow the sky, opens and shuts its slit, now and then sends up a laser,
// and while someone is in, its door stands open a while and lamplight falls on the grass.
//
// The pointer is a faint telescope reticle that gathers light (the stars inside it brighten) and the
// dome turns to watch it; the owl watches it too, and goes if it comes close. A click sends a shooting
// star from that point (a click on the dome sends up the laser). Playing with the pointer never changes
// the night itself: everything it touches is an overlay or has its own dice.
//
// Rail 8: the sky is always turning; the land, the pines and the dome are sparse stipple fixed to a
// slowly drifting camera, and what lights them (the moon, cloud, the door) moves.

public final class NightSky: AmbientScene {
    public static let name = "night-sky"
    public static let summary = "Night sky over a hill: stars wheel round the pole, the moon's phases, meteors, cloud, an owl, a turning dome"

    /// Seconds for the sky to wheel once round the pole.
    static let siderealPeriod = 720.0

    let size: PixelSize
    let unit: Double
    var time = 0.0
    var rng: SplitMix64
    /// The pointer's own dice, so playing with it never changes what the night would have done anyway.
    var pointerRNG: SplitMix64
    let driftSeed: UInt64

    let sky: StarField
    /// How far the sky has turned (radians; it only ever decreases: anticlockwise, as the north sky does).
    var skyAngle: Double
    var moon: Moon
    let land: Land
    var dome: Observatory
    var meteors: Meteors
    var clouds: Clouds
    var owl: Owl
    var pointer: Pointer
    /// The camera's slow drift, in whole pixels: where the land sits this frame.
    var shift = (x: 0, y: 0)

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        unit = Double(size.height) / 373
        rng = SplitMix64(seed: seed)
        pointerRNG = SplitMix64(seed: seed ^ 0x57A2_D057)
        driftSeed = rng.next()
        sky = StarField(size: size, unit: unit, rng: &rng)
        skyAngle = rng.range(0, 2 * .pi)
        moon = Moon(size: size, unit: unit, rng: &rng)
        land = Land(size: size, unit: unit, rng: &rng)
        dome = Observatory(unit: unit, rng: &rng)
        meteors = Meteors(size: size, unit: unit, rng: &rng)
        clouds = Clouds(size: size, unit: unit, rng: &rng)
        // The owl may sit on a pine's tip or on top of the dome.
        let domeTop = (x: land.domeX, y: land.domeY - dome.drumHeight - Int(dome.radius))
        owl = Owl(size: size, unit: unit, perches: land.perches + [domeTop], seed: rng.next())
        pointer = Pointer(unit: unit)
        placeCamera()
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        let turn = 2 * .pi / NightSky.siderealPeriod
        skyAngle -= turn * dt
        if skyAngle < -2 * .pi { skyAngle += 2 * .pi }
        moon.update(dt: dt, rng: &rng)
        clouds.update(dt: dt, time: time, rng: &rng)
        moon.veil = moon.isUp ? clouds.cover(at: moon.position, radius: moon.radius) : 0
        placeCamera()
        pointer.update(dt: dt)

        // The dome watches the reticle while there is one, and a wish for a few seconds after.
        var lookAt: Double?
        if pointer.present || pointer.attention > 0 {
            let x = pointer.present ? pointer.position.x : pointer.attentionX
            lookAt = clamp((x - Double(domeFoot.x)) / (0.42 * Double(size.width)), -1, 1) * 1.3
        }
        dome.update(dt: dt, rng: &rng, lookAt: lookAt, tracking: turn, overcast: clouds.overcast)
        owl.update(dt: dt, time: time, shift: shift, moon: moon.isUp ? moon.position : nil,
                   pointer: pointer.present ? pointer.position : nil)
        let land = self.land, shift = self.shift
        meteors.update(dt: dt, rng: &rng, sky: sky, angle: skyAngle, shift: shift, moonLight: moon.light) { x in
            land.horizon(atCanvasX: x, shift: shift)
        }
    }

    private func placeCamera() {
        let reach = Double(land.margin - 1)
        let x = clamp(10 * unit * Noise.wander(time * 0.012, seed: driftSeed), -reach, reach)
        // At least a couple of pixels up and down at any size: flat crests move only this way.
        let y = max(3.6, 4.4 * unit) * Noise.wander(time * 0.0105 + 50, seed: driftSeed &+ 1)
        shift = (Int(x.rounded()), Int(y.rounded()))
    }

    /// Where the observatory stands on the canvas this frame.
    var domeFoot: (x: Int, y: Int) { (land.domeX + shift.x, land.domeY + shift.y) }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointer.moved(to: Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1))))
    }

    public func pointerLeft() {
        pointer.present = false
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let w = Double(size.width)
        var from = Vec2(clamp(x, 0, w - 1), clamp(y, 0, Double(size.height - 1)))
        owl.startle(at: from)
        let foot = domeFoot
        // A click on the observatory: the guide laser goes up.
        if abs(from.x - Double(foot.x)) < dome.radius + 3, from.y > Double(foot.y) - dome.radius * 2 - 6,
           from.y < Double(foot.y) + 4 {
            dome.wishLaser(for: 14)
        }
        // A star cannot start inside the hill: one asked for there starts in the sky above it.
        let ceiling = Double(land.horizon(atCanvasX: Int(from.x), shift: shift)) - 14 * unit
        let onLand = from.y > ceiling
        if onLand { from.y = ceiling - pointerRNG.range(10, 60) * unit }
        from.y = max(1, from.y)

        // It goes the way the pointer was going; from a still pointer, down and across toward open sky.
        var dir: Vec2
        if pointer.velocity.length > 40 * unit, !onLand {
            dir = pointer.velocity.normalized
            if dir.y < -0.2 { dir = Vec2(dir.x, -0.2).normalized }
        } else {
            let slant = onLand ? pointerRNG.range(0.05, 0.3) : pointerRNG.range(0.3, 0.95)
            let leftward = from.x > w * pointerRNG.range(0.35, 0.65)
            dir = Vec2((leftward ? -1 : 1) * cos(slant), sin(slant))
        }
        meteors.wish(from: from, direction: dir, speed: pointerRNG.range(250, 330) * unit, seed: pointerRNG.next())
        pointer.attention = 5
        pointer.attentionX = from.x
    }

    // MARK: Draw

    public func draw(into canvas: Canvas) {
        let light = StarField.Light(moon: Float(moon.light), pointer: pointer.position, pointerGlow: Float(pointer.glow),
                                    pointerReach: Float(pointer.radius * 1.3))
        sky.draw(into: canvas, angle: skyAngle, time: time, light: light, land: land, shift: shift, unit: unit)
        moon.draw(into: canvas, land: land)
        clouds.draw(into: canvas, glow: Float(moon.isUp ? moon.illumination * smoothstep(0, 0.22, moon.altitude) : 0),
                    moon: moon.isUp ? moon.position : nil, moonRadius: moon.radius, land: land)
        meteors.draw(into: canvas)
        land.draw(into: canvas, shift: shift, moon: moon, time: time, lamp: dome.lamp(foot: domeFoot))
        dome.draw(into: canvas, foot: domeFoot, land: land, shift: shift, moon: moon, unit: unit)
        owl.draw(into: canvas, shift: shift, moonLight: Float(moon.light), moonX: moon.isUp ? moon.position.x : nil)
        pointer.draw(into: canvas)
    }
}

extension NightSky {
    /// The pointer in the world: a faint telescope reticle — a ring of dots and four ticks — that gathers
    /// light, so the stars inside it brighten. It names nothing. The cursor itself is hidden.
    struct Pointer {
        var position = Vec2.zero
        private var last = Vec2.zero
        /// Scene pixels per second, smoothed.
        private(set) var velocity = Vec2.zero
        /// Between a move and the host saying it left or went still.
        var present = false
        /// 0…1: how much of the reticle shows. It moves linearly, so it reaches 0 and the sky is untouched.
        private(set) var glow = 0.0
        /// Seconds the observatory keeps looking after a wish, and where it looks.
        var attention = 0.0
        var attentionX = 0.0
        /// The ring's radius, in pixels.
        let radius: Double

        init(unit: Double) {
            radius = max(5, (8.5 * unit).rounded())
        }

        mutating func moved(to p: Vec2) {
            if !present, glow <= 0 {
                last = p
                velocity = .zero
            }
            position = p
            present = true
        }

        mutating func update(dt: Double) {
            glow = present ? min(1, glow + dt / 0.3) : max(0, glow - dt / 0.9)
            attention = max(0, attention - dt)
            let step = position - last
            last = position
            velocity = Vec2.lerp(velocity, step * (1 / max(dt, 1e-3)), approach(dt, 0.12))
        }

        /// Dots round the ring, and the order they appear in as the reticle fades up.
        static let dots = 20

        func draw(into canvas: Canvas) {
            guard glow > 0 else { return }
            let c = position, r = radius
            let cx = ifloor(c.x), cy = ifloor(c.y)
            // The ring: a dot every few pixels, dots joining one by one as it fades up (golden-ratio order).
            for k in 0..<Pointer.dots {
                let order = (Double(k) * 0.618_034).truncatingRemainder(dividingBy: 1)
                guard order < glow else { continue }
                let a = Double(k) / Double(Pointer.dots) * 2 * .pi + .pi / Double(Pointer.dots)
                canvas.plot(ifloor(c.x + r * cos(a)), ifloor(c.y + r * sin(a)), 1, .lighten)
            }
            // Four ticks pointing in from the ring, leaving the middle clear.
            guard glow > 0.45 else { return }
            let ri = Int(r.rounded())
            let len = glow > 0.85 ? 3 : 2
            for d in (ri - len)..<ri {
                canvas.plot(cx - d, cy, 1, .lighten); canvas.plot(cx + d, cy, 1, .lighten)
                canvas.plot(cx, cy - d, 1, .lighten); canvas.plot(cx, cy + d, 1, .lighten)
            }
        }
    }
}
